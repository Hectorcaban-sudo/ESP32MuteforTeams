using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Windows.Automation;

namespace TeamsMuteBridge;

/// <summary>
/// Finds the Teams mic button with UI Automation and reads or presses it.
/// Teams' accessibility tree is not a published API. If a Teams update renames
/// the button, or Teams is not in English, run with --dump during a call and
/// edit the constants below.
/// </summary>
internal sealed class TeamsMic
{
    // DOM id of the mic button in new Teams (exposed as UIA AutomationId).
    static readonly HashSet<string> MicAutomationIds = new(StringComparer.OrdinalIgnoreCase)
    {
        "microphone-button",
        "mic-button",
        "toggle-mute",
    };

    // Fallback: match the button by its accessible name.
    // Matches e.g. "Mute mic (Ctrl+Shift+M)", "Unmute mic", "Mute (Ctrl+Shift+M)".
    static readonly Regex MicNameRe = new(
        @"^\s*(un)?mute\b.*(mic|microphone|ctrl\s*\+\s*shift\s*\+\s*m)",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.Compiled);

    // If the button's name matches this, the mic is currently MUTED
    // (the button offers to unmute). In German, for example: ^stummschaltung aufheben
    static readonly Regex MutedNameRe = new(
        @"^\s*unmute\b",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.Compiled);

    static readonly Regex UnmutedNameRe = new(
        @"^\s*mute\b",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.Compiled);

    // Used only when the label doesn't say Mute/Unmute but the button is a toggle.
    // Flip this if the device shows the opposite of Teams.
    const bool ToggleOnMeansMuted = false;

    const long PollSearchMs = 1500;

    static readonly string[] ProcessNames = ["ms-teams", "teams"];

    AutomationElement? _button;
    long _lastSearch;

    public static HashSet<int> TeamsPids()
    {
        var pids = new HashSet<int>();
        foreach (var name in ProcessNames)
        {
            foreach (var process in Process.GetProcessesByName(name))
            {
                try { pids.Add(process.Id); }
                finally { process.Dispose(); }
            }
        }
        return pids;
    }

    public string State()
    {
        if (_button is not null)
        {
            try
            {
                var muted = MutedFromElement(_button);
                if (muted is not null)
                    return muted.Value ? "MUTED" : "UNMUTED";
            }
            catch (Exception ex) when (IsStale(ex))
            {
                // Call ended or the meeting window closed.
            }
            _button = null;
        }

        var pids = TeamsPids();
        if (pids.Count == 0)
            return "NOTEAMS";

        var now = Environment.TickCount64;
        if (now - _lastSearch < PollSearchMs)
            return "NOCALL";
        _lastSearch = now;

        _button = FindButton(pids);
        if (_button is null)
            return "NOCALL";

        bool? found;
        try { found = MutedFromElement(_button); }
        catch (Exception ex) when (IsStale(ex)) { found = null; }

        if (found is null)
        {
            _button = null;
            return "NOCALL";
        }

        Program.Log($"Found Teams mic button: '{SafeName(_button)}'");
        return found.Value ? "MUTED" : "UNMUTED";
    }

    public bool Toggle()
    {
        if (_button is null)
            return false;

        try
        {
            if (_button.TryGetCurrentPattern(InvokePattern.Pattern, out var invoke))
            {
                ((InvokePattern)invoke).Invoke();
                return true;
            }
        }
        catch (Exception)
        {
            // The Invoke pattern can fail on a stale element. Try Toggle next.
        }

        try
        {
            if (_button.TryGetCurrentPattern(TogglePattern.Pattern, out var toggle))
            {
                ((TogglePattern)toggle).Toggle();
                return true;
            }
        }
        catch (Exception ex)
        {
            Program.Log($"Could not press the Teams mic button: {ex.Message}");
            return false;
        }

        Program.Log("Could not press the Teams mic button: no Invoke or Toggle pattern.");
        return false;
    }

    public void Dump()
    {
        var pids = TeamsPids();
        if (pids.Count == 0)
        {
            Console.WriteLine("Teams is not running.");
            return;
        }

        foreach (var window in TeamsWindows(pids))
        {
            Console.WriteLine();
            Console.WriteLine($"=== Window: '{SafeName(window)}'  (pid {SafePid(window)}) ===");
            foreach (var (element, name, aid) in Buttons(window))
            {
                var mark = "";
                if (IsMicButton(name, aid))
                {
                    var toggle = ReadToggle(element);
                    bool? muted = null;
                    try { muted = MutedFromElement(element); }
                    catch (Exception ex) when (IsStale(ex)) { }
                    mark = $"  <-- MIC (toggle={FormatToggle(toggle)}, read as muted={FormatBool(muted)})";
                }
                Console.WriteLine($"  name={Pad(name, 60)} id='{aid}'{mark}");
            }
        }
    }

    AutomationElement? FindButton(HashSet<int> pids)
    {
        foreach (var window in TeamsWindows(pids))
        {
            foreach (var (element, name, aid) in Buttons(window))
            {
                if (IsMicButton(name, aid))
                    return element;
            }
        }
        return null;
    }

    static List<AutomationElement> TeamsWindows(HashSet<int> pids)
    {
        var wins = new List<AutomationElement>();
        AutomationElementCollection children;
        try
        {
            children = AutomationElement.RootElement.FindAll(TreeScope.Children, PidCondition(pids));
        }
        catch (Exception ex) when (IsStale(ex))
        {
            return wins;
        }

        for (var i = 0; i < children.Count; i++)
            wins.Add(children[i]);

        // Meeting windows first: their titles usually aren't just "... | Microsoft Teams".
        wins.Sort((a, b) => Rank(a).CompareTo(Rank(b)));
        return wins;
    }

    static int Rank(AutomationElement window)
    {
        try
        {
            var name = window.Current.Name ?? "";
            return name.Contains("microsoft teams", StringComparison.OrdinalIgnoreCase) ? 1 : 0;
        }
        catch (Exception ex) when (IsStale(ex))
        {
            return 1;
        }
    }

    static List<(AutomationElement Element, string Name, string AutomationId)> Buttons(AutomationElement window)
    {
        var list = new List<(AutomationElement, string, string)>();
        AutomationElementCollection buttons;
        try
        {
            buttons = window.FindAll(
                TreeScope.Descendants,
                new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Button));
        }
        catch (Exception ex) when (IsStale(ex))
        {
            return list;
        }

        for (var i = 0; i < buttons.Count; i++)
        {
            var element = buttons[i];
            try
            {
                list.Add((element, element.Current.Name ?? "", element.Current.AutomationId ?? ""));
            }
            catch (Exception ex) when (IsStale(ex))
            {
                // Skip a button that disappeared while we were walking the tree.
            }
        }
        return list;
    }

    static bool IsMicButton(string name, string automationId) =>
        MicAutomationIds.Contains(automationId) || MicNameRe.IsMatch(name);

    static bool? MutedFromElement(AutomationElement element)
    {
        var name = element.Current.Name ?? "";
        if (MutedNameRe.IsMatch(name))
            return true;
        if (UnmutedNameRe.IsMatch(name))
            return false;

        var toggle = ReadToggle(element);
        if (toggle is ToggleState.On or ToggleState.Off)
            return (toggle == ToggleState.On) == ToggleOnMeansMuted;
        return null;
    }

    static ToggleState? ReadToggle(AutomationElement element)
    {
        try
        {
            if (!element.TryGetCurrentPattern(TogglePattern.Pattern, out var raw))
                return null;
            return ((TogglePattern)raw).Current.ToggleState;
        }
        catch (Exception ex) when (IsStale(ex))
        {
            return null;
        }
    }

    static Condition PidCondition(HashSet<int> pids)
    {
        var parts = new Condition[pids.Count];
        var i = 0;
        foreach (var pid in pids)
            parts[i++] = new PropertyCondition(AutomationElement.ProcessIdProperty, pid);
        return parts.Length == 1 ? parts[0] : new OrCondition(parts);
    }

    static bool IsStale(Exception ex) =>
        ex is ElementNotAvailableException
            or InvalidOperationException
            or COMException
            or UnauthorizedAccessException;

    static string SafeName(AutomationElement element)
    {
        try { return element.Current.Name ?? ""; }
        catch { return ""; }
    }

    static int SafePid(AutomationElement element)
    {
        try { return element.Current.ProcessId; }
        catch { return 0; }
    }

    static string Pad(string value, int width)
    {
        var shown = $"'{value}'";
        return shown.Length >= width ? shown : shown.PadRight(width);
    }

    static string FormatToggle(ToggleState? state) => state?.ToString() ?? "none";

    static string FormatBool(bool? value) => value?.ToString() ?? "none";
}
