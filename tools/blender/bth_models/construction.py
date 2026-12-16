"""Construction site: the new part of the neighborhood that is still being built.

Houses in four stages (just the foundation, wood stud walls, walls and roof
trusses, and wrapped with the windows in), dirt and gravel piles you can
jump, a big concrete pipe you can ride through, lumber, cones, barricades,
a porta-potty, a dumpster, the site office and the machines (excavator,
bulldozer, dump truck, cement mixer).

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is
up. Sizes are real meters. The prop scenes make the houses, machines and
the office 1.3x bigger, like the other houses and cars ("storybook big").

Models you can ride on or bump into have a "Collision" part (see
kit.Model.collider): the house slabs have little ramps at the doors and the
garage, so you can ride inside the house frames.
"""

import math

from mathutils import Matrix

from . import model
from .kit import PALETTE, at

G = "construction"


def _srgb(r, g, b, rough=0.85, metal=0.0):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (round(lin(r), 4), round(lin(g), 4), round(lin(b), 4), rough, metal)


PALETTE.update({
    "Lumber": _srgb(0.86, 0.72, 0.50, 0.85),       # fresh pine studs
    "LumberEnd": _srgb(0.74, 0.58, 0.36, 0.88),
    "OSB": _srgb(0.78, 0.62, 0.40, 0.92),          # chip board sheathing
    "HouseWrap": _srgb(0.93, 0.94, 0.95, 0.65),
    "WrapTape": _srgb(0.30, 0.55, 0.80, 0.55),
    "FeltPaper": _srgb(0.20, 0.20, 0.21, 0.95),
    "NewShingle": _srgb(0.33, 0.31, 0.32, 0.92),
    "SlabConcrete": _srgb(0.60, 0.59, 0.56, 0.92),
    "PipeWhite": _srgb(0.93, 0.93, 0.91, 0.55),
    "PipeBlack": _srgb(0.12, 0.12, 0.13, 0.70),
    "Rebar": _srgb(0.42, 0.26, 0.17, 0.80, 0.3),
    "SiteDirt": _srgb(0.55, 0.40, 0.26, 0.97),     # same as the bare ground on the site
    "SiteDirtDark": _srgb(0.42, 0.30, 0.19, 0.97),
    "Gravel": _srgb(0.50, 0.49, 0.46, 0.97),
    "GravelDark": _srgb(0.36, 0.35, 0.33, 0.97),
    "ConeOrange": _srgb(1.00, 0.42, 0.05, 0.55),
    "ReflectWhite": _srgb(0.97, 0.97, 0.95, 0.35),
    "SafetyOrange": _srgb(0.98, 0.45, 0.08, 0.75),
    "MachineYellow": _srgb(0.98, 0.72, 0.06, 0.45, 0.1),
    "MachineDark": _srgb(0.13, 0.13, 0.14, 0.55, 0.3),
    "SteelGrey": _srgb(0.55, 0.56, 0.58, 0.45, 0.6),
    "TireRubber": _srgb(0.07, 0.07, 0.08, 0.90),
    "CabGlass": _srgb(0.40, 0.58, 0.66, 0.15),
    "TruckRed": _srgb(0.78, 0.13, 0.10, 0.45, 0.1),
    "TruckWhite": _srgb(0.93, 0.93, 0.92, 0.45, 0.1),
    "DrumOrange": _srgb(0.96, 0.50, 0.10, 0.55, 0.1),
    "DumpsterBlue": _srgb(0.12, 0.30, 0.62, 0.70, 0.2),
    "PottyGreen": _srgb(0.20, 0.55, 0.30, 0.60),
    "PottyWhite": _srgb(0.92, 0.92, 0.90, 0.60),
    "TrailerSiding": _srgb(0.88, 0.88, 0.84, 0.70),
    "SignGreen": _srgb(0.16, 0.38, 0.24, 0.65),
    "SignCream": _srgb(0.96, 0.92, 0.80, 0.70),
    "FlagPink": _srgb(1.00, 0.30, 0.65, 0.70),
    "StringYellow": _srgb(0.98, 0.85, 0.20, 0.70),
    "ToolRed": _srgb(0.85, 0.15, 0.12, 0.50),
    "BlockGrey": _srgb(0.62, 0.62, 0.60, 0.92),
    "Tarp": _srgb(0.20, 0.42, 0.78, 0.70),
})
for _thin in ("HouseWrap", "FlagPink", "Tarp", "StringYellow"):
    from .kit import DOUBLE_SIDED
    DOUBLE_SIDED.add(_thin)


# --- Helpers ------------------------------------------------------------------------------------

def _beam(p, a, b, size, mat):
    """A board from point a to point b (3D), size = (width, thickness)."""
    ax, ay, az = a
    bx, by, bz = b
    dx, dy, dz = bx - ax, by - ay, bz - az
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 1e-4:
        return
    yaw = math.degrees(math.atan2(dy, dx))
    pitch = math.degrees(math.atan2(dz, math.sqrt(dx * dx + dy * dy)))
    xf = at((ax + bx) / 2, (ay + by) / 2, (az + bz) / 2, ry=-pitch, rz=yaw)
    p.block((length, size[0], size[1]), mat, xf)


def _ramp(part, x0, x1, y0, y1, h, mat):
    """A wedge rising from height 0 at y0 to height h at y1 (along Y)."""
    part.profile_x([(y0, 0), (y1, 0), (y1, h)] if y1 > y0 else [(y1, 0), (y0, 0), (y1, h)], x0, x1, mat)


def _ramp_x(part, y0, y1, x0, x1, h, mat):
    """A wedge rising from height 0 at x0 to height h at x1 (along X)."""
    part.profile_y([(x0, 0), (x1, 0), (x1, h)] if x1 > x0 else [(x1, 0), (x0, 0), (x1, h)], y0, y1, mat)


# --- The house frames -------------------------------------------------------------------------
#
# One plan, four stages. Main house: 10 x 8.5 m, two floors. Garage on its
# right (+X), one floor, a little set back. The front faces -Y.

SLAB = 0.25          # slab top above the ground
STORY1 = 2.7
FLOOR = 0.3          # floor deck between the stories
STORY2 = 2.5
MX0, MX1 = -8.0, 2.0
MY0, MY1 = -4.25, 4.25
GX0, GX1 = 2.0, 8.0
GY0, GY1 = -3.75, 3.25
STUD = (0.09, 0.045)

# Walls: (start (x, y), end (x, y), floor, openings [(u0, u1, v0, v1)]) with u
# along the wall from start and v up from the floor. v0 == 0 is a door.
WALLS1 = [
    ((MX0, MY0), (MX1, MY0), [(0.8, 2.2, 0.9, 2.2), (4.0, 5.0, 0.0, 2.1), (6.6, 8.4, 0.9, 2.2)]),
    ((MX1, MY1), (MX0, MY1), [(1.0, 2.6, 0.9, 2.2), (4.0, 5.8, 0.0, 2.1), (7.4, 8.8, 0.9, 2.2)]),
    ((MX0, MY1), (MX0, MY0), [(1.8, 3.0, 0.9, 2.2), (5.4, 6.6, 0.9, 2.2)]),
    ((MX1, MY0), (MX1, MY1), [(3.5, 4.4, 0.0, 2.1)]),
]
WALLS2 = [
    ((MX0, MY0), (MX1, MY0), [(0.8, 2.0, 0.8, 2.1), (3.8, 5.4, 0.8, 2.1), (7.2, 8.4, 0.8, 2.1)]),
    ((MX1, MY1), (MX0, MY1), [(1.5, 2.7, 0.8, 2.1), (6.0, 7.2, 0.8, 2.1)]),
    ((MX0, MY1), (MX0, MY0), [(3.6, 4.8, 0.8, 2.1)]),
    ((MX1, MY0), (MX1, MY1), [(2.0, 3.2, 0.8, 2.1), (5.6, 6.8, 0.8, 2.1)]),
]
GARAGE = [
    ((GX1, GY0), (GX1, GY1), [(3.0, 4.2, 1.0, 2.0)]),
    ((GX1, GY1), (GX0, GY1), [(2.0, 2.9, 0.0, 2.1)]),
    ((GX0, GY0), (GX1, GY0), [(0.6, 5.4, 0.0, 2.3)]),
]
GARAGE_FLOOR = 0.1


def _wall_xf(start, end):
    """Unit along the wall, and the outward normal (walls run counter-clockwise seen from above)."""
    (x0, y0), (x1, y1) = start, end
    L = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / L, (y1 - y0) / L
    return L, (ux, uy), (uy, -ux)


def _pt(start, u_dir, u, z, off=0.0, normal=(0, 0)):
    return (start[0] + u_dir[0] * u + normal[0] * off, start[1] + u_dir[1] * u + normal[1] * off, z)


def _stud_wall(p, start, end, z0, h, holes):
    L, ud, n = _wall_xf(start, end)
    # Plates: one at the bottom, two at the top.
    _beam(p, _pt(start, ud, 0, z0 + 0.022), _pt(start, ud, L, z0 + 0.022), (0.09, 0.045), "Lumber")
    for k in (1, 2):
        _beam(p, _pt(start, ud, 0, z0 + h - 0.022 * (2 * k - 1)), _pt(start, ud, L, z0 + h - 0.022 * (2 * k - 1)),
              (0.09, 0.045), "Lumber")

    def stud(u, za, zb, mat="Lumber"):
        _beam(p, _pt(start, ud, u, za), _pt(start, ud, u, zb), STUD, mat)

    def in_hole(u):
        for (a, b, _, _) in holes:
            if a - 0.02 < u < b + 0.02:
                return (a, b)
        return None

    u = 0.04
    while u < L - 0.02:
        if in_hole(u) is None:
            stud(u, z0 + 0.045, z0 + h - 0.09)
        u += 0.6
    stud(L - 0.04, z0 + 0.045, z0 + h - 0.09)
    for (a, b, v0, v1) in holes:
        # King and jack studs at both sides, a header on top, a sill under windows.
        for e in (a - 0.03, b + 0.03):
            stud(e, z0 + 0.045, z0 + h - 0.09)
        _beam(p, _pt(start, ud, a - 0.05, z0 + v1 + 0.1), _pt(start, ud, b + 0.05, z0 + v1 + 0.1), (0.09, 0.2), "LumberEnd")
        if v0 > 0.01:
            _beam(p, _pt(start, ud, a, z0 + v0 - 0.02), _pt(start, ud, b, z0 + v0 - 0.02), (0.09, 0.045), "Lumber")
            cu = a + 0.3
            while cu < b:
                stud(cu, z0 + 0.045, z0 + v0 - 0.045)
                cu += 0.6
        cu = a + 0.3
        while cu < b:
            stud(cu, z0 + v1 + 0.2, z0 + h - 0.09)
            cu += 0.6


def _panel_wall(p, start, end, z0, h, holes, mat, glass=True):
    """Wall covered in sheathing (house wrap or OSB), with the windows put in."""
    L, ud, n = _wall_xf(start, end)
    off = 0.06
    t = 0.025

    def panel(u0, u1, v0, v1, m=mat, o=off, th=t):
        if u1 - u0 < 0.01 or v1 - v0 < 0.01:
            return
        a = _pt(start, ud, u0, z0 + v0, o, n)
        b = _pt(start, ud, u1, z0 + v1, o, n)
        mn = (min(a[0], b[0]) - (abs(n[0]) * th / 2), min(a[1], b[1]) - (abs(n[1]) * th / 2), a[2])
        mx = (max(a[0], b[0]) + (abs(n[0]) * th / 2), max(a[1], b[1]) + (abs(n[1]) * th / 2), b[2])
        p.box(mn, mx, m)

    cuts = sorted(holes)
    u = -0.07
    for (a, b, v0, v1) in cuts:
        panel(u, a, 0, h)
        panel(a, b, v1, h)
        if v0 > 0:
            panel(a, b, 0, v0)
        u = b
    panel(u, L + 0.07, 0, h)
    for (a, b, v0, v1) in cuts:
        # Blue tape around each opening, and the window (glass and a white frame).
        panel(a - 0.08, b + 0.08, v1, v1 + 0.08, "WrapTape", off + 0.015, 0.01)
        panel(a - 0.08, a, v0 if v0 > 0 else 0, v1, "WrapTape", off + 0.015, 0.01)
        panel(b, b + 0.08, v0 if v0 > 0 else 0, v1, "WrapTape", off + 0.015, 0.01)
        if v0 > 0 and glass:
            panel(a, b, v0, v1, "WhiteTrim", 0.0, 0.08)
            panel(a + 0.07, b - 0.07, v0 + 0.07, v1 - 0.07, "WindowGlass", -0.01, 0.08)
            panel(a + 0.05, b - 0.05, (v0 + v1) / 2 - 0.03, (v0 + v1) / 2 + 0.03, "WhiteTrim", 0.03, 0.03)


def _slab(m, p, col, with_ramps=True):
    """The concrete slab of the house and garage, with ramps into the doors."""
    p.box((MX0 - 0.1, MY0 - 0.1, 0.0), (MX1, MY1 + 0.1, SLAB), "SlabConcrete")
    p.box((GX0, GY0 - 0.1, 0.0), (GX1 + 0.1, GY1 + 0.1, GARAGE_FLOOR), "SlabConcrete")
    col.box((MX0 - 0.1, MY0 - 0.1, -0.2), (MX1, MY1 + 0.1, SLAB), "Collider")
    col.box((GX0, GY0 - 0.1, -0.2), (GX1 + 0.1, GY1 + 0.1, GARAGE_FLOOR), "Collider")
    if with_ramps:
        # Gravel ramps at the front door and the garage (kids ride in!).
        dx0, dx1 = MX0 + 3.6, MX0 + 5.4
        _ramp(p, dx0, dx1, MY0 - 1.4, MY0 - 0.1, SLAB, "Gravel")
        _ramp(col, dx0, dx1, MY0 - 1.45, MY0 - 0.1, SLAB, "Collider")
        _ramp(p, GX0 + 0.4, GX1 - 0.4, GY0 - 0.9, GY0 - 0.1, GARAGE_FLOOR, "Gravel")
        _ramp(col, GX0 + 0.4, GX1 - 0.4, GY0 - 0.95, GY0 - 0.1, GARAGE_FLOOR, "Collider")
        # Step up from the garage into the house is a little ramp too.
        _ramp_x(p, MY0 + 3.5, MY0 + 4.4, GX0 + 1.0, GX0, SLAB, "OSB")
        _ramp_x(col, MY0 + 3.5, MY0 + 4.4, GX0 + 1.05, GX0, SLAB, "Collider")


def _wall_colliders(col, walls, z0, h, door_only=True):
    """Solid walls for the bike, with gaps at the doors (windows count as wall)."""
    for start, end, holes in walls:
        L, ud, n = _wall_xf(start, end)
        gaps = sorted((a, b) for (a, b, v0, _) in holes if v0 < 0.01)
        u = 0.0
        for a, b in gaps + [(L, L)]:
            if a - u > 0.05:
                s = _pt(start, ud, u, z0)
                e = _pt(start, ud, a, z0)
                mn = (min(s[0], e[0]) - 0.06, min(s[1], e[1]) - 0.06, z0)
                mx = (max(s[0], e[0]) + 0.06, max(s[1], e[1]) + 0.06, z0 + h)
                col.box(mn, mx, "Collider")
            u = b


def _floor_deck(p, z, full=True):
    """The joists and floor between the stories (its edge shows from outside)."""
    p.box((MX0, MY0, z), (MX1, MY1, z + 0.24), "LumberEnd")
    if full:
        p.box((MX0, MY0, z + 0.24), (MX1, MY1, z + FLOOR), "OSB")
    else:
        # Only some of the floor sheets are down yet: you can see the joists.
        p.box((MX0, MY0, z + 0.24), (MX0 + 6.1, MY1, z + FLOOR), "OSB")


def _trusses(p, x0, x1, y0, y1, z, rise, step=0.6, only_to=None, overhang=0.4):
    """Gable roof trusses across Y, one every `step` from x0 to x1."""
    x = x0 + 0.03
    end = x1 if only_to is None else only_to
    half = (y1 - y0) / 2
    yc = (y0 + y1) / 2
    while x <= end + 1e-3:
        a = (x, y0 - overhang, z - overhang * rise / half)
        b = (x, yc, z + rise)
        c = (x, y1 + overhang, z - overhang * rise / half)
        _beam(p, a, b, (0.045, 0.14), "Lumber")
        _beam(p, b, c, (0.045, 0.14), "Lumber")
        _beam(p, (x, y0, z + 0.05), (x, y1, z + 0.05), (0.045, 0.1), "Lumber")
        _beam(p, (x, yc, z + 0.05), (x, yc, z + rise - 0.08), (0.045, 0.09), "LumberEnd")
        for s in (-1, 1):
            _beam(p, (x, yc + s * half * 0.5, z + 0.05), (x, yc, z + rise * 0.55), (0.045, 0.08), "Lumber")
        x += step
    # Ridge board and the 2x4s that hold the trusses straight.
    _beam(p, (x0, yc, z + rise + 0.02), (min(x1, end + 0.05), yc, z + rise + 0.02), (0.045, 0.2), "LumberEnd")
    for s in (-1, 1):
        _beam(p, (x0, yc + s * half * 0.55, z + rise * 0.45 + 0.1), (min(x1, end + 0.05), yc + s * half * 0.55, z + rise * 0.45 + 0.1),
              (0.09, 0.045), "Lumber")


def _roof_sheets(p, x0, x1, y0, y1, z, rise, mat_front, mat_back, overhang=0.4, shingled_to=0.0):
    """Roof planes on top of the trusses (sheathing, felt, some shingles)."""
    half = (y1 - y0) / 2
    yc = (y0 + y1) / 2
    slope = math.degrees(math.atan2(rise, half))
    length = math.hypot(half + overhang, rise + overhang * rise / half)
    for s, mat in ((-1, mat_front), (1, mat_back)):
        mid_y = yc + s * (half + overhang) / 2
        mid_z = z + rise - (rise + overhang * rise / half) / 2 + 0.12
        xf = at((x0 + x1) / 2, mid_y, mid_z, rx=-s * slope)
        p.block((x1 - x0 + 2 * overhang, length, 0.03), mat, xf)
        if shingled_to > 0.0 and s == -1:
            # Rows of shingles from the bottom edge up.
            rows = int(shingled_to / 0.35)
            for k in range(rows):
                d = -(length / 2) + 0.2 + k * 0.32
                xf2 = xf @ Matrix.Translation((0, d, 0.025))
                p.block((x1 - x0 + 2 * overhang, 0.36, 0.022), "NewShingle", xf2)
    # Gable ends get sheathing too.
    for x in (x0 - 0.02, x1 + 0.02):
        p.profile_x([(y0, z), (y1, z), (yc, z + rise)], x - 0.012, x + 0.012, mat_front if mat_front != "FeltPaper" else "OSB")


def _plumbing(p):
    """Pipes sticking up out of the slab, like before the walls go up."""
    for x, y, r, h, mat in ((-5.5, 1.5, 0.05, 0.6, "PipeWhite"), (-5.2, 1.6, 0.03, 0.5, "PipeWhite"),
                            (-2.0, 3.0, 0.05, 0.7, "PipeWhite"), (-1.6, 3.2, 0.02, 0.45, "PipeBlack"),
                            (-6.8, -2.0, 0.04, 0.55, "PipeWhite"), (0.6, -1.0, 0.03, 0.5, "PipeBlack")):
        p.cylinder((x, y, SLAB), r, h, mat, segments=8)
        p.cylinder((x, y, SLAB + h - 0.02), r * 1.35, 0.06, mat, segments=8)


def _anchor_bolts(p):
    for start, end, holes in WALLS1:
        L, ud, n = _wall_xf(start, end)
        u = 0.4
        while u < L:
            p.cylinder(_pt(start, ud, u, SLAB), 0.012, 0.09, "DarkMetal", segments=4)
            u += 1.6


def _house_frame(m, stage):
    p = m.root
    col = m.collider()
    _slab(m, p, col)
    if stage == 0:
        _plumbing(p)
        _anchor_bolts(p)
        # A few sill plates laid down already, and a stack of studs on the slab.
        _beam(p, (MX0 + 0.05, MY0 + 0.05, SLAB + 0.022), (MX0 + 6.0, MY0 + 0.05, SLAB + 0.022), (0.14, 0.045), "PostWood")
        _beam(p, (MX0 + 0.05, MY0 + 0.05, SLAB + 0.022), (MX0 + 0.05, MY1 - 0.05, SLAB + 0.022), (0.14, 0.045), "PostWood")
        for k in range(5):
            for j in range(6):
                _beam(p, (-3.2 + j * 0.1, -1.0, SLAB + 0.12 + k * 0.05), (-3.2 + j * 0.1, 1.6, SLAB + 0.12 + k * 0.05), (0.09, 0.045), "Lumber")
        for x in (-3.0, -2.8):
            p.box((x - 0.05, -1.1, SLAB), (x + 0.05, 1.7, SLAB + 0.1), "LumberEnd")
        # Chalk lines on the slab where the walls go.
        p.box((MX0 + 2.8, MY0 + 0.5, SLAB), (MX0 + 2.83, MY1 - 0.5, SLAB + 0.004), "SignWhite")
        p.box((MX0 + 0.5, 0.3, SLAB), (MX1 - 0.5, 0.33, SLAB + 0.004), "SignWhite")
        return m
    top1 = SLAB + STORY1
    walls2 = WALLS2 if stage >= 2 else [w for w in WALLS2 if w[0] in ((MX0, MY0), (MX0, MY1))]
    if stage <= 2:
        for start, end, holes in WALLS1:
            _stud_wall(p, start, end, SLAB, STORY1, holes)
        for start, end, holes in GARAGE:
            _stud_wall(p, start, end, GARAGE_FLOOR, STORY1 + SLAB - GARAGE_FLOOR, holes)
        # An inside wall.
        _stud_wall(p, (-3.0, MY0), (-3.0, 0.8), SLAB, STORY1, [(2.6, 3.5, 0.0, 2.1)])
        _floor_deck(p, top1, full=stage >= 2)
        for start, end, holes in walls2:
            _stud_wall(p, start, end, top1 + FLOOR, STORY2, holes)
        if stage == 1:
            # Temporary braces holding the new walls straight.
            for x in (-6.0, -1.0):
                _beam(p, (x, MY0 - 2.2, 0.0), (x, MY0, SLAB + 2.0), (0.09, 0.045), "Lumber")
            _beam(p, (MX0 - 2.2, 0.0, 0.0), (MX0, 0.0, SLAB + 2.0), (0.09, 0.045), "Lumber")
            # Trusses waiting on the ground... they are on the slab.
        if stage == 2:
            z = top1 + FLOOR + STORY2
            _trusses(p, MX0, MX1, MY0, MY1, z, 2.6, only_to=MX1 - 0.03)
            _trusses(p, GX0 + 0.3, GX1, GY0, GY1, SLAB + STORY1, 1.9)
    else:
        # Wrapped: house wrap on the first floor, chip board still showing upstairs.
        for start, end, holes in WALLS1:
            _stud_wall_hint(p, start, end, SLAB, STORY1)
            _panel_wall(p, start, end, SLAB, STORY1, holes, "HouseWrap")
        for start, end, holes in GARAGE:
            _panel_wall(p, start, end, GARAGE_FLOOR, STORY1 + SLAB - GARAGE_FLOOR, holes, "HouseWrap")
        _floor_deck(p, top1, full=True)
        p.box((MX0 - 0.09, MY0 - 0.09, top1), (MX1 + 0.09, MY1 + 0.09, top1 + FLOOR), "HouseWrap")
        for i, (start, end, holes) in enumerate(WALLS2):
            _panel_wall(p, start, end, top1 + FLOOR, STORY2, holes, "OSB" if i in (1, 2) else "HouseWrap", glass=i in (0, 3))
        z = top1 + FLOOR + STORY2
        p.box((MX0, MY0, z - 0.1), (MX1, MY1, z), "Lumber")
        _roof_sheets(p, MX0, MX1, MY0, MY1, z, 2.6, "FeltPaper", "OSB", shingled_to=1.6)
        _roof_sheets(p, GX0, GX1 + 0.3, GY0, GY1, SLAB + STORY1, 1.9, "FeltPaper", "FeltPaper")
        p.box((GX0, GY0, SLAB + STORY1 - 0.1), (GX1, GY1, SLAB + STORY1), "Lumber")
        # A ladder up to the roof, and a stack of shingles by the door.
        for s in (-0.25, 0.25):
            _beam(p, (MX0 + 1.0 + s, MY0 - 1.5, 0.0), (MX0 + 1.0 + s, MY0 - 0.35, top1 + 0.4), (0.06, 0.03), "SteelGrey")
        k = 0.4
        while k < top1:
            t = k / (top1 + 0.4)
            y = MY0 - 1.5 + t * 1.15
            _beam(p, (MX0 + 0.75, y, k), (MX0 + 1.25, y, k), (0.03, 0.03), "SteelGrey")
            k += 0.3
        p.box((MX1 - 2.6, MY0 - 1.6, 0), (MX1 - 1.6, MY0 - 0.9, 0.12), "PostWood")
        for j in range(6):
            p.box((MX1 - 2.55, MY0 - 1.55, 0.12 + j * 0.08), (MX1 - 1.65, MY0 - 0.95, 0.19 + j * 0.08), "NewShingle")
    _wall_colliders(col, WALLS1, SLAB, STORY1)
    _wall_colliders(col, GARAGE, GARAGE_FLOOR, STORY1)
    if stage >= 2:
        col.box((MX0, MY0, top1), (MX1, MY1, top1 + FLOOR), "Collider")
    return m


def _stud_wall_hint(p, start, end, z0, h):
    """Just the top plate, seen from inside a wrapped wall."""
    L, ud, n = _wall_xf(start, end)
    _beam(p, _pt(start, ud, 0, z0 + h - 0.05), _pt(start, ud, L, z0 + h - 0.05), (0.09, 0.09), "Lumber")


@model("house_frame_foundation", G, "New house, stage 1: the concrete slab with pipes sticking up and a stack of studs. Same plan as the other house frames (16 x 8.5 m with the garage). Ride up the little ramps onto it.")
def house_frame_foundation(m):
    return _house_frame(m, 0)


@model("house_frame_walls", G, "New house, stage 2: wood stud walls on the first floor, the floor deck, and some of the upstairs walls. Ride in the front door or the garage.")
def house_frame_walls(m):
    return _house_frame(m, 1)


@model("house_frame_roof", G, "New house, stage 3: all the stud walls and the roof trusses.")
def house_frame_roof(m):
    return _house_frame(m, 2)


@model("house_frame_wrapped", G, "New house, stage 4: house wrap and chip board on the walls, windows in, roof paper on and shingles started, a ladder up to the roof.")
def house_frame_wrapped(m):
    return _house_frame(m, 3)


# --- Dirt, gravel and the lot ----------------------------------------------------------------

def _mound(p, col, r, h, mat, seed_rand, lumps=7, sx=1.0, sy=1.0):
    p.dome((0, 0, 0), r, mat, scale=(sx, sy, h / r), detail=2)
    for k in range(lumps):
        a = 2 * math.pi * k / lumps + seed_rand.uniform(-0.3, 0.3)
        d = r * seed_rand.uniform(0.55, 0.85)
        p.dome((math.cos(a) * d * sx, math.sin(a) * d * sy, 0), r * seed_rand.uniform(0.25, 0.4), mat,
               scale=(1, 1, seed_rand.uniform(0.5, 0.8)), detail=1)
    if col is not None:
        # A smooth hill for the bike: rings going up, like a jump.
        rings = 6
        for k in range(rings):
            t0 = k / rings
            t1 = (k + 1) / rings
            z0 = h * math.sin(t0 * math.pi / 2)
            z1 = h * math.sin(t1 * math.pi / 2)
            rr = r * math.cos(t0 * math.pi / 2)
            col.cylinder((0, 0, z0 - 0.02), rr * 1.0, z1 - z0 + 0.02, "Collider", segments=12,
                         radius_top=r * math.cos(t1 * math.pi / 2),
                         xf=Matrix.Diagonal((sx, sy, 1.0, 1.0)))


@model("dirt_mound", G, "A big pile of dirt dug out for a basement, 9 m across and 2 m high. You can ride up it and jump off.")
def dirt_mound(m):
    p = m.root
    _mound(p, m.collider(), 4.5, 2.0, "SiteDirt", m.rand, lumps=8)
    for k in range(10):
        a = m.rand.uniform(0, 2 * math.pi)
        d = m.rand.uniform(1.0, 4.4)
        p.ball((math.cos(a) * d, math.sin(a) * d, 2.0 * math.cos(d / 4.5 * math.pi / 2) - 0.05),
               m.rand.uniform(0.1, 0.22), "SiteDirtDark", scale=(1, 1, 0.6), detail=1)
    return m


@model("dirt_mound_small", G, "A small dirt pile, 5 m across and 1 m high. A good little jump.")
def dirt_mound_small(m):
    p = m.root
    _mound(p, m.collider(), 2.5, 1.0, "SiteDirt", m.rand, lumps=6, sx=1.0, sy=1.3)
    for k in range(5):
        a = m.rand.uniform(0, 2 * math.pi)
        p.ball((math.cos(a) * 2.0, math.sin(a) * 2.4, 0.15), m.rand.uniform(0.1, 0.18), "Rock", scale=(1, 1, 0.6), detail=1)
    return m


@model("gravel_pile", G, "A pile of grey gravel for the driveways and roads, 6 m across.")
def gravel_pile(m):
    p = m.root
    _mound(p, m.collider(), 3.0, 1.3, "Gravel", m.rand, lumps=6)
    for k in range(14):
        a = m.rand.uniform(0, 2 * math.pi)
        d = m.rand.uniform(0.5, 3.0)
        p.ball((math.cos(a) * d, math.sin(a) * d, 1.3 * math.cos(d / 3.0 * math.pi / 2)),
               m.rand.uniform(0.06, 0.12), "GravelDark", detail=1)
    return m


@model("lot_stakes", G, "Survey stakes with pink flags at the corners of an empty lot (14 x 12 m), with string between them.")
def lot_stakes(m):
    p = m.root
    hx, hy = 7.0, 6.0
    corners = [(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)]
    for x, y in corners:
        p.box((x - 0.025, y - 0.025, 0), (x + 0.025, y + 0.025, 0.7), "PostWood")
        p.box((x - 0.03, y + 0.02, 0.55), (x + 0.03, y + 0.03, 0.68), "FlagPink")
        p.box((x + 0.02, y - 0.03, 0.5), (x + 0.25, y - 0.025, 0.56), "FlagPink")
    for i in range(4):
        a = corners[i]
        b = corners[(i + 1) % 4]
        _beam(p, (a[0], a[1], 0.4), (b[0], b[1], 0.4), (0.008, 0.008), "StringYellow")
    # Little stakes in between, where the house will go.
    for x, y in ((-4.0, -3.0), (4.0, -3.0), (4.0, 3.5), (-4.0, 3.5), (0.0, -3.0)):
        p.box((x - 0.02, y - 0.02, 0), (x + 0.02, y + 0.02, 0.45), "PostWood")
        p.box((x - 0.022, y - 0.022, 0.38), (x + 0.022, y + 0.022, 0.45), "FlagPink")
    return m


@model("lot_sign_sold", G, "A 'SOLD - New home coming soon!' sign on two posts, for a lot.")
def lot_sign_sold(m):
    p = m.root
    for x in (-0.7, 0.7):
        p.box((x - 0.05, -0.05, 0), (x + 0.05, 0.05, 1.7), "WhiteTrim")
    p.box((-0.9, -0.03, 0.8), (0.9, 0.03, 1.6), "SignGreen")
    p.box((-0.8, -0.05, 1.28), (0.8, -0.03, 1.52), "SignCream")
    p.text("SOLD!", 0.2, "StopRed", at(0, -0.05, 1.4, rx=90), depth=0.015)
    p.text("New home", 0.14, "SignCream", at(0, -0.035, 1.12, rx=90), depth=0.01)
    p.text("coming soon", 0.14, "SignCream", at(0, -0.035, 0.94, rx=90), depth=0.01)
    return m


# --- Building supplies --------------------------------------------------------------------------

@model("lumber_stack", G, "Bundles of new 2x4s and a stack of chip board sheets on wood blocks, 5 x 2.5 m.")
def lumber_stack(m):
    p = m.root
    r = m.rand
    for y in (-0.9, 0.0, 0.9):
        p.box((-2.4, y - 0.05, 0), (2.4, y + 0.05, 0.1), "LumberEnd")
    # Two bundles of studs.
    for bx in (-1.2, 1.2):
        p.box((bx - 1.15, -1.0, 0.1), (bx + 1.15, 1.0, 0.1 + 0.5), "Lumber")
        for k in range(8):  # board ends showing
            for j in range(5):
                p.box((bx + 1.15, -0.95 + k * 0.24, 0.12 + j * 0.095), (bx + 1.17, -0.75 + k * 0.24, 0.2 + j * 0.095), "LumberEnd")
        for y in (-0.6, 0.6):
            p.box((bx - 1.16, y - 0.02, 0.1), (bx + 1.16, y + 0.02, 0.61), "DarkMetal")
    # Chip board sheets on top, one sliding off.
    p.box((-2.2, -1.1, 0.62), (2.2, 1.1, 0.8), "OSB")
    p.block((2.4, 1.2, 0.02), "OSB", at(0.6, 0.2, 0.86, rz=12))
    return m


@model("block_pallet", G, "Pallets of concrete blocks, a wheelbarrow and a few bags of cement.")
def block_pallet(m):
    p = m.root
    for px in (-0.8, 0.5):
        p.box((px - 0.55, -0.55, 0), (px + 0.55, 0.55, 0.14), "PostWood")
        for k in range(3):
            for j in range(2):
                for i in range(3):
                    x = px - 0.5 + i * 0.34
                    y = -0.5 + j * 0.5
                    p.box((x, y, 0.15 + k * 0.2), (x + 0.32, y + 0.45, 0.33 + k * 0.2), "BlockGrey")
    # Cement bags.
    for k, (x, y, rz) in enumerate(((1.6, -0.3, 10), (1.7, 0.3, -5), (1.65, 0.0, 30))):
        p.block((0.6, 0.4, 0.13), "SignCream", at(x, y, 0.07 + (0.13 if k == 2 else 0), rz=rz))
    # Wheelbarrow.
    wx, wy = -0.2, 1.4
    p.cylinder((wx - 0.1, wy - 0.7, 0.18), 0.18, 0.08, "TireRubber", segments=10,
               xf=at(0, 0, 0) @ Matrix.Translation((wx - 0.04, wy - 0.7, 0.18)) @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Translation((-(wx - 0.04), -(wy - 0.7), -0.18)))
    p.profile_x([(wy - 0.6, 0.45), (wy + 0.3, 0.38), (wy + 0.3, 0.62), (wy - 0.65, 0.75)], wx - 0.35, wx + 0.35, "ToolRed")
    for s in (-0.25, 0.25):
        _beam(p, (wx + s, wy - 0.55, 0.3), (wx + s * 1.3, wy + 0.95, 0.55), (0.04, 0.04), "DarkMetal")
        _beam(p, (wx + s, wy + 0.2, 0.38), (wx + s, wy + 0.25, 0.0), (0.03, 0.03), "DarkMetal")
    return m


@model("concrete_pipe", G, "A huge concrete pipe for the storm drain, 2.4 m tall inside and 4 m long. Ride through it!")
def concrete_pipe(m):
    p = m.root
    col = m.collider()
    r_out, r_in, L = 1.45, 1.22, 4.0
    segs = 14
    turn = Matrix.Rotation(math.radians(90), 4, "X")
    # Ring of slabs (low poly pipe).
    for k in range(segs):
        a0 = 2 * math.pi * k / segs
        a1 = 2 * math.pi * (k + 1) / segs
        pts = [(r_in * math.cos(a0), r_in * math.sin(a0)), (r_out * math.cos(a0), r_out * math.sin(a0)),
               (r_out * math.cos(a1), r_out * math.sin(a1)), (r_in * math.cos(a1), r_in * math.sin(a1))]
        pts = [(x, z + r_out) for x, z in pts]
        p.profile_y(pts, -L / 2, L / 2, "SlabConcrete")
    # The bell (wider) end.
    for k in range(segs):
        a0 = 2 * math.pi * k / segs
        a1 = 2 * math.pi * (k + 1) / segs
        pts = [(r_out * math.cos(a0), r_out * math.sin(a0) + r_out), ((r_out + 0.15) * math.cos(a0), (r_out + 0.15) * math.sin(a0) + r_out),
               ((r_out + 0.15) * math.cos(a1), (r_out + 0.15) * math.sin(a1) + r_out), (r_out * math.cos(a1), r_out * math.sin(a1) + r_out)]
        p.profile_y(pts, L / 2 - 0.6, L / 2, "SlabConcrete")
    # Dirt inside at the bottom, so the floor is flat to ride on.
    floor = 0.32
    p.box((-0.95, -L / 2, 0.2), (0.95, L / 2, floor), "SiteDirt")
    col.box((-1.0, -L / 2, -0.05), (1.0, L / 2, floor), "Collider")
    # Little dirt ramps in and out.
    _ramp(p, -0.9, 0.9, -L / 2 - 1.0, -L / 2, floor, "SiteDirt")
    _ramp(p, -0.9, 0.9, L / 2 + 1.0, L / 2, floor, "SiteDirt")
    _ramp(col, -0.95, 0.95, -L / 2 - 1.05, -L / 2, floor, "Collider")
    _ramp(col, -0.95, 0.95, L / 2 + 1.05, L / 2, floor, "Collider")
    # Walls and roof for the bike (not round, but close).
    for s in (-1, 1):
        col.box((min(s * 1.05, s * 1.6), -L / 2, 0), (max(s * 1.05, s * 1.6), L / 2, 2.6), "Collider")
    col.box((-1.6, -L / 2, 2.55), (1.6, L / 2, 2.95), "Collider")
    # Chocks so it doesn't roll.
    for s in (-1, 1):
        p.box((s * 1.2 - 0.15, -1.0, 0), (s * 1.2 + 0.15, 1.0, 0.25), "LumberEnd")
    return m


@model("concrete_pipe_stack", G, "Three smaller concrete pipes stacked on the ground, waiting to go in.")
def concrete_pipe_stack(m):
    p = m.root
    col = m.collider()
    r_out, r_in, L = 0.62, 0.5, 2.4
    segs = 12
    for cx, cz in ((-0.65, r_out), (0.65, r_out), (0.0, r_out + 1.08)):
        for k in range(segs):
            a0 = 2 * math.pi * k / segs
            a1 = 2 * math.pi * (k + 1) / segs
            pts = [(cx + r_in * math.cos(a0), cz + r_in * math.sin(a0)), (cx + r_out * math.cos(a0), cz + r_out * math.sin(a0)),
                   (cx + r_out * math.cos(a1), cz + r_out * math.sin(a1)), (cx + r_in * math.cos(a1), cz + r_in * math.sin(a1))]
            p.profile_y(pts, -L / 2, L / 2, "SlabConcrete")
    col.box((-1.3, -L / 2, 0), (1.3, L / 2, 2.2), "Collider")
    return m


@model("manhole_riser", G, "A concrete manhole sticking up out of the dirt where the road isn't paved yet, with an iron lid.")
def manhole_riser(m):
    p = m.root
    col = m.collider()
    p.cylinder((0, 0, 0), 0.75, 0.35, "SlabConcrete", segments=12)
    p.cylinder((0, 0, 0.35), 0.5, 0.03, "DarkMetal", segments=12)
    for k in range(4):
        p.box((-0.4 + k * 0.22 + 0.02, -0.3, 0.38), (-0.4 + k * 0.22 + 0.1, 0.3, 0.39), "MachineDark")
    col.cylinder((0, 0, 0), 0.75, 0.36, "Collider", segments=10)
    return m


# --- Safety: cones, barricades, fences ---------------------------------------------------------

@model("traffic_cone", G, "Orange traffic cone with white stripes, 70 cm.")
def traffic_cone(m):
    p = m.root
    p.box((-0.2, -0.2, 0), (0.2, 0.2, 0.04), "ConeOrange")
    p.cylinder((0, 0, 0.04), 0.15, 0.66, "ConeOrange", segments=10, radius_top=0.025)
    p.cylinder((0, 0, 0.3), 0.1, 0.1, "ReflectWhite", segments=10, radius_top=0.088)
    p.cylinder((0, 0, 0.47), 0.066, 0.07, "ReflectWhite", segments=10, radius_top=0.058)
    return m


@model("construction_barrel", G, "Orange and white traffic drum, 1 m tall.")
def construction_barrel(m):
    p = m.root
    p.cylinder((0, 0, 0), 0.36, 0.08, "MachineDark", segments=12)
    for k in range(4):
        p.cylinder((0, 0, 0.08 + k * 0.22), 0.3 - k * 0.01, 0.22, "DrumOrange" if k % 2 == 0 else "ReflectWhite",
                   segments=12, radius_top=0.29 - k * 0.01)
    p.cylinder((0, 0, 0.96), 0.27, 0.04, "DrumOrange", segments=12)
    return m


@model("road_closed_barricade", G, "A wide barricade with orange and white stripes and a ROAD CLOSED sign, for the end of the road.")
def road_closed_barricade(m):
    p = m.root
    col = m.collider()
    w = 3.6
    for x in (-w / 2 + 0.2, w / 2 - 0.2):
        for s in (-1, 1):
            _beam(p, (x, s * 0.4, 0), (x, 0, 1.45), (0.07, 0.07), "WhiteTrim")
        p.box((x - 0.1, -0.5, 0), (x + 0.1, 0.5, 0.06), "MachineDark")
    for k, z in enumerate((0.45, 0.85, 1.25)):
        p.box((-w / 2, -0.05, z), (w / 2, 0.05, z + 0.22), "ReflectWhite")
        n = 9
        for i in range(n):  # slanted orange stripes
            x = -w / 2 + (i + 0.5) * w / n
            p.block((0.18, 0.012, 0.31), "ConeOrange", at(x, -0.056, z + 0.11, ry=45 if k % 2 == 0 else -45))
            p.block((0.18, 0.012, 0.31), "ConeOrange", at(x, 0.056, z + 0.11, ry=45 if k % 2 == 0 else -45))
    # The sign on top.
    p.box((-0.95, -0.07, 1.5), (0.95, -0.03, 2.05), "SignWhite")
    p.box((-0.92, -0.08, 1.53), (0.92, -0.07, 2.02), "MachineDark")
    p.box((-0.88, -0.09, 1.57), (0.88, -0.08, 1.98), "SignWhite")
    p.text("ROAD", 0.17, "MachineDark", at(0, -0.09, 1.86, rx=90), depth=0.01)
    p.text("CLOSED", 0.17, "MachineDark", at(0, -0.09, 1.66, rx=90), depth=0.01)
    for x in (-0.6, 0.6):
        p.box((x - 0.03, -0.03, 1.4), (x + 0.03, 0.03, 1.55), "DarkMetal")
    # A blinking light on one end.
    p.cylinder((w / 2 - 0.2, 0, 1.5), 0.09, 0.14, "LampGlow", segments=8)
    col.box((-w / 2, -0.15, 0), (w / 2, 0.15, 1.5), "Collider")
    return m


@model("sawhorse_barrier", G, "A small orange and white sawhorse barrier, 1.5 m wide.")
def sawhorse_barrier(m):
    p = m.root
    for x in (-0.6, 0.6):
        for s in (-1, 1):
            _beam(p, (x, s * 0.3, 0), (x, 0, 0.95), (0.05, 0.05), "DarkMetal")
    p.box((-0.75, -0.04, 0.78), (0.75, 0.04, 1.0), "ReflectWhite")
    for i in range(5):
        x = -0.75 + (i + 0.5) * 1.5 / 5
        for s in (-1, 1):
            p.block((0.13, 0.012, 0.22), "ConeOrange", at(x, s * 0.046, 0.89, ry=45))
    return m


@model("safety_fence", G, "A 6 m run of orange plastic safety fence on metal posts.")
def safety_fence(m):
    p = m.root
    L = 6.0
    for k in range(4):
        x = -L / 2 + k * L / 3
        p.box((x - 0.025, -0.025, 0), (x + 0.025, 0.025, 1.3), "MachineDark")
    # Mesh: strips (looks like the holes in the net).
    for k in range(7):
        z = 0.1 + k * 0.17
        p.box((-L / 2, -0.008, z), (L / 2, 0.008, z + 0.05), "SafetyOrange")
    for k in range(int(L / 0.2) + 1):
        x = -L / 2 + k * 0.2
        p.box((x - 0.02, -0.008, 0.1), (x + 0.02, 0.008, 1.17), "SafetyOrange")
    return m


# --- People stuff on the site -----------------------------------------------------------------

@model("porta_potty", G, "A green porta-potty (with a moon on the door!).")
def porta_potty(m):
    p = m.root
    col = m.collider()
    w, d, h = 1.12, 1.15, 2.2
    p.box((-w / 2, -d / 2, 0), (w / 2, d / 2, 0.08), "PottyGreen")
    p.box((-w / 2 + 0.02, -d / 2 + 0.02, 0.08), (w / 2 - 0.02, d / 2 - 0.02, h), "PottyGreen")
    for x in (-w / 2, w / 2 - 0.03):  # corner ribs
        for y in (-d / 2, d / 2 - 0.03):
            p.box((x, y, 0.08), (x + 0.03, y + 0.03, h), "PottyWhite")
    p.box((-w / 2 - 0.02, -d / 2 - 0.02, h), (w / 2 + 0.02, d / 2 + 0.02, h + 0.06), "PottyWhite")
    p.dome((0, 0, h + 0.06), 0.55, "PottyWhite", scale=(1.0, 1.0, 0.25), detail=2)
    # Door, handle, the moon and the little sign.
    p.box((-0.42, -d / 2 - 0.03, 0.12), (0.42, -d / 2, 2.0), "PottyGreen")
    p.box((0.28, -d / 2 - 0.07, 1.0), (0.34, -d / 2 - 0.03, 1.12), "SteelGrey")
    p.box((-0.15, -d / 2 - 0.05, 1.05), (0.12, -d / 2 - 0.03, 1.14), "ReflectWhite")
    p.box((-0.1, -d / 2 - 0.045, 1.07), (-0.02, -d / 2 - 0.035, 1.12), "StopRed")
    moon = [(math.cos(a) * 0.12, math.sin(a) * 0.12) for a in [math.radians(t) for t in range(60, 301, 30)]]
    moon += [(math.cos(a) * 0.09 + 0.05, math.sin(a) * 0.09) for a in [math.radians(t) for t in range(300, 59, -30)]]
    p.prism(moon, 0.012, "LemonYellow", at(0, -d / 2 - 0.03, 1.65, rx=90))
    col.box((-w / 2, -d / 2, 0), (w / 2, d / 2, h), "Collider")
    return m


@model("dumpster_rolloff", G, "A big blue roll-off dumpster full of scrap wood and chip board, 6 m long.")
def dumpster_rolloff(m):
    p = m.root
    col = m.collider()
    L, w, h = 6.0, 2.3, 1.6
    for y in (-L / 2 + 0.4, L / 2 - 0.4):
        p.box((-w / 2 + 0.2, y - 0.1, 0), (w / 2 - 0.2, y + 0.1, 0.15), "MachineDark")
    p.box((-w / 2, -L / 2, 0.15), (w / 2, L / 2, 0.25), "DumpsterBlue")
    for s in (-1, 1):
        p.box((s * w / 2 - 0.06, -L / 2, 0.15), (s * w / 2 + 0.06, L / 2, h), "DumpsterBlue")
        for k in range(6):
            y = -L / 2 + 0.5 + k * (L - 1.0) / 5
            p.box((s * w / 2 - 0.05 + s * 0.06, y - 0.05, 0.2), (s * w / 2 + 0.05 + s * 0.06, y + 0.05, h), "DumpsterBlue")
    for y in (-L / 2, L / 2):
        p.box((-w / 2, y - 0.06, 0.15), (w / 2, y + 0.06, h), "DumpsterBlue")
    # Junk inside.
    r = m.rand
    p.box((-w / 2 + 0.06, -L / 2 + 0.06, 0.25), (w / 2 - 0.06, L / 2 - 0.06, h - 0.35), "LumberEnd")
    for k in range(14):
        x = r.uniform(-0.8, 0.8)
        y = r.uniform(-2.6, 2.6)
        mat = r.choice(["Lumber", "OSB", "LumberEnd", "HouseWrap", "PipeWhite"])
        p.block((r.uniform(0.5, 1.8), r.uniform(0.08, 0.6), 0.05), mat,
                at(x, y, h - 0.3 + r.uniform(0.0, 0.3), rx=r.uniform(-25, 25), ry=r.uniform(-25, 25), rz=r.uniform(0, 180)))
    col.box((-w / 2 - 0.1, -L / 2, 0), (w / 2 + 0.1, L / 2, h), "Collider")
    return m


@model("site_office_trailer", G, "The builder's office: a white trailer with steps, a door, windows and an OFFICE sign.")
def site_office_trailer(m):
    p = m.root
    col = m.collider()
    L, w, h, z0 = 9.0, 3.0, 2.7, 0.7
    # Blocks under it, the skirt, the box, roof.
    for x in (-3.5, -1.2, 1.2, 3.5):
        for y in (-1.0, 1.0):
            p.box((x - 0.2, y - 0.2, 0), (x + 0.2, y + 0.2, z0), "BlockGrey")
    p.box((-L / 2, -w / 2, z0), (L / 2, w / 2, z0 + h), "TrailerSiding")
    for k in range(10):
        z = z0 + 0.15 + k * 0.26
        p.box((-L / 2 - 0.01, -w / 2 - 0.01, z), (L / 2 + 0.01, w / 2 + 0.01, z + 0.03), "WhiteTrim")
    p.box((-L / 2 - 0.05, -w / 2 - 0.05, z0 + h), (L / 2 + 0.05, w / 2 + 0.05, z0 + h + 0.12), "SteelGrey")
    # Hitch at one end.
    _beam(p, (L / 2, -0.5, z0 - 0.1), (L / 2 + 1.2, 0, 0.45), (0.12, 0.12), "MachineDark")
    _beam(p, (L / 2, 0.5, z0 - 0.1), (L / 2 + 1.2, 0, 0.45), (0.12, 0.12), "MachineDark")
    p.cylinder((L / 2 + 1.2, 0, 0), 0.08, 0.5, "MachineDark", segments=6)
    # Front: door, windows, sign, steps.
    fy = -w / 2
    p.box((-1.0, fy - 0.03, z0 + 0.02), (0.0, fy, z0 + 2.1), "SteelGrey")
    p.box((-0.18, fy - 0.07, z0 + 1.0), (-0.1, fy - 0.03, z0 + 1.08), "DarkMetal")
    for x in (-3.2, 1.2, 3.0):
        p.box((x - 0.65, fy - 0.03, z0 + 1.0), (x + 0.65, fy, z0 + 2.0), "WhiteTrim")
        p.box((x - 0.58, fy - 0.04, z0 + 1.06), (x + 0.58, fy - 0.01, z0 + 1.94), "WindowGlass")
    p.box((-2.2, fy - 0.04, z0 + 2.2), (0.6, fy - 0.01, z0 + 2.62), "SignGreen")
    p.text("OFFICE", 0.3, "SignCream", at(-0.8, fy - 0.04, z0 + 2.41, rx=90), depth=0.012)
    for k in range(3):
        p.box((-1.3, fy - 1.2 + k * 0.38, 0), (0.3, fy - 0.82 + k * 0.38, (k + 1) * z0 / 3), "MachineDark")
    p.box((-1.3, fy - 0.45, z0 - 0.04), (0.3, fy, z0), "MachineDark")
    for x in (-1.3, 0.3):
        _beam(p, (x, fy - 1.2, 0.9), (x, fy, z0 + 0.95), (0.04, 0.04), "SteelGrey")
    col.box((-L / 2, -w / 2, 0), (L / 2, w / 2, z0 + h + 0.12), "Collider")
    return m


@model("hardhat_hollow_sign", G, "The big welcome sign at the start of the new street: 'HARDHAT HOLLOW - New Homes Coming Soon!' with a little house drawn on it.")
def hardhat_hollow_sign(m):
    p = m.root
    col = m.collider()
    W, H, z0 = 5.0, 2.4, 0.9
    for x in (-W / 2 + 0.3, W / 2 - 0.3):
        p.box((x - 0.12, -0.12, 0), (x + 0.12, 0.12, z0 + H + 0.3), "PostWood")
        p.box((x - 0.16, -0.16, z0 + H + 0.3), (x + 0.16, 0.16, z0 + H + 0.38), "PostWood")
    p.box((-W / 2, -0.05, z0), (W / 2, 0.05, z0 + H), "SignGreen")
    p.box((-W / 2 + 0.12, -0.07, z0 + 0.12), (W / 2 - 0.12, -0.05, z0 + H - 0.12), "SignCream")
    p.text("HARDHAT HOLLOW", 0.36, "SignGreen", at(0, -0.075, z0 + H - 0.48, rx=90), depth=0.02)
    p.text("New Homes", 0.3, "ConeOrange", at(0.55, -0.075, z0 + 1.15, rx=90), depth=0.02)
    p.text("Coming Soon!", 0.3, "ConeOrange", at(0.55, -0.075, z0 + 0.7, rx=90), depth=0.02)
    # A little house drawing on the left.
    hx, hz = -1.65, z0 + 0.45
    p.box((hx - 0.45, -0.08, hz), (hx + 0.45, -0.07, hz + 0.6), "TruckRed")
    p.prism([(hx - 0.6, hz + 0.6), (hx + 0.6, hz + 0.6), (hx, hz + 1.05)], 0.012, "MachineDark", at(0, -0.07, 0, rx=90) @ Matrix.Identity(4))
    p.box((hx - 0.1, -0.085, hz), (hx + 0.1, -0.08, hz + 0.32), "SignCream")
    # A hard hat sitting on top of the sign.
    p.dome((0, 0, z0 + H + 0.05), 0.35, "MachineYellow", scale=(1.0, 1.1, 0.8), detail=2)
    p.cylinder((0, 0, z0 + H), 0.45, 0.05, "MachineYellow", segments=12)
    p.box((-0.03, -0.38, z0 + H + 0.05), (0.03, 0.38, z0 + H + 0.32), "MachineYellow")
    p.box((-W / 2 + 0.2, -0.05, z0 + H), (W / 2 - 0.2, 0.05, z0 + H + 0.05), "SignGreen")
    for x in (-W / 2 + 0.3, W / 2 - 0.3):
        col.box((x - 0.14, -0.14, 0), (x + 0.14, 0.14, z0 + H + 0.38), "Collider")
    col.box((-W / 2, -0.06, z0), (W / 2, 0.06, z0 + H), "Collider")
    return m


# --- Machines -----------------------------------------------------------------------------------

def _wheel(p, x, y, r, width, segs=12):
    turn = Matrix.Translation((x, y, r)) @ Matrix.Rotation(math.radians(90), 4, "Y")
    p.cylinder((0, 0, -width / 2), r, width, "TireRubber", segments=segs, xf=turn)
    side = 1.0 if x > 0 else -1.0
    out = Matrix.Translation((x + side * width / 2, y, r)) @ Matrix.Rotation(math.radians(90 * side), 4, "Y")
    p.cylinder((0, 0, -0.01), r * 0.55, 0.03, "MachineYellow" if r > 0.6 else "SteelGrey", segments=segs, xf=out)
    p.cylinder((0, 0, 0.0), r * 0.18, 0.05, "MachineDark", segments=6, xf=out)


def _tracks(p, x, y0, y1, r, width):
    """A crawler track (the tank tread) on one side."""
    turn = Matrix.Rotation(math.radians(90), 4, "Y")
    for y in (y0, y1):
        p.cylinder((0, 0, -width / 2), r, width, "MachineDark", segments=10,
                   xf=Matrix.Translation((x, y, r)) @ turn)
    p.box((x - width / 2, y0, 0), (x + width / 2, y1, 2 * r), "MachineDark")
    n = int((y1 - y0) / 0.25)
    for k in range(n + 1):  # cleats
        yy = y0 + k * (y1 - y0) / n
        p.box((x - width / 2 - 0.01, yy - 0.04, 2 * r - 0.01), (x + width / 2 + 0.01, yy + 0.04, 2 * r + 0.04), "MachineDark")
        p.box((x - width / 2 - 0.01, yy - 0.04, -0.0), (x + width / 2 + 0.01, yy + 0.04, 0.04), "MachineDark")
    for yy in [y0 + (y1 - y0) * t for t in (0.3, 0.5, 0.7)]:
        p.cylinder((0, 0, -width / 2 - 0.02), r * 0.45, width + 0.04, "SteelGrey", segments=8,
                   xf=Matrix.Translation((x, yy, r * 0.5)) @ turn)


def _cab(p, x0, x1, y0, y1, z0, z1, body="MachineYellow"):
    """A boxy cab with glass all round and a roof."""
    p.box((x0, y0, z0), (x1, y1, z0 + 0.3), body)
    for x in (x0, x1 - 0.06):
        for y in (y0, y1 - 0.06):
            p.box((x, y, z0), (x + 0.06, y + 0.06, z1), "MachineDark")
    p.box((x0 + 0.04, y0 + 0.04, z0 + 0.3), (x1 - 0.04, y1 - 0.04, z1 - 0.05), "CabGlass")
    p.box((x0 - 0.05, y0 - 0.05, z1), (x1 + 0.05, y1 + 0.05, z1 + 0.08), body)


@model("excavator", G, "A yellow excavator on tracks, its arm reaching out front with the bucket down in the dirt.")
def excavator(m):
    p = m.root
    col = m.collider()
    # Tracks, 4.4 m long, 2.6 m apart.
    for s in (-1, 1):
        _tracks(p, s * 1.15, -2.0, 2.0, 0.42, 0.6)
    p.box((-0.8, -1.4, 0.5), (0.8, 1.4, 0.95), "MachineDark")
    p.cylinder((0, 0, 0.95), 1.0, 0.12, "MachineDark", segments=12)
    # The house (upper part): engine at the back, cab on the left, counterweight.
    p.box((-1.4, -1.0, 1.07), (1.4, 2.3, 2.1), "MachineYellow")
    p.box((-1.45, 1.9, 1.07), (1.45, 2.6, 1.9), "MachineDark")
    p.box((-1.3, -1.0, 2.1), (0.2, 2.2, 2.35), "MachineYellow")
    p.cylinder((-0.6, 1.4, 2.35), 0.07, 0.6, "MachineDark", segments=6)
    _cab(p, 0.2, 1.4, -1.25, 0.6, 1.07, 3.0)
    for k in range(4):
        p.box((-1.41, 0.4 + k * 0.3, 1.4), (-1.39, 0.5 + k * 0.3, 1.9), "MachineDark")
    # Arm: boom up and out, stick down, bucket in the dirt.
    bx = -0.35
    pivot = (bx, -1.0, 1.6)
    elbow = (bx, -4.2, 4.1)
    wrist = (bx, -5.6, 1.0)
    _beam(p, pivot, elbow, (0.42, 0.55), "MachineYellow")
    _beam(p, elbow, wrist, (0.3, 0.4), "MachineYellow")
    _beam(p, (bx, -1.4, 1.3), (bx, -3.4, 3.4), (0.14, 0.14), "SteelGrey")  # hydraulic
    _beam(p, (bx, -4.0, 4.4), (bx, -5.4, 2.0), (0.12, 0.12), "SteelGrey")
    # Bucket with teeth.
    p.profile_x([(-6.4, 0.25), (-5.4, 0.15), (-5.3, 1.05), (-5.9, 1.2), (-6.5, 0.85)], bx - 0.55, bx + 0.55, "MachineYellow")
    for k in range(5):
        x = bx - 0.45 + k * 0.225
        p.box((x - 0.05, -6.65, 0.15), (x + 0.05, -6.35, 0.3), "SteelGrey")
    # A little dirt in the bucket and in front of it.
    p.dome((bx, -5.9, 0.95), 0.5, "SiteDirt", scale=(1.0, 0.8, 0.5), detail=1)
    p.dome((bx, -6.6, 0.0), 1.1, "SiteDirt", scale=(1.2, 0.8, 0.35), detail=2)
    col.box((-1.5, -2.1, 0), (1.5, 2.6, 3.0), "Collider")
    col.box((bx - 0.6, -6.6, 0), (bx + 0.6, -5.2, 1.3), "Collider")
    return m


@model("bulldozer", G, "A yellow bulldozer on tracks with its big blade down in front, pushing dirt.")
def bulldozer(m):
    p = m.root
    col = m.collider()
    for s in (-1, 1):
        _tracks(p, s * 1.05, -1.6, 1.8, 0.4, 0.55)
    p.box((-0.8, -1.7, 0.45), (0.8, 1.9, 1.7), "MachineYellow")    # engine
    p.box((-0.82, -1.75, 1.0), (0.82, -1.65, 1.6), "MachineDark")  # grille
    for k in range(5):
        p.box((-0.6 + k * 0.3, -1.76, 1.05), (-0.55 + k * 0.3, -1.74, 1.55), "MachineYellow")
    p.cylinder((0.4, -1.0, 1.7), 0.08, 0.6, "MachineDark", segments=6)
    p.box((-1.1, 0.4, 0.85), (1.1, 2.0, 1.75), "MachineYellow")
    _cab(p, -0.85, 0.85, 0.5, 1.95, 1.75, 3.0)
    # Blade and its arms.
    p.profile_x([(-2.9, 0.0), (-2.55, 0.0), (-2.5, 1.2), (-2.9, 1.35), (-3.05, 0.7)], -1.75, 1.75, "MachineYellow")
    p.box((-1.75, -3.05, 0.0), (1.75, -2.85, 0.12), "SteelGrey")
    for s in (-1, 1):
        _beam(p, (s * 1.05, -2.6, 0.5), (s * 1.05, 0.0, 0.6), (0.18, 0.18), "MachineYellow")
        _beam(p, (s * 0.6, -2.6, 1.0), (s * 0.6, -1.4, 1.4), (0.1, 0.1), "SteelGrey")
    p.dome((0, -3.6, 0), 1.6, "SiteDirt", scale=(1.3, 0.6, 0.45), detail=2)
    # Ripper at the back.
    _beam(p, (0, 2.0, 0.8), (0, 2.6, 0.9), (0.4, 0.15), "MachineYellow")
    _beam(p, (0, 2.6, 0.9), (0, 2.7, 0.05), (0.08, 0.15), "SteelGrey")
    col.box((-1.4, -2.9, 0), (1.4, 2.0, 3.0), "Collider")
    return m


@model("dump_truck", G, "A big red and white dump truck with a load of dirt in the bed.")
def dump_truck(m):
    p = m.root
    col = m.collider()
    # Frame and wheels (front axle and two back axles).
    p.box((-0.5, -3.6, 0.6), (0.5, 3.6, 0.95), "MachineDark")
    for y in (-2.6,):
        for s in (-1, 1):
            _wheel(p, s * 1.05, y, 0.55, 0.38)
    for y in (1.5, 2.75):
        for s in (-1, 1):
            _wheel(p, s * 1.0, y, 0.55, 0.5)
    for s in (-1, 1):  # fenders
        p.box((s * 0.8 if s > 0 else -1.3, -3.25, 1.12), (1.3 if s > 0 else -0.8, -1.95, 1.2), "MachineDark")
    # Hood and cab.
    p.box((-1.05, -4.2, 0.9), (1.05, -2.8, 1.9), "TruckRed")
    p.box((-1.08, -4.25, 0.95), (1.08, -4.15, 1.75), "SteelGrey")  # grille
    for k in range(6):
        p.box((-0.9 + k * 0.36, -4.28, 1.0), (-0.84 + k * 0.36, -4.25, 1.7), "MachineDark")
    p.box((-1.1, -4.35, 0.75), (1.1, -4.1, 0.95), "SteelGrey")  # bumper
    for s in (-1, 1):
        p.box((s * 0.85 - 0.15, -4.29, 1.55), (s * 0.85 + 0.15, -4.24, 1.72), "LampGlow")
    p.box((-1.15, -2.8, 0.9), (1.15, -1.3, 3.0), "TruckRed")
    p.box((-1.16, -2.75, 2.0), (1.16, -1.6, 2.85), "CabGlass")
    p.box((-1.0, -2.82, 2.0), (1.0, -2.79, 2.85), "CabGlass")
    p.box((-1.17, -2.82, 0.9), (1.17, -2.79, 1.15), "TruckWhite")
    p.cylinder((1.0, -1.25, 1.0), 0.08, 2.4, "SteelGrey", segments=6)  # exhaust
    for s in (-1, 1):
        p.box((s * 1.15, -2.9, 2.3), (s * 1.3, -2.85, 2.7), "MachineDark")  # mirrors
    # Dump bed with dirt.
    p.box((-1.25, -1.1, 1.0), (1.25, 3.7, 1.15), "TruckWhite")
    for s in (-1, 1):
        p.box((s * 1.25 - (0.08 if s > 0 else 0), -1.1, 1.15), (s * 1.25 + (0.0 if s > 0 else 0.08), 3.7, 2.4), "TruckWhite")
        for k in range(5):
            y = -0.8 + k * 1.1
            p.box((s * 1.28 - 0.04, y - 0.06, 1.15), (s * 1.28 + 0.04, y + 0.06, 2.4), "TruckRed")
    p.box((-1.25, -1.1, 1.15), (1.25, -0.95, 2.9), "TruckWhite")
    p.box((-1.25, 3.6, 1.15), (1.25, 3.7, 2.3), "TruckWhite")
    p.box((-1.2, -1.0, 1.15), (1.2, 3.6, 2.2), "SiteDirt")
    p.dome((0, 1.3, 2.2), 1.15, "SiteDirt", scale=(1.0, 1.9, 0.45), detail=2)
    col.box((-1.3, -4.35, 0), (1.3, 3.75, 2.9), "Collider")
    return m


@model("cement_mixer_truck", G, "A cement mixer truck with the big striped drum on the back.")
def cement_mixer_truck(m):
    p = m.root
    col = m.collider()
    p.box((-0.5, -3.6, 0.6), (0.5, 3.6, 0.95), "MachineDark")
    for s in (-1, 1):
        _wheel(p, s * 1.05, -2.6, 0.55, 0.38)
        for y in (1.5, 2.75):
            _wheel(p, s * 1.0, y, 0.55, 0.5)
    p.box((-1.15, -4.2, 0.9), (1.15, -2.6, 3.0), "TruckWhite")
    p.box((-1.16, -4.22, 2.0), (1.16, -3.0, 2.85), "CabGlass")
    p.box((-1.0, -4.24, 2.0), (1.0, -4.2, 2.85), "CabGlass")
    p.box((-1.17, -4.25, 0.9), (1.17, -4.2, 1.4), "SteelGrey")
    p.box((-1.1, -4.35, 0.75), (1.1, -4.1, 0.95), "SteelGrey")
    for s in (-1, 1):
        p.box((s * 0.85 - 0.15, -4.27, 1.5), (s * 0.85 + 0.15, -4.24, 1.65), "LampGlow")
        p.box((s * 1.15, -4.0, 2.3), (s * 1.3, -3.95, 2.7), "MachineDark")
    # Drum: tilted up toward the back, with stripes.
    tilt = Matrix.Translation((0, 0.6, 2.35)) @ Matrix.Rotation(math.radians(-90 + 12), 4, "X")
    segs = 8
    for k in range(segs):
        y0 = -2.4 + k * 4.4 / segs
        r0 = 1.05 * math.sin(math.pi * (0.25 + 0.6 * k / segs))
        r1 = 1.05 * math.sin(math.pi * (0.25 + 0.6 * (k + 1) / segs))
        mat = "DrumOrange" if k % 2 == 0 else "TruckWhite"
        p.cylinder((0, 0, y0), max(r0, 0.4), 4.4 / segs, mat, segments=12, radius_top=max(r1, 0.4), xf=tilt)
    # Chute at the back.
    _beam(p, (0, 3.2, 2.0), (0.6, 4.0, 1.4), (0.35, 0.08), "SteelGrey")
    p.box((-0.6, -2.5, 0.95), (0.6, -1.4, 2.4), "SteelGrey")
    col.box((-1.3, -4.35, 0), (1.3, 3.8, 3.4), "Collider")
    return m
