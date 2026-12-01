#!/usr/bin/env python3
"""Generate the refined 32 px pixel-art atlas for every expedition spoil."""
from pathlib import Path
import json
import math

from PIL import Image, ImageDraw

from spoil_icon_refinement import refine_icon

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/icons/items/spoils"
TILE = 32
COLUMNS = 10
INK = "#302820"
LIGHT = "#f4e8c9"


def color(value):
    return "#" + value.lstrip("#")


def mix(a, b, amount):
    ca = [int(a.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]
    return "#" + "".join(f"{round(x + (y - x) * amount):02x}" for x, y in zip(ca, cb))


def draw_shape(draw, shape, main, accent):
    dark = mix(main, INK, 0.46)
    pale = mix(accent, LIGHT, 0.48)

    def poly(points, fill=main, outline=INK, width=1):
        draw.polygon(points, fill=fill)
        if outline:
            draw.line(points + [points[0]], fill=outline, width=width, joint="curve")

    def line(points, fill=INK, width=1):
        draw.line(points, fill=fill, width=width, joint="curve")

    def rect(box, fill=main, outline=INK, width=1):
        draw.rectangle(box, fill=fill, outline=outline, width=width)

    def ellipse(box, fill=main, outline=INK, width=1):
        draw.ellipse(box, fill=fill, outline=outline, width=width)

    def arc(box, start, end, fill=accent, width=2):
        draw.arc(box, start=start, end=end, fill=fill, width=width)

    if shape == "gill":
        for pts in ([(7, 23), (5, 13), (9, 6), (13, 8), (12, 17)], [(12, 24), (12, 10), (17, 4), (21, 8), (18, 19)], [(17, 24), (20, 13), (25, 10), (27, 15), (23, 22)]):
            poly(pts)
            line([pts[0], pts[2]], accent)
        ellipse((18, 23, 21, 27), accent, None)
    elif shape == "whistle":
        poly([(5, 11), (20, 7), (25, 11), (23, 18), (8, 21), (5, 17)])
        ellipse((8, 12, 13, 17), dark)
        line([(18, 9), (20, 16)], accent, 2)
        line([(22, 17), (27, 24), (24, 27)], accent, 2)
    elif shape == "orb":
        poly([(13, 4), (22, 6), (27, 14), (23, 24), (13, 27), (5, 21), (4, 12), (8, 7)])
        arc((3, 10, 28, 22), 195, 345, accent, 2)
        line([(8, 11), (12, 8)], pale, 2)
        rect((19, 16, 20, 17), accent, None)
    elif shape == "crystal":
        poly([(5, 25), (8, 18), (22, 17), (27, 25)], dark)
        poly([(9, 21), (13, 4), (20, 7), (23, 20), (16, 26)])
        poly([(13, 4), (16, 20), (9, 21)], accent, None)
        line([(16, 8), (20, 18)], pale)
    elif shape == "twin_core":
        poly([(4, 10), (10, 5), (16, 9), (17, 19), (11, 25), (5, 21)])
        poly([(16, 8), (23, 7), (28, 14), (24, 23), (17, 20)], accent)
        line([(14, 9), (12, 15), (17, 18), (14, 23)], LIGHT)
    elif shape == "fuse":
        arc((4, 5, 26, 27), 20, 320, main, 4)
        arc((8, 9, 22, 23), 25, 285, accent, 1)
        rect((20, 4, 26, 10), dark)
        line([(22, 5), (25, 5)], pale)
    elif shape == "root":
        poly([(14, 3), (20, 7), (18, 13), (24, 17), (20, 23), (15, 19), (12, 28), (8, 25), (11, 17), (5, 20), (3, 15), (10, 11)])
        poly([(17, 9), (25, 8), (26, 16), (19, 17)], LIGHT, accent)
        line([(21, 10), (23, 14)], accent)
    elif shape == "valve":
        ellipse((4, 4, 27, 27), dark)
        ellipse((7, 7, 24, 24), main)
        for angle in (0, 90, 180, 270):
            x = 15 + round(math.cos(math.radians(angle)) * 9)
            y = 15 + round(math.sin(math.radians(angle)) * 9)
            line([(15, 15), (x, y)], accent, 3)
        rect((12, 12, 18, 18), accent)
        rect((14, 14, 16, 16), dark, None)
    elif shape == "saw":
        poly([(4, 21), (6, 9), (12, 4), (16, 8), (20, 5), (23, 11), (28, 12), (25, 19), (17, 24)])
        ellipse((10, 12, 17, 19), dark)
        line([(8, 10), (11, 8), (13, 10)], accent)
    elif shape == "key":
        ellipse((4, 4, 16, 16), main, INK, 2)
        ellipse((7, 7, 13, 13), dark)
        poly([(12, 12), (25, 24), (22, 27), (18, 23), (16, 25), (9, 15)])
        line([(21, 5), (27, 11)], accent, 2)
        line([(24, 4), (27, 7)], accent, 2)
    elif shape == "insulator":
        line([(15, 3), (15, 28)], dark, 3)
        for y, half in ((7, 5), (12, 8), (18, 10)):
            poly([(15 - half, y + 4), (15 - half + 2, y), (15 + half - 2, y), (15 + half, y + 4)])
            line([(15 - half + 3, y + 1), (15 + half - 3, y + 1)], accent)
        line([(22, 3), (25, 6), (22, 8), (26, 11)], pale, 2)
    elif shape == "pendulum":
        poly([(14, 3), (18, 3), (18, 20), (14, 20)], main)
        ellipse((9, 18, 23, 29), dark)
        ellipse((11, 18, 21, 26), main)
        line([(15, 5), (15, 18)], accent, 2)
        poly([(10, 2), (22, 2), (20, 6), (12, 6)], accent)
    elif shape == "anchor":
        line([(15, 5), (15, 24)], main, 4)
        ellipse((11, 3, 19, 10), accent, INK, 2)
        line([(7, 12), (24, 12)], main, 3)
        arc((4, 10, 27, 29), 5, 175, main, 4)
        poly([(4, 18), (4, 25), (10, 22)], accent)
        poly([(27, 18), (27, 25), (21, 22)], accent)
        line([(19, 14), (23, 20)], LIGHT, 2)
    elif shape == "trident":
        line([(15, 11), (15, 28)], main, 3)
        for x, top in ((6, 5), (15, 3), (24, 7)):
            poly([(x - 2, top + 7), (x, top), (x + 2, top + 7)], main)
            line([(x, top + 6), (x, 16)], main, 2)
        arc((5, 7, 25, 20), 0, 180, main, 2)
        line([(11, 20), (19, 20)], accent, 2)
        line([(12, 23), (18, 23)], accent, 2)
    elif shape == "shell":
        poly([(4, 23), (5, 12), (10, 5), (17, 3), (25, 8), (28, 18), (23, 25)])
        for end in ((8, 10), (12, 6), (18, 5), (24, 10)):
            line([(15, 23), end], accent)
        line([(18, 5), (15, 12), (19, 15), (14, 23)], dark, 2)
    elif shape == "claw":
        poly([(5, 24), (4, 13), (10, 5), (17, 3), (15, 11), (10, 15), (12, 23)])
        poly([(13, 24), (15, 14), (23, 9), (28, 11), (25, 17), (20, 17), (21, 25)], accent)
        line([(7, 11), (11, 8)], pale, 2)
    elif shape == "bootprint":
        poly([(4, 11), (10, 5), (23, 7), (28, 15), (23, 26), (9, 27), (3, 20)], main)
        poly([(11, 8), (18, 8), (20, 15), (17, 18), (19, 23), (11, 23), (9, 17)], dark, None)
        for x in (11, 15, 19):
            line([(x, 10), (x + 1, 13)], accent)
    elif shape == "pouch":
        rect((12, 3, 20, 9), accent)
        poly([(10, 8), (22, 8), (25, 16), (23, 25), (16, 28), (7, 24), (6, 15)])
        line([(8, 12), (24, 12)], LIGHT, 2)
        line([(9, 15), (6, 20)], accent, 2)
        line([(23, 15), (27, 20)], accent, 2)
    elif shape == "coral":
        line([(15, 27), (15, 8)], main, 5)
        line([(15, 18), (7, 12), (7, 6)], main, 4)
        line([(16, 15), (24, 10), (24, 4)], main, 4)
        line([(13, 12), (11, 5)], main, 3)
        for x, y in ((7, 6), (11, 4), (24, 4), (15, 7)):
            ellipse((x - 2, y - 2, x + 2, y + 2), accent, None)
        line([(8, 27), (23, 27)], accent, 2)
    elif shape == "barnacle":
        poly([(4, 21), (7, 8), (16, 4), (26, 9), (28, 23), (18, 28), (8, 26)], main)
        for x, y, r in ((11, 12, 4), (20, 12, 3), (17, 21, 4)):
            ellipse((x - r, y - r, x + r, y + r), accent)
            ellipse((x - 1, y - 1, x + 1, y + 1), dark, None)
    elif shape == "sickle":
        poly([(5, 25), (9, 12), (18, 4), (27, 4), (21, 9), (14, 11), (11, 24)])
        poly([(18, 4), (27, 4), (23, 7)], accent, None)
        line([(8, 22), (5, 28)], dark, 4)
        line([(20, 7), (17, 10), (21, 12)], LIGHT)
    elif shape == "mask":
        poly([(5, 6), (15, 3), (26, 7), (24, 20), (16, 27), (7, 22)])
        line([(8, 11), (12, 10), (13, 13)], dark, 2)
        arc((9, 10, 23, 23), 10, 155, accent, 2)
        poly([(22, 5), (27, 7), (25, 12)], accent, None)
    elif shape == "spool":
        rect((7, 5, 24, 9), dark)
        rect((6, 23, 25, 27), dark)
        poly([(10, 8), (22, 8), (20, 24), (11, 24)], main)
        for y in (11, 15, 19):
            line([(10, y), (21, y - 2)], accent, 2)
        line([(21, 18), (27, 15), (28, 20)], pale, 2)
    elif shape == "eye":
        for angle in range(0, 360, 45):
            x = 15 + round(math.cos(math.radians(angle)) * 13)
            y = 15 + round(math.sin(math.radians(angle)) * 13)
            line([(15, 15), (x, y)], dark, 2)
        ellipse((5, 5, 26, 26), main)
        ellipse((9, 8, 22, 23), accent)
        ellipse((13, 9, 17, 22), dark, None)
        line([(10, 9), (13, 8)], LIGHT, 2)
    elif shape == "bone_chain":
        for i, (x, y) in enumerate(((7, 6), (20, 7), (20, 20), (7, 20))):
            rect((x - 3, y - 4, x + 3, y + 4), main)
            line([(x - 2, y), (x + 2, y)], accent)
            if i < 3:
                nx, ny = ((20, 7), (20, 20), (7, 20))[i]
                line([(x, y), (nx, ny)], dark, 3)
                mx, my = (x + nx) // 2, (y + ny) // 2
                ellipse((mx - 2, my - 2, mx + 2, my + 2), None, accent, 1)
    elif shape == "knives":
        for offset in (-5, 0, 5):
            poly([(15 + offset, 4), (18 + offset, 7), (15 + offset, 20), (12 + offset, 20)], main)
            rect((12 + offset, 19, 16 + offset, 26), dark)
        line([(6, 17), (25, 22)], accent, 3)
        line([(21, 21), (23, 28)], accent, 2)
    elif shape == "ghost_key":
        rect((5, 4, 20, 16), main, INK, 2)
        rect((9, 7, 16, 16), dark, None)
        poly([(11, 15), (17, 15), (18, 27), (23, 27), (23, 23), (20, 23), (20, 19), (14, 19)], accent)
        line([(7, 6), (10, 5)], LIGHT)
    elif shape == "stele":
        poly([(7, 26), (7, 11), (11, 5), (19, 4), (24, 10), (24, 26)], main)
        rect((4, 25, 28, 28), dark)
        line([(11, 10), (19, 9)], accent, 2)
        line([(5, 24), (2, 21)], accent)
        line([(26, 25), (29, 22)], accent)
    elif shape == "husk":
        arc((4, 4, 27, 28), 65, 300, main, 6)
        for box in ((8, 7, 17, 12), (6, 12, 16, 17), (8, 17, 18, 22), (13, 21, 22, 26)):
            arc(box, 70, 270, accent, 2)
        rect((22, 5, 24, 7), pale, None)
    elif shape == "lantern":
        line([(5, 6), (18, 6), (22, 11)], main, 2)
        poly([(5, 6), (2, 3), (4, 10)], accent)
        poly([(19, 10), (26, 10), (27, 21), (22, 27), (17, 21)], main)
        ellipse((19, 13, 24, 20), pale, accent)
        line([(20, 8), (24, 8)], accent, 2)
    elif shape == "ice_crown":
        poly([(4, 23), (5, 8), (10, 15), (12, 4), (17, 14), (22, 5), (25, 16), (28, 10), (26, 25)], main)
        rect((5, 22, 26, 26), dark)
        line([(8, 23), (23, 23)], accent, 2)
        line([(12, 7), (13, 12)], pale)
    elif shape == "pot_lid":
        ellipse((3, 5, 28, 27), main, INK, 2)
        ellipse((7, 8, 24, 24), dark, accent, 2)
        rect((13, 3, 18, 9), accent)
        poly([(6, 14), (12, 12), (13, 20), (7, 21)], main, accent)
        line([(8, 14), (11, 19)], LIGHT)
    elif shape == "fang":
        poly([(8, 5), (20, 4), (25, 10), (20, 15), (14, 27), (9, 28), (12, 16)], main)
        poly([(12, 16), (20, 15), (14, 27), (9, 28)], dark, None)
        line([(11, 8), (19, 7), (20, 11)], accent, 2)
    elif shape == "comet":
        poly([(18, 4), (26, 7), (27, 15), (21, 21), (13, 19), (11, 11)], main)
        poly([(13, 15), (4, 26), (12, 22), (10, 28), (20, 19)], accent)
        line([(15, 9), (5, 15), (10, 16)], main, 2)
        line([(20, 7), (23, 10)], LIGHT, 2)
    elif shape == "whip":
        arc((4, 3, 26, 27), 280, 170, main, 4)
        line([(10, 24), (5, 28)], dark, 4)
        poly([(22, 5), (27, 4), (26, 11), (23, 14), (21, 10)], accent)
        line([(23, 6), (25, 8)], LIGHT)
    elif shape == "furnace":
        poly([(5, 27), (5, 10), (10, 4), (22, 4), (27, 10), (27, 27)], main)
        rect((9, 12, 23, 25), dark, accent)
        for x in (11, 15, 19):
            line([(x, 14), (x, 23)], accent, 2)
        rect((12, 20, 21, 24), "#d8793f", None)
        ellipse((22, 8, 25, 11), accent)
    elif shape == "gear_tail":
        for x, y, r in ((7, 20, 5), (15, 14, 5), (22, 8, 4)):
            ellipse((x - r, y - r, x + r, y + r), main)
            ellipse((x - 2, y - 2, x + 2, y + 2), dark)
        arc((16, 12, 30, 27), 190, 540, accent, 2)
        line([(4, 25), (2, 28)], accent, 2)
    elif shape == "sucker":
        ellipse((3, 5, 27, 27), main, INK, 2)
        ellipse((7, 8, 23, 24), accent, dark, 2)
        ellipse((11, 11, 20, 21), main, dark, 2)
        for x, y in ((5, 3), (27, 8), (25, 27)):
            poly([(x - 2, y + 2), (x, y - 2), (x + 2, y + 2)], main)
    elif shape == "lens":
        poly([(15, 3), (25, 8), (25, 20), (15, 27), (6, 21), (6, 9)], main)
        poly([(4, 9), (0, 13), (5, 17)], accent)
        poly([(26, 8), (31, 12), (26, 16)], accent)
        line([(15, 5), (10, 20), (23, 10), (15, 24)], pale, 2)
    elif shape == "horn":
        poly([(7, 25), (5, 16), (10, 7), (18, 3), (15, 11), (21, 6), (27, 7), (21, 14), (17, 25)], main)
        poly([(7, 25), (17, 25), (19, 20), (9, 19)], dark)
        poly([(13, 19), (17, 15), (20, 19), (17, 23)], accent)
    elif shape == "mushroom":
        poly([(4, 14), (7, 7), (15, 3), (24, 6), (28, 14)], main)
        line([(5, 15), (27, 15)], accent, 3)
        poly([(12, 15), (20, 15), (19, 26), (13, 26)], accent)
        for x in (8, 13, 19, 24):
            line([(x, 16), (15, 20)], dark)
        line([(23, 7), (26, 10)], LIGHT, 2)
    elif shape in ("folded_note", "wager", "menu", "tea_menu", "playlist", "forecast", "map_edict"):
        # Paper keepsakes share material, but each has its own cut and folding pattern.
        if shape == "folded_note":
            poly([(6, 8), (24, 5), (27, 22), (9, 27)], main)
            poly([(6, 8), (15, 14), (24, 5)], accent, None)
            line([(15, 14), (16, 25)], dark)
            ellipse((19, 18, 23, 22), accent, None)
        elif shape == "wager":
            poly([(5, 4), (26, 6), (24, 27), (4, 25)], main)
            line([(15, 6), (14, 25)], dark)
            line([(8, 10), (12, 10)], accent)
            ellipse((6, 15, 12, 21), accent, None)
            line([(18, 18), (22, 18)], dark)
        elif shape == "menu":
            rect((4, 5, 27, 26), main)
            for y in (9, 13, 17, 21):
                line([(8, y), (22, y - 1)], dark)
            line([(7, 3), (25, 28)], accent, 2)
        elif shape == "tea_menu":
            poly([(8, 3), (24, 4), (22, 28), (6, 26)], main)
            arc((10, 9, 21, 18), 0, 180, accent, 2)
            line([(11, 10), (20, 10)], accent, 2)
            ellipse((15, 20, 21, 25), "#8f6846", None)
        elif shape == "playlist":
            poly([(8, 3), (24, 5), (22, 28), (6, 25)], main)
            for y in (9, 13, 17, 21):
                line([(10, y), (19, y)], dark)
            line([(17, 19), (23, 25)], accent, 2)
            line([(23, 19), (17, 25)], accent, 2)
        elif shape == "forecast":
            rect((4, 4, 27, 27), main)
            line([(15, 5), (15, 26)], dark)
            line([(5, 15), (26, 15)], dark)
            for x, y in ((9, 9), (20, 9), (9, 20)):
                ellipse((x - 2, y - 2, x + 2, y + 2), accent, None)
            poly([(17, 17), (26, 16), (25, 26), (18, 24)], dark, None)
        else:
            poly([(3, 8), (10, 4), (18, 7), (27, 4), (28, 23), (19, 27), (11, 23), (4, 27)], main)
            line([(10, 5), (11, 23)], dark)
            line([(18, 7), (19, 26)], dark)
            line([(7, 19), (12, 13), (18, 17), (24, 9)], accent, 2)
            line([(23, 4), (27, 8)], "#7b4034", 2)
    elif shape == "eye_stone":
        rect((7, 21, 25, 27), dark)
        poly([(3, 14), (9, 6), (20, 4), (28, 13), (21, 22), (9, 21)], main)
        poly([(8, 13), (14, 8), (22, 12), (16, 18)], accent)
        ellipse((13, 10, 17, 16), dark, None)
    elif shape == "fist_slab":
        poly([(4, 5), (26, 4), (28, 25), (6, 28)], main)
        for x, y in ((9, 8), (14, 7), (19, 8), (23, 10)):
            rect((x, y, x + 3, y + 7), dark, None)
        poly([(11, 15), (22, 14), (21, 23), (12, 24)], dark, None)
        line([(5, 20), (10, 17), (8, 12)], accent, 2)
        line([(25, 8), (22, 13), (27, 17)], accent, 2)
    elif shape in ("booklet", "logbook"):
        poly([(5, 5), (24, 4), (26, 26), (7, 27)], main)
        line([(9, 5), (11, 26)], accent, 2)
        for y in (9, 15, 21):
            line([(8, y), (12, y + 1)], LIGHT)
        if shape == "booklet":
            rect((14, 8, 21, 15), None, dark)
            line([(15, 19), (22, 19)], dark)
        else:
            for x in (15, 19, 23):
                line([(x, 9), (x - 1, 13)], accent, 2)
            line([(15, 18), (23, 18)], dark)
            line([(15, 22), (21, 22)], dark)
    elif shape == "tooth_crown":
        for i in range(9):
            angle = math.radians(200 + i * 20)
            x = 15 + round(math.cos(angle) * 11)
            y = 18 + round(math.sin(angle) * 11)
            poly([(x - 2, y + 4), (x, y - 5), (x + 2, y + 4)], main)
        arc((3, 6, 28, 29), 0, 180, accent, 4)
    elif shape == "spoon":
        ellipse((17, 3, 28, 14), main, INK, 2)
        ellipse((20, 6, 25, 11), accent, None)
        line([(19, 13), (8, 27)], main, 4)
        line([(18, 15), (10, 25)], pale)
        ellipse((5, 23, 11, 29), dark)
    elif shape == "star_box":
        poly([(5, 7), (25, 5), (28, 23), (8, 28), (4, 21)], main)
        poly([(5, 7), (14, 3), (26, 5), (17, 11)], accent)
        poly([(15, 8), (17, 13), (22, 14), (18, 17), (18, 22), (14, 18), (9, 20), (11, 15), (8, 11), (13, 12)], LIGHT, dark)
        poly([(24, 5), (28, 7), (25, 11)], dark, None)
    elif shape == "return_scroll":
        poly([(6, 6), (25, 5), (26, 24), (7, 26)], main)
        ellipse((3, 4, 10, 27), accent)
        ellipse((22, 4, 29, 25), accent)
        line([(10, 11), (21, 10)], dark)
        line([(10, 15), (20, 14)], dark)
        rect((13, 17, 20, 22), "#a54e3d", None)
    elif shape == "tuning_fork":
        line([(9, 4), (9, 16), (15, 21), (21, 16), (21, 4)], main, 4)
        line([(15, 20), (15, 28)], main, 4)
        line([(12, 23), (19, 26)], dark, 3)
        line([(19, 24), (26, 28)], accent, 2)
        line([(8, 5), (8, 11)], pale)
    elif shape == "visor":
        poly([(5, 4), (25, 4), (28, 12), (23, 25), (15, 29), (6, 24), (3, 12)], main)
        poly([(6, 10), (25, 9), (23, 14), (7, 15)], dark, None)
        line([(8, 12), (22, 11)], accent, 2)
        line([(15, 15), (15, 25)], dark, 2)
    elif shape == "magma_core":
        poly([(14, 3), (24, 6), (29, 16), (23, 27), (10, 28), (3, 18), (6, 8)], main)
        line([(15, 4), (13, 12), (18, 15), (14, 27)], accent, 3)
        line([(5, 16), (13, 12), (9, 7)], accent, 2)
        line([(18, 15), (26, 13)], accent, 2)
        line([(10, 9), (12, 7)], pale)
    elif shape == "door_knocker":
        poly([(10, 3), (21, 4), (25, 11), (18, 16), (8, 12)], main)
        ellipse((6, 11, 26, 29), None, accent, 4)
        poly([(5, 16), (1, 13), (4, 22)], main)
        poly([(26, 16), (30, 13), (28, 22)], main)
        line([(12, 6), (18, 6)], pale, 2)
    elif shape == "exp_stone":
        poly([(5, 23), (4, 13), (10, 5), (21, 4), (28, 12), (25, 25), (13, 28)], main)
        line([(10, 20), (15, 9), (21, 18), (14, 23), (10, 20)], accent, 2)
        line([(8, 10), (12, 7)], pale)
    elif shape == "exp_blade":
        poly([(7, 25), (9, 10), (23, 3), (26, 5), (18, 18), (12, 26)], main)
        poly([(9, 10), (23, 3), (18, 13), (11, 20)], accent, None)
        line([(8, 23), (5, 28)], dark, 3)
        line([(14, 12), (21, 7)], pale)
    elif shape == "exp_vial":
        rect((11, 3, 21, 8), dark)
        poly([(10, 8), (22, 8), (23, 13), (27, 19), (24, 27), (8, 27), (5, 19), (9, 13)], main)
        poly([(8, 18), (24, 18), (23, 25), (9, 25)], accent, None)
        line([(10, 11), (22, 11)], pale, 2)
        rect((10, 15, 12, 19), pale, None)
    elif shape == "exp_tag":
        line([(15, 2), (16, 8)], accent, 2)
        ellipse((12, 3, 19, 10), None, dark, 2)
        poly([(8, 8), (24, 7), (27, 24), (17, 29), (5, 24)], main)
        ellipse((13, 9, 18, 14), dark)
        line([(10, 18), (21, 16)], accent, 2)
        line([(11, 22), (20, 21)], dark)
    elif shape == "exp_seed":
        poly([(15, 28), (6, 23), (5, 12), (13, 5), (20, 7), (22, 18)], main)
        poly([(17, 17), (19, 5), (27, 3), (26, 12)], accent)
        line([(15, 26), (15, 10), (20, 8)], dark, 2)
        line([(9, 14), (13, 10)], pale)
    elif shape == "exp_cloth":
        poly([(4, 10), (16, 4), (28, 9), (24, 25), (11, 28), (3, 21)], main)
        poly([(4, 10), (14, 14), (28, 9), (16, 4)], accent, None)
        line([(14, 14), (11, 27)], dark, 2)
        line([(7, 19), (12, 21), (20, 18), (24, 20)], pale)
    elif shape == "exp_gear":
        for angle in range(0, 360, 45):
            x = 15 + round(math.cos(math.radians(angle)) * 12)
            y = 15 + round(math.sin(math.radians(angle)) * 12)
            rect((x - 2, y - 2, x + 2, y + 2), main)
        ellipse((5, 5, 26, 26), main)
        ellipse((10, 10, 21, 21), accent)
        ellipse((13, 13, 18, 18), dark)
        line([(9, 8), (13, 7)], pale)
    elif shape == "exp_orb":
        ellipse((3, 10, 15, 23), main)
        ellipse((12, 3, 26, 18), accent)
        ellipse((16, 16, 28, 28), main)
        ellipse((7, 13, 11, 18), pale, None)
        ellipse((16, 6, 20, 10), pale, None)
        ellipse((19, 19, 23, 23), dark, None)
    elif shape == "exp_rope":
        arc((3, 3, 27, 27), 15, 335, main, 5)
        arc((8, 8, 22, 22), 30, 310, accent, 2)
        line([(8, 23), (3, 28)], main, 3)
        line([(23, 21), (28, 26)], main, 3)
        rect((12, 12, 19, 19), dark)
        line([(13, 14), (18, 17)], pale)
    elif shape == "exp_claw":
        poly([(5, 24), (6, 10), (16, 3), (25, 5), (18, 11), (15, 23), (10, 28)], main)
        poly([(16, 3), (25, 5), (18, 11), (14, 10)], accent, None)
        line([(8, 14), (12, 9)], pale, 2)
        rect((7, 22, 15, 27), dark)
    elif shape == "exp_shell":
        ellipse((3, 4, 27, 28), main)
        arc((7, 7, 24, 24), 20, 350, accent, 3)
        arc((11, 11, 20, 20), 40, 330, dark, 2)
        ellipse((13, 13, 18, 18), accent)
        poly([(20, 21), (29, 24), (24, 28), (17, 26)], main)
        line([(7, 9), (11, 7)], pale)
    elif shape == "exp_bell":
        line([(15, 2), (15, 7)], accent, 2)
        ellipse((12, 3, 19, 9), dark)
        poly([(7, 22), (9, 11), (14, 7), (20, 8), (24, 13), (25, 22)], main)
        rect((5, 21, 27, 25), accent)
        ellipse((13, 24, 19, 29), dark)
        line([(11, 12), (14, 10)], pale, 2)
    elif shape == "exp_bone":
        line([(8, 23), (23, 8)], main, 6)
        for x, y in ((6, 21), (9, 25), (21, 6), (25, 9)):
            ellipse((x - 3, y - 3, x + 3, y + 3), main)
        line([(11, 20), (20, 11)], pale, 2)
        line([(13, 19), (17, 15)], accent, 2)
    elif shape == "exp_ring":
        ellipse((3, 3, 28, 28), main, INK, 2)
        ellipse((9, 9, 22, 22), None, accent, 3)
        poly([(12, 3), (16, 0), (21, 4), (17, 9)], accent)
        line([(8, 7), (12, 5)], pale, 2)
    elif shape == "exp_scroll":
        poly([(6, 6), (25, 4), (27, 24), (8, 27)], main)
        ellipse((3, 4, 10, 27), accent)
        line([(11, 11), (22, 9)], dark)
        line([(12, 16), (23, 14)], dark)
        line([(12, 21), (19, 20)], accent, 2)
        line([(8, 8), (11, 7)], pale)
    elif shape == "exp_pouch":
        rect((11, 3, 21, 8), accent)
        poly([(9, 8), (23, 8), (25, 14), (28, 23), (21, 28), (10, 27), (4, 21), (7, 13)], main)
        line([(8, 12), (24, 12)], dark, 2)
        line([(11, 17), (14, 15), (20, 17)], pale)
        line([(9, 13), (5, 18)], accent, 2)
    elif shape == "exp_flame":
        poly([(15, 29), (7, 26), (4, 18), (10, 10), (11, 3), (17, 9), (23, 4), (25, 13), (29, 20), (23, 28)], main)
        poly([(15, 25), (10, 22), (12, 16), (17, 11), (19, 17), (23, 21), (20, 26)], accent, None)
        line([(18, 8), (21, 6)], pale)
    elif shape == "exp_tool":
        line([(8, 25), (22, 9)], main, 5)
        poly([(18, 4), (28, 3), (27, 12), (22, 15), (17, 10)], accent)
        rect((4, 21, 11, 28), dark)
        line([(20, 7), (25, 6)], pale, 2)
        line([(9, 22), (13, 25)], accent)
    elif shape == "exp_seal":
        poly([(10, 4), (21, 3), (24, 13), (19, 18), (10, 16), (6, 10)], main)
        rect((5, 16, 27, 28), main)
        rect((9, 19, 23, 25), accent)
        line([(12, 20), (16, 24), (21, 20)], dark, 2)
        line([(11, 7), (18, 6)], pale, 2)
    else:
        raise ValueError(f"Unknown spoil shape: {shape}")



def main():
    shop = json.loads((ROOT / "data/bag_shop.json").read_text(encoding="utf-8"))
    items = [row for row in shop["items"] if row.get("category") == "spoils"]
    assert len(items) == 180, f"Expected 180 spoils, found {len(items)}"
    assert len({row["id"] for row in items}) == 180
    assert len({row["art"]["shape"] for row in items}) == 180
    rows = math.ceil(len(items) / COLUMNS)
    atlas = Image.new("RGBA", (COLUMNS * TILE, rows * TILE), (0, 0, 0, 0))
    cells = {}
    fingerprints = set()
    for index, item in enumerate(items):
        art = item["art"]
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        draw = ImageDraw.Draw(tile)
        draw_shape(draw, art.get("base", art["shape"]), color(art["main"]), color(art["accent"]))
        refined = refine_icon(tile, item)
        if "base" in art:
            assert refined, f"Missing bespoke refinement: {item['id']}"
        assert tile.getbbox(), item["id"]
        fingerprint = tile.tobytes()
        assert fingerprint not in fingerprints, f"Duplicate rendered icon: {item['id']}"
        fingerprints.add(fingerprint)
        column, row = index % COLUMNS, index // COLUMNS
        atlas.paste(tile, (column * TILE, row * TILE))
        cells[item["id"]] = [column, row]
    OUT.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT / "spoils_atlas.png", optimize=True)
    pack = {"atlas": "spoils_atlas.png", "tile": TILE, "cells": cells}
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    enlarged = atlas.resize((COLUMNS * 40, rows * 40), Image.Resampling.NEAREST)
    preview_dir = ROOT / ".local/artifacts"
    preview_dir.mkdir(parents=True, exist_ok=True)
    for name, background in (("spoils-atlas.png", "#e8dcc2"), ("spoils-atlas-dark.png", "#2d302d")):
        preview = Image.new("RGBA", enlarged.size, background)
        preview.alpha_composite(enlarged)
        preview.convert("RGB").save(preview_dir / name, optimize=True)
    print(f"Generated {len(items)} refined, distinct spoil icons: {COLUMNS} × {rows}, {TILE}px source tiles")


if __name__ == "__main__":
    main()
