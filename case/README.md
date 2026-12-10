# Monitor-clip case

![Case mockup](case_mockup.png)

This is a one-piece printed case. It clips onto the bottom edge of your monitor, and the device hangs just below it with the screen facing you.

- **Back is open.** The header pins, the TF card slot, and the board's BOOT/RST buttons all stay reachable. Jumper wires can push straight onto the headers.
- **USB-C points down,** so the cable drops to the desk. The clip sits on top of the case, which is why the port can't be on top.
- **The board snaps in from behind.** Four flexible tabs catch the edges of the circuit board. To remove it, pry the tabs outward.
- **Small side holes** let you press BOOT/RST with a paperclip.
- **Size:** about 34 × 21 × 75 mm overall. The case hangs about **50 mm below the monitor's bottom edge**, so check that your monitor sits at least that high above the desk.

## Before you print: measure two things

Open `monitor_clip_case.scad` in [OpenSCAD](https://openscad.org) (free) and set these at the top:

| Setting | What to measure | Default |
|---|---|---|
| `monitor_t` | How thick the monitor's bottom edge is front-to-back, about 10 mm up from the bottom | 15 mm |
| `stack` | On the board: from the front of the screen glass to the back of the circuit board. Don't include the parts mounted on the back | 5.0 mm |

Also check `front_lip_h`. The front lip sits in front of the monitor's bottom bezel, so keep it shorter than that bezel, or it will cover the edge of your picture.

If the clip is too loose, raise `grip`. If it's too tight, lower it. Then export with **Render (F6)** and **File → Export → STL**.

`monitor_clip_case.stl` in this folder uses the default values.

## Printing

- Lay the case **on its front face** (the screen side). It needs no supports.
- **PETG is recommended,** because the snap tabs and the clip arm have to flex. PLA works too: use 0.2 mm layers and 3 walls.
- Do a test print of the clip first. Every monitor edge is different.

## Firmware

The board sits upside down compared with how it ships. If the screen is upside down in the case, set `#define SCREEN_FLIP 1` near the top of `TeamsMuteButton.ino` and upload again. Touch needs no change, because a tap anywhere on the screen toggles mute.

## Accuracy

The board outline (44.5 × 24.6 mm) is from a retailer listing. I couldn't get Waveshare's own dimension drawing. The header positions, button positions and USB-C position were measured from Waveshare's pinout photo using the 2.54 mm pin pitch as a scale. They are accurate to about ±0.5 mm. Measure your board before printing a final version.
