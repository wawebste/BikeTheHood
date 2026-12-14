"""Neighbors, kids on bikes and scooters, pets and squirrels.

Everyone is built from simple chunky shapes (storybook low poly, like the
rest of the street) and split into parts that the game moves by itself, so
there is no skeleton or animation to keep up in Blender:

  People   Hips > Torso > Head, ArmL, ArmR      Hips > LegL > ShinL
                                                Hips > LegR > ShinR
  Bike     Bike > Fork > WheelF, Bike > WheelB, Bike > Crank
  Scooter  Scooter > Bar > WheelF, Scooter > WheelB
  Animals  Body > Head, Tail, LegFL, LegFR, LegBL, LegBR
           (the squirrel has LegsF and LegsB)

Each part's origin sits at its joint (hip, knee, shoulder, neck, axle,
steering tube). The game finds parts by these names; keep them if you change
a model. Riders are exported sitting on their bike (Part.rotation), so they
look right in the Builder too.

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is
up. Sizes are meters. People and animals are real size; the props scenes
make the squirrels a bit bigger so kids can spot them.
"""

import math

from mathutils import Matrix, Vector

from . import model
from .kit import PALETTE, Part

G = "people"


def _srgb(r, g, b, rough=0.8, metal=0.0):
    """Colors here are written as sRGB (like a color picker) and stored linear."""
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (round(lin(r), 4), round(lin(g), 4), round(lin(b), 4), rough, metal)


PALETTE.update({
    # Skin
    "SkinLight": _srgb(0.96, 0.80, 0.68, 0.7),
    "SkinTan": _srgb(0.86, 0.65, 0.49, 0.7),
    "SkinBrown": _srgb(0.62, 0.42, 0.28, 0.7),
    "SkinDeep": _srgb(0.40, 0.26, 0.17, 0.7),
    "EyeDark": _srgb(0.07, 0.06, 0.06, 0.3),
    "Cheek": _srgb(0.95, 0.55, 0.52, 0.7),
    # Hair
    "HairBrown": _srgb(0.36, 0.22, 0.12, 0.85),
    "HairBlonde": _srgb(0.90, 0.74, 0.44, 0.85),
    "HairBlack": _srgb(0.10, 0.08, 0.07, 0.85),
    "HairGrey": _srgb(0.78, 0.77, 0.75, 0.85),
    "HairRed": _srgb(0.66, 0.30, 0.12, 0.85),
    # Clothes
    "FlannelRed": _srgb(0.72, 0.18, 0.15),
    "SweaterTeal": _srgb(0.20, 0.52, 0.55),
    "CardiganLavender": _srgb(0.66, 0.58, 0.80),
    "VestGreen": _srgb(0.27, 0.40, 0.25),
    "ShirtCream": _srgb(0.93, 0.89, 0.79),
    "ShirtMustard": _srgb(0.86, 0.66, 0.20),
    "Jeans": _srgb(0.24, 0.32, 0.47),
    "Khaki": _srgb(0.70, 0.62, 0.45),
    "PantsDark": _srgb(0.21, 0.21, 0.24),
    "Boots": _srgb(0.42, 0.26, 0.15, 0.7),
    "SneakerWhite": _srgb(0.93, 0.93, 0.91, 0.6),
    "SneakerGrey": _srgb(0.50, 0.52, 0.56, 0.6),
    "SneakerNavy": _srgb(0.16, 0.20, 0.35, 0.6),
    "FlatCap": _srgb(0.45, 0.40, 0.33, 0.9),
    "CapBlue": _srgb(0.18, 0.35, 0.65, 0.7),
    # Kids (the reference photo: navy hoodie + blue helmet + green bike, grey
    # shirt + red helmet, and the little girl in pink on her scooter)
    "HoodieNavy": _srgb(0.14, 0.18, 0.32),
    "ShortsDark": _srgb(0.20, 0.20, 0.22),
    "ShirtGrey": _srgb(0.56, 0.62, 0.68),
    "ShirtOrange": _srgb(0.95, 0.55, 0.16),
    "ShirtPink": _srgb(0.98, 0.46, 0.70),
    "PantsWhite": _srgb(0.94, 0.92, 0.91),
    "PolkaPink": _srgb(0.96, 0.62, 0.76),
    "ShoePink": _srgb(0.96, 0.48, 0.70, 0.6),
    "HelmetBlue": _srgb(0.16, 0.46, 0.86, 0.35),
    "HelmetRed": _srgb(0.86, 0.18, 0.15, 0.35),
    "HelmetGreen": _srgb(0.28, 0.72, 0.36, 0.35),
    "HelmetPink": _srgb(0.99, 0.58, 0.78, 0.35),
    "HelmetPurple": _srgb(0.64, 0.42, 0.84, 0.35),
    "HelmetWhite": _srgb(0.95, 0.95, 0.95, 0.35),
    # Bikes and scooters
    "BikeGreen": _srgb(0.48, 0.78, 0.20, 0.4, 0.2),
    "BikeRed": _srgb(0.82, 0.16, 0.13, 0.4, 0.2),
    "ScooterPink": _srgb(0.97, 0.42, 0.68, 0.4, 0.1),
    "ScooterBlue": _srgb(0.16, 0.56, 0.88, 0.4, 0.1),
    "Tire": _srgb(0.08, 0.08, 0.09, 0.9),
    "Rim": _srgb(0.72, 0.74, 0.76, 0.35, 0.7),
    "SeatBlack": _srgb(0.10, 0.10, 0.11, 0.7),
    "DeckGrip": _srgb(0.18, 0.18, 0.20, 0.95),
    "GripWhite": _srgb(0.94, 0.94, 0.92, 0.7),
    # Animals
    "FurGolden": _srgb(0.86, 0.62, 0.30, 0.95),
    "FurCream": _srgb(0.96, 0.89, 0.74, 0.95),
    "FurWhite": _srgb(0.95, 0.94, 0.92, 0.95),
    "FurBrown": _srgb(0.46, 0.29, 0.16, 0.95),
    "FurOrange": _srgb(0.93, 0.56, 0.22, 0.95),
    "FurBlack": _srgb(0.12, 0.11, 0.11, 0.95),
    "FurSquirrel": _srgb(0.56, 0.52, 0.49, 0.95),
    "FurSquirrelWarm": _srgb(0.62, 0.48, 0.36, 0.95),
    "Nose": _srgb(0.10, 0.08, 0.08, 0.4),
    "Tongue": _srgb(0.92, 0.46, 0.52, 0.5),
    "CollarRed": _srgb(0.85, 0.15, 0.15, 0.6),
    "CollarBlue": _srgb(0.15, 0.40, 0.85, 0.6),
    "TagGold": _srgb(0.95, 0.78, 0.30, 0.3, 0.8),
    "AcornBrown": _srgb(0.55, 0.36, 0.18, 0.8),
    "AcornCap": _srgb(0.36, 0.24, 0.13, 0.9),
    # Rake
    "RakeGreen": _srgb(0.30, 0.62, 0.30, 0.5),
})


# --- Little shape helpers -----------------------------------------------------

def _tube(p, a, b, radius, mat, segments=6, radius_b=None):
    """A round rod from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    p.cylinder((0, 0, 0), radius, d.length, mat, segments=segments,
               radius_top=radius_b, xf=Matrix.Translation(a) @ rot)


def _wheel(p, center, radius, mat_tire="Tire", mat_rim="Rim", width=0.05, hub=True):
    """A wheel standing up, rolling along Y (axle along X)."""
    c = Vector(center)
    turn = Matrix.Translation(c) @ Matrix.Rotation(math.radians(90), 4, "Y")
    p.ring((0, 0, 0), radius - width * 0.5, width * 0.5, mat_tire, segments=12, sides=4, xf=turn)
    if hub:
        p.cylinder((0, 0, -width * 0.4), radius * 0.25, width * 0.8, mat_rim, segments=8, xf=turn)
        # Two spokes crossing, so you can see it spin
        for a in (0, 90):
            p.block((0.01, radius * 1.6, 0.02), mat_rim,
                    Matrix.Translation(c) @ Matrix.Rotation(math.radians(a), 4, "X"))


# --- People -------------------------------------------------------------------

# Body shapes. All heights in meters from the feet.
ADULT = dict(h=1.74, head_r=0.13, shoulder=1.40, hip=0.88, knee=0.47, w=1.0, limb=1.0)
KID = dict(h=1.22, head_r=0.13, shoulder=0.90, hip=0.55, knee=0.29, w=0.72, limb=0.78)
TODDLER = dict(h=0.95, head_r=0.125, shoulder=0.68, hip=0.40, knee=0.21, w=0.62, limb=0.70)


def person(m, body, look, at=(0, 0, 0)):
    """Build a person standing at `at` (feet), facing -Y. Returns the parts.

    look keys: skin, hair, hair_style (short, long, ponytail, bun, curly,
    bald), shirt, sleeves (long, short), pants, shorts (bool), shoes,
    hat (None, cap, flatcap, helmet), hat_color, hat_color2, beard,
    socks, polka (color dots on the pants).
    """
    ox, oy, oz = at
    s = body["w"]
    L = body["limb"]
    hr = body["head_r"]
    hip_z, knee_z, sh_z = body["hip"], body["knee"], body["shoulder"]
    head_z = body["h"] - hr * 1.02

    def V(x, y, z):
        return (ox + x, oy + y, oz + z)

    skin, shirt, pants = look["skin"], look["shirt"], look["pants"]
    shorts = look.get("shorts", False)

    hips = m.part("Hips", pivot=V(0, 0, hip_z))
    hips.rounded_box(V(-0.17 * s, -0.10 * s, hip_z - 0.10 * L), V(0.17 * s, 0.10 * s, hip_z + 0.08 * L), pants, bevel=0.04 * s)

    torso = hips.add_child(Part("Torso", V(0, 0, hip_z + 0.05)))
    top = sh_z + 0.05 * s
    torso.rounded_box(V(-0.19 * s, -0.11 * s, hip_z - 0.02), V(0.19 * s, 0.11 * s, top), shirt, bevel=0.06 * s)
    if look.get("vest"):
        torso.box(V(-0.195 * s, -0.115 * s, hip_z + 0.05), V(-0.04 * s, -0.10 * s, top - 0.04), look["vest"])
        torso.box(V(0.04 * s, -0.115 * s, hip_z + 0.05), V(0.195 * s, -0.10 * s, top - 0.04), look["vest"])
    if look.get("hood"):  # hoodie: a hood lump behind the neck and a pocket
        torso.ball(V(0, 0.10 * s, top - 0.02), 0.10 * s, shirt, scale=(1.3, 0.7, 0.6))
        torso.box(V(-0.10 * s, -0.12 * s, hip_z + 0.08), V(0.10 * s, -0.10 * s, hip_z + 0.20 * L), look["hood"])

    # Head on a neck
    head = torso.add_child(Part("Head", V(0, 0, sh_z + 0.03)))
    head.cylinder(V(0, 0, sh_z), 0.05 * s + 0.01, head_z - sh_z - hr * 0.6, skin, segments=6)
    head.ball(V(0, 0, head_z), hr, skin, scale=(0.95, 0.95, 1.0), detail=2)
    ey = -hr * 0.9
    for x in (-0.42, 0.42):
        head.ball(V(x * hr, ey, head_z + 0.08 * hr), 0.14 * hr, "EyeDark", detail=1)
        head.ball(V(x * hr * 1.35, ey * 0.9, head_z - 0.25 * hr), 0.16 * hr, "Cheek", scale=(1, 0.4, 0.7), detail=1)
    head.ball(V(0, -hr * 1.0, head_z - 0.12 * hr), 0.13 * hr, skin, detail=1)  # nose
    for x in (-1, 1):
        head.ball(V(x * hr * 0.95, 0, head_z), 0.2 * hr, skin, scale=(0.5, 1, 1.2), detail=1)  # ears
    _hair(head, look, hr, V(0, 0, head_z))
    if look.get("beard"):
        head.ball(V(0, -hr * 0.62, head_z - hr * 0.62), hr * 0.5, look["beard"], scale=(1.25, 0.7, 0.62), detail=1)

    # Arms hang from the shoulders; a hand on the end
    arm_len = sh_z - (hip_z - 0.06 * L)
    arms = []
    for side, name in ((1, "ArmL"), (-1, "ArmR")):
        x = side * (0.19 * s + 0.055 * L)
        arm = torso.add_child(Part(name, V(x, 0, sh_z - 0.02)))
        sleeve = arm_len * (0.85 if look.get("sleeves", "long") == "long" else 0.35)
        arm.cylinder(V(x, 0, sh_z - 0.02 - sleeve), 0.058 * L, sleeve + 0.04, shirt, segments=6)
        arm.cylinder(V(x, 0, sh_z - arm_len), 0.045 * L, arm_len - sleeve, skin, segments=6)
        arm.ball(V(x, 0, sh_z - arm_len - 0.01), 0.058 * L, skin, detail=1)
        arms.append(arm)

    # Legs: thigh from the hip, shin (with its shoe) from the knee
    legs = []
    for side, name in ((1, "L"), (-1, "R")):
        x = side * 0.09 * s
        leg = hips.add_child(Part("Leg" + name, V(x, 0, hip_z - 0.03)))
        leg.cylinder(V(x, 0, knee_z - 0.02), 0.078 * L, hip_z - knee_z + 0.03, pants, segments=7)
        shin = leg.add_child(Part("Shin" + name, V(x, 0, knee_z)))
        ankle = 0.085 * L
        if shorts:
            shin.cylinder(V(x, 0, knee_z - 0.06), 0.072 * L, 0.08, pants, segments=7)
            shin.cylinder(V(x, 0, ankle), 0.055 * L, knee_z - ankle - 0.05, skin, segments=6)
            if look.get("socks"):
                shin.cylinder(V(x, 0, ankle), 0.058 * L, 0.10 * L, look["socks"], segments=6)
        else:
            shin.cylinder(V(x, 0, ankle), 0.066 * L, knee_z - ankle + 0.02, pants, segments=7)
            if look.get("polka"):
                for i in range(4):
                    zz = ankle + (i + 0.6) * (knee_z - ankle) / 4.2
                    a = i * 2.1 + side
                    shin.ball(V(x + 0.066 * L * math.cos(a), 0.066 * L * math.sin(a), zz), 0.018 * L, look["polka"], detail=1)
        shin.rounded_box(V(x - 0.06 * L, -0.17 * L, 0), V(x + 0.06 * L, 0.07 * L, ankle + 0.03), look["shoes"], bevel=0.025 * L)
        legs.append((leg, shin))
    return dict(hips=hips, torso=torso, head=head, arms=arms, legs=legs)


def _hair(head, look, hr, c):
    style = look.get("hair_style", "short")
    hair = look.get("hair", "HairBrown")
    cx, cy, cz = c
    hat = look.get("hat")
    if style != "bald" and hat != "helmet":
        # A cap of hair over the top and back of the head
        head.dome((cx, cy + hr * 0.12, cz + hr * 0.28), hr * 1.0, hair, scale=(1.04, 1.04, 0.8), detail=2)
        head.ball((cx, cy + hr * 0.5, cz - hr * 0.05), hr * 0.8, hair, scale=(1.15, 0.7, 0.95), detail=1)
    elif style == "bald":
        head.ball((cx, cy + hr * 0.4, cz - hr * 0.2), hr * 0.85, hair, scale=(1.08, 0.7, 0.6), detail=1)
    if style == "long":
        head.box((cx - hr * 0.95, cy - hr * 0.1, cz - hr * 1.6), (cx + hr * 0.95, cy + hr * 0.9, cz), hair)
    elif style == "ponytail":
        head.ball((cx, cy + hr * 1.15, cz - hr * 0.1), hr * 0.32, hair, detail=1)
        head.cylinder((cx, cy + hr * 1.25, cz - hr * 1.3), hr * 0.25, hr * 1.2, hair, segments=6, radius_top=hr * 0.3)
    elif style == "bun":
        head.ball((cx, cy + hr * 0.55, cz + hr * 0.85), hr * 0.42, hair, detail=1)
    elif style == "curly":
        for (x, y, z) in ((-0.95, 0.55, -0.35), (0.95, 0.55, -0.35), (-0.55, 0.95, -0.5), (0.55, 0.95, -0.5),
                          (0, 1.05, -0.6), (-0.9, 0.3, -0.05), (0.9, 0.3, -0.05)):
            head.ball((cx + x * hr, cy + y * hr, cz + z * hr), hr * 0.3, hair, detail=1)

    if hat == "cap":
        head.dome((cx, cy, cz + hr * 0.15), hr * 1.08, look["hat_color"], scale=(1, 1, 0.85), detail=2)
        head.box((cx - hr * 0.7, cy - hr * 1.65, cz + hr * 0.22), (cx + hr * 0.7, cy - hr * 0.6, cz + hr * 0.3), look["hat_color"])
    elif hat == "flatcap":
        head.dome((cx, cy + hr * 0.05, cz + hr * 0.3), hr * 1.1, look["hat_color"], scale=(1.02, 1.1, 0.55), detail=2)
        head.box((cx - hr * 0.75, cy - hr * 1.3, cz + hr * 0.28), (cx + hr * 0.75, cy - hr * 0.7, cz + hr * 0.36), look["hat_color"])
    elif hat == "helmet":
        col, col2 = look["hat_color"], look.get("hat_color2", look["hat_color"])
        head.dome((cx, cy + hr * 0.18, cz + hr * 0.22), hr * 1.15, col, scale=(1.0, 1.12, 0.95), detail=2)
        # Brim over the forehead and two stripes along the top
        head.box((cx - hr * 0.7, cy - hr * 1.18, cz + hr * 0.3), (cx + hr * 0.7, cy - hr * 0.85, cz + hr * 0.42), col)
        for x in (-0.38, 0.38):
            head.box((cx + (x - 0.09) * hr, cy - hr * 0.6, cz + hr * 1.05), (cx + (x + 0.09) * hr, cy + hr * 0.9, cz + hr * 1.18), col2)
        # Strap down past the ears
        for x in (-1, 1):
            head.box((cx + x * hr * 0.97 - 0.006, cy - hr * 0.05, cz - hr * 0.85), (cx + x * hr * 0.97 + 0.006, cy + hr * 0.08, cz + hr * 0.3), "SeatBlack")


# --- Rides --------------------------------------------------------------------

def kid_bike(m, frame_mat):
    """A kid's 16-inch bike. Returns the seat point, grips and pedal axle."""
    R = 0.21
    rear_y, front_y = 0.37, -0.40
    bb = Vector((0, 0.02, 0.20))
    seat = Vector((0, 0.17, 0.58))
    head_top = Vector((0, -0.30, 0.62))
    head_bot = Vector((0, -0.33, 0.48))

    bike = m.part("Bike", pivot=(0, 0, 0))
    # Frame
    _tube(bike, bb, seat - Vector((0, 0, 0.05)), 0.022, frame_mat)               # seat tube
    _tube(bike, seat - Vector((0, 0, 0.07)), head_top, 0.022, frame_mat)          # top tube
    _tube(bike, bb, head_bot, 0.026, frame_mat)                                   # down tube
    _tube(bike, head_bot, head_top, 0.03, frame_mat)                              # head tube
    for x in (-0.05, 0.05):
        _tube(bike, bb + Vector((x * 0.6, 0, 0)), (x, rear_y, R), 0.014, frame_mat)        # chain stays
        _tube(bike, seat - Vector((-x * 0.3, 0, 0.08)), (x, rear_y, R), 0.014, frame_mat)  # seat stays
    _tube(bike, seat - Vector((0, 0, 0.06)), seat, 0.015, "MetalGrey")
    bike.rounded_box(seat + Vector((-0.06, -0.08, 0)), seat + Vector((0.06, 0.07, 0.05)), "SeatBlack", bevel=0.015)
    # Chain ring and chain guard
    turn = Matrix.Translation(bb + Vector((-0.06, 0, 0))) @ Matrix.Rotation(math.radians(90), 4, "Y")
    bike.cylinder((0, 0, -0.005), 0.07, 0.01, "MetalGrey", segments=10, xf=turn)
    bike.box((-0.075, bb.y - 0.02, R - 0.04), (-0.065, rear_y - 0.02, R + 0.04), frame_mat)
    # Rear fender
    bike.box((-0.035, rear_y - 0.18, R + 0.225), (0.035, rear_y + 0.08, R + 0.235), frame_mat)

    wheel_b = bike.add_child(Part("WheelB", (0, rear_y, R)))
    _wheel(wheel_b, (0, rear_y, R), R)

    fork = bike.add_child(Part("Fork", tuple(head_bot)))
    for x in (-0.04, 0.04):
        _tube(fork, (x, head_bot.y, head_bot.z), (x, front_y, R), 0.014, frame_mat)
    stem_top = Vector((0, head_top.y + 0.04, head_top.z + 0.14))
    _tube(fork, head_top, stem_top, 0.018, "MetalGrey")
    grip_l = Vector((0.22, stem_top.y + 0.05, stem_top.z + 0.01))
    grip_r = Vector((-0.22, grip_l.y, grip_l.z))
    _tube(fork, grip_r, grip_l, 0.014, "MetalGrey")
    for g in (grip_l, grip_r):
        _tube(fork, g - Vector((math.copysign(0.07, g.x), 0, 0)), g + Vector((math.copysign(0.02, g.x), 0, 0)), 0.02, "SeatBlack")
    wheel_f = fork.add_child(Part("WheelF", (0, front_y, R)))
    _wheel(wheel_f, (0, front_y, R), R)

    crank = bike.add_child(Part("Crank", tuple(bb)))
    for side, a in ((1, 0.0), (-1, 180.0)):
        # Arm pointing down-forward for the left foot, up-back for the right
        ang = math.radians(a + 200.0)
        end = bb + Vector((side * 0.08, math.sin(ang) * 0.1, -math.cos(ang) * 0.1)) * 1.0
        _tube(crank, bb + Vector((side * 0.07, 0, 0)), end, 0.012, "MetalGrey")
        crank.box(end + Vector((side * 0.01 - 0.035 + side * 0.03, -0.035, -0.01)),
                  end + Vector((side * 0.01 + 0.035 + side * 0.03, 0.035, 0.01)), "SeatBlack")
    return dict(seat=seat, grips=(grip_l, grip_r), bb=bb)


def scooter(m, color, bar_height, three_wheels):
    """A kick scooter. Returns the deck top height and grip points."""
    deck_z = 0.09 if three_wheels else 0.11
    r = 0.055 if three_wheels else 0.07
    front_y, rear_y = -0.30, 0.30
    sc = m.part("Scooter", pivot=(0, 0, 0))
    sc.rounded_box((-0.075, -0.26, deck_z - 0.035), (0.075, 0.26, deck_z), color, bevel=0.012)
    sc.box((-0.065, -0.22, deck_z), (0.065, 0.22, deck_z + 0.004), "DeckGrip")
    sc.box((-0.02, 0.22, r + 0.01), (0.02, rear_y + 0.02, deck_z), color)  # rear fork
    sc.box((-0.04, rear_y - 0.05, r * 2 + 0.005), (0.04, rear_y + 0.07, r * 2 + 0.02), color)  # brake fender
    wheel_b = sc.add_child(Part("WheelB", (0, rear_y, r)))
    _wheel(wheel_b, (0, rear_y, r), r, mat_rim="GripWhite", width=0.035)

    pivot = Vector((0, front_y + 0.04, deck_z - 0.01))
    bar = sc.add_child(Part("Bar", tuple(pivot)))
    top = Vector((0, front_y + 0.06, bar_height))
    _tube(bar, pivot, top, 0.018, color, segments=8)
    _tube(bar, (0, front_y + 0.02, deck_z - 0.04), pivot + Vector((0, 0, 0.06)), 0.028, color, segments=8)
    grip_l = Vector((0.15 if three_wheels else 0.2, top.y, top.z))
    grip_r = Vector((-grip_l.x, top.y, top.z))
    _tube(bar, grip_r, grip_l, 0.014, "MetalGrey")
    for g in (grip_l, grip_r):
        _tube(bar, g - Vector((math.copysign(0.07, g.x), 0, 0)), g + Vector((math.copysign(0.015, g.x), 0, 0)), 0.022, "GripWhite")
    wheel_f = bar.add_child(Part("WheelF", (0, front_y, r)))
    if three_wheels:
        bar.box((-0.12, front_y - 0.03, r - 0.01), (0.12, front_y + 0.05, r + 0.025), color)  # axle bar
        for x in (-0.09, 0.09):
            _wheel(wheel_f, (x, front_y, r), r, mat_rim="GripWhite", width=0.035)
    else:
        for x in (-0.025, 0.025):
            _tube(bar, (x, front_y + 0.02, deck_z - 0.04), (x, front_y, r), 0.01, color)
        _wheel(wheel_f, (0, front_y, r), r, mat_rim="GripWhite", width=0.035)
    return dict(deck_z=deck_z, grips=(grip_l, grip_r))


def _ride_pose(parts, lean=14.0, arm_pitch=-62.0, crank=200.0):
    """Seated pose for the Builder pictures (the game poses riders itself)."""
    parts["torso"].rotation = (lean, 0.0, 0.0)
    for arm in parts["arms"]:
        arm.rotation = (arm_pitch - lean, 0.0, 0.0)
    for i, (leg, shin) in enumerate(parts["legs"]):
        if i == 0:
            leg.rotation, shin.rotation = (-78.0, 0.0, 0.0), (95.0, 0.0, 0.0)
        else:
            leg.rotation, shin.rotation = (-35.0, 0.0, 0.0), (40.0, 0.0, 0.0)


def _rider(m, look, frame, body=KID):
    b = kid_bike(m, frame)
    seat = b["seat"]
    hip_on_seat = seat.z + 0.06
    parts = person(m, body, look, at=(0, seat.y, hip_on_seat - body["hip"]))
    _ride_pose(parts)
    return m


def _scooter_rider(m, look, color, body, bar_height, three_wheels):
    s = scooter(m, color, bar_height, three_wheels)
    parts = person(m, body, look, at=(0.05 * body["w"], 0.02, s["deck_z"]))
    # Left foot on the deck, right foot ready to push, hands on the bar
    parts["torso"].rotation = (8.0, 0.0, 0.0)
    for arm in parts["arms"]:
        arm.rotation = (-45.0, 0.0, 0.0)
    leg_r, shin_r = parts["legs"][1]
    leg_r.rotation, shin_r.rotation = (12.0, 0.0, 0.0), (25.0, 0.0, 0.0)
    leg_l, shin_l = parts["legs"][0]
    leg_l.rotation, shin_l.rotation = (-6.0, 0.0, 0.0), (10.0, 0.0, 0.0)
    return m


@model("kid_bike_blue", G, "Kid in a navy hoodie and blue helmet on a green bike (like the reference photo). Parts: Bike, Fork, WheelF, WheelB, Crank + the rider's Hips/Torso/Head/Arm*/Leg*/Shin*.")
def kid_bike_blue(m):
    return _rider(m, dict(skin="SkinLight", hair="HairBrown", shirt="HoodieNavy", hood="HoodieNavy",
                          pants="ShortsDark", shorts=True, socks="SneakerWhite", shoes="SneakerNavy",
                          hat="helmet", hat_color="HelmetBlue", hat_color2="HelmetWhite"), "BikeGreen")


@model("kid_bike_red", G, "Kid in a grey shirt and red helmet on a red bike.")
def kid_bike_red(m):
    return _rider(m, dict(skin="SkinBrown", hair="HairBlack", shirt="ShirtGrey", pants="PantsDark",
                          shoes="SneakerGrey", hat="helmet", hat_color="HelmetRed", hat_color2="SeatBlack"), "BikeRed")


@model("kid_scooter_pink", G, "Little girl in pink with a pink helmet on a pink three-wheel scooter. Parts: Scooter, Bar, WheelF, WheelB + the rider's parts.")
def kid_scooter_pink(m):
    look = dict(skin="SkinLight", hair="HairBlonde", hair_style="curly", shirt="ShirtPink",
                pants="PantsWhite", polka="PolkaPink", shoes="ShoePink",
                hat="helmet", hat_color="HelmetPink", hat_color2="HelmetPurple")
    return _scooter_rider(m, look, "ScooterPink", TODDLER, 0.62, True)


@model("kid_scooter_orange", G, "Kid in an orange shirt and green helmet on a blue scooter.")
def kid_scooter_orange(m):
    look = dict(skin="SkinTan", hair="HairRed", shirt="ShirtOrange", sleeves="short",
                pants="Jeans", shoes="SneakerWhite", hat="helmet", hat_color="HelmetGreen", hat_color2="HelmetWhite")
    return _scooter_rider(m, look, "ScooterBlue", KID, 0.82, False)


@model("neighbor_dad", G, "Neighbor in a red flannel shirt and jeans, with a beard. Parts: Hips/Torso/Head/ArmL/ArmR/LegL/ShinL/LegR/ShinR.")
def neighbor_dad(m):
    person(m, ADULT, dict(skin="SkinTan", hair="HairBrown", beard="HairBrown", shirt="FlannelRed",
                          pants="Jeans", shoes="Boots"))
    return m


@model("neighbor_mom", G, "Neighbor in a teal sweater with a ponytail.")
def neighbor_mom(m):
    body = dict(ADULT, h=1.66, shoulder=1.34, hip=0.85, knee=0.45, w=0.92)
    person(m, body, dict(skin="SkinDeep", hair="HairBlack", hair_style="ponytail", shirt="SweaterTeal",
                         pants="PantsDark", shoes="SneakerWhite"))
    return m


@model("neighbor_grandma", G, "Grandma in a lavender cardigan with a grey bun.")
def neighbor_grandma(m):
    body = dict(ADULT, h=1.58, shoulder=1.27, hip=0.80, knee=0.43, w=0.95)
    person(m, body, dict(skin="SkinLight", hair="HairGrey", hair_style="bun", shirt="CardiganLavender",
                         pants="Khaki", shoes="SneakerWhite"))
    return m


@model("neighbor_grandpa", G, "Grandpa in a green vest and flat cap.")
def neighbor_grandpa(m):
    person(m, ADULT, dict(skin="SkinBrown", hair="HairGrey", hair_style="bald", shirt="ShirtCream",
                          vest="VestGreen", pants="Khaki", shoes="Boots", hat="flatcap", hat_color="FlatCap"))
    return m


@model("neighbor_teen", G, "Older kid in a mustard shirt and a blue cap.")
def neighbor_teen(m):
    body = dict(ADULT, h=1.6, shoulder=1.28, hip=0.82, knee=0.44, w=0.85)
    person(m, body, dict(skin="SkinLight", hair="HairRed", shirt="ShirtMustard", sleeves="short",
                         pants="Jeans", shoes="SneakerGrey", hat="cap", hat_color="CapBlue"))
    return m


@model("rake", G, "Leaf rake the neighbors hold. Handle along Z, tines at the bottom, fanning toward -Y.")
def rake(m):
    p = m.root
    p.cylinder((0, 0, 0.18), 0.016, 1.35, "PostWood", segments=6)
    p.prism([(-0.25, 0.0), (0.25, 0.0), (0.04, 0.2), (-0.04, 0.2)], 0.012, "RakeGreen",
            Matrix.Translation((0, 0.006, 0)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    return m


# --- Animals ------------------------------------------------------------------

def four_legs(m, size, fur, fur2, kind, collar=None):
    """A dog or cat standing on 4 legs, facing -Y. size scales everything."""
    s = size
    cat = kind == "cat"
    body_z = (0.24 if cat else 0.42) * s
    length = (0.42 if cat else 0.62) * s
    width = (0.16 if cat else 0.26) * s
    height = (0.15 if cat else 0.25) * s
    leg_top = body_z - height * 0.2
    body = m.part("Body", pivot=(0, 0, body_z))
    body.rounded_box((-width / 2, -length / 2, body_z - height / 2), (width / 2, length / 2, body_z + height / 2), fur, bevel=0.05 * s)
    body.ball((0, -length * 0.35, body_z - height * 0.18), width * 0.42, fur2, scale=(1, 1.2, 0.8), detail=1)  # chest
    if kind == "spotted":
        for (x, y, z, r) in ((0.5, 0.1, 0.4, 0.09), (-0.5, -0.12, 0.3, 0.07), (0.1, 0.3, 0.5, 0.08)):
            body.ball((x * width, y * length * 2, body_z + z * height), r * s, fur2, scale=(1, 1.3, 0.8), detail=1)
    neck = Vector((0, -length * 0.42, body_z + height * 0.35))
    head = body.add_child(Part("Head", tuple(neck)))
    hr = (0.085 if cat else 0.12) * s
    hc = neck + Vector((0, -hr * 0.6, hr * (0.55 if cat else 1.0)))
    head.ball(hc, hr, fur, scale=(1.0, 1.05, 0.95), detail=2)
    if collar:
        _tube(head, neck + Vector((0, 0, -0.03 * s)), neck + Vector((0, -0.01, 0.02 * s)), hr * 0.85, collar, segments=8)
        head.ball(neck + Vector((0, -hr * 0.85, -0.035 * s)), 0.018 * s, "TagGold", detail=1)
    if cat:
        head.ball(hc + Vector((0, -hr * 0.75, -hr * 0.3)), hr * 0.42, fur2, scale=(1.2, 0.8, 0.8), detail=1)
        head.ball(hc + Vector((0, -hr * 1.08, -hr * 0.12)), hr * 0.12, "Tongue", detail=1)  # pink nose
        for x in (-1, 1):
            head.cylinder(hc + Vector((x * hr * 0.55, 0, hr * 0.55)), hr * 0.38, hr * 0.7, fur, segments=4, radius_top=0.0)
            head.ball(hc + Vector((x * hr * 0.42, -hr * 0.88, hr * 0.12)), hr * 0.16, "EyeDark", scale=(1, 0.6, 1.2), detail=1)
    else:
        snout = hc + Vector((0, -hr * 1.0, -hr * 0.3))
        head.rounded_box(snout - Vector((hr * 0.45, hr * 0.5, hr * 0.32)), snout + Vector((hr * 0.45, hr * 0.4, hr * 0.32)), fur2, bevel=0.02 * s)
        head.ball(snout + Vector((0, -hr * 0.52, hr * 0.2)), hr * 0.2, "Nose", detail=1)
        head.box(snout + Vector((-hr * 0.18, -hr * 0.4, -hr * 0.5)), snout + Vector((hr * 0.18, -hr * 0.05, -hr * 0.3)), "Tongue")
        for x in (-1, 1):
            head.ball(hc + Vector((x * hr * 0.45, -hr * 0.85, hr * 0.25)), hr * 0.14, "EyeDark", detail=1)
            if kind == "spotted":  # perky ears
                head.cylinder(hc + Vector((x * hr * 0.55, 0, hr * 0.6)), hr * 0.32, hr * 0.6, fur2, segments=4, radius_top=0.0)
            else:  # floppy ears
                head.rounded_box(hc + Vector((x * hr * 0.95 - hr * 0.18, -hr * 0.2, -hr * 0.9)),
                                 hc + Vector((x * hr * 0.95 + hr * 0.18, hr * 0.35, hr * 0.4)), fur2, bevel=0.015 * s)
    tail_base = Vector((0, length / 2 - 0.02 * s, body_z + height * 0.3))
    tail = body.add_child(Part("Tail", tuple(tail_base)))
    if cat:
        p1 = tail_base + Vector((0, 0.10 * s, 0.10 * s))
        p2 = p1 + Vector((0, 0.04 * s, 0.16 * s))
        _tube(tail, tail_base, p1, 0.025 * s, fur)
        _tube(tail, p1, p2, 0.025 * s, fur, radius_b=0.02 * s)
        tail.ball(p2, 0.022 * s, fur2, detail=1)
    else:
        tip = tail_base + Vector((0, 0.2 * s, 0.16 * s))
        _tube(tail, tail_base, tip, 0.035 * s, fur, radius_b=0.02 * s)
        if kind != "spotted":
            tail.ball(tail_base.lerp(tip, 0.6), 0.045 * s, fur, scale=(0.8, 1.6, 0.8), detail=1)  # feathery
    leg_r = (0.03 if cat else 0.045) * s
    for name, x, y in (("LegFL", 1, -1), ("LegFR", -1, -1), ("LegBL", 1, 1), ("LegBR", -1, 1)):
        px, py = x * width * 0.32, y * length * 0.34
        leg = body.add_child(Part(name, (px, py, leg_top)))
        leg.cylinder((px, py, 0.03 * s), leg_r, leg_top - 0.03 * s, fur if y > 0 or kind != "golden" else fur, segments=6)
        leg.ball((px, py - 0.015 * s, 0.025 * s), leg_r * 1.25, fur2, scale=(1, 1.3, 0.7), detail=1)
    return m


@model("dog_golden", G, "Friendly golden dog with a red collar. Parts: Body > Head, Tail, LegFL/LegFR/LegBL/LegBR.")
def dog_golden(m):
    return four_legs(m, 1.0, "FurGolden", "FurCream", "golden", collar="CollarRed")


@model("dog_spotted", G, "Small white dog with brown spots and perky ears, blue collar.")
def dog_spotted(m):
    return four_legs(m, 0.62, "FurWhite", "FurBrown", "spotted", collar="CollarBlue")


@model("cat_orange", G, "Orange cat with a cream chest and tail tip.")
def cat_orange(m):
    return four_legs(m, 1.0, "FurOrange", "FurCream", "cat")


@model("cat_black", G, "Black cat with white socks (tuxedo).")
def cat_black(m):
    return four_legs(m, 1.0, "FurBlack", "FurWhite", "cat")


@model("squirrel", G, "Grey squirrel with a big bushy tail. Parts: Body > Head, Tail, LegsF, LegsB.")
def squirrel(m):
    fur, belly = "FurSquirrel", "FurCream"
    bz = 0.075
    body = m.part("Body", pivot=(0, 0, bz))
    body.ball((0, 0.01, bz), 0.06, fur, scale=(0.85, 1.45, 0.9), detail=2)
    body.ball((0, -0.035, bz - 0.02), 0.04, belly, scale=(0.8, 1.2, 0.8), detail=1)
    neck = Vector((0, -0.07, bz + 0.03))
    head = body.add_child(Part("Head", tuple(neck)))
    hc = neck + Vector((0, -0.03, 0.025))
    head.ball(hc, 0.038, fur, scale=(0.9, 1.15, 0.95), detail=2)
    head.ball(hc + Vector((0, -0.035, -0.008)), 0.02, belly, detail=1)
    head.ball(hc + Vector((0, -0.052, 0.0)), 0.008, "Nose", detail=1)
    for x in (-1, 1):
        head.ball(hc + Vector((x * 0.022, -0.026, 0.012)), 0.008, "EyeDark", detail=1)
        head.cylinder(hc + Vector((x * 0.02, 0.008, 0.026)), 0.011, 0.025, fur, segments=4, radius_top=0.0)
    # Bushy tail curling up over the back in an S
    base = Vector((0, 0.08, bz + 0.0))
    tail = body.add_child(Part("Tail", tuple(base)))
    pts = [(0.10, 0.015), (0.135, 0.055), (0.15, 0.10), (0.14, 0.15), (0.11, 0.19), (0.07, 0.21), (0.035, 0.205)]
    for i, (y, z) in enumerate(pts):
        r = 0.034 + 0.014 * math.sin(i / (len(pts) - 1) * math.pi)
        tail.ball((0, y, bz + z), r, "FurSquirrelWarm" if i == len(pts) - 1 else fur, scale=(0.85, 1.2, 1.2), detail=1)
    legs_f = body.add_child(Part("LegsF", (0, -0.05, bz - 0.02)))
    legs_b = body.add_child(Part("LegsB", (0, 0.05, bz - 0.01)))
    for x in (-0.025, 0.025):
        _tube(legs_f, (x, -0.05, bz - 0.02), (x, -0.055, 0.008), 0.009, fur)
        legs_f.ball((x, -0.06, 0.008), 0.011, fur, scale=(1, 1.4, 0.6), detail=1)
        legs_b.ball((x * 1.4, 0.05, bz - 0.02), 0.028, fur, scale=(0.7, 1.2, 1.0), detail=1)  # haunches
        legs_b.ball((x * 1.3, 0.03, 0.01), 0.014, fur, scale=(1, 2.2, 0.6), detail=1)  # long back feet
    return m


@model("acorn", G, "An acorn (squirrels nibble them).")
def acorn(m):
    p = m.root
    p.ball((0, 0, 0.02), 0.014, "AcornBrown", scale=(1, 1, 1.3), detail=1)
    p.dome((0, 0, 0.026), 0.016, "AcornCap", scale=(1, 1, 0.7), detail=1)
    p.cylinder((0, 0, 0.036), 0.003, 0.01, "AcornCap", segments=4)
    return m
