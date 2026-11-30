"""Places to discover: playground, corner store, school, pond, skate park,
BMX dirt jumps, treehouse and backyard fort.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
Sizes are real-world meters. The prop scenes in props/places/ make the
buildings (store, school, treehouse) 1.3x bigger, like the houses.

Each place has a "Collision" part made of simple shapes. Godot turns it into
solid ground and walls (see kit.Model.collider): ramps, jumps and the bridge
can be ridden on, walls and posts block the bike, and open ground stays open.
"""

import math

from . import model
from .kit import at

G = "places"


def _circle(r, n, cx=0.0, cy=0.0, sx=1.0, sy=1.0, start=0.0):
    return [(cx + r * sx * math.cos(start + 2 * math.pi * i / n),
             cy + r * sy * math.sin(start + 2 * math.pi * i / n)) for i in range(n)]


def _ramp(part, x0, x1, y0, y1, h, mat):
    """A wedge rising from height 0 at y0 to height h at y1."""
    part.profile_x([(y0, 0), (y1, 0), (y1, h)] if y1 > y0 else [(y1, 0), (y0, 0), (y1, h)], x0, x1, mat)


# --- Playground ----------------------------------------------------------------------

@model("playground_ground", G, "10 x 8 m wood-chip play area with a low border. Flat, so you can ride on it. Put the swings, slide and sandbox on top.")
def playground_ground(m):
    p = m.root
    w, d = 10.0, 8.0
    p.box((-w / 2, -d / 2, 0), (w / 2, d / 2, 0.06), "WoodChips")
    b = 0.15
    for (a, c) in (((-w / 2, -d / 2), (w / 2, -d / 2 + b)), ((-w / 2, d / 2 - b), (w / 2, d / 2)),
                   ((-w / 2, -d / 2), (-w / 2 + b, d / 2)), ((w / 2 - b, -d / 2), (w / 2, d / 2))):
        p.box((a[0], a[1], 0), (c[0], c[1], 0.12), "Plank")
    # Little ramps in the middle of the front and back border so bikes roll in
    col = m.collider()
    col.box((-w / 2, -d / 2, 0), (w / 2, d / 2, 0.06), "Collider")
    for y, s in ((-d / 2, 1), (d / 2, -1)):
        _ramp(p, -0.8, 0.8, y - s * 0.5, y, 0.12, "Plank")
        col.profile_x(sorted([(y - s * 0.7, -0.05), (y, 0.12), (y, -0.05)]), -0.8, 0.8, "Collider")
    # The border boards (step over them at the ramps)
    for (a, c) in (((-w / 2, -d / 2), (-0.8, -d / 2 + b)), ((0.8, -d / 2), (w / 2, -d / 2 + b)),
                   ((-w / 2, d / 2 - b), (-0.8, d / 2)), ((0.8, d / 2 - b), (w / 2, d / 2)),
                   ((-w / 2, -d / 2), (-w / 2 + b, d / 2)), ((w / 2 - b, -d / 2), (w / 2, d / 2))):
        col.box((a[0], a[1], 0), (c[0], c[1], 0.12), "Collider")
    return m


@model("swing_set", G, "Two swings on an A-frame, 3.6 m wide. The 'Swing1' and 'Swing2' parts hang from the top bar, so the game can swing them.")
def swing_set(m):
    p = m.root
    top = 2.3
    for x in (-1.7, 1.7):
        for s in (-1, 1):
            # Legs splay out front and back
            ang = math.degrees(math.atan2(0.75, top))
            p.block((0.08, 0.08, top / math.cos(math.radians(ang)) + 0.05), "PlayGreen",
                    at(x, s * 0.375, top / 2, rx=s * ang))
        p.box((x - 0.05, -0.5, 0.9), (x + 0.05, 0.5, 0.97), "PlayGreen")  # brace
        p.ball((x, 0, top), 0.09, "PlayYellow", detail=1)
    p.cylinder((0, 0, 0), 0.06, 3.6, "PlayYellow", segments=8, xf=at(-1.8, 0, top, ry=90))
    for i, (x, seat) in enumerate(((-0.75, "PlayRed"), (0.75, "PlayBlue"))):
        sw = m.part(f"Swing{i + 1}", pivot=(x, 0, top))
        for dx in (-0.22, 0.22):
            sw.box((x + dx - 0.012, -0.012, 0.5), (x + dx + 0.012, 0.012, top), "MetalGrey")
        sw.box((x - 0.26, -0.12, 0.44), (x + 0.26, 0.12, 0.5), seat)
    col = m.collider()
    for x in (-1.7, 1.7):
        col.box((x - 0.1, -0.85, 0), (x + 0.1, 0.85, top), "Collider")
    return m


@model("slide", G, "Playground slide: ladder at the back, 1.5 m deck, slide down to the front (Godot +Z). You can try to ride up the slide.")
def slide(m):
    p = m.root
    deck = 1.5
    # Four posts and the deck with a roof
    for x in (-0.55, 0.55):
        for y in (0.6, 1.7):
            p.box((x - 0.05, y - 0.05, 0), (x + 0.05, y + 0.05, 2.6), "PlayBlue")
    p.box((-0.6, 0.55, deck - 0.08), (0.6, 1.75, deck), "PlayYellow")
    p.profile_y([(-0.75, 2.5), (0.75, 2.5), (0, 3.05)], 0.45, 1.85, "PlayRed")
    # Railings on the sides
    for x in (-0.58, 0.58):
        p.box((x - 0.02, 0.6, deck + 0.45), (x + 0.02, 1.7, deck + 0.5), "PlayBlue")
    # Ladder at the back
    for x in (-0.3, 0.3):
        p.block((0.05, 0.05, 1.85), "PlayBlue", at(x, 2.05, 0.85, rx=-15))
    for i in range(5):
        z = 0.3 + i * 0.3
        y = 1.88 + (deck - z) * 0.27
        p.box((-0.3, y - 0.03, z - 0.02), (0.3, y + 0.03, z + 0.02), "PlayYellow")
    # The slide: chute down to the front with a flat run-out
    y_top, y_bottom, run = 0.6, -1.8, 0.5
    chute = [(y_top, deck), (y_top, deck - 0.06), (y_bottom, 0.25), (y_bottom - run, 0.25),
             (y_bottom - run, 0.31), (y_bottom, 0.31)]
    p.profile_x(chute, -0.35, 0.35, "PlayRed")
    for x in (-0.4, 0.35):
        side = [(y_top, deck), (y_top, deck + 0.2), (y_bottom, 0.5), (y_bottom - run, 0.5),
                (y_bottom - run, 0.25), (y_bottom, 0.25)]
        p.profile_x(side, x, x + 0.05, "PlayRed")
    p.box((-0.3, y_bottom - run, 0), (0.3, y_bottom - run + 0.08, 0.25), "PlayBlue")  # foot
    col = m.collider()
    col.box((-0.6, 0.55, 0), (0.6, 2.3, deck), "Collider")
    col.profile_x([(y_top, deck - 0.06), (y_bottom, 0.0), (y_top, 0.0)], -0.4, 0.4, "Collider")
    return m


@model("sandbox", G, "3 x 3 m wooden sandbox with a sandcastle, a bucket and a shovel.")
def sandbox(m):
    p = m.root
    s = 1.5
    for (a, b) in (((-s, -s), (s, -s + 0.12)), ((-s, s - 0.12), (s, s)),
                   ((-s, -s + 0.12), (-s + 0.12, s - 0.12)), ((s - 0.12, -s + 0.12), (s, s - 0.12))):
        p.box((a[0], a[1], 0), (b[0], b[1], 0.3), "Plank")
    for (x, y) in ((-s, -s), (s, -s), (-s, s), (s, s)):  # corner seats
        p.prism([(-0.01, -0.01), (0.4, -0.01), (-0.01, 0.4)], 0.04, "Plank", at(x, y, 0.3, rz=0 if (x < 0 and y < 0) else 90 if (x > 0 and y < 0) else 180 if (x > 0) else 270))
    p.box((-s + 0.12, -s + 0.12, 0), (s - 0.12, s - 0.12, 0.22), "Sand")
    # Sandcastle
    p.box((-0.55, 0.1, 0.22), (0.05, 0.7, 0.45), "Sand")
    for (x, y) in ((-0.55, 0.1), (0.05, 0.1), (-0.55, 0.7), (0.05, 0.7)):
        p.cylinder((x, y, 0.22), 0.1, 0.38, "Sand", segments=6)
        p.cylinder((x, y, 0.6), 0.1, 0.12, "Sand", segments=6, radius_top=0.0)
    p.ball((0.6, -0.4, 0.22), 0.28, "Sand", scale=(1, 1, 0.4), detail=1)  # sand pile
    # Bucket and shovel
    p.cylinder((0.75, 0.6, 0.22), 0.1, 0.18, "PlayRed", segments=8, radius_top=0.13)
    p.block((0.04, 0.35, 0.02), "PlayYellow", at(0.3, -0.75, 0.27, rx=-10))
    p.block((0.12, 0.14, 0.02), "PlayYellow", at(0.3, -0.98, 0.25, rx=-10))
    col = m.collider()
    for (a, b) in (((-s, -s), (s, -s + 0.12)), ((-s, s - 0.12), (s, s)),
                   ((-s, -s), (-s + 0.12, s)), ((s - 0.12, -s), (s, s))):
        col.box((a[0], a[1], 0), (b[0], b[1], 0.3), "Collider")
    return m


# --- Corner store ---------------------------------------------------------------------

@model("corner_store", G, "Little corner store with big windows, a striped awning, a sign and a bike rack out front. The props/places scene makes it 1.3x bigger, like the houses.")
def corner_store(m):
    p = m.root
    w, d, h = 7.6, 6.0, 4.0
    x0, x1, y0, y1 = -w / 2, w / 2, -d / 2 + 1.0, d / 2 + 1.0  # sidewalk in front
    # Front sidewalk
    p.box((x0 - 0.2, -d / 2 - 1.2, 0), (x1 + 0.2, y1, 0.08), "Concrete")
    # Building
    p.box((x0, y0, 0.08), (x1, y1, h), "Brick")
    p.box((x0 - 0.1, y0 - 0.1, h), (x1 + 0.1, y1 + 0.1, h + 0.25), "WhiteTrim")  # cornice
    p.box((x0 + 0.1, y0 + 0.1, h + 0.25), (x1 - 0.1, y1 - 0.1, h + 0.3), "RoofTar")
    # Shop front: green panels, two big windows, door in the middle
    p.box((x0 + 0.2, y0 - 0.06, 0.08), (x1 - 0.2, y0, 2.7), "StoreGreen")
    for xa, xb in ((x0 + 0.5, -0.75), (0.75, x1 - 0.5)):
        p.box((xa, y0 - 0.08, 0.7), (xb, y0 - 0.06, 2.5), "WhiteTrim")
        p.box((xa + 0.08, y0 - 0.1, 0.78), (xb - 0.08, y0 - 0.08, 2.42), "WindowGlass")
        mid = (xa + xb) / 2
        p.box((mid - 0.03, y0 - 0.11, 0.78), (mid + 0.03, y0 - 0.09, 2.42), "WhiteTrim")
    p.box((-0.6, y0 - 0.08, 0.08), (0.6, y0 - 0.06, 2.4), "WhiteTrim")
    p.box((-0.5, y0 - 0.1, 0.08), (0.5, y0 - 0.08, 2.3), "WindowGlass")
    p.box((0.32, y0 - 0.14, 1.1), (0.38, y0 - 0.1, 1.3), "MetalGrey")  # handle
    # Sign board above the awning
    p.box((x0 + 0.6, y0 - 0.1, 3.15), (x1 - 0.6, y0, 3.8), "StoreGreen")
    p.text("CORNER STORE", 0.42, "SignWhite", at(0, y0 - 0.1, 3.47, rx=90), depth=0.03)
    # Upstairs windows on the sides
    for s in (-1, 1):
        x = s * w / 2
        for y in (y0 + 1.5, y0 + 4.0):
            p.box((min(x, x + s * 0.06), y - 0.6, 1.0), (max(x, x + s * 0.06), y + 0.6, 2.4), "WhiteTrim")
            p.box((min(x, x + s * 0.08), y - 0.5, 1.1), (max(x, x + s * 0.08), y + 0.5, 2.3), "WindowGlass")
    # Striped awning sloping out over the sidewalk
    n = 10
    sw = (w - 0.4) / n
    slope = math.degrees(math.atan2(0.6, 1.4))
    for i in range(n):
        x = x0 + 0.2 + (i + 0.5) * sw
        p.block((sw, 1.52, 0.05), "AwningRed" if i % 2 == 0 else "SignWhite", at(x, y0 - 0.7, 2.75, rx=slope))
    for i in range(n):
        x = x0 + 0.2 + (i + 0.5) * sw
        p.box((x - sw / 2, y0 - 1.45, 2.22), (x + sw / 2, y0 - 1.42, 2.5),
              "AwningRed" if i % 2 == 0 else "SignWhite")  # flap
    # Bike rack: three hoops on a rail, to the left of the door
    rx, ry = -2.3, -d / 2 - 0.4
    p.box((rx - 1.0, ry - 0.03, 0.08), (rx + 1.0, ry + 0.03, 0.12), "MetalGrey")
    for i in range(3):
        x = rx - 0.7 + i * 0.7
        p.ring((0, 0, 0), 0.32, 0.025, "MetalGrey", segments=10, sides=4, xf=at(x, ry, 0.42, rx=90))
    # A soda cooler to the right of the door
    p.box((1.6, y0 - 0.75, 0.08), (2.5, y0 - 0.05, 1.0), "AwningRed")
    p.box((1.65, y0 - 0.8, 0.6), (2.45, y0 - 0.75, 0.95), "WindowGlass")
    col = m.collider()
    col.box((x0, y0, 0), (x1, y1, h + 0.3), "Collider")
    col.box((rx - 1.0, ry - 0.1, 0), (rx + 1.0, ry + 0.1, 0.75), "Collider")
    col.box((1.6, y0 - 0.8, 0), (2.5, y0, 1.0), "Collider")
    return m


# --- School -------------------------------------------------------------------------

@model("school", G, "Brick school with rows of windows, front steps, a bell tower and a flagpole on the lawn. The 'Flag' part can wave. The props/places scene makes it 1.3x bigger.")
def school(m):
    p = m.root
    w, d, h = 16.0, 9.0, 4.6
    x0, x1, y0, y1 = -w / 2, w / 2, -d / 2, d / 2
    p.box((x0 - 0.15, y0 - 0.15, 0), (x1 + 0.15, y1 + 0.15, 0.4), "Concrete")  # base
    p.box((x0, y0, 0.4), (x1, y1, h), "Brick")
    p.box((x0 - 0.15, y0 - 0.15, h), (x1 + 0.15, y1 + 0.15, h + 0.3), "WhiteTrim")
    p.box((x0, y0, h + 0.3), (x1, y1, h + 0.35), "RoofTar")
    # Center entrance: a taller block with a triangle top
    ew = 4.4
    p.box((-ew / 2, y0 - 0.6, 0.4), (ew / 2, y0, h + 0.9), "Brick")
    p.profile_y([(-ew / 2 - 0.2, h + 0.9), (ew / 2 + 0.2, h + 0.9), (0, h + 2.0)], y0 - 0.7, y0 + 0.2, "WhiteTrim")
    p.box((-ew / 2 - 0.1, y0 - 0.7, h + 0.75), (ew / 2 + 0.1, y0 + 0.2, h + 0.95), "WhiteTrim")
    p.text("SCHOOL", 0.6, "WhiteTrim", at(0, y0 - 0.6, h + 0.2, rx=90), depth=0.05)
    # Double doors with white columns
    p.box((-1.1, y0 - 0.65, 0.4), (1.1, y0 - 0.6, 3.0), "WhiteTrim")
    p.box((-1.0, y0 - 0.68, 0.4), (-0.03, y0 - 0.65, 2.9), "FlagRed")
    p.box((0.03, y0 - 0.68, 0.4), (1.0, y0 - 0.65, 2.9), "FlagRed")
    for x in (-1.6, 1.6):
        p.cylinder((x, y0 - 0.9, 0.4), 0.16, h + 0.35, "WhiteTrim", segments=8)
    # Steps up to the door
    for i in range(3):
        p.box((-1.9 + i * 0.1, y0 - 2.0 + i * 0.4, 0), (1.9 - i * 0.1, y0 - 0.6, 0.14 * (i + 1)), "Concrete")
    # Windows: two rows across the front, one row on each side
    for row_z in (1.1, 2.9):
        for x in (-7.0, -5.5, -4.0, 4.0, 5.5, 7.0):
            p.box((x - 0.55, y0 - 0.06, row_z), (x + 0.55, y0, row_z + 1.3), "WhiteTrim")
            p.box((x - 0.45, y0 - 0.08, row_z + 0.1), (x + 0.45, y0 - 0.06, row_z + 1.2), "WindowGlass")
            p.box((x - 0.45, y0 - 0.1, row_z + 0.62), (x + 0.45, y0 - 0.08, row_z + 0.68), "WhiteTrim")
        for s in (-1, 1):
            xs = s * w / 2
            for y in (-2.5, 0.0, 2.5):
                p.box((min(xs, xs + s * 0.06), y - 0.55, row_z), (max(xs, xs + s * 0.06), y + 0.55, row_z + 1.3), "WhiteTrim")
                p.box((min(xs, xs + s * 0.08), y - 0.45, row_z + 0.1), (max(xs, xs + s * 0.08), y + 0.45, row_z + 1.2), "WindowGlass")
    # Bell tower on the roof
    p.box((-0.9, -0.9, h + 0.35), (0.9, 0.9, h + 1.6), "WhiteTrim")
    for (x, y) in ((-0.75, -0.75), (0.75, -0.75), (-0.75, 0.75), (0.75, 0.75)):
        p.box((x - 0.12, y - 0.12, h + 1.6), (x + 0.12, y + 0.12, h + 2.6), "WhiteTrim")
    p.cylinder((0, 0, h + 1.85), 0.3, 0.45, "PlayYellow", segments=8, radius_top=0.12)  # bell
    p.prism(_circle(1.3, 4, start=math.pi / 4), 0.15, "RoofTar", at(0, 0, h + 2.6))
    p.cylinder((0, 0, h + 2.75), 0.92, 1.4, "RoofTar", segments=4, radius_top=0.0, xf=at(rz=45))
    # Clock above the door block
    p.cylinder((0, 0, 0), 0.45, 0.06, "WhiteTrim", segments=12, xf=at(0, y0 - 0.6, h + 1.35, rx=90))
    p.box((-0.02, y0 - 0.68, h + 1.33), (0.02, y0 - 0.66, h + 1.65), "DarkMetal")
    p.box((-0.02, y0 - 0.68, h + 1.33), (0.25, y0 - 0.66, h + 1.37), "DarkMetal")
    # Flagpole on the lawn, front left, with a flag that can wave
    fx, fy = -5.5, y0 - 4.0
    p.cylinder((fx, fy, 0), 0.45, 0.3, "Concrete", segments=8)
    p.cylinder((fx, fy, 0.3), 0.06, 7.7, "MetalGrey", segments=8, radius_top=0.04)
    p.ball((fx, fy, 8.05), 0.09, "PlayYellow", detail=1)
    flag = m.part("Flag", pivot=(fx, fy, 7.6))
    fw, fh = 1.8, 1.1
    for i in range(6):  # stripes
        z = 7.6 - (i + 1) * fh / 6
        flag.box((fx + 0.06, fy - 0.01, z), (fx + 0.06 + fw, fy + 0.01, z + fh / 6),
                 "FlagRed" if i % 2 == 0 else "SignWhite")
    flag.box((fx + 0.06, fy - 0.015, 7.6 - fh / 2), (fx + 0.06 + fw * 0.4, fy + 0.015, 7.6), "FlagBlue")
    col = m.collider()
    col.box((x0, y0 - 0.6, 0), (x1, y1, h + 0.35), "Collider")
    for i in range(3):
        col.box((-1.9, y0 - 2.0 + i * 0.4, 0), (1.9, y0 - 0.6, 0.14 * (i + 1)), "Collider")
    col.box((fx - 0.2, fy - 0.2, 0), (fx + 0.2, fy + 0.2, 3.0), "Collider")
    return m


# --- Pond with a little bridge -----------------------------------------------------------

@model("pond", G, "10 x 7 m pond with rocks, reeds, lily pads, a duck and a little arched wooden bridge across the middle (Godot Z). Ride over the bridge; the water stops the bike.")
def pond(m):
    p = m.root
    r = m.rand
    a, b = 5.0, 3.5  # half length (X) and half width (Y)
    n = 20
    p.prism(_circle(1.0, n, sx=a + 0.5, sy=b + 0.5), 0.1, "GrassBank")
    p.prism(_circle(1.0, n, sx=a, sy=b), 0.11, "Dirt")
    p.prism(_circle(1.0, n, sx=a - 0.25, sy=b - 0.25), 0.12, "Water")
    # Rocks around the edge (leaving gaps for the bridge ends)
    for i in range(26):
        t = 2 * math.pi * i / 26 + r.uniform(-0.05, 0.05)
        if abs(math.cos(t)) < 0.25:
            continue
        x, y = (a + 0.05) * math.cos(t), (b + 0.05) * math.sin(t)
        p.ball((x, y, 0.08), r.uniform(0.18, 0.32), "Rock", scale=(1.2, 1.0, 0.7), detail=1)
    # Reeds and cattails at the ends
    for i in range(18):
        side = 1 if i % 2 else -1
        x = side * r.uniform(a - 1.4, a - 0.5)
        y = r.uniform(-1.6, 1.6)
        hgt = r.uniform(0.7, 1.2)
        p.block((0.025, 0.025, hgt), "Reed", at(x, y, 0.12 + hgt / 2, rx=r.uniform(-8, 8), ry=r.uniform(-8, 8)))
        if i % 3 == 0:
            p.cylinder((x, y, 0.12 + hgt - 0.05), 0.035, 0.2, "Cattail", segments=6)
    # Lily pads
    for (x, y) in ((-2.6, 1.6), (-3.0, -1.2), (2.4, -1.8), (3.1, 1.0), (-1.8, -2.2), (2.0, 2.1)):
        p.prism(_circle(0.28, 8), 0.01, "LilyPad", at(x, y, 0.12))
    p.ball((-2.6, 1.6, 0.14), 0.05, "FlowerPink", detail=1)
    # A duck
    dx, dy = 2.6, 0.6
    p.ball((dx, dy, 0.18), 0.16, "DuckWhite", scale=(1.4, 0.9, 0.7), detail=1)
    p.ball((dx - 0.2, dy, 0.34), 0.09, "DuckWhite", detail=1)
    p.box((dx - 0.36, dy - 0.03, 0.32), (dx - 0.27, dy + 0.03, 0.35), "BeakOrange")
    # The bridge: an arched wooden deck crossing the pond along Y
    L, rise, bw = 4.4, 0.75, 1.6  # half length, height in the middle, width
    segs = 12
    pts = []
    for i in range(segs + 1):
        y = -L + 2 * L * i / segs
        z = rise * math.cos(math.pi * y / (2 * L)) ** 1.2 + 0.1
        pts.append((y, z))
    top = [(y, z + 0.08) for y, z in pts]
    deck = top + [(y, z) for y, z in reversed(pts)]
    p.profile_x(list(reversed(deck)), -bw / 2, bw / 2, "Plank")
    # Board lines across the deck
    for y, z in pts[1:-1]:
        p.box((-bw / 2, y - 0.02, z + 0.08), (bw / 2, y + 0.02, z + 0.085), "OldPlank")
    # Railings with posts, and two beams underneath
    for x in (-bw / 2, bw / 2 - 0.08):
        for y, z in pts[1:-1:2]:
            p.box((x, y - 0.05, z), (x + 0.08, y + 0.05, z + 0.85), "OldPlank")
        rail = [(y, z + 0.8) for y, z in pts[1:-1]]
        rail = rail + [(y, z + 0.08) for y, z in reversed(rail)]
        p.profile_x(list(reversed(rail)), x, x + 0.08, "Plank")
        beam = [(y, z) for y, z in pts] + [(y, z - 0.2) for y, z in reversed(pts)]
        p.profile_x(list(reversed(beam)), x + 0.05, x + 0.15, "OldPlank")
    for y in (-b + 0.6, b - 0.6):  # posts down into the water
        for x in (-bw / 2 + 0.1, bw / 2 - 0.1):
            z = rise * math.cos(math.pi * y / (2 * L)) ** 1.2 + 0.1
            p.box((x - 0.06, y - 0.06, 0), (x + 0.06, y + 0.06, z), "OldPlank")

    # Short wooden ramps onto each end, so bikes roll up instead of bumping
    end_z = pts[0][1] + 0.08
    for y_end, s in ((-L, -1), (L, 1)):
        _ramp(p, -bw / 2, bw / 2, y_end + s * 0.7, y_end, end_z, "Plank")
    col = m.collider()
    # Bridge deck you can ride over, with the end ramps
    # (the ramp tips start a little under the ground so wheels can't catch on them)
    deck_col = [(-L - 0.9, -0.05)] + top + [(L + 0.9, -0.05)]
    col.profile_x(list(reversed(deck_col)), -bw / 2, bw / 2, "Collider")
    for x in (-bw / 2 - 0.05, bw / 2 - 0.05):
        col.box((x, -L + 0.4, 0), (x + 0.1, L - 0.4, rise + 1.0), "Collider")
    # The water blocks the bike, except under the bridge where the deck is
    for side in (-1, 1):
        x_in = side * (bw / 2 + 0.05)
        outline = [(x_in, -(b - 0.2))]
        steps = 8
        for i in range(steps + 1):
            t = -math.pi / 2 + math.pi * i / steps
            x = side * (a - 0.2) * math.cos(t)
            y = (b - 0.2) * math.sin(t)
            if abs(x) > abs(x_in):
                outline.append((x, y))
        outline.append((x_in, b - 0.2))
        if side < 0:
            outline = list(reversed(outline))
        col.prism(outline, 0.45, "Collider")
    return m


# --- Skate park and BMX dirt jumps -----------------------------------------------------------

@model("skate_park", G, "16 x 12 m concrete skate park with a quarter pipe, a funbox, a kicker ramp, a rail and a ledge. All the ramps can be ridden.")
def skate_park(m):
    p = m.root
    col = m.collider()
    w, d = 16.0, 12.0
    pad = 0.12
    p.box((-w / 2, -d / 2, 0), (w / 2, d / 2, pad), "SkateConcrete")
    col.box((-w / 2, -d / 2, 0), (w / 2, d / 2, pad), "Collider")
    # Gentle lip all around so bikes roll on
    for (x0, x1, ya, yb) in ((-w / 2, w / 2, -d / 2 - 0.6, -d / 2), (-w / 2, w / 2, d / 2 + 0.6, d / 2)):
        _ramp(p, x0, x1, ya, yb, pad, "SkateConcrete")
        col.profile_x(sorted([(ya + (ya - yb) * 0.3, -0.05), (yb, pad), (yb, -0.05)]), x0, x1, "Collider")
    for s in (-1, 1):
        x0 = s * w / 2
        p.profile_y([(x0, 0), (x0 + s * 0.6, 0), (x0, pad)], -d / 2, d / 2, "SkateConcrete")
        col.profile_y([(x0, -0.05), (x0 + s * 0.8, -0.05), (x0, pad)], -d / 2, d / 2, "Collider")

    # Quarter pipe along the back edge, curving up toward the back (+Y)
    R, deg_max = 2.2, 62
    yq = d / 2 - 2.6
    curve = []
    for i in range(9):
        t = math.radians(deg_max * i / 8)
        curve.append((yq + R * math.sin(t), pad + R * (1 - math.cos(t))))
    yt, zt = curve[-1]
    qp = curve + [(yt + 0.8, zt), (yt + 0.8, 0), (yq, 0)]
    p.profile_x(qp, -5.0, 5.0, "SkateConcrete")
    p.cylinder((0, 0, 0), 0.05, 10.0, "MetalGrey", segments=6, xf=at(-5.0, yt, zt, ry=90))  # coping
    p.box((-5.0, yt, zt), (5.0, yt + 0.8, zt + 0.02), "PlayBlue")  # deck paint
    col.profile_x(qp, -5.0, 5.0, "Collider")

    # Funbox in the middle: ramp up, flat top, ramp down (along Y)
    fh, fl, ft = 0.6, 1.6, 2.0
    fy = -1.0
    fb = [(fy - ft / 2 - fl, pad), (fy - ft / 2, pad + fh), (fy + ft / 2, pad + fh),
          (fy + ft / 2 + fl, pad), (fy + ft / 2 + fl, 0), (fy - ft / 2 - fl, 0)]
    p.profile_x(list(reversed(fb)), -1.5, 1.5, "SkateConcrete")
    col.profile_x(list(reversed(fb)), -1.5, 1.5, "Collider")
    p.box((-1.5, fy - ft / 2, pad + fh), (1.5, fy + ft / 2, pad + fh + 0.02), "PlayYellow")
    # Kicker ramp on the left, facing the front
    kx = -5.5
    kick = [(-3.0, pad), (-1.2, pad + 0.7), (-1.2, 0), (-3.0, 0)]
    p.profile_x(kick, kx - 1.0, kx + 1.0, "PlayRed")
    col.profile_x(kick, kx - 1.0, kx + 1.0, "Collider")
    # Grind rail on the right (hop over it)
    rx = 5.0
    for y in (-3.5, -1.5, 0.5):
        p.box((rx - 0.04, y - 0.04, pad), (rx + 0.04, y + 0.04, pad + 0.4), "DarkMetal")
    p.box((rx - 0.04, -3.7, pad + 0.4), (rx + 0.04, 0.7, pad + 0.46), "MetalGrey")
    col.box((rx - 0.05, -3.7, pad), (rx + 0.05, 0.7, pad + 0.46), "Collider")
    # Low ledge at the front right
    p.box((2.0, -5.2, pad), (6.0, -4.6, pad + 0.35), "SkateConcrete")
    p.box((2.0, -5.22, pad + 0.33), (6.0, -4.58, pad + 0.37), "MetalGrey")
    col.box((2.0, -5.2, pad), (6.0, -4.6, pad + 0.37), "Collider")
    p.text("SKATE", 0.9, "PlayBlue", at(-4.6, -4.0, pad, rz=0), depth=0.005)
    return m


@model("bmx_dirt_jumps", G, "18 m dirt track with three tabletop jumps that get bigger. Ride straight down it (along Godot Z) and hop off the lips.")
def bmx_dirt_jumps(m):
    p = m.root
    col = m.collider()
    r = m.rand
    L, w = 18.0, 3.0
    p.box((-w / 2 - 0.3, -L / 2, 0), (w / 2 + 0.3, L / 2, 0.04), "Dirt")
    col.profile_x([(-L / 2 - 0.6, -0.05), (L / 2 + 0.6, -0.05), (L / 2, 0.04), (-L / 2, 0.04)],
                  -w / 2 - 0.3, w / 2 + 0.3, "Collider")
    # Three tabletops: (center y, height, ramp length, table length)
    for cy, h, rl, tl in ((-5.5, 0.45, 1.4, 1.6), (0.0, 0.65, 1.8, 2.0), (5.8, 0.9, 2.2, 2.2)):
        # Ridden toward -Y (the front): take-off ramp on the +Y side is steeper
        up = [(cy + tl / 2 + rl, 0.04), (cy + tl / 2, h), (cy - tl / 2, h), (cy - tl / 2 - rl * 1.3, 0.04)]
        shape = up + [(cy - tl / 2 - rl * 1.3, 0), (cy + tl / 2 + rl, 0)]
        p.profile_x(list(reversed(shape)), -w / 2, w / 2, "Dirt")
        col.profile_x(list(reversed(shape)), -w / 2, w / 2, "Collider")
        # Rounded shoulders on the sides
        for s in (-1, 1):
            p.ball((s * w / 2, cy, h * 0.4), h * 0.9, "Dirt", scale=(0.5, (tl / 2 + rl) / h * 0.8, 0.6), detail=1)
    # Tire marks, little rocks and grass tufts along the edges
    for i in range(14):
        y = -L / 2 + 0.6 + i * (L - 1.2) / 13
        for s in (-1, 1):
            p.ball((s * (w / 2 + 0.15), y + r.uniform(-0.3, 0.3), 0.04), r.uniform(0.08, 0.14),
                   "Rock" if i % 3 == 0 else "GrassBank", scale=(1, 1, 0.6), detail=1)
    # Start gate sign at the back
    for x in (-w / 2 - 0.2, w / 2 + 0.2):
        p.box((x - 0.06, L / 2 - 0.3, 0), (x + 0.06, L / 2 - 0.18, 2.4), "OldPlank")
    p.box((-w / 2 - 0.3, L / 2 - 0.32, 1.9), (w / 2 + 0.3, L / 2 - 0.26, 2.45), "Plank")
    p.text("BMX", 0.4, "FlagRed", at(0, L / 2 - 0.32, 2.17, rx=90), depth=0.02)
    for x in (-w / 2 - 0.2, w / 2 + 0.2):
        col.box((x - 0.08, L / 2 - 0.32, 0), (x + 0.08, L / 2 - 0.16, 2.4), "Collider")
    return m


# --- Treehouse and backyard fort ---------------------------------------------------------------

@model("treehouse", G, "Treehouse on a big tree, with a ladder, a porch and a rope swing. The props/places scene makes it 1.3x bigger, like the trees. You can ride under the porch.")
def treehouse(m):
    p = m.root
    r = m.rand
    # Tree trunk and branches
    p.cylinder((0, 0.6, 0), 0.45, 1.2, "Bark", segments=8, radius_top=0.38)
    p.cylinder((0, 0.6, 1.2), 0.38, 5.0, "Bark", segments=8, radius_top=0.2)
    for ang, h in ((40, 3.6), (150, 4.2), (260, 4.6)):
        p.block((0.2, 0.2, 2.2), "Bark", at(0.6 * math.cos(math.radians(ang)), 0.6 + 0.6 * math.sin(math.radians(ang)),
                                           h + 0.7, rx=45 * math.sin(math.radians(ang)), ry=-45 * math.cos(math.radians(ang))))
    for i in range(9):
        t = 2 * math.pi * i / 9
        rr = 1.6 if i % 2 else 2.2
        p.ball((rr * math.cos(t), 0.6 + rr * math.sin(t), 5.6 + r.uniform(-0.4, 0.6)), r.uniform(1.2, 1.6),
               "CanopyGreen" if i % 2 else "CanopyLight", scale=(1, 1, 0.75), detail=1)
    p.ball((0, 0.6, 6.6), 1.8, "CanopyLight", scale=(1, 1, 0.7), detail=1)
    # Platform around the trunk on four posts
    fl = 2.6
    p.box((-1.6, -1.2, fl - 0.15), (1.6, 2.0, fl), "Plank")
    for (x, y) in ((-1.5, -1.1), (1.5, -1.1)):
        p.box((x - 0.07, y - 0.07, 0), (x + 0.07, y + 0.07, fl), "OldPlank")
        p.block((0.06, 0.06, 1.3), "OldPlank", at(x, y + 0.5, fl - 0.55, rx=-45))
    # Little house on the back half of the platform
    hx0, hx1, hy0, hy1 = -1.3, 1.3, -0.1, 1.9
    p.box((hx0, hy0, fl), (hx1, hy1, fl + 1.6), "OldPlank")
    p.profile_y([(hx0 - 0.25, fl + 1.5), (hx1 + 0.25, fl + 1.5), (0, fl + 2.4)], hy0 - 0.25, hy1 + 0.25, "PlayRed")
    p.profile_y([(hx0, fl + 1.6), (hx1, fl + 1.6), (0, fl + 2.3)], hy0, hy1, "OldPlank")
    p.box((-0.4, hy0 - 0.03, fl), (0.4, hy0, fl + 1.2), "Bark")  # doorway
    p.box((0.65, hy0 - 0.03, fl + 0.6), (1.1, hy0, fl + 1.1), "WindowGlass")
    p.box((hx1, 0.6, fl + 0.6), (hx1 + 0.03, 1.2, fl + 1.1), "WindowGlass")
    for z in (0.4, 0.8, 1.2):  # board lines
        p.box((hx0 - 0.005, hy0 - 0.005, fl + z), (hx1 + 0.005, hy0, fl + z + 0.02), "Bark")
    # Porch railing at the front
    p.box((-1.6, -1.2, fl + 0.75), (1.6, -1.12, fl + 0.82), "OldPlank")
    for x in (-1.5, -0.75, 0.75, 1.5):
        p.box((x - 0.04, -1.2, fl), (x + 0.04, -1.12, fl + 0.82), "OldPlank")
    # Ladder up the front left
    for x in (-0.55, -0.05):
        p.box((x - 0.04, -1.25, 0), (x + 0.04, -1.17, fl + 0.9), "Plank")
    for i in range(8):
        z = 0.3 + i * 0.32
        p.box((-0.55, -1.27, z), (-0.05, -1.2, z + 0.05), "Plank")
    # A flag on the roof
    p.box((0.9, 1.6, fl + 2.0), (0.94, 1.64, fl + 2.9), "OldPlank")
    p.prism([(0, 0), (0.5, 0.15), (0, 0.3)], 0.01, "FlagRed", at(0.94, 1.62, fl + 2.55, rx=90))
    # Rope swing from the right branch
    sw = m.part("RopeSwing", pivot=(2.0, 0.6, 4.6))
    sw.box((1.98, 0.58, 0.6), (2.02, 0.62, 4.6), "Plank")
    sw.cylinder((2.0, 0.6, 0.45), 0.18, 0.12, "Bark", segments=8)
    col = m.collider()
    col.box((-0.45, 0.15, 0), (0.45, 1.05, fl + 2.0), "Collider")  # trunk
    for (x, y) in ((-1.5, -1.1), (1.5, -1.1)):
        col.box((x - 0.1, y - 0.1, 0), (x + 0.1, y + 0.1, fl), "Collider")
    col.box((-0.6, -1.3, 0), (0.0, -1.15, fl), "Collider")  # ladder
    return m


@model("backyard_fort", G, "Kid-built fort of old boards and a blanket roof, with crates, a flag and a KEEP OUT sign. Real size.")
def backyard_fort(m):
    p = m.root
    r = m.rand
    w, d, h = 2.6, 2.2, 1.5
    x0, x1, y0, y1 = -w / 2, w / 2, -d / 2, d / 2
    # Uneven board walls (front has a doorway)
    def wall(xa, xb, y, axis_x=True):
        n = int(abs(xb - xa) / 0.24)
        for i in range(n):
            a = xa + i * (xb - xa) / n
            b2 = a + (xb - xa) / n - 0.02
            top = h + r.uniform(-0.15, 0.1)
            mat = "OldPlank" if i % 3 else "Plank"
            if axis_x:
                p.box((min(a, b2), y - 0.03, 0), (max(a, b2), y + 0.03, top), mat)
            else:
                p.box((y - 0.03, min(a, b2), 0), (y + 0.03, max(a, b2), top), mat)
    wall(x0, -0.35, y0)
    wall(0.35, x1, y0)
    wall(x0, x1, y1)
    wall(y0, y1, x0, axis_x=False)
    wall(y0, y1, x1, axis_x=False)
    for (x, y) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1), (-0.38, y0), (0.38, y0)):
        p.box((x - 0.05, y - 0.05, 0), (x + 0.05, y + 0.05, h + 0.35), "Bark")
    # Blanket roof sagging over a ridge pole
    p.box((x0 - 0.1, -0.03, h + 0.35), (x1 + 0.1, 0.03, h + 0.42), "Bark")
    for s in (-1, 1):
        for i in range(6):
            x = x0 - 0.1 + (i + 0.5) * (w + 0.2) / 6
            p.block(((w + 0.2) / 6, d / 2 + 0.25, 0.03), "Blanket" if i % 2 else "BlanketStripe",
                    at(x, s * (d / 4 + 0.05), h + 0.18, rx=-s * 22))
    # Doorway curtain gap, sign, crates and a flag
    p.box((-0.5, y0 - 0.05, 1.0), (0.5, y0 - 0.03, 1.3), "SignWhite")
    p.text("KEEP OUT", 0.13, "FlagRed", at(0, y0 - 0.05, 1.15, rx=90), depth=0.01)
    p.box((x1 + 0.1, y0, 0), (x1 + 0.6, y0 + 0.5, 0.45), "Plank")
    p.box((x1 + 0.15, y0 + 0.1, 0.45), (x1 + 0.55, y0 + 0.45, 0.8), "OldPlank")
    p.box((x0 - 0.04, y1 - 0.04, h), (x0 + 0.04, y1 + 0.04, h + 1.2), "Bark")
    p.prism([(0, 0), (0.55, 0.18), (0, 0.36)], 0.01, "FlagBlue", at(x0 + 0.04, y1, h + 0.8, rx=90))
    col = m.collider()
    col.box((x0 - 0.05, y0 - 0.05, 0), (x1 + 0.05, y1 + 0.05, h + 0.4), "Collider")
    col.box((x1 + 0.1, y0, 0), (x1 + 0.6, y0 + 0.5, 0.8), "Collider")
    return m
