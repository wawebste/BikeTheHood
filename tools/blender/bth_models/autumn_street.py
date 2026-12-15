"""Autumn street: pieces that make a street look like the reference photo
(docs/style_guide.md): tall street trees, stacked stone walls, raised stone
planters and leaves scattered on the ground.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
Sizes are real-world meters. props/tree_street_oak.tscn makes the tree 1.3x
bigger, like the other trees.
"""

import math

from mathutils import Vector

from . import model
from .kit import at

G = "autumn"

STONES = ("StoneTan", "StoneGrey", "StoneBrown", "StoneTan", "StoneGrey")
CANOPY = ("StreetOakGold", "StreetOakAmber", "StreetOakRust", "StreetOakOlive", "StreetOakGold")
LEAVES = ("LitterBrown", "LitterRust", "LitterTan", "LitterBrown", "LitterOrange", "LitterRust", "LitterGold")


# --- Tall street tree ------------------------------------------------------------

@model("tree_street_oak", G, "Tall street tree: straight trunk, wide canopy high up (ride under it, in its shade). Autumn colors; the Season node turns it green in summer.")
def tree_street_oak(m):
    p = m.root
    r = m.rand
    trunk_h = 6.2
    # Root flare, then a long straight trunk that gets thinner
    p.cylinder((0, 0, 0), 0.42, 0.5, "StreetOakBark", segments=7, radius_top=0.28)
    p.cylinder((0, 0, 0.5), 0.28, trunk_h - 0.5, "StreetOakBark", segments=7, radius_top=0.18)
    # Main branches reaching up and far out, like an old street oak
    tips = []
    for i in range(5):
        a = i * 2 * math.pi / 5 + r.uniform(-0.3, 0.3)
        lean = r.uniform(52, 64)
        length = r.uniform(3.8, 4.5)
        base_z = trunk_h - r.uniform(0.3, 1.2)
        p.cylinder((0, 0, 0), 0.14, length, "StreetOakBark", segments=5, radius_top=0.06,
                   xf=at(0, 0, base_z, rz=math.degrees(a)) @ at(rx=-lean))
        tip_r = math.sin(math.radians(lean)) * length
        tips.append((math.cos(a + math.pi / 2) * tip_r, math.sin(a + math.pi / 2) * tip_r,
                     base_z + math.cos(math.radians(lean)) * length))
    p.cylinder((0, 0, trunk_h), 0.16, 1.6, "StreetOakBark", segments=5, radius_top=0.06)
    # Canopy: a wide, flat-topped crown of squashed leaf clumps. Big ones
    # over the branch tips, a ring between them, and a dome on top, so it
    # covers about 11 m across (14 m in the game) and throws a big shadow.
    clumps = [(0, 0, trunk_h + 3.1, 2.3)]
    for (x, y, z) in tips:
        clumps.append((x, y, z + 0.3, r.uniform(1.8, 2.2)))
    for i in range(5):  # between the branch tips, a little further in
        a = (i + 0.5) * 2 * math.pi / 5 + r.uniform(-0.2, 0.2)
        d = r.uniform(3.0, 3.9)
        clumps.append((math.cos(a) * d, math.sin(a) * d, trunk_h + r.uniform(1.6, 2.4), r.uniform(1.6, 2.0)))
    for i in range(6):  # the middle, to fill the crown in
        a = r.uniform(0, 2 * math.pi)
        d = r.uniform(1.2, 2.6)
        clumps.append((math.cos(a) * d, math.sin(a) * d, trunk_h + r.uniform(2.2, 3.4), r.uniform(1.4, 1.8)))
    for i, (x, y, z, rad) in enumerate(clumps):
        p.ball((x, y, z), rad, CANOPY[i % len(CANOPY)], scale=(1, 1, 0.66), detail=2)
    return m


# --- Stacked stone wall ------------------------------------------------------------

def _stone_rows(p, r, x0, x1, y_face, depth, height, rows, along="x", rough=True):
    """Rows of chunky stones between x0 and x1, front face at y_face."""
    row_h = height / rows
    for row in range(rows):
        z0 = row * row_h
        x = x0 + (r.uniform(0, 0.25) if row % 2 else 0)
        if x > x0:  # half stone to start the offset row
            _stone(p, r, along, x0, x, y_face, depth, z0, row_h, rough)
        while x < x1 - 0.05:
            length = min(r.uniform(0.32, 0.62), x1 - x)
            _stone(p, r, along, x, x + length, y_face, depth, z0, row_h, rough)
            x += length


def _stone(p, r, along, a0, a1, y_face, depth, z0, row_h, rough=True):
    gap = 0.018
    bulge = r.uniform(-0.03, 0.03)
    h = row_h * r.uniform(0.86, 1.0)
    lo = (a0 + gap, y_face + bulge, z0 + gap)
    hi = (a1 - gap, y_face + depth, z0 + h)
    if along == "y":  # side walls run front to back
        lo = (y_face + bulge, a0 + gap, z0 + gap)
        hi = (y_face + depth, a1 - gap, z0 + h)
    if rough:
        p.rounded_box(lo, hi, r.choice(STONES), bevel=0.035)
    else:  # plain blocks where nobody looks closely (fewer triangles)
        p.box(lo, hi, r.choice(STONES))


@model("stone_wall", G, "4 m stacked-stone wall, 0.65 m tall. Line up several end to end along a yard (4 m snap).")
def stone_wall(m):
    p = m.root
    r = m.rand
    w, d, h = 4.0, 0.4, 0.65
    # Dark mortar core so the gaps between stones look deep
    p.box((-w / 2 + 0.03, -d / 2 + 0.06, 0), (w / 2 - 0.03, d / 2 - 0.06, h - 0.02), "StoneMortar")
    _stone_rows(p, r, -w / 2, w / 2, -d / 2, d * 0.5, h - 0.06, 4)        # front face
    _stone_rows(p, r, -w / 2, w / 2, 0.0, d * 0.5, h - 0.06, 4, rough=False)  # back face
    # Flat cap stones on top
    x = -w / 2
    while x < w / 2 - 0.05:
        length = min(r.uniform(0.5, 0.8), w / 2 - x)
        p.rounded_box((x + 0.01, -d / 2 - 0.02, h - 0.08), (x + length - 0.01, d / 2 + 0.02, h), "StoneCap", bevel=0.025)
        x += length
    return m


@model("stone_planter", G, "4 x 1.6 m raised garden bed with a stone front wall, mulch and plants, like the front yards in the photo.")
def stone_planter(m):
    p = m.root
    r = m.rand
    w, d, h = 4.0, 1.6, 0.55
    y0 = -d / 2
    p.box((-w / 2 + 0.05, y0 + 0.1, 0), (w / 2 - 0.05, d / 2, h - 0.05), "StoneMortar")
    _stone_rows(p, r, -w / 2, w / 2, y0, 0.32, h, 3)
    for x in (-w / 2, w / 2 - 0.32):  # short side walls running back
        _stone_rows(p, r, y0 + 0.3, d / 2, x, 0.32, h, 3, along="y", rough=False)
    # Soil and mulch on top
    p.box((-w / 2 + 0.3, y0 + 0.3, h - 0.06), (w / 2 - 0.3, d / 2, h + 0.02), "Mulch")
    # Silvery mounds (like dusty miller), a green shrub and strappy grass clumps
    for i in range(5):
        x = -1.5 + i * 0.75 + r.uniform(-0.15, 0.15)
        y = r.uniform(-0.3, 0.3)
        if i == 2:
            p.ball((x, y + 0.2, h + 0.35), 0.45, "ShrubGreen", scale=(1, 1, 0.9), detail=1)
        else:
            p.ball((x, y, h + 0.12), r.uniform(0.25, 0.32), "SilverLeaf", scale=(1, 1, 0.6), detail=1)
    for i in range(6):
        cx = -1.7 + i * 0.68 + r.uniform(-0.1, 0.1)
        cy = y0 + 0.42
        for k in range(5):
            a = k * 72 + r.uniform(-15, 15)
            p.block((0.04, 0.02, 0.34), "StrapGrass",
                    at(cx, cy, h + 0.15, rz=a) @ at(rx=r.uniform(25, 40)))
    return m


# --- Leaves on the ground ---------------------------------------------------------------

@model("leaf_litter", G, "3 x 2 m of fallen leaves lying flat. No collision. Paint lots along curbs and under trees.")
def leaf_litter(m):
    p = m.root
    r = m.rand
    for i in range(170):
        # More leaves near the middle, fewer at the edges
        x = r.triangular(-1.5, 1.5, 0)
        y = r.triangular(-1.0, 1.0, 0)
        s = r.uniform(0.08, 0.14)
        xf = at(x, y, r.uniform(0.008, 0.03), rx=r.uniform(-8, 8), ry=r.uniform(-8, 8), rz=r.uniform(0, 360))
        # One flat diamond per leaf (2 triangles), seen from both sides
        corners = [p.bm.verts.new(xf @ Vector(c)) for c in ((0, -s, 0), (s * 0.55, 0, 0), (0, s, 0), (-s * 0.55, 0, 0))]
        p._add([p.bm.faces.new(corners)], r.choice(LEAVES))
    return m
