"""Yard life: the little things that make the yards and streets look lived
in. Mulch beds around trees, plantings and bushes for the front yards, more
fall leaves for the curb, grass strip and sidewalk, and the things kids
leave out: bikes dropped in the grass, a scooter, a wagon, balls, and chalk
drawings on the sidewalks and driveways.

These are placed in big batches by scripts/yard_life/yard_dresser.gd (the
"Dress the yards" button in the Builder), and each one is also a props/
scene you can place by hand.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
Sizes are real-world meters.
"""

import math

from mathutils import Vector

from . import model
from .kit import PALETTE, DOUBLE_SIDED, at
from .people import _srgb, _tube, _wheel, kid_bike, scooter

G = "yard_life"

PALETTE.update({
    # Mulch and soil
    "MulchDark": _srgb(0.24, 0.15, 0.10, 0.97),
    "MulchChip": _srgb(0.42, 0.27, 0.16, 0.95),
    "MulchRed": _srgb(0.40, 0.18, 0.12, 0.95),
    "BedEdge": _srgb(0.30, 0.29, 0.27, 0.9),
    # Plantings
    "HostaGreen": _srgb(0.24, 0.42, 0.20, 0.8),
    "HostaBlue": _srgb(0.33, 0.47, 0.40, 0.8),
    "HostaCream": _srgb(0.80, 0.80, 0.58, 0.8),
    "FernGreen": _srgb(0.30, 0.48, 0.18, 0.85),
    "LiriopeGreen": _srgb(0.12, 0.25, 0.11, 0.85),
    "LiriopeBerry": _srgb(0.36, 0.24, 0.52, 0.6),
    "BoxwoodGreen": _srgb(0.16, 0.30, 0.12, 0.85),
    "AzaleaGreen": _srgb(0.13, 0.25, 0.10, 0.85),
    "AzaleaLight": _srgb(0.22, 0.36, 0.15, 0.85),
    "HydrangeaLeaf": _srgb(0.22, 0.38, 0.17, 0.85),
    "HydrangeaBloom": _srgb(0.86, 0.74, 0.70, 0.85),   # cream going antique pink
    "HydrangeaBloom2": _srgb(0.74, 0.60, 0.62, 0.85),
    "PlumeTan": _srgb(0.82, 0.72, 0.52, 0.9),
    "GrassBlade": _srgb(0.48, 0.52, 0.30, 0.9),
    "PachysandraGreen": _srgb(0.18, 0.36, 0.14, 0.8),
    "IvyGreen": _srgb(0.10, 0.24, 0.10, 0.75),
    "MumOrange": _srgb(0.95, 0.52, 0.14, 0.8),
    "MumGold": _srgb(0.98, 0.78, 0.22, 0.8),
    "MumBurgundy": _srgb(0.58, 0.14, 0.22, 0.8),
    "MumLeaf": _srgb(0.18, 0.30, 0.14, 0.85),
    "PotTerracotta": _srgb(0.70, 0.38, 0.24, 0.85),
    # Chalk (soft, dusty colors that show up on concrete)
    "ChalkPink": _srgb(0.98, 0.62, 0.80, 1.0),
    "ChalkBlue": _srgb(0.52, 0.80, 0.98, 1.0),
    "ChalkYellow": _srgb(0.99, 0.92, 0.48, 1.0),
    "ChalkWhite": _srgb(0.97, 0.97, 0.95, 1.0),
    "ChalkPurple": _srgb(0.76, 0.62, 0.96, 1.0),
    "ChalkGreen": _srgb(0.58, 0.92, 0.58, 1.0),
    "ChalkOrange": _srgb(0.99, 0.70, 0.42, 1.0),
    "ChalkRed": _srgb(0.96, 0.44, 0.44, 1.0),
    # Toys
    "BikeBlue": _srgb(0.18, 0.48, 0.90, 0.4, 0.2),
    "BikePurple": _srgb(0.58, 0.36, 0.86, 0.4, 0.2),
    "WagonRed": _srgb(0.80, 0.10, 0.10, 0.45),
    "PlasticYellow": _srgb(0.98, 0.80, 0.16, 0.5),
    "PlasticRed": _srgb(0.88, 0.16, 0.14, 0.5),
    "PlasticBlue": _srgb(0.16, 0.42, 0.86, 0.5),
    "BallRed": _srgb(0.86, 0.18, 0.16, 0.6),
    "BallWhite": _srgb(0.94, 0.94, 0.92, 0.6),
    "BallBlack": _srgb(0.10, 0.10, 0.11, 0.6),
    "DeckWood": _srgb(0.62, 0.44, 0.26, 0.7),
    "DeckGraphic": _srgb(0.20, 0.70, 0.62, 0.6),
    "BucketPink": _srgb(0.96, 0.50, 0.70, 0.5),
    # Fall leaves on top of grass and concrete
    "FallenGold": _srgb(0.86, 0.62, 0.18, 0.9),
    "FallenOrange": _srgb(0.84, 0.42, 0.12, 0.9),
    "FallenRed": _srgb(0.66, 0.20, 0.10, 0.9),
    "FallenBrown": _srgb(0.48, 0.30, 0.14, 0.95),
    "FallenTan": _srgb(0.70, 0.54, 0.32, 0.95),
})
DOUBLE_SIDED.update({"FallenGold", "FallenOrange", "FallenRed", "FallenBrown", "FallenTan",
                     "HostaGreen", "HostaBlue", "HostaCream", "FernGreen", "GrassBlade",
                     "PlumeTan", "LiriopeGreen"})

FALLEN = ("FallenGold", "FallenOrange", "FallenRed", "FallenBrown", "FallenTan", "FallenGold", "FallenOrange")
CHALK = ("ChalkPink", "ChalkBlue", "ChalkYellow", "ChalkWhite", "ChalkPurple", "ChalkGreen", "ChalkOrange")
CHALK_Z = 0.004  # chalk sits just above the concrete, so it never flickers


# --- Little helpers -----------------------------------------------------------

def _leaf(p, r, x, y, z, s, mat, tilt=12):
    """One fallen leaf: a flat diamond."""
    xf = at(x, y, z, rx=r.uniform(-tilt, tilt), ry=r.uniform(-tilt, tilt), rz=r.uniform(0, 360))
    corners = [p.bm.verts.new(xf @ Vector(c)) for c in
               ((0, -s, 0), (s * 0.55, 0, 0), (0, s, 0), (-s * 0.55, 0, 0))]
    p._add([p.bm.faces.new(corners)], mat)


def _blob(r, cx, cy, rx, ry, k=10, wobble=0.12):
    """A lumpy oval outline (counter-clockwise)."""
    pts = []
    for i in range(k):
        a = 2 * math.pi * i / k
        w = 1 + r.uniform(-wobble, wobble)
        pts.append((cx + math.cos(a) * rx * w, cy + math.sin(a) * ry * w))
    return pts


def _mulch_bed(p, r, outline, mats=("MulchDark", "MulchChip"), chips=60, height=0.05):
    """A low mound of mulch with wood chips on top, in this outline."""
    p.prism(outline, height, mats[0])
    xs = [q[0] for q in outline]
    ys = [q[1] for q in outline]
    cx, cy = sum(xs) / len(xs), sum(ys) / len(ys)
    rx = (max(xs) - min(xs)) / 2 * 0.85
    ry = (max(ys) - min(ys)) / 2 * 0.85
    for i in range(chips):
        a = r.uniform(0, 2 * math.pi)
        d = math.sqrt(r.uniform(0, 1))
        x = cx + math.cos(a) * rx * d
        y = cy + math.sin(a) * ry * d
        p.block((r.uniform(0.05, 0.09), r.uniform(0.025, 0.04), 0.012), mats[1],
                at(x, y, height + 0.002, rz=r.uniform(0, 180)))


def _stroke(p, a, b, w, mat, z=CHALK_Z):
    """A chalk line from a to b (flat on the ground)."""
    a, b = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
    d = b - a
    if d.length < 0.001:
        return
    ang = math.degrees(math.atan2(d.y, d.x))
    mid = (a + b) / 2
    p.block((d.length + w * 0.6, w, 0.002), mat, at(mid.x, mid.y, z, rz=ang))


def _poly(p, pts, w, mat, closed=False):
    for i in range(len(pts) - (0 if closed else 1)):
        _stroke(p, pts[i], pts[(i + 1) % len(pts)], w, mat)


def _circle(p, cx, cy, rad, w, mat, k=14, a0=0.0, a1=360.0):
    pts = []
    steps = max(3, int(k * (a1 - a0) / 360.0))
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        pts.append((cx + math.cos(a) * rad, cy + math.sin(a) * rad))
    _poly(p, pts, w, mat)


def _disc(p, cx, cy, rad, mat, k=12):
    pts = [(cx + math.cos(2 * math.pi * i / k) * rad, cy + math.sin(2 * math.pi * i / k) * rad) for i in range(k)]
    p.prism(pts, 0.002, mat, at(0, 0, CHALK_Z - 0.001))


def _chalk_text(p, body, size, mat, x, y, turn=0.0):
    p.text(body, size, mat, at(x, y, CHALK_Z - 0.003, rz=turn), depth=0.002)


def _heart(p, cx, cy, s, mat, turn=0.0):
    pts = []
    for i in range(17):
        t = 2 * math.pi * i / 16
        hx = 16 * math.sin(t) ** 3
        hy = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        c, s_ = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        x, y = hx * s / 16, hy * s / 16
        pts.append((cx + x * c - y * s_, cy + x * s_ + y * c))
    _poly(p, pts, 0.035, mat)


def _star(p, cx, cy, s, mat, turn=0.0):
    pts = []
    for i in range(10):
        a = math.radians(90 + turn + i * 36)
        rr = s if i % 2 == 0 else s * 0.42
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    _poly(p, pts, 0.03, mat, closed=True)


def _flower(p, cx, cy, s, petal_mat, mid_mat, stem=True):
    for k in range(6):
        a = 2 * math.pi * k / 6
        _circle(p, cx + math.cos(a) * s * 0.55, cy + math.sin(a) * s * 0.55, s * 0.35, 0.025, petal_mat, k=9)
    _disc(p, cx, cy, s * 0.28, mid_mat, k=8)
    if stem:
        _stroke(p, (cx, cy - s * 0.9), (cx, cy - s * 3.2), 0.03, "ChalkGreen")
        _stroke(p, (cx, cy - s * 2.2), (cx + s * 0.8, cy - s * 1.7), 0.03, "ChalkGreen")


def _stick_kid(p, cx, cy, s, mat, hair=None):
    _circle(p, cx, cy + s * 0.75, s * 0.22, 0.03, mat, k=10)
    _stroke(p, (cx, cy + s * 0.53), (cx, cy - s * 0.1), 0.03, mat)
    _stroke(p, (cx - s * 0.35, cy + s * 0.35), (cx + s * 0.35, cy + s * 0.35), 0.03, mat)
    _stroke(p, (cx, cy - s * 0.1), (cx - s * 0.25, cy - s * 0.6), 0.03, mat)
    _stroke(p, (cx, cy - s * 0.1), (cx + s * 0.25, cy - s * 0.6), 0.03, mat)
    if hair:
        for k in range(4):
            a = math.radians(40 + k * 33)
            _stroke(p, (cx + math.cos(a) * s * 0.22, cy + s * 0.75 + math.sin(a) * s * 0.22),
                    (cx + math.cos(a) * s * 0.36, cy + s * 0.75 + math.sin(a) * s * 0.36), 0.025, hair)


# --- Mulch beds -----------------------------------------------------------------

@model("mulch_ring", G, "Round bed of dark mulch (2.6 m across) for under a yard tree. Flat: no collision.")
def mulch_ring(m):
    p = m.root
    r = m.rand
    _mulch_bed(p, r, _blob(r, 0, 0, 1.3, 1.3, k=14, wobble=0.06), chips=90)
    return m


@model("mulch_ring_hostas", G, "Mulch ring (3 m) with hostas and a lilyturf edge around a yard tree. Low: no collision.")
def mulch_ring_hostas(m):
    p = m.root
    r = m.rand
    _mulch_bed(p, r, _blob(r, 0, 0, 1.5, 1.5, k=16, wobble=0.05), chips=90)
    for k in range(5):
        a = 2 * math.pi * k / 5 + r.uniform(-0.2, 0.2)
        _hosta(p, r, math.cos(a) * 0.95, math.sin(a) * 0.95, 0.05, size=r.uniform(0.85, 1.05))
    for k in range(14):
        a = 2 * math.pi * k / 14
        _tuft(p, r, math.cos(a) * 1.38, math.sin(a) * 1.38, 0.05, 0.18, "LiriopeGreen")
    return m


@model("mulch_strip_bed", G, "Long oval of mulch (2.4 x 1.0 m) for a street tree in the grass strip. Lay it along the street. Flat: no collision.")
def mulch_strip_bed(m):
    p = m.root
    r = m.rand
    _mulch_bed(p, r, _blob(r, 0, 0, 1.2, 0.5, k=14, wobble=0.05), chips=55, height=0.04)
    return m


@model("mulch_strip_bed_liriope", G, "Mulch oval for a street tree with lilyturf tufts around its edge.")
def mulch_strip_bed_liriope(m):
    p = m.root
    r = m.rand
    _mulch_bed(p, r, _blob(r, 0, 0, 1.25, 0.52, k=14, wobble=0.05), chips=55, height=0.04)
    for k in range(12):
        a = 2 * math.pi * k / 12
        _tuft(p, r, math.cos(a) * 1.1, math.sin(a) * 0.42, 0.04, 0.16, "LiriopeGreen", berries=True)
    return m


# --- Plantings -------------------------------------------------------------------

def _hosta(p, r, x, y, z, size=1.0, mats=None):
    mats = mats or r.choice((("HostaGreen", "HostaCream"), ("HostaBlue", "HostaBlue"), ("HostaGreen", "HostaGreen")))
    for k in range(9):
        a = 360.0 * k / 9 + r.uniform(-15, 15)
        lift = r.uniform(30, 50)
        # A leaf: a flat oval leaning out from the middle
        xf = at(x, y, z + 0.04 * size, rz=a) @ at(0, -0.16 * size, 0.06 * size, rx=lift)
        p.block((0.16 * size, 0.30 * size, 0.012), mats[k % 2], xf)
    p.ball((x, y, z + 0.08 * size), 0.12 * size, mats[0], scale=(1, 1, 0.7), detail=1)


def _tuft(p, r, x, y, z, h, mat, berries=False):
    for k in range(5):
        a = k * 72 + r.uniform(-20, 20)
        p.block((0.025, 0.012, h), mat, at(x, y, z + h * 0.45, rz=a) @ at(rx=r.uniform(18, 32)))
    if berries:
        p.block((0.02, 0.02, h * 0.6), "LiriopeBerry", at(x, y, z + h * 0.5, rz=r.uniform(0, 90)))


def _fern(p, r, x, y, z, size=1.0):
    for k in range(8):
        a = 360.0 * k / 8 + r.uniform(-12, 12)
        base = at(x, y, z, rz=a)
        # A frond in three arching pieces, narrowing out
        seg = [(0.0, 0.05, 55), (0.18, 0.2, 30), (0.34, 0.27, 5)]
        for i, (dy, dz, tilt) in enumerate(seg):
            w = (0.16 - i * 0.04) * size
            p.block((w, 0.2 * size, 0.01), "FernGreen", base @ at(0, -dy * size - 0.08 * size, dz * size, rx=tilt))


@model("hosta_clump", G, "A hosta: a low clump of big leaves (about 0.8 m across). Two greens, some with cream edges. No collision.")
def hosta_clump(m):
    _hosta(m.root, m.rand, 0, 0, 0, size=1.3, mats=("HostaGreen", "HostaCream"))
    return m


@model("fern_clump", G, "A fern clump with arching fronds (about 0.9 m). No collision.")
def fern_clump(m):
    _fern(m.root, m.rand, 0, 0, 0, size=1.3)
    return m


@model("liriope_edging", G, "2 m row of lilyturf: grassy tufts with purple berry spikes, for edging a bed or walk. No collision.")
def liriope_edging(m):
    p = m.root
    r = m.rand
    for i in range(11):
        _tuft(p, r, -1.0 + i * 0.2 + r.uniform(-0.03, 0.03), r.uniform(-0.04, 0.04), 0, r.uniform(0.2, 0.26),
              "LiriopeGreen", berries=i % 2 == 0)
    return m


@model("ornamental_grass", G, "Fountain grass clump (about 1 m tall) with tan plumes. No collision.")
def ornamental_grass(m):
    p = m.root
    r = m.rand
    for k in range(44):
        a = r.uniform(0, 360)
        lean = r.uniform(6, 40)
        h = r.uniform(0.5, 0.85)
        p.block((0.05, 0.012, h), "GrassBlade", at(0, 0, 0, rz=a) @ at(0, 0, h * 0.45, rx=lean))
    for k in range(14):
        a = r.uniform(0, 360)
        lean = r.uniform(16, 42)
        xf = at(0, 0, 0, rz=a) @ at(rx=lean) @ at(0, 0, 0.85)
        p.block((0.05, 0.05, 0.28), "PlumeTan", xf)
    return m


@model("azalea_bush", G, "Low wide azalea (1.4 x 0.7 m), layered dark green mounds, for under windows. Solid.")
def azalea_bush(m):
    p = m.root
    r = m.rand
    for k in range(6):
        x = r.uniform(-0.45, 0.45)
        y = r.uniform(-0.25, 0.25)
        p.dome((x, y, 0), 1.0, "AzaleaGreen" if k % 2 else "AzaleaLight",
               scale=(r.uniform(0.35, 0.5), r.uniform(0.3, 0.42), r.uniform(0.42, 0.62)), detail=1)
    return m


@model("hydrangea_bush", G, "Hydrangea (1.3 m) with big round flower heads in cream and old pink. Solid.")
def hydrangea_bush(m):
    p = m.root
    r = m.rand
    for k in range(5):
        p.dome((r.uniform(-0.3, 0.3), r.uniform(-0.25, 0.25), 0), 1.0, "HydrangeaLeaf",
               scale=(r.uniform(0.4, 0.55), r.uniform(0.35, 0.5), r.uniform(0.7, 0.95)), detail=1)
    for k in range(11):
        a = r.uniform(0, 2 * math.pi)
        rr = r.uniform(0.1, 0.38)
        z = 0.88 - rr * 0.7 + r.uniform(-0.05, 0.03)  # sitting in the leaves, not floating
        p.ball((math.cos(a) * rr, math.sin(a) * rr * 0.8, z), r.uniform(0.11, 0.15),
               "HydrangeaBloom" if k % 3 else "HydrangeaBloom2", detail=1)
    return m


@model("boxwood_ball", G, "A small round clipped boxwood (0.6 m). Solid.")
def boxwood_ball(m):
    p = m.root
    p.ball((0, 0, 0.3), 0.33, "BoxwoodGreen", scale=(1, 1, 0.9), detail=2)
    return m


@model("pachysandra_patch", G, "2 x 1.4 m patch of low evergreen groundcover under trees. Flat enough to ride over: no collision.")
def pachysandra_patch(m):
    p = m.root
    r = m.rand
    p.prism(_blob(r, 0, 0, 1.0, 0.7, k=12), 0.03, "MulchDark")
    for i in range(40):
        a = r.uniform(0, 2 * math.pi)
        d = math.sqrt(r.uniform(0, 1))
        x, y = math.cos(a) * 0.9 * d, math.sin(a) * 0.62 * d
        p.dome((x, y, 0.02), 1.0, "PachysandraGreen" if i % 3 else "IvyGreen",
               scale=(r.uniform(0.12, 0.2), r.uniform(0.12, 0.2), r.uniform(0.08, 0.14)), detail=1)
    return m


@model("mums_fall", G, "Three round fall mums (orange, gold and burgundy), two in clay pots. Autumn porch and yard flowers. No collision.")
def mums_fall(m):
    p = m.root
    r = m.rand
    spots = [(-0.45, 0.0, "MumOrange", True), (0.05, 0.12, "MumGold", False), (0.5, -0.05, "MumBurgundy", True)]
    for x, y, mat, pot in spots:
        z = 0.0
        if pot:
            p.cylinder((x, y, 0), 0.17, 0.26, "PotTerracotta", segments=10, radius_top=0.21)
            z = 0.24
        p.dome((x, y, z), 0.26, "MumLeaf", scale=(1, 1, 0.7), detail=1)
        p.dome((x, y, z + 0.03), 0.25, mat, scale=(1, 1, 0.72), detail=2)
    return m


@model("foundation_bed", G, "4 x 1.3 m mulch bed for along the front of a house: boxwoods, an azalea, hostas and a lilyturf edge. Back edge is +Y (against the house).")
def foundation_bed(m):
    p = m.root
    r = m.rand
    w, d = 4.0, 1.3
    p.prism([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], 0.05, "MulchDark")
    for i in range(70):
        p.block((r.uniform(0.05, 0.08), 0.03, 0.012), "MulchChip",
                at(r.uniform(-w / 2 + 0.1, w / 2 - 0.1), r.uniform(-d / 2 + 0.1, d / 2 - 0.1), 0.052, rz=r.uniform(0, 180)))
    p.box((-w / 2, -d / 2 - 0.04, 0), (w / 2, -d / 2, 0.08), "BedEdge")
    # Back row: boxwoods with an azalea in the middle
    for x in (-1.5, -0.75, 0.75, 1.5):
        p.ball((x, 0.25, 0.32), 0.33, "BoxwoodGreen", scale=(1, 1, 0.9), detail=2)
    p.dome((0, 0.2, 0.05), 1.0, "AzaleaGreen", scale=(0.55, 0.38, 0.62), detail=1)
    # Front row: hostas and a lilyturf edge
    for x in (-1.1, 0.0, 1.1):
        _hosta(p, r, x, -0.25, 0.05, size=0.85)
    for i in range(14):
        _tuft(p, r, -1.85 + i * 0.285, -0.55, 0.05, 0.18, "LiriopeGreen", berries=i % 3 == 0)
    return m


@model("foundation_bed_small", G, "2 x 1.2 m mulch bed for beside a front walk or porch: a hydrangea, a fern and a hosta. Back edge is +Y.")
def foundation_bed_small(m):
    p = m.root
    r = m.rand
    w, d = 2.0, 1.2
    p.prism([(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)], 0.05, "MulchDark")
    for i in range(35):
        p.block((r.uniform(0.05, 0.08), 0.03, 0.012), "MulchChip",
                at(r.uniform(-w / 2 + 0.1, w / 2 - 0.1), r.uniform(-d / 2 + 0.1, d / 2 - 0.1), 0.052, rz=r.uniform(0, 180)))
    p.box((-w / 2, -d / 2 - 0.04, 0), (w / 2, -d / 2, 0.08), "BedEdge")
    for k in range(4):
        p.dome((0.35 + r.uniform(-0.2, 0.2), 0.2 + r.uniform(-0.1, 0.1), 0.05), 1.0, "HydrangeaLeaf",
               scale=(0.42, 0.36, 0.75), detail=1)
    for k in range(7):
        a = r.uniform(0, 2 * math.pi)
        p.ball((0.35 + math.cos(a) * 0.3, 0.2 + math.sin(a) * 0.22, r.uniform(0.55, 0.8)), 0.12,
               "HydrangeaBloom" if k % 3 else "HydrangeaBloom2", detail=1)
    _fern(p, r, -0.55, 0.15, 0.05, size=0.9)
    _hosta(p, r, -0.2, -0.3, 0.05, size=0.75)
    return m


# --- Fall leaves --------------------------------------------------------------------

@model("leaf_strip_cover", G, "4 x 1.3 m of fallen leaves for the grass strip: thick along the curb side (-Y) and thinning toward the sidewalk. Autumn only. No collision.")
def leaf_strip_cover(m):
    p = m.root
    r = m.rand
    for i in range(240):
        x = r.uniform(-2.0, 2.0)
        y = -0.65 + 1.3 * (r.random() ** 1.8)  # piles up against the curb
        _leaf(p, r, x, y, r.uniform(0.005, 0.025), r.uniform(0.07, 0.12), r.choice(FALLEN))
    # A few low heaps where the wind left them
    for k in range(3):
        x = r.uniform(-1.6, 1.6)
        p.dome((x, -0.45, 0), 1.0, r.choice(("FallenBrown", "FallenOrange", "FallenTan")),
               scale=(r.uniform(0.3, 0.5), r.uniform(0.18, 0.26), r.uniform(0.035, 0.06)), detail=1)
        for i in range(18):
            _leaf(p, r, x + r.uniform(-0.35, 0.35), -0.45 + r.uniform(-0.15, 0.15), r.uniform(0.03, 0.06),
                  r.uniform(0.07, 0.11), r.choice(FALLEN), tilt=25)
    return m


@model("leaf_gutter", G, "4 m line of leaves in the gutter, packed against the curb (+Y side). Autumn only. No collision.")
def leaf_gutter(m):
    p = m.root
    r = m.rand
    x = -1.9
    while x < 1.9:
        rx = r.uniform(0.25, 0.5)
        p.dome((x, 0.08, 0), 1.0, r.choice(("FallenBrown", "FallenTan", "FallenOrange", "FallenBrown")),
               scale=(rx, r.uniform(0.12, 0.2), r.uniform(0.03, 0.06)), detail=1)
        x += rx * r.uniform(1.0, 1.8)
    for i in range(150):
        lx = r.uniform(-2.0, 2.0)
        ly = 0.2 - 0.6 * (r.random() ** 1.6)
        _leaf(p, r, lx, ly, r.uniform(0.006, 0.05), r.uniform(0.07, 0.11), r.choice(FALLEN), tilt=20)
    return m


@model("leaf_sidewalk", G, "4 x 1.5 m of loose leaves blown across a sidewalk. Autumn only. No collision.")
def leaf_sidewalk(m):
    p = m.root
    r = m.rand
    for i in range(70):
        x = r.uniform(-2.0, 2.0)
        y = r.uniform(-0.75, 0.75)
        _leaf(p, r, x, y, r.uniform(0.004, 0.012), r.uniform(0.07, 0.11), r.choice(FALLEN), tilt=6)
    return m


@model("leaf_lawn_drift", G, "3 x 2 m of leaves on a lawn under a tree, thicker in the middle. Autumn only. No collision.")
def leaf_lawn_drift(m):
    p = m.root
    r = m.rand
    for i in range(200):
        a = r.uniform(0, 2 * math.pi)
        d = r.random() ** 0.8
        _leaf(p, r, math.cos(a) * 1.5 * d, math.sin(a) * 1.0 * d, r.uniform(0.005, 0.03),
              r.uniform(0.07, 0.12), r.choice(FALLEN))
    return m


# --- Things kids leave out -----------------------------------------------------------

def _drop_part(m, part_name, rotation):
    """Tip a whole part over (turn it around its pivot on the ground)."""
    for c in m.root.children:
        if c.name == part_name:
            c.rotation = rotation
            return c
    return None


def _bike_on_side(m, frame_mat):
    kid_bike(m, frame_mat)
    # Lying on its right side, resting on the handlebar and a pedal. The
    # props/ scene lifts it so it sits on the ground.
    _drop_part(m, "Bike", (0.0, 72.0, 0.0))


@model("bike_lying_green", G, "A kid's green bike dropped on its side in the grass. No collision.")
def bike_lying_green(m):
    _bike_on_side(m, "BikeGreen")
    return m


@model("bike_lying_purple", G, "A kid's purple bike dropped on its side.")
def bike_lying_purple(m):
    _bike_on_side(m, "BikePurple")
    return m


@model("bike_kickstand_blue", G, "A kid's blue bike standing on its kickstand, leaning a little.")
def bike_kickstand_blue(m):
    kid_bike(m, "BikeBlue")
    bike = _drop_part(m, "Bike", (0.0, 9.0, 0.0))
    # The kickstand, reaching from behind the pedals down to the ground on the
    # left (it ends on the ground once the bike leans).
    _tube(bike, (0.04, 0.12, 0.2), (0.2, 0.3, 0.032), 0.012, "MetalGrey")
    return m


@model("scooter_lying_pink", G, "A pink kick scooter tipped over on the ground.")
def scooter_lying_pink(m):
    scooter(m, "ScooterPink", 0.72, False)
    _drop_part(m, "Scooter", (0.0, 78.0, 0.0))
    return m


@model("pull_cart_red", G, "Little red pull wagon with its handle down.")
def pull_cart_red(m):
    p = m.root
    p.rounded_box((-0.3, -0.45, 0.16), (0.3, 0.45, 0.34), "WagonRed", bevel=0.02)
    p.box((-0.26, -0.41, 0.2), (0.26, 0.41, 0.345), "BallBlack")  # inside (dark)
    p.box((-0.25, -0.4, 0.2), (0.25, 0.4, 0.205), "WagonRed")
    for y in (-0.32, 0.32):
        _tube(p, (-0.32, y, 0.09), (0.32, y, 0.09), 0.012, "MetalGrey")
        for x in (-0.31, 0.31):
            _wheel(p, (x, y, 0.09), 0.09, mat_tire="BallBlack", mat_rim="BallWhite", width=0.05, hub=True)
    _tube(p, (0, -0.45, 0.12), (0.05, -1.15, 0.02), 0.014, "BallBlack")
    p.box((-0.08, -1.2, 0.0), (0.12, -1.14, 0.04), "BallBlack")
    return m


@model("trike_bigwheel", G, "Low plastic big-wheel trike: a big red front wheel, yellow seat, blue back wheels.")
def trike_bigwheel(m):
    p = m.root
    _wheel(p, (0, -0.42, 0.22), 0.22, mat_tire="BallBlack", mat_rim="PlasticRed", width=0.09)
    p.cylinder((0, 0, 0), 0.19, 0.09, "PlasticRed", segments=12, xf=at(0, -0.42, 0.22, ry=90) @ at(0, 0, -0.045))
    p.rounded_box((-0.12, -0.38, 0.12), (0.12, 0.35, 0.2), "PlasticRed", bevel=0.03)
    p.rounded_box((-0.16, 0.05, 0.18), (0.16, 0.32, 0.26), "PlasticYellow", bevel=0.03)
    p.rounded_box((-0.15, 0.26, 0.2), (0.15, 0.32, 0.44), "PlasticYellow", bevel=0.03)
    for x in (-0.26, 0.26):
        _wheel(p, (x, 0.3, 0.1), 0.1, mat_tire="PlasticBlue", mat_rim="PlasticBlue", width=0.05, hub=False)
    _tube(p, (0, -0.42, 0.22), (0, -0.33, 0.55), 0.025, "PlasticRed")
    _tube(p, (-0.2, -0.3, 0.56), (0.2, -0.3, 0.56), 0.02, "PlasticYellow")
    return m


@model("skateboard", G, "A skateboard lying on the ground.")
def skateboard(m):
    p = m.root
    p.rounded_box((-0.1, -0.4, 0.07), (0.1, 0.4, 0.085), "DeckWood", bevel=0.01)
    p.box((-0.085, -0.25, 0.085), (0.085, 0.25, 0.087), "DeckGraphic")
    for y in (-0.27, 0.27):
        p.box((-0.07, y - 0.02, 0.045), (0.07, y + 0.02, 0.07), "MetalGrey")
        for x in (-0.075, 0.075):
            p.cylinder((0, 0, -0.015), 0.028, 0.03, "BallWhite", segments=8, xf=at(x, y, 0.028, ry=90))
    return m


@model("ball_kick_red", G, "A red rubber playground ball.")
def ball_kick_red(m):
    m.root.ball((0, 0, 0.13), 0.13, "BallRed", detail=2)
    return m


@model("ball_soccer", G, "A soccer ball.")
def ball_soccer(m):
    p = m.root
    p.ball((0, 0, 0.11), 0.11, "BallWhite", detail=2)
    for k in range(6):
        a = 2 * math.pi * k / 6
        d = (math.cos(a) * 0.11, math.sin(a) * 0.11, 0.11 + (0.05 if k % 2 else -0.05))
        v = Vector(d) - Vector((0, 0, 0.11))
        v.normalize()
        c = Vector((0, 0, 0.11)) + v * 0.103
        p.ball(tuple(c), 0.032, "BallBlack", detail=1)
    p.ball((0, 0, 0.215), 0.032, "BallBlack", detail=1)
    return m


@model("chalk_bucket", G, "A pink bucket of sidewalk chalk, with a few sticks spilled out.")
def chalk_bucket(m):
    p = m.root
    r = m.rand
    p.cylinder((0, 0, 0), 0.09, 0.15, "BucketPink", segments=10, radius_top=0.11)
    for k in range(5):
        p.cylinder((0, 0, 0), 0.018, 0.1, CHALK[k], segments=6,
                   xf=at(r.uniform(-0.04, 0.04), r.uniform(-0.04, 0.04), 0.1, rx=r.uniform(-15, 15), ry=r.uniform(-15, 15)))
    for k in range(4):
        p.cylinder((0, 0, -0.05), 0.018, 0.1, CHALK[(k + 2) % 7], segments=6,
                   xf=at(r.uniform(-0.35, 0.35), r.uniform(-0.4, -0.15), 0.018, rx=90, rz=r.uniform(0, 180)))
    return m


# --- Chalk drawings (flat, on sidewalks and driveways) -----------------------------------

@model("chalk_hopscotch", G, "Chalk hopscotch (0.9 x 3.3 m) with numbers, drawn along a sidewalk. Its length runs along Y. Flat: no collision.")
def chalk_hopscotch(m):
    p = m.root
    s = 0.42
    rows = [1, 1, 2, 1, 2, 1]
    y = -1.6
    n = 1
    cols = ["ChalkWhite", "ChalkYellow", "ChalkPink", "ChalkBlue", "ChalkWhite", "ChalkPurple"]
    for i, k in enumerate(rows):
        x0 = -s * k / 2
        for j in range(k):
            x = x0 + j * s
            _poly(p, [(x, y), (x + s, y), (x + s, y + s), (x, y + s)], 0.035, cols[i], closed=True)
            _chalk_text(p, str(n), 0.24, "ChalkWhite" if cols[i] != "ChalkWhite" else "ChalkPink",
                        x + s / 2, y + s / 2)
            n += 1
        y += s
    _circle(p, 0, y, s * 0.55, 0.035, "ChalkOrange", k=12, a0=0, a1=180)
    _stroke(p, (-s * 0.55, y), (s * 0.55, y), 0.035, "ChalkOrange")
    return m


@model("chalk_sun_flowers", G, "Chalk drawings (1.4 x 2.4 m): a big sun, flowers, a heart and two stick kids. Flat: no collision.")
def chalk_sun_flowers(m):
    p = m.root
    r = m.rand
    _circle(p, 0.15, 0.6, 0.3, 0.04, "ChalkYellow", k=16)
    for k in range(12):
        a = 2 * math.pi * k / 12
        _stroke(p, (0.15 + math.cos(a) * 0.4, 0.6 + math.sin(a) * 0.4),
                (0.15 + math.cos(a) * 0.58, 0.6 + math.sin(a) * 0.58), 0.035, "ChalkOrange")
    _disc(p, 0.05, 0.67, 0.035, "ChalkBlue", k=6)
    _disc(p, 0.25, 0.67, 0.035, "ChalkBlue", k=6)
    _circle(p, 0.15, 0.6, 0.16, 0.03, "ChalkPink", k=10, a0=200, a1=340)
    _flower(p, -0.4, -0.1, 0.13, "ChalkPink", "ChalkYellow")
    _flower(p, 0.45, -0.25, 0.11, "ChalkPurple", "ChalkOrange")
    _heart(p, -0.35, 0.85, 0.16, "ChalkRed", turn=-12)
    _stick_kid(p, 0.0, -0.75, 0.38, "ChalkBlue")
    _stick_kid(p, 0.35, -0.8, 0.32, "ChalkPink", hair="ChalkYellow")
    return m


@model("chalk_rainbow", G, "Chalk rainbow with clouds and stars (1.4 x 1.8 m). Flat: no collision.")
def chalk_rainbow(m):
    p = m.root
    bands = ["ChalkRed", "ChalkOrange", "ChalkYellow", "ChalkGreen", "ChalkBlue", "ChalkPurple"]
    for i, c in enumerate(bands):
        rad = 0.62 - i * 0.065
        _circle(p, 0, -0.25, rad, 0.06, c, k=22, a0=0, a1=180)
    for cx in (-0.6, 0.6):
        for dx, dy, rr in ((-0.1, 0, 0.1), (0.05, 0.05, 0.13), (0.18, -0.01, 0.09)):
            _circle(p, cx + dx, -0.28 + dy, rr, 0.03, "ChalkWhite", k=10)
    _star(p, -0.45, 0.6, 0.12, "ChalkYellow", turn=8)
    _star(p, 0.5, 0.55, 0.09, "ChalkPink", turn=-14)
    _star(p, 0.05, 0.75, 0.07, "ChalkBlue")
    _heart(p, 0.0, -0.65, 0.12, "ChalkPink")
    return m


@model("chalk_bike_track", G, "Chalk race track for bikes (2.6 x 4.4 m), the kind kids draw on a driveway: a winding loop with dashes, arrows, a START line and a STOP. Flat: no collision.")
def chalk_bike_track(m):
    p = m.root
    r = m.rand
    # The loop: a rounded rectangle with a wiggle, two lines (the lane edges)
    def loop(rad_x, rad_y, k=32):
        pts = []
        for i in range(k):
            a = 2 * math.pi * i / k
            wig = 1 + 0.08 * math.sin(3 * a)
            pts.append((math.cos(a) * rad_x * wig, math.sin(a) * rad_y * wig))
        return pts
    _poly(p, loop(1.2, 2.05), 0.04, "ChalkBlue", closed=True)
    _poly(p, loop(0.62, 1.4), 0.04, "ChalkBlue", closed=True)
    mid = loop(0.91, 1.72, k=40)
    for i in range(0, 40, 2):
        _stroke(p, mid[i], mid[(i + 1) % 40], 0.03, "ChalkYellow")
    # START line (checkered) across the lane on the right side
    for k in range(6):
        y = -0.09 if k % 2 == 0 else 0.0
        _disc(p, 0.66 + k * 0.095, y + 0.045, 0.045, "ChalkWhite", k=4)
    _chalk_text(p, "START", 0.2, "ChalkWhite", 0.9, -0.3, turn=90)
    # Arrows along the lane
    for a in (60, 150, 240, 320):
        t = math.radians(a)
        x, y = math.cos(t) * 0.91, math.sin(t) * 1.72
        d = math.degrees(math.atan2(math.cos(t) * 1.72, -math.sin(t) * 0.91))
        tip = (x + math.cos(math.radians(d)) * 0.15, y + math.sin(math.radians(d)) * 0.15)
        _stroke(p, (x, y), tip, 0.035, "ChalkPink")
        for s in (-140, 140):
            _stroke(p, tip, (tip[0] + math.cos(math.radians(d + s)) * 0.12, tip[1] + math.sin(math.radians(d + s)) * 0.12), 0.035, "ChalkPink")
    # A STOP sign in the middle and a smiley
    pts = [(math.cos(math.radians(22.5 + 45 * i)) * 0.25, 0.55 + math.sin(math.radians(22.5 + 45 * i)) * 0.25) for i in range(8)]
    _poly(p, pts, 0.04, "ChalkRed", closed=True)
    _chalk_text(p, "STOP", 0.13, "ChalkRed", 0, 0.55, turn=180)
    _circle(p, 0, -0.55, 0.22, 0.035, "ChalkYellow", k=14)
    _disc(p, -0.07, -0.5, 0.025, "ChalkYellow", k=6)
    _disc(p, 0.07, -0.5, 0.025, "ChalkYellow", k=6)
    _circle(p, 0, -0.55, 0.13, 0.03, "ChalkYellow", k=10, a0=200, a1=340)
    return m


@model("chalk_doodles", G, "Small chalk doodles (1.3 x 1.4 m): a name, hearts, a star, a cat face and a squiggle. Flat: no collision.")
def chalk_doodles(m):
    p = m.root
    _chalk_text(p, "HI!", 0.32, "ChalkPurple", 0.0, 0.42)
    _heart(p, -0.45, 0.4, 0.12, "ChalkPink", turn=15)
    _heart(p, 0.48, 0.45, 0.1, "ChalkRed", turn=-20)
    _star(p, 0.35, -0.05, 0.14, "ChalkYellow", turn=10)
    # A cat face
    _circle(p, -0.3, -0.15, 0.2, 0.03, "ChalkOrange", k=14)
    _poly(p, [(-0.47, -0.05), (-0.45, 0.13), (-0.36, 0.02)], 0.03, "ChalkOrange")
    _poly(p, [(-0.13, -0.05), (-0.15, 0.13), (-0.24, 0.02)], 0.03, "ChalkOrange")
    _disc(p, -0.37, -0.1, 0.022, "ChalkGreen", k=6)
    _disc(p, -0.23, -0.1, 0.022, "ChalkGreen", k=6)
    for s in (-1, 1):
        _stroke(p, (-0.3 + s * 0.08, -0.2), (-0.3 + s * 0.3, -0.17), 0.02, "ChalkWhite")
    # A squiggle
    pts = [(-0.55 + i * 0.1, -0.55 + 0.06 * math.sin(i * 1.3)) for i in range(12)]
    _poly(p, pts, 0.035, "ChalkBlue")
    return m


# --- Driveway and walk pieces -----------------------------------------------------------

@model("concrete_slab", G, "A plain 1 x 1 m concrete slab, 0.25 m thick (top at 0.15). The yard dresser stretches it to join driveways and front walks to the sidewalk.")
def concrete_slab(m):
    p = m.root
    p.box((-0.5, -0.5, -0.1), (0.5, 0.5, 0.15), "Concrete")
    return m
