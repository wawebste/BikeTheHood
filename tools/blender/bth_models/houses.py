"""The neighborhood's everyday houses, remade with the craftsman houses' detail
(craftsman.py): trimmed windows with bars in the top sash, corner boards,
belt boards, roofs with deep overhangs, white bargeboards, knee braces and
rafter tails, shingled gables, porches with tapered columns on brick or stone
piers, carriage garage doors, chimneys, porch lights and bushes.

Each house keeps its own shape and colors so the street still has variety:
    house_2story_garage_left   sage two-story, garage on the left, long porch
    house_2story_garage_right  brick and slate blue, garage on the right, entry portico
    house_3story_garage_right  mustard and cream, tall front gable, stone porch
    house_ranch                long one-story with a hip roof and a gabled entry
    house_suburban             small bungalow with a gabled side porch

They replace the old hand-made .glb files of the same names, so the houses
already placed in the levels update by themselves. Each one stays inside the
old house's footprint (about 12.8 x 10 m before the 1.3x scale; the
bungalow is a bit deeper), with its front at most 6.3 m ahead of its origin.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
Material names matter to the game: "Roof" in a name gets Christmas lights on
its front edges, "Door" (not "Garage") is the front door, "PorchCeiling" gets
swags and "Boxwood" bushes get net lights (scripts/christmas_lights.gd).
"LampGlow" porch lights turn on at night (scripts/day_night.gd).
"""

import math

from . import model
from .craftsman import _stones
from .kit import PALETTE, at

G = "houses"

# Colors (linear, like kit.PALETTE), kept close to each old house's colors but
# a little deeper so the white trim pops (docs/style_guide.md).
PALETTE.update({
    # 2-story, garage left: sage with red brick and a red door
    "SageSiding": (0.27, 0.34, 0.23, 0.82, 0.0),
    "SageShingle": (0.19, 0.25, 0.16, 0.9, 0.0),
    "SlateRoof": (0.075, 0.08, 0.095, 0.92, 0.0),
    "FoundationBrick": (0.42, 0.16, 0.11, 0.9, 0.0),
    "CreamTrim": (0.86, 0.82, 0.70, 0.6, 0.0),
    "RedDoor": (0.55, 0.08, 0.05, 0.5, 0.0),
    # 2-story, garage right: warm brick downstairs, slate blue shingles upstairs
    "WarmBrick": (0.46, 0.17, 0.10, 0.9, 0.0),
    "BrickDark": (0.28, 0.09, 0.055, 0.9, 0.0),
    "SlateBlueSiding": (0.13, 0.18, 0.25, 0.85, 0.0),
    "SlateBlueCourse": (0.085, 0.12, 0.17, 0.9, 0.0),
    "CharcoalRoof": (0.045, 0.047, 0.055, 0.92, 0.0),
    "WoodGarageDoor": (0.30, 0.15, 0.06, 0.7, 0.0),
    "YellowDoor": (0.80, 0.50, 0.06, 0.45, 0.0),
    # 3-story, garage right: mustard below, cream shingles above, teal door
    "MustardSiding": (0.50, 0.30, 0.07, 0.82, 0.0),
    "CreamShingleSiding": (0.70, 0.64, 0.50, 0.85, 0.0),
    "DarkBrownRoof": (0.08, 0.05, 0.035, 0.92, 0.0),
    "GarageDoorTan": (0.68, 0.62, 0.50, 0.65, 0.0),
    "TealDoor": (0.03, 0.20, 0.22, 0.5, 0.0),
    # Ranch: blue-grey with a brick base and an orange door
    "RanchSiding": (0.17, 0.23, 0.27, 0.82, 0.0),
    "RanchShingle": (0.12, 0.16, 0.19, 0.9, 0.0),
    "RanchRoof": (0.10, 0.09, 0.09, 0.92, 0.0),
    "BrickAccent": (0.40, 0.15, 0.10, 0.9, 0.0),
    "OrangeDoor": (0.70, 0.18, 0.05, 0.5, 0.0),
    # Bungalow: tan with rust shingles, a red-brown roof and a blue door
    "BungalowSiding": (0.50, 0.40, 0.25, 0.82, 0.0),
    "BungalowShingle": (0.36, 0.13, 0.06, 0.9, 0.0),
    "BungalowRoof": (0.17, 0.065, 0.045, 0.92, 0.0),
    "BlueDoor": (0.04, 0.12, 0.28, 0.5, 0.0),
    "BungalowLap": (0.40, 0.31, 0.18, 0.85, 0.0),
    # Shared bits
})

FLOOR = 0.55   # first floor (top of the foundation)

# Windows and doors put on front walls, so siding lines can skip them
HOLES = []
STORY = 2.6


# --- Small pieces -------------------------------------------------------------

def _wall_box(face, x, y):
    """A box maker for things on a wall.

    u runs along the wall, d is how far out from the wall, z is up. `face` is
    the way the wall faces: "front" (-Y), "back" (+Y), "left" (-X), "right" (+X).
    (x, y) is the point on the wall the u = 0 line goes through.
    """
    def box(p, u0, u1, z0, z1, d0, d1, mat):
        if face in ("front", "back"):
            s = -1 if face == "front" else 1
            ya, yb = sorted((y + s * d0, y + s * d1))
            p.box((x + u0, ya, z0), (x + u1, yb, z1), mat)
        else:
            s = -1 if face == "left" else 1
            xa, xb = sorted((x + s * d0, x + s * d1))
            p.box((xa, y + u0, z0), (xb, y + u1, z1), mat)
    return box


def window(p, x, y, z, w, h, face="front", trim="WhiteTrim", bars="craftsman", box_mat=None):
    """A window with trim, a sill and a head with a little cap.

    (x, y) is the middle of the window on the wall, z its bottom. bars:
    "craftsman" = three tall panes in the top sash, "grid" = four panes on
    top and bottom, "plain" = just the meeting rail. box_mat adds a flower box.
    """
    b = _wall_box(face, x, y)
    t = 0.12
    if face == "front":
        HOLES.append((x - w / 2 - 0.2, x + w / 2 + 0.2, z - 0.45 if box_mat else z - 0.15, z + h + 0.25))
    b(p, -w / 2, w / 2, z, z + h, -0.02, 0.03, "WindowGlass")
    b(p, -w / 2 - t, w / 2 + t, z + h, z + h + t * 1.3, -0.02, 0.07, trim)
    b(p, -w / 2 - t * 1.4, w / 2 + t * 1.4, z + h + t * 1.3, z + h + t * 1.6, -0.02, 0.1, trim)
    b(p, -w / 2 - t * 1.2, w / 2 + t * 1.2, z - t, z, -0.02, 0.1, trim)
    b(p, -w / 2 - t, -w / 2, z, z + h, -0.02, 0.06, trim)
    b(p, w / 2, w / 2 + t, z, z + h, -0.02, 0.06, trim)
    rail = z + h * (0.62 if bars == "craftsman" else 0.5)
    b(p, -w / 2, w / 2, rail, rail + 0.06, -0.02, 0.05, trim)
    if bars == "craftsman":
        for i in (1, 2):
            bx = -w / 2 + w * i / 3
            b(p, bx - 0.025, bx + 0.025, rail, z + h, -0.02, 0.045, trim)
    elif bars == "grid":
        b(p, -0.025, 0.025, z, z + h, -0.02, 0.045, trim)
        for zz in (z + h * 0.25, z + h * 0.75):
            b(p, -w / 2, w / 2, zz - 0.02, zz + 0.02, -0.02, 0.045, trim)
    if box_mat:
        # Flower box under the sill, with flowers poking out
        b(p, -w / 2 - 0.05, w / 2 + 0.05, z - 0.42, z - t, 0.06, 0.34, box_mat)
        b(p, -w / 2, w / 2, z - t, z - t + 0.08, 0.1, 0.3, "BoxwoodGreen")
        flowers = ("FlowerRed", "FlowerYellow", "FlowerWhite", "FlowerPink")
        n = max(3, int(w / 0.22))
        for i in range(n):
            u = -w / 2 + 0.1 + (w - 0.2) * i / (n - 1)
            b(p, u - 0.06, u + 0.06, z - t + 0.04, z - t + 0.18, 0.13 + 0.06 * (i % 2), 0.25, flowers[i % 4])


def window_band(p, x, y, z, w, h, count, face="front", trim="WhiteTrim", bars="craftsman", box_mat=None):
    """count windows side by side sharing their trim (a craftsman ribbon)."""
    each = w / count
    for i in range(count):
        cx = -w / 2 + each * (i + 0.5)
        if face in ("front", "back"):
            window(p, x + cx, y, z, each - 0.14, h, face, trim, bars)
        else:
            window(p, x, y + cx, z, each - 0.14, h, face, trim, bars)
    if box_mat:
        b = _wall_box(face, x, y)
        t = 0.12
        if face == "front":
            HOLES.append((x - w / 2 - 0.15, x + w / 2 + 0.15, z - 0.45, z))
        b(p, -w / 2 - 0.05, w / 2 + 0.05, z - 0.42, z - t, 0.06, 0.34, box_mat)
        b(p, -w / 2, w / 2, z - t, z - t + 0.08, 0.1, 0.3, "BoxwoodGreen")
        flowers = ("FlowerRed", "FlowerYellow", "FlowerWhite", "FlowerPink", "FlowerPurple")
        n = int(w / 0.22)
        for i in range(n):
            u = -w / 2 + 0.1 + (w - 0.2) * i / (n - 1)
            b(p, u - 0.06, u + 0.06, z - t + 0.04, z - t + 0.18, 0.13 + 0.06 * (i % 2), 0.25, flowers[i % 5])


def front_door(p, x, y, z, door_mat, trim="WhiteTrim", w=0.95, sidelights=False, face="front"):
    """A craftsman door: wood-look slab, three little windows up top and a shelf under them."""
    b = _wall_box(face, x, y)
    side = 0.45 if sidelights else 0.0
    if face == "front":
        HOLES.append((x - w / 2 - side - 0.25, x + w / 2 + side + 0.25, z, z + 2.55))
    b(p, -w / 2 - side - 0.14, w / 2 + side + 0.14, z, z + 2.35, -0.02, 0.06, trim)
    b(p, -w / 2 - side - 0.2, w / 2 + side + 0.2, z + 2.35, z + 2.5, -0.02, 0.1, trim)
    b(p, -w / 2, w / 2, z, z + 2.15, 0.0, 0.09, door_mat)
    for i in range(3):
        u = -w / 2 + w * (i + 0.5) / 3
        b(p, u - w / 8, u + w / 8, z + 1.55, z + 1.95, 0.0, 0.11, "WindowGlass")
    b(p, -w / 2 + 0.05, w / 2 - 0.05, z + 1.47, z + 1.53, 0.0, 0.13, door_mat)
    for u0, u1 in ((-w / 2 + 0.12, -0.04), (0.04, w / 2 - 0.12)):
        b(p, u0, u1, z + 0.25, z + 1.3, 0.0, 0.11, door_mat)  # raised panels
    b(p, w / 2 - 0.16, w / 2 - 0.1, z + 1.0, z + 1.12, 0.0, 0.15, "DarkMetal")  # handle
    if sidelights:
        for s in (-1, 1):
            u = s * (w / 2 + side / 2 + 0.04)
            b(p, u - side / 2 + 0.06, u + side / 2 - 0.06, z + 0.8, z + 2.1, -0.02, 0.08, "WindowGlass")
            b(p, u - side / 2 + 0.02, u + side / 2 - 0.02, z, z + 0.8, -0.02, 0.09, trim)


def porch_light(p, x, y, z, face="front"):
    b = _wall_box(face, x, y)
    if face == "front":
        HOLES.append((x - 0.18, x + 0.18, z - 0.1, z + 0.42))
    b(p, -0.06, 0.06, z - 0.05, z + 0.35, 0.0, 0.06, "DarkMetal")
    b(p, -0.11, 0.11, z, z + 0.3, 0.06, 0.24, "LampGlow")
    b(p, -0.14, 0.14, z + 0.3, z + 0.38, 0.04, 0.27, "DarkMetal")


def garage_door(p, x, y, z, w, h, mat, trim="WhiteTrim", wood=False):
    """A carriage-style garage door: panels, a row of windows and black handles."""
    b = _wall_box("front", x, y)
    b(p, -w / 2 - 0.16, w / 2 + 0.16, z, z + h + 0.2, -0.02, 0.06, trim)
    b(p, -w / 2, w / 2, z, z + h, 0.0, 0.08, mat)
    b(p, -w / 2, w / 2, z, z + 0.04, 0.0, 0.1, "DarkMetal")
    halves = (-w / 2 + 0.1, -0.04), (0.04, w / 2 - 0.1)
    for u0, u1 in halves:
        # Windows across the top
        n = 3
        for i in range(n):
            a = u0 + (u1 - u0) * i / n + 0.06
            c = u0 + (u1 - u0) * (i + 1) / n - 0.06
            b(p, a, c, z + h - 0.55, z + h - 0.15, 0.0, 0.1, "WindowGlass")
        if wood:
            # Vertical boards and a Z brace
            k = 6
            for i in range(1, k):
                u = u0 + (u1 - u0) * i / k
                b(p, u - 0.015, u + 0.015, z + 0.1, z + h - 0.65, 0.0, 0.1, "BrickDark")
            run = u1 - u0
            ang = math.degrees(math.atan2(h - 0.9, run))
            p.block((math.hypot(run, h - 0.9) - 0.45, 0.05, 0.12), mat,
                    at(x + (u0 + u1) / 2, y - 0.12, z + 0.1 + (h - 0.75) / 2, ry=-ang))
        else:
            # Two raised panels on each half
            b(p, u0 + 0.08, u1 - 0.08, z + 0.2, z + h * 0.36, 0.0, 0.11, mat)
            b(p, u0 + 0.08, u1 - 0.08, z + h * 0.42, z + h - 0.7, 0.0, 0.11, mat)
        # Strap hinges and a handle
        for zz in (z + 0.45, z + h - 0.9):
            b(p, u0 + 0.05, u0 + 0.5, zz, zz + 0.06, 0.0, 0.13, "DarkMetal")
            b(p, u1 - 0.5, u1 - 0.05, zz, zz + 0.06, 0.0, 0.13, "DarkMetal")
    for s in (-1, 1):
        b(p, s * 0.12 - 0.02, s * 0.12 + 0.02, z + 0.95, z + 1.25, 0.0, 0.14, "DarkMetal")


def corner_boards(p, x0, x1, y0, y1, z0, z1, trim, back=True):
    for sx in (x0, x1):
        for yy in ((y0, y1) if back else (y0,)):
            p.box((sx - 0.1, yy - 0.09, z0), (sx + 0.1, yy + 0.09, z1), trim)


def belt(p, x0, x1, y0, y1, z, trim, h=0.18):
    p.box((x0 - 0.06, y0 - 0.06, z - h / 2), (x1 + 0.06, y1 + 0.06, z + h / 2), trim)


def foundation(p, r, x0, x1, y0, y1, top, mat, stones=False, brick_lines=None):
    """The base the walls stand on. Stones get stacked rocks on the front."""
    p.box((x0 - 0.05, y0 - 0.05, 0.0), (x1 + 0.05, y1 + 0.05, top), mat)
    if stones:
        _stones(p, r, x0 - 0.05, x1 + 0.05, y0 - 0.1, 0.0, top - 0.02, 2)
    elif brick_lines:
        # A couple of darker brick courses so it reads as brick from the street
        for zz in (top * 0.35, top * 0.7):
            p.box((x0 - 0.07, y0 - 0.07, zz), (x1 + 0.07, y0 - 0.04, zz + 0.04), brick_lines)
    p.box((x0 - 0.09, y0 - 0.09, top - 0.06), (x1 + 0.09, y1 + 0.09, top), "StoneCap" if stones else "Concrete")


def courses(p, x0, x1, y, z0, z1, mat, step=0.45, depth=0.03, h=0.03):
    """Thin lines across a front wall (lap siding, shingle rows or brick
    courses) that stop at the windows and doors put on it so far."""
    z = z0 + step
    while z < z1 - 0.1:
        cuts = sorted((a, b) for a, b, za, zb in HOLES if za < z + h and zb > z and b > x0 and a < x1)
        x = x0
        for a, b in cuts + [(x1, x1)]:
            if a > x + 0.05:
                p.box((x, y - depth, z), (a, y + 0.01, z + h), mat)
            x = max(x, b)
        z += step


def side_gable(p, x0, x1, y0, y1, z_eave, z_ridge, roof, gable_mat, trim="WhiteTrim",
               overhang=0.55, rafters=True, braces=True):
    """A roof whose ridge runs left-right, with the gable ends on the sides."""
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    half = (y1 - y0) / 2
    pitch = math.atan2(z_ridge - z_eave, half)
    deg = math.degrees(pitch)
    p.profile_x([(y0, z_eave), (y1, z_eave), (cy, z_ridge)], x0, x1, gable_mat)
    slab = (half + overhang) / math.cos(pitch)
    length = (x1 - x0) + 2 * overhang
    for side in (-1, 1):
        ym = cy + side * (half + overhang) / 2
        zm = z_ridge - math.tan(pitch) * (half + overhang) / 2 + 0.12
        p.block((length, slab, 0.16), roof, at(cx, ym, zm, rx=-side * deg))
        for xe in (x0 - overhang - 0.04, x1 + overhang + 0.04):  # bargeboards
            p.block((0.1, slab, 0.24), trim, at(xe, ym, zm - 0.05, rx=-side * deg))
    # Fascia along the front and back eaves, and rafter tails under the front
    ze = z_eave - math.tan(pitch) * overhang + 0.02
    for side in (-1, 1):
        ye = cy + side * (half + overhang)
        p.box((x0 - overhang, ye - 0.05, ze - 0.12), (x1 + overhang, ye + 0.05, ze + 0.08), trim)
    if rafters:
        n = int((x1 - x0) / 0.75)
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            p.block((0.08, overhang, 0.12), trim,
                    at(x, y0 - overhang / 2, z_eave - math.tan(pitch) * overhang / 2 - 0.02, rx=deg))
    # Frieze board along the tops of the long walls
    for yy, s in ((y0, -1), (y1, 1)):
        p.box((x0 - 0.05, yy + s * 0.02 - 0.06, z_eave - 0.32), (x1 + 0.05, yy + s * 0.02 + 0.06, z_eave + 0.05), trim)
    if braces:
        for xe, s in ((x0, -1), (x1, 1)):
            for yy in (y0 + 0.35, y1 - 0.35):
                p.block((0.1, 0.1, 0.7), trim, at(xe + s * 0.12, yy, z_eave - 0.5, rx=0, ry=s * 40))


def front_gable(p, x0, x1, y0, y1, z_eave, z_ridge, roof, gable_mat, trim="WhiteTrim",
                overhang=0.55, braces=True, rafters=True):
    """A roof whose ridge runs front-to-back, with a big gable facing the street."""
    cx = (x0 + x1) / 2
    half = (x1 - x0) / 2
    pitch = math.atan2(z_ridge - z_eave, half)
    deg = math.degrees(pitch)
    p.profile_y([(x0, z_eave), (x1, z_eave), (cx, z_ridge)], y0, y1, gable_mat)
    slab = (half + overhang) / math.cos(pitch)
    depth = (y1 - y0) + 2 * overhang
    ymid = (y0 + y1) / 2
    for side in (-1, 1):
        xm = cx + side * (half + overhang) / 2
        zm = z_ridge - math.tan(pitch) * (half + overhang) / 2 + 0.12
        p.block((slab, depth, 0.16), roof, at(xm, ymid, zm, ry=side * deg))
        p.block((slab, 0.1, 0.26), trim, at(xm, y0 - overhang - 0.04, zm - 0.05, ry=side * deg))
        p.block((slab, 0.1, 0.26), trim, at(xm, y1 + overhang + 0.04, zm - 0.05, ry=side * deg))
        # Fascia along the side eaves
        xe = cx + side * (half + overhang)
        ze = z_eave - math.tan(pitch) * overhang + 0.02
        p.box((xe - 0.05, y0 - overhang, ze - 0.12), (xe + 0.05, y1 + overhang, ze + 0.08), trim)
        if rafters:
            n = max(2, int((y1 - y0) / 0.75))
            for i in range(n + 1):
                y = y0 + (y1 - y0) * i / n
                p.block((overhang, 0.08, 0.12), trim,
                        at(cx + side * (half + overhang / 2), y, z_eave - math.tan(pitch) * overhang / 2 - 0.02, ry=side * deg))
        # Frieze along the side wall tops
        xw = cx + side * half
        p.box((xw - 0.06, y0 - 0.05, z_eave - 0.32), (xw + 0.06, y1 + 0.05, z_eave + 0.05), trim)
    # Trim across the bottom of the front gable, knee braces and a vent
    p.box((x0 - 0.08, y0 - 0.1, z_eave - 0.05), (x1 + 0.08, y0 + 0.02, z_eave + 0.12), trim)
    if braces:
        for side in (-1, 1):
            # Knee brace from the wall up under the eave
            p.block((0.1, 0.1, 0.7), trim, at(cx + side * (half + 0.12), y0 + 0.3, z_eave - 0.5, ry=side * 40))
            # Outlooker: a beam end poking out of the gable under the roof
            xo = half * 0.5
            zo = z_ridge - math.tan(pitch) * xo - 0.3
            p.block((0.12, overhang + 0.05, 0.14), trim, at(cx + side * xo, y0 - overhang / 2 + 0.02, zo))


def gable_vent(p, cx, y, z, w=0.7, h=0.45, trim="WhiteTrim", face="front"):
    """A little louvered vent high in a gable."""
    b = _wall_box(face, cx, y)
    b(p, -w / 2 - 0.08, w / 2 + 0.08, z - 0.08, z + h + 0.08, -0.02, 0.05, trim)
    b(p, -w / 2, w / 2, z, z + h, -0.02, 0.06, "DarkMetal")
    for i in range(4):
        zz = z + h * (i + 0.5) / 4
        b(p, -w / 2, w / 2, zz - 0.025, zz + 0.025, -0.02, 0.09, trim)


def hip_roof(p, x0, x1, y0, y1, z, rise, mat, trim="WhiteTrim", overhang=0.75, thick=0.2):
    """A hip roof: sloping on all four sides up to a short ridge."""
    X0, X1, Y0, Y1 = x0 - overhang, x1 + overhang, y0 - overhang, y1 + overhang
    d = (Y1 - Y0) / 2
    cy = (Y0 + Y1) / 2
    zb = z - thick
    bm = p.bm
    V = bm.verts.new
    b = [V((X0, Y0, zb)), V((X1, Y0, zb)), V((X1, Y1, zb)), V((X0, Y1, zb))]
    e = [V((X0, Y0, z)), V((X1, Y0, z)), V((X1, Y1, z)), V((X0, Y1, z))]
    r0, r1 = V((X0 + d, cy, z + rise)), V((X1 - d, cy, z + rise))
    F = bm.faces.new
    faces = [F((b[3], b[2], b[1], b[0]))]
    for i in range(4):
        j = (i + 1) % 4
        faces.append(F((b[i], b[j], e[j], e[i])))
    faces += [F((e[0], e[1], r1, r0)), F((e[2], e[3], r0, r1)), F((e[1], e[2], r1)), F((e[3], e[0], r0))]
    p._add(faces, mat)
    # White fascia all the way around
    o = 0.05
    p.box((X0 - o, Y0 - o, zb - 0.05), (X1 + o, Y0 + 0.05, z - 0.02), trim)
    p.box((X0 - o, Y1 - 0.05, zb - 0.05), (X1 + o, Y1 + o, z - 0.02), trim)
    p.box((X0 - o, Y0, zb - 0.05), (X0 + 0.05, Y1, z - 0.02), trim)
    p.box((X1 - 0.05, Y0, zb - 0.05), (X1 + o, Y1, z - 0.02), trim)


def shed_roof(p, x0, x1, y_front, y_back, z_back, z_front, roof, trim="WhiteTrim", overhang=0.3):
    """A gently sloping porch roof against the wall, with a ceiling and beam."""
    run = y_back - y_front + overhang
    ang = math.degrees(math.atan2(z_back - z_front, run))
    length = math.hypot(run, z_back - z_front)
    ym = (y_front - overhang + y_back) / 2
    p.block((x1 - x0 + 2 * overhang, length, 0.16), roof, at((x0 + x1) / 2, ym, (z_back + z_front) / 2 + 0.08, rx=ang))
    p.box((x0 - overhang, y_front - overhang - 0.06, z_front - 0.12),
          (x1 + overhang, y_front - overhang + 0.04, z_front + 0.1), trim)


def column(p, r, x, y, floor, pier_mat, top, trim="WhiteTrim", pier_h=0.95, stones=False):
    """A craftsman porch column: square pier, then a white column that tapers up."""
    pm = r.choice(("StoneTan", "StoneGrey", "StoneBrown")) if stones else pier_mat
    p.rounded_box((x - 0.3, y - 0.3, floor), (x + 0.3, y + 0.3, floor + pier_h), pm, bevel=0.035)
    if not stones:
        for zz in (floor + pier_h * 0.33, floor + pier_h * 0.66):
            p.box((x - 0.31, y - 0.31, zz), (x + 0.31, y + 0.31, zz + 0.03), "BrickDark")
    p.box((x - 0.35, y - 0.35, floor + pier_h), (x + 0.35, y + 0.35, floor + pier_h + 0.08), "StoneCap" if stones else trim)
    h = top - (floor + pier_h + 0.08) - 0.1
    p.cylinder((0, 0, 0), 0.27, h, trim, segments=4, radius_top=0.18,
               xf=at(x, y, floor + pier_h + 0.08, rz=45))
    p.box((x - 0.2, y - 0.2, top - 0.1), (x + 0.2, y + 0.2, top), trim)


def railing(p, x0, y0, z0, x1, y1, z1, trim="WhiteTrim", height=0.8, spacing=0.15):
    dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
    run = math.hypot(dx, dy)
    ang = math.degrees(math.atan2(dy, dx))
    n = max(1, int(run / spacing))
    for i in range(1, n):
        f = i / n
        p.box((-0.022, -0.022, 0.06), (0.022, 0.022, height - 0.06), trim,
              at(x0 + dx * f, y0 + dy * f, z0 + dz * f, rz=ang))
    slope = math.degrees(math.atan2(dz, run))
    length = math.hypot(run, dz)
    mid = (x0 + dx / 2, y0 + dy / 2, z0 + dz / 2)
    for zz, size in ((0.06, (length, 0.06, 0.06)), (height, (length + 0.06, 0.11, 0.07))):
        p.block(size, trim, at(mid[0], mid[1], mid[2] + zz, rz=ang) @ at(ry=-slope))


def steps(p, x0, x1, y_top, top, count, tread=0.3, mat="Concrete", nose="WhiteTrim"):
    """Steps coming down toward the front from y_top (at height top) to the ground."""
    rise = top / (count + 1)
    for i in range(count):
        z = top - rise * (i + 1)
        yf = y_top - tread * (i + 1)
        p.box((x0, yf, 0.0), (x1, y_top, z), mat)
        if nose:
            p.box((x0, yf - 0.03, z - 0.04), (x1, yf + 0.18, z + 0.005), nose)
    return y_top - tread * count


def chimney(p, r, x0, x1, y0, y1, z_top, mat, stones=False):
    p.box((x0, y0, 0.0), (x1, y1, z_top), "StoneMortar" if stones else mat)
    if stones:
        _stones(p, r, x0, x1, y0 - 0.05, 0.0, z_top, int(z_top / 0.42))
        # Stones on the outer side too, so it reads from up the street
    else:
        z = 0.5
        while z < z_top - 0.3:
            p.box((x0 - 0.01, y0 - 0.02, z), (x1 + 0.01, y1 + 0.02, z + 0.035), "BrickDark")
            z += 0.55
    p.box((x0 - 0.1, y0 - 0.1, z_top), (x1 + 0.1, y1 + 0.1, z_top + 0.15), "StoneCap")
    p.box((x0 + 0.15, y0 + 0.15, z_top + 0.15), (x0 + 0.42, y0 + 0.42, z_top + 0.45), "DarkMetal")


def bushes(p, r, xs, y, base=0.0, big=0.5):
    for i, x in enumerate(xs):
        p.ball((x + r.uniform(-0.08, 0.08), y + r.uniform(-0.05, 0.05), base + big * 0.6), r.uniform(big * 0.8, big),
               "BoxwoodGreen" if i % 2 == 0 else "BoxwoodLight", scale=(1, 0.85, 0.85), detail=1)


def walk(p, x0, x1, y0, y1, mat="Concrete"):
    """A flat path on the ground (slightly raised so it doesn't flicker)."""
    p.box((x0, y0, 0.0), (x1, y1, 0.04), mat)
    # Expansion joints
    n = int(abs(y1 - y0) / 1.2)
    for i in range(1, n + 1):
        y = y0 + (y1 - y0) * i / (n + 1)
        p.box((x0 + 0.02, y - 0.015, 0.035), (x1 - 0.02, y + 0.015, 0.045), "ConcreteJoint")


# --- The houses ------------------------------------------------------------------

@model("house_2story_garage_left", G, "Sage two-story with a long front porch (brick piers, white tapered columns), a front gable over the middle, and a gabled garage on the left.")
def house_2story_garage_left(m):
    p, r = m.root, m.rand
    HOLES.clear()
    trim, siding, shingle, roof, brick = "CreamTrim", "SageSiding", "SageShingle", "SlateRoof", "FoundationBrick"
    x0, x1, y0, y1 = -1.4, 6.0, -2.2, 3.6
    eave = FLOOR + 2 * STORY
    foundation(p, r, x0, x1, y0, y1, FLOOR, brick, brick_lines="BrickDark")
    p.box((x0, y0, FLOOR), (x1, y1, eave), siding)
    corner_boards(p, x0, x1, y0, y1, FLOOR, eave, trim)
    belt(p, x0, x1, y0, y1, FLOOR + STORY, trim)
    side_gable(p, x0, x1, y0, y1, eave, eave + 2.4, roof, shingle, trim)
    # Front gable over the middle of the house, with the upstairs windows in it
    gx0, gx1 = 0.9, 4.1
    p.box((gx0, y0, eave - 0.3), (gx1, y0 + 2.6, eave + 0.05), siding)
    front_gable(p, gx0, gx1, y0, y0 + 2.6, eave, eave + 1.9, roof, shingle, trim, overhang=0.4, rafters=False)
    gable_vent(p, 2.5, y0, eave + 0.35, 0.6, 0.45, trim)
    # Porch across the front of the house
    py = -4.5
    p.box((x0, py, 0.0), (x1, y0, FLOOR - 0.1), brick)
    p.box((x0 - 0.05, py - 0.05, FLOOR - 0.12), (x1 + 0.05, y0, FLOOR), "PorchFloor")
    top = FLOOR + 2.75
    cols = (-1.1, 1.45, 3.75, 5.7)
    for x in cols:
        column(p, r, x, py + 0.32, FLOOR, brick, top, trim)
    railing(p, cols[1] + 0.3, py + 0.32, FLOOR, cols[2] - 0.3, py + 0.32, FLOOR, trim)
    railing(p, cols[2] + 0.3, py + 0.32, FLOOR, cols[3] - 0.3, py + 0.32, FLOOR, trim)
    railing(p, cols[3], py + 0.62, FLOOR, cols[3], y0 - 0.1, FLOOR, trim)
    p.box((x0 - 0.1, py + 0.05, top), (x1 + 0.1, py + 0.6, top + 0.3), trim)  # beam
    p.box((x0, py + 0.1, top - 0.02), (x1, y0, top + 0.04), "PorchCeiling")
    shed_roof(p, x0 - 0.1, x1 + 0.1, py, y0, top + 0.9, top + 0.3, roof, trim)
    sy = steps(p, -0.45, 0.95, py, FLOOR, 2, mat=brick, nose="Concrete")
    walk(p, -0.4, 0.9, -6.2, sy)
    # Door, porch light and windows
    front_door(p, 0.25, y0, FLOOR, "RedDoor", trim)
    porch_light(p, -0.65, y0, FLOOR + 1.6)
    window_band(p, 2.9, y0, FLOOR + 0.75, 2.6, 1.45, 2, trim=trim)
    window(p, 5.0, y0, FLOOR + 0.75, 0.85, 1.45, trim=trim)
    window_band(p, 2.5, y0, FLOOR + STORY + 0.7, 2.2, 1.3, 2, trim=trim)
    window(p, -0.3, y0, FLOOR + STORY + 0.7, 0.85, 1.3, trim=trim)
    window(p, 5.1, y0, FLOOR + STORY + 0.7, 0.85, 1.3, trim=trim)
    for y in (-0.6, 1.9):
        window(p, x1, y, FLOOR + 0.75, 0.85, 1.4, "right", trim)
        window(p, x1, y, FLOOR + STORY + 0.7, 0.85, 1.3, "right", trim)
    for x in (0.5, 3.0, 5.0):
        window(p, x, y1, FLOOR + STORY + 0.7, 0.85, 1.3, "back", trim)
    window_band(p, 3.8, y1, FLOOR + 0.75, 2.4, 1.4, 2, face="back", trim=trim)
    front_door(p, 1.0, y1, FLOOR, "RedDoor", trim, face="back")
    chimney(p, r, x1 + 0.02, x1 + 0.6, 0.0, 1.0, eave + 3.0, brick)
    # Garage, set back a little, with its own front gable
    gy0 = -2.9
    gx0, gx1 = -6.3, -1.4
    p.box((gx0, gy0, 0.0), (gx1, y1 - 0.4, 0.1), "Concrete")
    p.box((gx0, gy0, 0.1), (gx1, y1 - 0.4, 3.0), siding)
    corner_boards(p, gx0, gx1, gy0, y1 - 0.4, 0.1, 3.0, trim)
    front_gable(p, gx0, gx1, gy0, y1 - 0.4, 3.0, 5.0, roof, shingle, trim, overhang=0.4)
    window(p, (gx0 + gx1) / 2, gy0, 3.35, 0.9, 0.7, trim=trim, bars="plain")
    garage_door(p, (gx0 + gx1) / 2, gy0, 0.1, 3.1, 2.25, "GarageDoor", trim)
    porch_light(p, gx1 - 0.35, gy0, 2.0)
    window(p, gx0, 1.0, 1.2, 0.85, 1.2, "left", trim)
    walk(p, gx0 + 0.25, gx1 - 0.15, -6.2, gy0, "DrivewayConcrete")
    # Bushes along the porch
    bushes(p, r, (2.0, 2.9, 3.8, 4.7, 5.5), py - 0.55)
    bushes(p, r, (-1.15,), py - 0.55, big=0.45)
    return m


@model("house_2story_garage_right", G, "Brick first floor and slate blue shingles upstairs, a little gabled entry portico on tapered columns, flower boxes, and a gabled garage on the right with wood carriage doors.")
def house_2story_garage_right(m):
    p, r = m.root, m.rand
    HOLES.clear()
    trim, roof = "WhiteTrim", "CharcoalRoof"
    x0, x1, y0, y1 = -6.1, 1.4, -2.4, 3.6
    eave = FLOOR + 2 * STORY
    foundation(p, r, x0, x1, y0, y1, FLOOR, "BrickDark")
    p.box((x0, y0, FLOOR), (x1, y1, FLOOR + STORY), "WarmBrick")
    p.box((x0, y0, FLOOR + STORY), (x1, y1, eave), "SlateBlueSiding")
    corner_boards(p, x0, x1, y0, y1, FLOOR + STORY, eave, trim)
    belt(p, x0, x1, y0, y1, FLOOR + STORY, trim, h=0.22)
    side_gable(p, x0, x1, y0, y1, eave, eave + 2.5, roof, "SlateBlueSiding", trim)
    # Entry portico
    dx = -1.6
    px0, px1, py = dx - 1.35, dx + 1.35, -4.2
    p.box((px0, py, 0.0), (px1, y0, FLOOR - 0.1), "WarmBrick")
    p.box((px0 - 0.05, py - 0.05, FLOOR - 0.12), (px1 + 0.05, y0, FLOOR), "Concrete")
    top = FLOOR + 2.7
    for x in (px0 + 0.3, px1 - 0.3):
        column(p, r, x, py + 0.32, FLOOR, "WarmBrick", top, trim, pier_h=0.8)
    p.box((px0 - 0.1, py + 0.05, top), (px1 + 0.1, py + 0.6, top + 0.3), trim)
    p.box((px0, py + 0.1, top - 0.02), (px1, y0, top + 0.04), "PorchCeiling")
    front_gable(p, px0 - 0.1, px1 + 0.1, py + 0.05, y0, top + 0.3, top + 1.6, roof, "SlateBlueSiding", trim,
                overhang=0.3, braces=False, rafters=False)
    gable_vent(p, dx, py + 0.05, top + 0.5, 0.55, 0.4, trim)
    sy = steps(p, dx - 0.75, dx + 0.75, py, FLOOR, 2, mat="WarmBrick", nose="Concrete")
    walk(p, dx - 0.65, dx + 0.65, -6.2, sy)
    front_door(p, dx, y0, FLOOR, "YellowDoor", trim, sidelights=True)
    porch_light(p, dx + 1.05, y0, FLOOR + 1.6)
    # Windows: a wide picture window with flower box, upstairs trio, sides and back
    for x in (-5.15, -3.75):
        window(p, x, y0, FLOOR + 0.85, 1.05, 1.45, trim=trim, bars="grid")
    p.box((-5.85, y0 - 0.38, FLOOR + 0.43), (-3.05, y0 - 0.06, FLOOR + 0.73), "WhiteTrim")
    HOLES.append((-5.9, -3.0, FLOOR + 0.4, FLOOR + 0.9))
    for i, x in enumerate([-5.75 + 0.18 * k for k in range(16)]):
        p.box((x - 0.07, y0 - 0.32, FLOOR + 0.72), (x + 0.07, y0 - 0.14, FLOOR + 0.86),
              ("FlowerYellow", "FlowerRed", "FlowerWhite", "BoxwoodGreen")[i % 4])
    window(p, 0.55, y0, FLOOR + 0.85, 0.85, 1.45, trim=trim, bars="grid")
    for x in (-4.6, -1.6, 0.3):
        window(p, x, y0, FLOOR + STORY + 0.7, 1.0, 1.3, trim=trim, bars="grid")
    for y in (-0.8, 1.8):
        window(p, x0, y, FLOOR + 0.85, 0.85, 1.4, "left", trim, bars="grid")
        window(p, x0, y, FLOOR + STORY + 0.7, 0.85, 1.3, "left", trim, bars="grid")
    for x in (-4.6, -2.0, 0.4):
        window(p, x, y1, FLOOR + STORY + 0.7, 0.9, 1.3, "back", trim, bars="grid")
    window(p, -4.2, y1, FLOOR + 0.85, 1.2, 1.4, "back", trim, bars="grid")
    front_door(p, -1.2, y1, FLOOR, "YellowDoor", trim, face="back")
    courses(p, x0, x1, y0, FLOOR, FLOOR + STORY, "BrickDark")
    courses(p, x0 - 0.02, x1 + 0.02, y0, FLOOR + STORY, eave - 0.2, "SlateBlueCourse", step=0.35, h=0.04)
    chimney(p, r, x0 - 0.6, x0 - 0.02, 0.5, 1.5, eave + 3.0, "WarmBrick")
    # Garage with a gable and wood carriage doors
    gx0, gx1, gy0 = 1.4, 6.3, -3.0
    p.box((gx0, gy0, 0.0), (gx1, y1 - 0.5, 0.1), "Concrete")
    p.box((gx0, gy0, 0.1), (gx1, y1 - 0.5, 0.9), "WarmBrick")
    p.box((gx0, gy0, 0.9), (gx1, y1 - 0.5, 3.0), "SlateBlueSiding")
    p.box((gx0 - 0.05, gy0 - 0.06, 0.86), (gx1 + 0.05, y1 - 0.45, 0.96), trim)
    corner_boards(p, gx0, gx1, gy0, y1 - 0.5, 0.9, 3.0, trim, back=False)
    front_gable(p, gx0, gx1, gy0, y1 - 0.5, 3.0, 5.0, roof, "SlateBlueSiding", trim, overhang=0.4)
    window_band(p, (gx0 + gx1) / 2, gy0, 3.3, 1.5, 0.8, 2, trim=trim, bars="grid")
    garage_door(p, (gx0 + gx1) / 2, gy0, 0.1, 3.2, 2.25, "WoodGarageDoor", trim, wood=True)
    window(p, gx1, 1.0, 1.25, 0.85, 1.2, "right", trim, bars="grid")
    walk(p, gx0 + 0.2, gx1 - 0.25, -6.2, gy0, "DrivewayConcrete")
    bushes(p, r, (-5.6, -4.6, -3.6, -0.3, 0.6), y0 - 0.75)
    return m


@model("house_3story_garage_right", G, "Tall mustard and cream house: a big shingled front gable for the third floor, a full porch on stone piers with a pediment over the steps, and a gabled garage on the right.")
def house_3story_garage_right(m):
    p, r = m.root, m.rand
    HOLES.clear()
    trim, roof = "WhiteTrim", "DarkBrownRoof"
    x0, x1, y0, y1 = -6.4, 0.9, -2.2, 3.7
    eave = FLOOR + 2 * STORY
    foundation(p, r, x0, x1, y0, y1, FLOOR, "StoneMortar", stones=True)
    p.box((x0, y0, FLOOR), (x1, y1, FLOOR + STORY), "MustardSiding")
    p.box((x0 + 0.03, y0 + 0.03, FLOOR + STORY), (x1 - 0.03, y1 - 0.03, eave), "CreamShingleSiding")
    # Flared shingle skirt between the floors
    p.box((x0 - 0.12, y0 - 0.12, FLOOR + STORY - 0.05), (x1 + 0.12, y1 + 0.12, FLOOR + STORY + 0.2), "CreamShingleSiding")
    corner_boards(p, x0, x1, y0, y1, FLOOR, FLOOR + STORY, trim)
    belt(p, x0, x1, y0, y1, FLOOR + STORY - 0.1, trim, h=0.12)
    front_gable(p, x0, x1, y0, y1, eave, eave + 3.4, roof, "CreamShingleSiding", trim, overhang=0.6)
    cx = (x0 + x1) / 2
    # Third floor: three windows and a vent in the gable
    window_band(p, cx, y0, eave + 0.45, 2.4, 1.15, 3, trim=trim)
    gable_vent(p, cx, y0, eave + 2.1, 0.5, 0.4, trim)
    # Porch across the whole front, stone piers, pediment over the steps
    py = -4.5
    p.box((x0, py, 0.0), (x1, y0, FLOOR - 0.1), "StoneMortar")
    _stones(p, r, x0, x1, py - 0.05, 0.0, FLOOR - 0.12, 1)
    p.box((x0 - 0.05, py - 0.05, FLOOR - 0.12), (x1 + 0.05, y0, FLOOR), "PorchFloor")
    top = FLOOR + 2.75
    dx = -2.8
    cols = (x0 + 0.3, dx - 1.0, dx + 1.0, x1 - 0.3)
    for x in cols:
        column(p, r, x, py + 0.32, FLOOR, None, top, trim, stones=True)
    railing(p, cols[0] + 0.3, py + 0.32, FLOOR, cols[1] - 0.3, py + 0.32, FLOOR, trim)
    railing(p, cols[2] + 0.3, py + 0.32, FLOOR, cols[3] - 0.3, py + 0.32, FLOOR, trim)
    for x in (cols[0], cols[3]):
        railing(p, x, py + 0.62, FLOOR, x, y0 - 0.1, FLOOR, trim)
    p.box((x0 - 0.1, py + 0.05, top), (x1 + 0.1, py + 0.6, top + 0.3), trim)
    p.box((x0, py + 0.1, top - 0.02), (x1, y0, top + 0.04), "PorchCeiling")
    shed_roof(p, x0 - 0.1, x1 + 0.1, py, y0, top + 0.85, top + 0.3, roof, trim)
    front_gable(p, dx - 1.35, dx + 1.35, py - 0.1, py + 1.4, top + 0.3, top + 1.55, roof, "CreamShingleSiding", trim,
                overhang=0.25, braces=False, rafters=False)
    sy = steps(p, dx - 0.7, dx + 0.7, py, FLOOR, 2, mat="Concrete")
    walk(p, dx - 0.65, dx + 0.65, -6.2, sy)
    front_door(p, dx, y0, FLOOR, "TealDoor", trim)
    porch_light(p, dx - 0.95, y0, FLOOR + 1.6)
    window_band(p, -5.2, y0, FLOOR + 0.75, 1.8, 1.45, 2, trim=trim)
    window_band(p, -0.4, y0, FLOOR + 0.75, 1.8, 1.45, 2, trim=trim)
    for x in (-5.1, -2.75, -0.4):
        window(p, x, y0, FLOOR + STORY + 0.65, 0.9, 1.3, trim=trim)
    for y in (-0.8, 1.2, 3.0):
        window(p, x0, y, FLOOR + 0.75, 0.8, 1.4, "left", trim)
        window(p, x0, y, FLOOR + STORY + 0.65, 0.8, 1.25, "left", trim)
    for x in (-5.0, -2.75, -0.5):
        window(p, x, y1, FLOOR + STORY + 0.65, 0.9, 1.3, "back", trim)
    window(p, cx, y1, eave + 0.5, 1.0, 1.0, "back", trim)
    window_band(p, -4.6, y1, FLOOR + 0.75, 1.8, 1.4, 2, face="back", trim=trim)
    front_door(p, -1.6, y1, FLOOR, "TealDoor", trim, face="back")
    courses(p, x0, x1, y0, FLOOR + STORY + 0.05, eave - 0.1, "GarageDoorTan", step=0.4, depth=0.06, h=0.04)
    chimney(p, r, x0 - 0.65, x0 - 0.02, 0.3, 1.4, eave + 4.0, "StoneGrey", stones=True)
    # Garage
    gx0, gx1, gy0 = 0.9, 6.4, -3.0
    p.box((gx0, gy0, 0.0), (gx1, y1 - 0.4, 0.1), "Concrete")
    p.box((gx0, gy0, 0.1), (gx1, y1 - 0.4, 3.0), "MustardSiding")
    corner_boards(p, gx0, gx1, gy0, y1 - 0.4, 0.1, 3.0, trim, back=False)
    front_gable(p, gx0, gx1, gy0, y1 - 0.4, 3.0, 5.2, roof, "CreamShingleSiding", trim, overhang=0.45)
    window_band(p, (gx0 + gx1) / 2, gy0, 3.3, 1.8, 0.9, 3, trim=trim, bars="plain")
    garage_door(p, (gx0 + gx1) / 2, gy0, 0.1, 3.4, 2.25, "GarageDoorTan", trim)
    porch_light(p, gx0 + 0.4, gy0, 2.0)
    window(p, gx1, 1.0, 1.2, 0.85, 1.2, "right", trim)
    walk(p, gx0 + 0.3, gx1 - 0.3, -6.2, gy0, "DrivewayConcrete")
    bushes(p, r, (-6.0, -5.1, -4.3, -1.4, -0.4, 0.5), py - 0.55)
    return m


@model("house_ranch", G, "Long one-story ranch: low hip roof with deep eaves, brick base, a big picture window, a gabled entry porch on tapered columns, and a garage under the same roof.")
def house_ranch(m):
    p, r = m.root, m.rand
    HOLES.clear()
    trim, roof, brick, siding = "WhiteTrim", "RanchRoof", "BrickAccent", "RanchSiding"
    x0, x1, y0, y1 = -6.3, 6.3, -2.4, 3.6
    floor = 0.4
    wall = 3.25
    foundation(p, r, x0, x1, y0, y1, floor, "BrickDark")
    gx = 2.0  # garage starts here
    p.box((x0, y0, floor), (gx, y1, wall), siding)
    p.box((gx, y0, 0.1), (x1, y1, wall), siding)
    p.box((gx, y0, 0.0), (x1, y1, 0.1), "Concrete")
    # Brick wainscot across the front of the house part and the sides
    bz = floor + 0.85
    p.box((x0 - 0.06, y0 - 0.06, floor), (gx, y0 + 0.5, bz), brick)
    p.box((x0 - 0.06, y0, floor), (x0 + 0.3, y1 + 0.06, bz), brick)
    courses(p, x0 - 0.06, gx, y0 - 0.06, floor, bz, "BrickDark", step=0.28)
    p.box((x0 - 0.1, y0 - 0.12, bz), (gx, y0 + 0.4, bz + 0.07), trim)
    # Board-and-batten strips on the siding (vertical), front only
    x = x0 + 0.4
    while x < x1 - 0.2:
        if not (gx + 0.2 < x < x1 - 0.2):
            p.box((x - 0.03, y0 - 0.05, bz + 0.07 if x < gx else 0.1), (x + 0.03, y0, wall - 0.3), siding)
        x += 0.6
    corner_boards(p, x0, x1, y0, y1, floor, wall, trim)
    p.box((x0 - 0.05, y0 - 0.06, wall - 0.3), (x1 + 0.05, y0 + 0.02, wall), trim)
    hip_roof(p, x0, x1, y0, y1, wall + 0.05, 2.1, roof, trim, overhang=0.8)
    # Rafter tails under the front eave
    xx = x0 - 0.5
    while xx < x1 + 0.6:
        p.box((xx - 0.04, y0 - 0.75, wall - 0.25), (xx + 0.04, y0, wall - 0.12), trim)
        xx += 0.7
    # Gabled entry porch
    dx = -1.0
    px0, px1, py = dx - 1.6, dx + 1.6, -4.4
    p.box((px0, py, 0.0), (px1, y0, floor - 0.1), brick)
    p.box((px0 - 0.05, py - 0.05, floor - 0.12), (px1 + 0.05, y0, floor), "Concrete")
    top = floor + 2.75
    for x in (px0 + 0.3, px1 - 0.3):
        column(p, r, x, py + 0.32, floor, brick, top, trim, pier_h=1.0)
    p.box((px0 - 0.1, py + 0.05, top), (px1 + 0.1, py + 0.6, top + 0.3), trim)
    p.box((px0, py + 0.1, top - 0.02), (px1, y0, top + 0.04), "PorchCeiling")
    front_gable(p, px0 - 0.1, px1 + 0.1, py + 0.05, y0 + 0.6, top + 0.3, top + 2.0, roof, "RanchShingle", trim,
                overhang=0.35, rafters=False)
    gable_vent(p, dx, py + 0.05, top + 0.7, 0.7, 0.5, trim)
    sy = steps(p, dx - 0.8, dx + 0.8, py, floor, 1, mat="Concrete", nose=None)
    walk(p, dx - 0.7, dx + 0.7, -6.2, sy)
    front_door(p, dx, y0, floor, "OrangeDoor", trim, sidelights=True)
    porch_light(p, dx + 1.2, y0, floor + 1.6)
    # Big picture window (wide middle pane, narrow ones each side), flower bed under
    cxw = -4.4
    window(p, cxw, y0, floor + 1.05, 1.6, 1.55, trim=trim, bars="plain")
    for s in (-1, 1):
        window(p, cxw + s * 1.12, y0, floor + 1.05, 0.5, 1.55, trim=trim)
    window(p, 1.15, y0, floor + 1.25, 0.8, 1.2, trim=trim)
    for y in (-0.8, 1.8):
        window(p, x0, y, floor + 1.05, 0.9, 1.35, "left", trim)
    window(p, x1, 1.5, 1.2, 0.85, 1.1, "right", trim)
    for x in (-5.0, -2.5, 0.4):
        window(p, x, y1, floor + 1.05, 1.0, 1.35, "back", trim)
    front_door(p, 3.2, y1, 0.1, "OrangeDoor", trim, face="back")
    chimney(p, r, -3.4, -2.6, 1.0, 1.8, wall + 3.1, brick)
    # Garage
    garage_door(p, (gx + x1) / 2, y0, 0.1, 3.4, 2.25, "GarageDoor", trim)
    walk(p, gx + 0.3, x1 - 0.3, -6.2, y0, "DrivewayConcrete")
    p.box((x0 + 0.3, y0 - 1.0, 0.0), (dx - 1.7, y0 - 0.05, 0.12), "Mulch")
    bushes(p, r, (-5.8, -5.0, -3.8, -3.0), y0 - 0.55, big=0.45)
    bushes(p, r, (1.2,), y0 - 0.6, big=0.4)
    return m


@model("house_suburban", G, "Small tan bungalow: front gable with rust shingles and knee braces, a gabled porch on stone piers off to one side, a flower box and a stone chimney.")
def house_suburban(m):
    p, r = m.root, m.rand
    HOLES.clear()
    trim, roof, siding, shingle = "WhiteTrim", "BungalowRoof", "BungalowSiding", "BungalowShingle"
    x0, x1, y0, y1 = -3.2, 3.2, -1.6, 3.2
    floor = 0.5
    wall = floor + STORY + 0.1
    foundation(p, r, x0, x1, y0, y1, floor, "StoneMortar", stones=True)
    p.box((x0, y0, floor), (x1, y1, wall), siding)
    corner_boards(p, x0, x1, y0, y1, floor, wall, trim)
    front_gable(p, x0, x1, y0, y1, wall, wall + 2.5, roof, shingle, trim, overhang=0.6)
    window(p, 0.0, y0, wall + 0.4, 1.0, 0.75, trim=trim)
    # Gabled porch on the left half
    px0, px1, py = x0 - 0.1, 0.5, -3.6
    p.box((px0, py, 0.0), (px1, y0, floor - 0.1), "StoneMortar")
    _stones(p, r, px0, px1, py - 0.05, 0.0, floor - 0.12, 1)
    p.box((px0 - 0.05, py - 0.05, floor - 0.12), (px1 + 0.05, y0, floor), "PorchFloor")
    top = floor + 2.6
    for x in (px0 + 0.35, px1 - 0.3):
        column(p, r, x, py + 0.32, floor, None, top, trim, pier_h=0.9, stones=True)
    railing(p, px0 + 0.35, py + 0.62, floor, px0 + 0.35, y0 - 0.1, floor, trim)
    p.box((px0 - 0.1, py + 0.05, top), (px1 + 0.1, py + 0.6, top + 0.3), trim)
    p.box((px0, py + 0.1, top - 0.02), (px1, y0, top + 0.04), "PorchCeiling")
    front_gable(p, px0 - 0.1, px1 + 0.1, py + 0.05, y0 + 0.4, top + 0.3, top + 1.5, roof, shingle, trim,
                overhang=0.3, rafters=False)
    dx = -1.15
    sy = steps(p, dx - 0.65, dx + 0.65, py, floor, 1, mat="Concrete", nose=None)
    walk(p, dx - 0.6, dx + 0.6, -4.6, sy)
    front_door(p, dx, y0, floor, "BlueDoor", trim)
    porch_light(p, dx + 0.85, y0, floor + 1.6)
    window(p, -2.5, y0, floor + 0.75, 0.75, 1.4, trim=trim)
    window_band(p, 1.85, y0, floor + 0.75, 1.9, 1.4, 2, trim=trim, box_mat="WhiteTrim")
    for y in (-0.6, 1.6):
        window(p, x0, y, floor + 0.75, 0.85, 1.35, "left", trim)
        window(p, x1, y, floor + 0.75, 0.85, 1.35, "right", trim)
    window(p, -1.3, y1, floor + 0.85, 0.9, 1.3, "back", trim)
    front_door(p, 1.3, y1, floor, "BlueDoor", trim, face="back")
    courses(p, x0, x1, y0, floor, wall - 0.25, "BungalowLap", step=0.3)
    chimney(p, r, x1 + 0.02, x1 + 0.6, 0.6, 1.5, wall + 3.0, "StoneGrey", stones=True)
    bushes(p, r, (1.0, 2.0, 2.9), y0 - 0.55, big=0.42)
    bushes(p, r, (-2.9,), py - 0.5, big=0.4)
    return m
