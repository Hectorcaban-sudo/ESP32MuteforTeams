// Monitor-clip case for Waveshare ESP32-C6-Touch-LCD-1.47 (Teams mute button)
//
// Three printed parts:
//   TRAY  - holds the board; closed, slotted back (the header pins poke through two long
//           slots, so the back looks tidy but the pins stay reachable); one hinge ear on top
//   FRAME - front bezel that clips over the tray front and holds the board in
//   CLIP  - hooks over the bottom edge of the monitor; one hinge ear at its left end
// The hinge is a lap joint clamped by an M3 x 10 flat-head screw + nut (the clip ear is countersunk); radial teeth lock the tilt in
// 15-degree steps. The board mounts USB-UP, so the cable exits the top and runs up behind
// the monitor, hidden (firmware: SCREEN_FLIP 1 to match the inverted board).
//
// Assemble: drop the board into the tray, clip the frame over the front, bolt the tray to
// the clip. Print with print_plate.scad: frame and clip need no supports; the tray prints
// standing up, support-free except the hinge ear. PETG recommended; PLA at 0.2 mm, 3 walls.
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
hole_d      = 3.4;   // M3 bolt hole
hinge_clear = 1.5;   // clearance between each ear and the other part
nut_af      = 5.6;   // M3 nut across flats (+ clearance)
nut_h       = 2.6;   // nut pocket depth (M3 nut ~2.4 mm)
csk_dia     = 6.4;   // countersink diameter on the clip ear for an M3 flat-head screw (0 = none)
csk_depth   = 1.6;   // countersink depth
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

// ---- Tray + front frame (board drops into the tray, frame clips over the front) ----
frame_t     = 1.8;   // front bezel thickness in front of the screen
frame_wall  = 1.6;   // thickness of the frame skirt that grips the tray
skirt_h     = 5.0;   // how far the skirt reaches back along the tray
back_wall_t = 1.8;   // tray back wall thickness
tray_gap    = 0.3;   // fit clearance of the frame skirt over the tray
pin_slot_w  = 4.2;   // width of each pin-row slot in the back
tray_back   = pcb_back + 2.2;         // inner face of the tray back wall (clears the SD slot)
tray_depth  = tray_back + back_wall_t;
hdr_z0 = clr + 12.3 - 1.27;           // header block start/length (Z) before the USB-up flip
hdr_len = 10*2.54 + 2.54;
scr_win = [board_w - 2*lip_overlap, board_l - 2*lip_overlap, board_r - lip_overlap];

// TRAY: closed, slotted back; open front; hinge sits on top.
module tray() {
  difference() {
    xz(0, tray_depth) translate([0, pl/2]) rrect(ow, pl + 2*wall, corner_r);
    // board cavity, open at the front
    xz(-1, tray_back) translate([0, pl/2]) rrect(pw, pl, board_r + clr);
    // two long slots over the header rows (pins poke through; board mounted USB-up)
    translate([0, 0, pl]) rotate([0, 180, 0])
      for (s = [-1, 1])
        translate([s*8.89 - pin_slot_w/2, tray_back - 0.5, hdr_z0])
          cube([pin_slot_w, back_wall_t + 1, hdr_len]);
    // central vent slot: tidies the back and, printed front-down, keeps the back wall
    // as narrow strips that bridge without support
    translate([-3.5, tray_back - 0.5, 8]) cube([7, back_wall_t + 1, pl - 16]);
    // USB-C + cable opening: through the top wall and the back wall behind the connector
    translate([-usb_w/2, lip_t, pl - 1]) cube([usb_w, tray_depth + 1, wall + 2]);
    translate([-7, tray_back - 0.5, pl - 8]) cube([14, back_wall_t + 1, 9]);
    // groove for the frame's snap ridge, down both side walls
    for (sx = [-1, 1]) translate([sx*ow/2, skirt_h - 1.4, pl/2])
      cylinder(r = 0.7, h = pl - 16, center = true);
  }
  // standoffs the PCB back rests against (board corners, clear of the pin rows)
  for (sx = [-1, 1], sz = [4, pl - 4])
    translate([sx*11.3 - (sx > 0 ? 0 : 2.0), pcb_back, sz - 1.5])
      cube([2.0, tray_back - pcb_back + 0.01, 3]);
}

// FRONT FRAME: beveled bezel + screen window, skirt grips the tray (top left open).
module frame() {
  difference() {
    union() {
      // beveled front plate (modern look) + inner lip overlapping the glass
      hull() {
        xz(-frame_t, -frame_t + 0.01) translate([0, pl/2])
          rrect(ow - 2*front_bevel, pl + 2*wall - 2*front_bevel, corner_r - front_bevel);
        xz(-frame_t + bevel_depth, lip_t) translate([0, pl/2]) rrect(ow, pl + 2*wall, corner_r);
      }
      // skirt gripping the tray (open at the top for the hinge + USB/cable)
      difference() {
        xz(0, skirt_h) translate([0, pl/2]) rrect(ow + 2*frame_wall, pl + 2*wall + 2*frame_wall, corner_r + frame_wall);
        xz(-1, skirt_h + 1) translate([0, pl/2]) rrect(ow + 2*tray_gap, pl + 2*wall + 2*tray_gap, corner_r + tray_gap);
        translate([-ow, -1, pl - 1]) cube([2*ow, skirt_h + 2, 2*wall + frame_wall + 4]);  // open top
      }
      // snap ridges that catch the tray groove
      for (sx = [-1, 1]) translate([sx*(ow/2 + tray_gap), skirt_h - 1.4, pl/2])
        cylinder(r = 0.65, h = pl - 18, center = true);
    }
    // screen window, chamfered at the front face so the glass looks inset
    hull() {
      xz(-frame_t - 1, -frame_t + 0.01) translate([0, pl/2])
        rrect(scr_win[0] + 2*screen_chamfer, scr_win[1] + 2*screen_chamfer, scr_win[2] + screen_chamfer);
      xz(lip_t - 0.01, lip_t + 0.1) translate([0, pl/2]) rrect(scr_win[0], scr_win[1], scr_win[2]);
    }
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
// Countersink on the clip ear's outer face so an M3 flat-head screw sits flush.
// Prints cleanly (the cone's wide end is on the bed when the clip is on its side).
module countersink()
  if (csk_dia > 0)
    translate([ear_x - 0.1, hinge_y, ax_z]) rotate([0, 90, 0])
      cylinder(r1 = csk_dia/2, r2 = hole_d/2, h = csk_depth + 0.1);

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
    countersink();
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

module tray_part()  { union() { tray(); case_hinge(); } }
module frame_part() { frame(); }
module case_part()  { tray_part(); }   // back-compat alias
module clip_part()  { union() { clip(); clip_hinge(); } }
module tilted() translate([0, hinge_y, ax_z]) rotate([-tilt, 0, 0]) translate([0, -hinge_y, -ax_z]) children();
module bolt() color([0.55, 0.55, 0.6]) translate([ear_x, hinge_y, ax_z]) rotate([0, 90, 0]) {
  cylinder(d = 3.0, h = 10);                                            // M3 x 10
  translate([0, 0, -3.5]) cylinder(d = 8.5, h = 3.5);                   // head
  translate([0, 0, case_ear_x + case_ear_t - nut_h - ear_x]) rotate([0, 0, 30])
    cylinder(r = 5.5 / sqrt(3), h = 2.4, $fn = 6);                      // nut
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

if (part == "tray" || part == "case") {
  tray_part();
} else if (part == "frame") {
  frame_part();
} else if (part == "clip") {
  clip_part();
} else if (part == "assembly") {
  color([0.93, 0.93, 0.95]) clip_part();
  bolt();
  mock_monitor();
  tilted() {
    color([0.90, 0.90, 0.93]) tray_part();
    mock_board(true);
    color([0.74, 0.75, 0.80]) frame_part();
  }
  mock_cable();
} else if (part == "section") {
  intersection() {
    union() {
      color([0.93, 0.93, 0.95]) clip_part(); mock_monitor(); bolt();
      tilted() { color([0.90,0.90,0.93]) tray_part(); mock_board(true); color([0.74,0.75,0.80]) frame_part(); }
    }
    translate([0, -50, -80]) cube([60, 200, 300]);
  }
}
