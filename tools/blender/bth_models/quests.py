"""Things to carry on delivery and pickup jobs, and the milk crate on the back
of the bike that they ride in.

They all sit on the ground at the origin and fit in the crate (about 0.36 m
wide). They're a little bigger than real, so they read from behind the bike.
The jobs that use them are the files in quests/ (see scripts/quests/).

Coordinates are Blender's: X is left/right, -Y is the FRONT (Godot +Z), Z is
up.
"""

import math

from . import model
from .kit import PALETTE, at
from .people import _srgb

G = "quests"

PALETTE.update({
    "CrateRed": _srgb(0.86, 0.22, 0.18, 0.5),
    "KraftBox": _srgb(0.76, 0.57, 0.37, 0.95),
    "KraftBag": _srgb(0.80, 0.64, 0.44, 0.95),
    "PackingTape": _srgb(0.90, 0.80, 0.60, 0.5),
    "StringRed": _srgb(0.84, 0.16, 0.16, 0.7),
    "TinBlue": _srgb(0.22, 0.46, 0.76, 0.35),
    "TinCream": _srgb(0.97, 0.92, 0.80, 0.4),
    "Cookie": _srgb(0.82, 0.58, 0.32, 0.9),
    "Chocolate": _srgb(0.28, 0.16, 0.10, 0.7),
    "PieCrust": _srgb(0.88, 0.65, 0.34, 0.85),
    "PieCherry": _srgb(0.74, 0.10, 0.14, 0.4),
    "PieDish": _srgb(0.80, 0.84, 0.88, 0.3),
    "NewsPaper": _srgb(0.88, 0.86, 0.78, 0.95),
    "NewsInk": _srgb(0.52, 0.51, 0.48, 0.95),
    "BookRed": _srgb(0.76, 0.20, 0.20, 0.7),
    "BookBlue": _srgb(0.18, 0.38, 0.68, 0.7),
    "BookGreen": _srgb(0.24, 0.56, 0.36, 0.7),
    "BookPages": _srgb(0.96, 0.93, 0.84, 0.95),
    "PotClay": _srgb(0.80, 0.42, 0.26, 0.9),
    "BreadCrust": _srgb(0.84, 0.58, 0.28, 0.9),
    "CarrotOrange": _srgb(0.95, 0.50, 0.14, 0.7),
    "MilkWhite": _srgb(0.96, 0.97, 0.98, 0.5),
    "ToolRed": _srgb(0.82, 0.14, 0.12, 0.35),
    "TeddyBrown": _srgb(0.68, 0.45, 0.26, 0.95),
    "TeddyLight": _srgb(0.90, 0.74, 0.52, 0.95),
})


@model("quest_crate", G, "Milk crate with a rack under it, for the back of the bike. Things to deliver ride in it.")
def quest_crate(m):
    p = m.root
    w, d, h, t = 0.21, 0.19, 0.20, 0.022
    p.box((-w, -d, 0.0), (w, d, t), "CrateRed")
    # Two rails and corner posts on each side, with gaps like a real crate
    for z0, z1 in ((0.0, 0.06), (0.095, 0.13), (h - 0.035, h)):
        p.box((-w, -d, z0), (w, -d + t, z1), "CrateRed")
        p.box((-w, d - t, z0), (w, d, z1), "CrateRed")
        p.box((-w, -d, z0), (-w + t, d, z1), "CrateRed")
        p.box((w - t, -d, z0), (w, d, z1), "CrateRed")
    for sx in (-1, 0, 1):
        for sy in (-1, 1):
            x, y = sx * (w - t / 2), sy * (d - t / 2)
            p.box((x - 0.018, y - t / 2, 0), (x + 0.018, y + t / 2, h), "CrateRed")
    for sx in (-1, 1):
        x = sx * (w - t / 2)
        p.box((x - t / 2, -0.018, 0), (x + t / 2, 0.018, h), "CrateRed")
        # The rack it stands on
        p.box((sx * 0.07 - 0.01, -d, -0.03), (sx * 0.07 + 0.01, d, 0.0), "DarkMetal")
    return m


@model("quest_parcel", G, "A cardboard parcel tied with red string.")
def quest_parcel(m):
    p = m.root
    w, d, h = 0.17, 0.14, 0.27
    p.box((-w, -d, 0), (w, d, h), "KraftBox")
    p.box((-w - 0.003, -0.03, 0.002), (w + 0.003, 0.03, h + 0.003), "PackingTape")
    p.box((-0.009, -d - 0.006, 0.0), (0.009, d + 0.006, h + 0.009), "StringRed")
    p.box((-w - 0.006, -0.009, 0.0), (w + 0.006, 0.009, h + 0.009), "StringRed")
    for s in (-1, 1):
        p.ball((s * 0.045, 0, h + 0.028), 0.04, "StringRed", scale=(1.0, 0.45, 0.6))
    p.ball((0, 0, h + 0.022), 0.02, "StringRed")
    return m


@model("quest_cookies", G, "A round tin heaped with chocolate chip cookies.")
def quest_cookies(m):
    p = m.root
    p.cylinder((0, 0, 0), 0.165, 0.17, "TinBlue", segments=16)
    p.cylinder((0, 0, 0.055), 0.168, 0.05, "TinCream", segments=16)
    p.ring((0, 0, 0.17), 0.162, 0.009, "TinCream", segments=16)
    spots = [(0.085 * math.cos(a), 0.085 * math.sin(a), 0.175, a) for a in (0.2, 1.46, 2.7, 3.97, 5.2)]
    spots += [(0.03, 0.02, 0.215, 1.0), (-0.05, -0.02, 0.21, 2.2)]
    for i, (x, y, z, a) in enumerate(spots):
        xf = at(x, y, z, rx=14 * math.sin(a * 3), ry=14 * math.cos(a * 2))
        p.cylinder((0, 0, 0), 0.072, 0.024, "Cookie", segments=10, radius_top=0.06, xf=xf)
        for k in range(4):
            b = a + k * 1.7
            r = 0.02 + 0.022 * (k % 2)
            q = xf @ at(r * math.cos(b), r * math.sin(b), 0.026).to_translation()
            p.ball(q, 0.011, "Chocolate")
    return m


@model("quest_pie", G, "A cherry pie with a lattice top.")
def quest_pie(m):
    p = m.root
    p.cylinder((0, 0, 0), 0.12, 0.07, "PieDish", segments=16, radius_top=0.175)
    p.cylinder((0, 0, 0.06), 0.16, 0.035, "PieCherry", segments=16, radius_top=0.14)
    for k in (-0.09, -0.03, 0.03, 0.09):
        half = math.sqrt(0.155 ** 2 - k ** 2)
        p.box((k - 0.013, -half, 0.09), (k + 0.013, half, 0.104), "PieCrust")
        p.box((-half, k - 0.013, 0.094), (half, k + 0.013, 0.109), "PieCrust")
    p.ring((0, 0, 0.082), 0.165, 0.022, "PieCrust", segments=16)
    return m


@model("quest_newspapers", G, "Rolled-up newspapers standing in a bunch, with rubber bands.")
def quest_newspapers(m):
    p = m.root
    for i, (x, y) in enumerate([(-0.1, -0.07), (0.0, -0.085), (0.1, -0.07), (-0.09, 0.05), (0.01, 0.03), (0.105, 0.055)]):
        xf = at(x, y, 0, rx=5 * math.sin(i * 2.1), ry=6 * math.cos(i * 1.7))
        h = 0.36 + 0.02 * (i % 3)
        p.cylinder((0, 0, 0), 0.043, h, "NewsPaper", segments=9, xf=xf)
        p.cylinder((0, 0, h), 0.026, 0.002, "NewsInk", segments=9, xf=xf)
        p.cylinder((0, 0, h * 0.62), 0.0455, 0.016, "StringRed", segments=9, xf=xf)
        for k in (0.1, 0.19, 0.28, 0.37, 0.46, 0.55, 0.74, 0.8, 0.9):
            p.cylinder((0, 0, h * k), 0.0442, 0.012, "NewsInk", segments=9, xf=xf)
    return m


@model("quest_newspaper", G, "One rolled-up newspaper (what each house gets on a paper round).")
def quest_newspaper(m):
    p = m.root
    xf = at(-0.18, 0, 0.045, ry=90)
    p.cylinder((0, 0, 0), 0.045, 0.36, "NewsPaper", segments=9, xf=xf)
    p.cylinder((0, 0, 0.17), 0.0475, 0.02, "StringRed", segments=9, xf=xf)
    for k in (0.03, 0.065, 0.1, 0.135, 0.22, 0.255, 0.29, 0.325):
        p.cylinder((0, 0, k), 0.0462, 0.012, "NewsInk", segments=9, xf=xf)
    return m


@model("quest_flowers", G, "A clay pot of flowers.")
def quest_flowers(m):
    p = m.root
    p.cylinder((0, 0, 0), 0.085, 0.15, "PotClay", segments=12, radius_top=0.125)
    p.cylinder((0, 0, 0.14), 0.138, 0.035, "PotClay", segments=12)
    p.ball((0, 0, 0.2), 0.13, "LeafGreen", scale=(1.05, 1.05, 0.65), detail=2)
    cols = ("FlowerRed", "FlowerYellow", "FlowerPink", "FlowerPurple", "FlowerWhite", "FlowerYellow", "FlowerPink")
    for i, c in enumerate(cols):
        a = i * math.tau / 6
        r = 0.1 if i < 6 else 0.0
        x, y, z = r * math.cos(a), r * math.sin(a), 0.32 + 0.035 * (i % 2) + (0.06 if i == 6 else 0)
        p.cylinder((x * 0.7, y * 0.7, 0.2), 0.007, z - 0.2, "LeafGreen", segments=5)
        for k in range(5):
            b = k * math.tau / 5 + i
            p.ball((x + 0.034 * math.cos(b), y + 0.034 * math.sin(b), z), 0.026, c, scale=(1, 1, 0.6))
        p.ball((x, y, z + 0.012), 0.02, "FlowerYellow" if c != "FlowerYellow" else "PotClay")
    return m


@model("quest_books", G, "A stack of library books.")
def quest_books(m):
    p = m.root
    z = 0.0
    for i, (cover, w, d, h) in enumerate([("BookBlue", 0.16, 0.12, 0.07), ("BookRed", 0.15, 0.115, 0.055),
                                          ("BookGreen", 0.14, 0.105, 0.06), ("BookBlue", 0.12, 0.095, 0.045)]):
        xf = at(0, 0, z, rz=(8, -10, 14, -4)[i])
        p.box((-w, -d, 0), (w, d, 0.01), cover, xf)
        p.box((-w, -d, h - 0.01), (w, d, h), cover, xf)
        p.box((-w, d - 0.012, 0), (w, d, h), cover, xf)
        p.box((-w + 0.01, -d + 0.01, 0.01), (w - 0.01, d - 0.012, h - 0.01), "BookPages", xf)
        z += h
    return m


@model("quest_groceries", G, "A paper bag of groceries with bread, carrots and milk sticking out.")
def quest_groceries(m):
    p = m.root
    w, d, h = 0.15, 0.115, 0.28
    p.box((-w, -d, 0), (w, d, h), "KraftBag")
    for s in (-1, 1):  # the top edge, a bit open
        p.box((-w - 0.004, s * d - 0.006, h - 0.02), (w + 0.004, s * d + 0.006, h + 0.025), "KraftBag")
        p.box((s * w - 0.006, -d, h - 0.02), (s * w + 0.006, d, h + 0.025), "KraftBag")
    p.cylinder((0, 0, 0), 0.036, 0.3, "BreadCrust", segments=8, xf=at(-0.07, 0.02, 0.2, ry=-9))
    p.ball((-0.117, 0.02, 0.5), 0.036, "BreadCrust")
    p.box((0.03, -0.05, 0.2), (0.12, 0.04, 0.37), "MilkWhite")
    p.profile_x([(-0.05, 0.37), (0.04, 0.37), (-0.005, 0.42)], 0.03, 0.12, "TinBlue")
    for i in range(3):
        x = -0.015 + 0.022 * i
        p.cylinder((x, -0.075, 0.2), 0.016, 0.13, "CarrotOrange", segments=6)
        p.cylinder((x, -0.075, 0.33), 0.01, 0.07, "LeafGreen", segments=5, radius_top=0.024)
    return m


@model("quest_toolbox", G, "A red toolbox with a handle.")
def quest_toolbox(m):
    p = m.root
    p.box((-0.18, -0.1, 0), (0.18, 0.1, 0.14), "ToolRed")
    p.profile_x([(-0.105, 0.14), (0.105, 0.14), (0.05, 0.2), (-0.05, 0.2)], -0.185, 0.185, "ToolRed")
    p.box((-0.183, -0.103, 0.128), (0.183, 0.103, 0.14), "DarkMetal")
    for s in (-1, 1):
        p.box((s * 0.1 - 0.012, -0.012, 0.19), (s * 0.1 + 0.012, 0.012, 0.255), "MetalGrey")
        p.box((s * 0.1 - 0.02, -0.116, 0.1), (s * 0.1 + 0.02, -0.1, 0.16), "MetalGrey")
    p.box((-0.13, -0.016, 0.24), (0.13, 0.016, 0.268), "DarkMetal")
    return m


@model("quest_teddy", G, "A teddy bear somebody left at a friend's house.")
def quest_teddy(m):
    p = m.root
    p.ball((0, 0, 0.12), 0.115, "TeddyBrown", scale=(1, 0.9, 1.05), detail=2)
    p.ball((0, -0.06, 0.12), 0.075, "TeddyLight", scale=(1, 0.7, 1.1), detail=2)
    p.ball((0, -0.01, 0.3), 0.1, "TeddyBrown", detail=2)
    p.ball((0, -0.09, 0.275), 0.045, "TeddyLight", scale=(1.1, 0.8, 0.85))
    p.ball((0, -0.128, 0.288), 0.014, "Chocolate")
    for s in (-1, 1):
        p.ball((s * 0.075, 0, 0.375), 0.038, "TeddyBrown", scale=(1, 0.6, 1))
        p.ball((s * 0.075, -0.018, 0.375), 0.022, "TeddyLight", scale=(1, 0.5, 1))
        p.ball((s * 0.036, -0.094, 0.322), 0.012, "Chocolate")
        p.ball((s * 0.12, -0.04, 0.17), 0.045, "TeddyBrown", scale=(0.8, 0.9, 1.4))
        p.ball((s * 0.075, -0.11, 0.045), 0.05, "TeddyBrown", scale=(0.9, 1.3, 0.9))
        p.ball((s * 0.075, -0.172, 0.05), 0.03, "TeddyLight", scale=(1, 0.4, 1))
    p.box((-0.045, -0.105, 0.205), (0.045, -0.08, 0.235), "StringRed")
    return m
