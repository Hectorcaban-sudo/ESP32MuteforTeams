// print_plate.scad - print-ready layout for the Teams mute button monitor mount
//
// Open this file in OpenSCAD (keep monitor_clip_case.scad in the same folder).
//   1. Set your measurements below (or in Window > Customizer).
//   2. Render (F6), then File > Export > Export as STL.
//   3. Slice: both parts are already in print orientation - the case on its front face,
//      the clip on its left side (hinge ear flat on the bed). No supports needed.
//
// Hardware: 1x M5 x 12 mm bolt + 1x M5 nut. Add a washer under the head if you have one.
// Material: PETG recommended (snap tabs and clip arm flex). PLA: 0.2 mm layers, 3 walls.

include <monitor_clip_case.scad>

/* [What to print] */
// Which parts go on the plate
print_parts = "both"; // [both, case, clip]

/* [Your monitor - measure these] */
// Thickness of the monitor's bottom edge, front to back, ~10 mm up (mm)
monitor_t = 15;
// Height of the front lip in front of the bezel - keep it below your bezel height (mm)
front_lip_h = 6;
// Inward bump on the back arm: bigger = tighter grip on the monitor (mm)
grip = 1.0;

/* [Your board - measure with calipers] */
// Front of the screen glass to the back of the circuit board, not counting parts on the back (mm)
stack = 5.0;
// Clearance around the board in its pocket (raise if it's too tight to snap in)
clr = 0.3;

/* [Hinge] */
// Radial teeth: 24 = a click every 15 degrees, 36 = every 10, 0 = smooth friction joint
teeth = 24;

/* [Printer fit] */
// Bolt hole: raise if the M5 bolt won't go through
hole_d = 5.3;
// Nut pocket across flats: raise if the nut won't press in
nut_af = 8.2;
// Space between the two parts on the plate (mm)
spacing = 8;

/* [Hidden] */
part = "none";   // stop the model file from drawing its own preview

// Each part's height range in the model (Z) - becomes its length on the bed.
case_z0 = -wall;                        case_z1 = ax_z + hinge_r;
clip_z0 = ax_z - hinge_r;               clip_z1 = zf + back_arm_h + 3;
clip_d_total = clip_d + 1.2;            // clip depth incl. the lead-in flare

// CASE: front face (model Y = 0) on the bed, centred on its height range.
module case_on_bed() rotate([90, 0, 0]) translate([0, 0, -(case_z0 + case_z1) / 2]) case_part();
// CLIP: left side (model X = -clip_w/2, where the hinge ear is) on the bed, so the
// U-shaped profile and the ear print as flat layers - strongest for the flexing arm.
module clip_on_bed()
  translate([(clip_z0 + clip_z1) / 2, -clip_d_total / 2, clip_w / 2]) rotate([0, -90, 0]) clip_part();

case_len = case_z1 - case_z0;           // along bed Y
clip_len = clip_z1 - clip_z0;           // along bed X

if (print_parts == "both") {
  translate([-(ow / 2 + spacing / 2), 0, 0]) case_on_bed();
  translate([clip_len / 2 + spacing / 2, 0, 0]) clip_on_bed();
} else if (print_parts == "case") {
  case_on_bed();
} else if (print_parts == "clip") {
  clip_on_bed();
}
