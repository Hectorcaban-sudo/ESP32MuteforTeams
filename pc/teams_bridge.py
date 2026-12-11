"""
teams_bridge.py — links the ESP32-C6 touch mute button to the mic on Windows.

Two modes
---------
  --mode teams  (default)  Mutes/unmutes you inside Microsoft Teams only, and keeps
                           Teams' own on-screen mic indicator correct for everyone on
                           the call. Uses Windows UI Automation (the accessibility
                           interface screen readers use), because Microsoft retired
                           Teams' local third-party API (ws://localhost:8124) on
                           30 June 2026. Teams needn't be focused; no keystrokes sent.
  --mode os                Mutes/unmutes the Windows default microphone itself — the
                           same master mute as the Settings > Sound screen — via the
                           Core Audio API. Works with every app (Teams, Zoom, Meet,
                           Discord), and reflects changes made from the Sound panel or
                           a mic-mute key. Note: Teams' own mic icon won't match, so
                           other people may not see you as muted in Teams.

  device  --"TOGGLE"-->  this script  -->  Teams mic button  /  Windows mic mute
  device  <--"STATE MUTED/UNMUTED/NOCALL/NOTEAMS"--  this script (on change + every 1 s)
          (os mode only ever sends MUTED / UNMUTED — the mic always exists)

Usage
-----
  pip install -r requirements.txt
  python teams_bridge.py                 # Teams mode, auto-detect the COM port
  python teams_bridge.py --mode os       # mute the Windows microphone instead
  python teams_bridge.py --port COM7     # pick the port yourself
  python teams_bridge.py --no-device     # no device: just print the mic state
  python teams_bridge.py --test-usb      # check the USB link, screen and touch
  python teams_bridge.py --dump          # list Teams buttons (teams mode matching)

Teams' accessibility tree isn't a published API. If a Teams update renames the
button (or your Teams is in another language), run --dump during a call and edit
MIC_AUTOMATION_IDS / MIC_NAME_RE / MUTED_NAME_RE below.
"""

from __future__ import annotations

import argparse
import queue
import re
import sys
import threading
import time

# ---------------------------------------------------------------------------
# Matching rules — edit these if Teams changes or uses another language.
# ---------------------------------------------------------------------------
TEAMS_PROCESS_NAMES = {"ms-teams.exe", "teams.exe"}

# DOM id of the mic button in new Teams (exposed as UIA AutomationId).
MIC_AUTOMATION_IDS = {"microphone-button", "mic-button", "toggle-mute"}

# Fallback: match the button by its accessible name.
# Matches e.g. "Mute mic (Ctrl+Shift+M)", "Unmute mic", "Mute (Ctrl+Shift+M)".
MIC_NAME_RE = re.compile(
    r"^\s*(un)?mute\b.*(mic|microphone|ctrl\s*\+\s*shift\s*\+\s*m)", re.IGNORECASE
)
# If the button's name matches this, the mic is currently MUTED
# (the button offers to unmute).
MUTED_NAME_RE = re.compile(r"^\s*unmute\b", re.IGNORECASE)
# Used only when the label doesn't say Mute/Unmute but the button is a toggle
# (aria-pressed). Flip this if the device shows the opposite of Teams.
TOGGLE_ON_MEANS_MUTED = False
UIA_TogglePatternId = 10015

VID_ESPRESSIF = 0x303A
POLL_CACHED_S = 0.25     # re-read the known button this often
POLL_SEARCH_S = 1.5      # look for the button this often when not in a call
HEARTBEAT_S = 1.0        # resend state to the device at least this often

# UIA constants (avoid depending on library enum names)
UIA_ControlTypePropertyId = 30003
UIA_ButtonControlTypeId = 50000
TreeScope_Descendants = 4

# pyserial is needed by every mode (it talks to the device). The per-mode backend
# libraries are imported lazily so Teams-mode users don't need pycaw and OS-mode
# users don't need uiautomation.
try:
    import serial
    import serial.tools.list_ports
except ImportError as e:  # pragma: no cover
    sys.exit(f"Missing dependency ({e.name}). Run:  pip install -r requirements.txt")

auto = None     # uiautomation module (teams mode)
psutil = None   # psutil module (teams mode)


def _load_teams_deps() -> None:
    """Import the UI-Automation libraries on first use (teams mode only)."""
    global auto, psutil
    if auto is None:
        try:
            import psutil as _psutil
            import uiautomation as _auto
        except ImportError as e:
            sys.exit(f"Teams mode needs '{e.name}'. Run:  pip install -r requirements.txt"
                     "\n(or use --mode os, which doesn't need it).")
        auto, psutil = _auto, _psutil


def log(msg: str) -> None:
    print(time.strftime("%H:%M:%S"), msg, flush=True)


# ---------------------------------------------------------------------------
# Teams side
# ---------------------------------------------------------------------------
class TeamsMic:
    """Finds the Teams mic button via UI Automation and reads / toggles it."""

    name = "Teams"

    def __init__(self) -> None:
        _load_teams_deps()
        self._uia = auto._AutomationClient.instance().IUIAutomation
        self._btn_cond = self._uia.CreatePropertyCondition(
            UIA_ControlTypePropertyId, UIA_ButtonControlTypeId
        )
        self._button = None          # cached IUIAutomationElement
        self._last_search = 0.0

    # -- discovery ---------------------------------------------------------
    @staticmethod
    def teams_pids() -> set[int]:
        pids = set()
        for p in psutil.process_iter(["name"]):
            name = (p.info.get("name") or "").lower()
            if name in TEAMS_PROCESS_NAMES:
                pids.add(p.pid)
        return pids

    def teams_windows(self, pids: set[int]):
        root = auto.GetRootControl()
        wins = []
        for w in root.GetChildren():
            try:
                if w.ProcessId in pids:
                    wins.append(w)
            except Exception:
                pass
        # Meeting windows first: their titles usually aren't just "... | Microsoft Teams".
        wins.sort(key=lambda w: "microsoft teams" in (w.Name or "").lower())
        return wins

    def iter_buttons(self, window):
        try:
            arr = window.Element.FindAll(TreeScope_Descendants, self._btn_cond)
        except Exception:
            return
        for i in range(arr.Length):
            el = arr.GetElement(i)
            try:
                yield el, el.CurrentName or "", el.CurrentAutomationId or ""
            except Exception:
                continue

    @staticmethod
    def is_mic_button(name: str, aid: str) -> bool:
        return aid.lower() in MIC_AUTOMATION_IDS or bool(MIC_NAME_RE.search(name))

    def find_button(self, pids: set[int]):
        for win in self.teams_windows(pids):
            for el, name, aid in self.iter_buttons(win):
                if self.is_mic_button(name, aid):
                    return el
        return None

    # -- state -------------------------------------------------------------
    @staticmethod
    def _toggle_state(el) -> int | None:
        """0 = off, 1 = on, None = not a toggle button."""
        try:
            pat = auto.Control.CreateControlFromElement(el).GetPattern(UIA_TogglePatternId)
            return int(pat.ToggleState) if pat else None
        except Exception:
            return None

    @classmethod
    def _muted_from_element(cls, el) -> bool | None:
        name = el.CurrentName or ""
        if MUTED_NAME_RE.search(name):
            return True
        if re.match(r"^\s*mute\b", name, re.IGNORECASE):
            return False
        ts = cls._toggle_state(el)
        if ts in (0, 1):
            return (ts == 1) == TOGGLE_ON_MEANS_MUTED
        return None

    def state(self) -> str:
        """Returns MUTED, UNMUTED, NOCALL or NOTEAMS."""
        if self._button is not None:
            try:
                muted = self._muted_from_element(self._button)
                if muted is not None:
                    return "MUTED" if muted else "UNMUTED"
            except Exception:
                pass
            self._button = None  # stale (call ended / window closed)

        pids = self.teams_pids()
        if not pids:
            return "NOTEAMS"

        now = time.monotonic()
        if now - self._last_search < POLL_SEARCH_S:
            return "NOCALL"
        self._last_search = now
        self._button = self.find_button(pids)
        if self._button is None:
            return "NOCALL"
        try:
            muted = self._muted_from_element(self._button)
        except Exception:
            muted = None
        if muted is None:
            self._button = None
            return "NOCALL"
        log(f"Found Teams mic button: {self._button.CurrentName!r}")
        return "MUTED" if muted else "UNMUTED"

    def toggle(self) -> bool:
        if self._button is None:
            return False
        ctrl = auto.Control.CreateControlFromElement(self._button)
        try:
            ctrl.GetInvokePattern().Invoke(waitTime=0)
            return True
        except Exception:
            pass
        try:
            ctrl.GetTogglePattern().Toggle(waitTime=0)
            return True
        except Exception as e:
            log(f"Could not press the Teams mic button: {e}")
            return False

    # -- diagnostics -------------------------------------------------------
    def dump(self) -> None:
        pids = self.teams_pids()
        if not pids:
            print("Teams is not running.")
            return
        for win in self.teams_windows(pids):
            print(f"\n=== Window: {win.Name!r}  (pid {win.ProcessId}) ===")
            for el, name, aid in self.iter_buttons(win):
                mark = ""
                if self.is_mic_button(name, aid):
                    mark = f"  <-- MIC (toggle={self._toggle_state(el)}, read as muted={self._muted_from_element(el)})"
                print(f"  name={name!r:60} id={aid!r}{mark}")


# ---------------------------------------------------------------------------
# OS side — Windows default microphone master mute (Core Audio, via pycaw)
# ---------------------------------------------------------------------------
# Data-flow / role constants for IMMDeviceEnumerator.GetDefaultAudioEndpoint.
# eCapture = recording devices; eConsole = the default device the Sound screen shows.
# Change MIC_ROLE to 2 (eCommunications) to follow the separate "default
# communications device" instead, if your call mic differs from your default mic.
EDATAFLOW_CAPTURE = 1
MIC_ROLE = 0  # eConsole


class OsMic:
    """Reads / toggles the Windows default microphone's master mute (Core Audio)."""

    name = "OS mic"

    def __init__(self) -> None:
        import comtypes
        comtypes.CoInitialize()  # this thread will make the COM calls
        self._vol = None
        self._warned = False

    def _endpoint(self):
        """Resolve (and cache) the IAudioEndpointVolume for the default mic."""
        if self._vol is None:
            from ctypes import POINTER, cast
            from comtypes import CLSCTX_ALL, CoCreateInstance
            from pycaw.pycaw import IAudioEndpointVolume, IMMDeviceEnumerator
            from pycaw.constants import CLSID_MMDeviceEnumerator
            enumerator = CoCreateInstance(CLSID_MMDeviceEnumerator, IMMDeviceEnumerator, CLSCTX_ALL)
            device = enumerator.GetDefaultAudioEndpoint(EDATAFLOW_CAPTURE, MIC_ROLE)
            iface = device.Activate(IAudioEndpointVolume._iid_, CLSCTX_ALL, None)
            self._vol = cast(iface, POINTER(IAudioEndpointVolume))
        return self._vol

    def state(self):
        """Returns MUTED, UNMUTED, or None when there's no capture device."""
        for _ in range(2):  # retry once in case the default device just changed
            try:
                muted = self._endpoint().GetMute()
                self._warned = False
                return "MUTED" if muted else "UNMUTED"
            except Exception:
                self._vol = None  # stale handle (device unplugged / default switched)
        if not self._warned:
            log("No microphone found. Plug one in; the screen updates when it appears.")
            self._warned = True
        return None

    def toggle(self) -> bool:
        try:
            vol = self._endpoint()
            vol.SetMute(0 if vol.GetMute() else 1, None)
            return True
        except Exception as e:
            self._vol = None
            log(f"Could not change the microphone mute: {e}")
            return False


# ---------------------------------------------------------------------------
# Device side
# ---------------------------------------------------------------------------
class Device:
    def __init__(self, port: str | None) -> None:
        self.want_port = port
        self.ser: serial.Serial | None = None
        self.rx: queue.Queue[str] = queue.Queue()
        self._reader: threading.Thread | None = None
        self.last_error = ""

    @staticmethod
    def find_port() -> str | None:
        for p in serial.tools.list_ports.comports():
            if p.vid == VID_ESPRESSIF:
                return p.device
        return None

    def connected(self) -> bool:
        return self.ser is not None and self.ser.is_open

    def try_connect(self) -> bool:
        port = self.want_port or self.find_port()
        if not port:
            return False
        try:
            s = serial.Serial()
            s.port = port
            s.baudrate = 115200
            s.timeout = 0.2
            s.write_timeout = 0.5
            # Don't wiggle DTR/RTS — on the ESP32's USB Serial/JTAG that can reset the chip.
            s.dtr = False
            s.rts = False
            s.open()
        except serial.SerialException as e:
            self.last_error = str(e)
            return False
        self.ser = s
        self._reader = threading.Thread(target=self._read_loop, args=(s,), daemon=True)
        self._reader.start()
        log(f"Device connected on {port}")
        return True

    def _read_loop(self, s: serial.Serial) -> None:
        buf = b""
        while s.is_open:
            try:
                # Return as soon as anything arrives (read(64) would wait for 64 bytes or the timeout).
                chunk = s.read(s.in_waiting or 1)
            except (serial.SerialException, OSError, TypeError):
                break
            if not chunk:
                continue
            buf += chunk
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                text = line.decode("ascii", "ignore").strip()
                if text:
                    self.rx.put(text)
        self.rx.put("__DISCONNECTED__")

    def send(self, line: str) -> None:
        if not self.connected():
            return
        try:
            self.ser.write((line + "\n").encode("ascii"))
        except (serial.SerialException, OSError):
            self.close()

    def close(self) -> None:
        if self.ser is not None:
            try:
                self.ser.close()
            except Exception:
                pass
            log("Device disconnected")
        self.ser = None


# ---------------------------------------------------------------------------
# USB connection test
# ---------------------------------------------------------------------------
def test_usb(port: str | None, tap_timeout: float) -> bool:
    """Checks the USB link step by step. Doesn't touch Teams. Returns True if all passed."""
    results: list[tuple[str, bool, str]] = []

    def report(name: str, ok: bool, detail: str = "") -> None:
        results.append((name, ok, detail))
        print(f"  [{'PASS' if ok else 'FAIL'}] {name}" + (f" - {detail}" if detail else ""), flush=True)

    def wait_for(dev: Device, pred, timeout: float) -> str | None:
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            try:
                msg = dev.rx.get(timeout=max(0.01, end - time.monotonic()))
            except queue.Empty:
                return None
            if msg == "__DISCONNECTED__":
                return msg
            if pred(msg):
                return msg
        return None

    print("\nUSB connection test\n")

    # 1. Find the port
    ports = list(serial.tools.list_ports.comports())
    print("  COM ports on this PC:")
    for p in ports or []:
        tag = "  <-- ESP32 (Espressif)" if p.vid == VID_ESPRESSIF else ""
        vidpid = f"{p.vid:04X}:{p.pid:04X}" if p.vid is not None else "----:----"
        print(f"    {p.device:8} {vidpid}  {p.description}{tag}")
    if not ports:
        print("    (none)")
    target = port or Device.find_port()
    if not target:
        report("Find device", False,
               "no Espressif USB device found. Check the cable (some are charge-only), "
               "try another USB port, and make sure the firmware was flashed with "
               "'USB CDC On Boot: Enabled'.")
        return False
    report("Find device", True, target)

    # 2. Open it
    dev = Device(target)
    if not dev.try_connect():
        report("Open port", False,
               f"{dev.last_error or 'could not open'}. Another program probably has it open: "
               "close the Arduino Serial Monitor and any other copy of teams_bridge.py.")
        return False
    report("Open port", True)

    try:
        # 3. Handshake: is our firmware on the other end?
        time.sleep(0.2)
        while not dev.rx.empty():  # drop boot chatter
            dev.rx.get_nowait()
        dev.send("HELLO?")
        msg = wait_for(dev, lambda m: m.startswith("HELLO "), 2.0)
        if msg and msg != "__DISCONNECTED__":
            report("Firmware handshake", True, msg[6:])
        else:
            report("Firmware handshake", False,
                   "no reply. The port opened but the TeamsMuteButton firmware didn't answer. "
                   "Re-flash it, with 'USB CDC On Boot: Enabled'.")
            return False

        # 4. Round-trip time
        times = []
        for _ in range(10):
            t0 = time.perf_counter()
            dev.send("PING")
            if wait_for(dev, lambda m: m == "PONG", 1.0) == "PONG":
                times.append((time.perf_counter() - t0) * 1000)
        lost = 10 - len(times)
        if times:
            detail = f"avg {sum(times)/len(times):.1f} ms, max {max(times):.1f} ms, {lost}/10 lost"
        else:
            detail = "no replies"
        report("Ping x10", lost == 0, detail)

        # 5. Screen: step through every state (resent each second, like the real heartbeat)
        print("\n  Watch the screen. It should show each of these in turn:")
        for state, looks in [("UNMUTED", "green, LIVE"), ("MUTED", "red, MUTED"),
                             ("NOCALL", "grey, No call"), ("NOTEAMS", "grey, Teams not running")]:
            print(f"    {state:8} -> {looks}", flush=True)
            for _ in range(2):
                dev.send(f"STATE {state}")
                time.sleep(1.0)
        report("Sent screen states", dev.connected(), "check that the screen followed along")

        # 6. Touch: tap must arrive as TOGGLE
        print(f"\n  Tap the screen now (waiting up to {tap_timeout:.0f} s)...", flush=True)
        end = time.monotonic() + tap_timeout
        got = None
        while time.monotonic() < end and got is None:
            dev.send("STATE UNMUTED")  # the device only accepts taps during a call
            got = wait_for(dev, lambda m: m == "TOGGLE", 1.0)
        if got == "TOGGLE":
            dev.send("STATE MUTED")  # confirm, so the device clears its "pending" ring
            report("Touch -> TOGGLE", True, "screen should now be red")
            time.sleep(1.5)
        else:
            report("Touch -> TOGGLE", False,
                   "no tap received. If the screen showed the white ring the tap was seen but "
                   "didn't reach the PC; if not, the touch panel isn't responding.")
    finally:
        dev.close()

    passed = all(ok for _, ok, _ in results)
    print("\n  " + ("All USB checks passed." if passed else "Some checks failed - see above."))
    print("  (The screen returns to 'Waiting for PC app' about 4 s after this test ends.)\n")
    return passed


# ---------------------------------------------------------------------------
def run(backend, port: str | None, no_device: bool) -> None:
    dev = Device(port)
    last_state = None
    last_sent = 0.0
    last_connect_try = 0.0
    log(f"{backend.name} mute bridge running. Ctrl+C to stop.")

    while True:
        now = time.monotonic()

        if not no_device and not dev.connected() and now - last_connect_try > 2:
            last_connect_try = now
            if dev.try_connect():
                last_sent = 0  # push state immediately

        # Handle messages from the device.
        toggled = False
        while True:
            try:
                msg = dev.rx.get_nowait()
            except queue.Empty:
                break
            if msg == "__DISCONNECTED__":
                dev.close()
            elif msg == "TOGGLE":
                ok = backend.toggle()
                log("Tap -> toggle" + ("" if ok else " (failed)"))
                toggled = toggled or ok
            elif msg.startswith("HELLO"):
                last_sent = 0

        state = backend.state()
        if state is not None and toggled:  # re-poll so the screen flips fast
            deadline = time.monotonic() + 1.0
            prev = state
            while time.monotonic() < deadline:
                time.sleep(0.08)
                state = backend.state()
                if state != prev:
                    break

        if state is not None:  # None = nothing to report (e.g. no mic); keep last
            if state != last_state:
                log(f"{backend.name}: {state}")
                last_state = state
                last_sent = 0
            if now - last_sent >= HEARTBEAT_S:
                dev.send(f"STATE {state}")
                last_sent = now

        time.sleep(POLL_CACHED_S)


def main() -> None:
    ap = argparse.ArgumentParser(description="ESP32-C6 touch mute button <-> Teams or the Windows mic")
    ap.add_argument("--mode", choices=["teams", "os"], default="teams",
                    help="teams: mute inside Microsoft Teams (default). os: mute the Windows microphone.")
    ap.add_argument("--port", help="COM port of the device (default: auto-detect Espressif USB)")
    ap.add_argument("--no-device", action="store_true", help="run without the device, just print the mic state")
    ap.add_argument("--dump", action="store_true", help="list buttons in Teams windows and exit (teams mode)")
    ap.add_argument("--test-usb", action="store_true",
                    help="test the USB link to the device (handshake, ping, screen, touch) and exit")
    ap.add_argument("--tap-timeout", type=float, default=20,
                    help="seconds to wait for a tap during --test-usb (default 20)")
    args = ap.parse_args()

    if args.test_usb:  # pure USB test, works on any OS
        sys.exit(0 if test_usb(args.port, args.tap_timeout) else 1)

    if sys.platform != "win32":
        sys.exit("This script runs on Windows.")

    if args.dump:
        TeamsMic().dump()
        return

    backend = OsMic() if args.mode == "os" else TeamsMic()
    try:
        run(backend, args.port, args.no_device)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
