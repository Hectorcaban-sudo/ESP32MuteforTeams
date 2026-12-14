# Monitor-clip case

![Case mockup](case_mockup.png)

A three-part case that clips onto the bottom edge of your monitor, with the screen facing you and the cable hidden up behind the monitor.

| Part | What it is |
|---|---|
| `mount_tray.stl` | The tray that holds the board. Closed, **slotted back** — the header pins poke through two long slots, so it looks finished but the pins stay reachable |
| `mount_frame.stl` | The front bezel frame that clips over the tray and holds the board in |
| `mount_clip.stl` | The clip that hooks over the monitor's bottom edge, with the tilt hinge |
| `print_plate.scad` / `print_plate.stl` | All three parts laid out to print, and the editable model |
| `monitor_clip_case.scad` | The full model ([OpenSCAD](https://openscad.org), free) |

## How it goes together

1. **Drop the board into the tray**, screen facing out. It rests on four corner standoffs; the pins line up with the two slots in the back.
2. **Clip the front frame on.** It snaps over the tray front and holds the board in place.
3. **Bolt the tray to the clip** with one **M3 × 10 mm flat-head (countersunk) screw + M3 nut** (press the nut into the hex pocket on the tray's hinge ear first; the head sits flush in the countersink on the clip). 
4. **Hang it on the monitor** and route the USB cable up through the slot in the clip and the channel behind the monitor.

To change the tilt: loosen the bolt half a turn, tilt until it clicks (every 15°), re-tighten.

## Hidden cable

The board mounts **USB-up**, so the cable exits the top and runs up behind the monitor, out of sight from the front. Because the board is inverted, the firmware flips the display — `TeamsMuteButton.ino` defaults to `#define SCREEN_FLIP 1`. If you ever mount it USB-down, set it to 0.

## Before you print: measure two things

Open `print_plate.scad` (or `monitor_clip_case.scad`) and set:

| Setting | What to measure | Default |
|---|---|---|
| `monitor_t` | How thick the monitor's bottom edge is front-to-back, ~10 mm up | 15 mm |
| `stack` | On the board: front of the screen glass to the back of the circuit board | 5.0 mm |

Also check `front_lip_h` (keep below your bezel height). Other tunables: `grip` (clip tightness on the monitor), `clr` (board fit), `pin_slot_w` (slot width over the pins), `teeth` (0 for a smooth friction hinge).

## Printing

Lay the parts out with `print_plate.scad` (they're already oriented):

- **Frame and clip: no supports.** The clip prints on its side, the frame front-face-down.
- **Tray: prints standing upright.** The back, sides and front are support-free; turn on supports for the **hinge ear only** (the small toothed tab at the top) — "support on build plate", touching height just below the ear.
- **PETG recommended** (the frame and clip arm flex). PLA works at 0.2 mm layers, 3 walls.

Print the clip on its own first (`print_parts = "clip"`) to check the fit on your monitor.

## Accuracy

The board outline (44.5 × 24.6 mm) and the pin/USB/button positions are from Waveshare's outline and pinout photo, accurate to about ±0.5 mm. Measure your board before a final print.
