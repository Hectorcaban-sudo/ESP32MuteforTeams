using System.IO.Ports;
using System.Management;
using System.Text;
using System.Text.RegularExpressions;

namespace TeamsMuteBridge;

/// <summary>
/// USB serial link to the ESP32-C6. DTR and RTS stay low so opening the port
/// does not reset the chip (USB Serial/JTAG treats those lines as reset/boot).
/// </summary>
internal sealed class SerialDevice : IDisposable
{
    public const string Disconnected = "__DISCONNECTED__";

    readonly string? _wantedPort;
    readonly Queue<string> _rx = new();
    readonly object _gate = new();

    SerialPort? _port;
    Thread? _reader;
    volatile bool _run;

    public SerialDevice(string? wantedPort) => _wantedPort = wantedPort;

    public bool Connected
    {
        get { lock (_gate) return _port is { IsOpen: true }; }
    }

    public static string? FindEspressifPort()
    {
        var fromPorts = FindFromSerialPorts();
        return fromPorts ?? FindFromPnpEntities();
    }

    public bool TryConnect()
    {
        var portName = string.IsNullOrWhiteSpace(_wantedPort) ? FindEspressifPort() : _wantedPort;
        if (string.IsNullOrWhiteSpace(portName))
            return false;

        SerialPort? port = null;
        try
        {
            port = new SerialPort(portName, 115200)
            {
                DtrEnable = false,
                RtsEnable = false,
                Handshake = Handshake.None,
                ReadTimeout = 200,
                WriteTimeout = 500,
                Encoding = Encoding.ASCII,
                NewLine = "\n",
            };
            port.Open();
            // Apply again after open. Some drivers raise DTR as the handle is created.
            port.DtrEnable = false;
            port.RtsEnable = false;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException)
        {
            try { port?.Dispose(); } catch { /* open failed before the handle was usable */ }
            return false;
        }

        if (port is null)
            return false;

        lock (_gate)
        {
            _port = port;
            _run = true;
        }

        _reader = new Thread(ReadLoop) { IsBackground = true, Name = "serial-rx" };
        _reader.Start();
        Program.Log($"Device connected on {portName}");
        return true;
    }

    public void Send(string line)
    {
        var failed = false;
        lock (_gate)
        {
            if (_port is not { IsOpen: true })
                return;
            try
            {
                _port.Write(line + "\n");
            }
            catch (Exception ex) when (ex is IOException or InvalidOperationException or TimeoutException)
            {
                failed = true;
            }
        }
        if (failed)
            Close();
    }

    public bool TryRead(out string message)
    {
        lock (_rx)
        {
            if (_rx.Count == 0)
            {
                message = "";
                return false;
            }
            message = _rx.Dequeue();
            return true;
        }
    }

    public void Close()
    {
        SerialPort? port;
        lock (_gate)
        {
            _run = false;
            port = _port;
            _port = null;
        }
        if (port is null)
            return;
        try { port.Close(); }
        catch { /* already closed */ }
        try { port.Dispose(); }
        catch { /* already disposed */ }
        Program.Log("Device disconnected");
    }

    public void Dispose() => Close();

    void ReadLoop()
    {
        var pending = new StringBuilder();
        var buf = new byte[64];
        while (_run)
        {
            SerialPort? port;
            lock (_gate) port = _port;
            if (port is null || !port.IsOpen)
                break;

            int read;
            try
            {
                read = port.Read(buf, 0, buf.Length);
            }
            catch (TimeoutException)
            {
                continue;
            }
            catch (Exception)
            {
                break;
            }

            if (read <= 0)
                continue;

            pending.Append(Encoding.ASCII.GetString(buf, 0, read));
            Drain(pending);
        }

        Enqueue(Disconnected);
    }

    void Drain(StringBuilder pending)
    {
        while (true)
        {
            var text = pending.ToString();
            var nl = text.IndexOf('\n');
            if (nl < 0)
                break;
            var line = text[..nl].Trim('\r', ' ', '\t');
            pending.Remove(0, nl + 1);
            if (line.Length > 0)
                Enqueue(line);
        }
    }

    void Enqueue(string message)
    {
        lock (_rx) _rx.Enqueue(message);
    }

    static string? FindFromSerialPorts()
    {
        try
        {
            using var searcher = new ManagementObjectSearcher(
                "SELECT DeviceID, PNPDeviceID FROM Win32_SerialPort");
            using var results = searcher.Get();
            foreach (var raw in results)
            {
                using var mo = (ManagementObject)raw;
                var pnp = ((string?)mo["PNPDeviceID"] ?? "").ToUpperInvariant();
                if (!pnp.Contains("VID_303A"))
                    continue;
                var id = (string?)mo["DeviceID"];
                if (!string.IsNullOrWhiteSpace(id))
                    return id;
            }
        }
        catch (Exception)
        {
            return null;
        }
        return null;
    }

    static string? FindFromPnpEntities()
    {
        try
        {
            using var searcher = new ManagementObjectSearcher(
                "SELECT Name FROM Win32_PnPEntity WHERE PNPDeviceID LIKE '%VID_303A%'");
            using var results = searcher.Get();
            foreach (var raw in results)
            {
                using var mo = (ManagementObject)raw;
                var name = (string?)mo["Name"] ?? "";
                var match = Regex.Match(name, @"\((COM\d+)\)", RegexOptions.IgnoreCase);
                if (match.Success)
                    return match.Groups[1].Value;
            }
        }
        catch (Exception)
        {
            return null;
        }
        return null;
    }
}
