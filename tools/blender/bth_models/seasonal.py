"""Seasonal decorations: what neighbors put out for each time of year.

* Autumn: pumpkins (big, small, white, green-striped, stacked), a carved
  jack-o'-lantern that glows at night, a hay bale, corn stalks, a scarecrow
  and a fall wreath for the front door.
* Winter: blow-up yard inflatables: Santa, a snowman and a gingerbread kid.
  They glow softly from inside at night and wobble in the wind.
* Spring: flowers growing around the houses: rows of tulips, daffodil
  clumps, a mixed spring flower bed and pots of pansies for the porch.

They're placed by scripts/yard_life/yard_dresser.gd (the "Dress the yards"
button in the Builder), on porches, steps, lawns and along the houses, and
only show up in their own season. Each is also a props/ scene you can place
by hand.

Materials with "Glow" in the name light up at night when placed by the
yard dresser (PropScatter gives them a night glow).

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
Sizes are real-world meters.
"""

import math

import bmesh
from mathutils import Matrix, Vector

from . import model
from .kit import PALETTE, DOUBLE_SIDED, at
from .people import _srgb, _tube

G = "seasonal"

PALETTE.update({
    # Pumpkins and gourds
    "PumpkinOrange": _srgb(0.93, 0.47, 0.10, 0.7),
    "PumpkinDeep": _srgb(0.80, 0.36, 0.07, 0.7),
    "PumpkinWhite": _srgb(0.93, 0.90, 0.80, 0.7),
    "PumpkinGreen": _srgb(0.30, 0.42, 0.22, 0.7),
    "PumpkinStripe": _srgb(0.84, 0.80, 0.56, 0.7),
    "PumpkinYellow": _srgb(0.96, 0.74, 0.20, 0.7),
    "PumpkinStem": _srgb(0.36, 0.32, 0.16, 0.9),
    "PumpkinGlow": _srgb(0.40, 0.18, 0.04, 0.9),   # the carved face: dark by day, glows at night
    "GourdGreen": _srgb(0.24, 0.40, 0.16, 0.7),
    # Hay, corn and the scarecrow
    "HayGold": _srgb(0.86, 0.72, 0.38, 0.95),
    "HayDark": _srgb(0.70, 0.56, 0.28, 0.95),
    "Twine": _srgb(0.50, 0.38, 0.22, 0.95),
    "CornStalk": _srgb(0.80, 0.68, 0.42, 0.95),
    "CornLeaf": _srgb(0.74, 0.62, 0.38, 0.95),
    "Burlap": _srgb(0.76, 0.62, 0.42, 0.95),
    "PlaidRed": _srgb(0.72, 0.16, 0.12, 0.9),
    "PlaidDark": _srgb(0.30, 0.10, 0.08, 0.9),
    "OverallBlue": _srgb(0.24, 0.36, 0.58, 0.9),
    "StrawHat": _srgb(0.90, 0.78, 0.46, 0.95),
    "PostWood": _srgb(0.42, 0.30, 0.18, 0.9),
    "StitchBlack": _srgb(0.10, 0.08, 0.07, 0.9),
    # Fall wreath
    "WreathGold": _srgb(0.90, 0.64, 0.18, 0.85),
    "WreathRust": _srgb(0.70, 0.30, 0.12, 0.85),
    "WreathRed": _srgb(0.62, 0.16, 0.12, 0.85),
    "WreathTwig": _srgb(0.36, 0.25, 0.15, 0.95),
    "RibbonBurgundy": _srgb(0.50, 0.10, 0.16, 0.6),
    # Inflatables (shiny nylon)
    "InflateRed": _srgb(0.88, 0.12, 0.12, 0.45),
    "InflateWhite": _srgb(0.97, 0.97, 0.96, 0.45),
    "InflateBlack": _srgb(0.10, 0.10, 0.12, 0.45),
    "InflateSkin": _srgb(0.98, 0.80, 0.68, 0.45),
    "InflatePink": _srgb(0.96, 0.55, 0.58, 0.45),
    "InflateGold": _srgb(0.98, 0.80, 0.24, 0.45),
    "InflateOrange": _srgb(0.98, 0.52, 0.12, 0.45),
    "InflateBlue": _srgb(0.24, 0.52, 0.92, 0.45),
    "InflateGreen": _srgb(0.16, 0.66, 0.30, 0.45),
    "Gingerbread": _srgb(0.70, 0.40, 0.18, 0.5),
    "Icing": _srgb(0.99, 0.99, 0.97, 0.5),
    "StakeGrey": _srgb(0.35, 0.36, 0.38, 0.6, 0.3),
    "Tether": _srgb(0.20, 0.20, 0.22, 0.7),
    # Spring flowers
    "TulipRed": _srgb(0.88, 0.14, 0.16, 0.7),
    "TulipPink": _srgb(0.98, 0.52, 0.70, 0.7),
    "TulipYellow": _srgb(0.99, 0.84, 0.20, 0.7),
    "TulipWhite": _srgb(0.97, 0.96, 0.92, 0.7),
    "TulipPurple": _srgb(0.52, 0.26, 0.66, 0.7),
    "TulipOrange": _srgb(0.98, 0.50, 0.16, 0.7),
    "DaffodilYellow": _srgb(0.99, 0.88, 0.22, 0.7),
    "DaffodilCup": _srgb(0.99, 0.62, 0.12, 0.7),
    "HyacinthBlue": _srgb(0.42, 0.44, 0.88, 0.7),
    "HyacinthPink": _srgb(0.96, 0.62, 0.78, 0.7),
    "PansyPurple": _srgb(0.46, 0.24, 0.72, 0.7),
    "PansyYellow": _srgb(0.98, 0.86, 0.30, 0.7),
    "PansyWhite": _srgb(0.96, 0.95, 0.98, 0.7),
    "PansyEye": _srgb(0.18, 0.08, 0.20, 0.7),
    "SpringStem": _srgb(0.30, 0.55, 0.22, 0.8),
    "SpringLeaf": _srgb(0.36, 0.60, 0.28, 0.8),
    "SoilDark": _srgb(0.22, 0.15, 0.10, 0.97),
    "PotClay": _srgb(0.74, 0.40, 0.26, 0.85),
    "PotBlue": _srgb(0.24, 0.40, 0.62, 0.6),
})
DOUBLE_SIDED.update({"CornLeaf", "SpringLeaf", "TulipRed", "TulipPink", "TulipYellow", "TulipWhite",
                     "TulipPurple", "TulipOrange", "DaffodilYellow", "WreathGold", "WreathRust", "WreathRed"})


# --- Little helpers -----------------------------------------------------------------

def _egg(p, xf, radius, mat, scale=(1, 1, 1), detail=1):
    """A ball squashed by scale, then turned and moved by xf."""
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=detail, radius=radius,
                               matrix=xf @ Matrix.Diagonal((*scale, 1.0)))
    p._merge(tmp, mat)


def _pumpkin(p, r, x, y, z, rad, mat="PumpkinOrange", tall=0.72, lobes=8, stem=True, stripe=None, turn=0.0):
    """A ribbed pumpkin sitting on (x, y, z): lobes around a middle, and a stem."""
    h = rad * tall
    for k in range(lobes):
        a = turn + 360.0 * k / lobes
        lm = stripe if (stripe and k % 2) else mat
        xf = at(x, y, z + h, rz=a) @ at(rad * 0.42, 0, 0)
        _egg(p, xf, 1.0, lm, scale=(rad * 0.58, rad * 0.40, h), detail=2)
    _egg(p, at(x, y, z + h), 1.0, mat, scale=(rad * 0.8, rad * 0.8, h * 0.98), detail=1)
    if stem:
        lean = r.uniform(-18, 18)
        _tube(p, (x, y, z + h * 1.85), (x + math.sin(math.radians(lean)) * rad * 0.25, y, z + h * 2.0 + rad * 0.28),
              rad * 0.09, "PumpkinStem", segments=6, radius_b=rad * 0.06)


def _gourd(p, r, x, y, z, s, mat):
    """A little bumpy gourd lying on its side."""
    _egg(p, at(x, y, z + s * 0.5, rz=r.uniform(0, 180)), 1.0, mat, scale=(s * 1.1, s * 0.6, s * 0.5), detail=1)


def _face(p, x, y_front, z, s):
    """A carved jack-o'-lantern face (two eyes, a nose and a toothy grin) facing -Y."""
    xf = lambda dx, dz: at(x + dx, y_front, z + dz, rx=90)  # outline (x, up), pushed toward -Y
    d = s * 0.35
    for side in (-1, 1):
        p.prism([(-0.09 * s, -0.05 * s), (0.09 * s, -0.05 * s), (0.0, 0.09 * s)], d, "PumpkinGlow",
                xf(side * 0.22 * s, 0.18 * s))
    p.prism([(-0.05 * s, -0.04 * s), (0.05 * s, -0.04 * s), (0.0, 0.05 * s)], d, "PumpkinGlow", xf(0, 0.03 * s))
    grin = [(-0.34, 0.0), (-0.2, -0.1), (-0.12, -0.05), (-0.06, -0.15), (0.06, -0.15), (0.12, -0.05),
            (0.2, -0.1), (0.34, 0.0), (0.2, -0.04), (0.08, -0.06), (0.0, -0.02), (-0.08, -0.06), (-0.2, -0.04)]
    p.prism([(gx * s, gz * s) for gx, gz in grin], d, "PumpkinGlow", xf(0, -0.12 * s))


# --- Autumn ---------------------------------------------------------------------------

@model("pumpkin_big", G, "One big orange pumpkin (about 0.5 m). Autumn only. For porches, steps and yards.")
def pumpkin_big(m):
    _pumpkin(m.root, m.rand, 0, 0, 0, 0.27, "PumpkinOrange", tall=0.75, lobes=9)
    return m


@model("pumpkin_small", G, "A small pie pumpkin next to a little white one, for step edges. Autumn only. No collision.")
def pumpkin_small(m):
    p = m.root
    r = m.rand
    _pumpkin(p, r, -0.06, 0.02, 0, 0.15, "PumpkinDeep", tall=0.8, lobes=7)
    _pumpkin(p, r, 0.17, -0.06, 0, 0.1, "PumpkinWhite", tall=0.7, lobes=6)
    return m


@model("pumpkin_trio", G, "Three pumpkins together: a big orange one, a white one and a green-striped one, with a little gourd. Autumn only.")
def pumpkin_trio(m):
    p = m.root
    r = m.rand
    _pumpkin(p, r, -0.22, 0.05, 0, 0.25, "PumpkinOrange", lobes=9)
    _pumpkin(p, r, 0.24, 0.1, 0, 0.19, "PumpkinWhite", tall=0.65, lobes=8)
    _pumpkin(p, r, 0.08, -0.25, 0, 0.13, "PumpkinGreen", tall=0.7, lobes=8, stripe="PumpkinStripe")
    _gourd(p, r, -0.2, -0.3, 0, 0.07, "PumpkinYellow")
    return m


@model("pumpkin_stack", G, "A stack of three pumpkins (big orange, white, little orange on top), about 0.8 m tall. Autumn porches.")
def pumpkin_stack(m):
    p = m.root
    r = m.rand
    _pumpkin(p, r, 0, 0, 0, 0.3, "PumpkinOrange", tall=0.68, lobes=10, stem=False)
    z = 0.3 * 0.68 * 1.9
    _pumpkin(p, r, 0, 0, z, 0.21, "PumpkinWhite", tall=0.66, lobes=8, stem=False, turn=15)
    z += 0.21 * 0.66 * 1.85
    _pumpkin(p, r, 0, 0, z, 0.13, "PumpkinDeep", tall=0.8, lobes=7)
    return m


@model("jack_o_lantern", G, "A carved jack-o'-lantern with a happy face (front is -Y). The face glows at night. Autumn only.")
def jack_o_lantern(m):
    p = m.root
    r = m.rand
    rad = 0.24
    _pumpkin(p, r, 0, 0, 0, rad, "PumpkinOrange", tall=0.8, lobes=9, turn=20)
    _face(p, 0, -rad * 0.86, rad * 0.8, rad * 1.0)
    return m


@model("hay_bale_pumpkins", G, "A hay bale (1 x 0.5 m) with pumpkins and gourds on top. Autumn only.")
def hay_bale_pumpkins(m):
    p = m.root
    r = m.rand
    p.rounded_box((-0.5, -0.25, 0), (0.5, 0.25, 0.42), "HayGold", bevel=0.05)
    for i in range(36):
        x = r.uniform(-0.48, 0.48)
        side = r.choice((-1, 1))
        p.block((r.uniform(0.08, 0.16), 0.01, 0.012), "HayDark",
                at(x, side * 0.252, r.uniform(0.04, 0.38), ry=r.uniform(-30, 30)))
    for i in range(20):
        p.block((r.uniform(0.1, 0.2), 0.012, 0.01), "HayDark",
                at(r.uniform(-0.45, 0.45), r.uniform(-0.22, 0.22), 0.425, rz=r.uniform(0, 180)))
    for x in (-0.28, 0.28):
        p.box((x - 0.012, -0.26, -0.005), (x + 0.012, 0.26, 0.43), "Twine")
    _pumpkin(p, r, -0.2, 0.02, 0.42, 0.2, "PumpkinOrange", lobes=9)
    _pumpkin(p, r, 0.2, 0.06, 0.42, 0.13, "PumpkinWhite", tall=0.7, lobes=7)
    _gourd(p, r, 0.24, -0.14, 0.42, 0.07, "GourdGreen")
    _gourd(p, r, 0.04, -0.16, 0.42, 0.06, "PumpkinYellow")
    _pumpkin(p, r, 0.38, -0.42, 0, 0.14, "PumpkinDeep", lobes=7)
    return m


@model("corn_stalks", G, "A bundle of dried corn stalks tied with twine (1.9 m), for beside a porch or post. Autumn only.")
def corn_stalks(m):
    p = m.root
    r = m.rand
    for k in range(9):
        a = 360.0 * k / 9 + r.uniform(-15, 15)
        spread = r.uniform(0.12, 0.2)
        bx, by = math.cos(math.radians(a)) * spread, math.sin(math.radians(a)) * spread
        top = (bx * 1.3 + r.uniform(-0.05, 0.05), by * 1.3 + r.uniform(-0.05, 0.05), r.uniform(1.7, 2.0))
        mid = (bx * 0.15, by * 0.15, 0.85)
        _tube(p, (bx, by, 0), mid, 0.018, "CornStalk", segments=5)
        _tube(p, mid, top, 0.016, "CornStalk", segments=5, radius_b=0.008)
        # A few dry leaves hanging off each stalk
        for j in range(3):
            t = r.uniform(0.3, 0.8)
            q = Vector(mid).lerp(Vector(top), t)
            xf = at(q.x, q.y, q.z, rz=a + r.uniform(-60, 60)) @ at(0.2, 0, -0.1, ry=r.uniform(40, 70))
            p.block((0.45, 0.06, 0.004), "CornLeaf", xf)
    p.cylinder((0, 0, 0.78), 0.075, 0.08, "Twine", segments=8)
    for side in (-1, 1):
        p.block((0.04, 0.18, 0.01), "Twine", at(side * 0.05, -0.12, 0.74, rz=side * 25, rx=60))
    return m


@model("scarecrow", G, "A friendly scarecrow on a post (1.7 m): straw hat, plaid shirt and overalls, straw at the cuffs. Autumn yards.")
def scarecrow(m):
    p = m.root
    r = m.rand
    p.box((-0.04, -0.04, 0), (0.04, 0.04, 1.5), "PostWood")
    p.box((-0.7, -0.03, 1.12), (0.7, 0.03, 1.18), "PostWood")
    # Overalls and shirt
    p.rounded_box((-0.22, -0.13, 0.55), (0.22, 0.13, 1.0), "OverallBlue", bevel=0.05)
    for side in (-1, 1):
        p.rounded_box((side * 0.03, -0.11, 0.18), (side * 0.2, 0.11, 0.6), "OverallBlue", bevel=0.04)
        for i in range(5):
            p.block((0.03, 0.01, r.uniform(0.1, 0.16)), "HayGold",
                    at(side * 0.115 + r.uniform(-0.06, 0.06), r.uniform(-0.08, 0.08), 0.12, ry=r.uniform(-25, 25)))
    p.rounded_box((-0.24, -0.14, 0.95), (0.24, 0.14, 1.26), "PlaidRed", bevel=0.05)
    for i in range(4):
        p.block((0.5, 0.29, 0.025), "PlaidDark", at(0, 0, 0.99 + i * 0.075))
    for side in (-1, 1):
        p.rounded_box((side * 0.22, -0.08, 1.08), (side * 0.62, 0.08, 1.24), "PlaidRed", bevel=0.04)
        p.block((0.025, 0.17, 0.17), "PlaidDark", at(side * 0.42, 0, 1.16))
        for i in range(6):
            p.block((r.uniform(0.1, 0.16), 0.012, 0.025), "HayGold",
                    at(side * 0.68, r.uniform(-0.05, 0.05), 1.16 + r.uniform(-0.06, 0.06), ry=r.uniform(-40, 40)))
    # Bib strap buttons
    for side in (-1, 1):
        p.box((side * 0.14 - 0.03, -0.15, 0.98), (side * 0.14 + 0.03, -0.12, 1.25), "OverallBlue")
        p.ball((side * 0.14, -0.155, 1.0), 0.02, "PumpkinYellow")
    # Burlap head with a stitched smile
    p.ball((0, 0, 1.43), 0.17, "Burlap", scale=(1, 0.92, 1.05), detail=2)
    for side in (-1, 1):
        p.block((0.05, 0.01, 0.012), "StitchBlack", at(side * 0.06, -0.157, 1.47, ry=45))
        p.block((0.05, 0.01, 0.012), "StitchBlack", at(side * 0.06, -0.157, 1.47, ry=-45))
    for i in range(5):
        a = math.radians(200 + i * 35)
        p.block((0.04, 0.01, 0.01), "StitchBlack", at(math.cos(a) * 0.08, -0.16, 1.4 + math.sin(a) * 0.04, ry=-math.degrees(a) - 90))
    p.ball((0, -0.17, 1.42), 0.025, "PumpkinOrange")
    # Straw hat
    p.cylinder((0, 0, 1.55), 0.28, 0.02, "StrawHat", segments=12)
    p.cylinder((0, 0, 1.56), 0.14, 0.14, "StrawHat", segments=10, radius_top=0.12)
    p.cylinder((0, 0, 1.57), 0.145, 0.04, "PlaidRed", segments=10)
    for i in range(10):
        a = r.uniform(0, 360)
        p.block((0.012, 0.012, r.uniform(0.08, 0.14)), "HayGold",
                at(math.cos(math.radians(a)) * 0.15, math.sin(math.radians(a)) * 0.15, 1.53, rx=r.uniform(-30, 30), ry=r.uniform(-30, 30)))
    return m


@model("wreath_fall", G, "A fall wreath for a front door (0.55 m): gold, rust and red leaves, little pumpkins and a burgundy bow. Front is -Y. Autumn only.")
def wreath_fall(m):
    p = m.root
    r = m.rand
    up = at(0, 0, 0.3, rx=90)  # the ring stands up, facing -Y
    p.ring((0, 0, 0), 0.2, 0.045, "WreathTwig", segments=14, sides=4, xf=up)
    for k in range(34):
        a = 2 * math.pi * k / 34 + r.uniform(-0.05, 0.05)
        rr = 0.2 + r.uniform(-0.06, 0.06)
        x, z = math.cos(a) * rr, 0.3 + math.sin(a) * rr
        p.block((0.1, 0.006, 0.06), r.choice(("WreathGold", "WreathRust", "WreathRed", "WreathGold")),
                at(x, -0.04 - r.uniform(0, 0.03), z, ry=math.degrees(-a) + r.uniform(-40, 40), rz=r.uniform(-25, 25)))
    for a in (200, 240, 300, 340):
        rad = math.radians(a)
        _egg(p, at(math.cos(rad) * 0.2, -0.07, 0.3 + math.sin(rad) * 0.2), 1.0,
             "PumpkinOrange" if a != 240 else "PumpkinWhite", scale=(0.045, 0.04, 0.038))
    # Bow at the top
    for side in (-1, 1):
        _egg(p, at(side * 0.06, -0.08, 0.53, ry=side * 20), 1.0, "RibbonBurgundy", scale=(0.07, 0.02, 0.04))
        p.block((0.035, 0.008, 0.14), "RibbonBurgundy", at(side * 0.04, -0.08, 0.44, ry=side * 15))
    p.ball((0, -0.085, 0.53), 0.025, "RibbonBurgundy")
    return m


# --- Winter inflatables ----------------------------------------------------------------

def _tethers(p, r, height, reach):
    """Guy lines from the inflatable down to stakes, and the little fan box behind."""
    for a in (45, 135, 225, 315):
        rad = math.radians(a + r.uniform(-10, 10))
        g = (math.cos(rad) * reach, math.sin(rad) * reach, 0.0)
        _tube(p, (math.cos(rad) * reach * 0.35, math.sin(rad) * reach * 0.35, height), g, 0.006, "Tether", segments=4)
        p.box((g[0] - 0.015, g[1] - 0.015, 0), (g[0] + 0.015, g[1] + 0.015, 0.06), "StakeGrey")
    p.rounded_box((-0.12, 0.25, 0), (0.12, 0.45, 0.2), "InflateBlack", bevel=0.03)


@model("inflatable_santa", G, "A blow-up yard Santa (2.4 m) waving, with tethers and a fan. Winter only. Glows from inside at night.")
def inflatable_santa(m):
    p = m.root
    r = m.rand
    # Boots and legs
    for side in (-1, 1):
        _egg(p, at(side * 0.2, -0.06, 0.12), 1.0, "InflateBlack", scale=(0.16, 0.24, 0.13), detail=2)
        _egg(p, at(side * 0.19, 0, 0.36), 1.0, "InflateRed", scale=(0.17, 0.17, 0.22), detail=2)
    # Coat: a big round belly, white hem, black belt with a gold buckle
    _egg(p, at(0, 0, 0.95), 1.0, "InflateRed", scale=(0.55, 0.48, 0.5), detail=2)
    _egg(p, at(0, 0, 1.3), 1.0, "InflateRed", scale=(0.44, 0.4, 0.34), detail=2)
    p.ring((0, 0, 0.55), 0.44, 0.08, "InflateWhite", segments=16, sides=6)
    p.ring((0, 0, 0.98), 0.54, 0.06, "InflateBlack", segments=18, sides=6)
    p.rounded_box((-0.11, -0.62, 0.9), (0.11, -0.53, 1.06), "InflateGold", bevel=0.02)
    p.box((-0.05, -0.64, 0.95), (0.05, -0.6, 1.01), "InflateBlack")
    p.block((0.12, 0.05, 0.6), "InflateWhite", at(0, -0.46, 1.25, rx=-12))
    # Arms: one waving, one on the belly
    _tube(p, (0.38, 0, 1.4), (0.68, -0.05, 1.82), 0.13, "InflateRed", segments=8)
    p.ring((0.7, -0.05, 1.86), 0.12, 0.05, "InflateWhite", segments=10, sides=4, xf=None)
    _egg(p, at(0.72, -0.06, 1.98), 1.0, "InflateBlack", scale=(0.1, 0.08, 0.12))
    _tube(p, (-0.38, 0, 1.38), (-0.5, -0.3, 1.05), 0.13, "InflateRed", segments=8)
    _egg(p, at(-0.47, -0.4, 1.0), 1.0, "InflateBlack", scale=(0.1, 0.1, 0.1))
    # Head: face, rosy cheeks, big white beard and mustache
    _egg(p, at(0, -0.04, 1.75), 1.0, "InflateSkin", scale=(0.28, 0.27, 0.27), detail=2)
    _egg(p, at(0, -0.16, 1.58), 1.0, "InflateWhite", scale=(0.3, 0.2, 0.26), detail=2)
    for side in (-1, 1):
        _egg(p, at(side * 0.09, -0.3, 1.7, rz=side * 20), 1.0, "InflateWhite", scale=(0.1, 0.05, 0.05))
        _egg(p, at(side * 0.15, -0.26, 1.76), 1.0, "InflatePink", scale=(0.05, 0.03, 0.04))
        p.ball((side * 0.09, -0.29, 1.83), 0.028, "InflateBlack")
        _egg(p, at(side * 0.09, -0.28, 1.88), 1.0, "InflateWhite", scale=(0.06, 0.02, 0.02))
    p.ball((0, -0.32, 1.76), 0.045, "InflatePink")
    # Hat with a white brim and a pompom, flopped to one side
    p.ring((0, -0.03, 1.94), 0.25, 0.06, "InflateWhite", segments=14, sides=6)
    _tube(p, (0, -0.03, 1.95), (-0.12, -0.02, 2.3), 0.24, "InflateRed", segments=10, radius_b=0.07)
    _tube(p, (-0.12, -0.02, 2.3), (-0.3, -0.04, 2.28), 0.07, "InflateRed", segments=8, radius_b=0.04)
    p.ball((-0.34, -0.04, 2.25), 0.08, "InflateWhite", detail=2)
    _tethers(p, r, 1.2, 0.8)
    return m


@model("inflatable_snowman", G, "A blow-up yard snowman (2.2 m): top hat, red scarf, carrot nose, stick arms. Winter only. Glows at night.")
def inflatable_snowman(m):
    p = m.root
    r = m.rand
    _egg(p, at(0, 0, 0.45), 1.0, "InflateWhite", scale=(0.5, 0.48, 0.46), detail=2)
    _egg(p, at(0, 0, 1.12), 1.0, "InflateWhite", scale=(0.38, 0.36, 0.34), detail=2)
    _egg(p, at(0, 0, 1.62), 1.0, "InflateWhite", scale=(0.27, 0.26, 0.26), detail=2)
    for z in (0.95, 1.12, 1.29):
        p.ball((0, -0.36 + abs(z - 1.12) * 0.25, z), 0.04, "InflateBlack")
    # Face: coal eyes and smile, carrot nose
    for side in (-1, 1):
        p.ball((side * 0.09, -0.23, 1.7), 0.03, "InflateBlack")
    for i in range(5):
        a = math.radians(210 + i * 30)
        p.ball((math.cos(a) * 0.1, -0.24, 1.6 + math.sin(a) * 0.05), 0.018, "InflateBlack")
    _tube(p, (0, -0.22, 1.64), (0, -0.44, 1.62), 0.05, "InflateOrange", segments=6, radius_b=0.008)
    # Scarf
    p.ring((0, 0, 1.4), 0.25, 0.06, "InflateRed", segments=14, sides=6)
    p.block((0.12, 0.05, 0.36), "InflateRed", at(0.12, -0.27, 1.25, rx=-15, ry=8))
    for i in range(3):
        p.block((0.125, 0.052, 0.04), "InflateGreen", at(0.12, -0.27 + i * 0.006, 1.14 + i * 0.1, rx=-15, ry=8))
    # Top hat
    p.cylinder((0, 0, 1.82), 0.3, 0.04, "InflateBlack", segments=14)
    p.cylinder((0, 0, 1.85), 0.19, 0.3, "InflateBlack", segments=12)
    p.cylinder((0, 0, 1.86), 0.195, 0.06, "InflateRed", segments=12)
    # Stick arms with mittens
    for side in (-1, 1):
        tip = (side * 0.78, -0.02, 1.4 if side > 0 else 1.25)
        _tube(p, (side * 0.32, 0, 1.15), tip, 0.035, "PostWood", segments=5)
        _egg(p, at(*tip), 1.0, "InflateBlue", scale=(0.08, 0.06, 0.09))
    _tethers(p, r, 1.0, 0.75)
    return m


@model("inflatable_gingerbread", G, "A blow-up gingerbread kid (2.0 m) with icing trim, gumdrop buttons and a candy-cane bow. Winter only. Glows at night.")
def inflatable_gingerbread(m):
    p = m.root
    r = m.rand
    # Legs, body, arms and head: puffy cookie shapes
    for side in (-1, 1):
        _egg(p, at(side * 0.22, 0, 0.3, ry=side * -12), 1.0, "Gingerbread", scale=(0.17, 0.17, 0.32), detail=2)
        _tube(p, (side * 0.27, -0.12, 0.12), (side * 0.15, -0.16, 0.12), 0.02, "Icing", segments=4)
        _tube(p, (side * 0.15, -0.16, 0.12), (side * 0.3, -0.16, 0.18), 0.02, "Icing", segments=4)
    _egg(p, at(0, 0, 0.88), 1.0, "Gingerbread", scale=(0.42, 0.24, 0.45), detail=2)
    for side in (-1, 1):
        _egg(p, at(side * 0.55, 0, 1.15, ry=side * 55), 1.0, "Gingerbread", scale=(0.15, 0.15, 0.32), detail=2)
        tip = (side * 0.8, -0.1, 1.33)
        for k in range(4):
            a = math.radians(k * 50 - 60)
            q = (tip[0] + side * math.cos(a) * 0.03, tip[1], tip[2] + math.sin(a) * 0.1)
            p.ball(q, 0.022, "Icing")
    _egg(p, at(0, 0, 1.6), 1.0, "Gingerbread", scale=(0.36, 0.24, 0.34), detail=2)
    # Face: white icing eyes and smile, pink cheeks
    for side in (-1, 1):
        p.ball((side * 0.11, -0.23, 1.68), 0.045, "Icing")
        p.ball((side * 0.11, -0.26, 1.68), 0.022, "InflateBlack")
        _egg(p, at(side * 0.2, -0.2, 1.56), 1.0, "InflatePink", scale=(0.05, 0.03, 0.04))
    for i in range(7):
        a = math.radians(200 + i * 23.3)
        p.ball((math.cos(a) * 0.15, -0.235, 1.56 + math.sin(a) * 0.08), 0.02, "Icing")
    # Gumdrop buttons and icing squiggles along the arms
    for z, mat in ((1.02, "InflateRed"), (0.86, "InflateGreen"), (0.7, "InflateRed")):
        p.cylinder((0, 0, 0), 0.05, 0.08, mat, segments=8, radius_top=0.025, xf=at(0, -0.2, z, rx=90))
    for side in (-1, 1):
        for k in range(4):
            x = side * (0.4 + k * 0.08)
            p.ball((x, -0.15, 1.08 + k * 0.05 + (0.03 if k % 2 else -0.03)), 0.02, "Icing")
    # Bow tie: red and white candy stripes
    for side in (-1, 1):
        _egg(p, at(side * 0.08, -0.2, 1.3, ry=side * 15), 1.0, "InflateRed", scale=(0.08, 0.04, 0.05))
        _egg(p, at(side * 0.09, -0.235, 1.3, ry=side * 15), 1.0, "InflateWhite", scale=(0.025, 0.012, 0.045))
    p.ball((0, -0.23, 1.3), 0.035, "InflateWhite")
    _tethers(p, r, 1.0, 0.75)
    return m


# --- Spring flowers ---------------------------------------------------------------

TULIPS = ("TulipRed", "TulipPink", "TulipYellow", "TulipWhite", "TulipPurple", "TulipOrange")


def _tulip(p, r, x, y, z, h, mat):
    lean = r.uniform(-6, 6)
    p.block((0.012, 0.012, h), "SpringStem", at(x, y, z + h * 0.5, rx=lean))
    for k in range(2):
        a = r.uniform(0, 360)
        p.block((0.04, 0.008, h * 0.55), "SpringLeaf", at(x, y, z + h * 0.22, rz=a) @ at(rx=r.uniform(14, 24)))
    top = z + h
    p.cylinder((x, y, top - 0.01), 0.042, 0.095, mat, segments=6, radius_top=0.058)


def _daffodil(p, r, x, y, z, h):
    p.block((0.01, 0.01, h), "SpringStem", at(x, y, z + h * 0.5, rx=r.uniform(-8, 8)))
    for k in range(2):
        p.block((0.022, 0.006, h * 0.8), "SpringLeaf", at(x, y, z + h * 0.35, rz=r.uniform(0, 360)) @ at(rx=r.uniform(6, 14)))
    face = r.uniform(0, 360)
    head = at(x, y, z + h, rz=face) @ at(rx=-70)  # nodding a little
    for k in range(6):
        p.block((0.05, 0.05, 0.006), "DaffodilYellow", head @ at(rz=k * 60) @ at(0.03, 0, 0, rz=45))
    p.cylinder((0, 0, 0), 0.024, 0.045, "DaffodilCup", segments=6, radius_top=0.032, xf=head)


def _hyacinth(p, r, x, y, z, mat):
    for k in range(3):
        p.block((0.025, 0.008, 0.14), "SpringLeaf", at(x, y, z + 0.06, rz=k * 120 + r.uniform(-20, 20)) @ at(rx=18))
    p.cylinder((x, y, z + 0.1), 0.035, 0.12, mat, segments=6, radius_top=0.018)


def _pansies(p, r, x, y, z, s=1.0):
    p.dome((x, y, z), 1.0, "SpringLeaf", scale=(0.12 * s, 0.12 * s, 0.07 * s), detail=1)
    for k in range(6):
        a = r.uniform(0, 2 * math.pi)
        d = r.uniform(0.02, 0.09) * s
        mat = r.choice(("PansyPurple", "PansyYellow", "PansyWhite", "PansyPurple"))
        q = (x + math.cos(a) * d, y + math.sin(a) * d, z + 0.06 * s + r.uniform(0, 0.02))
        p.cylinder(q, 0.035 * s, 0.008, mat, segments=6)
        p.cylinder((q[0], q[1], q[2] + 0.006), 0.011 * s, 0.004, "PansyEye", segments=5)


@model("tulip_row", G, "2 m row of tulips in clumps of red, pink, yellow, white and purple, in a thin strip of soil. Spring only. No collision.")
def tulip_row(m):
    p = m.root
    r = m.rand
    p.prism([(-1.05, -0.18), (1.05, -0.18), (1.05, 0.18), (-1.05, 0.18)], 0.025, "SoilDark")
    x = -0.95
    while x < 0.96:
        mat = r.choice(TULIPS)
        p.dome((x, 0, 0.02), 1.0, "SpringLeaf", scale=(0.14, 0.14, 0.12), detail=1)
        for k in range(r.randint(5, 7)):
            _tulip(p, r, x + r.uniform(-0.08, 0.08), r.uniform(-0.12, 0.12), 0.02, r.uniform(0.32, 0.44), mat)
        x += r.uniform(0.2, 0.26)
    return m


@model("daffodil_clump", G, "A clump of yellow daffodils (about 0.6 m across). Spring only. No collision.")
def daffodil_clump(m):
    p = m.root
    r = m.rand
    p.dome((0, 0, 0), 1.0, "SpringLeaf", scale=(0.26, 0.26, 0.16), detail=1)
    for k in range(18):
        a = r.uniform(0, 2 * math.pi)
        d = math.sqrt(r.random()) * 0.25
        _daffodil(p, r, math.cos(a) * d, math.sin(a) * d, 0, r.uniform(0.32, 0.42))
    return m


@model("spring_flower_bed", G, "3 x 1 m spring flower bed: tulips at the back, daffodils and hyacinths in the middle, pansies along the front. Back edge is +Y (against a house). Spring only.")
def spring_flower_bed(m):
    p = m.root
    r = m.rand
    w, d = 3.0, 1.0
    p.prism([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], 0.04, "SoilDark")
    p.box((-w / 2, -d / 2 - 0.04, 0), (w / 2, -d / 2, 0.07), "SoilDark")
    x = -1.35
    while x < 1.36:
        mat = r.choice(TULIPS)
        p.dome((x, 0.3, 0.04), 1.0, "SpringLeaf", scale=(0.15, 0.14, 0.12), detail=1)
        for k in range(5):
            _tulip(p, r, x + r.uniform(-0.08, 0.08), 0.3 + r.uniform(-0.09, 0.09), 0.04, r.uniform(0.36, 0.48), mat)
        x += r.uniform(0.2, 0.26)
    x = -1.3
    while x < 1.31:
        if r.random() < 0.55:
            for k in range(3):
                _daffodil(p, r, x + r.uniform(-0.08, 0.08), r.uniform(-0.1, 0.1), 0.04, r.uniform(0.28, 0.36))
        else:
            _hyacinth(p, r, x, r.uniform(-0.06, 0.06), 0.04, r.choice(("HyacinthBlue", "HyacinthPink", "HyacinthBlue")))
        x += r.uniform(0.25, 0.35)
    x = -1.3
    while x < 1.31:
        _pansies(p, r, x, -0.3, 0.04, s=1.4)
        x += 0.24
    return m


@model("spring_pots", G, "Two clay pots and a blue one, full of pansies and tulips, for a porch or steps. Spring only. No collision.")
def spring_pots(m):
    p = m.root
    r = m.rand
    for x, y, rad, h, pot in ((-0.25, 0.0, 0.17, 0.3, "PotClay"), (0.15, 0.08, 0.13, 0.22, "PotBlue"), (0.3, -0.2, 0.1, 0.16, "PotClay")):
        p.cylinder((x, y, 0), rad * 0.78, h, pot, segments=10, radius_top=rad)
        p.cylinder((x, y, h - 0.012), rad * 0.95, 0.02, "SoilDark", segments=10)
        p.ring((x, y, h), rad, 0.018, pot, segments=10, sides=4)
        _pansies(p, r, x, y, h, s=rad / 0.13)
        if rad > 0.15:
            mat = r.choice(TULIPS)
            for k in range(4):
                _tulip(p, r, x + r.uniform(-0.06, 0.06), y + r.uniform(-0.06, 0.06), h, r.uniform(0.25, 0.32), mat)
    return m
