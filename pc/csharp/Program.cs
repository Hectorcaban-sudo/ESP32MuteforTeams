// Links the ESP32-C6 touch mute button to Microsoft Teams on Windows.
// Same serial protocol as pc/teams_bridge.py. Do not run both at once.
//
//   device  -- "TOGGLE" -->  this program  -- UIA Invoke -->  Teams mic button
//   device  <-- "STATE MUTED/UNMUTED/NOCALL/NOTEAMS" --  this program (on change + every 1 s)
//
//   dotnet run
//   dotnet run -- --port COM7
//   dotnet run -- --no-device
//   dotnet run -- --dump

namespace TeamsMuteBridge;

internal static class Program
{
    const long PollCachedMs = 250;
    const long HeartbeatMs = 1000;
    const long ConnectRetryMs = 2000;
    const long ToggleWaitMs = 1000;
    const long ToggleStepMs = 80;

    static volatile bool Running = true;

    public static void Log(string message) =>
        Console.WriteLine($"{DateTime.Now:HH:mm:ss} {message}");

    [STAThread]
    static int Main(string[] args)
    {
        if (!OperatingSystem.IsWindows())
        {
            Console.Error.WriteLine("This program runs on Windows (it uses Windows UI Automation).");
            return 1;
        }

        switch (TryParse(args, out var port, out var noDevice, out var dump))
        {
            case ArgParse.Help:
                return 0;
            case ArgParse.Error:
                return 1;
        }

        if (dump)
        {
            new TeamsMic().Dump();
            return 0;
        }

        Console.CancelKeyPress += (_, e) =>
        {
            e.Cancel = true;
            Running = false;
        };

        try
        {
            Run(port, noDevice);
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine(ex.Message);
            return 1;
        }
        return 0;
    }

    static void Run(string? port, bool noDevice)
    {
        var teams = new TeamsMic();
        using var device = new SerialDevice(port);
        string? lastState = null;
        long lastSent = 0;
        long lastConnectTry = 0;

        Log("Teams mute bridge running. Ctrl+C to stop.");

        while (Running)
        {
            var now = Environment.TickCount64;

            if (!noDevice && !device.Connected && now - lastConnectTry > ConnectRetryMs)
            {
                lastConnectTry = now;
                if (device.TryConnect())
                    lastSent = 0;
            }

            var toggled = false;
            while (device.TryRead(out var msg))
            {
                if (msg == SerialDevice.Disconnected)
                {
                    device.Close();
                }
                else if (msg == "TOGGLE")
                {
                    var ok = teams.Toggle();
                    Log(ok ? "Tap -> toggle" : "Tap -> toggle (no active call)");
                    toggled |= ok;
                }
                else if (msg.StartsWith("HELLO", StringComparison.Ordinal))
                {
                    lastSent = 0;
                }
            }

            var state = SafeState(teams);
            if (toggled)
            {
                // Wait briefly for Teams to flip the label so the device updates fast.
                var deadline = Environment.TickCount64 + ToggleWaitMs;
                var previous = state;
                while (Running && Environment.TickCount64 < deadline)
                {
                    Thread.Sleep((int)ToggleStepMs);
                    state = SafeState(teams);
                    if (state != previous)
                        break;
                }
            }

            now = Environment.TickCount64;
            if (state != lastState)
            {
                Log($"Teams: {state}");
                lastState = state;
                lastSent = 0;
            }
            if (now - lastSent >= HeartbeatMs)
            {
                device.Send($"STATE {state}");
                lastSent = now;
            }

            Thread.Sleep((int)PollCachedMs);
        }
    }

    static string SafeState(TeamsMic teams)
    {
        try
        {
            return teams.State();
        }
        catch (Exception ex)
        {
            Log($"Teams query failed: {ex.Message}");
            return "NOCALL";
        }
    }

    enum ArgParse { Ok, Help, Error }

    static ArgParse TryParse(string[] args, out string? port, out bool noDevice, out bool dump)
    {
        port = null;
        noDevice = false;
        dump = false;

        for (var i = 0; i < args.Length; i++)
        {
            switch (args[i])
            {
                case "--port":
                    if (i + 1 >= args.Length)
                    {
                        Console.Error.WriteLine("Missing value for --port. Example: --port COM7");
                        PrintHelp();
                        return ArgParse.Error;
                    }
                    port = args[++i];
                    break;
                case "--no-device":
                    noDevice = true;
                    break;
                case "--dump":
                    dump = true;
                    break;
                case "--help":
                case "-h":
                case "/?":
                    PrintHelp();
                    return ArgParse.Help;
                default:
                    Console.Error.WriteLine($"Unknown argument: {args[i]}");
                    PrintHelp();
                    return ArgParse.Error;
            }
        }
        return ArgParse.Ok;
    }

    static void PrintHelp()
    {
        Console.WriteLine(
            """
            TeamsMuteBridge — ESP32-C6 touch mute button <-> Microsoft Teams

              TeamsMuteBridge.exe
              TeamsMuteBridge.exe --port COM7
              TeamsMuteBridge.exe --no-device
              TeamsMuteBridge.exe --dump

            --port        COM port of the device (default: auto-detect Espressif USB VID 303A)
            --no-device   run without the device, just print Teams state
            --dump        list buttons in Teams windows and exit
            """);
    }
}
