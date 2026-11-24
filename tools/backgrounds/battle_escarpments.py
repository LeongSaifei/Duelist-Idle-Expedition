"""Continuous island cross-sections. Rows 0..23 lie on the apron; 24..119 face out."""

import math
import random

import numpy as np
from PIL import Image, ImageColor, ImageDraw

W, H, LIP = 384, 120, 24


def blend(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def line(d, points, color, n=1):
    d.line([(round(x), round(y)) for x, y in points], fill=color, width=n)


class Cut:
    def __init__(self, base, bed, light, accent, seed):
        self.r = random.Random(seed)
        self.phase = self.r.uniform(0, math.tau)
        self.im = Image.new("RGBA", (W, H))
        self.im.paste(base.convert("RGB").resize((W, H - LIP), Image.Resampling.NEAREST), (0, LIP))
        self.d = ImageDraw.Draw(self.im)
        self.b, self.l, self.a = map(ImageColor.getrgb, (bed, light, accent))
        self.dark = blend(self.b, (39, 42, 40), 0.56)
        self.pale = blend(self.l, (222, 217, 188), 0.22)

    def curve(self, y, amp, wave=1, phase=0):
        return [
            (
                x,
                y
                + amp
                * (
                    math.sin(x * 0.022 * wave + self.phase + phase) * 0.64
                    + math.sin(x * 0.069 + phase) * 0.27
                    + math.cos(x * 0.153) * 0.09
                ),
            )
            for x in range(-2, W + 3, 2)
        ]

    def bed(self, low, high, color):
        self.d.polygon(low + high[::-1], fill=color)

    def crown(self, color, depth, amp):
        # Keep the inner edge broken, allowing the underlying floor to emerge.
        top = self.curve(9, 8, 1.7)
        foot = self.curve(LIP + depth, amp)
        self.bed(top, foot, color)
        line(self.d, foot, blend(color, self.dark, 0.5), 2)
        for _ in range(110):
            x = self.r.randrange(W)
            y = self.r.randrange(3, LIP)
            if self.im.getpixel((x, y))[3]:
                line(self.d, [(x, y), (x + self.r.randrange(1, 5), y - 1)], blend(color, self.l, 0.33))
        return foot


def outcrops(c, shale):
    # Elongated slate flakes vs rounded stones in a loess matrix below the roots.
    for x in range(-16, W, 11 if shale else 15):
        x += c.r.randrange(9)
        y = c.r.randint(49, 99)
        length = c.r.randint(12, 37) if shale else c.r.randint(6, 21)
        h = c.r.randint(3, 8)
        tilt = c.r.randrange(4, 13) if shale else c.r.randrange(-2, 4)
        ends = [
            (x, y),
            (x + 4, y - 3),
            (x + length - 5, y - tilt - 1),
            (x + length, y - tilt + 2),
            (x + length - 4, y - tilt + h),
            (x + 2, y + h),
        ]
        ink = blend(c.b, c.dark, c.r.uniform(0.18, 0.65))
        c.d.polygon(ends, fill=ink)
        line(c.d, ends[1:4], blend(ink, c.l, 0.46))
        line(c.d, ends[4:], blend(ink, c.dark, 0.48))


def snow(c, style):
    ice = style == "blue_ice"
    thick = {"rakes": 12, "drifts": 25, "blue_ice": 35, "needles": 15}[style]
    crown = blend(c.l, (221, 229, 219), 0.65)
    rock = blend(c.b, (66, 77, 83), 0.52)
    outcrops(c, True)
    c.crown(rock, thick + 3, 7)
    cap = [(x, y + 5 * max(0, math.sin(x * 0.038 + c.phase)) ** 3) for x, y in c.curve(24 + thick, 9)]
    lip = c.curve(22, 4)
    c.bed(c.curve(7, 7, 1.7), lip, crown)
    c.bed(lip, cap, blend(crown, (103, 147, 165), 0.48 if ice else 0.33))
    # Firn beds converge at a wind-scoured patch and fan out beneath the cornice.
    for fraction, tone in [(0.22, 0.25), (0.55, 0.47), (0.83, 0.32)]:
        band = [(x, lo + (hi - lo) * fraction) for (x, lo), (_, hi) in zip(lip, cap)]
        for start in range(0, len(band), 19):
            segment = band[start : start + c.r.randrange(10, 20)]
            if len(segment) > 1:
                line(c.d, segment, blend(crown, c.b, tone), 2)
    line(c.d, cap, blend(c.b, (74, 104, 117), 0.46), 3)
    line(c.d, [(x, y - 2) for x, y in cap], blend(c.l, crown, 0.56), 2)
    for x in range(9, W, 43 if ice else 53):
        x += c.r.randrange(-12, 13)
        y = c.r.randrange(12, 24)
        tip = LIP + c.r.randrange(thick // 2, thick + 9)
        tilt = c.r.choice([-1, 1]) * c.r.randint(3, 11)
        path = [(x - tilt, y), (x, y + 3), (x - 2, 27), (x + tilt, 32), (x + 2 * tilt, tip)]
        line(c.d, path, rock, 2)
        line(c.d, [(a + 2, b) for a, b in path[2:]], crown)
        if ice:
            c.d.polygon(
                [(x + 5, 30), (x + 17, 28), (x + 11, tip + 11)], fill=blend(c.b, (133, 182, 197), 0.68)
            )
            line(c.d, [(x + 5, 30), (x + 11, tip + 11)], c.l)
        elif style == "needles":
            line(
                c.d, [(x - 4, tip - 2), (x + 1, tip + 4), (x - 1, tip + 12), (x + 5, tip + 17)], "#706454", 3
            )
            line(c.d, [(x, tip + 9), (x - 6, tip + 12)], "#90806a")
        elif style == "rakes":
            c.d.rectangle((x + 9, tip + 1, x + 23, tip + 5), fill="#83867c")
        else:
            c.d.polygon([(x - 9, tip - 2), (x + 1, tip - 4), (x - 1, tip + 4), (x - 14, tip + 5)], fill=rock)
    for x in range(5, W, 9):
        y = c.r.randint(8, 19)
        if c.im.getpixel((x, y))[3]:
            line(c.d, [(x, y), (x + 5, y - 1)], crown)


def rooted(c, style):
    bamboo = style == "bamboo"
    peat = style in {"reed", "silt"}
    depth = {
        "bamboo": 34,
        "tea_loam": 27,
        "cane_mat": 25,
        "reed": 28,
        "silt": 21,
        "petals": 24,
        "stubble": 20,
        "fescue": 21,
        "roots": 18,
        "mycelium": 19,
    }[style]
    soil = blend(c.b, (117, 89, 62), 0.48 if not peat else 0.29)
    if bamboo:
        c.bed(c.curve(25, 4), c.curve(96, 14), blend(soil, c.l, 0.16))
        outcrops(c, False)
    top = c.crown(blend(c.b, c.l, 0.20), 4, 3)
    foot = c.curve(LIP + depth, 7, 0.8)
    c.bed(top, foot, soil)
    line(c.d, foot, blend(soil, c.dark, 0.66), 3)
    for _ in range(390):
        x = c.r.randrange(W)
        y = c.r.randrange(30, 24 + depth)
        line(c.d, [(x, y), (x + c.r.randrange(2, 7), y - 1)], blend(soil, c.l, c.r.uniform(0.08, 0.34)))
    if peat or style in {"tea_loam", "stubble"}:
        for y in [34, 42, 51]:
            for x in range(-11, W, 36):
                a = c.r.randint(9, 27)
                line(c.d, [(x, y + 2), (x + 6, y), (x + a, y + 1)], blend(soil, c.dark, 0.42), 2)
    root = blend(c.l, (182, 146, 87), 0.53)
    for origin in range(-6, W, 53 if bamboo else 34):
        x = origin + c.r.randrange(-13, 14)
        y = c.r.randint(26, 40)
        if bamboo or style in {"reed", "cane_mat", "silt"}:
            # The crowns and segmented runners share actual nodes. Hair roots hang
            # below their parent, then re-enter the uncut earth at varying depths.
            run = c.r.randrange(24, 62) if bamboo else c.r.randrange(13, 34)
            path = [
                (x - 5, y),
                (x + 3, y + 5),
                (x + run * 0.37, y + 3),
                (x + run * 0.7, y + 8),
                (x + run, y + 5),
            ]
            line(c.d, [(a + 1, b + 2) for a, b in path], c.dark, 6 if bamboo else 4)
            line(c.d, path, root, 4 if bamboo else 2)
            nodes = [n for n in path[1:-1] if c.r.random() > 0.18]
            for a, b in nodes:
                if bamboo:
                    line(c.d, [(a, b - 2), (a + 1, b + 3)], blend(root, c.dark, 0.68), 2)
                lean = c.r.randint(-9, 8)
                length = c.r.randint(10, 29)
                twig = [
                    (a, b + 2),
                    (a + lean * 0.4, b + 6),
                    (a + lean, b + length * 0.8),
                    (a + lean - 2, b + length),
                ]
                line(c.d, twig, blend(root, soil, 0.25), 2)
                line(c.d, [twig[1], (a + lean + 4, b + 9), (a + lean + 6, b + 13)], blend(root, soil, 0.4))
            line(c.d, [(x - 2, 14), (x + 3, 20), (x + 2, 28), path[1]], blend(soil, root, 0.58), 2)
        else:
            for j in range(3 if style in {"fescue", "stubble", "mycelium"} else 2):
                a = x + 6 * j
                tip = y + c.r.randrange(12, 31)
                fiber = blend(root, c.l, 0.75) if style == "mycelium" else blend(root, soil, 0.46)
                path = [(a, 17), (a - 2, 26), (a + 3, 33), (a - 3, tip - 4), (a - 1, tip)]
                line(c.d, path, c.dark, 3)
                line(c.d, path, fiber, 2 if style in {"roots", "tea_loam"} else 1)
                line(c.d, [path[2], (a + 8, 39), (a + 12, 40)], fiber)
        if style in {"fescue", "stubble", "bamboo", "reed", "tea_loam"}:
            for j in range(5):
                a = x + c.r.randrange(-5, 10)
                b = c.r.randrange(11, 19)
                line(c.d, [(a, b + 3), (a + 3, b), (a + 4 + c.r.randrange(3), b - 4)], c.a, 2)
        elif style == "mycelium":
            for j in range(3):
                a = x + j * 4
                b = y + j * 3
                c.d.pieslice((a - 5, b - 2, a + 5, b + 4), 175, 355, fill=c.a)
        elif style == "petals":
            c.d.ellipse((x, 14, x + 3, 15), fill=c.a)
    if style == "tea_loam":
        for x in range(-4, W, 17):
            y = 46 + c.r.randint(-4, 4)
            c.d.polygon(
                [(x, y), (x + 5, y - 4), (x + 14, y - 3), (x + 16, y + 2), (x + 3, y + 4)],
                fill=blend(soil, c.l, 0.32),
            )


def fractured(c, style):
    base = blend(c.b, (58, 66, 70), 0.36)
    gem = style == "cleavage"
    if gem:
        # Long cleavage faces in the host rock, crossing the bottom of the cut.
        c.d.rectangle((0, LIP, W, H), fill=base)
        for x in range(-30, W + 44, 24):
            point = (x + c.r.randint(8, 30), c.r.randint(39, 64))
            a = (x + 16, 23)
            b = (x + 40, 24)
            toe = (x - 13, H + 5)
            c.d.polygon([a, b, point, toe], fill=blend(c.b, c.l, c.r.uniform(0.04, 0.29)))
            c.d.polygon([b, (x + 49, 32), toe, point], fill=blend(c.b, c.dark, c.r.uniform(0.05, 0.57)))
            line(c.d, [point, toe], blend(c.b, c.l, 0.22))
    c.crown(blend(base, c.l, 0.35), 8, 6)
    if style in {"cleavage", "glass"}:
        for x in range(-9, W, 34):
            y = c.r.randint(17, 35)
            span = c.r.randint(25, 45)
            dx = c.r.randint(7, 17)
            p = [(x - 6, y), (x + 10, y - 5), (x + 25, y + 4), (x + 6, y + span), (x - dx, y + span + 8)]
            c.d.polygon(p, fill=blend(base, c.b, 0.42))
            c.d.polygon([p[1], p[2], p[3]], fill=blend(base, c.l, 0.29))
            line(c.d, [p[1], p[3], p[4]], blend(base, c.l, 0.46))
        for x in (-13, 86, 204, 297):
            x += c.r.randint(-11, 12)
            y = c.r.randint(8, 24)
            flip = c.r.choice([-1, 1])
            reach = c.r.randint(28, 44)
            p = [
                (x, y),
                (x + 8 * flip, 26),
                (x + 5 * flip, 35),
                (x + 16 * flip, 42),
                (x + reach * flip, 66),
                (x + (reach + 15) * flip, 76),
            ]
            if gem:
                side = [p[3], (x + 32 * flip, 39), (x + 37 * flip, 32), (x + 57 * flip, 30)]
                # Wedge-shaped seams pinch out towards their ends. A few prisms
                # break through at the joint; long quiet dark planes separate them.
                for arm, width in [(p, c.r.randint(4, 6)), (side, 3)]:
                    line(c.d, arm, blend(c.b, c.dark, 0.58), width + 3)
                    for j in range(1, len(arm)):
                        line(c.d, arm[j - 1 : j + 1], blend(c.a, c.b, 0.07 * j), max(1, width - j // 2))
                    line(c.d, arm[1:3], blend(c.a, c.pale, 0.32), 1)
                # A pocket carries several distinct facets, with only the ridge catching light.
                for j in range(c.r.choice([2, 3])):
                    a = x + (9 + j * 6) * flip
                    b = 43 + j * 2
                    tip = (a + (5 + j) * flip, b - c.r.randrange(9, 22))
                    shoulder = (a + 5, b - 5)
                    c.d.polygon([(a - 5, b), tip, shoulder, (a + 2, b + 3)], fill=blend(c.a, c.b, 0.21))
                    c.d.polygon([tip, shoulder, (a + 2, b + 3)], fill=blend(c.a, c.dark, 0.45))
                    line(c.d, [(a - 4, b), tip], (166, 208, 196), 2)
            else:
                for j in (0, 4, 9):
                    line(
                        c.d,
                        [(x + 2 + j, y + 24), (x + 9 + j, y + 18), (x + 20 + j, y + 16)],
                        blend(base, c.l, 0.39),
                    )
    else:
        for x in range(-5, W, 15 if style == "columns" else 27):
            y = c.r.randint(16, 24)
            w = c.r.randint(10, 17)
            foot = c.r.randint(55, 93)
            c.d.polygon([(x - 3, y), (x + w, y - 4), (x + w - 2, foot), (x + 3, foot + 5)], fill=base)
            c.d.polygon(
                [(x + w // 2, y + 4), (x + w, y - 4), (x + w - 2, foot), (x + w // 2, foot + 2)], fill=c.dark
            )
            c.d.polygon(
                [(x - 3, y), (x + 2, y - 5), (x + w - 3, y - 7), (x + w, y - 4), (x + w // 2, y + 4)],
                fill=blend(c.b, c.l, 0.50),
            )
            line(c.d, [(x + 4, y + 9), (x + 3, foot - 3)], blend(base, c.l, 0.27))
            if style == "scree":
                line(c.d, [(x, foot - 8), (x + w, foot - 13)], c.dark, 3)


def built(c, style):
    top = blend(c.b, c.l, 0.3)
    c.crown(top, 7, 4)
    step = {"flags": 34, "orbit": 51, "planks": 29, "brick": 18, "chamotte": 13, "shell_bed": 49}[style]
    for row in range(3 if style in {"brick", "chamotte"} else 2):
        y = 19 + row * (9 if style == "chamotte" else 13)
        for x in range(-step + row % 2 * step // 2, W, step):
            end = x + step - c.r.randrange(1, 4)
            b = y + c.r.randint(-2, 2)
            color = blend(c.b, c.l, c.r.uniform(0.12, 0.45))
            points = [
                (x, b + 3),
                (x + 4, b),
                (end - 3, b - 1),
                (end, b + 2),
                (end - 2, b + 11),
                (x + 2, b + 12),
            ]
            c.d.polygon([(a, k + 3) for a, k in points], fill=c.dark)
            c.d.polygon(points, fill=color)
            line(c.d, points[1:4], blend(color, c.l, 0.6))
            if style == "orbit" and row == 0:
                line(c.d, [(x + 8, b + 4), (x + 14, b + 2), (x + 19, b + 4)], c.a)
            elif style == "planks" and row == 0:
                c.d.rectangle((x + 3, b + 2, x + 6, b + 10), fill=c.dark)
                line(c.d, [(x + 9, b + 4), (x + 20, b + 3)], c.pale)
            elif style == "shell_bed" and row == 1:
                c.d.arc((x + 7, b + 2, x + 17, b + 8), 140, 420, fill=c.pale, width=2)


def sediment(c, style):
    slots = {"alluvium": 9, "sand": 14, "shingle": 8, "reef": 13, "halite": 7, "ropes": 16}
    sep = slots[style]
    c.crown(blend(c.b, c.l, 0.34), 10, 4)
    for i in range(4):
        y = 21 + i * sep
        upper = c.curve(y, 3 + i * 1.2, 1 + i * 0.35, i)
        lower = c.curve(y + sep, 4, 1.2 + i * 0.4, i + 0.4)
        bed = blend(c.b, c.l, [0.22, 0.55, 0.12, 0.37][i])
        c.bed(upper, lower, bed)
        line(c.d, lower, blend(bed, c.dark, 0.42), 2)
        if style in {"sand", "alluvium", "ropes"}:
            for x in range(c.r.randrange(-8, 2), W, 19):
                yy = upper[min(len(upper) - 1, max(0, x // 2))][1] + 4
                line(
                    c.d,
                    [(x, yy + 4), (x + 8, yy + 2), (x + 17, yy - 1 if style == "sand" else yy + 2)],
                    blend(bed, c.l, 0.45),
                )
                if style == "ropes":
                    c.d.ellipse((x + 2, yy, x + 7, yy + 4), fill=c.dark)
        else:
            for x in range(-3, W, 11 if style == "shingle" else 17):
                x += c.r.randint(-3, 4)
                yy = upper[min(len(upper) - 1, max(0, x // 2))][1] + c.r.randint(2, 6)
                if style == "shingle":
                    c.d.ellipse((x, yy, x + 9, yy + 4), fill=blend(bed, c.dark, 0.45))
                    line(c.d, [(x + 2, yy + 1), (x + 6, yy)], c.l)
                elif style == "reef":
                    c.d.arc((x, yy - 2, x + 9, yy + 5), 165, 347, fill=c.pale, width=2)
                else:
                    length = c.r.randrange(5, 13)
                    c.d.polygon(
                        [(x, yy), (x + 3, yy - 3), (x + length, yy - 3), (x + length - 1, yy + 1)],
                        fill=blend(bed, c.pale, 0.63),
                    )
                    if c.r.random() < 0.35:
                        line(c.d, [(x + 2, yy - 2), (x + length - 2, yy - 2)], c.pale)


def escarpment(base, style, bed, light, accent, seed):
    c = Cut(base, bed, light, accent, seed)
    if style in {"drifts", "rakes", "blue_ice", "needles"}:
        snow(c, style)
    elif style in {"cleavage", "glass", "columns", "scree"}:
        fractured(c, style)
    elif style in {"flags", "orbit", "planks", "brick", "chamotte", "shell_bed"}:
        built(c, style)
    elif style in {"alluvium", "sand", "shingle", "reef", "halite", "ropes"}:
        sediment(c, style)
    elif style in {
        "bamboo",
        "tea_loam",
        "cane_mat",
        "reed",
        "silt",
        "petals",
        "stubble",
        "fescue",
        "roots",
        "mycelium",
    }:
        rooted(c, style)
    else:
        raise ValueError(f"Missing island section for {style}")
    # Sparse two-texel inclusions, softly grouped instead of bright pixel noise.
    rgba = np.array(c.im)
    noise = np.random.default_rng(seed).integers(-4, 5, (H // 2, W // 2)).repeat(2, axis=0).repeat(2, axis=1)
    rgba[:, :, :3] = np.clip(rgba[:, :, :3].astype(int) + noise[:, :, None], 0, 255)
    # Feather the landward edge over the real soil in short pixel steps.
    start = (rgba[:, :, 3] > 0).argmax(axis=0)
    distance = np.arange(LIP)[:, None] - start
    strength = np.clip((distance + 1) / 8.0, 0, 1)
    rgba[:LIP, :, 3] = (rgba[:LIP, :, 3] * strength).astype("uint8")
    return Image.fromarray(rgba)
