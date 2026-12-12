// Monitor-clip case for Waveshare ESP32-C6-Touch-LCD-1.47 (Teams mute button)
//
// Two printed parts joined by a tilt hinge:
//   CLIP - hooks over the bottom edge of the monitor, one hinge ear at its left end
//   CASE - holds the board, one hinge ear on top
// The hinge is a lap joint: one ear on the clip, one on the case, clamped by an M5 x 12 bolt
// and nut. Radial teeth on the touching faces lock the tilt in 15-degree steps.
// The board snaps in from the back (display facing out) and the back stays OPEN so the
// header pins, TF slot and BOOT/RST stay reachable. The board is mounted USB-DOWN so the
// cable drops to the desk (firmware: SCREEN_FLIP 1 if the picture is upside down).
//
// Print: use print_plate.scad - it lays the CASE on its front face and the CLIP on its
// left side (ear flat on the bed). No supports. PETG recommended (the snap tabs and clip
// arm flex); PLA works with 0.2 mm layers, 3 walls.
// Preview: part = "assembly" (change tilt to see other angles).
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
cable_d     = 4.5;   // cable channel width (fits a ~4 mm USB-C cable)

/* [Look] */
corner_r       = 8.0;  // outer corner radius - bigger = softer, more modern silhouette
front_bevel    = 1.7;  // how far the flat front face is inset from the body's widest edge
bevel_depth    = 2.2;  // depth (front-to-back) of the chamfer up to the full body width
screen_chamfer = 0.7;  // chamfer around the screen opening so the glass looks inset

/* [Snap tabs] */
tab_t     = 1.0;     // flexing thickness
tab_len_z = 8;       // tab width along the side
catch_d   = 1.0;     // how far the catch reaches over the PCB edge (incl. clearance)
tab_z     = [14, 29];// tab positions from pocket bottom (avoid BOOT/RST at ~8 mm)

/* [Tilt hinge] */
hinge_r     = 7.5;   // ear radius around the bolt
clip_ear_t  = 4.0;   // clip ear thickness (lies flat on the bed when printing)
case_ear_t  = 6.0;   // case ear thickness (holds the nut pocket)
hole_d      = 5.3;   // M5 bolt hole
hinge_clear = 1.5;   // clearance between each ear and the other part
nut_af      = 8.2;   // M5 nut across flats (+ clearance)
nut_h       = 4.2;   // nut pocket depth
teeth       = 24;    // radial teeth: 24 = a click every 15 degrees (0 = smooth friction joint)
tooth_h     = 0.8;   // tooth height at the rim
tooth_clear = 0.1;   // extra gap between the meshed tooth faces
tilt        = 30;    // PREVIEW ONLY: tilt angle shown in the assembly (+ = screen faces up)

/* [Openings] */
usb_w = 12.5;  usb_h = 7.5;  // USB-C plug overmold opening (bottom wall)
usbc_z_on_pcb = 1.6;         // receptacle centre above PCB back
btn_from_usb  = 7.7;         // BOOT/RST side buttons, distance from USB end
part = "case";               // "case", "clip", "assembly", "section" (print: use print_plate.scad)

$fn = 48;

// ---------- derived ----------
pw = board_w + 2*clr;
pl = board_l + 2*clr;
ow = pw + 2*wall;
pcb_back = lip_t + stack;          // Y of the PCB back face
depth    = pcb_back + back_depth;  // total shell depth
hinge_y  = hinge_r;                // hinge axis: knuckles flush with the front face
ax_z     = pl + wall + hinge_r + hinge_clear;      // hinge axis height
floor_b  = ax_z + hinge_r + hinge_clear;           // underside of the clip floor
zf       = floor_b + floor_t;                      // top of the clip floor (monitor rests here)
ear_x    = -clip_w / 2;                             // clip ear outer face = left side of the clip
mesh_x   = ear_x + clip_ear_t;                      // clip ear tooth-base face
case_ear_x = mesh_x + (teeth > 0 ? tooth_h + tooth_clear : 0);   // case ear tooth-base face
clip_d   = 2*clip_t + monitor_t;   // clip depth (Y)

module rrect(w, h, r) { offset(r) offset(-r) square([w, h], center=true); }
// extrude a 2-D shape drawn in (X, Z) between Y = y0 and Y = y1
module xz(y0, y1) translate([0, y1, 0]) rotate([90, 0, 0]) linear_extrude(y1 - y0) children();

// Outer body: a flat front face inset by front_bevel, chamfered back to the full
// width over bevel_depth, then straight to the back. Prints front-face-down; the
// chamfer's underside is ~40 deg from vertical, so it needs no supports.
module body_solid() {
  hull() {
    xz(0, 0.01) translate([0, pl/2])
      rrect(ow - 2*front_bevel, pl + 2*wall - 2*front_bevel, corner_r - front_bevel);
    xz(bevel_depth, depth) translate([0, pl/2]) rrect(ow, pl + 2*wall, corner_r);
  }
}

module shell() {
  difference() {
    body_solid();
    // board pocket (open at back)
    xz(lip_t, depth + 1) translate([0, pl/2]) rrect(pw, pl, board_r + clr);
    // screen window, chamfered at the front face so the glass sits recessed
    hull() {
      xz(-1, 0.01) translate([0, pl/2])
        rrect(board_w - 2*lip_overlap + 2*screen_chamfer,
              board_l - 2*lip_overlap + 2*screen_chamfer, board_r - lip_overlap + screen_chamfer);
      xz(lip_t - 0.01, lip_t + 0.1) translate([0, pl/2])
        rrect(board_w - 2*lip_overlap, board_l - 2*lip_overlap, board_r - lip_overlap);
    }
    // Board mounted USB-UP (flipped 180 deg in-plane) so the cable exits at the TOP and
    // runs up behind the monitor, hidden. Set firmware SCREEN_FLIP 1 to match.
    // USB-C opening in the TOP wall, at centre — clears the left-offset hinge.
    translate([0, 0, pl]) rotate([0, 180, 0])
      translate([-usb_w/2, pcb_back + usbc_z_on_pcb - usb_h/2, -wall - 1])
        cube([usb_w, depth, wall + 2]);
    // BOOT / RST pin-holes (follow the flipped board — now near the top)
    translate([0, 0, pl]) rotate([0, 180, 0])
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
  yb = clip_t + monitor_t;
  // floor under the monitor's bottom edge, with a cable slot at the back so the
  // cable can pass up from the case to behind the monitor
  difference() {
    translate([-clip_w/2, 0, floor_b]) cube([clip_w, clip_d, floor_t]);
    translate([-cable_d/2 - 0.75, yb - 1, floor_b - 1])
      cube([cable_d + 1.5, clip_d - (yb - 1) + 1, floor_t + 2]);
  }
  // cable channel up the back of the back arm (behind the monitor), with snap nibs
  translate([0, yb + clip_t, zf]) {
    for (sx = [-1, 1]) translate([sx*cable_d/2, -0.01, 0]) cube([1.2, 2.6, back_arm_h]);
    for (z = [6, back_arm_h - 6]) translate([-cable_d/2 - 0.3, 2.0, z]) cube([cable_d + 0.6, 0.8, 2.5]);
  }
  // front lip (in front of the bezel)
  hull() {
    translate([-clip_w/2, 0, zf - 0.01]) cube([clip_w, clip_t, front_lip_h - 0.8]);
    translate([-clip_w/2, 0, zf]) cube([clip_w, clip_t - 0.8, front_lip_h]);   // chamfered top
  }
  // back arm (behind the monitor) with grip bump and lead-in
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

// one knuckle: a plate (thickness t along X, starting at x0) from a base slab to the axis ring
module knuckle(x0, t, base_z, y0, y1) {
  hull() {
    translate([x0, y0, base_z - 0.01]) cube([t, y1 - y0, 0.02]);
    translate([x0, hinge_y, ax_z]) rotate([0, 90, 0]) cylinder(r = hinge_r, h = t);
  }
}
module bolt_hole() translate([-50, hinge_y, ax_z]) rotate([0, 90, 0]) cylinder(d = hole_d, h = 100);

function serr_pt(x0, dir, r, a, h) = [x0 + dir*h, hinge_y + r*cos(a), ax_z + r*sin(a)];
// Radial teeth on the plane X = x0, growing in direction dir (+1/-1). Tooth height grows
// with radius so mating teeth have constant-angle flanks and mesh at every step.
module serration(x0, dir, phase) {
  if (teeth > 0) {
    r_in = hole_d/2 + 0.8;  r_out = hinge_r - 0.4;  half = 180 / teeth;
    for (i = [0 : teeth - 1]) {
      a = i * 360 / teeth + phase;
      hull() for (q = [serr_pt(x0, dir, r_in, a - half, 0), serr_pt(x0, dir, r_in, a + half, 0),
                       serr_pt(x0, dir, r_out, a - half, 0), serr_pt(x0, dir, r_out, a + half, 0),
                       serr_pt(x0, dir, r_in, a, tooth_h * r_in / r_out), serr_pt(x0, dir, r_out, a, tooth_h)])
        translate(q) cube(0.01, center = true);
    }
  }
}

module clip_hinge() {
  difference() {
    union() {
      knuckle(ear_x, clip_ear_t, floor_b, hinge_y - hinge_r, hinge_y + hinge_r);
      serration(mesh_x, +1, 0);
    }
    bolt_hole();
  }
}

module case_hinge() {
  difference() {
    union() {
      knuckle(case_ear_x, case_ear_t, pl + wall, 0, depth);
      serration(case_ear_x, -1, 180 / teeth);   // half a tooth offset so they mesh at 0 deg
    }
    bolt_hole();
    // hex nut pocket in the inner face of the case ear
    // flat side up when printed face-down, so the pocket roof is a short bridge
    translate([case_ear_x + case_ear_t - nut_h, hinge_y, ax_z]) rotate([0, 90, 0])
      cylinder(r = nut_af / sqrt(3), h = nut_h + 1, $fn = 6);
  }
}

module case_part() { union() { shell(); case_hinge(); } }
module clip_part() { union() { clip(); clip_hinge(); } }
module tilted() translate([0, hinge_y, ax_z]) rotate([-tilt, 0, 0]) translate([0, -hinge_y, -ax_z]) children();
module bolt() color([0.55, 0.55, 0.6]) translate([ear_x, hinge_y, ax_z]) rotate([0, 90, 0]) {
  cylinder(d = 4.9, h = 12);                                            // M5 x 12
  translate([0, 0, -3.5]) cylinder(d = 8.5, h = 3.5);                   // head
  translate([0, 0, case_ear_x + case_ear_t - nut_h - ear_x]) rotate([0, 0, 30])
    cylinder(r = 8 / sqrt(3), h = 4, $fn = 6);                          // nut
}

// ---------------- preview-only mock parts ----------------
// flip = true models the board mounted USB-up: the components move to the top while
// the screen (corrected by firmware SCREEN_FLIP) stays upright.
module mock_board(flip = false) {
  // glass + LCD (symmetric)
  color([0.05, 0.05, 0.06]) xz(lip_t, pcb_back - 1.6) translate([0, pl/2])
    rrect(board_w, board_l, board_r);
  // lit screen (LIVE state) — always upright
  translate([0, lip_t - 0.03, pl/2]) rotate([90, 0, 0]) {
    color([0.09, 0.64, 0.29]) linear_extrude(0.05) ui_live(0);
    color("white") translate([0, 0, 0.02]) linear_extrude(0.05) ui_live(1);
  }
  // PCB (symmetric)
  color([0.12, 0.12, 0.13]) xz(pcb_back - 1.6, pcb_back) translate([0, pl/2])
    rrect(board_w, board_l, board_r);
  // components — at the top when mounted USB-up
  translate(flip ? [0, 0, pl] : [0, 0, 0]) rotate(flip ? [0, 180, 0] : [0, 0, 0]) {
    color("silver") translate([-4.45, pcb_back, clr - 0.3]) cube([8.9, 3.2, 7.3]);   // USB-C
    color("silver") translate([-6.5, pcb_back, clr + 8.5]) cube([13, 1.8, 6]);       // TF slot
    for (s = [-1, 1]) {
      x = s * 8.89;
      color([0.08, 0.08, 0.08]) translate([x - 1.27, pcb_back, clr + 12.3 - 1.27])
        cube([2.54, 2.5, 10*2.54 + 2.54]);
      for (i = [0:10]) color("gold")
        translate([x - 0.32, pcb_back + 2.5, clr + 12.3 + i*2.54 - 0.32]) cube([0.64, 6, 0.64]);
    }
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

// Cable routed from the top USB, up through the floor slot, behind the monitor.
module mock_cable() {
  yb = clip_t + monitor_t;
  color([0.12, 0.12, 0.12]) {
    hull() {   // case-top USB up to the floor slot
      translate([0, pcb_back + usbc_z_on_pcb, pl + wall]) sphere(2);
      translate([0, yb + clip_t + 1.5, zf]) sphere(2);
    }
    translate([0, yb + clip_t + 1.5, zf]) cylinder(r = 2, h = back_arm_h + 10);   // up behind the monitor
  }
}

if (part == "case") {
  case_part();
} else if (part == "clip") {
  clip_part();
} else if (part == "showcase") {
  color([0.93, 0.93, 0.95]) { tilted() case_part(); clip_part(); }
} else if (part == "assembly") {
  color([0.93, 0.93, 0.95]) clip_part();
  bolt();
  mock_monitor();
  tilted() { color([0.93, 0.93, 0.95]) case_part(); mock_board(true); }
  mock_cable();
} else if (part == "section") {
  intersection() {
    union() {
      color([0.93, 0.93, 0.95]) clip_part(); mock_monitor(); bolt();
      tilted() { color([0.93, 0.93, 0.95]) case_part(); mock_board(); }
    }
    translate([case_ear_x + 2, -50, -80]) cube([100, 200, 300]);
  }
}
