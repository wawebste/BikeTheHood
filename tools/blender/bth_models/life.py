"""Things that make the neighborhood feel alive: the ice cream truck, the mail
and garbage trucks, kids who play outside, porch furniture, flags and other
things that move in the wind, birds, yard sales and what's inside a garage.

The game moves these by their part names, so keep them:

  Trucks   WheelFL, WheelFR, WheelBL, WheelBR (like the cars), and the
           garbage truck's Arm
  Kids     the same body parts as the neighbors (see people.py)
  Rocker   Rock (tips on its runners), porch swing: Swing (hangs from the
           top bar)
  Wind     a part called Cloth ripples, a part called Spin turns, a part
           called Sway swings (see scripts/life/wind_things.gd). Mount marks
           where it is fixed to the house.
  Bird     WingL, WingR

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is
up. A truck's right side (the curb side) is -X.
"""

import math

from mathutils import Matrix, Vector

from . import model
from .cars import _arches, _bumper, _lights_back, _lights_front, _mirrors, _plate, _wheels
from .kit import DOUBLE_SIDED, PALETTE, Part, at
from .people import KID, TODDLER, _srgb, _tube, person

G = "life"

PALETTE.update({
    "TruckCream": _srgb(0.98, 0.96, 0.90, 0.40),
    "TruckPink": _srgb(0.97, 0.55, 0.68, 0.40),
    "TruckMint": _srgb(0.55, 0.85, 0.76, 0.40),
    "TruckWhite": _srgb(0.95, 0.95, 0.95, 0.40),
    "MailBlue": _srgb(0.16, 0.34, 0.62, 0.40),
    "GarbageGreen": _srgb(0.20, 0.50, 0.30, 0.45),
    "GarbageDark": _srgb(0.13, 0.33, 0.21, 0.50),
    "TruckInside": _srgb(0.30, 0.26, 0.24, 0.9),
    "WaffleCone": _srgb(0.85, 0.60, 0.32, 0.85),
    "WaffleDark": _srgb(0.66, 0.42, 0.20, 0.85),
    "ScoopPink": _srgb(0.98, 0.62, 0.74, 0.6),
    "ScoopVanilla": _srgb(0.99, 0.94, 0.78, 0.6),
    "ScoopMint": _srgb(0.62, 0.90, 0.76, 0.6),
    "Cherry": _srgb(0.82, 0.08, 0.12, 0.35),
    "RockerWhite": _srgb(0.93, 0.93, 0.90, 0.6),
    "CushionBlue": _srgb(0.32, 0.52, 0.72, 0.9),
    "SwingWood": _srgb(0.58, 0.38, 0.22, 0.8),
    "ClothRed": _srgb(0.76, 0.14, 0.18, 0.8),
    "ClothWhite": _srgb(0.95, 0.94, 0.90, 0.8),
    "ClothBlue": _srgb(0.15, 0.22, 0.45, 0.8),
    "ClothSun": _srgb(0.98, 0.76, 0.22, 0.8),
    "ClothSky": _srgb(0.42, 0.70, 0.86, 0.8),
    "ClothLeaf": _srgb(0.35, 0.60, 0.32, 0.8),
    "PinPink": _srgb(0.96, 0.36, 0.56, 0.5),
    "PinYellow": _srgb(0.99, 0.82, 0.20, 0.5),
    "PinBlue": _srgb(0.20, 0.56, 0.88, 0.5),
    "PinGreen": _srgb(0.36, 0.74, 0.34, 0.5),
    "ChimeMetal": _srgb(0.74, 0.77, 0.80, 0.3, 0.6),
    "RobinBrown": _srgb(0.38, 0.31, 0.27, 0.9),
    "RobinOrange": _srgb(0.88, 0.42, 0.18, 0.9),
    "RobinWing": _srgb(0.28, 0.23, 0.21, 0.9),
    "UmbrellaTop": _srgb(0.90, 0.20, 0.20, 0.6),
    "UmbrellaTrim": _srgb(0.98, 0.86, 0.80, 0.6),
    "ShirtYellow": _srgb(0.98, 0.80, 0.22),
    "ShirtGreen": _srgb(0.30, 0.66, 0.38),
    "ShirtPurple": _srgb(0.56, 0.40, 0.78),
    "ShirtRed": _srgb(0.84, 0.22, 0.20),
    "TableTop": _srgb(0.86, 0.84, 0.78, 0.7),
    "ClothCheck": _srgb(0.72, 0.30, 0.30, 0.9),
    "Cardboard": _srgb(0.72, 0.54, 0.35, 0.95),
    "RugTeal": _srgb(0.18, 0.46, 0.48, 0.95),
    "LampShade": _srgb(0.94, 0.86, 0.66, 0.9),
    "WallInside": _srgb(0.80, 0.76, 0.68, 0.9),
    "FloorInside": _srgb(0.55, 0.54, 0.52, 0.9),
    "Pegboard": _srgb(0.66, 0.50, 0.33, 0.9),
})
DOUBLE_SIDED.update({"ClothRed", "ClothWhite", "ClothBlue", "ClothSun", "ClothSky", "ClothLeaf",
                     "PinPink", "PinYellow", "PinBlue", "PinGreen", "UmbrellaTop", "UmbrellaTrim",
                     "RobinWing", "RobinBrown"})


def _face(part, pts, mat):
    """One flat face from a list of corners."""
    n = len(part.bm.faces)
    part.bm.faces.new([part.bm.verts.new(p) for p in pts])
    part._add(part._faces_since(n), mat)


def _side_text(p, body, size, mat, y, z, x):
    """Letters on both long sides of a truck, readable from outside."""
    for side in (-1.0, 1.0):
        p.text(body, size, mat, at(side * x, y, z, rx=90, rz=90 * side), depth=0.012)


def _cone_shape(p, base, s, scoops=("ScoopPink", "ScoopVanilla")):
    """An ice cream cone, its tip at `base`, about 0.3 x s tall per part."""
    x, y, z = base
    p.cylinder((x, y, z), 0.012 * s, 0.17 * s, "WaffleCone", segments=9, radius_top=0.062 * s)
    p.ring((x, y, z + 0.165 * s), 0.055 * s, 0.013 * s, "WaffleDark", segments=9)
    zz = z + 0.205 * s
    for i, mat in enumerate(scoops):
        p.ball((x, y, zz), (0.068 - 0.006 * i) * s, mat, detail=2)
        zz += 0.078 * s
    p.ball((x, y, zz - 0.005 * s), 0.018 * s, "Cherry", detail=1)


# --- Trucks ---------------------------------------------------------------------

def _box_truck(m, paint, band, roof, length, height, hood=0.0):
    """A step van: one tall box with a windshield, doors and four wheels."""
    p = m.root
    R, W = 0.36, 1.0
    y0, y1 = -length / 2, length / 2
    cab = y0 + hood
    p.rounded_box((-W, y0, 0.36), (W, y1, 1.02), band, bevel=0.07)
    p.rounded_box((-W, cab, 0.92), (W, y1, height), paint, bevel=0.09)
    p.box((-W + 0.12, cab + 0.12, height - 0.02), (W - 0.12, y1 - 0.12, height + 0.05), roof)
    if hood > 0.0:
        p.rounded_box((-W + 0.04, y0 + 0.02, 0.9), (W - 0.04, cab + 0.1, 1.16), paint, bevel=0.08)
    # Windshield (leaning back a bit is skipped: these trucks are upright) and side windows
    p.box((-W + 0.14, cab - 0.015, 1.24), (W - 0.14, cab + 0.03, height - 0.3), "CarGlass")
    p.box((-0.02, cab - 0.025, 1.24), (0.02, cab + 0.03, height - 0.3), "CarTrim")
    for side in (-1.0, 1.0):
        x = side * W
        p.box((min(x, x + side * 0.012), cab + 0.22, 1.24), (max(x, x + side * 0.012), cab + 0.92, height - 0.36), "CarGlass")
        p.box((min(x, x + side * 0.016), cab + 1.0, 0.5), (max(x, x + side * 0.016), cab + 1.03, height - 0.2), "CarTrim")
        p.box((min(x, x + side * 0.03), cab + 0.78, 1.06), (max(x, x + side * 0.03), cab + 0.94, 1.11), "CarChrome")
    fy, by = y0 + 0.85, y1 - 1.0
    _arches(p, W, (fy, by), R)
    _wheels(m, W - 0.14, fy, by, R)
    _bumper(p, y0 - 0.02, W - 0.02, 0.42, "CarChrome", h=0.18)
    _bumper(p, y1 + 0.02, W - 0.02, 0.42, "CarChrome", h=0.18)
    _lights_front(p, y0, W - 0.04, 0.72, h=0.2, round_=True)
    _lights_back(p, y1, W - 0.02, 0.78, h=0.22, wide=0.14)
    _plate(p, y0 - 0.1, 0.42, True)
    _plate(p, y1 + 0.1, 0.42, False)
    _mirrors(p, "CarTrim", cab + 0.05, W + 0.08, 1.5)
    return p, cab, y0, y1


@model("truck_ice_cream", G, "Ice cream truck with a serving window and awning on its right (curb) side and a giant cone on the roof. Parts: WheelFL/FR/BL/BR.")
def truck_ice_cream(m):
    p, cab, y0, y1 = _box_truck(m, "TruckCream", "TruckPink", "TruckMint", 4.9, 2.45, hood=0.35)
    # The serving window: a dark opening, a counter and a striped awning
    w0, w1 = -0.55, 1.25
    p.box((-1.02, w0, 1.28), (-0.98, w1, 2.0), "TruckInside")
    p.box((-1.03, w0 - 0.07, 1.98), (-0.98, w1 + 0.07, 2.06), "TruckPink")
    for y in (w0 - 0.07, w1):
        p.box((-1.03, y, 1.24), (-0.98, y + 0.07, 2.02), "TruckPink")
    p.box((-1.27, w0 - 0.07, 1.2), (-0.98, w1 + 0.07, 1.26), "SignWhite")
    n = 8
    for i in range(n):
        a, b = w0 - 0.12 + (w1 - w0 + 0.24) * i / n, w0 - 0.12 + (w1 - w0 + 0.24) * (i + 1) / n
        p.block((0.62, b - a, 0.035), "TruckPink" if i % 2 == 0 else "SignWhite", at(-1.27, (a + b) / 2, 2.05, ry=-24))
    # Treats on the counter
    for i, sc in enumerate((("ScoopPink",), ("ScoopMint",), ("ScoopVanilla", "ScoopPink"))):
        _cone_shape(p, (-1.14, w0 + 0.2 + 0.3 * i, 1.26), 0.9, sc)
    # Picture menu on the curb side, and a big window with a cone on the other side
    for i, mat in enumerate(("ScoopPink", "ScoopMint", "PinYellow", "PinBlue")):
        p.box((-1.015, 1.42 + 0.2 * (i % 2), 1.3 + 0.32 * (i // 2)), (-0.99, 1.58 + 0.2 * (i % 2), 1.56 + 0.32 * (i // 2)), mat)
    p.text("ICE CREAM", 0.36, "PinPink", at(1.0, 0.55, 1.62, rx=90, rz=90), depth=0.012)
    for i in range(7):  # sprinkles
        a = i * 2.4
        p.block((0.012, 0.13, 0.035), ("PinBlue", "PinYellow", "PinPink", "PinGreen")[i % 4],
                at(1.003, -0.55 + 0.38 * i, 1.26 if i % 2 else 2.02, rx=math.degrees(a)))
    p.text("ICE CREAM", 0.27, "PinPink", at(0, y1, 1.86, rx=90, rz=180), depth=0.012)
    p.text("WATCH FOR KIDS", 0.14, "MailBlue", at(0, y1, 1.42, rx=90, rz=180), depth=0.012)
    # The giant cone on the roof, leaning a little
    _cone_shape(p, (0, 0.1, 2.48), 3.4, ("ScoopPink", "ScoopVanilla", "ScoopMint"))
    # The music speaker
    p.cylinder((0, 0, 0), 0.09, 0.22, "CarChrome", segments=8, radius_top=0.2, xf=at(0, cab + 0.45, 2.6, rx=90))
    return m


@model("truck_mail", G, "White mail truck with blue and red stripes. Parts: WheelFL/FR/BL/BR.")
def truck_mail(m):
    p, cab, y0, y1 = _box_truck(m, "TruckWhite", "TruckWhite", "TruckWhite", 4.3, 2.15, hood=0.45)
    for side in (-1.0, 1.0):
        x = side * 1.0
        p.box((min(x, x + side * 0.012), cab + 0.1, 1.0), (max(x, x + side * 0.012), y1 - 0.1, 1.1), "MailBlue")
        p.box((min(x, x + side * 0.012), cab + 0.1, 0.92), (max(x, x + side * 0.012), y1 - 0.1, 0.97), "StopRed")
    _side_text(p, "MAIL", 0.42, "MailBlue", 0.95, 1.55, 1.0)
    p.text("MAIL", 0.34, "MailBlue", at(0, y1, 1.6, rx=90, rz=180), depth=0.012)
    # An envelope picture next to the letters on the back
    p.box((-0.2, y1 - 0.01, 1.08), (0.2, y1 + 0.012, 1.34), "SignWhite")
    p.block((0.24, 0.014, 0.02), "MailBlue", at(-0.09, y1 + 0.016, 1.27, ry=-32))
    p.block((0.24, 0.014, 0.02), "MailBlue", at(0.09, y1 + 0.016, 1.27, ry=32))
    return m


@model("truck_garbage", G, "Green garbage truck with an arm on its right side that empties the bins. Parts: WheelFL/FR/BL/BR, Arm (slides out along -X).")
def truck_garbage(m):
    p = m.root
    R = 0.44
    y0, y1 = -3.1, 3.1
    p.box((-0.85, y0 + 0.3, 0.45), (0.85, y1 - 0.2, 0.72), "CarTrim")
    # Cab: flat front, big windows
    p.rounded_box((-1.08, y0, 0.55), (1.08, y0 + 1.55, 2.4), "TruckWhite", bevel=0.1)
    p.box((-0.94, y0 - 0.015, 1.4), (0.94, y0 + 0.02, 2.15), "CarGlass")
    for side in (-1.0, 1.0):
        x = side * 1.08
        p.box((min(x, x + side * 0.012), y0 + 0.3, 1.4), (max(x, x + side * 0.012), y0 + 1.2, 2.1), "CarGlass")
    p.box((-1.0, y0 - 0.02, 1.12), (1.0, y0 + 0.02, 1.26), "GarbageGreen")
    # The big box, sloping down at the back, with ribs
    p.profile_x([(y0 + 1.7, 0.7), (y1 - 0.15, 0.7), (y1, 1.1), (y1 - 0.45, 2.72), (y0 + 1.7, 2.72)], -1.1, 1.1, "GarbageGreen")
    for i in range(6):
        y = y0 + 1.95 + i * 0.66
        for side in (-1.0, 1.0):
            x = side * 1.1
            p.box((min(x, x + side * 0.05), y - 0.05, 0.75), (max(x, x + side * 0.05), y + 0.05, 2.68), "GarbageDark")
    p.box((-1.12, y0 + 1.68, 2.66), (1.12, y1 - 0.5, 2.78), "GarbageDark")
    p.box((-0.8, y0 + 1.8, 2.72), (0.8, y0 + 3.0, 2.8), "TruckInside")  # where the trash goes in
    for side in (-1.0, 1.0):
        p.box((min(side * 1.15, side * 1.17), y0 + 2.7, 1.5), (max(side * 1.15, side * 1.17), y0 + 4.9, 2.1), "SignWhite")
    _side_text(p, "KEEP IT CLEAN", 0.24, "GarbageDark", y0 + 3.8, 1.8, 1.17)
    # Beacons
    for x in (-0.6, 0.6):
        p.cylinder((x, y0 + 0.7, 2.38), 0.08, 0.14, "CarBlinker", segments=8)
    _arches(p, 1.1, (y0 + 0.95, y1 - 1.25), R)
    _wheels(m, 0.92, y0 + 0.95, y1 - 1.25, R, width=0.34)
    _bumper(p, y0 - 0.02, 1.04, 0.52, "CarTrim", h=0.26)
    _bumper(p, y1, 1.04, 0.55, "CarTrim", h=0.2)
    _lights_front(p, y0, 1.0, 0.86, h=0.2, round_=True)
    _lights_back(p, y1 + 0.02, 1.0, 0.85, h=0.2, wide=0.24)
    _mirrors(p, "CarTrim", y0 + 0.1, 1.18, 1.8)
    # The grabbing arm, folded against the side behind the cab
    arm = m.part("Arm", (-1.1, y0 + 1.95, 1.0))
    arm.box((-1.24, y0 + 1.86, 0.92), (-0.6, y0 + 2.04, 1.08), "CarTrim")
    for dy in (-0.34, 0.34):
        arm.box((-1.46, y0 + 1.95 + dy - 0.05, 0.93), (-1.18, y0 + 1.95 + dy + 0.05, 1.07), "CarBlinker")
    arm.box((-1.28, y0 + 1.58, 0.9), (-1.18, y0 + 2.32, 1.1), "CarBlinker")
    return m


@model("ice_cream_cone", G, "An ice cream cone with two scoops and a cherry (0.36 m, a kid's idea of a big one).")
def ice_cream_cone(m):
    _cone_shape(m.root, (0, 0, 0), 1.1)
    return m


# --- Kids who play outside ---------------------------------------------------------

@model("kid_play_yellow", G, "Girl in a yellow shirt with a ponytail, playing outside. Same parts as the neighbors.")
def kid_play_yellow(m):
    person(m, KID, dict(skin="SkinBrown", hair="HairBlack", hair_style="ponytail", shirt="ShirtYellow",
                        sleeves="short", pants="Jeans", shoes="ShoePink"))
    return m


@model("kid_play_green", G, "Boy in a green shirt and shorts, playing outside.")
def kid_play_green(m):
    person(m, KID, dict(skin="SkinLight", hair="HairRed", shirt="ShirtGreen", sleeves="short",
                        pants="Khaki", shorts=True, socks="SneakerWhite", shoes="SneakerNavy"))
    return m


@model("kid_play_purple", G, "Girl in a purple shirt with curly hair, playing outside.")
def kid_play_purple(m):
    person(m, KID, dict(skin="SkinDeep", hair="HairBlack", hair_style="curly", shirt="ShirtPurple",
                        pants="PantsWhite", shoes="SneakerWhite"))
    return m


@model("kid_play_red", G, "Boy in a red shirt and a blue cap, playing outside.")
def kid_play_red(m):
    person(m, KID, dict(skin="SkinTan", hair="HairBrown", shirt="ShirtRed", sleeves="short",
                        pants="Jeans", shoes="SneakerGrey", hat="cap", hat_color="CapBlue"))
    return m


# --- Porches ------------------------------------------------------------------------

@model("rocking_chair", G, "White rocking chair with a blue cushion. The part Rock tips back and forth on its runners.")
def rocking_chair(m):
    r = m.part("Rock", (0, 0, 0))
    w = "RockerWhite"
    for x in (-0.27, 0.27):
        pts = [(-0.42, 0.075), (-0.2, 0.02), (0.05, 0.0), (0.3, 0.03), (0.5, 0.11)]
        for (ya, za), (yb, zb) in zip(pts, pts[1:]):
            _tube(r, (x, ya, za + 0.02), (x, yb, zb + 0.02), 0.022, w, segments=5)
        _tube(r, (x, -0.24, 0.04), (x, -0.24, 0.62), 0.022, w, segments=5)
        _tube(r, (x, 0.2, 0.04), (x, 0.36, 1.12), 0.022, w, segments=5)
        r.box((x - 0.045, -0.31, 0.61), (x + 0.045, 0.27, 0.645), w)
    r.box((-0.29, -0.28, 0.38), (0.29, 0.24, 0.42), w)
    r.rounded_box((-0.25, -0.25, 0.42), (0.25, 0.2, 0.48), "CushionBlue", bevel=0.02)
    for i in range(5):
        x = -0.2 + 0.1 * i
        r.block((0.05, 0.018, 0.62), w, at(x, 0.29, 0.78, rx=-8.4))
    r.box((-0.3, 0.31, 1.06), (0.3, 0.36, 1.16), w)
    return m


@model("porch_swing", G, "Wooden porch swing for two in its own frame. The part Swing hangs from the top bar.")
def porch_swing(m):
    p = m.root
    w = "SwingWood"
    H = 1.95
    for x in (-0.95, 0.95):
        _tube(p, (x, -0.5, 0.0), (x, 0, H), 0.04, w, segments=6)
        _tube(p, (x, 0.5, 0.0), (x, 0, H), 0.04, w, segments=6)
        _tube(p, (x, -0.33, 0.62), (x, 0.33, 0.62), 0.03, w, segments=6)
    _tube(p, (-1.02, 0, H), (1.02, 0, H), 0.045, w, segments=6)
    s = m.part("Swing", (0, 0, H))
    s.box((-0.72, -0.26, 0.42), (0.72, 0.22, 0.46), w)
    s.rounded_box((-0.68, -0.24, 0.46), (0.68, 0.18, 0.53), "CushionBlue", bevel=0.025)
    for i in range(4):
        s.block((1.44, 0.025, 0.09), w, at(0, 0.24 + 0.022 * i, 0.58 + 0.13 * i, rx=-9))
    for x in (-0.72, 0.72):
        s.box((x - 0.035, -0.26, 0.68), (x + 0.035, 0.28, 0.72), w)
        s.box((x - 0.03, -0.24, 0.44), (x + 0.03, -0.19, 0.7), w)
        _tube(s, (x, -0.22, 0.7), (x * 1.08, 0, H), 0.012, "MetalGrey", segments=4)
        _tube(s, (x, 0.26, 0.7), (x * 1.08, 0, H), 0.012, "MetalGrey", segments=4)
    return m


# --- Things that move in the wind -----------------------------------------------------

def _mount(m, at_point):
    x, y, z = at_point
    m.part("Mount", at_point).box((x - 0.03, y - 0.02, z - 0.05), (x + 0.03, y + 0.05, z + 0.05), "DarkMetal")


@model("flag_porch", G, "Stars and stripes on a pole that leans out from a porch post. Parts: Mount (against the post), Cloth.")
def flag_porch(m):
    z0 = 1.0
    _mount(m, (0, 0, z0))
    d = Vector((0, -0.74, 0.67)).normalized()
    a = Vector((0, 0, z0))
    _tube(m.root, a, a + d * 1.75, 0.016, "RockerWhite")
    m.root.ball(a + d * 1.77, 0.035, "TagGold", detail=1)
    # The cloth hangs from the pole. Rows go down (stripes), columns along the pole.
    cloth = m.part("Cloth", tuple(a + d * 0.55))
    cols, rows = 10, 13
    drop = 0.86

    def pt(i, j):
        q = a + d * (0.55 + 1.15 * i / cols)
        # The free end droops and gathers a bit, like real cloth.
        x = 0.05 * math.sin(i * 1.1) * j / rows
        return (x, q.y + 0.10 * j / rows, q.z - drop * j / rows)
    for i in range(cols):
        for j in range(rows):
            blue = i >= cols - 4 and j < 7  # the blue corner is up at the pole's tip
            mat = "ClothBlue" if blue else ("ClothRed" if j % 2 == 0 else "ClothWhite")
            _face(cloth, [pt(i, j), pt(i, j + 1), pt(i + 1, j + 1), pt(i + 1, j)], mat)
            if blue and (i + j) % 2 == 0:
                c = (Vector(pt(i, j)) + Vector(pt(i + 1, j + 1))) / 2
                for dx in (-0.006, 0.006):
                    _face(cloth, [c + Vector((dx, 0.02, 0)), c + Vector((dx, 0, 0.02)), c + Vector((dx, -0.02, 0)), c + Vector((dx, 0, -0.02))], "ClothWhite")
    return m


@model("flag_garden", G, "Little garden flag with a sun on it, on a black metal stand. Part: Cloth.")
def flag_garden(m):
    p = m.root
    _tube(p, (-0.24, 0, 0), (-0.24, 0, 1.0), 0.012, "DarkMetal", segments=5)
    _tube(p, (-0.24, 0, 0.98), (0.24, 0, 0.98), 0.012, "DarkMetal", segments=5)
    c = m.part("Cloth", (0, 0, 0.97))
    for j in range(8):
        z1, z0 = 0.96 - j * 0.072, 0.96 - (j + 1) * 0.072
        mat = "ClothSky" if j < 5 else "ClothLeaf"
        _face(c, [(-0.2, 0, z0), (0.2, 0, z0), (0.2, 0, z1), (-0.2, 0, z1)], mat)
    for y in (-0.006, 0.006):
        ring = [(0.1 * math.cos(math.pi * k / 5), y, 0.68 + 0.1 * math.sin(math.pi * k / 5)) for k in range(10)]
        _face(c, ring, "ClothSun")
    return m


@model("wind_chime", G, "Wind chime that hangs from a porch ceiling. Parts: Mount (at the top), Sway.")
def wind_chime(m):
    z = 0.85
    _mount(m, (0, 0, z))
    s = m.part("Sway", (0, 0, z))
    for k in range(5):
        a = 2 * math.pi * k / 5
        x, y = 0.075 * math.cos(a), 0.075 * math.sin(a)
        _tube(s, (0, 0, z), (x, y, z - 0.2), 0.004, "DarkMetal", segments=3)
        n = 0.3 + 0.06 * k
        s.cylinder((x, y, z - 0.25 - n), 0.014, n, "ChimeMetal", segments=6)
    s.cylinder((0, 0, z - 0.225), 0.1, 0.025, "SwingWood", segments=10)
    _tube(s, (0, 0, z - 0.2), (0, 0, 0.12), 0.004, "DarkMetal", segments=3)
    s.cylinder((0, 0, 0.32), 0.04, 0.02, "SwingWood", segments=8)
    _face(s, [(-0.05, 0, 0.1), (0, 0, 0.0), (0.05, 0, 0.1), (0, 0, 0.17)], "PinBlue")
    return m


@model("pinwheel", G, "Bright pinwheel on a stick for flower beds. Part: Spin (turns around the way it faces).")
def pinwheel(m):
    p = m.root
    _tube(p, (0, 0.02, 0), (0, 0.02, 0.72), 0.01, "RockerWhite", segments=5)
    s = m.part("Spin", (0, -0.03, 0.72))
    mats = ("PinPink", "PinYellow", "PinBlue", "PinGreen", "PinPink", "PinBlue")
    for k, mat in enumerate(mats):
        a = 2 * math.pi * k / 6
        b = a + 0.85
        r = 0.2

        def q(ang, rad, y):
            return (rad * math.cos(ang), y, 0.72 + rad * math.sin(ang))
        _face(s, [q(a, 0.01, -0.03), q(a, r, -0.03), q((a + b) / 2, r * 0.92, -0.075)], mat)
        _face(s, [q(a, 0.01, -0.03), q((a + b) / 2, r * 0.92, -0.075), q(b, r * 0.45, -0.06)], "SignWhite")
    s.ball((0, -0.06, 0.72), 0.022, "PinYellow", detail=1)
    return m


# --- Birds and umbrellas ----------------------------------------------------------------

@model("bird_robin", G, "Robin with its wings half open (the game folds and flaps them). Parts: WingL, WingR.")
def bird_robin(m):
    p = m.root
    z = 0.09
    p.ball((0, 0, z), 0.05, "RobinBrown", scale=(0.85, 1.4, 0.95), detail=2)
    p.ball((0, -0.03, z - 0.008), 0.044, "RobinOrange", scale=(0.85, 1.1, 0.95), detail=1)
    p.ball((0, -0.065, z + 0.05), 0.031, "RobinWing", detail=1)
    p.cylinder((0, 0, 0), 0.009, 0.03, "BeakOrange", segments=4, radius_top=0.0, xf=at(0, -0.09, z + 0.048, rx=90))
    for x in (-1, 1):
        p.ball((x * 0.022, -0.082, z + 0.058), 0.006, "EyeDark", detail=1)
        _tube(p, (x * 0.018, 0, 0), (x * 0.018, 0, z - 0.03), 0.004, "BeakOrange", segments=3)
    _face(p, [(-0.012, 0.055, z), (0.012, 0.055, z), (0.024, 0.15, z + 0.012), (-0.024, 0.15, z + 0.012)], "RobinWing")
    for side, name in ((1, "WingL"), (-1, "WingR")):
        w = m.part(name, (side * 0.035, 0, z + 0.02))
        x0 = side * 0.03
        _face(w, [(x0, -0.045, z + 0.02), (x0 + side * 0.09, -0.05, z + 0.02), (x0 + side * 0.17, 0.02, z + 0.02),
                  (x0 + side * 0.09, 0.045, z + 0.02), (x0, 0.06, z + 0.02)], "RobinWing")
    return m


@model("umbrella", G, "Open umbrella held by its handle (the origin is the hand).")
def umbrella(m):
    p = m.root
    _tube(p, (0, 0, 0), (0, 0, 0.95), 0.012, "DarkMetal", segments=5)
    n, r, top, rim = 8, 0.62, 1.02, 0.78
    for k in range(n):
        a, b = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        mat = "UmbrellaTop" if k % 2 == 0 else "UmbrellaTrim"

        def q(ang, f):
            return (r * f * math.cos(ang), r * f * math.sin(ang), top - (top - rim) * f * f)
        _face(p, [q(a, 0.0), q(a, 0.55), q(b, 0.55)], mat)
        _face(p, [q(a, 0.55), q(a, 1.0), q(b, 1.0), q(b, 0.55)], mat)
    p.cylinder((0, 0, top - 0.01), 0.012, 0.07, "DarkMetal", segments=5)
    return m


# --- Yard sales ----------------------------------------------------------------------------

def _table(p, w=1.7, d=0.75, h=0.74, cloth=None):
    p.box((-w / 2, -d / 2, h - 0.04), (w / 2, d / 2, h), "TableTop")
    for x in (-w / 2 + 0.12, w / 2 - 0.12):
        for y in (-d / 2 + 0.08, d / 2 - 0.08):
            _tube(p, (x, y, 0), (x, y, h - 0.03), 0.017, "MetalGrey", segments=5)
    if cloth:
        p.box((-w / 2 - 0.02, -d / 2 - 0.02, h - 0.24), (w / 2 + 0.02, d / 2 + 0.02, h + 0.008), cloth)


@model("yard_sale_table_toys", G, "Yard sale table with toys, books, a lamp and a teddy bear.")
def yard_sale_table_toys(m):
    p, h = m.root, 0.75
    _table(p, cloth="ClothCheck")
    for i, mat in enumerate(("PinBlue", "ShirtRed", "ShirtGreen", "PinYellow", "ShirtPurple")):  # a row of books
        p.box((-0.78 + 0.055 * i, 0.02, h), (-0.735 + 0.055 * i, 0.24, h + 0.22 + 0.02 * (i % 3)), mat)
    p.cylinder((-0.3, 0.1, h), 0.08, 0.03, "TagGold", segments=8)  # lamp
    _tube(p, (-0.3, 0.1, h), (-0.3, 0.1, h + 0.32), 0.014, "TagGold", segments=5)
    p.cylinder((-0.3, 0.1, h + 0.28), 0.15, 0.2, "LampShade", segments=10, radius_top=0.09)
    p.ball((0.06, 0.06, h + 0.11), 0.11, "FurBrown", detail=1)  # teddy bear
    p.ball((0.06, 0.04, h + 0.27), 0.08, "FurBrown", detail=1)
    for x in (-0.055, 0.055):
        p.ball((0.06 + x, 0.05, h + 0.34), 0.03, "FurBrown", detail=1)
        p.ball((0.06 + x * 1.7, -0.02, h + 0.05), 0.045, "FurCream", detail=1)
    p.rounded_box((0.3, -0.24, h + 0.04), (0.62, -0.1, h + 0.12), "ShirtRed", bevel=0.02)  # toy car
    p.rounded_box((0.38, -0.22, h + 0.1), (0.54, -0.12, h + 0.17), "PinBlue", bevel=0.015)
    for x in (0.36, 0.56):
        for y in (-0.25, -0.1):
            p.cylinder((0, 0, 0), 0.035, 0.02, "SeatBlack", segments=8, xf=at(x, y, h + 0.04, rx=90))
    p.cylinder((0.6, 0.16, h), 0.1, 0.1, "PinYellow", segments=10)  # drum
    for x, y, mat in ((-0.62, -0.22, "PinPink"), (-0.45, -0.2, "SignWhite"), (-0.15, -0.24, "PinGreen")):
        p.cylinder((x, y, h), 0.045, 0.1, mat, segments=8)  # cups
    p.rounded_box((-0.6, -0.1, 0.0), (-0.1, 0.35, 0.34), "Cardboard", bevel=0.01)  # box under the table
    p.ball((0.45, 0.05, 0.16), 0.16, "PlayRed", detail=2)
    return m


@model("yard_sale_table_stuff", G, "Yard sale table with a radio, vases, a clock, records and plates.")
def yard_sale_table_stuff(m):
    p, h = m.root, 0.74
    _table(p)
    p.rounded_box((-0.76, -0.1, h), (-0.3, 0.12, h + 0.28), "ShirtRed", bevel=0.03)  # radio
    for x in (-0.65, -0.41):
        p.cylinder((0, 0, 0), 0.08, 0.02, "SeatBlack", segments=10, xf=at(x, -0.1, h + 0.13, rx=90))
    _tube(p, (-0.36, 0.05, h + 0.28), (-0.22, 0.05, h + 0.52), 0.006, "MetalGrey", segments=4)
    p.cylinder((-0.08, 0.12, h), 0.05, 0.2, "PinBlue", segments=9, radius_top=0.075)
    p.cylinder((0.1, 0.18, h), 0.07, 0.15, "ShirtGreen", segments=9, radius_top=0.04)
    p.box((0.3, 0.0, h), (0.62, 0.3, h + 0.26), "Cardboard")  # records in a box
    for i, mat in enumerate(("PinPink", "PinYellow", "PinGreen", "SignWhite")):
        p.box((0.32, 0.04 + 0.065 * i, h + 0.05), (0.6, 0.06 + 0.065 * i, h + 0.33), mat)
    for i in range(4):
        p.cylinder((0.05, -0.2, h + 0.012 * i), 0.11 - 0.006 * i, 0.01, "SignWhite", segments=10)
    p.cylinder((0, 0, 0), 0.1, 0.05, "PinYellow", segments=10, xf=at(0.42, -0.2, h + 0.11, rx=90))  # clock
    p.cylinder((0, 0, 0.05), 0.08, 0.006, "SignWhite", segments=10, xf=at(0.42, -0.2, h + 0.11, rx=90))
    p.rounded_box((0.1, -0.2, 0), (0.6, 0.2, 0.36), "Cardboard", bevel=0.01)
    return m


@model("yard_sale_rack", G, "Clothes rack with shirts on hangers and a rug rolled out beside it.")
def yard_sale_rack(m):
    p = m.root
    for x in (-0.75, 0.75):
        _tube(p, (x, 0, 0.03), (x, 0, 1.45), 0.018, "MetalGrey", segments=5)
        _tube(p, (x, -0.28, 0.03), (x, 0.28, 0.03), 0.018, "MetalGrey", segments=5)
    _tube(p, (-0.78, 0, 1.45), (0.78, 0, 1.45), 0.018, "MetalGrey", segments=5)
    for i, mat in enumerate(("ShirtYellow", "SweaterTeal", "FlannelRed", "ShirtPurple", "Jeans", "ShirtGreen", "ShirtPink", "CardiganLavender")):
        x = -0.62 + 0.175 * i
        n = 0.62 + 0.1 * ((i * 3) % 4)
        p.rounded_box((x - 0.035, -0.21, 1.36 - n), (x + 0.035, 0.21, 1.36), mat, bevel=0.03)
        _tube(p, (x, 0, 1.34), (x, 0, 1.46), 0.006, "DarkMetal", segments=3)
    return m


@model("yard_sale_rug", G, "A patterned rug laid out on the grass.")
def yard_sale_rug(m):
    p = m.root
    p.box((-0.9, -0.6, 0), (0.9, 0.6, 0.02), "RugTeal")
    p.box((-0.76, -0.46, 0.0), (0.76, 0.46, 0.026), "ClothCheck")
    p.box((-0.62, -0.32, 0.0), (0.62, 0.32, 0.031), "LampShade")
    for x in (-0.36, 0.0, 0.36):
        p.block((0.26, 0.26, 0.01), "RugTeal", at(x, 0, 0.032, rz=45))
    return m


@model("yard_sale_sign", G, "YARD SALE sign on a stick with balloons.")
def yard_sale_sign(m):
    p = m.root
    p.box((-0.03, 0, 0), (0.03, 0.05, 1.1), "PostWood")
    p.box((-0.52, -0.03, 0.62), (0.52, 0.0, 1.22), "PinYellow")
    p.text("YARD", 0.27, "ClothBlue", at(0, -0.03, 1.06, rx=90), depth=0.012)
    p.text("SALE", 0.27, "ClothBlue", at(0, -0.03, 0.79, rx=90), depth=0.012)
    for x, z, mat in ((-0.45, 1.78, "PinPink"), (-0.28, 1.95, "PinBlue"), (-0.62, 2.0, "PinGreen")):
        _tube(p, (-0.48, 0.0, 1.2), (x, 0, z - 0.14), 0.004, "SignWhite", segments=3)
        p.ball((x, 0, z), 0.13, mat, scale=(1, 1, 1.2), detail=2)
    return m


# --- Inside a garage --------------------------------------------------------------------------

@model("garage_inside", G, "What you see through an open garage door: walls, shelves, a workbench, tools, a bike and boxes. The doorway is at Y = 0, 3.1 m wide and 2.25 m high; the room goes back 3.4 m.")
def garage_inside(m):
    p = m.root
    W, H, D = 1.55, 2.25, 3.4
    p.box((-W, 0, 0.0), (W, D, 0.03), "FloorInside")
    p.box((-W, D - 0.04, 0.03), (W, D, H), "WallInside")
    for side in (-1, 1):
        x = side * W
        p.box((min(x, x - side * 0.03), 0, 0.03), (max(x, x - side * 0.03), D, H), "WallInside")
    p.box((-W, 0, H - 0.03), (W, D, H), "WallInside")
    # The rolled-up door, just showing at the top
    p.box((-W, 0.02, H - 0.3), (W, 0.14, H), "GarageDoor")
    p.box((-W, 0.0, H - 0.32), (W, 0.14, H - 0.29), "DarkMetal")
    # Shelves on the left with bins and paint cans
    x0, x1 = -W + 0.05, -W + 0.5
    for z in (0.45, 0.95, 1.45):
        p.box((x0, 1.1, z), (x1, 3.2, z + 0.03), "SwingWood")
    for y in (1.1, 3.16):
        for x in (x0, x1 - 0.04):
            p.box((x, y, 0.03), (x + 0.04, y + 0.04, 1.75), "SwingWood")
    cols = ("PinBlue", "Cardboard", "PlayRed", "Cardboard", "ShirtGreen", "SignWhite", "PinYellow", "Cardboard", "MailBlue")
    for k in range(12):
        z = (0.06, 0.48, 0.98, 1.48)[k // 3]
        y = 1.2 + (k % 3) * 0.66
        p.rounded_box((x0 + 0.05, y, z), (x1 - 0.03, y + 0.5, z + 0.24 + 0.05 * (k % 3)), cols[(k * 4) % 9], bevel=0.02)
    # Workbench at the back under a pegboard full of tools
    p.box((-0.85, D - 0.62, 0.82), (1.4, D - 0.05, 0.88), "SwingWood")
    for x in (-0.8, 1.33):
        for y in (D - 0.6, D - 0.12):
            p.box((x, y, 0.03), (x + 0.06, y + 0.06, 0.82), "SwingWood")
    p.box((-0.8, D - 0.07, 1.08), (1.35, D - 0.04, 1.9), "Pegboard")
    y = D - 0.1
    for i in range(7):
        x = -0.65 + 0.3 * i
        head = ("MetalGrey", "PlayRed", "SeatBlack")[i % 3]
        p.box((x - 0.015, y, 1.22), (x + 0.015, y + 0.03, 1.62), "PostWood" if i % 2 == 0 else "PinYellow")
        p.box((x - 0.07, y - 0.01, 1.6), (x + 0.07, y + 0.03, 1.7), head)
    p.rounded_box((0.8, D - 0.45, 0.88), (1.25, D - 0.2, 1.08), "PlayRed", bevel=0.02)  # toolbox
    p.box((0.98, D - 0.36, 1.08), (1.07, D - 0.3, 1.14), "DarkMetal")
    # A bike leaning by the right wall
    bx = W - 0.28
    R = 0.3
    for yy in (0.95, 1.95):
        turn = at(bx, yy, 0.03 + R, ry=90)
        p.ring((0, 0, 0), R - 0.025, 0.025, "Tire", segments=14, xf=turn)
        for a in (0, 60, 120):
            p.block((0.008, R * 1.8, 0.012), "Rim", at(bx, yy, 0.03 + R, rx=a))
    a, b, c, d = (bx, 1.95, 0.33), (bx, 1.5, 0.33), (bx, 1.66, 0.8), (bx, 1.12, 0.82)
    for u, v in ((a, b), (b, c), (a, c), (c, d), (b, d), (d, (bx, 0.95, 0.33))):
        _tube(p, u, v, 0.018, "ScooterBlue", segments=5)
    p.rounded_box((bx - 0.07, 1.6, 0.86), (bx + 0.07, 1.86, 0.92), "SeatBlack", bevel=0.02)
    _tube(p, d, (bx, 1.08, 0.98), 0.015, "Rim", segments=5)
    _tube(p, (bx - 0.25, 1.1, 0.98), (bx + 0.2, 1.1, 0.98), 0.015, "SeatBlack", segments=5)
    # A lawn mower and a stack of boxes
    p.rounded_box((-0.55, 1.5, 0.12), (0.0, 2.1, 0.34), "PlayRed", bevel=0.05)
    p.cylinder((-0.28, 1.8, 0.34), 0.12, 0.14, "SeatBlack", segments=8)
    for x in (-0.58, 0.03):
        for yy in (1.55, 2.05):
            p.cylinder((0, 0, -0.03), 0.1, 0.06, "Tire", segments=10, xf=at(x, yy, 0.13, ry=90))
    for x in (-0.5, -0.05):
        _tube(p, (x, 2.05, 0.3), (x, 2.5, 0.98), 0.014, "MetalGrey", segments=5)
    _tube(p, (-0.5, 2.5, 0.98), (-0.05, 2.5, 0.98), 0.018, "SeatBlack", segments=5)
    p.rounded_box((0.35, 2.3, 0.03), (0.95, 2.72, 0.42), "Cardboard", bevel=0.01)
    p.rounded_box((0.42, 2.34, 0.42), (0.88, 2.68, 0.72), "Cardboard", bevel=0.01)
    p.box((0.62, 2.29, 0.03), (0.68, 2.73, 0.425), "LampShade")
    # A light on the ceiling (glows like the porch lights, so it shows at night)
    p.box((-0.5, 1.5, H - 0.1), (0.5, 1.7, H - 0.03), "LampGlow")
    return m
