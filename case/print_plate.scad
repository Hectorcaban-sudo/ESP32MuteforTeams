// print_plate.scad - print-ready layout for the Teams mute button monitor mount.
//
// Open this file in OpenSCAD (keep monitor_clip_case.scad in the same folder).
//   1. Set your measurements below (or in Window > Customizer).
//   2. Render (F6), then File > Export > Export as STL.
//   3. Slice. FRAME and CLIP need no supports. The TRAY prints standing up: its back,
//      sides and front are support-free, but turn on supports for the HINGE EAR only
//      (the small toothed tab at the top) — a "support on build plate" touching height
//      just below the ear is enough.
//
// Parts: TRAY (holds the board), FRAME (front bezel that clips on), CLIP (monitor hook).
// Assemble: drop the board into the tray, clip the frame over the front, then bolt the
// tray's hinge to the clip. Hardware: 1x M3 x 10 mm flat-head (countersunk) screw + 1x M3 nut.
// Material: PETG recommended (the frame and clip arm flex). PLA: 0.2 mm layers, 3 walls.

include <monitor_clip_case.scad>

/* [What to print] */
print_parts = "all"; // [all, tray, frame, clip]

/* [Your monitor - measure these] */
monitor_t = 15;      // thickness of the monitor's bottom edge, front to back (~10 mm up)
front_lip_h = 6;     // height of the clip's front lip (keep below your bezel height)
grip = 1.0;          // inward bump on the back arm (bigger = tighter grip)

/* [Your board - measure with calipers] */
stack = 5.0;         // front of the screen glass to the back of the PCB
clr = 0.3;           // clearance around the board

/* [Hinge] */
teeth = 24;          // 24 = a click every 15 deg, 36 = every 10, 0 = smooth friction

/* [Printer fit] */
hole_d = 3.4;        // bolt hole (raise if the M3 bolt won't go through)
nut_af = 5.6;        // nut pocket across flats (raise if the nut won't press in)
spacing = 7;         // gap between parts on the plate

/* [Hidden] */
part = "none";

// print heights (model Z range) -> length on the bed
tray_z0  = -wall;              tray_z1  = ax_z + hinge_r;
frame_z0 = -wall;             frame_z1 = pl + wall;
clip_z0  = ax_z - hinge_r;     clip_z1  = zf + back_arm_h + 3;
clip_d_total = clip_d + 1.2;

// TRAY: printed standing upright (back/sides/front vertical = support-free; the hinge
// ear at the top is the only part that wants support).
module tray_on_bed()  translate([0, 0, wall]) tray_part();
// FRAME: beveled front face on the bed, skirt pointing up.
module frame_on_bed() rotate([90, 0, 0]) translate([0, 0, -(frame_z0 + frame_z1) / 2]) frame_part();
// CLIP: left side on the bed (hinge ear flat), U-profile as flat layers.
module clip_on_bed()  translate([(clip_z0 + clip_z1) / 2, -clip_d_total / 2, clip_w / 2]) rotate([0, -90, 0]) clip_part();

clip_len = clip_z1 - clip_z0;

if (print_parts == "all") {
  translate([-(ow + spacing), 0, 0]) tray_on_bed();
  frame_on_bed();
  translate([ow/2 + clip_len/2 + spacing, 0, 0]) clip_on_bed();
} else if (print_parts == "tray")  tray_on_bed();
else if (print_parts == "frame") frame_on_bed();
else if (print_parts == "clip")  clip_on_bed();
