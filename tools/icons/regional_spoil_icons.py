#!/usr/bin/env python3
"""Bespoke 32 px drawings for the regional expedition spoils."""
from PIL import ImageDraw

INK = "#302820"
PAPER = "#f4e8c9"


def _rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def _mix(a, b, amount):
    ca, cb = _rgb(a), _rgb(b)
    return "#" + "".join(f"{round(x + (y - x) * amount):02x}" for x, y in zip(ca, cb))


def _palette(art):
    main = "#" + art["main"].lstrip("#")
    accent = "#" + art["accent"].lstrip("#")
    return {
        "main": main,
        "accent": accent,
        "dark": _mix(main, INK, 0.48),
        "deep": _mix(main, INK, 0.70),
        "light": _mix(main, PAPER, 0.50),
        "accent_dark": _mix(accent, INK, 0.42),
        "accent_light": _mix(accent, PAPER, 0.46),
        "paper": PAPER,
        "ink": INK,
    }


def line(d, points, fill, width=1):
    d.line(points, fill=fill, width=width)


def poly(d, points, fill, outline=INK, width=1):
    d.polygon(points, fill=fill)
    if outline:
        d.line(points + [points[0]], fill=outline, width=width)


def rect(d, box, fill, outline=None, width=1):
    d.rectangle(box, fill=fill, outline=outline, width=width)


def ellipse(d, box, fill, outline=None, width=1):
    d.ellipse(box, fill=fill, outline=outline, width=width)


def star(d, x, y, fill):
    poly(d, [(x, y - 4), (x + 1, y - 1), (x + 4, y), (x + 1, y + 1),
        (x, y + 4), (x - 1, y + 1), (x - 4, y), (x - 1, y - 1)], fill, None)


def snow(d, x, y, fill):
    line(d, [(x - 2, y), (x + 2, y)], fill)
    line(d, [(x, y - 2), (x, y + 2)], fill)
    d.point((x - 1, y - 1), fill=fill)
    d.point((x + 1, y + 1), fill=fill)


def draw_regional_icon(tile, item):
    """Draw a complete regional silhouette; return True for registered items."""
    key = item["art"]["shape"]
    if not key.startswith("regional_"):
        return False
    p = _palette(item["art"])
    tile.paste((0, 0, 0, 0), (0, 0, 32, 32))
    d = ImageDraw.Draw(tile)

    if key == "regional_wind_pressed_fern":
        poly(d, [(5, 5), (24, 3), (28, 25), (8, 28)], p["paper"], p["accent_dark"])
        line(d, [(8, 7), (23, 5)], p["accent_light"])
        line(d, [(14, 26), (16, 7)], p["dark"], 2)
        for x, y, side in ((15, 21, -1), (16, 18, 1), (15, 15, -1), (16, 12, 1), (16, 9, -1)):
            end = (x + side * 8, y - 5)
            poly(d, [(x, y + 1), end, (x + side * 5, y - 1)], p["main"], p["dark"])
            line(d, [(x, y), end], p["light"])
        poly(d, [(16, 9), (18, 4), (20, 8)], p["accent"], p["dark"])
        for x, y in ((10, 24), (23, 20), (22, 9)):
            d.point((x, y), fill=p["accent_dark"])
    elif key == "regional_wind_resin":
        for points in (
            [(4, 17), (10, 13), (17, 16), (16, 25), (8, 27), (4, 23)],
            [(13, 8), (20, 5), (26, 9), (24, 18), (17, 20), (12, 15)],
            [(17, 19), (24, 16), (29, 20), (26, 27), (19, 28)],
        ):
            poly(d, points, p["main"], p["dark"])
            line(d, [points[1], points[2], points[3]], p["accent_light"], 2)
        line(d, [(15, 12), (19, 9), (22, 10)], p["paper"])
        poly(d, [(7, 6), (13, 4), (16, 8), (11, 12), (6, 10)], p["accent_dark"], INK)
        d.arc((8, 5, 14, 10), 20, 330, fill=p["accent"], width=1)
    elif key == "regional_wind_bird_dial":
        ellipse(d, (4, 20, 27, 29), p["dark"], INK)
        ellipse(d, (7, 20, 24, 26), p["main"], p["accent"])
        line(d, [(15, 21), (15, 9)], p["dark"], 3)
        poly(d, [(5, 8), (13, 5), (18, 7), (23, 3), (22, 8), (27, 10),
            (20, 12), (16, 16), (13, 11), (7, 12)], p["main"], INK)
        poly(d, [(13, 6), (18, 7), (16, 11), (11, 10)], p["accent_light"], None)
        poly(d, [(23, 3), (27, 4), (23, 6)], p["accent"], INK)
        line(d, [(15, 21), (20, 23), (15, 25), (11, 23), (15, 21)], p["accent_light"])
    elif key == "regional_amber_husk":
        line(d, [(10, 27), (21, 5)], p["dark"], 2)
        for x, y, flip in ((13, 22, -1), (15, 18, 1), (16, 15, -1), (18, 12, 1), (20, 9, -1)):
            sx = -1 if flip < 0 else 1
            poly(d, [(x, y + 2), (x + sx * 7, y - 4), (x + sx * 6, y + 2), (x, y + 5)],
                p["main"], p["accent_dark"])
            line(d, [(x, y + 2), (x + sx * 5, y - 2)], p["accent_light"])
        line(d, [(7, 25), (16, 27)], p["accent"], 3)
        line(d, [(9, 24), (7, 29)], p["accent_dark"])
    elif key == "regional_amber_bee_wax":
        for x, y, r in ((11, 10, 6), (20, 11, 6), (14, 20, 7), (24, 21, 5)):
            points = [(x - r, y - 3), (x, y - 6), (x + r, y - 3), (x + r, y + 3),
                (x, y + 6), (x - r, y + 3)]
            poly(d, points, p["main"], p["accent_dark"])
            line(d, [points[0], points[1], points[2]], p["accent_light"])
        line(d, [(5, 16), (25, 24)], p["dark"], 2)
        line(d, [(6, 14), (27, 22)], p["accent_light"])
        ellipse(d, (20, 21, 25, 26), None, p["dark"])
    elif key == "regional_amber_sun_disc":
        for x, y in ((15, 2), (15, 28), (2, 15), (28, 15), (6, 6), (24, 24), (24, 6), (6, 24)):
            line(d, [(15, 15), (x, y)], p["accent_dark"], 2)
        ellipse(d, (4, 4, 27, 27), p["main"], INK, 2)
        ellipse(d, (7, 7, 24, 24), p["accent"], p["dark"])
        for angle_box in ((10, 10, 21, 21), (12, 12, 19, 19)):
            ellipse(d, angle_box, None, p["accent_light"])
        poly(d, [(15, 19), (11, 14), (14, 10), (17, 11), (19, 15)], p["main"], p["dark"])
        line(d, [(14, 17), (16, 12)], p["paper"])
    elif key == "regional_ruin_letter_tile":
        poly(d, [(5, 6), (23, 3), (28, 10), (25, 26), (9, 28), (3, 20)], p["main"], INK)
        poly(d, [(7, 8), (21, 6), (24, 11), (22, 23), (10, 25), (6, 19)], p["light"], None)
        line(d, [(11, 9), (10, 21), (19, 20)], p["dark"], 3)
        line(d, [(10, 14), (18, 12), (17, 7)], p["dark"], 3)
        line(d, [(16, 16), (21, 14)], p["accent_dark"], 2)
        line(d, [(23, 5), (20, 10), (25, 14)], p["accent"])
    elif key == "regional_ruin_survey_wax":
        poly(d, [(4, 11), (9, 4), (21, 3), (28, 10), (27, 22), (20, 28), (8, 26), (3, 19)],
            p["main"], INK)
        ellipse(d, (7, 6, 25, 24), p["accent_dark"], p["accent_light"], 2)
        for x in (11, 16, 21):
            line(d, [(x, 9), (x - 1, 21)], p["light"])
        for y in (11, 16, 20):
            line(d, [(9, y), (23, y - 1)], p["light"])
        poly(d, [(14, 12), (18, 10), (21, 14), (18, 19), (13, 17)], None, p["paper"])
        for x, y in ((6, 15), (23, 24), (18, 26)):
            d.point((x, y), fill=p["accent_light"])
    elif key == "regional_ruin_astrolabe":
        ellipse(d, (3, 3, 28, 28), None, p["dark"], 3)
        d.arc((7, 2, 24, 29), 0, 360, fill=p["accent"], width=2)
        d.arc((1, 8, 30, 22), 0, 360, fill=p["main"], width=2)
        line(d, [(6, 25), (25, 6)], p["accent_light"], 2)
        line(d, [(8, 6), (24, 25)], p["main"], 2)
        ellipse(d, (10, 10, 21, 21), p["accent_dark"], INK)
        ellipse(d, (12, 12, 19, 19), p["accent"], None)
        star(d, 15, 15, p["paper"])
        for x, y in ((15, 3), (27, 15), (15, 27), (3, 15)):
            rect(d, (x - 1, y - 1, x + 1, y + 1), p["light"], INK)
    elif key == "regional_reed_fiber":
        for offset in range(0, 12, 2):
            line(d, [(7 + offset, 27), (11 + offset, 4)], p["dark"], 2)
            line(d, [(8 + offset, 26), (12 + offset, 5)], p["light"])
        poly(d, [(5, 13), (25, 10), (26, 15), (6, 18)], p["main"], p["dark"])
        line(d, [(7, 14), (24, 12)], p["accent_light"])
        line(d, [(20, 15), (26, 24), (23, 28)], p["accent"], 2)
        line(d, [(11, 16), (6, 24)], p["accent"], 2)
    elif key == "regional_reed_fish_glue":
        ellipse(d, (3, 15, 28, 28), p["dark"], INK)
        ellipse(d, (4, 12, 27, 23), p["main"], INK)
        ellipse(d, (7, 13, 24, 20), p["deep"], p["accent"])
        poly(d, [(8, 8), (20, 4), (26, 9), (14, 14)], p["accent_light"], p["accent_dark"])
        poly(d, [(7, 12), (18, 8), (24, 13), (13, 17)], p["accent"], p["accent_dark"])
        line(d, [(10, 11), (18, 9)], p["paper"], 2)
        d.arc((9, 13, 23, 19), 10, 170, fill=p["light"], width=1)
    elif key == "regional_reed_tide_token":
        line(d, [(15, 2), (16, 8)], p["accent_dark"], 2)
        ellipse(d, (12, 3, 19, 10), None, p["dark"], 2)
        poly(d, [(8, 8), (23, 6), (26, 23), (18, 28), (6, 24)], p["main"], INK)
        ellipse(d, (13, 8, 18, 13), p["deep"], None)
        for y in (15, 19, 23):
            line(d, [(9, y), (12, y - 2), (16, y), (20, y - 2), (23, y)], p["accent_light"], 2)
        poly(d, [(22, 21), (28, 18), (29, 24), (25, 28)], p["accent"], p["accent_dark"])
        line(d, [(24, 23), (27, 21)], p["paper"])
    elif key == "regional_fungal_spore_print":
        poly(d, [(5, 4), (26, 5), (28, 25), (22, 28), (6, 26), (3, 11)], p["paper"], p["dark"])
        ellipse(d, (7, 6, 24, 24), None, p["accent_dark"])
        for end in ((15, 7), (20, 9), (23, 14), (22, 19), (18, 22), (13, 23), (9, 20), (8, 14), (10, 10)):
            line(d, [(15, 16), end], p["main"])
            x, y = end
            ellipse(d, (x - 1, y - 1, x + 1, y + 1), p["accent_dark"], None)
        for x, y in ((6, 8), (25, 10), (24, 24), (8, 25), (20, 26)):
            d.point((x, y), fill=p["main"])
    elif key == "regional_fungal_culture_wax":
        ellipse(d, (3, 10, 27, 28), p["dark"], INK)
        rect(d, (4, 8, 26, 21), p["main"], INK)
        ellipse(d, (4, 5, 26, 15), p["light"], INK)
        ellipse(d, (7, 7, 23, 13), p["accent_dark"], None)
        poly(d, [(10, 3), (22, 4), (21, 18), (11, 17)], p["accent"], p["dark"])
        line(d, [(15, 16), (15, 6), (11, 4)], p["paper"])
        line(d, [(15, 10), (20, 7)], p["paper"])
        line(d, [(14, 13), (11, 11), (10, 8)], p["main"])
        for x, y in ((8, 20), (20, 23), (24, 17)):
            d.point((x, y), fill=p["accent_light"])
    elif key == "regional_fungal_moon_spore":
        line(d, [(15, 27), (14, 19)], p["dark"], 3)
        poly(d, [(14, 21), (7, 17), (6, 10), (11, 4), (19, 3), (25, 8), (24, 16), (19, 22)],
            p["main"], INK)
        poly(d, [(14, 18), (10, 15), (10, 10), (13, 7), (18, 6), (21, 9), (20, 15), (17, 19)],
            p["accent_dark"], None)
        ellipse(d, (12, 8, 20, 17), p["accent_light"], p["light"])
        star(d, 16, 12, p["paper"])
        line(d, [(9, 9), (12, 6)], p["light"], 2)
        line(d, [(11, 27), (20, 27)], p["accent"], 2)
    elif key == "regional_crystal_cutting_dust":
        poly(d, [(3, 12), (14, 4), (28, 10), (25, 25), (10, 28), (4, 22)], p["deep"], p["dark"])
        for points in (
            [(6, 19), (9, 11), (13, 16), (11, 23)],
            [(13, 10), (17, 5), (20, 12), (16, 15)],
            [(18, 21), (22, 12), (26, 17), (24, 24)],
            [(11, 25), (14, 19), (18, 24), (16, 27)],
        ):
            poly(d, points, p["main"], p["accent_dark"])
            line(d, [points[0], points[1], points[2]], p["accent_light"])
        star(d, 23, 8, p["paper"])
        d.point((7, 8), fill=p["accent"])
    elif key == "regional_crystal_resonance_wire":
        poly(d, [(7, 5), (22, 4), (25, 9), (9, 11)], p["dark"], INK)
        poly(d, [(7, 23), (24, 21), (26, 26), (8, 28)], p["dark"], INK)
        poly(d, [(10, 9), (22, 8), (22, 23), (10, 24)], p["main"], INK)
        for y in (11, 14, 17, 20):
            line(d, [(11, y), (21, y - 1)], p["accent_light"], 2)
            line(d, [(12, y + 1), (21, y)], p["accent"])
        line(d, [(22, 13), (28, 10), (29, 15)], p["accent"], 2)
        poly(d, [(24, 15), (29, 13), (30, 19), (25, 21)], p["accent_dark"], INK)
        line(d, [(25, 16), (28, 15)], p["paper"])
    elif key == "regional_crystal_star_prism":
        poly(d, [(15, 2), (25, 7), (29, 17), (23, 27), (12, 29), (3, 20), (5, 8)], p["dark"], INK)
        poly(d, [(15, 5), (22, 8), (25, 16), (20, 23), (13, 25), (7, 19), (8, 10)], p["main"], None)
        poly(d, [(15, 5), (16, 16), (8, 10)], p["accent_light"], p["accent_dark"])
        poly(d, [(16, 16), (25, 16), (20, 23), (13, 25)], p["accent_dark"], None)
        line(d, [(8, 10), (7, 19), (16, 16), (22, 8)], p["light"])
        star(d, 16, 15, p["paper"])
        for x, y in ((6, 7), (26, 8), (24, 25)):
            d.point((x, y), fill=p["accent_light"])
    elif key == "regional_frost_pine_needle":
        for end in ((5, 7), (9, 4), (14, 3), (19, 4), (24, 7), (27, 12), (7, 14), (23, 16)):
            line(d, [(14, 26), end], p["dark"], 2)
            x, y = end
            line(d, [(14, 24), (x + 1, y + 1)], p["light"])
            snow(d, x, y, p["accent_light"])
        poly(d, [(8, 19), (21, 17), (23, 22), (10, 25)], p["main"], p["dark"])
        line(d, [(10, 20), (20, 19)], p["accent"])
        line(d, [(17, 23), (22, 28)], p["accent_dark"], 2)
    elif key == "regional_frost_warming_salve":
        ellipse(d, (12, 2, 28, 14), p["dark"], INK)
        ellipse(d, (14, 4, 26, 11), p["main"], p["accent"])
        line(d, [(18, 9), (22, 6), (24, 8)], p["accent_light"])
        rect(d, (3, 12, 23, 25), p["main"], INK)
        ellipse(d, (3, 19, 23, 28), p["dark"], INK)
        ellipse(d, (3, 8, 23, 19), p["light"], INK)
        ellipse(d, (6, 10, 20, 16), p["paper"], p["accent_dark"])
        line(d, [(8, 12), (13, 11), (17, 13)], p["accent"])
        poly(d, [(11, 21), (15, 18), (18, 22), (14, 25)], p["accent"], None)
    elif key == "regional_frost_ice_compass":
        ellipse(d, (3, 3, 28, 28), p["dark"], INK, 2)
        ellipse(d, (6, 6, 25, 25), p["main"], p["accent"])
        for x, y in ((15, 5), (26, 15), (15, 26), (5, 15)):
            snow(d, x, y, p["accent_light"])
        poly(d, [(19, 7), (17, 16), (11, 24), (13, 14)], p["accent_light"], INK)
        poly(d, [(19, 7), (17, 16), (15, 15)], p["paper"], None)
        ellipse(d, (13, 13, 18, 18), p["dark"], INK)
        line(d, [(9, 10), (12, 8)], p["light"], 2)
    elif key == "regional_snow_iron_filing":
        d.arc((3, 3, 28, 27), 15, 345, fill=p["main"], width=2)
        d.arc((7, 7, 24, 24), 20, 340, fill=p["accent"], width=1)
        d.arc((10, 10, 21, 21), 25, 335, fill=p["light"], width=1)
        for x, y in ((5, 12), (8, 7), (14, 4), (22, 7), (26, 13), (25, 21), (19, 26), (10, 25), (5, 20)):
            rect(d, (x - 1, y - 1, x + 1, y + 1), p["main"], None)
        poly(d, [(8, 20), (8, 12), (13, 12), (13, 17), (19, 17), (19, 11), (24, 11), (24, 21),
            (19, 25), (13, 25)], p["dark"], INK)
        rect(d, (8, 11, 13, 15), p["accent_light"], INK)
        rect(d, (19, 10, 24, 14), p["accent_light"], INK)
        line(d, [(12, 22), (20, 22)], p["accent"])
    elif key == "regional_snow_climbing_clasp":
        poly(d, [(9, 3), (17, 5), (20, 12), (17, 23), (11, 28), (5, 25), (3, 17), (5, 8)],
            p["main"], INK)
        poly(d, [(10, 7), (15, 8), (16, 13), (14, 21), (10, 24), (7, 22), (7, 16), (8, 10)], p["deep"], None)
        poly(d, [(17, 6), (23, 4), (28, 10), (27, 18), (22, 24), (17, 22)], p["dark"], INK)
        poly(d, [(21, 8), (24, 10), (24, 16), (21, 20), (19, 19), (21, 14)], p["deep"], None)
        line(d, [(5, 15), (10, 17), (9, 23)], p["accent"], 3)
        line(d, [(17, 10), (22, 12)], p["accent_light"], 2)
        rect(d, (16, 17, 21, 21), p["accent"], INK)
    elif key == "regional_snow_summit_badge":
        poly(d, [(15, 2), (26, 7), (29, 17), (23, 27), (13, 29), (4, 22), (3, 11), (8, 5)],
            p["dark"], INK)
        poly(d, [(15, 5), (23, 9), (25, 17), (20, 24), (13, 25), (7, 20), (6, 12), (10, 8)],
            p["main"], p["accent"])
        poly(d, [(7, 21), (13, 10), (17, 15), (20, 11), (25, 22)], p["accent_dark"], INK)
        poly(d, [(10, 16), (13, 10), (16, 14), (14, 14), (13, 17)], p["paper"], None)
        poly(d, [(17, 15), (20, 11), (23, 17), (20, 15), (19, 17)], p["accent_light"], None)
        line(d, [(11, 25), (15, 27), (19, 25)], p["paper"])
    elif key == "regional_basalt_cinder":
        poly(d, [(6, 5), (17, 2), (26, 7), (29, 18), (23, 27), (11, 29), (3, 21), (3, 11)],
            p["main"], INK)
        poly(d, [(7, 7), (16, 5), (23, 8), (25, 17), (20, 23), (11, 25), (6, 19)], p["dark"], None)
        for x, y, r in ((10, 10, 2), (18, 8, 2), (22, 14, 3), (13, 16, 3), (9, 21, 2), (18, 22, 2)):
            ellipse(d, (x - r, y - r, x + r, y + r), p["deep"], p["accent_dark"])
            d.point((x - 1, y - 1), fill=p["accent"])
        line(d, [(7, 7), (12, 5)], p["light"], 2)
        line(d, [(24, 19), (21, 23)], p["accent"], 2)
    elif key == "regional_basalt_heat_rivet":
        ellipse(d, (3, 3, 28, 28), p["accent_dark"], INK, 2)
        ellipse(d, (7, 7, 24, 24), p["accent"], p["dark"], 2)
        rect(d, (12, 12, 20, 27), p["dark"], INK)
        poly(d, [(8, 8), (15, 4), (24, 8), (25, 15), (18, 19), (9, 16)], p["main"], INK)
        poly(d, [(11, 9), (16, 7), (21, 9), (21, 13), (16, 15), (11, 13)], p["light"], None)
        line(d, [(13, 8), (20, 14)], p["accent_dark"], 2)
        line(d, [(20, 8), (13, 14)], p["accent_dark"], 2)
        line(d, [(14, 21), (19, 21)], p["accent"])
    elif key == "regional_basalt_lava_seal":
        poly(d, [(11, 3), (21, 3), (24, 12), (20, 17), (11, 16), (7, 10)], p["dark"], INK)
        rect(d, (4, 15, 28, 27), p["main"], INK)
        poly(d, [(7, 18), (25, 18), (24, 24), (8, 25)], p["deep"], None)
        line(d, [(16, 4), (13, 10), (17, 14), (13, 24)], p["accent"], 3)
        line(d, [(6, 19), (13, 19), (17, 14), (25, 20)], p["accent"], 2)
        line(d, [(17, 22), (22, 25)], p["accent_light"], 2)
        line(d, [(12, 5), (17, 4)], p["light"], 2)
        for x, y in ((7, 27), (25, 27)):
            d.point((x, y), fill=p["accent"])
    elif key == "regional_fort_arrowhead":
        poly(d, [(16, 2), (26, 15), (20, 14), (19, 24), (13, 24), (12, 14), (5, 16)], p["main"], INK)
        poly(d, [(16, 5), (20, 12), (16, 11), (12, 13)], p["light"], None)
        line(d, [(16, 5), (16, 21)], p["dark"], 2)
        rect(d, (11, 18, 21, 23), p["accent_dark"], INK)
        for y in (18, 21):
            line(d, [(12, y), (20, y + 1)], p["accent"])
        line(d, [(14, 24), (12, 29)], p["accent_dark"], 2)
        line(d, [(18, 24), (21, 28)], p["accent_dark"], 2)
    elif key == "regional_fort_signal_tab":
        line(d, [(14, 2), (16, 7)], p["accent_dark"], 2)
        ellipse(d, (11, 3, 18, 10), None, p["dark"], 2)
        poly(d, [(8, 7), (24, 6), (25, 26), (8, 28), (6, 24)], p["main"], INK)
        ellipse(d, (13, 7, 18, 12), p["deep"], None)
        for y, end in ((14, 20), (17, 22), (20, 18)):
            line(d, [(10, y), (end, y - 1)], p["dark"], 2)
        rect(d, (17, 20, 23, 26), p["accent"], p["accent_dark"])
        line(d, [(19, 22), (21, 24)], p["paper"])
        line(d, [(10, 9), (12, 8)], p["light"])
    elif key == "regional_fort_standard_fragment":
        line(d, [(7, 3), (10, 28)], p["dark"], 4)
        poly(d, [(4, 2), (10, 2), (11, 6), (5, 7)], p["accent_dark"], INK)
        poly(d, [(9, 6), (25, 4), (28, 10), (24, 13), (28, 17), (23, 22), (25, 26),
            (18, 24), (15, 27), (11, 23)], p["main"], INK)
        poly(d, [(13, 9), (20, 8), (23, 13), (20, 18), (14, 17)], p["accent"], p["accent_dark"])
        poly(d, [(17, 9), (19, 12), (22, 13), (19, 14), (18, 17), (16, 14), (13, 13), (16, 12)],
            p["paper"], None)
        line(d, [(12, 20), (18, 22), (22, 20)], p["light"])
        line(d, [(9, 24), (15, 27)], p["accent"], 2)
    else:
        raise ValueError(f"Unknown regional spoil shape: {key}")
    return True
