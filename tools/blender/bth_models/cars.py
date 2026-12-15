"""Cars: the parked cars along the curbs and the ones that drive around.

Every car is built the same way, so they look like one family:

  * The lower body is a smooth "loft": slices across the car from the nose
    to the tail (height and width of each slice), joined up. The slices have
    rounded corners, so the hood, fenders and trunk curve instead of being
    boxes.
  * The cabin on top is a second loft. Its faces are painted by where they
    are: the windshield, side and back windows are glass; the roof and the
    pillars between the windows are the body color.
  * Bumpers, lights, grille, mirrors, handles and dark wheel arches are
    added on top.
  * The four wheels are their own parts (WheelFL, WheelFR, WheelBL, WheelBR)
    with their origin on the axle, so the game can spin them and steer the
    front ones. Keep these names if you change a car.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is
up. Sizes are real meters; props/ and the driving cars scale them 1.3x like
the houses ("storybook big").
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

from . import model
from .kit import GLOW, PALETTE, Part, at

G = "cars"


def _srgb(r, g, b, rough=0.45, metal=0.0):
    """Colors here are written as sRGB (like a color picker) and stored linear."""
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (round(lin(r), 4), round(lin(g), 4), round(lin(b), 4), rough, metal)


PALETTE.update({
    # Paint (glossy)
    "CarWhite": _srgb(0.93, 0.93, 0.91, 0.35),
    "CarRed": _srgb(0.78, 0.12, 0.10, 0.35),
    "CarBlack": _srgb(0.10, 0.10, 0.11, 0.30),
    "WagonPaint": _srgb(0.55, 0.68, 0.72, 0.40),
    "VanBlue": _srgb(0.22, 0.42, 0.70, 0.35),
    "HatchYellow": _srgb(0.98, 0.78, 0.18, 0.35),
    "SuvGreen": _srgb(0.24, 0.40, 0.30, 0.35),
    # Shared parts
    "CarGlass": _srgb(0.20, 0.27, 0.32, 0.10, 0.0),
    "CarTrim": _srgb(0.14, 0.14, 0.15, 0.70),
    "CarChrome": _srgb(0.80, 0.81, 0.83, 0.20, 0.9),
    "CarGrille": _srgb(0.07, 0.07, 0.08, 0.60),
    "CarArch": _srgb(0.04, 0.04, 0.045, 0.90),
    "CarHeadlight": _srgb(1.00, 0.97, 0.86, 0.20),
    "CarTaillight": _srgb(0.85, 0.06, 0.05, 0.30),
    "CarBlinker": _srgb(0.98, 0.55, 0.08, 0.30),
    "CarPlate": _srgb(0.95, 0.95, 0.90, 0.60),
    "TireRubber": _srgb(0.09, 0.09, 0.10, 0.90),
    "Hubcap": _srgb(0.70, 0.71, 0.73, 0.30, 0.8),
    "HubDark": _srgb(0.25, 0.25, 0.27, 0.50, 0.5),
    "WoodPaneling": _srgb(0.55, 0.33, 0.17, 0.60),
    "BedLiner": _srgb(0.12, 0.12, 0.13, 0.95),
    "RoofRack": _srgb(0.18, 0.18, 0.19, 0.50, 0.5),
})
# Lights glow a little so they read at dusk; the driving cars also turn on
# real lights at night.
GLOW.update({"CarHeadlight": 1.5, "CarTaillight": 1.2})


# --- Lofted shapes -------------------------------------------------------------

def _ring_body(w, zb, zt, r):
    """One slice of the lower body: a rounded rectangle, right side first."""
    r = min(r, (zt - zb) * 0.45, w * 0.45)
    k = r * 0.3  # a little extra cut so the corner reads as round
    return [(w - r, zb), (w - k, zb + k), (w, zb + r),
            (w, zt - r), (w - k, zt - k), (w - r, zt),
            (-(w - r), zt), (-(w - k), zt - k), (-w, zt - r),
            (-w, zb + r), (-(w - k), zb + k), (-(w - r), zb)]


def _ring_cabin(wb, wt, zb, zt, c):
    """One slice of the cabin: side window, corner (pillar/rail), top."""
    c = min(c, max(0.005, (zt - zb) * 0.5))
    return [(wb, zb), (wt, zt - c), (wt - c, zt), (-(wt - c), zt), (-wt, zt - c), (-wb, zb)]


def _loft(part, rings_at, paint):
    """Join slices [(y, [(x, z), ...]), ...] into a closed mesh.

    paint(segment, ring_edge, normal) -> material name for each face.
    """
    tmp = bmesh.new()
    rings = []
    for y, ring in rings_at:
        rings.append([tmp.verts.new((x, y, z)) for x, z in ring])
    k = len(rings[0])
    faces = []
    for j in range(len(rings) - 1):
        a, b = rings[j], rings[j + 1]
        for i in range(k):
            i2 = (i + 1) % k
            f = tmp.faces.new((a[i], a[i2], b[i2], b[i]))
            faces.append((f, j, i))
    caps = [tmp.faces.new(list(reversed(rings[0]))), tmp.faces.new(rings[-1])]
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    # Pick each face's color while the shape is still closed (so the normals
    # point out), then copy it into the part in one piece and paint it.
    mats = {}
    for f, j, i in faces:
        f.normal_update()
        mats[id(f)] = paint(j, i, f.normal)
    for f in caps:
        f.normal_update()
        mats[id(f)] = paint(-1, -1, f.normal)
    tmp.faces.index_update()
    order = [mats[id(f)] for f in tmp.faces]
    mesh = bpy.data.meshes.new("tmp_loft")
    tmp.to_mesh(mesh)
    tmp.free()
    n = len(part.bm.faces)
    part.bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    new_faces = part._faces_since(n)
    for f, mat in zip(new_faces, order):
        part._add([f], mat)


def _body(part, paint, slices, radius=0.12):
    """Lower body from slices [(y, half_width, z_bottom, z_top), ...] front to back."""
    _loft(part, [(y, _ring_body(w, zb, zt, radius)) for y, w, zb, zt in slices],
          lambda j, i, n: paint)


def _cabin(part, paint, slices, pillars=(), corner=0.07):
    """Cabin from slices [(y, w_bottom, w_top, z_bottom, z_top), ...].

    Segment j joins slice j and j+1. Sides are glass except in the segments
    listed in pillars; the top is glass where it slopes (windshield, back
    window) and paint where it is flat (roof); the corners are always paint.
    """
    def pick(j, i, n):
        if j < 0:
            return "CarGlass" if abs(n.y) > 0.6 else paint
        if i in (1, 3):  # corners: A/C pillars, roof rails
            return paint
        if i == 2:  # top
            return paint if n.z > 0.92 else "CarGlass"
        if i == 5:  # bottom, hidden inside the body
            return paint
        return paint if j in pillars else "CarGlass"
    _loft(part, [(y, _ring_cabin(wb, wt, zb, zt, corner)) for y, wb, wt, zb, zt in slices], pick)


def _wheel(m, name, x, y, r, width):
    """A wheel part turning on its axle (tire, rim, hubcap and lug nuts)."""
    w = m.part(name, (x, y, r))
    side = 1.0 if x > 0 else -1.0
    turn = Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    w.cylinder((0, 0, -width / 2), r, width, "TireRubber", segments=14, xf=turn)
    # Rim and hubcap on the outside face.
    out = Matrix.Translation((x + side * width / 2, y, r)) @ Matrix.Rotation(math.radians(90 * side), 4, "Y")
    w.cylinder((0, 0, -0.01), r * 0.62, 0.025, "Hubcap", segments=12, xf=out)
    w.cylinder((0, 0, 0.0), r * 0.22, 0.04, "HubDark", segments=8, xf=out)
    for k in range(5):  # lug nuts, so you can see the wheel turning
        a = 2 * math.pi * k / 5
        w.cylinder((math.cos(a) * r * 0.4, math.sin(a) * r * 0.4, 0.0), r * 0.06, 0.035,
                   "HubDark", segments=6, xf=out)
    return w


def _wheels(m, track, front_y, back_y, r, width=0.24):
    for name, y in (("WheelF", front_y), ("WheelB", back_y)):
        _wheel(m, name + "L", track, y, r, width)  # +X is the car's left (it faces -Y)
        _wheel(m, name + "R", -track, y, r, width)


def _half_disc(r_out, r_in=0.0, segs=10):
    """A half ring (or half disc) outline [(y, z), ...] over an axle at (0, 0)."""
    out = [(r_out * math.cos(math.pi * k / segs), r_out * math.sin(math.pi * k / segs)) for k in range(segs + 1)]
    if r_in <= 0.0:
        return out
    inner = [(r_in * math.cos(math.pi * k / segs), r_in * math.sin(math.pi * k / segs)) for k in range(segs, -1, -1)]
    return out + inner


def _arch(p, mat, x0, x1, y, z, r_out, r_in=0.0):
    """Half-round piece standing on the side of the car over a wheel."""
    m = Matrix(((0, 0, 1, x0), (1, 0, 0, y), (0, 1, 0, z), (0, 0, 0, 1)))
    if r_in <= 0.0:
        p.prism(_half_disc(r_out), x1 - x0, mat, m)
    else:  # a ring: build it from quads so the concave outline stays clean
        segs = 10
        for k in range(segs):
            a0, a1 = math.pi * k / segs, math.pi * (k + 1) / segs
            quad = [(r_in * math.cos(a0), r_in * math.sin(a0)), (r_out * math.cos(a0), r_out * math.sin(a0)),
                    (r_out * math.cos(a1), r_out * math.sin(a1)), (r_in * math.cos(a1), r_in * math.sin(a1))]
            p.prism(quad, x1 - x0, mat, m)


def _arches(p, w, ys, r, zb=0.0):
    """Dark wheel wells on both sides, so the wheels sit in the body."""
    for y in ys:
        for side in (-1.0, 1.0):
            x0 = side * (w + 0.004)
            x1 = side * (w - 0.06)
            _arch(p, "CarArch", min(x0, x1), max(x0, x1), y, max(r * 0.9, zb), r * 1.2)


def _lights_front(p, y, w, z, h=0.12, wide=0.24, round_=False):
    for side in (-1.0, 1.0):
        cx = side * (w - wide / 2 - 0.08)
        if round_:
            turn = Matrix.Translation((cx, y, z)) @ Matrix.Rotation(math.radians(90), 4, "X")
            p.cylinder((0, 0, -0.03), h * 0.6, 0.06, "CarHeadlight", segments=10, xf=turn)
            p.cylinder((0, 0, -0.035), h * 0.72, 0.05, "CarChrome", segments=10, xf=turn)
        else:
            p.rounded_box((cx - wide / 2, y - 0.04, z - h / 2), (cx + wide / 2, y + 0.06, z + h / 2),
                          "CarHeadlight", bevel=0.025)
        p.box((side * (w - 0.06) - 0.04, y + 0.02, z - h / 2 - 0.06),
              (side * (w - 0.06) + 0.04, y + 0.12, z - h / 2 - 0.02), "CarBlinker")


def _lights_back(p, y, w, z, h=0.14, wide=0.26):
    for side in (-1.0, 1.0):
        cx = side * (w - wide / 2 - 0.07)
        p.rounded_box((cx - wide / 2, y - 0.06, z - h / 2), (cx + wide / 2, y + 0.04, z + h / 2),
                      "CarTaillight", bevel=0.025)


def _bumper(p, y, w, z, mat="CarTrim", depth=0.14, h=0.16):
    p.rounded_box((-w, y - depth / 2, z - h / 2), (w, y + depth / 2, z + h / 2), mat, bevel=0.05)


def _plate(p, y, z, front):
    d = -0.012 if front else 0.012
    p.box((-0.22, y + d - 0.01, z - 0.07), (0.22, y + d + 0.01, z + 0.07), "CarPlate")


def _grille(p, y, w, z, h):
    p.rounded_box((-w, y - 0.02, z - h / 2), (w, y + 0.06, z + h / 2), "CarGrille", bevel=0.02)


def _mirrors(p, paint, y, w, z):
    for side in (-1.0, 1.0):
        p.rounded_box((side * w - 0.06, y - 0.06, z - 0.06), (side * w + 0.06, y + 0.08, z + 0.06),
                      paint, bevel=0.025)
        p.box((side * (w + 0.06) - 0.012, y - 0.05, z - 0.05),
              (side * (w + 0.06) + 0.012, y + 0.06, z + 0.05), "CarGlass")


def _handles(p, ys, w, z):
    for y in ys:
        for side in (-1.0, 1.0):
            p.box((side * w - 0.015, y - 0.08, z - 0.02), (side * w + 0.015, y + 0.08, z + 0.02), "CarTrim")


def _seams(p, ys, w, zb, zt):
    """Thin dark lines on the sides where doors meet."""
    for y in ys:
        for side in (-1.0, 1.0):
            p.box((side * w - 0.006, y - 0.008, zb), (side * w + 0.006, y + 0.008, zt), "CarArch")


# --- The cars --------------------------------------------------------------------

@model("car_sedan_white", G, "Rounded white sedan, 4.7 m long. Parts: WheelFL/FR/BL/BR (origin on the axle).")
def car_sedan_white(m):
    p, c = m.root, "CarWhite"
    W, R = 0.95, 0.33
    _body(p, c, [(-2.35, 0.84, 0.34, 0.62), (-2.26, 0.91, 0.27, 0.72), (-1.9, 0.95, 0.25, 0.79),
                 (-1.1, 0.96, 0.25, 0.85), (-0.7, 0.96, 0.25, 0.89), (1.3, 0.96, 0.25, 0.91),
                 (1.85, 0.95, 0.25, 0.91), (2.2, 0.92, 0.27, 0.86), (2.33, 0.86, 0.33, 0.74)], radius=0.13)
    _cabin(p, c, [(-0.78, 0.9, 0.86, 0.85, 0.89), (-0.05, 0.86, 0.71, 0.85, 1.36), (0.33, 0.86, 0.70, 0.85, 1.38),
                  (0.43, 0.86, 0.70, 0.85, 1.38), (0.85, 0.86, 0.70, 0.85, 1.35), (1.58, 0.9, 0.84, 0.85, 0.92)],
           pillars=(2,))
    _arches(p, 0.96, (-1.45, 1.45), R)
    _wheels(m, 0.80, -1.45, 1.45, R)
    _bumper(p, -2.33, 0.86, 0.38)
    _bumper(p, 2.32, 0.86, 0.40)
    _grille(p, -2.33, 0.36, 0.55, 0.1)
    _lights_front(p, -2.3, 0.86, 0.6)
    _lights_back(p, 2.3, 0.86, 0.74)
    _plate(p, -2.40, 0.38, True)
    _plate(p, 2.39, 0.40, False)
    _mirrors(p, c, -0.62, 0.98, 0.95)
    _handles(p, (-0.25, 0.7), 0.965, 0.78)
    _seams(p, (-0.72, 0.38, 1.3), 0.962, 0.32, 0.86)
    return m


@model("station_wagon", G, "Light blue station wagon with wood panels on the sides, 4.9 m long. Parts: WheelFL/FR/BL/BR.")
def station_wagon(m):
    p, c = m.root, "WagonPaint"
    R = 0.34
    _body(p, c, [(-2.45, 0.86, 0.36, 0.66), (-2.35, 0.94, 0.28, 0.76), (-1.9, 0.98, 0.26, 0.82),
                 (-0.9, 0.99, 0.26, 0.88), (2.2, 0.99, 0.26, 0.92), (2.4, 0.95, 0.30, 0.90),
                 (2.45, 0.9, 0.36, 0.84)], radius=0.11)
    _cabin(p, c, [(-0.95, 0.93, 0.89, 0.87, 0.91), (-0.25, 0.9, 0.76, 0.87, 1.40), (0.4, 0.9, 0.76, 0.87, 1.42),
                  (0.5, 0.9, 0.76, 0.87, 1.42), (1.3, 0.9, 0.76, 0.87, 1.42), (1.42, 0.9, 0.76, 0.87, 1.42),
                  (2.25, 0.92, 0.80, 0.87, 1.36), (2.38, 0.93, 0.86, 0.87, 0.95)],
           pillars=(2, 4), corner=0.06)
    # Wood panels along the sides with a light frame.
    for side in (-1.0, 1.0):
        x0 = side * 0.995
        p.box((min(x0, x0 + side * 0.02), -1.1, 0.42), (max(x0, x0 + side * 0.02), 2.2, 0.78), "WoodPaneling")
        p.box((min(x0, x0 + side * 0.03), -1.1, 0.77), (max(x0, x0 + side * 0.03), 2.2, 0.80), "CarChrome")
        p.box((min(x0, x0 + side * 0.03), -1.1, 0.40), (max(x0, x0 + side * 0.03), 2.2, 0.43), "CarChrome")
    # Roof rack rails.
    for side in (-1.0, 1.0):
        p.box((side * 0.62 - 0.025, -0.1, 1.42), (side * 0.62 + 0.025, 2.1, 1.47), "RoofRack")
    _arches(p, 0.99, (-1.5, 1.55), R)
    _wheels(m, 0.82, -1.5, 1.55, R)
    _bumper(p, -2.45, 0.9, 0.40, "CarChrome")
    _bumper(p, 2.45, 0.9, 0.42, "CarChrome")
    _grille(p, -2.44, 0.45, 0.6, 0.12)
    _lights_front(p, -2.42, 0.86, 0.62, h=0.16, round_=True)
    _lights_back(p, 2.42, 0.9, 0.72, h=0.24, wide=0.14)
    _plate(p, -2.53, 0.40, True)
    _plate(p, 2.53, 0.42, False)
    _mirrors(p, c, -0.82, 1.0, 0.98)
    _handles(p, (-0.45, 0.6), 1.02, 0.82)
    return m


def _pickup(m, paint):
    p = m.root
    R = 0.40
    # Hood and cab (the bed is built separately behind the cab).
    _body(p, paint, [(-2.88, 0.96, 0.44, 0.82), (-2.78, 1.04, 0.36, 0.96), (-2.3, 1.08, 0.34, 1.04),
                     (-1.2, 1.09, 0.34, 1.10), (0.55, 1.09, 0.34, 1.12), (0.62, 1.09, 0.34, 1.12)], radius=0.13)
    _cabin(p, paint, [(-1.2, 1.04, 0.98, 1.08, 1.12), (-0.55, 1.0, 0.86, 1.08, 1.84), (-0.1, 1.0, 0.86, 1.08, 1.88),
                      (0.0, 1.0, 0.86, 1.08, 1.88), (0.42, 1.0, 0.86, 1.08, 1.86), (0.58, 1.02, 0.9, 1.08, 1.82)],
           pillars=(2, 4), corner=0.08)
    # The bed: floor, two sides, front wall and tailgate.
    y0, y1 = 0.66, 2.86
    p.rounded_box((-1.09, y0, 0.34), (1.09, y1, 0.62), paint, bevel=0.06)
    p.box((-0.97, y0 + 0.04, 0.6), (0.97, y1 - 0.12, 0.64), "BedLiner")
    for side in (-1.0, 1.0):
        p.rounded_box((side * 1.09 - (0.12 if side > 0 else 0), y0, 0.6),
                      (side * 1.09 + (0.0 if side > 0 else 0.12), y1, 1.12), paint, bevel=0.035)
    p.rounded_box((-1.09, y0, 0.6), (1.09, y0 + 0.1, 1.12), paint, bevel=0.03)
    p.rounded_box((-1.09, y1 - 0.12, 0.6), (1.09, y1, 1.1), paint, bevel=0.035)
    p.box((-0.3, y1 - 0.005, 0.95), (0.3, y1 + 0.01, 1.0), "CarTrim")  # tailgate handle
    _arches(p, 1.09, (-1.85, 1.85), R)
    _wheels(m, 0.9, -1.85, 1.85, R, width=0.3)
    _bumper(p, -2.86, 1.0, 0.5, "CarChrome", h=0.2)
    _bumper(p, 2.88, 1.0, 0.48, "CarChrome", h=0.18)
    _grille(p, -2.84, 0.56, 0.7, 0.24)
    p.box((-0.5, -2.88, 0.62), (0.5, -2.86, 0.66), "CarChrome")
    _lights_front(p, -2.82, 0.96, 0.75, h=0.16, wide=0.26)
    _lights_back(p, 2.86, 1.06, 0.98, h=0.3, wide=0.12)
    _plate(p, -2.97, 0.50, True)
    _plate(p, 2.97, 0.48, False)
    _mirrors(p, paint, -1.05, 1.14, 1.32)
    _handles(p, (-0.05,), 1.095, 1.02)
    return m


@model("car_pickup_red", G, "Rounded red pickup truck with an open bed, 5.8 m long. Parts: WheelFL/FR/BL/BR.")
def car_pickup_red(m):
    return _pickup(m, "CarRed")


@model("car_pickup_black", G, "Rounded black pickup truck with an open bed, 5.8 m long. Parts: WheelFL/FR/BL/BR.")
def car_pickup_black(m):
    return _pickup(m, "CarBlack")


@model("car_minivan_blue", G, "Blue family minivan with a sliding door, 5.0 m long. Parts: WheelFL/FR/BL/BR.")
def car_minivan_blue(m):
    p, c = m.root, "VanBlue"
    R = 0.35
    _body(p, c, [(-2.5, 0.88, 0.36, 0.66), (-2.4, 0.95, 0.28, 0.80), (-2.0, 0.99, 0.27, 0.90),
                 (-1.45, 1.0, 0.27, 0.98), (2.3, 1.0, 0.27, 1.0), (2.45, 0.96, 0.30, 0.96),
                 (2.5, 0.92, 0.36, 0.88)], radius=0.12)
    _cabin(p, c, [(-1.5, 0.96, 0.92, 0.95, 0.99), (-0.55, 0.94, 0.80, 0.95, 1.74), (-0.3, 0.94, 0.80, 0.95, 1.78),
                  (-0.18, 0.94, 0.80, 0.95, 1.79), (1.0, 0.94, 0.80, 0.95, 1.79), (1.1, 0.94, 0.80, 0.95, 1.79),
                  (2.3, 0.95, 0.82, 0.95, 1.72), (2.46, 0.96, 0.9, 0.95, 1.05)],
           pillars=(2, 4), corner=0.12)
    _arches(p, 1.0, (-1.6, 1.65), R)
    _wheels(m, 0.84, -1.6, 1.65, R)
    _bumper(p, -2.48, 0.92, 0.42, h=0.2)
    _bumper(p, 2.48, 0.92, 0.42, h=0.2)
    _grille(p, -2.47, 0.42, 0.62, 0.1)
    _lights_front(p, -2.42, 0.9, 0.76, h=0.13, wide=0.3)
    _lights_back(p, 2.46, 0.94, 1.12, h=0.4, wide=0.12)
    _plate(p, -2.56, 0.42, True)
    _plate(p, 2.56, 0.42, False)
    _mirrors(p, c, -1.35, 1.02, 1.08)
    # The sliding door's track and seams.
    for side in (-1.0, 1.0):
        p.box((side * 1.0 - 0.01, 0.0, 1.3), (side * 1.0 + 0.01, 1.4, 1.32), "CarTrim")
    _seams(p, (-1.4, -0.18, 1.1), 1.002, 0.34, 0.97)
    _handles(p, (-0.4, 0.15), 1.005, 0.86)
    return m


@model("car_hatchback_yellow", G, "Small round yellow hatchback, 3.9 m long. Parts: WheelFL/FR/BL/BR.")
def car_hatchback_yellow(m):
    p, c = m.root, "HatchYellow"
    R = 0.31
    _body(p, c, [(-1.95, 0.8, 0.32, 0.6), (-1.86, 0.87, 0.26, 0.72), (-1.5, 0.9, 0.24, 0.8),
                 (-0.8, 0.91, 0.24, 0.88), (1.6, 0.91, 0.24, 0.9), (1.85, 0.88, 0.27, 0.88),
                 (1.95, 0.83, 0.34, 0.82)], radius=0.14)
    _cabin(p, c, [(-0.85, 0.86, 0.82, 0.85, 0.89), (-0.1, 0.83, 0.68, 0.85, 1.42), (0.3, 0.83, 0.67, 0.85, 1.46),
                  (0.4, 0.83, 0.67, 0.85, 1.46), (1.3, 0.84, 0.70, 0.85, 1.40), (1.88, 0.86, 0.78, 0.85, 0.98)],
           pillars=(2,), corner=0.12)
    _arches(p, 0.91, (-1.22, 1.22), R)
    _wheels(m, 0.76, -1.22, 1.22, R, width=0.22)
    _bumper(p, -1.94, 0.82, 0.36, h=0.18)
    _bumper(p, 1.94, 0.82, 0.38, h=0.18)
    _grille(p, -1.93, 0.28, 0.52, 0.08)
    _lights_front(p, -1.9, 0.8, 0.66, h=0.16, round_=True)
    _lights_back(p, 1.92, 0.84, 0.82, h=0.2, wide=0.16)
    _plate(p, -2.02, 0.36, True)
    _plate(p, 2.01, 0.38, False)
    _mirrors(p, c, -0.68, 0.93, 0.96)
    _seams(p, (-0.82, 0.6), 0.912, 0.3, 0.86)
    _handles(p, (0.4,), 0.915, 0.78)
    return m


@model("car_suv_green", G, "Green SUV with a roof rack and a spare tire on the back, 4.8 m long. Parts: WheelFL/FR/BL/BR.")
def car_suv_green(m):
    p, c = m.root, "SuvGreen"
    R = 0.40
    _body(p, c, [(-2.4, 0.92, 0.44, 0.8), (-2.3, 1.0, 0.36, 0.94), (-1.9, 1.03, 0.34, 1.0),
                 (-1.1, 1.04, 0.34, 1.06), (2.25, 1.04, 0.34, 1.08), (2.38, 1.0, 0.38, 1.04),
                 (2.42, 0.96, 0.44, 0.98)], radius=0.1)
    _cabin(p, c, [(-1.15, 0.99, 0.95, 1.03, 1.07), (-0.45, 0.97, 0.86, 1.03, 1.78), (0.25, 0.97, 0.86, 1.03, 1.8),
                  (0.35, 0.97, 0.86, 1.03, 1.8), (1.25, 0.97, 0.86, 1.03, 1.8), (1.35, 0.97, 0.86, 1.03, 1.8),
                  (2.25, 0.98, 0.88, 1.03, 1.76), (2.36, 0.99, 0.92, 1.03, 1.12)],
           pillars=(2, 4), corner=0.07)
    # Roof rack: two rails and three bars.
    for side in (-1.0, 1.0):
        p.box((side * 0.72 - 0.03, -0.3, 1.8), (side * 0.72 + 0.03, 2.1, 1.88), "RoofRack")
    for y in (0.0, 0.9, 1.8):
        p.box((-0.75, y - 0.03, 1.86), (0.75, y + 0.03, 1.9), "RoofRack")
    # Spare tire on the back door.
    spare = Matrix.Translation((0.0, 2.44, 1.05)) @ Matrix.Rotation(math.radians(90), 4, "X")
    p.cylinder((0, 0, -0.12), 0.36, 0.24, "TireRubber", segments=14, xf=spare)
    p.cylinder((0, 0, -0.13), 0.24, 0.02, c, segments=12, xf=spare)
    # Chunky black fender flares.
    for y in (-1.5, 1.5):
        for side in (-1.0, 1.0):
            x0, x1 = side * 0.98, side * 1.1
            _arch(p, "CarTrim", min(x0, x1), max(x0, x1), y, R * 0.9, R * 1.42, R * 1.2)
    _arches(p, 1.06, (-1.5, 1.5), R)
    _wheels(m, 0.88, -1.5, 1.5, R, width=0.3)
    _bumper(p, -2.4, 1.0, 0.5, h=0.22, depth=0.18)
    _bumper(p, 2.42, 1.0, 0.5, h=0.22, depth=0.16)
    _grille(p, -2.39, 0.5, 0.82, 0.2)
    _lights_front(p, -2.36, 0.94, 0.86, h=0.18, round_=True)
    _lights_back(p, 2.41, 1.0, 1.25, h=0.34, wide=0.12)
    _plate(p, -2.5, 0.5, True)
    _plate(p, 2.51, 0.62, False)
    _mirrors(p, c, -1.0, 1.08, 1.18)
    _seams(p, (-1.1, 0.3, 1.3), 1.042, 0.42, 1.06)
    _handles(p, (-0.2, 0.95), 1.045, 0.98)
    return m
