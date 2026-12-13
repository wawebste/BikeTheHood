"""Craftsman houses like the ones in the reference photo (docs/style_guide.md):
a big front gable, a deep front porch with white tapered columns on stone
piers, white railings, and stairs that climb a raised front yard behind a
stone wall.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
Sizes are real-world meters; props/house_craftsman_*.tscn make them 1.3x
bigger, like the other houses.

Layout from front to back (Y):
    -7.0 .. -6.6   stone wall along the sidewalk, with steps through it
    -6.6 .. -4.4   lawn sloping up from the wall to the porch
    -4.4 .. -2.0   porch on a stone base, stairs in the middle
    -2.0 ..  7.0   the house (two stories on a stone foundation)
"""

import math

from . import model
from .kit import PALETTE, at

G = "craftsman"

# Colors for these houses (linear, like kit.PALETTE). sRGB in the comments.
PALETTE.update({
    "CraftsmanBlue": (0.12, 0.16, 0.22, 0.85, 0.0),        # slate blue 0.38 0.44 0.51
    "CraftsmanBlueShingle": (0.085, 0.115, 0.165, 0.9, 0.0),
    "CraftsmanSage": (0.25, 0.30, 0.20, 0.85, 0.0),         # sage 0.54 0.58 0.49
    "CraftsmanSageShingle": (0.18, 0.22, 0.14, 0.9, 0.0),
    "CraftsmanRoof": (0.05, 0.05, 0.055, 0.92, 0.0),        # dark shingles 0.25 0.25 0.26
    "PorchFloor": (0.20, 0.19, 0.18, 0.85, 0.0),            # painted grey boards
    "PorchCeiling": (0.60, 0.65, 0.68, 0.8, 0.0),           # "haint blue"
    "FrontDoorWood": (0.22, 0.11, 0.05, 0.6, 0.0),          # stained wood
    "LawnRaised": (0.30, 0.28, 0.10, 0.95, 0.0),            # dry grass, matches the terrain
})

STONES = ("StoneTan", "StoneGrey", "StoneBrown", "StoneTan", "StoneGrey")

# Heights
WALL_TOP = 0.6     # stone wall at the sidewalk
YARD_TOP = 1.1     # lawn at the porch (and the house foundation's bottom)
DECK = 1.9         # porch floor and first floor
STORY = 2.7
EAVE = DECK + 2 * STORY  # 7.3
HALF_W = 4.5       # house is 9 m wide


def _stones(p, r, x0, x1, y, z0, z1, rows, rough=False, depth=0.12):
    """A face of stacked stones facing the front, from x0 to x1 at y."""
    row_h = (z1 - z0) / rows
    for row in range(rows):
        zb = z0 + row * row_h
        x = x0
        if row % 2:
            first = min(r.uniform(0.15, 0.35), x1 - x0)
            _stone(p, r, x, x + first, y, zb, row_h, rough, depth)
            x += first
        while x < x1 - 0.02:
            length = min(r.uniform(0.35, 0.65), x1 - x)
            _stone(p, r, x, x + length, y, zb, row_h, rough, depth)
            x += length


def _stone(p, r, a0, a1, y, zb, row_h, rough, depth):
    gap = 0.02
    out = r.uniform(0.0, 0.03)
    lo = (a0 + gap, y - out, zb + gap)
    hi = (a1 - gap, y + depth, zb + row_h * r.uniform(0.88, 1.0))
    if rough:
        p.rounded_box(lo, hi, r.choice(STONES), bevel=0.03)
    else:
        p.box(lo, hi, r.choice(STONES))


def _window(p, x, y, z, w, h, facing="front"):
    """A craftsman window: glass, white trim, and white bars in the top part.

    (x, y) is the middle of the window on the wall, z is its bottom.
    """
    t = 0.12  # trim width
    if facing == "front":
        def box(x0, x1, z0, z1, d0, d1, mat):
            p.box((x + x0, y - d1, z + z0), (x + x1, y - d0, z + z1), mat)
    else:  # side walls: "x" runs along Y, out is +/- X
        sign = 1 if facing == "right" else -1

        def box(x0, x1, z0, z1, d0, d1, mat):
            a, b = sorted((x + sign * d0, x + sign * d1))
            p.box((a, y + x0, z + z0), (b, y + x1, z + z1), mat)
    box(-w / 2, w / 2, 0, h, -0.02, 0.03, "WindowGlass")
    box(-w / 2 - t, w / 2 + t, h, h + t * 1.3, -0.02, 0.07, "WhiteTrim")      # head
    box(-w / 2 - t * 1.4, w / 2 + t * 1.4, h + t * 1.3, h + t * 1.6, -0.02, 0.1, "WhiteTrim")
    box(-w / 2 - t, w / 2 + t, -t, 0, -0.02, 0.09, "WhiteTrim")              # sill
    box(-w / 2 - t, -w / 2, 0, h, -0.02, 0.06, "WhiteTrim")                  # sides
    box(w / 2, w / 2 + t, 0, h, -0.02, 0.06, "WhiteTrim")
    box(-w / 2, w / 2, h * 0.62, h * 0.62 + 0.06, -0.02, 0.05, "WhiteTrim")  # meeting rail
    for i in (1, 2):                                                         # top bars
        bx = -w / 2 + w * i / 3
        box(bx - 0.025, bx + 0.025, h * 0.62, h, -0.02, 0.045, "WhiteTrim")


def _railing(p, x0, y0, z0, x1, y1, z1, height=0.85, spacing=0.14, posts=True):
    """A white railing from (x0, y0, z0) to (x1, y1, z1) along the floor or stairs."""
    dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
    run = math.hypot(dx, dy)
    angle = math.degrees(math.atan2(dy, dx))
    count = max(1, int(run / spacing))
    for i in range(1, count):
        f = i / count
        p.box((-0.022, -0.022, 0.06), (0.022, 0.022, height - 0.06), "WhiteTrim",
              at(x0 + dx * f, y0 + dy * f, z0 + dz * f, rz=angle))
    # Bottom and top rails, tilted to follow the stairs
    slope = math.degrees(math.atan2(dz, run))
    length = math.hypot(run, dz)
    mid = (x0 + dx / 2, y0 + dy / 2, z0 + dz / 2)
    for zz, size in ((0.06, (length, 0.06, 0.06)), (height, (length + 0.1, 0.11, 0.07))):
        p.block(size, "WhiteTrim", at(mid[0], mid[1], mid[2] + zz, rz=angle) @ at(ry=-slope))
    if posts:
        for (x, y, z) in ((x0, y0, z0), (x1, y1, z1)):
            p.box((x - 0.07, y - 0.07, z), (x + 0.07, y + 0.07, z + height + 0.1), "WhiteTrim")


def _gable(p, x0, x1, y_front, y_back, z_eave, z_ridge, roof, siding, overhang=0.55):
    """A front-facing gable roof with a shingled triangle and white bargeboards."""
    cx = (x0 + x1) / 2
    half = (x1 - x0) / 2
    pitch = math.atan2(z_ridge - z_eave, half)
    # Shingled triangle filling the gable end
    p.profile_y([(x0, z_eave), (x1, z_eave), (cx, z_ridge)], y_front, y_back, siding)
    # Two roof slabs, overhanging on all sides
    slab = (half + overhang) / math.cos(pitch)
    depth = (y_back - y_front) + 2 * overhang
    ymid = (y_front + y_back) / 2
    for side in (-1, 1):
        xm = cx + side * (half + overhang) / 2
        zm = z_ridge - math.tan(pitch) * (half + overhang) / 2 + 0.12
        p.block((slab, depth, 0.16), roof, at(xm, ymid, zm, ry=side * math.degrees(pitch)))
        # White bargeboard along the front edge
        p.block((slab, 0.1, 0.24), "WhiteTrim",
                at(xm, y_front - overhang - 0.04, zm - 0.05, ry=side * math.degrees(pitch)))
    # Craftsman knee braces under the eaves
    for side in (-1, 1):
        bx = cx + side * (half - 0.05)
        p.block((0.1, 0.1, 0.9), "WhiteTrim", at(bx + side * 0.25, y_front - 0.25, z_eave - 0.2, ry=side * 40))


def craftsman(m, siding, shingle):
    p = m.root
    r = m.rand
    yard_w = 5.5

    # --- Front yard: stone wall, sloping lawn, steps and walk -------------------
    # Raised lawn: flat behind the porch, sloping down to the wall
    p.profile_x([(-6.6, 0.0), (7.0, 0.0), (7.0, YARD_TOP), (-4.4, YARD_TOP), (-6.6, WALL_TOP)],
                -yard_w, yard_w, "LawnRaised")
    # Stone wall along the sidewalk, with a gap for the steps
    for x0, x1 in ((-yard_w, -0.75), (0.75, yard_w)):
        p.box((x0 + 0.05, -6.95, 0), (x1 - 0.05, -6.6, WALL_TOP - 0.05), "StoneMortar")
        _stones(p, r, x0, x1, -7.0, 0.0, WALL_TOP - 0.07, 3, rough=True, depth=0.3)
        p.rounded_box((x0, -7.05, WALL_TOP - 0.08), (x1, -6.55, WALL_TOP), "StoneCap", bevel=0.025)
    # Steps through the wall, then a walk up the slope
    steps = 3
    for i in range(steps):
        z = WALL_TOP * (i + 1) / steps
        p.box((-0.75, -7.05 + i * 0.3, 0), (0.75, -6.6, z), "Concrete")
    p.profile_x([(-6.6, 0.0), (-5.45, 0.0), (-5.45, 0.92), (-6.6, WALL_TOP + 0.02)],
                -0.7, 0.7, "Concrete")

    # --- Porch ----------------------------------------------------------------------
    # Stone base under the porch floor
    p.box((-HALF_W, -4.35, YARD_TOP - 0.2), (HALF_W, -2.0, DECK - 0.15), "StoneMortar")
    _stones(p, r, -HALF_W, -1.0, -4.4, YARD_TOP - 0.2, DECK - 0.15, 3)
    _stones(p, r, 1.0, HALF_W, -4.4, YARD_TOP - 0.2, DECK - 0.15, 3)
    p.box((-HALF_W - 0.05, -4.45, DECK - 0.15), (HALF_W + 0.05, -2.0, DECK), "PorchFloor")
    # Stairs up to the porch
    rise = (DECK - 0.92) / 5
    for i in range(5):
        y0 = -5.45 + i * 0.21
        p.box((-0.9, y0, 0.85), (0.9, -4.4, 0.92 + rise * (i + 1)), "Concrete" if i == 0 else "PorchFloor")
        p.box((-0.9, y0 - 0.03, 0.92 + rise * (i + 1) - 0.04), (0.9, y0 + 0.2, 0.92 + rise * (i + 1)), "WhiteTrim")
    # Stair railings, ending at the first column piers
    for sx in (-1, 1):
        x = sx * 1.0
        p.box((x - 0.06, -4.42, 0.85), (x + 0.06, -2.0, DECK - 0.15), "WhiteTrim")  # stringer
        _railing(p, x, -5.4, 1.0, x, -4.5, DECK)
    # Stone piers with white tapered columns: the craftsman look
    col_x = (-4.15, -1.35, 1.35, 4.15)
    for x in col_x:
        p.rounded_box((x - 0.33, -4.4, DECK), (x + 0.33, -3.75, DECK + 1.0), r.choice(STONES), bevel=0.04)
        p.box((x - 0.37, -4.44, DECK + 1.0), (x + 0.37, -3.71, DECK + 1.08), "StoneCap")
        # Square column that gets thinner toward the top (a 4-sided cone, turned 45 degrees)
        p.cylinder((0, 0, 0), 0.3, 1.55, "WhiteTrim", segments=4, radius_top=0.2,
                   xf=at(x, -4.07, DECK + 1.08, rz=45))
        p.box((x - 0.2, -4.27, DECK + 2.6), (x + 0.2, -3.87, DECK + 2.7), "WhiteTrim")
    # Porch railings between the piers (not across the stairs) and on the sides
    for xa, xb in ((col_x[0] + 0.33, col_x[1] - 0.33), (col_x[2] + 0.33, col_x[3] - 0.33)):
        _railing(p, xa, -4.07, DECK, xb, -4.07, DECK, posts=False)
    for sx in (-1, 1):
        _railing(p, sx * 4.15, -3.75, DECK, sx * 4.15, -2.1, DECK, posts=False)
    # Beam on the columns, ceiling and the porch's own front gable
    top = DECK + 2.7
    p.box((-HALF_W - 0.2, -4.35, top), (HALF_W + 0.2, -3.8, top + 0.35), "WhiteTrim")
    p.box((-HALF_W - 0.1, -4.3, top + 0.3), (HALF_W + 0.1, -2.0, top + 0.36), "PorchCeiling")
    _gable(p, -HALF_W - 0.2, HALF_W + 0.2, -4.35, -2.0, top + 0.35, top + 1.9, "CraftsmanRoof", shingle, overhang=0.4)

    # --- House ------------------------------------------------------------------------
    y0, y1 = -2.0, 7.0
    # Stone foundation, then siding for two stories
    p.box((-HALF_W, y0, YARD_TOP - 0.2), (HALF_W, y1, DECK), "StoneMortar")
    for sx in (-1, 1):
        p.box((sx * HALF_W - 0.06, y0 + 0.1, YARD_TOP - 0.2), (sx * HALF_W + 0.06, y1, DECK - 0.05), "StoneGrey")
    p.box((-HALF_W, y0, DECK), (HALF_W, y1, EAVE), siding)
    # Corner boards and a belt between the stories
    for sx in (-1, 1):
        for yy in (y0, y1):
            p.box((sx * HALF_W - 0.1, yy - 0.08, DECK), (sx * HALF_W + 0.1, yy + 0.08, EAVE), "WhiteTrim")
    p.box((-HALF_W - 0.06, y0 - 0.06, DECK + STORY - 0.1), (HALF_W + 0.06, y1 + 0.06, DECK + STORY + 0.08), "WhiteTrim")
    # Front door with a band of little windows, under the porch
    p.box((-0.6, y0 - 0.06, DECK), (0.6, y0, DECK + 2.25), "WhiteTrim")
    p.box((-0.48, y0 - 0.09, DECK), (0.48, y0 - 0.03, DECK + 2.12), "FrontDoorWood")
    for i in range(3):
        wx = -0.3 + i * 0.3
        p.box((wx - 0.1, y0 - 0.1, DECK + 1.55), (wx + 0.1, y0 - 0.08, DECK + 1.9), "WindowGlass")
    # Windows: two each side of the door, three up top in the gable
    for x in (-2.9, -1.7, 1.7, 2.9):
        _window(p, x, y0, DECK + 0.75, 0.85, 1.45)
    for x in (-2.4, 0.0, 2.4):
        _window(p, x, y0, DECK + STORY + 0.7, 0.95, 1.4)
    _window(p, 0.0, y0, EAVE + 0.75, 0.9, 0.8)  # attic window in the gable
    for side in ("left", "right"):
        x = -HALF_W if side == "left" else HALF_W
        for y in (0.4, 3.0, 5.6):
            _window(p, x, y, DECK + 0.75, 0.9, 1.45, facing=side)
            _window(p, x, y, DECK + STORY + 0.7, 0.9, 1.35, facing=side)
    # Back door
    p.box((-0.5, y1, DECK), (0.5, y1 + 0.06, DECK + 2.1), "FrontDoorWood")
    # Big front-facing gable roof
    _gable(p, -HALF_W, HALF_W, y0, y1, EAVE, EAVE + 3.1, "CraftsmanRoof", shingle, overhang=0.6)
    # Stone chimney up the right side
    cx = HALF_W + 0.35
    p.box((cx - 0.45, 3.4, YARD_TOP - 0.2), (cx + 0.45, 4.6, EAVE + 3.6), "StoneMortar")
    _stones(p, r, cx - 0.45, cx + 0.45, 3.35, YARD_TOP - 0.2, EAVE + 3.6, 22)
    p.box((cx - 0.55, 3.3, EAVE + 3.6), (cx + 0.55, 4.7, EAVE + 3.75), "StoneCap")

    # --- A few plants -----------------------------------------------------------------------
    for x in (-3.1, -2.0, 2.0, 3.1, 4.3, -4.3):
        p.ball((x + r.uniform(-0.1, 0.1), -4.65, YARD_TOP - 0.1), r.uniform(0.4, 0.5),
               "BoxwoodGreen" if x < 0 else "BoxwoodLight", scale=(1, 0.8, 0.85), detail=1)
    return m


@model("house_craftsman_blue", G, "Slate blue craftsman: big front gable, porch with white columns on stone piers, stairs up a raised front yard behind a stone wall.")
def house_craftsman_blue(m):
    return craftsman(m, "CraftsmanBlue", "CraftsmanBlueShingle")


@model("house_craftsman_sage", G, "Sage green craftsman, same as house_craftsman_blue in another color (stones and plants are shuffled).")
def house_craftsman_sage(m):
    return craftsman(m, "CraftsmanSage", "CraftsmanSageShingle")
