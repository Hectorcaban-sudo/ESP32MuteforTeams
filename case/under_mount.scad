// under_mount.scad - stick-on mount for the UNDERSIDE of the monitor.
//
// A flat plate sticks to the bottom surface of the monitor with double-sided mounting tape
// (3M VHB, or removable Command strips). The same case and toothed tilt hinge as the monitor
// clip hang below it - no front lip over the bezel, no arm behind the monitor, and it works
// with any monitor thickness. Line the plate's front edge up with the front of the monitor.
//
// Print: tape side DOWN on the bed (part = "print") so the taped face comes out flat and
// smooth. No supports. Hardware: M5 x 12 bolt + M5 nut (the nut goes in the case).
// Keep monitor_clip_case.scad in the same folder.

include <monitor_clip_case.scad>

/* [Plate] */
// Plate size: width (left-right) and depth (front-back) - more area = stronger hold (mm)
plate_w = 40;
plate_d = 30;
// Plate thickness (mm)
plate_t = 3.0;

/* [Preview] */
tilt = 30;
mount_part = "assembly"; // [assembly, plate, print, section]

/* [Hidden] */
part = "none";
plate_x0 = -plate_w / 2;                // centred over the case
plate_top = floor_b + plate_t;          // taped face (the monitor's underside sits here)

module plate_part() {
  difference() {
    union() {
      translate([plate_x0, 0, floor_b]) cube([plate_w, plate_d, plate_t]);
      knuckle(ear_x, clip_ear_t, floor_b, hinge_y - hinge_r, hinge_y + hinge_r);
      serration(mesh_x, +1, 0);
    }
    bolt_hole();
  }
}

module mock_under_monitor() {
  color([0.18, 0.18, 0.2]) translate([-60, 0, plate_top + 0.8]) cube([120, 24, 45]);
  color([0.03, 0.03, 0.05]) translate([-57, -0.05, plate_top + 0.8 + 9]) cube([114, 0.1, 34]);
  color([0.9, 0.35, 0.2]) translate([plate_x0 + 1, 1, plate_top]) cube([plate_w - 2, plate_d - 2, 0.8]);  // tape
}

if (mount_part == "plate") {
  plate_part();
} else if (mount_part == "print") {
  // tape side down: flip upside down so the taped face is on the bed
  translate([0, 0, plate_top]) rotate([180, 0, 0]) plate_part();
} else if (mount_part == "assembly") {
  mock_under_monitor();
  color([0.93, 0.93, 0.95]) plate_part();
  bolt();
  tilted() { color([0.93, 0.93, 0.95]) case_part(); mock_board(); mock_cable(); }
} else if (mount_part == "section") {
  intersection() {
    union() { mock_under_monitor(); color([0.93, 0.93, 0.95]) plate_part(); bolt();
              tilted() { color([0.93, 0.93, 0.95]) case_part(); mock_board(); } }
    translate([case_ear_x + 2, -150, -150]) cube([200, 300, 400]);
  }
}
