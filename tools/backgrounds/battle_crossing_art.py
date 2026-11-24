"""Orthographic crossing pieces, drawn at 48 texels per map cell, with world-space relief."""

import math
import random

import numpy as np
from PIL import Image, ImageColor, ImageDraw

from build_marsh_ferry import mix


# Construction, local sediment/deposit, weathered deck pigment. The bed, bank and
# highlights come from the same Biome palette that paints the island itself.
DESIGNS = {
    "shrine": ("coping", "flags", "#9b9785"),
    "spring_shrine": ("drum", "petals", "#ad9881"),
    "summer_grove": ("bamboo", "shoots", "#989568"),
    "river_sanctuary": ("arcade", "silt", "#89998c"),
    "moonlit_shrine": ("inlaid", "slate", "#747887"),
    "frost_forest": ("trunks", "needles", "#887e6c"),
    "basalt_rift": ("columns", "basalt", "#68656a"),
    "snow_pass": ("snowshoe", "moraine", "#948778"),
    "fungal_karst": ("roots", "mycelium", "#89765e"),
    "crystal_depths": ("geode", "facets", "#81a09e"),
    "winter_shrine": ("cornice", "frost", "#a9aa9c"),
    "mist_valley": ("suspension", "scree", "#97846c"),
    "autumn_court": ("gallery", "leaves", "#9a8066"),
    "overgrown": ("broken_arch", "moss", "#898c77"),
    "ashen_fortress": ("iron", "clinker", "#797470"),
    "crescent_dunes": ("corbel", "sand", "#b8a07c"),
    "tide_pools": ("reef", "shell", "#919e90"),
    "wind_steppe": ("hide", "turf", "#ac9773"),
    "cinder_caldera": ("grate", "scoria", "#78716a"),
    "salt_pan": ("crust", "salt", "#c0baa2"),
    "shingle_inlet": ("pier", "shingle", "#8f8372"),
    "obsidian_flow": ("glass", "spall", "#5e6972"),
    "hay_meadow": ("hurdle", "straw", "#ac9d74"),
    "lotus_backwater": ("pontoon", "lotus", "#8f866b"),
    "fossil_quarry": ("quarry", "ammonite", "#aeaa94"),
    "paper_yard": ("mat", "fibres", "#a99e81"),
    "tea_terraces": ("trestle", "tea", "#93875f"),
    "glacial_cirque": ("ice", "ice", "#98b6bd"),
    "kiln_yard": ("vault", "chamotte", "#ad866e"),
}


def rgb(color):
    return ImageColor.getrgb(color) if isinstance(color, str) else color


class Relief:
    """Paint albedo and relative height together. Light both axes after orienting the footprint."""

    def __init__(self, size):
        self.ink = Image.new("RGBA", size)
        self.height = Image.new("L", size)
        self.d = ImageDraw.Draw(self.ink)
        self.h = ImageDraw.Draw(self.height)

    def rect(self, box, color, z):
        self.d.rectangle(box, fill=color)
        self.h.rectangle(box, fill=z)

    def poly(self, points, color, z):
        self.d.polygon(points, fill=color)
        self.h.polygon(points, fill=z)

    def line(self, points, color, z, width=1):
        self.d.line(points, fill=color, width=width)
        self.h.line(points, fill=z, width=width)

    def finish(self, vertical, seed, shadow=True):
        rgba = np.array(self.ink)
        height = np.array(self.height, dtype=float)
        if vertical:
            rgba = np.swapaxes(rgba, 0, 1).copy()
            height = height.T
        dy, dx = np.gradient(height)
        # Quantised top-left light and short down-right contact shadow. Sampling
        # the complete two-bay section before cropping keeps its joins continuous.
        light = np.clip((dx * 0.68 + dy * 0.94), -22, 20)
        noise = np.random.default_rng(seed).integers(-3, 4, height.shape)
        rgba[:, :, :3] = np.clip(rgba[:, :, :3] + (light + noise)[:, :, None], 0, 255)
        sprite = Image.fromarray(rgba)
        if not shadow:
            return sprite
        shade = Image.new("RGBA", sprite.size, (41, 45, 43))
        shade.putalpha(sprite.getchannel("A").point(lambda a: a * 64 // 255))
        result = Image.new("RGBA", sprite.size)
        result.paste(shade, (2, 3))
        result.alpha_composite(sprite)
        return result


def mineral(s, kind, base, dark, pale, rng):
    # Three staggered courses with chipped corners. Natural bridges expose
    # irregular polygons and a wet underside; masonry keeps the walking crown level.
    if kind in {"geode", "ice", "glass", "columns", "reef", "crust"}:
        natural_span(s, kind, base, dark, pale, rng)
        return
    natural = kind in {"broken_arch", "corbel"}
    brick = kind == "vault"
    length = {"quarry": 36, "vault": 12, "cornice": 25, "inlaid": 24, "corbel": 19}.get(kind, 20)
    s.rect((0, 12, 95, 35), dark, 5)
    for row, y in enumerate([10, 18, 27]):
        x = -length + (row % 2) * length // 2
        while x < 96:
            w = length + (rng.randint(-5, 5) if natural else 0)
            top = y + (rng.randrange(-3, 3) if natural and row != 1 else 0)
            cut = rng.randint(2, 5) if natural else 1
            floor = y + 9 + (rng.randrange(1, 4) if natural and row == 2 else 0)
            points = [
                (x, top + cut),
                (x + cut, top),
                (x + w - 3, top - 1),
                (x + w, top + 2),
                (x + w - 1, floor - 2),
                (x + w - 4, floor),
                (x + 2, floor),
            ]
            ink = mix(base, pale if rng.random() < 0.6 else dark, rng.uniform(0.03, 0.27))
            s.poly(points, ink, rng.choice([18, 21, 23]))
            if natural or kind == "quarry":
                s.line(
                    [(x + w - 5, top + 1), (x + w - 8, top + 3), (x + w - 7, top + 5)],
                    mix(ink, dark, 0.40),
                    17,
                )
            s.line([(x + cut, top + 1), (x + w - 4, top)], mix(ink, pale, 0.32), 25)
            s.line([(x + w - 3, top + 3), (x + w - 3, floor - 2)], mix(ink, dark, 0.39), 13)
            x += w
    if kind in {"arcade", "broken_arch", "drum", "vault", "corbel"}:
        # Recesses are confined to the fascia; even a single bay has a continuous deck.
        step = 24 if kind == "vault" else 48
        for x in range(0, 96, step):
            arch = [(x + 2, 37), (x + 4, 32), (x + step // 2, 29), (x + step - 6, 31), (x + step - 3, 36)]
            if kind == "corbel":
                arch = [
                    (x + 3, 37),
                    (x + 3, 34),
                    (x + 9, 34),
                    (x + 9, 31),
                    (x + step - 10, 31),
                    (x + step - 10, 34),
                    (x + step - 4, 34),
                    (x + step - 4, 37),
                ]
            s.poly(arch + [(x + step - 3, 38), (x + 2, 38)], (0, 0, 0, 0), 0)
            s.line(arch, dark, 9, 2)
            s.line([(a, b - 2) for a, b in arch], mix(base, pale, 0.5), 20, 2)
            if brick:
                for u in range(5, step - 3, 4):
                    s.line([(x + u, 29), (x + u + 1, 31)], dark, 14)
    if kind in {"coping", "cornice", "inlaid", "quarry", "drum"}:
        for y in (8, 33):
            for x in range(0, 96, 24):
                s.rect((x, y, x + 22, y + 3), mix(base, pale, 0.54 if kind == "cornice" else 0.26), 26)
                if kind in {"coping", "drum"}:
                    s.rect((x + 2, y - 2, x + 6, y + 3), pale, 29)
        if kind == "inlaid":
            for x in range(12, 96, 24):
                s.line([(x - 6, 13), (x, 11), (x + 6, 13)], "#b1a182", 23)
        if kind == "quarry":
            for x in range(7, 96, 12):
                s.rect((x, 29, x + 2, 30), dark, 12)
    if kind == "quarry":
        for x in (9, 58):
            s.line(
                [
                    (x - 3, 19),
                    (x - 1, 16),
                    (x + 3, 16),
                    (x + 6, 19),
                    (x + 4, 22),
                    (x + 1, 22),
                    (x, 20),
                    (x + 2, 19),
                ],
                mix(base, dark, 0.45),
                17,
            )
    if kind == "broken_arch":
        for x in (8, 29, 67, 79):
            s.line([(x, 9), (x + 3, 13), (x + 3, 18), (x + 7, 20)], "#697456", 23, 2)
    if kind == "cornice":
        for x in range(6, 96, 11):
            s.poly([(x, 34), (x + 3, 34), (x + 1, 38 + rng.randrange(4))], pale, 19)


def natural_span(s, kind, base, dark, pale, rng):
    if kind == "columns":
        # Column caps interlock on a staggered hexagonal grid; dark vertical
        # flutes below the last course give the shelf a fractured silhouette.
        for row in range(3):
            for x in range(-14 + 7 * (row % 2), 104, 14):
                y = 13 + row * 9
                cap = [
                    (x - 7, y),
                    (x - 4, y - 5),
                    (x + 3, y - 5),
                    (x + 7, y),
                    (x + 4, y + 5),
                    (x - 4, y + 5),
                ]
                s.poly([(u, v + 4) for u, v in cap], dark, 8)
                s.poly(cap, mix(base, pale, rng.uniform(0.03, 0.25)), 22)
                s.line(cap[:3], mix(base, pale, 0.5), 25)
    elif kind == "ice":
        crown = [(x, 9 + round(2 * math.sin(math.tau * x / 48))) for x in range(0, 97, 4)]
        toe = [(x, 33 + round(2 * math.sin(math.tau * x / 48))) for x in range(96, -1, -4)]
        s.poly(crown + [(x, y + 6) for x, y in toe], mix(base, (70, 109, 126), 0.62), 7)
        s.poly(crown + toe, mix(base, pale, 0.37), 22)
        s.line(crown, pale, 24, 2)
        for x in (8, 53):
            s.line(
                [(x, 10), (x + 9, 16), (x + 7, 21), (x + 13, 26), (x + 14, 33)], mix(base, dark, 0.4), 16
            )
            s.line([(x + 8, 21), (x + 18, 20), (x + 24, 16)], pale, 24)
            s.poly([(x + 1, 34), (x + 5, 33), (x + 4, 39)], pale, 11)
    elif kind in {"geode", "glass"}:
        # Long translucent prisms vs. fans of knapped volcanic glass.
        s.rect((0, 13, 95, 32), dark, 8)
        for row in range(3):
            y = 12 + row * 9
            for x in range(-24 + (row % 2) * 12, 98, 24):
                tip = x + (18 if kind == "geode" else 7)
                polygon = [(x - 4, y + 6), (x + 2, y), (tip, y - 3), (x + 27, y + 1), (x + 18, y + 7)]
                s.poly(polygon, mix(base, dark, rng.uniform(0.04, 0.23)), 18)
                s.poly([polygon[0], polygon[2], polygon[3], (x + 6, y + 5)], mix(base, pale, 0.29), 23)
                if kind == "geode":
                    s.line([polygon[0], polygon[2]], mix(pale, (166, 194, 185), 0.55), 27)
                else:
                    s.line([(x + 4, y + 4), (x + 8, y), (x + 16, y - 1)], mix(base, pale, 0.25), 22)
        for x in (4, 36, 60, 82):
            y = 9 if x % 3 else 32
            s.poly([(x, y + 3), (x + 6, y - 5), (x + 9, y - 6), (x + 8, y + 1)], mix(base, pale, 0.53), 24)
    elif kind == "reef":
        for x in range(-4, 100, 9):
            t = rng.randint(7, 12)
            s.poly(
                [
                    (x - 5, t + 3),
                    (x + 3, t),
                    (x + 9, t + 2),
                    (x + 13, 31),
                    (x + 8, 35),
                    (x + 1, 34),
                    (x - 6, 30),
                ],
                mix(base, pale, rng.uniform(0.09, 0.28)),
                20,
            )
            for _ in range(3):
                u = x + rng.randint(-1, 7)
                v = rng.choice([t + 3, 30])
                s.rect((u, v, u + 2, v + 1), mix(dark, (65, 99, 90), 0.5), 11)
                s.line([(u - 1, v + 2), (u + 2, v + 2)], pale, 22)
    else:  # evaporite crust over a low two-tier salt bench
        s.rect((0, 11, 95, 35), mix(base, dark, 0.24), 10)
        for x in range(-12, 96, 16):
            s.rect((x, 33, x + 13, 37), mix(base, pale, 0.35), 14)
            s.poly([(x - 6, 19), (x + 2, 10), (x + 13, 10), (x + 20, 20), (x + 11, 29), (x, 28)], base, 20)
            s.line([(x - 6, 19), (x + 2, 10), (x + 13, 10), (x + 20, 20)], pale, 22)
            s.line([(x, 28), (x + 11, 29), (x + 19, 23)], mix(base, pale, 0.65), 22)


def timber(s, kind, base, dark, pale, rng):
    cord = mix(base, (184, 166, 122), 0.65)
    if kind in {"bamboo", "trunks", "roots", "pontoon"}:
        # Spliced culms, bundled logs, intertwined roots and lashed floats.
        spacing = {"bamboo": 4, "trunks": 7, "roots": 5, "pontoon": 9}[kind]
        for i, y in enumerate(range(9, 37, spacing)):
            points = [
                (x, y + round((2.5 if kind == "roots" else 0.7) * math.sin(x * math.tau / 48 + i)))
                for x in range(-1, 98, 3)
            ]
            s.line(points, dark, 8, spacing)
            s.line([(x, v - 1) for x, v in points], mix(base, pale, (i % 3) * 0.12), 18, spacing - 1)
            s.line([(x, v - 2) for x, v in points], mix(base, pale, 0.35), 22, 1)
            for x in range(9 + i * 4, 96, 23 if kind == "bamboo" else 34):
                s.line([(x, y - 2), (x + 1, y + 2)], dark, 13)
        for x in (7, 55):
            s.line([(x, 7), (x + 2, 37)], cord, 26, 2)
            s.line([(x + 3, 7), (x + 5, 37)], dark, 20)
        if kind == "pontoon":
            for x in range(0, 96, 6):
                s.rect((x, 14, x + 4, 30), mix(base, pale, (x % 4) * 0.07), 28)
        return
    woven = kind in {"hurdle", "mat", "hide"}
    for y in (12, 32):
        s.rect((0, y, 95, y + 4), dark, 7)
    if kind == "pier":
        # Long salt-worn stringers, with bolted cross beams and fenders.
        for i, y in enumerate(range(11, 36, 5)):
            s.rect((0, y, 95, y + 3), mix(base, pale, (i % 3) * 0.11), 18)
            s.rect(((i * 19) % 48, y + 1, (i * 19) % 48 + 18, y + 1), mix(base, dark, 0.19), 17)
    elif woven:
        s.rect((0, 11, 95, 34), base, 15)
        if kind == "hide":
            for x in range(-8, 96, 24):
                s.line([(x, 11), (x + 6, 21), (x + 3, 34)], dark, 12)
                for y in range(13, 34, 4):
                    s.line([(x + 1, y), (x + 7, y - 1)], cord, 19)
        else:
            pitch = 3 if kind == "mat" else 5
            for y in range(12, 34, pitch):
                s.line([(0, y), (95, y)], mix(base, dark, 0.32), 13)
                for x in range((y % 2) * 3, 96, 8):
                    s.line([(x, y), (x + 3, y + 1)], cord, 21, 2)
    else:
        iron = kind in {"iron", "grate"}
        step = 8 if kind in {"gallery", "snowshoe"} else 6
        for x in range(0, 96, step):
            top = 11 + rng.randrange(-1, 2)
            tone = mix(base, pale if rng.random() < 0.6 else dark, rng.uniform(0.06, 0.23))
            s.rect((x, top, x + step - 2, 34), tone, 18)
            s.line([(x + 1, top + 3), (x + 1, top + rng.randint(7, 17))], mix(tone, dark, 0.25), 16)
            if kind == "snowshoe":
                s.poly(
                    [
                        (x, top),
                        (x + step - 2, top),
                        (x + step - 2, top + 3),
                        (x + 2, top + 6),
                        (x, top + 5),
                    ],
                    pale,
                    24,
                )
            if kind == "grate":
                for y in (14, 19, 24, 29):
                    s.rect((x + 2, y, x + 4, y + 2), dark, 5)
            if iron:
                s.rect((x + 1, 32, x + 2, 33), pale, 22)
    if kind in {
        "suspension",
        "hide",
        "pier",
        "gallery",
        "iron",
        "grate",
        "trestle",
        "hurdle",
        "mat",
        "snowshoe",
    }:
        for x in (0, 48):
            if kind in {"suspension", "hide", "pier"}:
                for y in [7, 35] if kind == "suspension" else [8]:
                    s.line(
                        [(x, y), (x + 12, y + 3), (x + 25, y + 4), (x + 36, y + 3), (x + 48, y)],
                        cord,
                        25,
                        2,
                    )
                    s.line([(x + 13, y + 3), (x + 13, y + 7)], dark, 16)
            elif kind in {"gallery", "iron", "trestle"}:
                for a in (x, x + 24):
                    s.line([(a, 6), (a + 12, 13), (a + 24, 6)], pale, 25, 2)
                    if kind == "iron":
                        s.line([(a, 13), (a + 12, 6), (a + 24, 13)], dark, 22, 2)
                s.line([(x, 6), (x + 48, 6)], base, 29, 3)
            else:
                s.rect((x, 10, x + 3, 35), cord if woven else base, 22)
            s.rect((x + 1, 5, x + 4, 13), dark, 23)
            s.rect((x + 1, 5, x + 4, 7), pale, 30)


MINERAL = {
    "coping",
    "drum",
    "arcade",
    "inlaid",
    "columns",
    "geode",
    "cornice",
    "broken_arch",
    "corbel",
    "reef",
    "crust",
    "glass",
    "quarry",
    "ice",
    "vault",
}


def trace(draw, deposit, x, y, c, glint, rng):
    """Small forms near the walking edge: material is identifiable in silhouette."""
    k = rng.randint(3, 6)
    if deposit in {"ammonite", "shell", "lotus", "petals", "leaves"}:
        if deposit in {"ammonite", "shell"}:
            draw.arc((x - k, y - 2, x + k, y + 3), 175, 350, fill=glint, width=2)
            draw.line((x - k + 2, y, x, y - 1, x + 1, y + 1), fill=c)
        else:
            draw.polygon([(x - k, y), (x, y - 2), (x + k - 1, y), (x + 1, y + 2)], fill=c)
            draw.line((x - 1, y, x + 1, y - 1), fill=glint)
    elif deposit in {"needles", "shoots", "turf", "straw", "fibres", "tea", "mycelium", "moss"}:
        run = 2 if deposit in {"shoots", "tea", "moss"} else k + 1
        draw.line((x - run, y + 2, x, y, x + run, y - 2), fill=c, width=2)
        draw.line((x, y, x + 2, y - 3), fill=glint)
        if deposit == "mycelium":
            draw.line((x + 1, y, x + 5, y + 2, x + 7, y + 1), fill=c)
    elif deposit in {
        "slate",
        "spall",
        "facets",
        "ice",
        "salt",
        "basalt",
        "chamotte",
        "clinker",
        "scoria",
        "flags",
        "frost",
    }:
        h = 4 if deposit in {"facets", "ice", "basalt"} else 2
        draw.polygon(
            [(x - k, y + 1), (x - 1, y - h), (x + k, y - h + 1), (x + k - 2, y + 2), (x - 2, y + 2)], fill=c
        )
        draw.line((x - k + 1, y, x - 1, y - h, x + 2, y - h), fill=glint)
        if deposit in {"scoria", "clinker"}:
            draw.point((x, y), fill=glint)
    elif deposit in {"silt", "sand"}:
        draw.line((x - k, y + 1, x, y, x + k + 2, y), fill=c)
        draw.line((x - 1, y - 1, x + 3, y - 1), fill=glint)
    else:  # rounded moraine, scree and beach shingle
        draw.ellipse((x - k, y - 2, x + k - 1, y + 2), fill=c)
        draw.line((x - k + 1, y - 1, x - 1, y - 2), fill=glint)


def road(b, deposit, seed):
    # A continuous 2-cell path with irregular margins. The centre inherits the
    # floor through a semi-opaque wash; heavier inclusions stay along the edges.
    rng = random.Random(seed)
    base, light, accent = map(rgb, (b.bed, b.light, b.accent))
    im = Image.new("RGBA", (96, 48))
    d = ImageDraw.Draw(im)
    top = [
        (x, 11 + round(2 * math.sin(x * math.tau / 48) + math.sin(x * math.tau / 16))) for x in range(97)
    ]
    bottom = [(x, 35 + round(2 * math.sin(x * math.tau / 48 + 1))) for x in range(97)]
    d.polygon(top + bottom[::-1], fill=(*mix(base, light, 0.37), 170))
    d.polygon(
        [(x, y + 4) for x, y in top] + [(x, y - 4) for x, y in bottom[::-1]],
        fill=(*mix(base, light, 0.51), 182),
    )
    if deposit in {"petals", "flags", "slate", "chamotte", "frost"}:
        for row in range(2):
            for x in range(-16 + row * 8, 96, 16):
                y = 15 + row * 9
                d.polygon(
                    [(x, y + 2), (x + 3, y), (x + 14, y), (x + 15, y + 6), (x + 12, y + 7), (x, y + 7)],
                    fill=(*mix(base, light, rng.uniform(0.28, 0.57)), 210),
                )
                d.line((x + 2, y + 1, x + 11, y + 1), fill=(*light, 159))
    elif deposit in {"moraine", "ice", "salt", "facets", "spall"}:
        for x in range(-3, 96, 15):
            y = rng.choice((15, 28))
            d.polygon(
                [(x - 3, y + 4), (x + 3, y - 2), (x + 12, y - 2), (x + 7, y + 2)],
                fill=(*mix(light, base, 0.2), 193),
            )
    elif deposit in {"straw", "fibres", "shoots", "needles", "tea", "turf", "leaves"}:
        for x in range(-3, 96, 9):
            y = rng.choice((15, 30))
            for j in range(3):
                d.line((x + j, y, x + 4 + j, y - 2 - j), fill=(*mix(accent, base, 0.35), 178))
    elif deposit in {"silt", "sand", "lotus", "shell", "shingle"}:
        for x in range(-2, 96, 21):
            y = rng.randrange(17, 29)
            d.arc((x, y - 4, x + 18, y + 2), 19, 142, fill=(*mix(light, base, 0.22), 175))
    elif deposit in {"mycelium", "moss"}:
        for x in range(0, 96, 19):
            y = rng.choice((17, 29))
            d.line((x, y, x + 3, y - 3, x + 7, y - 3, x + 12, y - 7), fill=(*mix(accent, light, 0.25), 183))
            d.line((x + 6, y - 3, x + 11, y), fill=(*base, 195))
    for i in range(78):
        x, y = rng.randrange(96), rng.randrange(13, 35)
        d.line(
            (x, y, x + rng.randrange(1, 4), y),
            fill=(*mix(base, light, rng.uniform(0.05, 0.85)), rng.randrange(90, 170)),
        )
    for x in range(3, 96, 6):
        y = rng.choice((top[x][1] + 1, bottom[x][1] - 2))
        trace(d, deposit, x, y, (*mix(base, accent, 0.44), 215), (*mix(light, accent, 0.17), 212), rng)
    # Course joints, compressed tracks or fractures supply different large-scale rhythms.
    for x in range(4, 96, 17):
        if deposit in {
            "flags",
            "chamotte",
            "slate",
            "facets",
            "ice",
            "salt",
            "basalt",
            "spall",
            "ammonite",
        }:
            d.line((x, 14, x - 2, 19, x + 1, 22), fill=(*base, 170))
            d.line((x + 1, 14, x - 1, 19), fill=(*light, 150))
        elif deposit in {"sand", "silt", "turf", "tea", "straw", "moraine", "fibres"}:
            d.line((x, 19, x + 7, 18, x + 12, 18), fill=(*base, 155))
            d.line((x + 3, 29, x + 11, 28), fill=(*light, 132))
    return im


def bank(original, b, deposit, seed):
    im = original.copy()
    # Broken, wet toe below the existing dry shelf; deposits cross the tide mark
    # in clusters, leaving enough uninterrupted water to read the channel width.
    under = Image.new("RGBA", im.size)
    d = ImageDraw.Draw(under)
    rng = random.Random(seed + 71)
    base, light, accent = map(rgb, (b.bed, b.light, b.accent))
    for start in range(-4, 256, 20):
        x = start + rng.randrange(6)
        y = 9 + round(2 * math.sin(x * math.tau / 64))
        run = rng.randint(8, 17)
        d.line((x, y + 3, x + 4, y, x + run, y - 1), fill=(*mix(base, (47, 64, 63), 0.52), 187), width=4)
        d.line((x + 3, y - 1, x + 8, y - 2), fill=(*mix(light, base, 0.40), 155))
    under.alpha_composite(im)
    d = ImageDraw.Draw(under)
    for start in range(5, 252, 19):
        x = start + rng.randrange(5)
        y = rng.choice((10, 19, 22))
        trace(d, deposit, x, y, (*mix(accent, base, 0.52), 235), (*mix(light, accent, 0.20), 235), rng)
    return under


def build(sheet, b, theme, seed, register):
    kind, deposit, color = DESIGNS[theme]
    base = rgb(color)
    pale = mix(rgb(b.light), (216, 201, 169), 0.22)
    road_image = road(b, deposit, seed + 1)
    # The terrain editor can explicitly request wood or stone on one bridge.
    # Alias the matching deck and build the alternate from local materials.
    native_material = "" if kind in {"iron", "grate", "ice"} else ("stone" if kind in MINERAL else "wood")
    builds = [(kind, base, native_material)]
    if native_material != "wood":
        wood = {
            "drum": "gallery",
            "ice": "snowshoe",
            "cornice": "trunks",
            "reef": "pier",
            "grate": "pier",
            "arcade": "pontoon",
            "broken_arch": "roots",
            "geode": "trestle",
            "iron": "gallery",
        }.get(kind, "suspension")
        builds.append((wood, mix((134, 116, 89), base, 0.28), "wood"))
    if native_material != "stone":
        stone = {
            "bamboo": "coping",
            "snowshoe": "cornice",
            "roots": "broken_arch",
            "trunks": "columns",
            "iron": "vault",
            "pontoon": "reef",
            "suspension": "corbel",
            "grate": "columns",
            "ice": "cornice",
        }.get(kind, "quarry")
        builds.append((stone, mix(rgb(b.bed), rgb(b.light), 0.48), "stone"))
    atlas = Image.new("RGBA", (sheet.width, sheet.height + 96 * len(builds)))
    atlas.paste(sheet, (0, 0))
    for row, (construction, pigment, material) in enumerate(builds):
        shade = mix(pigment, (43, 43, 38), 0.57)
        deck = Relief((96, 48))
        painter = mineral if construction in MINERAL else timber
        painter(deck, construction, pigment, shade, pale, random.Random(seed))
        for vertical, axis in enumerate(("h", "v")):
            y = sheet.height + (row * 2 + vertical) * 48

            def place(tile, name, slot, structural=False):
                box = (slot * 48, y, 48, 48)
                atlas.paste(tile, box[:2])
                if row == 0:
                    register(name, box)
                if structural and material:
                    register(material + "_" + name, box)

            deck_image = deck.finish(vertical, seed)
            road_strip = road_image.transpose(Image.Transpose.TRANSPOSE) if vertical else road_image
            for i in range(2):
                box = (0, i * 48, 48, (i + 1) * 48) if vertical else (i * 48, 0, (i + 1) * 48, 48)
                place(deck_image.crop(box), f"deck_{axis}{i}", i, True)
                if row == 0:
                    place(road_strip.crop(box), f"road_{axis}{i}", 2 + i)
            for end in range(2):
                cap = Relief((48, 48))
                if construction in {"ice", "geode", "glass", "reef", "columns", "crust"}:
                    # A natural span grows into its bank. Keep the walking crown open.
                    for j, t in enumerate((11, 31)):
                        rim = [
                            (13 + j * 2, t + 3),
                            (18, t - 2),
                            (23, t - 3),
                            (31, t),
                            (29, t + 4),
                            (22, t + 5),
                        ]
                        cap.poly(rim, mix(pigment, pale, 0.20), 16)
                        if construction in {"ice", "glass", "geode"}:
                            cap.poly([rim[0], rim[2], rim[3], (20, t + 1)], mix(pigment, pale, 0.52), 22)
                            cap.line([(17, t + 3), (22, t), (28, t + 1)], shade, 14)
                        elif construction == "columns":
                            cap.poly(
                                [(15, t), (18, t - 3), (23, t - 2), (24, t + 1), (21, t + 4), (16, t + 3)],
                                pigment,
                                22,
                            )
                        elif construction == "reef":
                            cap.rect((18, t, 21, t + 2), shade, 9)
                        else:
                            cap.line(rim[:3], pale, 22)
                elif construction in MINERAL:
                    cap.poly(
                        [(17, 10), (21, 7), (28, 8), (30, 13), (30, 33), (26, 36), (17, 35)], pigment, 17
                    )
                    for t in (9, 31):
                        cap.rect((16, t, 30, t + 3), mix(pigment, pale, 0.59), 25)
                    cap.line([(20, 14), (22, 21), (20, 25)], shade, 14)
                else:
                    cap.rect((20, 10, 26, 35), pigment, 19)
                    for t in (9, 33):
                        cap.rect((19, t - 3, 27, t + 3), shade, 24)
                        cap.rect((19, t - 3, 26, t - 1), pale, 31)
                        cap.line([(20, t + 1), (26, t)], mix(pigment, pale, 0.6), 27)
                    if construction in {
                        "suspension",
                        "hide",
                        "pier",
                        "roots",
                        "bamboo",
                        "trunks",
                        "pontoon",
                    }:
                        for t in (8, 34):
                            cap.line([(12, t + 2), (17, t + 1), (25, t)], mix(pigment, pale, 0.60), 23, 2)
                            cap.rect((11, t, 14, t + 4), shade, 19)
                            cap.rect((11, t, 13, t + 1), pale, 25)
                if end:
                    cap.ink = cap.ink.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                    cap.height = cap.height.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                place(cap.finish(vertical, seed + end), f"foot_{axis}{end}", 4 + end, True)
                if row == 0:
                    # At the near landing the fade reaches full opacity at the right edge.
                    pixels = np.array(road_image.crop((0, 0, 48, 48)))
                    t = np.arange(48) / 47
                    pixels[:, :, 3] = (
                        pixels[:, :, 3] * (t if end == 0 else 1 - t)[None, :] ** 1.55
                    ).astype("uint8")
                    entry = Image.fromarray(pixels)
                    if vertical:
                        entry = entry.transpose(Image.Transpose.TRANSPOSE)
                    place(entry, f"approach_{axis}{end}", 6 + end)
    return atlas
