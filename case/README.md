# Tilting monitor mount

![Mount mockup](case_mockup.png)

The mount is two printed parts joined by a tilt hinge. It clips onto the bottom edge of your monitor, and the device hangs below it with the screen facing you. **Loosen the screw, tilt the case to the angle you want, then tighten the screw.**

| File | Part |
|---|---|
| `mount_clip.stl` | The clip that hooks over the monitor edge. It has three hinge prongs and a pocket for the M5 nut |
| `mount_case.stl` | The case that holds the board. It has two hinge prongs |
| `monitor_clip_case.scad` | The editable model ([OpenSCAD](https://openscad.org), free) |

### Hardware

You need **one M5 × 25 mm bolt and one M5 nut**. A GoPro thumbscrew also works and is easier to turn by hand. The hinge uses GoPro's standard dimensions, so the case also fits any GoPro mount or swivel adapter. For example, a GoPro swivel adapter would let it turn side to side as well.

### Features
- **Tilt range:** about 90° each way. I checked the model for collisions at every 30° step from −90° to +90°. Tilting forward (positive angles) points the screen up toward your eyes.
- **Back is open.** The header pins, the TF card slot, and the board's BOOT/RST buttons all stay reachable. Jumper wires can push straight onto the headers.
- **USB-C points down,** so the cable drops to the desk.
- **The board snaps in from behind.** Four flexible tabs catch the edges of the circuit board. To remove it, pry the tabs outward.
- **Small side holes** let you press BOOT/RST with a paperclip.
- **Size:** at 0° the device hangs about **70 mm below the monitor's bottom edge**, about 20 mm more than the one-piece version because of the hinge. Tilting it forward makes it hang less low.

## Before you print: measure two things

Open `monitor_clip_case.scad` and set these at the top:

| Setting | What to measure | Default |
|---|---|---|
| `monitor_t` | How thick the monitor's bottom edge is front-to-back, about 10 mm up from the bottom | 15 mm |
| `stack` | On the board: from the front of the screen glass to the back of the circuit board. Don't include the parts mounted on the back | 5.0 mm |

Also check `front_lip_h`. The front lip sits in front of the monitor's bottom bezel, so keep it shorter than that bezel, or it will cover the edge of your picture.

If the clip is too loose, raise `grip`. If it's too tight, lower it.

To export the parts:
1. Set `part = "clip"`, press **Render (F6)**, and use **File → Export → STL**.
2. Repeat with `part = "case"`.

`part = "assembly"` shows a preview with a mock monitor. Change `tilt` to see other angles.

The STLs in this folder use the default values.

## Printing

- Print both parts **lying on their front face** (the screen side). They need no supports.
- **PETG is recommended,** because the snap tabs and the clip arm have to flex. PLA works too: use 0.2 mm layers and 3 walls.
- Do a test print of the clip first. Every monitor edge is different.
- To assemble:
  1. Press the M5 nut into the hex pocket on the clip.
  2. Slide the case's two prongs between the clip's three prongs.
  3. Put the bolt through and tighten it until the angle holds.

## Firmware

The board sits upside down compared with how it ships. If the screen is upside down in the case, set `#define SCREEN_FLIP 1` near the top of `TeamsMuteButton.ino` and upload again. Touch needs no change, because a tap anywhere on the screen toggles mute.

## Accuracy

The board outline (44.5 × 24.6 mm) is from a retailer listing. I couldn't get Waveshare's own dimension drawing. The header positions, button positions and USB-C position were measured from Waveshare's pinout photo using the 2.54 mm pin pitch as a scale. They are accurate to about ±0.5 mm. Measure your board before printing a final version.
