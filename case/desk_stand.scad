// desk_stand.scad - desk stand for the Teams mute button.
//
// Uses the SAME case and the same toothed tilt hinge as the monitor clip, so one printed
// case moves between the clip and this stand (just swap the M5 bolt).
// The case hangs from the hinge beside a side post; the back stays open for the pins and
// the USB-C cable leaves from the bottom of the case.
//
// Print: lay the stand on its LEFT side (the outer face of the post) - set part = "print".
// No supports. Hardware: M5 x 16 bolt + M5 nut (the nut goes in the case, as on the clip).
// Keep monitor_clip_case.scad in the same folder.

include <monitor_clip_case.scad>

/* [Stand] */
// Height of the hinge above the desk (mm). Lower = more compact, but leave room for the cable
hinge_height = 78;
// Post thickness (mm)
post_t = 4.0;
// Base plate thickness (mm)
base_t = 4.0;
// How far the base reaches in front of the hinge (mm) - the case leans forward over it
base_front = 45;
// How far the base reaches behind the hinge (mm)
base_back = 28;
// Base width to the right of the post (mm)
base_w = 40;
// Recesses for stick-on rubber feet (diameter, depth); 0 = none
foot_d = 10;  foot_h = 1.0;

/* [Preview] */
tilt = 45;
stand_part = "assembly"; // [assembly, stand, print]

/* [Hidden] */
part = "none";
post_x0  = -ow/2 - 1 - post_t;                  // post outer face (1 mm clear of the case side)
desk_z   = ax_z - hinge_height;                   // desk level in model coordinates
base_y0  = hinge_y - base_front;
base_y1  = hinge_y + base_back;

module stand_part() {
  difference() {
    union() {
      // hub: from the post's outer face to the toothed face, round so the case clears it
      translate([post_x0, hinge_y, ax_z]) rotate([0, 90, 0]) cylinder(r = hinge_r, h = mesh_x - post_x0);
      serration(mesh_x, +1, 0);
      // side post: tapers from the hub down to a long foot on the base
      hull() {
        translate([post_x0, hinge_y, ax_z]) rotate([0, 90, 0]) cylinder(r = hinge_r, h = post_t);
        translate([post_x0, base_y0 + 8, desk_z]) cube([post_t, base_y1 - base_y0 - 8, base_t]);
      }
      // base plate (starts flush with the post's outer face so the stand prints on that face)
      translate([post_x0, base_y0, desk_z]) cube([base_w + post_t, base_y1 - base_y0, base_t]);
      // fillet between post and base
      // (kept inside the post's taper so its ends don't overhang when printed)
      translate([post_x0 + post_t, base_y0 + 16, desk_z + base_t])
        hull() { cube([0.01, base_y1 - base_y0 - 24, 6]); cube([6, base_y1 - base_y0 - 24, 0.01]); }
    }
    bolt_hole();
    // rubber-foot recesses under the base corners
    if (foot_d > 0)
      for (x = [post_x0 + foot_d/2 + 2, post_x0 + post_t + base_w - foot_d/2 - 2],
           y = [base_y0 + foot_d/2 + 2, base_y1 - foot_d/2 - 2])
        translate([x, y, desk_z - 0.01]) cylinder(d = foot_d, h = foot_h + 0.01);
  }
}

module stand_bolt() color([0.55, 0.55, 0.6]) translate([post_x0, hinge_y, ax_z]) rotate([0, 90, 0]) {
  cylinder(d = 4.9, h = 16);
  translate([0, 0, -3.5]) cylinder(d = 8.5, h = 3.5);
}

module desk() color([0.72, 0.62, 0.5]) translate([-90, -90, desk_z - 3]) cube([180, 160, 3]);

if (stand_part == "stand") {
  stand_part();
} else if (stand_part == "print") {
  // on its left side: post outer face (model X = post_x0) on the bed
  translate([0, 0, -post_x0]) rotate([0, -90, 0]) stand_part();
} else if (stand_part == "assembly") {
  desk();
  color([0.93, 0.93, 0.95]) stand_part();
  stand_bolt();
  tilted() { color([0.93, 0.93, 0.95]) case_part(); mock_board(); mock_cable(); }
} else if (stand_part == "section") {
  intersection() {
    union() { desk(); color([0.93, 0.93, 0.95]) stand_part();
              tilted() { color([0.93, 0.93, 0.95]) case_part(); mock_board(); } }
    translate([case_ear_x + 2, -150, -150]) cube([200, 300, 400]);
  }
}
