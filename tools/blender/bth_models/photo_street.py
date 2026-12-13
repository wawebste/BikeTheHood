"""Photo street: the smaller things from the reference photo
(docs/style_guide.md) that make the street feel lived in: a black metal
mailbox, parked cars, storm drains, leaf drifts in the gutter, river-rock
strips, sidewalk joints, low evergreens, a utility pole and a few more kinds
of street tree.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
Sizes are real-world meters. The cars and the pole are made 1.3x bigger by
their props/ scenes, like the station wagon and the houses.
"""

import math

from mathutils import Vector

from . import model
from .autumn_street import CANOPY, tree_street_oak
from .kit import PALETTE, at

G = "photo"

# Colors for this group (linear, like kit.PALETTE). sRGB in the comments.
PALETTE.update({
    "MailboxBlack": (0.018, 0.018, 0.02, 0.45, 0.5),     # 0.14 0.14 0.15
    "SlabJoint": (0.13, 0.12, 0.10, 0.95, 0.0),          # dark seam 0.40 0.38 0.35
    "SlabLight": (0.42, 0.40, 0.36, 0.85, 0.0),          # lighter slab 0.68 0.67 0.63
    "GrateIron": (0.03, 0.03, 0.03, 0.6, 0.6),
    "DrainHole": (0.005, 0.005, 0.005, 1.0, 0.0),
    "RockBed": (0.07, 0.06, 0.045, 0.98, 0.0),           # dark soil
    "PebbleGrey": (0.24, 0.23, 0.21, 0.8, 0.0),
    "PebbleTan": (0.34, 0.28, 0.20, 0.8, 0.0),
    "PebbleLight": (0.45, 0.43, 0.39, 0.8, 0.0),
    "Slate": (0.11, 0.12, 0.13, 0.85, 0.0),              # blue-grey stepping stones
    "JuniperGreen": (0.03, 0.075, 0.04, 0.9, 0.0),
    "JuniperTip": (0.06, 0.12, 0.055, 0.9, 0.0),
    "ConeGreen": (0.03, 0.10, 0.04, 0.85, 0.0),
    "PoleWood": (0.16, 0.11, 0.07, 0.95, 0.0),
    "Insulator": (0.55, 0.56, 0.55, 0.4, 0.0),
    "WireBlack": (0.01, 0.01, 0.01, 0.6, 0.0),
    "BulbWarm": (1.0, 0.75, 0.38, 0.4, 0.0),
    "DriftShade": (0.10, 0.045, 0.018, 0.95, 0.0),      # deep brown 0.35 0.24 0.14
    "TireRubber": (0.02, 0.02, 0.02, 0.9, 0.0),
    "Hubcap": (0.45, 0.46, 0.48, 0.35, 0.8),
    "CarGlass": (0.05, 0.07, 0.09, 0.15, 0.0),
    "CarHeadlight": (0.85, 0.85, 0.80, 0.2, 0.0),
    "CarTaillight": (0.55, 0.03, 0.03, 0.3, 0.0),
    "CarBlack": (0.012, 0.013, 0.015, 0.35, 0.3),       # glossy black pickup
    "CarRed": (0.42, 0.025, 0.03, 0.35, 0.2),            # deep red pickup
    "CarWhite": (0.80, 0.80, 0.78, 0.3, 0.1),            # white sedan
    "CarTrim": (0.03, 0.03, 0.035, 0.7, 0.0),            # black bumpers and grille
})

from .kit import GLOW  # noqa: E402
GLOW["BulbWarm"] = 1.2  # a soft glow, so they read as lights even by day

PEBBLES = ("PebbleGrey", "PebbleTan", "PebbleLight", "PebbleGrey", "PebbleLight")
DRIFT = ("DriftShade", "LitterBrown", "DriftShade", "LitterRust")  # mounds: mostly dark brown
DRIFT_TOP = ("LitterBrown", "LitterRust", "LitterTan", "LitterOrange", "LitterGold")


def _leaf(p, r, x, y, z, s, mat, tilt=10):
    """One fallen leaf: a flat diamond (2 triangles)."""
    xf = at(x, y, z, rx=r.uniform(-tilt, tilt), ry=r.uniform(-tilt, tilt), rz=r.uniform(0, 360))
    corners = [p.bm.verts.new(xf @ Vector(c)) for c in
               ((0, -s, 0), (s * 0.55, 0, 0), (0, s, 0), (-s * 0.55, 0, 0))]
    p._add([p.bm.faces.new(corners)], mat)


# --- Black metal mailbox -------------------------------------------------------------

@model("mailbox_black", G, "Black metal mailbox on a post with a curly bracket, like the one in the photo. Door faces the front.")
def mailbox_black(m):
    p = m.root
    # Square post and a little cap
    p.box((-0.045, 0.02, 0), (0.045, 0.11, 1.12), "MailboxBlack")
    p.box((-0.06, 0.005, 1.12), (0.06, 0.125, 1.14), "MailboxBlack")
    # Arm that holds the box out toward the front
    p.box((-0.035, -0.28, 1.06), (0.035, 0.11, 1.1), "MailboxBlack")
    # The box: flat sides with a round top, long side front to back
    y0, y1 = -0.5, 0.06
    p.box((-0.11, y0, 1.1), (0.11, y1, 1.26), "MailboxBlack")
    p.cylinder((0, 0, 0), 0.11, y1 - y0, "MailboxBlack", segments=10,
               xf=at(0, y1, 1.26, rx=90))
    # Door frame lip and handle on the front
    p.box((-0.12, y0 - 0.015, 1.09), (0.12, y0, 1.12), "MailboxBlack")
    p.box((-0.02, y0 - 0.04, 1.27), (0.02, y0 - 0.015, 1.3), "MailboxBlack")
    # Curly scroll bracket under the arm
    p.block((0.02, 0.022, 0.42), "MailboxBlack", at(0, -0.1, 0.9, rx=-38))
    for (y, z, rad) in ((-0.2, 0.98, 0.06), (-0.07, 0.86, 0.045), (0.02, 0.98, 0.035)):
        p.ring((0, 0, 0), rad, 0.009, "MailboxBlack", segments=10, sides=3,
               xf=at(0, y, z, ry=90))
    return m


# --- Sidewalk joints -----------------------------------------------------------------

@model("sidewalk_joints", G, "Seams between the sidewalk slabs for a 12 m road_straight. props/road_straight.tscn already has them; no need to place.")
def sidewalk_joints(m):
    """Lies on top of the sidewalks of a 12 m straight road (sidewalks at
    3.95 .. 6.0 m each side). Thin dark seams every 1.5 m and a few slabs a
    shade lighter."""
    p = m.root
    r = m.rand
    half = 6.0
    for side in (-1, 1):
        x0, x1 = 3.98, 5.98
        if side < 0:
            x0, x1 = -x1, -x0
        y = -half
        while y < half - 0.01:
            # Tinted slab now and then (a hair below the seams)
            roll = r.random()
            if roll < 0.3:
                p.box((x0 + 0.02, y + 0.02, 0), (x1 - 0.02, y + 1.48, 0.002), "SlabLight")
            # The seam across the sidewalk at the slab's start
            if y > -half + 0.01:
                p.box((x0, y - 0.018, 0.0005), (x1, y + 0.018, 0.0035), "SlabJoint")
            y += 1.5
    return m


# --- Storm drain ------------------------------------------------------------------

@model("storm_drain", G, "Curb storm drain: iron grate in the gutter and a dark slot in the curb. Origin at the curb face; the grate sticks out toward the front (the road).")
def storm_drain(m):
    p = m.root
    # Concrete apron around the grate, a hair above the asphalt
    p.box((-0.75, -0.62, 0), (0.75, 0.0, 0.006), "Concrete")
    p.box((-0.5, -0.5, 0.006), (0.5, -0.08, 0.009), "DrainHole")
    # Grate bars
    for i in range(9):
        x = -0.44 + i * 0.11
        p.box((x - 0.022, -0.5, 0.009), (x + 0.022, -0.08, 0.016), "GrateIron")
    p.box((-0.5, -0.5, 0.009), (0.5, -0.46, 0.016), "GrateIron")
    p.box((-0.5, -0.12, 0.009), (0.5, -0.08, 0.016), "GrateIron")
    # Opening in the curb (a dark slot on the curb face) with a lip on top
    p.box((-0.6, -0.012, 0.03), (0.6, 0.0, 0.12), "DrainHole")
    p.box((-0.68, -0.03, 0.12), (0.68, 0.0, 0.135), "Concrete")
    return m


# --- Leaves piled against the curb ------------------------------------------------------

@model("leaf_drift", G, "4 m drift of leaves blown against a curb: low mounds plus loose leaves. No collision. Lay it along the gutter.")
def leaf_drift(m):
    p = m.root
    r = m.rand
    domes = []
    x = -1.8
    while x < 1.8:
        rx = r.uniform(0.3, 0.55)
        ry = r.uniform(0.25, 0.38)
        h = r.uniform(0.04, 0.08)
        y = r.uniform(-0.05, 0.1)  # hugs the back edge (the curb side)
        domes.append((x, y, rx, ry, h))
        p.dome((x, y, 0), 1.0, r.choice(DRIFT), scale=(rx, ry, h), detail=1)
        x += rx * r.uniform(0.8, 1.3)

    def height(px, py):
        best = 0.0
        for (dx, dy, rx, ry, h) in domes:
            k = 1 - ((px - dx) / rx) ** 2 - ((py - dy) / ry) ** 2
            if k > 0:
                best = max(best, h * math.sqrt(k))
        return best

    for i in range(210):
        lx = r.uniform(-2.0, 2.0)
        ly = r.triangular(-0.55, 0.3, 0.12)
        _leaf(p, r, lx, ly, height(lx, ly) + r.uniform(0.006, 0.02),
              r.uniform(0.07, 0.12), r.choice(DRIFT_TOP), tilt=20)
    return m


# --- River-rock strip -----------------------------------------------------------------

@model("river_rock_strip", G, "4 x 0.7 m strip of river rocks with a couple of slate stepping stones, like the strip by the curb in the photo. Flat: no collision.")
def river_rock_strip(m):
    p = m.root
    r = m.rand
    w, d = 4.0, 0.7
    p.box((-w / 2, -d / 2, 0), (w / 2, d / 2, 0.02), "RockBed")
    for i in range(75):
        x = r.uniform(-w / 2 + 0.06, w / 2 - 0.06)
        y = r.uniform(-d / 2 + 0.05, d / 2 - 0.05)
        sx = r.uniform(0.08, 0.16)
        sy = sx * r.uniform(0.6, 0.9)
        sz = sx * r.uniform(0.35, 0.55)
        p.block((sx, sy, sz), r.choice(PEBBLES),
                at(x, y, 0.02 + sz * 0.3, rz=r.uniform(0, 180), rx=r.uniform(-12, 12)))
    # Flat slate stepping stones
    for x in (-1.1, 0.9):
        pts = []
        for k in range(7):
            a = 2 * math.pi * k / 7
            rad = r.uniform(0.24, 0.32)
            pts.append((x + math.cos(a) * rad * 1.3, math.sin(a) * rad * 0.9))
        p.prism(pts, 0.045, "Slate")
    return m


# --- Low evergreens -----------------------------------------------------------------------

@model("shrub_cone_evergreen", G, "Small dark evergreen cone (about 1.1 m), like the little conifers by the porch stairs.")
def shrub_cone_evergreen(m):
    p = m.root
    r = m.rand
    # Stacked tiers, widest at the bottom. Each tier is a mound (flat
    # underneath), so no faces point down at the bright lawn.
    z = 0.0
    rad = 0.42
    for i in range(4):
        p.dome((r.uniform(-0.02, 0.02), r.uniform(-0.02, 0.02), z), rad,
               "ConeGreen" if i % 2 == 0 else "ShrubGreen", scale=(1, 1, 1.5), detail=1)
        z += rad * 0.95
        rad *= 0.72
    p.cylinder((0, 0, z - 0.05), 0.1, 0.35, "ConeGreen", segments=5, radius_top=0.0)
    return m


@model("shrub_juniper_groundcover", G, "3 x 2 m patch of low spreading juniper, like the one along the sidewalk at the front of the photo. Flat enough to ride over: no collision.")
def shrub_juniper_groundcover(m):
    p = m.root
    r = m.rand
    for i in range(18):
        x = r.uniform(-1.2, 1.2)
        y = r.uniform(-0.65, 0.65)
        p.dome((x, y, 0), 1.0, "JuniperGreen" if i % 3 else "JuniperTip",
               scale=(r.uniform(0.35, 0.6), r.uniform(0.3, 0.5), r.uniform(0.18, 0.32)), detail=1)
    return m


@model("flower_bed_dusty_miller", G, "3 x 1.4 m mulch bed with silvery dusty miller, strappy liriope and one small evergreen.")
def flower_bed_dusty_miller(m):
    p = m.root
    r = m.rand
    w, d = 3.0, 1.4
    p.box((-w / 2, -d / 2, 0), (w / 2, d / 2, 0.05), "Mulch")
    for i in range(7):
        x = -1.25 + i * 0.42 + r.uniform(-0.08, 0.08)
        y = r.uniform(-0.35, 0.1)
        p.ball((x, y, 0.1), r.uniform(0.18, 0.26), "SilverLeaf", scale=(1, 1, 0.6), detail=1)
    for i in range(5):
        cx = -1.2 + i * 0.6 + r.uniform(-0.1, 0.1)
        cy = d / 2 - 0.25
        for k in range(5):
            a = k * 72 + r.uniform(-15, 15)
            p.block((0.035, 0.018, 0.32), "StrapGrass",
                    at(cx, cy, 0.17, rz=a) @ at(rx=r.uniform(25, 42)))
    p.ball((1.15, 0.3, 0.35), 0.32, "ConeGreen", scale=(1, 1, 1.1), detail=1)
    return m


# --- More street trees ---------------------------------------------------------------------

@model("tree_street_oak_bare", G, "Street tree that has dropped half its leaves: taller and thinner, more branches showing, smaller leaf clumps.")
def tree_street_oak_bare(m):
    p = m.root
    r = m.rand
    trunk_h = 7.0
    p.cylinder((0, 0, 0), 0.38, 0.45, "StreetOakBark", segments=7, radius_top=0.24)
    p.cylinder((0, 0, 0.45), 0.24, trunk_h - 0.45, "StreetOakBark", segments=7, radius_top=0.14)
    p.cylinder((0, 0, trunk_h), 0.13, 2.4, "StreetOakBark", segments=5, radius_top=0.04)
    tips = []
    for i in range(6):
        a = i * math.pi / 3 + r.uniform(-0.3, 0.3)
        lean = r.uniform(22, 38)
        length = r.uniform(2.6, 3.6)
        base_z = trunk_h - r.uniform(0.2, 2.0)
        p.cylinder((0, 0, 0), 0.1, length, "StreetOakBark", segments=5, radius_top=0.035,
                   xf=at(0, 0, base_z, rz=math.degrees(a)) @ at(rx=-lean))
        tip_r = math.sin(math.radians(lean)) * length
        tip = (math.cos(a + math.pi / 2) * tip_r, math.sin(a + math.pi / 2) * tip_r,
               base_z + math.cos(math.radians(lean)) * length)
        tips.append(tip)
        # A twig from each tip, reaching higher
        p.cylinder((0, 0, 0), 0.04, 1.3, "StreetOakBark", segments=4, radius_top=0.015,
                   xf=at(*tip, rz=math.degrees(a) + r.uniform(-40, 40)) @ at(rx=-r.uniform(10, 30)))
    # Sparse leaf clumps: on some branch tips and scattered high up
    for i, (x, y, z) in enumerate(tips):
        if i % 3 == 2:
            continue  # leave some branches bare
        p.ball((x, y, z + 0.4), r.uniform(1.1, 1.5), CANOPY[(i + 3) % len(CANOPY)],
               scale=(1, 1, 0.7), detail=1)
    for i in range(7):
        a = r.uniform(0, 2 * math.pi)
        dist = r.uniform(0.5, 2.2)
        p.ball((math.cos(a) * dist, math.sin(a) * dist, trunk_h + r.uniform(1.8, 3.4)),
               r.uniform(1.0, 1.4), CANOPY[i % len(CANOPY)], scale=(1, 1, 0.7), detail=1)
    return m


@model("tree_street_oak_lights", G, "The regular street oak with holiday string lights wrapped around its trunk, like the trees in the photo.")
def tree_street_oak_lights(m):
    tree_street_oak(m)
    p = m.root
    # The trunk goes from radius 0.28 at 0.5 m to 0.18 at 6.2 m (see tree_street_oak)
    def trunk_r(z):
        return 0.28 + (0.18 - 0.28) * (z - 0.5) / 5.7
    z0, z1, turns, per_turn = 0.45, 3.6, 11, 6
    steps = turns * per_turn
    prev = None
    for i in range(steps + 1):
        t = i / steps
        z = z0 + (z1 - z0) * t
        a = 2 * math.pi * turns * t
        rr = trunk_r(z) + 0.025
        pt = Vector((math.cos(a) * rr, math.sin(a) * rr, z))
        if prev is not None:
            seg = pt - prev
            length = seg.length
            mid = (pt + prev) / 2
            yaw = math.degrees(math.atan2(seg.y, seg.x))
            pitch = math.degrees(math.asin(seg.z / length))
            p.block((length + 0.01, 0.014, 0.014), "WireBlack",
                    at(mid.x, mid.y, mid.z, ry=-pitch, rz=yaw))
            if i % 2 == 0:
                out = Vector((math.cos(a), math.sin(a), 0)) * 0.02
                p.block((0.03, 0.03, 0.04), "BulbWarm", at(*(pt + out)))
        prev = pt
    return m


# --- Utility pole ------------------------------------------------------------------------

@model("utility_pole", G, "Wooden utility pole with a crossarm and a transformer. About 9 m tall before the 1.3x prop scale.")
def utility_pole(m):
    p = m.root
    h = 9.0
    p.cylinder((0, 0, 0), 0.15, h, "PoleWood", segments=7, radius_top=0.11)
    # Crossarm (runs left-right) with braces and insulators
    p.box((-1.0, -0.06, h - 0.75), (1.0, 0.06, h - 0.62), "PoleWood")
    for s in (-1, 1):
        p.block((0.04, 0.03, 0.75), "MailboxBlack", at(s * 0.3, 0.0, h - 0.95, ry=s * 50))
    for x in (-0.85, -0.35, 0.35, 0.85):
        p.cylinder((x, 0, h - 0.62), 0.04, 0.14, "Insulator", segments=6)
    p.cylinder((0, 0, h - 0.05), 0.04, 0.16, "Insulator", segments=6)
    # Transformer can on the back of the pole
    p.cylinder((0, 0.36, h - 2.4), 0.24, 0.75, "MetalGrey", segments=10)
    p.cylinder((0, 0.36, h - 1.65), 0.25, 0.05, "MetalGrey", segments=10)
    p.box((-0.06, 0.1, h - 2.1), (0.06, 0.14, h - 1.8), "MetalGrey")
    # Short wire ends drooping off the crossarm (the full wires would need
    # the next pole)
    for x in (-0.85, 0.85):
        for s in (-1, 1):
            p.block((0.015, 1.6, 0.015), "WireBlack", at(x, s * 0.8, h - 0.58 - 0.08, rx=s * 6))
    # Little metal tag and a ground wire down the front
    p.box((-0.05, -0.16, 2.0), (0.05, -0.145, 2.12), "MetalGrey")
    p.box((-0.01, -0.16, 0.0), (0.01, -0.145, h - 2.0), "WireBlack")
    return m


# --- Parked cars ----------------------------------------------------------------------------

def _wheel(p, x, y, rad, width):
    xf = at(x, y, rad, ry=90)
    p.cylinder((0, 0, -width / 2), rad, width, "TireRubber", segments=10, xf=xf)
    side = 1 if x > 0 else -1
    p.cylinder((0, 0, 0), rad * 0.55, 0.02, "Hubcap", segments=8,
               xf=at(x + side * (width / 2), y, rad, ry=90 if side > 0 else -90))


def _car_lights(p, half_w, y_front, y_back, z_head, z_tail):
    for s in (-1, 1):
        p.box((s * half_w * 0.62 - 0.17, y_front - 0.02, z_head), (s * half_w * 0.62 + 0.17, y_front + 0.02, z_head + 0.1), "CarHeadlight")
        p.box((s * half_w * 0.78 - 0.12, y_back - 0.02, z_tail), (s * half_w * 0.78 + 0.12, y_back + 0.02, z_tail + 0.14), "CarTaillight")


@model("car_sedan_white", G, "White four-door car parked along a curb. Front faces the front.")
def car_sedan_white(m):
    p = m.root
    paint = "CarWhite"
    hw = 0.9
    y0, y1 = -2.3, 2.3
    # Lower body with a slightly lower hood and trunk
    p.rounded_box((-hw, y0, 0.28), (hw, y1, 0.78), paint, bevel=0.1)
    p.rounded_box((-hw + 0.04, y0 + 0.1, 0.7), (hw - 0.04, y1 - 0.15, 0.86), paint, bevel=0.06)
    # Glass cabin, then a painted roof and pillars over it
    cabin = [(-1.0, 0.82), (-0.35, 1.36), (0.85, 1.36), (1.45, 0.84)]
    p.profile_x(cabin, -hw + 0.08, hw - 0.08, "CarGlass")
    p.box((-hw + 0.1, -0.36, 1.33), (hw - 0.1, 0.86, 1.4), paint)
    for s in (-1, 1):
        x = s * (hw - 0.07)
        p.box((x - 0.025, 0.18, 0.84), (x + 0.025, 0.3, 1.36), paint)  # middle pillar
    # Bumpers and a dark grille
    p.box((-hw - 0.02, y0 - 0.06, 0.26), (hw + 0.02, y0 + 0.2, 0.42), "CarTrim")
    p.box((-hw - 0.02, y1 - 0.2, 0.26), (hw + 0.02, y1 + 0.06, 0.42), "CarTrim")
    p.box((-0.4, y0 - 0.02, 0.5), (0.4, y0 + 0.05, 0.62), "CarTrim")
    _car_lights(p, hw, y0, y1, 0.6, 0.6)
    # Side mirrors
    for s in (-1, 1):
        p.box((s * hw - 0.08, -0.85, 0.9), (s * hw + 0.08, -0.72, 0.99), paint)
    for y in (-1.45, 1.4):
        for x in (-hw + 0.08, hw - 0.08):
            _wheel(p, x, y, 0.33, 0.24)
    return m


def _pickup(m, paint):
    p = m.root
    hw = 1.0
    y0, y1 = -2.8, 2.8
    cab_front, cab_back = -0.9, 0.55
    # Chassis and hood
    p.rounded_box((-hw, y0, 0.42), (hw, cab_back + 0.05, 1.12), paint, bevel=0.09)
    # Cab
    cab = [(cab_front, 1.1), (cab_front + 0.45, 1.85), (cab_back, 1.85), (cab_back, 1.1)]
    p.profile_x(cab, -hw + 0.06, hw - 0.06, "CarGlass")
    p.box((-hw + 0.06, cab_front + 0.42, 1.82), (hw - 0.06, cab_back, 1.9), paint)
    p.box((-hw + 0.06, cab_back - 0.12, 1.1), (hw - 0.06, cab_back + 0.02, 1.86), paint)  # back wall
    for s in (-1, 1):
        x = s * (hw - 0.04)
        p.box((x - 0.03, -0.12, 1.1), (x + 0.03, 0.02, 1.86), paint)  # door pillar
    # Bed: floor, two sides and the tailgate (open on top)
    p.box((-hw, cab_back + 0.05, 0.42), (hw, y1, 0.7), paint)
    for s in (-1, 1):
        x_in = s * (hw - 0.08)
        p.box((min(x_in, s * hw), cab_back + 0.05, 0.7), (max(x_in, s * hw), y1, 1.15), paint)
    p.box((-hw, y1 - 0.08, 0.7), (hw, y1, 1.12), paint)
    p.box((-hw + 0.08, cab_back + 0.05, 0.7), (hw - 0.08, y1 - 0.08, 0.72), "CarTrim")  # bed liner
    # Big bumpers and grille
    p.box((-hw - 0.03, y0 - 0.08, 0.34), (hw + 0.03, y0 + 0.15, 0.58), "Hubcap")
    p.box((-hw - 0.03, y1 - 0.12, 0.34), (hw + 0.03, y1 + 0.08, 0.56), "CarTrim")
    p.box((-0.55, y0 - 0.02, 0.62), (0.55, y0 + 0.05, 0.98), "CarTrim")
    _car_lights(p, hw, y0, y1, 0.82, 0.8)
    for s in (-1, 1):
        p.box((s * hw - 0.1, cab_front + 0.15, 1.3), (s * hw + 0.1, cab_front + 0.3, 1.45), "CarTrim")  # mirror
    for y in (-1.85, 1.75):
        for x in (-hw + 0.1, hw - 0.1):
            _wheel(p, x, y, 0.42, 0.3)
    return m


@model("car_pickup_black", G, "Black pickup truck, like the one parked down the street in the photo. Front faces the front.")
def car_pickup_black(m):
    return _pickup(m, "CarBlack")


@model("car_pickup_red", G, "Red pickup truck. Front faces the front.")
def car_pickup_red(m):
    return _pickup(m, "CarRed")
