// Monitor-clip case for Waveshare ESP32-C6-Touch-LCD-1.47 (Teams mute button)
//
// One printed part. The board snaps in from the back (display facing out) and the
// back stays OPEN so the header pins, TF slot and BOOT/RST stay reachable.
// A U-clip on top hooks over the bottom edge of the monitor; the case hangs below it.
// The board is mounted USB-DOWN so the cable drops to the desk (firmware: MOUNTED_USB_DOWN 1).
//
// Print: lying on its FRONT face (the screen side), no supports. PETG recommended
// (the snap tabs and clip arm flex); PLA works with 0.2 mm layers, 3 walls.
//
// >>> MEASURE YOUR MONITOR: set monitor_t to the thickness of the monitor's bottom
// edge, front-to-back, about 10 mm up from the bottom. Then print a test.
//
// Coordinates: X = width (left/right as you face the screen), Y = depth (0 = front face,
// + goes back toward the wall), Z = up. Z = 0 is the bottom of the board pocket.

/* [Your monitor] */
monitor_t   = 15;    // bottom-edge thickness of the monitor (mm) - MEASURE THIS
front_lip_h = 6;     // how far the front lip rises in front of the bezel (keep < bezel height)
back_arm_h  = 22;    // how far the back arm reaches up behind the monitor
grip        = 1.0;   // inward bump on the back arm (bigger = tighter)
clip_w      = 34;    // width of the clip

/* [Board - from Waveshare outline; check with calipers] */
board_w   = 24.6;
board_l   = 44.5;
board_r   = 4.0;     // board corner radius
stack     = 5.0;     // front of glass -> back of PCB (not counting parts on the back)
clr       = 0.3;     // clearance around the board

/* [Case] */
wall        = 2.0;
lip_t       = 1.2;   // thickness of the rim in front of the glass
lip_overlap = 0.8;   // how far the rim overlaps the board edge
back_depth  = 4.5;   // side walls continue this far behind the PCB (protects parts)
clip_t      = 2.6;   // thickness of the clip lips / arm
floor_t     = 3.0;   // thickness of the clip floor that sits under the monitor

/* [Snap tabs] */
tab_t     = 1.0;     // flexing thickness
tab_len_z = 8;       // tab width along the side
catch_d   = 1.0;     // how far the catch reaches over the PCB edge (incl. clearance)
tab_z     = [14, 29];// tab positions from pocket bottom (avoid BOOT/RST at ~8 mm)

/* [Openings] */
usb_w = 12.5;  usb_h = 7.5;  // USB-C plug overmold opening (bottom wall)
usbc_z_on_pcb = 1.6;         // receptacle centre above PCB back
btn_from_usb  = 7.7;         // BOOT/RST side buttons, distance from USB end
part = "case";               // "case" for printing, "assembly" for the preview

$fn = 48;

// ---------- derived ----------
pw = board_w + 2*clr;
pl = board_l + 2*clr;
ow = pw + 2*wall;
pcb_back = lip_t + stack;          // Y of the PCB back face
depth    = pcb_back + back_depth;  // total shell depth
zf       = pl + wall + 1;          // top of the clip floor (monitor rests here)
clip_d   = 2*clip_t + monitor_t;   // clip depth (Y)

module rrect(w, h, r) { offset(r) offset(-r) square([w, h], center=true); }
// extrude a 2-D shape drawn in (X, Z) between Y = y0 and Y = y1
module xz(y0, y1) translate([0, y1, 0]) rotate([90, 0, 0]) linear_extrude(y1 - y0) children();

module shell() {
  difference() {
    // body
    xz(0, depth) translate([0, pl/2]) rrect(ow, pl + 2*wall, board_r + clr + wall);
    // board pocket (open at back)
    xz(lip_t, depth + 1) translate([0, pl/2]) rrect(pw, pl, board_r + clr);
    // screen window
    xz(-1, lip_t + 0.1) translate([0, pl/2])
      rrect(board_w - 2*lip_overlap, board_l - 2*lip_overlap, board_r - lip_overlap);
    // USB-C opening in the bottom wall (open to the back so the plug slides in)
    translate([-usb_w/2, pcb_back + usbc_z_on_pcb - usb_h/2, -wall - 1])
      cube([usb_w, depth, wall + 2]);
    // BOOT / RST pin-holes in both side walls
    for (s = [-1, 1])
      translate([s*(pw/2 + wall/2), pcb_back + 1.2, clr + btn_from_usb])
        cube([wall + 2, 2.4, 3.2], center=true);
    // snap tab slits + thinning
    for (s = [-1, 1], z = tab_z) {
      x_in = s*pw/2;
      // two slits
      for (dz = [-0.8, tab_len_z])
        translate([s > 0 ? x_in - 0.1 : x_in - wall - 0.1, lip_t + 0.3, z + dz])
          cube([wall + 0.2, depth, 0.8]);
      // thin the tab from the outside
      translate([s > 0 ? x_in + tab_t : x_in - wall - 0.1, lip_t + 0.3, z])
        cube([wall - tab_t + 0.1, depth, tab_len_z]);
    }
  }
  // catches: flat face holds the PCB back, ramp faces the back for snap-in
  for (s = [-1, 1], z = tab_z)
    translate([s*pw/2, 0, z])
      mirror([s < 0 ? 1 : 0, 0, 0])
        hull() {
          translate([-catch_d, pcb_back + 0.1, 0]) cube([catch_d, 0.01, tab_len_z]);
          translate([-0.01, pcb_back + 0.1 + 2.5, 0]) cube([0.01, 0.01, tab_len_z]);
        }
}

module clip() {
  // floor under the monitor's bottom edge
  translate([-clip_w/2, 0, pl]) cube([clip_w, clip_d, zf - pl]);
  // front lip (in front of the bezel)
  hull() {
    translate([-clip_w/2, 0, zf - 0.01]) cube([clip_w, clip_t, front_lip_h - 0.8]);
    translate([-clip_w/2, 0, zf]) cube([clip_w, clip_t - 0.8, front_lip_h]);   // chamfered top
  }
  // back arm (behind the monitor) with grip bump and lead-in
  yb = clip_t + monitor_t;
  translate([-clip_w/2, yb, zf - 0.01]) cube([clip_w, clip_t, back_arm_h]);
  translate([-clip_w/2, yb, zf + back_arm_h - 6]) rotate([0, 90, 0])
    cylinder(r = grip, h = clip_w, $fn = 24);
  hull() {  // flared lead-in at the top of the arm
    translate([-clip_w/2, yb, zf + back_arm_h - 0.01]) cube([clip_w, clip_t, 0.01]);
    translate([-clip_w/2, yb + 1.2, zf + back_arm_h + 3]) cube([clip_w, clip_t, 0.01]);
  }
  // fillets where the arms meet the floor
  for (y = [clip_t, yb]) {
    dir = (y == clip_t) ? 1 : -1;
    translate([-clip_w/2, y, zf]) rotate([0, 90, 0]) linear_extrude(clip_w)
      polygon([[0, 0], [0, dir*1.5], [-1.5, 0]]);
  }
}

module case_part() { union() { shell(); clip(); } }

// ---------------- preview-only mock parts ----------------
module mock_board() {
  // glass + LCD
  color([0.05, 0.05, 0.06]) xz(lip_t, pcb_back - 1.6) translate([0, pl/2])
    rrect(board_w, board_l, board_r);
  // lit screen (LIVE state), drawn from the firmware's coordinates (0.103 mm per pixel)
  translate([0, lip_t - 0.03, pl/2]) rotate([90, 0, 0]) {
    color([0.09, 0.64, 0.29]) linear_extrude(0.05) ui_live(0);
    color("white") translate([0, 0, 0.02]) linear_extrude(0.05) ui_live(1);
  }
  // PCB
  color([0.12, 0.12, 0.13]) xz(pcb_back - 1.6, pcb_back) translate([0, pl/2])
    rrect(board_w, board_l, board_r);
  // USB-C receptacle (bottom, on the back)
  color("silver") translate([-4.45, pcb_back, clr - 0.3]) cube([8.9, 3.2, 7.3]);
  // TF slot
  color("silver") translate([-6.5, pcb_back, clr + 8.5]) cube([13, 1.8, 6]);
  // headers (pins pointing back)
  for (s = [-1, 1]) {
    x = s * 8.89;
    color([0.08, 0.08, 0.08]) translate([x - 1.27, pcb_back, clr + 12.3 - 1.27])
      cube([2.54, 2.5, 10*2.54 + 2.54]);
    for (i = [0:10]) color("gold")
      translate([x - 0.32, pcb_back + 2.5, clr + 12.3 + i*2.54 - 0.32]) cube([0.64, 6, 0.64]);
  }
}

module ui_live(layer) {   // 2-D, origin = centre of a 172x320 px screen, Z up. layer 0 = green, 1 = white
  px = 0.103;
  function P(x, y) = [(x - 86) * px, (160 - y) * px];
  if (layer == 0) {
    translate(P(86, 140)) circle(72 * px);
    translate(P(0, 0) - [0, 8*px]) square([172*px, 8*px]);
    translate(P(0, 312) - [0, 8*px]) square([172*px, 8*px]);
  } else {
    translate(P(86, 140)) scale(px) mirror([0, 1, 0]) union() {
      translate([-14, -40]) offset(r = 13.9) offset(delta = -13.9) square([28, 50]);   // capsule
      difference() { translate([0, -4]) circle(28); translate([0, -4]) circle(23);
                     translate([-40, -44]) square([80, 40]); }                       // holder
      translate([-3, 24]) square([6, 12]);
      translate([-17, 34]) square([34, 6]);
    }
    translate(P(86, 262)) text("LIVE", size = 2.4, halign = "center", font = "Liberation Sans:style=Bold");
  }
}

module mock_monitor() {
  yb = clip_t;
  color([0.18, 0.18, 0.2]) translate([-60, yb, zf]) cube([120, monitor_t, 45]);
  color([0.03, 0.03, 0.05]) translate([-57, yb - 0.05, zf + 9]) cube([114, 0.1, 36]);  // panel
}

module mock_cable() {
  color([0.85, 0.85, 0.85]) translate([-5.5, pcb_back + usbc_z_on_pcb - 3, -wall - 16]) cube([11, 6, 16]);
  color([0.85, 0.85, 0.85]) translate([0, pcb_back + usbc_z_on_pcb, -wall - 30])
    cylinder(r = 2, h = 15);
}

if (part == "case") {
  case_part();
} else if (part == "showcase") {
  color([0.93, 0.93, 0.95]) case_part();
} else if (part == "assembly") {
  color([0.93, 0.93, 0.95]) case_part();
  mock_board();
  mock_monitor();
  mock_cable();
} else if (part == "section") {
  intersection() {
    union() { color([0.93, 0.93, 0.95]) case_part(); mock_board(); mock_monitor(); }
    translate([4, -50, -50]) cube([100, 200, 200]);
  }
}
