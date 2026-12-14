# Teams Mute Button — Waveshare ESP32-C6-Touch-LCD-1.47

A touch screen mic button for Microsoft Teams on Windows, connected over USB.

- **Tap the screen** to mute or unmute your mic in the current Teams call.
- **The screen follows Teams.** If you mute with the mouse, with Ctrl+Shift+M, or from the taskbar, the device updates within about a quarter second.
- Green **LIVE** = mic on · Red **MUTED** = mic off · Grey = no call, Teams closed, or PC app not running (the backlight dims).

```
[ESP32-C6 touch screen] ──USB-C (serial)──> bridge (Python or C#) ──Windows UI Automation──> Teams mic button
```

### Why a PC script is needed
- The ESP32-C6's USB port works only as a serial (COM) port. It can't act as a USB keyboard or headset, so a small program on the PC has to talk to Teams for it.
- Microsoft **retired Teams' local "third-party app API" on 30 June 2026**, the API that Stream Deck plugins and most DIY mute buttons used.
- So the bridge uses Windows UI Automation instead, the same accessibility interface screen readers use. It reads the label on the Teams mic button ("Mute mic" or "Unmute mic") and presses that button.
- Teams doesn't need to be in front, and no keystrokes are sent.

---

## 1. Flash the device (Arduino IDE)

1. Install **Arduino IDE 2.x**.
2. Go to **Boards Manager** and install **esp32 by Espressif Systems** (3.x).
3. Go to **Library Manager** and install **GFX Library for Arduino** by Moon On Our Nation. (Waveshare's examples use v1.5.9. If a newer version won't compile, install 1.5.9.)
4. Open `firmware/TeamsMuteButton/TeamsMuteButton.ino`.
5. In the **Tools** menu, set:
   - Board: **ESP32C6 Dev Module**
   - **USB CDC On Boot: Enabled** ← required
   - Flash Size: **8MB**
   - Port: the COM port that appears when you plug in the board
6. Click **Upload**. If the upload won't start, hold **BOOT**, tap **RESET**, release **BOOT**, then upload again.

When it boots, the screen shows a grey mic and the text **"Waiting for PC app"**.

## 2. Run the bridge on Windows

You need Python 3.10 or newer from python.org (tick "Add to PATH" during install).

```bat
cd pc
pip install -r requirements.txt
python teams_bridge.py
```

The bridge finds the board automatically by its Espressif USB ID. If it doesn't, run `python teams_bridge.py --port COM7` with your port number.

Join a Teams call. The device turns green or red. Tap it to toggle.

### Two modes: Teams mute vs Windows mic mute

By default the button mutes you **inside Teams**. You can instead have it mute the **Windows microphone itself** — the same master mute as the Settings → Sound screen:

```bat
python teams_bridge.py --mode os
```

| | `--mode teams` (default) | `--mode os` |
|---|---|---|
| What it mutes | Your mic in Teams only | The Windows default microphone, for every app |
| Works with Zoom, Meet, Discord | No | Yes |
| Teams' own mic icon stays correct | Yes | No — others may not see you as muted in Teams |
| Depends on Teams' UI (can break on a Teams update) | Yes | No |
| Reflects muting from the Sound panel / a mic key | — | Yes |
| Extra install | `uiautomation`, `psutil` | `pycaw` |

In OS mode the screen is only ever green (live) or red (muted); there's no "no call" state, because the microphone always exists. Pick OS mode if you want one hard mute button for every app; pick Teams mode if it matters that everyone on the call sees your Teams mic indicator match.

**Test the USB connection** (Teams isn't needed). Close the bridge and the Arduino Serial Monitor first, because only one program can use the COM port at a time:

```bat
python teams_bridge.py --test-usb
```

It runs these checks and marks each one PASS or FAIL, with a hint on what to fix:
1. **Find device:** lists the COM ports and picks out the ESP32.
2. **Open port:** fails if another program is using it.
3. **Firmware handshake:** checks that the TeamsMuteButton firmware answers and reports its version.
4. **Ping x10:** measures the round-trip time.
5. **Screen:** steps the device through green, red and both grey screens while you watch.
6. **Touch:** asks you to tap the screen and checks that the tap reaches the PC.

The exit code is 0 if everything passed. Use `--tap-timeout 60` to get longer to tap.

**Start automatically at login:**
1. Press Win+R, type `shell:startup`, and press Enter.
2. In the folder that opens, create a shortcut to `pc\start_hidden.vbs`.

The bridge then runs in the background with no window.

## 2b. Or run the C# bridge (no Python)

`pc/csharp` does the same job as `teams_bridge.py`. Same serial protocol, so the firmware does not change. Do not run both at once — they would fight over the COM port.

Install the [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0), then:

```bat
cd pc\csharp
dotnet run
```

`dotnet run -- --port COM7`, `dotnet run -- --no-device`, and `dotnet run -- --dump` match the Python flags. The matching rules are the constants at the top of `TeamsMic.cs`. You can also open `TeamsMuteBridge.sln` in Visual Studio.

**One exe, no console at login:**

```bat
cd pc\csharp
dotnet publish -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true
```

Press Win+R, type `shell:startup`, and create a shortcut to `pc\csharp\start_hidden.vbs`. That starts `TeamsMuteBridge.exe` in the background. The publish folder is not committed; build it on the PC that will run it.

## Case

`case/` has a printable three-part case that clips onto the bottom edge of your monitor: a tray that holds the board, a front bezel frame that clips on, and the monitor clip with a tilt hinge (clicks every 15°, locks with one M5 bolt). The back is closed but slotted so the header pins poke through and stay reachable, and the cable hides up behind the monitor.

To print it, open `case/print_plate.scad` in OpenSCAD, enter your measurements, and export the STL. See [case/README.md](case/README.md) for assembly and printing notes.

## 3. If the state is wrong or never shows

Teams' accessibility layout is not an official API, so a Teams update, or Teams in a language other than English, can change the button's label.

1. During a call, run `python teams_bridge.py --dump` (or `dotnet run -- --dump` from `pc\csharp`).
2. It lists every button in the Teams windows and marks the one it thinks is the mic with `<-- MIC`.
3. Edit the matching rules at the top of `teams_bridge.py`, or the constants at the top of `pc/csharp/TeamsMic.cs`:
   - `MIC_AUTOMATION_IDS` / `MIC_NAME_RE` (C#: `MicAutomationIds` / `MicNameRe`): how the mic button is found
   - `MUTED_NAME_RE` (C#: `MutedNameRe`): which label means "currently muted" (in German, for example, `^stummschaltung aufheben`)
   - `TOGGLE_ON_MEANS_MUTED` (C#: `ToggleOnMeansMuted`): flip this if the device shows the opposite of Teams

`python teams_bridge.py --no-device` (or `dotnet run -- --no-device`) tests the Teams detection without the board. It prints each state change.

## Notes
- Taps are ignored when there's no active call. While a tap is waiting for Teams to confirm, the button shows a white ring.
- If the PC stops sending updates for 4 seconds (bridge closed, PC asleep), the device goes back to "Waiting for PC app".
- Display pins and the JD9853 init sequence come from Waveshare's official examples (Apache-2.0).

### Serial protocol (newline-terminated)
| Direction | Message |
|---|---|
| PC → device | `STATE MUTED` · `STATE UNMUTED` · `STATE NOCALL` · `STATE NOTEAMS` (sent when the state changes, and every 1 s) |
| device → PC | `TOGGLE` (screen tapped) · `HELLO TeamsMuteButton 1.0` (on boot) |
