# Tilting monitor mount

![Mount mockup](case_mockup.png)

The mount is two printed parts joined by a tilt hinge. It clips onto the bottom edge of your monitor, and the device hangs below it with the screen facing you. To change the angle, loosen the bolt, tilt the case until it clicks into place, then tighten the bolt.

## Print it

1. Open **`print_plate.scad`** in [OpenSCAD](https://openscad.org) (free). Keep `monitor_clip_case.scad` in the same folder.
2. Enter your measurements (see the next section) at the top of the file, or in **Window → Customizer**.
3. Press **Render (F6)**, then use **File → Export → Export as STL**.
4. Slice and print. Both parts are already in print position, so **don't rotate them**, and **no supports are needed**.

![Print plate](print_plate_preview.png)

| File | What it is |
|---|---|
| `print_plate.scad` | **Start here.** Your settings, with both parts laid out ready to print |
| `monitor_clip_case.scad` | The model itself. Edit this only to change the design |
| `print_plate.stl` | Both parts with the default settings (15 mm monitor edge, 5 mm board) |
| `mount_case.stl`, `mount_clip.stl` | The same parts as separate files, already in print position |

### Print orientation
- **Case: face-down**, with the screen side on the bed.
- **Clip: on its left side,** with the hinge ear lying flat on the bed. The U-shaped arms then print in flat layers, which is the strongest way to print them, because they flex every time you clip the mount on.

I checked the exported plate for overhangs:
- **The clip has none.**
- **The case's only overhangs** are the 1 mm ledges on the snap tabs, the short bridges over the small holes and the nut pocket, the roof of the bolt hole, and the sides of the 0.8 mm hinge teeth. All of these print without supports.

### Material
- **PETG is recommended,** because the snap tabs and the clip arm have to flex.
- **PLA works too:** use 0.2 mm layers and 3 walls.

## Measure first

| Setting | What to measure | Default |
|---|---|---|
| `monitor_t` | How thick the monitor's bottom edge is front-to-back, about 10 mm up from the bottom | 15 mm |
| `stack` | On the board: from the front of the screen glass to the back of the circuit board. Don't include the parts mounted on the back | 5.0 mm |
| `front_lip_h` | Keep this below the height of your monitor's bottom bezel, or the lip will cover the edge of your picture | 6 mm |

Other settings in `print_plate.scad`:
- **`grip`:** raise it if the clip is loose on the monitor, lower it if it's too tight.
- **`clr`:** raise it if the board won't snap into the case.
- **`hole_d`, `nut_af`:** raise these if the bolt or nut won't fit.
- **`teeth`:** 24 gives a click every 15°, 36 every 10°, and 0 gives a smooth hinge held by friction only.

Print the clip on its own first (`print_parts = "clip"`) to check how it fits your monitor.

## Hardware and assembly

You need **one M5 × 12 mm bolt and one M5 nut**. A washer under the bolt head helps.

1. Press the nut into the hex pocket on the inside face of the case's hinge ear.
2. Put the two ears together, toothed faces touching.
3. Push the bolt through from the outside of the clip and tighten it.
4. To change the angle, loosen the bolt half a turn, tilt the case, and tighten it again.

## Features
- **Tilt range:** about 90° each way, clicking into place every 15°. Positive angles point the screen up toward your eyes.
- **Checked in the model:**
  - The case swings clear of the clip at every 30° step from −90° to +90°.
  - The teeth fit together at 0°, 15°, 30° and 45°, and collide halfway between steps. That collision is what makes the click.
- **Back is open.** The header pins, the TF card slot, and the board's BOOT/RST buttons stay reachable. Jumper wires can push straight onto the headers.
- **Hidden cable.** The board mounts USB-up, so the cable exits the top, passes through a slot in the clip floor, and runs up a channel behind the monitor — out of sight from the front. Snap-in nibs hold it in the channel; the cable needs a little slack where it leaves the case.
- **The board snaps in from behind.** Four flexible tabs catch the edges of the circuit board. To remove it, pry the tabs outward.
- **Size:** at 0° the device hangs about 70 mm below the monitor's bottom edge. Tilting it forward makes it hang less low.

## Firmware

Because the board mounts USB-up (so the cable can hide behind the monitor), it sits inverted, and `TeamsMuteButton.ino` now defaults to `#define SCREEN_FLIP 1` to match. If you mount the board USB-down instead, or the picture shows upside down, set it to 0 and upload again.

## Accuracy

The board outline (44.5 × 24.6 mm) is from a retailer listing. I couldn't get Waveshare's own dimension drawing. The header positions, button positions and USB-C position were measured from Waveshare's pinout photo using the 2.54 mm pin pitch as a scale. They are accurate to about ±0.5 mm. Measure your board before printing a final version.
