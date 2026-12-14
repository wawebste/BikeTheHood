"""Road tiles for the 16 m road grid, with a grass strip (a "devil strip")
between the curb and the sidewalk, like the street in the reference photo.

Every tile is 16 x 16 m, made at full size (the props/ scenes don't stretch
them). Across a road, from the middle out:

    0    .. 5.0    asphalt (10 m wide road), top at 0.05
    5.0  .. 5.15   concrete curb, top at 0.17
    5.15 .. 6.45   grass strip for street trees, mailboxes and poles, top at 0.15
    6.45 .. 8.0    sidewalk, top at 0.17, with a seam every 1.6 m

The road is wide enough for two of the (1.3x size) cars to pass each other
with a third one parked at the curb: a 2.6 m parking lane and two 3.7 m lanes.

The tiles keep the same openings as the old ones, so levels built with them
still line up: road_straight runs along Blender Y (Godot Z), road_corner
opens to -Y and +X, road_t_junction to +Y, -Y and +X, road_cross to all four
sides. Seen from above, the strip and the sidewalk wrap around the corners.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
"""

import math

from . import model
from .kit import PALETTE

G = "roads"

ROAD = 5.0       # half the road's width
CURB = 5.15      # outer edge of the curb
STRIP = 6.45     # outer edge of the grass strip (where the sidewalk starts)
HALF = 8.0       # half the tile
SLAB = 1.6       # sidewalk slab length (10 slabs per tile, so seams line up)

ASPHALT_TOP, CURB_TOP, GRASS_TOP, WALK_TOP, BOTTOM = 0.05, 0.17, 0.15, 0.17, -0.05

PALETTE.update({
    # Same as the terrain's autumn grass (sRGB 0.56 0.55 0.32). The Season node
    # recolors it to match the terrain in every season.
    "DevilStripGrass": (0.274, 0.263, 0.084, 0.95, 0.0),
    "SlabJoint": (0.13, 0.12, 0.10, 0.95, 0.0),          # dark seam 0.40 0.38 0.35
    "SlabLight": (0.42, 0.40, 0.36, 0.85, 0.0),          # lighter slab 0.68 0.67 0.63
})

# Which sides of the tile the road goes out to
ARMS = {
    "straight": ("+y", "-y"),
    "corner": ("-y", "+x"),
    "t": ("+y", "-y", "+x"),
    "cross": ("+y", "-y", "+x", "-x"),
}


def _distance_to_road(x, y, arms):
    """How far (x, y) is from the asphalt."""
    def to_rect(x0, x1, y0, y1):
        dx = max(x0 - x, 0.0, x - x1)
        dy = max(y0 - y, 0.0, y - y1)
        return math.hypot(dx, dy)
    rects = [(-ROAD, ROAD, -ROAD, ROAD)]
    for a in arms:
        rects.append({
            "+y": (-ROAD, ROAD, 0, HALF), "-y": (-ROAD, ROAD, -HALF, 0),
            "+x": (0, HALF, -ROAD, ROAD), "-x": (-HALF, 0, -ROAD, ROAD),
        }[a])
    return min(to_rect(*r) for r in rects)


def _tile(m, kind):
    """Lay the tile out on a grid whose lines fall on every edge (road, curb,
    strip, sidewalk), so each cell is all one thing."""
    p = m.root
    r = m.rand
    arms = ARMS[kind]
    lines = [-HALF, -STRIP, -CURB, -ROAD, ROAD, CURB, STRIP, HALF]
    for i in range(len(lines) - 1):
        for j in range(len(lines) - 1):
            x0, x1, y0, y1 = lines[i], lines[i + 1], lines[j], lines[j + 1]
            d = _distance_to_road((x0 + x1) / 2, (y0 + y1) / 2, arms)
            if d < 0.01:
                p.box((x0, y0, BOTTOM), (x1, y1, ASPHALT_TOP), "Asphalt")
            elif d <= CURB - ROAD + 0.01:
                p.box((x0, y0, BOTTOM), (x1, y1, CURB_TOP), "Concrete")
            elif d <= STRIP - ROAD + 0.01:
                p.box((x0, y0, BOTTOM), (x1, y1, GRASS_TOP), "DevilStripGrass")
            else:
                p.box((x0, y0, BOTTOM), (x1, y1, WALK_TOP), "Concrete")
                _seams(p, r, x0, x1, y0, y1)
    return p


def _seams(p, r, x0, x1, y0, y1):
    """Dark seams between sidewalk slabs, and now and then a lighter slab."""
    along_y = (y1 - y0) >= (x1 - x0)
    a0, a1 = (y0, y1) if along_y else (x0, x1)
    if a1 - a0 < SLAB * 1.5:
        return  # a corner square: one big slab
    k = math.floor(a0 / SLAB + 1e-6)
    while k * SLAB < a1 - 0.01:
        s = k * SLAB
        nxt = (k + 1) * SLAB
        if s > a0 + 0.01 or abs(a0 + HALF) < 0.01:  # a seam at the slab's start
            lo, hi = s - 0.018, s + 0.018
            if along_y:
                p.box((x0, lo, WALK_TOP + 0.0005), (x1, hi, WALK_TOP + 0.0035), "SlabJoint")
            else:
                p.box((lo, y0, WALK_TOP + 0.0005), (hi, y1, WALK_TOP + 0.0035), "SlabJoint")
        if r.random() < 0.3:
            s0, s1 = max(s, a0) + 0.02, min(nxt, a1) - 0.02
            if along_y:
                p.box((x0 + 0.02, s0, WALK_TOP), (x1 - 0.02, s1, WALK_TOP + 0.002), "SlabLight")
            else:
                p.box((s0, y0 + 0.02, WALK_TOP), (s1, y1 - 0.02, WALK_TOP + 0.002), "SlabLight")
        k += 1


def _zebra(p, cx, cy, across_x):
    """Zebra stripes centered on (cx, cy). across_x: people walk along X."""
    stripe, gap, length = 0.45, 0.35, 2.2
    count = int((2 * ROAD - 0.8 + gap) // (stripe + gap))  # fill the road, 0.4 m from each curb
    total = count * stripe + (count - 1) * gap
    t = -total / 2
    for _ in range(count):
        if across_x:
            p.box((cx + t, cy - length / 2, ASPHALT_TOP), (cx + t + stripe, cy + length / 2, ASPHALT_TOP + 0.006), "CrosswalkWhite")
        else:
            p.box((cx - length / 2, cy + t, ASPHALT_TOP), (cx + length / 2, cy + t + stripe, ASPHALT_TOP + 0.006), "CrosswalkWhite")
        t += stripe + gap


@model("road_straight", G, "16 m straight road with curbs, grass strips and sidewalks. Runs north-south.")
def road_straight(m):
    _tile(m, "straight")
    return m


@model("road_corner", G, "16 m corner: the road comes in from the front and goes out to the right.")
def road_corner(m):
    _tile(m, "corner")
    return m


@model("road_t_junction", G, "16 m T junction: roads to the front, the back and the right.")
def road_t_junction(m):
    _tile(m, "t")
    return m


@model("road_cross", G, "16 m crossroads with a zebra crossing on each side.")
def road_cross(m):
    p = _tile(m, "cross")
    mid = (ROAD + HALF) / 2
    _zebra(p, 0, mid, True)
    _zebra(p, 0, -mid, True)
    _zebra(p, mid, 0, False)
    _zebra(p, -mid, 0, False)
    return m


@model("road_crosswalk", G, "16 m straight road with a zebra crossing across the middle. No painted lines, to match the other road tiles.")
def road_crosswalk(m):
    p = _tile(m, "straight")
    _zebra(p, 0, 0, True)
    return m
