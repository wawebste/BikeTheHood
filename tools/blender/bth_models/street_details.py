"""Street details: the small things that make a street feel like a neighborhood.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is up.
All sizes are real-world meters. The Neighborhood Builder makes garages 1.3x
bigger (like the houses) and stretches road tiles to its 12 m road grid; the
rest stay real size, like the mailboxes and bins.

Names matter: the builder sorts models into groups by their file name, so
"road_..." is a road tile, "garage" goes with the houses, "hedge" and
"flower" go with the plants. Avoid names containing tree words (for example
"streetlight" contains "tree", which is why the lamp is "lamp_post").
"""

import math

from . import model
from mathutils import Matrix, Vector

from .kit import at

G = "street"


# --- Signs and lights ----------------------------------------------------------

@model("lamp_post", G, "5 m street lamp. Origin at the pole's base; the lamp arm reaches toward the front (Godot +Z), so face it at the road.")
def lamp_post(m):
    p = m.root
    p.cylinder((0, 0, 0), 0.20, 0.35, "PoleGreen", segments=8, radius_top=0.14)
    p.cylinder((0, 0, 0.35), 0.075, 4.75, "PoleGreen", segments=8, radius_top=0.06)
    p.cylinder((0, 0, 5.1), 0.09, 0.08, "PoleGreen", segments=8)
    # Arm reaching out over the street, with a little brace underneath
    p.box((-0.04, -1.45, 4.88), (0.04, 0.0, 4.96), "PoleGreen")
    p.block((0.04, 0.6, 0.04), "PoleGreen", at(0, -0.3, 4.72, rx=-35))
    # Lamp head with a glowing bottom
    p.box((-0.18, -1.75, 4.82), (0.18, -1.15, 5.0), "PoleGreen")
    p.box((-0.15, -1.72, 4.78), (0.15, -1.18, 4.82), "LampGlow")
    return m


def _octagon(r):
    # Flat top and bottom, like a real stop sign
    return [(r * math.cos(math.radians(22.5 + 45 * i)), r * math.sin(math.radians(22.5 + 45 * i)))
            for i in range(8)]


@model("stop_sign", G, "Stop sign on a 2.5 m post. Faces the front (Godot +Z). Origin at the post's base.")
def stop_sign(m):
    p = m.root
    p.box((-0.03, -0.03, 0), (0.03, 0.03, 2.5), "MetalGrey")
    center_z = 2.1
    width = 0.76  # flat side to flat side
    r = (width / 2) / math.cos(math.radians(22.5))
    stand = at(0, -0.035, center_z, rx=90)  # outline in XZ, extruded toward -Y
    p.prism(_octagon(r), 0.02, "MetalGrey", at(0, -0.015, center_z, rx=90))  # grey back
    p.prism(_octagon(r * 0.99), 0.004, "SignWhite", stand)  # white border
    p.prism(_octagon(r * 0.90), 0.004, "StopRed", at(0, -0.039, center_z, rx=90))
    p.text("STOP", 0.26, "SignWhite", at(0, -0.043, center_z - 0.005, rx=90), depth=0.006)
    return m


# --- Road, sidewalk and yard surfaces --------------------------------------------

@model("road_crosswalk", G, "Straight road tile with a zebra crossing. Same layout as road_straight (4 m, stretched to the 12 m road grid by the builder). Road runs north-south.")
def road_crosswalk(m):
    # Copies road_straight.glb: asphalt top at 0.05, sidewalks from x=1.3 to 2
    # with their tops at 0.17. Heights don't get stretched. No painted lines
    # (Billy took them off the streets), just the zebra stripes.
    p = m.root
    p.box((-2, -2, -0.05), (2, 2, 0.05), "Asphalt")
    for s in (-1, 1):
        p.box((min(s * 1.3, s * 2.0), -2, -0.05), (max(s * 1.3, s * 2.0), 2, 0.17), "Concrete")
        # Faint sidewalk joints, like the slabs in real sidewalks
        for y in (-1.0, 0.0, 1.0):
            p.box((min(s * 1.33, s * 1.97), y - 0.004, 0.17), (max(s * 1.33, s * 1.97), y + 0.004, 0.172),
                  "ConcreteJoint")
    # Zebra stripes (x3 once stretched: about 0.45 m wide, 2.7 m long)
    stripe, gap = 0.15, 0.115
    count = 9
    total = count * stripe + (count - 1) * gap
    x = -total / 2
    for _ in range(count):
        p.box((x, -0.45, 0.05), (x + stripe, 0.45, 0.056), "CrosswalkWhite")
        x += stripe + gap
    return m


@model("sidewalk_tile", G, "2 x 2 m concrete path piece, 10 cm thick. Snaps edge to edge with the builder's 2 m snap. Flat, so the bike rides over it.")
def sidewalk_tile(m):
    p = m.root
    p.box((-1, -1, 0), (1, 1, 0.085), "ConcreteJoint")
    for ix in (-1, 0):
        for iy in (-1, 0):
            p.box((ix + 0.015, iy + 0.015, 0.085), (ix + 0.985, iy + 0.985, 0.10), "Concrete")
    return m


@model("driveway", G, "4 m wide, 8 m long concrete driveway (front end toward Godot +Z). Snaps to the 4 m snap. Flat, so the bike rides over it.")
def driveway(m):
    p = m.root
    p.box((-2, -4, 0), (2, 4, 0.065), "ConcreteJoint")
    for ix in (-2, 0):
        for iy in (-4, -2, 0, 2):
            p.box((ix + 0.02, iy + 0.02, 0.065), (ix + 1.98, iy + 1.98, 0.08), "DrivewayConcrete")
    return m


@model("garage", G, "Detached one-car garage, door at the front (Godot +Z). The builder makes it 1.3x bigger like the houses (about 4.4 x 7.8 m), so a 4 m driveway fits its door.")
def garage(m):
    p = m.root
    w, d, h = 3.4, 6.0, 2.6     # walls
    roof_h, over = 1.3, 0.22    # roof peak height above the walls, overhang
    x0, x1, y0, y1 = -w / 2, w / 2, -d / 2, d / 2
    p.box((x0 - 0.05, y0 - 0.05, 0), (x1 + 0.05, y1 + 0.05, 0.12), "Concrete")  # slab
    p.box((x0, y0, 0.12), (x1, y1, h), "GarageSiding")
    # Gable ends (triangles above the front and back walls)
    tri = [(x0, 0), (x1, 0), (0, roof_h)]
    p.prism(tri, d, "GarageSiding", at(0, y1, h, rx=90))
    # Roof: two tilted slabs from the ridge down past the walls
    slope = math.atan2(roof_h, w / 2)
    ridge = (0.0, h + roof_h)
    for s in (-1, 1):
        eave = (s * (w / 2 + over), h - over * math.tan(slope))
        length = math.hypot(eave[0] - ridge[0], eave[1] - ridge[1]) + 0.08
        cx, cz = (ridge[0] + eave[0]) / 2, (ridge[1] + eave[1]) / 2
        p.block((length, d + 2 * over, 0.1), "GarageRoof",
                at(cx - s * 0.02, 0, cz + 0.06, ry=s * math.degrees(slope)))
    p.block((0.14, d + 2 * over, 0.08), "GarageRoof", at(0, 0, h + roof_h + 0.1))  # ridge cap
    # Corner trim
    for x in (x0, x1):
        for y in (y0, y1):
            p.box((x - 0.06, y - 0.06, 0.12), (x + 0.06, y + 0.06, h), "WhiteTrim")
    # Garage door with panel lines and a trim frame
    dw, dh = 2.6, 2.1
    p.box((-dw / 2 - 0.1, y0 - 0.03, 0.12), (dw / 2 + 0.1, y0, dh + 0.22), "WhiteTrim")
    p.box((-dw / 2, y0 - 0.05, 0.12), (dw / 2, y0 - 0.03, dh + 0.12), "GarageDoor")
    for i in range(1, 4):
        z = 0.12 + dh * i / 4
        p.box((-dw / 2, y0 - 0.06, z - 0.015), (dw / 2, y0 - 0.05, z + 0.015), "WhiteTrim")
    # Windows: one high in the front gable, one on each side
    p.box((-0.35, y0 - 0.04, h + 0.25), (0.35, y0, h + 0.75), "WhiteTrim")
    p.box((-0.28, y0 - 0.05, h + 0.31), (0.28, y0 - 0.04, h + 0.69), "WindowGlass")
    for s in (-1, 1):
        x = s * (w / 2)
        p.box((min(x, x + s * 0.04), 0.6, 1.0), (max(x, x + s * 0.04), 1.8, 1.9), "WhiteTrim")
        p.box((min(x, x + s * 0.05), 0.68, 1.08), (max(x, x + s * 0.05), 1.72, 1.82), "WindowGlass")
    return m


# --- Yard toys and gadgets --------------------------------------------------------

@model("basketball_hoop", G, "Driveway basketball hoop, rim at the real 3.05 m. Backboard faces the front (Godot +Z). Origin at the base under the pole.")
def basketball_hoop(m):
    p = m.root
    # Portable base and pole
    p.box((-0.35, -0.25, 0), (0.35, 0.65, 0.28), "HoopBase")
    p.cylinder((0, 0.1, 0.28), 0.06, 3.15, "DarkMetal", segments=8)
    # Arm out to the backboard
    p.box((-0.04, -0.55, 3.15), (0.04, 0.1, 3.23), "DarkMetal")
    p.block((0.04, 0.7, 0.04), "DarkMetal", at(0, -0.22, 2.95, rx=-40))
    # Backboard with an orange box above the rim
    by = -0.6
    p.box((-0.6, by - 0.04, 2.85), (0.6, by, 3.65), "SignWhite")
    p.box((-0.62, by - 0.045, 2.83), (0.62, by - 0.035, 2.85), "HoopOrange")
    p.box((-0.62, by - 0.045, 3.65), (0.62, by - 0.035, 3.67), "HoopOrange")
    for x in (-0.62, 0.6):
        p.box((x, by - 0.045, 2.83), (x + 0.02, by - 0.035, 3.67), "HoopOrange")
    for (a, b, c, d) in ((-0.3, 3.0, 0.3, 3.02), (-0.3, 3.43, 0.3, 3.45),
                         (-0.3, 3.0, -0.28, 3.45), (0.28, 3.0, 0.3, 3.45)):
        p.box((a, by - 0.046, b), (c, by - 0.04, d), "HoopOrange")
    # Rim and net
    rim_y = by - 0.04 - 0.24
    p.box((-0.06, by - 0.08, 3.0), (0.06, by - 0.04, 3.06), "HoopOrange")  # bracket
    p.ring((0, rim_y, 3.05), 0.23, 0.012, "HoopOrange", segments=14, sides=4)
    p.cylinder((0, rim_y, 2.68), 0.15, 0.36, "NetWhite", segments=10, radius_top=0.22, caps=False)
    return m


@model("sprinkler", G, "Oscillating lawn sprinkler. The 'SprayBar' child turns on its X axis, so the game can rock it and add water spray. Flat, so the bike rides over it.")
def sprinkler(m):
    p = m.root
    # Two sled runners and the motor box
    for x in (-0.2, 0.2):
        p.box((x - 0.025, -0.07, 0), (x + 0.025, 0.07, 0.03), "SprinklerYellow")
    p.box((-0.2, -0.03, 0.02), (0.2, 0.03, 0.04), "SprinklerYellow")
    p.box((-0.27, -0.05, 0.01), (-0.17, 0.05, 0.09), "SprinklerYellow")
    p.box((0.17, -0.04, 0.03), (0.25, 0.04, 0.1), "SprinklerYellow")
    # Hose going off the back
    p.cylinder((0, 0, 0), 0.018, 0.5, "HoseGreen", segments=6, xf=at(-0.22, 0.05, 0.05, rx=-90))
    # The spray bar rocks back and forth around its own axis
    bar_z = 0.1
    bar = m.part("SprayBar", pivot=(0, 0, bar_z))
    bar.cylinder((0, 0, -0.2), 0.016, 0.4, "MetalGrey", segments=6, xf=at(0, 0, bar_z, ry=90))
    for i in range(9):
        x = -0.16 + i * 0.04
        bar.box((x - 0.005, -0.005, bar_z + 0.013), (x + 0.005, 0.005, bar_z + 0.02), "DarkMetal")
    return m


# --- Fences, hedges and flowers -----------------------------------------------------

def _picket_row(p, x_from, x_to, height=1.0, y=0.0, mat="FenceWhite"):
    w, gap = 0.075, 0.07
    n = max(1, int((x_to - x_from + gap) / (w + gap)))
    span = n * w + (n - 1) * gap
    x = x_from + ((x_to - x_from) - span) / 2
    point = [(0, 0), (w, 0), (w, height - 0.06), (w / 2, height), (0, height - 0.06)]
    for _ in range(n):
        p.prism(point, 0.02, mat, at(x, y + 0.01, 0, rx=90))
        x += w + gap


def _fence_post(p, x):
    p.box((x - 0.045, -0.045, 0), (x + 0.045, 0.045, 1.05), "FenceWhite")
    p.box((x - 0.06, -0.06, 1.05), (x + 0.06, 0.06, 1.09), "FenceWhite")
    p.prism([(-0.06, 0), (0.06, 0), (0, 0.07)], 0.12, "FenceWhite", at(x, 0.06, 1.09, rx=90))


def _rails(p, x_from, x_to, y=0.01):
    for z in (0.25, 0.75):
        p.box((x_from, y, z - 0.035), (x_to, y + 0.03, z + 0.035), "FenceWhite")


@model("fence_picket", G, "2 m white picket fence piece, running left-right (Godot X). Center origin, posts at both ends, so pieces snap end to end on the 2 m snap.")
def fence_picket(m):
    p = m.root
    for x in (-1, 1):
        _fence_post(p, x)
    _rails(p, -0.955, 0.955)
    _picket_row(p, -0.94, 0.94)
    return m


@model("fence_picket_gate", G, "2 m picket fence piece with a 1 m gate in the middle. The 'Gate' child swings on its hinge (left side), so the game can open it.")
def fence_picket_gate(m):
    p = m.root
    for x in (-1, 1, -0.55, 0.55):
        _fence_post(p, x)
    for a, b in ((-0.955, -0.595), (0.595, 0.955)):
        _rails(p, a, b)
        _picket_row(p, a + 0.015, b - 0.015)
    gate = m.part("Gate", pivot=(-0.5, 0.0, 0.0))
    _rails(gate, -0.49, 0.49)
    _picket_row(gate, -0.48, 0.48, height=0.95)
    # Z brace on the back
    gate.block((0.03, 0.025, 0.72), "FenceWhite", at(0, 0.045, 0.5, ry=-50))
    gate.box((0.42, -0.04, 0.5), (0.46, -0.01, 0.56), "DarkMetal")  # latch
    return m


@model("hedge_trimmed", G, "2 m long, 1 m tall boxy hedge, running left-right (Godot X). Center origin; pieces snap end to end on the 2 m snap.")
def hedge_trimmed(m):
    p = m.root
    r = m.rand
    p.rounded_box((-1.0, -0.34, 0.08), (1.0, 0.34, 0.95), "BoxwoodGreen", bevel=0.1)
    # Leafy bumps along the top and sides (kept inside the 2 m length)
    for i in range(6):
        x = -0.75 + i * 0.3 + r.uniform(-0.04, 0.04)
        p.ball((x, r.uniform(-0.08, 0.08), 0.9), 0.22, "BoxwoodLight" if i % 2 else "BoxwoodGreen",
               scale=(1.2, 1.2, 0.55), detail=1)
    for i in range(14):
        s = 1 if i % 2 else -1
        x = -0.66 + (i // 2) * 0.22 + s * 0.06 + r.uniform(-0.03, 0.03)
        p.ball((x, s * 0.3, r.uniform(0.3, 0.75)), 0.24, "BoxwoodLight" if i % 3 else "BoxwoodGreen",
               scale=(1.0, 0.35, 0.8), detail=1)
    # A few stems peeking out at the bottom
    for x in (-0.7, -0.2, 0.3, 0.75):
        p.box((x - 0.03, -0.34, 0), (x + 0.03, -0.30, 0.12), "HedgeStem")
    return m


FLOWER_COLORS = ["FlowerRed", "FlowerYellow", "FlowerPink", "FlowerPurple", "FlowerWhite"]


@model("flower_bed", G, "2 x 1 m raised flower bed with a brick edge, mulch and mixed flowers. Long side left-right (Godot X).")
def flower_bed(m):
    p = m.root
    r = m.rand
    w, d = 2.0, 1.0
    # Brick edge
    e = 0.1
    p.box((-w / 2, -d / 2, 0), (w / 2, -d / 2 + e, 0.15), "BedEdge")
    p.box((-w / 2, d / 2 - e, 0), (w / 2, d / 2, 0.15), "BedEdge")
    p.box((-w / 2, -d / 2 + e, 0), (-w / 2 + e, d / 2 - e, 0.15), "BedEdge")
    p.box((w / 2 - e, -d / 2 + e, 0), (w / 2, d / 2 - e, 0.15), "BedEdge")
    p.box((-w / 2 + e, -d / 2 + e, 0), (w / 2 - e, d / 2 - e, 0.12), "Mulch")
    # Leafy clumps with flowers on top, in a loose grid
    i = 0
    for row in range(3):
        for col in range(7):
            x = -0.78 + col * 0.26 + r.uniform(-0.04, 0.04)
            y = -0.27 + row * 0.27 + r.uniform(-0.04, 0.04)
            p.ball((x, y, 0.17), 0.11, "LeafGreen", scale=(1, 1, 0.6), detail=1)
            stem_h = r.uniform(0.16, 0.26)
            p.box((x - 0.008, y - 0.008, 0.15), (x + 0.008, y + 0.008, 0.15 + stem_h), "LeafGreen")
            color = FLOWER_COLORS[(i + row) % len(FLOWER_COLORS)]
            p.ball((x, y, 0.15 + stem_h), 0.05, color, scale=(1, 1, 0.55), detail=1)
            p.ball((x, y, 0.15 + stem_h + 0.02), 0.018, "FlowerYellow" if color != "FlowerYellow" else "HedgeStem", detail=1)
            i += 1
    return m


# --- Places to sit and sell lemonade ------------------------------------------------

@model("bench", G, "1.8 m park bench. The seat faces the front (Godot +Z).")
def bench(m):
    p = m.root
    L = 1.8
    # Seat slats (front is -Y)
    for y in (-0.2, -0.06, 0.08):
        p.box((-L / 2, y - 0.055, 0.42), (L / 2, y + 0.055, 0.46), "BenchWood")
    # Back slats, tilted back a little
    for z in (0.62, 0.78):
        p.block((L, 0.03, 0.11), "BenchWood", at(0, 0.2 + (z - 0.5) * 0.18, z, rx=-12))
    # Iron side frames
    for x in (-0.75, 0.75):
        p.box((x - 0.03, -0.25, 0), (x + 0.03, -0.2, 0.42), "DarkMetal")  # front leg
        p.block((0.06, 0.05, 0.9), "DarkMetal", at(x, 0.2, 0.45, rx=-12))  # back leg + back
        p.box((x - 0.03, -0.25, 0.38), (x + 0.03, 0.2, 0.42), "DarkMetal")  # seat support
        p.box((x - 0.035, -0.27, 0.62), (x + 0.035, 0.18, 0.66), "DarkMetal")  # armrest
        p.box((x - 0.025, -0.25, 0.46), (x + 0.025, -0.21, 0.62), "DarkMetal")
    return m


@model("picnic_table", G, "Classic wooden picnic table with attached benches, 1.8 m long (Godot X).")
def picnic_table(m):
    p = m.root
    L = 1.8
    # Table top: 5 planks
    for i in range(5):
        y = -0.36 + i * 0.18
        p.box((-L / 2, y - 0.085, 0.72), (L / 2, y + 0.085, 0.76), "PicnicWood")
    # Bench seats: 2 planks on each side
    for s in (-1, 1):
        for k in (0, 1):
            y = s * (0.62 + k * 0.14)
            p.box((-L / 2, y - 0.065, 0.42), (L / 2, y + 0.065, 0.46), "PicnicWood")
    # A-frame legs and the bar that holds the seats
    for x in (-0.65, 0.65):
        for s in (-1, 1):
            # From under the table edge down and out to the ground
            top = (s * 0.3, 0.72)
            bottom = (s * 0.62, 0.0)
            dy, dz = bottom[0] - top[0], bottom[1] - top[1]
            length = math.hypot(dy, dz)
            angle = math.degrees(math.atan2(dy, -dz))
            p.block((0.06, 0.09, length), "PicnicWood",
                    at(x, (top[0] + bottom[0]) / 2, (top[1] + bottom[1]) / 2, rx=angle))
        p.box((x - 0.035, -0.84, 0.36), (x + 0.035, 0.84, 0.42), "PicnicWood")
        p.box((x - 0.035, -0.4, 0.66), (x + 0.035, 0.4, 0.72), "PicnicWood")
    return m


@model("lemonade_stand", G, "Kid's wooden lemonade stand with a striped roof, a LEMONADE sign, a pitcher and cups. The counter faces the front (Godot +Z).")
def lemonade_stand(m):
    p = m.root
    W, D = 1.6, 0.7
    x0, x1, y0, y1 = -W / 2, W / 2, -D / 2, D / 2
    # Corner posts
    for x in (x0, x1 - 0.07):
        p.box((x, y0, 0), (x + 0.07, y0 + 0.07, 1.75), "StandWood")
        p.box((x, y1 - 0.07, 0), (x + 0.07, y1, 1.95), "StandWood")
    # Front panel with stripes, and side panels
    p.box((x0 + 0.07, y0, 0.08), (x1 - 0.07, y0 + 0.03, 0.9), "StandWhite")
    stripe = (x1 - x0 - 0.14) / 9
    for i in range(1, 9, 2):
        xs = x0 + 0.07 + i * stripe
        p.box((xs, y0 - 0.005, 0.08), (xs + stripe, y0, 0.9), "LemonYellow")
    for x in (x0, x1 - 0.03):
        p.box((x, y0 + 0.07, 0.08), (x + 0.03, y1 - 0.07, 0.9), "StandWhite")
    # Counter
    p.box((x0 - 0.05, y0 - 0.08, 0.9), (x1 + 0.05, y1, 0.95), "StandWood")
    # A big lemon on the front
    p.ball((0, y0 - 0.03, 0.5), 0.16, "LemonYellow", scale=(1.3, 0.35, 1), detail=2)
    p.ball((0.22, y0 - 0.04, 0.53), 0.05, "LeafGreen", scale=(1.5, 0.3, 0.7), detail=1)
    # Sign board with letters
    p.box((x0 + 0.04, y0 + 0.01, 1.42), (x1 - 0.04, y0 + 0.05, 1.7), "LemonYellow")
    p.text("LEMONADE", 0.17, "SignBlue", at(0, y0 + 0.01, 1.56, rx=90), depth=0.012)
    # Striped roof sloping down to the front
    slope = math.degrees(math.atan2(0.2, D))
    n = 8
    sw = (W + 0.3) / n
    for i in range(n):
        x = -(W + 0.3) / 2 + (i + 0.5) * sw
        mat = "LemonYellow" if i % 2 == 0 else "StandWhite"
        p.block((sw, D + 0.35, 0.04), mat, at(x, 0.0, 1.87, rx=slope))
    # Pitcher and cups on the counter
    p.cylinder((-0.35, y0 + 0.15, 0.95), 0.08, 0.22, "LemonYellow", segments=10)
    p.cylinder((-0.35, y0 + 0.15, 1.17), 0.085, 0.03, "StandWhite", segments=10)
    p.box((-0.27, y0 + 0.13, 1.0), (-0.24, y0 + 0.17, 1.12), "StandWhite")  # handle
    for i, x in enumerate((0.05, 0.2, 0.35)):
        p.cylinder((x, y0 + 0.12, 0.95), 0.035, 0.1, "CupRed" if i != 1 else "SignBlue",
                   segments=8, radius_top=0.045)
    return m


# --- Fall leaves ----------------------------------------------------------------------

LEAF_COLORS = ["LeafOrange", "LeafRed", "LeafYellow", "LeafOrange", "LeafBrown"]
LEAF_SHAPE = [(0.0, -0.07), (0.035, -0.02), (0.03, 0.03), (0.0, 0.07), (-0.03, 0.03), (-0.035, -0.02)]


@model("leaf_pile", G, "A heap of fall leaves, 1.6 m across. Use props/leaf_pile.tscn in the game: the leaves scatter when the bike rides through.")
def leaf_pile(m):
    p = m.root
    r = m.rand
    R, H = 0.8, 0.42
    # Leafy mound underneath, then lots of loose leaves lying on it
    p.dome((0, 0, 0), R, "LeafBrown", scale=(1.0, 1.0, H / R), detail=2)
    for i in range(190):
        a = r.uniform(0, 2 * math.pi)
        d = R * math.sqrt(r.uniform(0, 1)) * 0.97
        x, y = d * math.cos(a), d * math.sin(a)
        z = H * math.sqrt(max(0.0, 1 - (d / R) ** 2)) + 0.006
        size = r.uniform(1.2, 2.0)
        shape = [(sx * size, sy * size) for sx, sy in LEAF_SHAPE]
        # Lie flat on the heap: turn the leaf to face out from its surface
        normal = Vector((x / R ** 2, y / R ** 2, max(z, 0.02) / H ** 2)).normalized()
        lie = Vector((0, 0, 1)).rotation_difference(normal).to_matrix().to_4x4()
        xf = Matrix.Translation((x, y, z)) @ lie @ at(rx=r.uniform(-12, 12), rz=r.uniform(0, 360))
        p.prism(shape, 0.004, LEAF_COLORS[i % len(LEAF_COLORS)], xf)
    return m
