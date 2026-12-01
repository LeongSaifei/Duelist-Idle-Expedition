#!/usr/bin/env python3
"""Bespoke 32 px silhouettes and material marks for expedition spoils."""
from PIL import ImageDraw

INK = "#302820"
PAPER = "#f4e8c9"


def _rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def _mix(a, b, amount):
    ca, cb = _rgb(a), _rgb(b)
    return "#" + "".join(f"{round(x + (y - x) * amount):02x}" for x, y in zip(ca, cb))


def palette(art):
    main = "#" + art["main"].lstrip("#")
    accent = "#" + art["accent"].lstrip("#")
    return {
        "main": main,
        "accent": accent,
        "dark": _mix(main, INK, 0.46),
        "deep": _mix(main, INK, 0.68),
        "light": _mix(main, PAPER, 0.52),
        "accent_dark": _mix(accent, INK, 0.42),
        "accent_light": _mix(accent, PAPER, 0.48),
        "paper": PAPER,
        "ink": INK,
    }


def line(draw, points, fill, width=1):
    draw.line(points, fill=fill, width=width)


def poly(draw, points, fill, outline=INK, width=1):
    draw.polygon(points, fill=fill)
    if outline:
        draw.line(points + [points[0]], fill=outline, width=width)


def rect(draw, box, fill, outline=None, width=1):
    draw.rectangle(box, fill=fill, outline=outline, width=width)


def ellipse(draw, box, fill, outline=None, width=1):
    draw.ellipse(box, fill=fill, outline=outline, width=width)


def star(draw, x, y, fill, large=False):
    if large:
        poly(draw, [(x, y - 5), (x + 1, y - 1), (x + 5, y), (x + 1, y + 1), (x, y + 5), (x - 1, y + 1), (x - 5, y), (x - 1, y - 1)], fill, None)
    else:
        line(draw, [(x - 2, y), (x + 2, y)], fill)
        line(draw, [(x, y - 2), (x, y + 2)], fill)
        draw.point((x, y), fill=PAPER)


def snow(draw, x, y, fill):
    line(draw, [(x - 2, y), (x + 2, y)], fill)
    line(draw, [(x, y - 2), (x, y + 2)], fill)
    draw.point((x - 1, y - 1), fill=fill)
    draw.point((x + 1, y + 1), fill=fill)


def stitches(draw, points, fill):
    for x, y in points:
        line(draw, [(x - 1, y - 1), (x + 1, y + 1)], fill)


def rivet(draw, x, y, p):
    line(draw, [(x, y + 1), (x, y + 7)], p["dark"], 3)
    rect(draw, (x - 2, y - 1, x + 2, y + 2), p["main"], INK)
    line(draw, [(x - 1, y), (x + 1, y)], p["light"])


def _custom(tile, key, p):
    """Replace bases whose stock silhouette would contradict the object."""
    if key not in {
        "trace_bone_whistle_chip", "trace_colossus_ridge", "trace_divider_fingerprint",
        "trace_steam_rivets", "trace_king_broken_cogcrown", "trace_captain_rope_knot",
        "trace_kraken_wrist_knot", "trace_behemoth_lash", "trace_gravedigger_coffin_nail",
        "trace_angler_fin_bone", "trace_abomination_suture", "trace_dancer_ankle_bell",
        "relic_crab_tide_pearl", "relic_reaper_spin_blade", "relic_trickster_face_film",
        "treasure_magma_first_flame", "treasure_hydra_united_venom", "treasure_devourer_star_core",
    }:
        return False
    tile.paste((0, 0, 0, 0), (0, 0, 32, 32))
    d = ImageDraw.Draw(tile)

    if key == "trace_bone_whistle_chip":
        poly(d, [(5, 21), (7, 10), (15, 4), (26, 5), (20, 11), (16, 22), (10, 27)], p["main"])
        poly(d, [(8, 18), (11, 10), (19, 6), (23, 7), (17, 12), (14, 21)], p["light"], None)
        ellipse(d, (13, 9, 19, 14), p["deep"], INK)
        rect(d, (15, 10, 20, 12), (0, 0, 0, 0), None)
        line(d, [(8, 20), (11, 24), (15, 23)], p["accent"], 2)
        line(d, [(21, 6), (24, 7)], p["accent"], 2)
    elif key == "trace_colossus_ridge":
        poly(d, [(3, 23), (5, 13), (10, 11), (13, 4), (18, 9), (22, 7), (28, 18), (25, 27), (10, 28)], p["dark"])
        poly(d, [(5, 20), (7, 14), (11, 15), (14, 7), (18, 13), (22, 10), (26, 19), (22, 23), (11, 25)], p["main"], None)
        line(d, [(14, 8), (15, 15), (12, 19), (16, 25)], p["accent"], 2)
        line(d, [(22, 11), (20, 16), (24, 20)], p["accent_light"])
        line(d, [(8, 15), (11, 16)], p["light"], 2)
    elif key == "trace_divider_fingerprint":
        poly(d, [(4, 9), (13, 6), (14, 25), (7, 27), (3, 20)], p["main"])
        poly(d, [(17, 6), (26, 9), (28, 20), (23, 27), (16, 25)], p["main"])
        for x, y in ((7, 11), (10, 9), (20, 9), (23, 11)):
            line(d, [(x, y), (x, y + 5)], p["dark"], 2)
        ellipse(d, (8, 14, 12, 20), None, p["accent_dark"])
        ellipse(d, (19, 14, 23, 20), None, p["accent_dark"])
        line(d, [(14, 7), (15, 24)], p["accent_light"])
    elif key == "trace_steam_rivets":
        rivet(d, 8, 7, p)
        rivet(d, 16, 12, p)
        rivet(d, 23, 18, p)
        line(d, [(5, 18), (10, 21), (16, 23), (23, 26), (27, 24)], p["accent"], 2)
        line(d, [(6, 16), (12, 19), (19, 21), (25, 23)], p["accent_light"])
        ellipse(d, (4, 16, 8, 20), None, p["accent_dark"])
    elif key == "trace_king_broken_cogcrown":
        poly(d, [(4, 21), (5, 12), (9, 16), (11, 7), (14, 14), (17, 5), (19, 14), (24, 10), (23, 18), (28, 16), (26, 25), (8, 27)], p["main"])
        rect(d, (7, 21, 26, 25), p["dark"], None)
        line(d, [(9, 22), (23, 22)], p["accent"], 2)
        line(d, [(12, 11), (13, 15)], p["light"])
        poly(d, [(20, 5), (24, 3), (25, 7)], p["accent"], None)
    elif key == "trace_captain_rope_knot":
        line(d, [(7, 5), (13, 10), (19, 9), (24, 13), (22, 20), (16, 23), (9, 20), (7, 14), (11, 11), (18, 14), (19, 20), (14, 26)], p["dark"], 6)
        line(d, [(7, 5), (13, 10), (19, 9), (24, 13), (22, 20), (16, 23), (9, 20), (7, 14), (11, 11), (18, 14), (19, 20), (14, 26)], p["main"], 3)
        line(d, [(21, 8), (25, 5), (27, 8)], p["accent"], 2)
        line(d, [(23, 10), (28, 11), (26, 15)], p["accent"], 2)
        line(d, [(10, 7), (13, 9)], p["light"])
    elif key == "trace_kraken_wrist_knot":
        d.arc((3, 3, 27, 27), 15, 340, fill=p["dark"], width=7)
        d.arc((3, 3, 27, 27), 15, 340, fill=p["main"], width=4)
        line(d, [(8, 23), (4, 28)], p["main"], 4)
        line(d, [(22, 22), (27, 26), (24, 28)], p["main"], 3)
        for x, y in ((8, 9), (13, 5), (20, 7), (25, 13), (23, 20), (14, 25)):
            ellipse(d, (x - 1, y - 1, x + 1, y + 1), p["accent_light"], p["accent_dark"])
    elif key == "trace_behemoth_lash":
        for offset in (0, 5, 10):
            line(d, [(5 + offset, 25), (7 + offset, 17), (11 + offset, 9), (16 + offset, 4)], p["dark"], 3)
            line(d, [(6 + offset, 23), (8 + offset, 17), (12 + offset, 9), (16 + offset, 4)], p["main"])
            draw_x = 16 + offset
            star(d, draw_x, 4, p["accent"])
        line(d, [(6, 24), (19, 27)], p["accent"], 2)
    elif key == "trace_gravedigger_coffin_nail":
        line(d, [(8, 5), (12, 17), (9, 26)], p["dark"], 4)
        line(d, [(8, 5), (12, 17), (9, 26)], p["main"], 2)
        line(d, [(22, 4), (18, 14), (23, 25)], p["dark"], 4)
        line(d, [(22, 4), (18, 14), (23, 25)], p["main"], 2)
        line(d, [(5, 6), (11, 5)], p["accent"], 2)
        line(d, [(19, 5), (25, 4)], p["accent"], 2)
        poly(d, [(13, 21), (17, 18), (16, 23), (20, 25), (14, 26)], p["accent_light"], None)
    elif key == "trace_angler_fin_bone":
        poly(d, [(8, 25), (4, 11), (10, 4), (18, 4), (26, 10), (27, 18), (18, 23)], p["accent_dark"])
        for end in ((5, 10), (9, 5), (15, 4), (22, 7), (26, 13), (24, 19)):
            line(d, [(10, 24), end], p["main"], 2)
        line(d, [(7, 13), (22, 10)], p["accent_light"])
        line(d, [(8, 18), (24, 15)], p["accent_light"])
        ellipse(d, (7, 22, 12, 27), p["accent"], INK)
    elif key == "trace_abomination_suture":
        line(d, [(5, 22), (10, 16), (15, 20), (20, 13), (26, 17)], p["main"], 2)
        stitches(d, ((8, 15), (12, 18), (17, 16), (22, 12)), p["accent_light"])
        d.arc((2, 3, 15, 17), 80, 285, fill=p["dark"], width=2)
        d.arc((17, 4, 30, 18), 260, 110, fill=p["dark"], width=2)
        line(d, [(4, 7), (8, 4)], p["light"])
        line(d, [(25, 7), (27, 11)], p["light"])
        ellipse(d, (12, 19, 17, 24), None, p["accent"], 2)
    elif key == "trace_dancer_ankle_bell":
        d.arc((3, 2, 28, 21), 190, 350, fill=p["accent"], width=2)
        for x, y in ((9, 14), (21, 17)):
            line(d, [(x, y - 7), (x, y - 3)], p["accent_dark"], 2)
            poly(d, [(x - 5, y + 4), (x - 4, y - 2), (x, y - 5), (x + 4, y - 2), (x + 5, y + 4)], p["main"])
            rect(d, (x - 6, y + 3, x + 6, y + 5), p["accent"], INK)
            ellipse(d, (x - 1, y + 5, x + 1, y + 7), p["dark"], None)
            line(d, [(x - 3, y - 1), (x - 1, y - 3)], p["light"])
    elif key == "relic_crab_tide_pearl":
        ellipse(d, (5, 3, 27, 27), p["main"], INK, 2)
        ellipse(d, (8, 6, 24, 24), p["light"], None)
        d.arc((8, 8, 24, 21), 15, 170, fill=p["accent"], width=2)
        d.arc((9, 12, 23, 24), 190, 345, fill=p["accent_dark"], width=2)
        line(d, [(10, 8), (14, 6)], PAPER, 2)
        draw = d
        draw.point((21, 19), fill=p["accent"])
    elif key == "relic_reaper_spin_blade":
        for points in (
            [(14, 14), (9, 4), (15, 2), (18, 11)],
            [(17, 14), (27, 9), (29, 15), (20, 18)],
            [(17, 18), (22, 28), (15, 29), (13, 20)],
            [(13, 17), (3, 22), (2, 15), (11, 13)],
        ):
            poly(d, points, p["main"])
            line(d, [points[1], points[2]], p["light"])
        ellipse(d, (11, 11, 20, 20), p["accent"], INK, 2)
        ellipse(d, (14, 14, 17, 17), p["dark"], None)
    elif key == "relic_trickster_face_film":
        poly(d, [(9, 4), (23, 3), (29, 9), (25, 22), (17, 27), (10, 21)], p["accent_dark"])
        line(d, [(18, 9), (25, 11)], p["accent_light"], 2)
        d.arc((14, 10, 26, 21), 5, 150, fill=p["accent_light"], width=2)
        poly(d, [(4, 7), (15, 4), (24, 8), (21, 22), (13, 28), (5, 22)], p["main"])
        line(d, [(7, 12), (12, 10), (14, 13)], p["dark"], 2)
        d.arc((7, 11, 20, 23), 10, 155, fill=p["accent"], width=2)
        line(d, [(7, 8), (11, 6)], p["light"])
    elif key == "treasure_magma_first_flame":
        poly(d, [(14, 2), (24, 5), (29, 15), (24, 27), (11, 29), (3, 19), (6, 7)], p["dark"])
        poly(d, [(14, 5), (22, 7), (25, 15), (21, 24), (12, 26), (7, 18), (9, 9)], p["main"], None)
        poly(d, [(15, 24), (10, 20), (12, 13), (16, 7), (18, 14), (22, 18), (20, 24)], "#e69a45", INK)
        poly(d, [(15, 22), (13, 18), (16, 13), (18, 19), (18, 23)], "#f7d77d", None)
        line(d, [(8, 10), (11, 8)], p["light"])
    elif key == "treasure_hydra_united_venom":
        ellipse(d, (4, 3, 28, 28), p["dark"], INK, 2)
        ellipse(d, (7, 6, 25, 25), p["main"], None)
        colors = ("#b8c978", "#d6b85f", "#a982bd", "#79b7a4", "#ce7654", "#91a9cf", "#c98e9b", "#d3d0a2", "#78915c")
        positions = ((11, 10), (16, 8), (21, 10), (10, 15), (16, 14), (22, 15), (12, 20), (17, 21), (21, 20))
        for (x, y), color_value in zip(positions, colors):
            ellipse(d, (x - 2, y - 2, x + 2, y + 2), None, color_value)
        line(d, [(9, 8), (12, 6)], p["light"], 2)
    elif key == "treasure_devourer_star_core":
        poly(d, [(13, 3), (23, 5), (28, 12), (25, 17), (28, 20), (22, 27), (10, 28), (3, 19), (5, 8)], p["dark"])
        poly(d, [(13, 6), (21, 7), (24, 12), (20, 15), (24, 20), (19, 24), (11, 24), (7, 18), (8, 10)], p["main"], None)
        star(d, 15, 15, p["accent_light"], True)
        line(d, [(7, 10), (10, 7)], p["light"], 2)
        poly(d, [(24, 9), (29, 11), (25, 14)], (0, 0, 0, 0), None)
    return True


def _details(d, key, p):
    """Draw semantic marks inside the silhouette; never use corner serial glyphs."""
    if key == "trace_mire_mudprint":
        for x, y in ((11, 9), (16, 7), (21, 10)):
            ellipse(d, (x - 2, y - 1, x + 1, y + 3), p["dark"], None)
        poly(d, [(11, 15), (17, 12), (21, 17), (18, 23), (12, 22)], p["dark"], None)
        for x, y in ((7, 20), (23, 20), (9, 24)):
            d.point((x, y), fill=p["paper"])
    elif key == "relic_mire_mist_lantern":
        d.arc((18, 13, 25, 20), 30, 300, fill=p["accent_light"], width=1)
        line(d, [(20, 17), (23, 15)], p["paper"])
        line(d, [(7, 5), (10, 5)], p["light"])
    elif key == "relic_bone_silent_call":
        ellipse(d, (12, 10, 19, 16), None, p["dark"])
        line(d, [(12, 20), (20, 20)], p["accent_dark"], 2)
        line(d, [(13, 18), (14, 20), (16, 18), (18, 20), (19, 18)], p["accent"])
        line(d, [(11, 24), (20, 23)], p["dark"])
    elif key == "trace_void_star_grit":
        d.rectangle((0, 0, 31, 31), fill=(0, 0, 0, 0))
        for points in (
            [(4, 22), (7, 14), (12, 16), (11, 25), (7, 27)],
            [(19, 19), (23, 12), (28, 16), (25, 25), (20, 24)],
            [(12, 9), (16, 3), (21, 7), (18, 14), (13, 14)],
        ):
            poly(d, points, p["main"], p["dark"])
            line(d, [points[1], points[2]], p["light"])
        star(d, 16, 18, p["accent_light"], True)
        d.point((26, 7), fill=p["paper"])
    elif key == "relic_void_prism_ink":
        rect(d, (9, 16, 23, 18), p["accent_dark"], None)
        rect(d, (9, 19, 23, 21), p["main"], None)
        rect(d, (10, 22, 22, 24), p["deep"], None)
        poly(d, [(14, 3), (18, 1), (21, 4), (17, 7)], p["accent_light"], INK)
        line(d, [(11, 11), (11, 15)], p["light"])
    elif key == "relic_colossus_echo_core":
        d.rectangle((0, 0, 31, 31), fill=(0, 0, 0, 0))
        poly(d, [(14, 3), (23, 5), (28, 13), (25, 23), (17, 28), (7, 25), (3, 16), (7, 7)], p["main"], INK)
        poly(d, [(14, 6), (21, 7), (24, 13), (21, 21), (16, 24), (9, 22), (7, 16), (10, 9)], p["light"], None)
        d.arc((4, 7, 27, 23), 185, 355, fill=p["accent_dark"], width=3)
        d.arc((5, 9, 26, 26), 15, 170, fill=p["accent"], width=2)
        ellipse(d, (11, 10, 21, 20), p["dark"], INK)
        ellipse(d, (14, 12, 19, 18), (0, 0, 0, 0), p["accent_dark"])
        line(d, [(8, 9), (11, 6)], p["paper"], 2)
    elif key == "treasure_fungal_ancestor":
        poly(d, [(10, 17), (12, 13), (16, 11), (21, 14), (23, 17)], p["accent_light"], p["accent_dark"])
        rect(d, (15, 17, 18, 24), p["paper"], p["accent_dark"])
        for x, y in ((11, 21), (22, 20), (12, 10)):
            d.point((x, y), fill=p["accent_light"])
        line(d, [(11, 9), (14, 8)], p["light"])
    elif key == "relic_divider_sprout":
        line(d, [(15, 25), (15, 12)], p["dark"], 2)
        poly(d, [(15, 15), (9, 10), (8, 6), (14, 8)], p["accent_light"], p["dark"])
        poly(d, [(16, 13), (20, 7), (26, 5), (24, 12)], p["accent"], p["dark"])
        line(d, [(9, 21), (13, 24)], p["light"])
    elif key == "trace_bomber_saltpeter_cloth":
        for x, y in ((9, 13), (13, 11), (18, 15), (21, 12), (11, 20), (17, 23), (22, 19)):
            d.point((x, y), fill=p["paper"])
        poly(d, [(22, 22), (25, 19), (24, 25), (18, 27)], p["deep"], None)
        line(d, [(6, 11), (11, 13)], p["light"])
    elif key == "relic_bomber_unlit_tinder":
        poly(d, [(15, 24), (11, 20), (13, 14), (17, 11), (20, 18), (20, 24)], p["dark"], None)
        d.arc((7, 5, 26, 28), 95, 265, fill=p["accent_light"], width=2)
        line(d, [(12, 10), (14, 7)], p["light"])
    elif key == "trace_shaman_remedy_froth":
        for x, y, r in ((11, 17, 2), (16, 15, 2), (21, 17, 2), (14, 20, 1), (20, 21, 1)):
            ellipse(d, (x - r, y - r, x + r, y + r), p["accent_light"], p["accent_dark"])
        line(d, [(10, 9), (22, 9)], p["accent"], 2)
        line(d, [(12, 7), (20, 11)], p["accent_dark"])
    elif key == "relic_shaman_hundred_knot":
        line(d, [(15, 4), (15, 27)], p["accent_dark"], 2)
        for y in (8, 12, 16, 21, 25):
            ellipse(d, (12, y - 1, 17, y + 2), None, p["accent"], 1)
        rect(d, (18, 17, 22, 21), p["accent"], None)
        line(d, [(19, 18), (21, 20)], p["paper"])
    elif key == "relic_steam_heart_valve":
        ellipse(d, (7, 7, 24, 24), None, p["accent_light"], 1)
        ellipse(d, (12, 12, 19, 19), p["paper"], p["accent_dark"])
        rect(d, (14, 13, 17, 17), p["main"], None)
        for x, y in ((8, 8), (22, 8), (8, 22), (22, 22)):
            d.point((x, y), fill=p["paper"])
    elif key == "trace_sawdust_pouch":
        for x, y in ((11, 16), (16, 14), (20, 18), (14, 22)):
            d.arc((x - 2, y - 2, x + 3, y + 2), 180, 500, fill=p["accent_light"], width=1)
        line(d, [(10, 11), (13, 14), (16, 11), (20, 14)], p["accent"], 1)
        line(d, [(9, 24), (14, 25)], p["light"])
    elif key == "relic_saw_eccentric_axle":
        line(d, [(6, 24), (25, 7)], p["accent_light"], 3)
        ellipse(d, (12, 10, 20, 18), p["dark"], INK)
        ellipse(d, (16, 11, 19, 14), p["accent"], None)
        rect(d, (23, 5, 26, 9), p["accent"], INK)
    elif key == "trace_sniper_calibration":
        for y, length in ((11, 7), (14, 4), (17, 8), (20, 5), (23, 7)):
            line(d, [(10, y), (10 + length, y - 1)], p["dark"])
        line(d, [(20, 10), (20, 22)], p["accent"], 1)
        ellipse(d, (13, 8, 18, 12), None, p["accent_dark"])
    elif key == "relic_sniper_silent_sight":
        line(d, [(15, 7), (15, 24)], p["accent_light"], 2)
        line(d, [(7, 15), (24, 15)], p["accent_light"], 2)
        ellipse(d, (12, 12, 18, 18), None, p["dark"])
        rect(d, (14, 14, 16, 16), p["deep"], None)
    elif key == "trace_tesla_copper_whisker":
        d.rectangle((0, 0, 31, 31), fill=(0, 0, 0, 0))
        for offset in (0, 4, 8):
            d.arc((2 + offset, 5, 18 + offset, 27), 65, 290, fill=p["dark"], width=3)
            d.arc((2 + offset, 5, 18 + offset, 27), 65, 290, fill="#b77b4d", width=1)
        poly(d, [(17, 12), (24, 8), (28, 15), (22, 21), (16, 18)], p["accent_light"], p["accent_dark"])
        line(d, [(19, 13), (23, 10)], p["paper"], 2)
        line(d, [(6, 24), (11, 27), (17, 25)], "#d9aa6d", 2)
    elif key == "relic_tesla_charge_bottle":
        poly(d, [(17, 10), (12, 18), (16, 18), (13, 25), (22, 15), (18, 15), (21, 10)], p["accent_light"], p["accent_dark"])
        rect(d, (11, 3, 21, 7), p["accent_dark"], INK)
        line(d, [(12, 4), (20, 4)], p["accent"])
        star(d, 23, 11, p["paper"])
    elif key == "relic_king_stop_edict":
        rect(d, (12, 13, 21, 21), p["accent"], p["accent_dark"])
        line(d, [(14, 15), (14, 19)], p["paper"], 2)
        line(d, [(18, 15), (18, 19)], p["paper"], 2)
        ellipse(d, (21, 21, 27, 27), None, p["dark"], 2)
        line(d, [(11, 9), (20, 8)], p["dark"])
    elif key == "relic_captain_tide_compass":
        ellipse(d, (7, 7, 24, 24), None, p["accent_dark"], 1)
        poly(d, [(18, 8), (17, 16), (11, 22), (13, 14)], p["accent_light"], p["dark"])
        line(d, [(9, 20), (12, 18), (15, 20), (18, 18), (22, 20)], p["accent"])
        d.point((15, 6), fill=p["paper"])
    elif key == "trace_hunter_barb":
        for x, y in ((10, 19), (12, 15), (16, 11)):
            line(d, [(x - 2, y), (x + 2, y + 2)], p["accent"], 2)
        poly(d, [(20, 8), (25, 6), (22, 12)], p["accent_light"], None)
        line(d, [(8, 22), (11, 24)], p["light"])
    elif key == "relic_hunter_tide_bone":
        for x, y in ((12, 19), (16, 15), (20, 11)):
            ellipse(d, (x - 2, y - 2, x + 2, y + 2), p["dark"], p["accent_light"])
        line(d, [(9, 23), (12, 25)], p["light"])
    elif key == "trace_siren_foam_pearl":
        ellipse(d, (5, 12, 16, 23), None, p["accent_light"], 1)
        ellipse(d, (14, 5, 25, 17), None, p["paper"], 1)
        line(d, [(8, 14), (10, 13)], p["paper"])
        line(d, [(17, 8), (20, 7)], p["paper"])
        d.point((22, 22), fill=p["accent"])
    elif key == "relic_siren_echo_fork":
        line(d, [(9, 13), (13, 16), (18, 15), (22, 12)], p["accent"], 2)
        ellipse(d, (12, 18, 18, 22), None, p["accent_light"])
        line(d, [(23, 7), (26, 5)], p["paper"])
        line(d, [(24, 10), (28, 9)], p["paper"])
    elif key == "trace_crab_soft_shell":
        for box in ((6, 7, 24, 22), (8, 10, 25, 25), (11, 13, 24, 27)):
            d.arc(box, 190, 350, fill=p["accent_dark"], width=1)
        line(d, [(8, 11), (12, 8)], p["paper"], 2)
        stitches(d, ((8, 20), (12, 23), (18, 24)), p["accent_light"])
    elif key == "trace_mire_bubble":
        ellipse(d, (5, 12, 16, 23), p["main"], p["dark"])
        ellipse(d, (14, 6, 25, 18), p["main"], p["dark"])
        line(d, [(8, 15), (11, 14)], p["light"])
        d.point((19, 10), fill=p["accent_dark"])
        d.point((21, 14), fill=p["accent_dark"])
    elif key == "relic_mire_hidden_nail":
        poly(d, [(5, 23), (9, 15), (17, 14), (21, 20), (17, 27), (8, 28)], p["accent_dark"], p["dark"])
        line(d, [(10, 24), (20, 9), (24, 6)], p["main"], 4)
        poly(d, [(19, 5), (27, 3), (25, 10)], p["accent_light"], INK)
        line(d, [(12, 21), (16, 17)], p["light"])
    elif key == "relic_kraken_glow_ink":
        for x, y in ((12, 18), (18, 14), (21, 21), (14, 24)):
            star(d, x, y, p["accent_light"])
        line(d, [(10, 10), (22, 10)], p["accent"], 2)
        line(d, [(12, 8), (20, 12)], p["accent_dark"])
        line(d, [(10, 12), (10, 16)], p["light"])
    elif key == "trace_tide_foam_conch":
        for x, y, r in ((20, 21, 3), (24, 19, 2), (18, 25, 2), (26, 23, 2)):
            ellipse(d, (x - r, y - r, x + r, y + r), p["paper"], p["accent_dark"])
        line(d, [(8, 10), (11, 8)], p["light"])
    elif key == "relic_tide_calling_bell":
        d.arc((9, 12, 22, 22), 15, 165, fill=p["accent_light"], width=1)
        d.arc((8, 15, 24, 25), 195, 345, fill=p["accent_dark"], width=1)
        poly(d, [(13, 24), (16, 21), (20, 24), (17, 28)], p["paper"], p["accent_dark"])
        line(d, [(11, 11), (14, 9)], p["light"])
    elif key == "trace_barnacle_moss_coat":
        for points in (
            [(5, 13), (12, 9), (16, 14), (10, 18)],
            [(12, 17), (20, 12), (25, 16), (19, 21)],
            [(8, 22), (15, 18), (22, 23), (13, 27)],
        ):
            poly(d, points, p["main"], p["accent_dark"])
            line(d, [points[0], points[2]], p["accent_light"])
        for x, y in ((24, 24), (26, 21), (7, 26)):
            d.point((x, y), fill=p["paper"])
    elif key == "relic_barnacle_heart_shell":
        poly(d, [(15, 24), (8, 18), (7, 11), (12, 8), (16, 12), (20, 8), (25, 12), (23, 19)], p["dark"], p["accent_dark"])
        poly(d, [(15, 21), (10, 17), (10, 12), (13, 12), (16, 15), (20, 11), (22, 13), (20, 18)], p["accent_light"], None)
        line(d, [(8, 9), (11, 7)], p["paper"], 2)
    elif key == "treasure_bog_soup_culture":
        for x, y, r in ((12, 18, 3), (18, 16, 3), (20, 22, 2), (13, 23, 2)):
            ellipse(d, (x - r, y - r, x + r, y + r), p["accent_light"], p["accent_dark"])
        ellipse(d, (14, 3, 19, 7), None, p["accent"])
        line(d, [(17, 5), (20, 8)], p["accent"], 2)
        line(d, [(10, 11), (12, 10)], p["light"])
    elif key == "trace_rift_blade_sheath":
        poly(d, [(10, 21), (12, 11), (22, 5), (18, 14), (14, 22)], p["dark"], None)
        line(d, [(12, 19), (14, 12), (20, 7)], p["accent_light"])
        line(d, [(8, 24), (12, 25)], p["accent"])
        line(d, [(20, 6), (23, 4)], p["paper"])
    elif key == "relic_rift_compound_eye":
        for x, y in ((9, 15), (15, 9), (21, 14), (15, 20), (22, 22)):
            poly(d, [(x, y - 3), (x + 3, y), (x, y + 3), (x - 3, y)], p["main"], p["accent_dark"])
            d.point((x + 1, y - 1), fill=p["accent_light"])
        star(d, 15, 14, p["paper"])
    elif key == "trace_trickster_ticket":
        line(d, [(9, 12), (20, 11)], p["accent_dark"])
        line(d, [(10, 16), (17, 15)], p["dark"])
        for y in (10, 14, 18, 22):
            d.point((23, y), fill=p["paper"])
        rect(d, (11, 20, 14, 23), p["accent"], None)
        line(d, [(18, 20), (21, 19)], p["accent"])
    elif key == "trace_weaver_net_clasp":
        for offset in (0, 3, 6):
            d.arc((5 + offset // 2, 5 + offset, 26 - offset // 2, 26 - offset), 30, 320, fill=p["accent_light"], width=1)
        ellipse(d, (18, 18, 24, 24), None, p["accent"], 2)
        line(d, [(22, 22), (28, 27)], p["accent_light"])
        star(d, 8, 8, p["paper"])
    elif key == "relic_weaver_star_bottle":
        star(d, 16, 18, p["dark"], True)
        line(d, [(10, 10), (14, 14), (21, 9)], p["accent"], 1)
        line(d, [(12, 8), (20, 12)], p["accent_light"])
        line(d, [(10, 12), (10, 16)], p["light"])
    elif key == "relic_behemoth_focus_lens":
        star(d, 15, 15, p["paper"], True)
        for x, y in ((15, 3), (25, 8), (25, 20), (15, 27), (6, 21), (6, 9)):
            d.point((x, y), fill=p["accent_light"])
        line(d, [(10, 10), (13, 7)], p["light"])
    elif key == "trace_reaper_whetcloth":
        for x in (10, 13, 16, 19):
            line(d, [(x, 10), (x - 2, 23)], p["dark"], 1)
            d.point((x + 2, 21), fill=p["accent_light"])
        line(d, [(7, 12), (10, 10)], p["light"])
    elif key == "trace_caller_blade_cloth":
        for points in (((8, 12), (15, 18)), ((13, 9), (20, 17)), ((18, 12), (22, 21)), ((9, 22), (16, 16))):
            line(d, points, p["dark"], 1)
        line(d, [(7, 18), (12, 21), (20, 18)], p["light"])
        d.point((22, 10), fill=p["accent_light"])
    elif key == "relic_caller_blade_bell":
        poly(d, [(14, 9), (18, 9), (17, 25), (15, 28), (13, 24)], p["accent_light"], p["dark"])
        line(d, [(9, 20), (23, 20)], p["accent"], 2)
        line(d, [(15, 3), (21, 6), (24, 4)], p["accent_dark"])
        line(d, [(11, 12), (13, 10)], p["light"])
    elif key == "trace_wraith_cold_ash":
        poly(d, [(8, 12), (16, 8), (24, 13), (20, 25), (12, 26)], p["main"], p["dark"])
        for x, y in ((12, 17), (17, 15), (20, 19), (14, 22), (18, 23)):
            d.point((x, y), fill=p["paper"])
        line(d, [(10, 11), (21, 12)], p["accent_light"], 2)
        snow(d, 22, 10, p["accent"])
    elif key == "relic_wraith_guide_lantern":
        poly(d, [(21, 20), (18, 17), (21, 12), (23, 16), (25, 18)], p["paper"], p["accent"])
        line(d, [(20, 21), (24, 21)], p["accent_light"])
        line(d, [(7, 5), (11, 5)], p["light"])
        star(d, 25, 10, p["paper"])
    elif key == "relic_gravedigger_nameless_soil":
        rect(d, (12, 5, 19, 18), p["paper"], p["dark"])
        line(d, [(13, 7), (18, 7)], p["light"])
        poly(d, [(7, 22), (12, 16), (21, 17), (25, 24), (18, 28), (9, 27)], p["main"], p["dark"])
        line(d, [(10, 23), (15, 21)], p["accent_dark"])
        line(d, [(17, 25), (21, 23)], p["accent_dark"])
    elif key == "trace_larva_acid_grit":
        d.rectangle((0, 0, 31, 31), fill=(0, 0, 0, 0))
        for points in (
            [(4, 22), (7, 13), (12, 11), (14, 20), (10, 27)],
            [(13, 12), (16, 3), (21, 7), (20, 16), (16, 18)],
            [(18, 23), (22, 15), (27, 18), (25, 26), (20, 28)],
        ):
            poly(d, points, p["main"], p["dark"])
            line(d, [points[1], points[2]], p["accent_light"])
        snow(d, 8, 9, p["paper"])
        snow(d, 24, 9, p["paper"])
        d.point((15, 24), fill=p["paper"])
    elif key == "relic_larva_unburst_sac":
        ellipse(d, (8, 10, 24, 27), None, p["accent_light"], 1)
        line(d, [(11, 8), (21, 8)], p["accent_dark"], 2)
        line(d, [(13, 6), (19, 10)], p["accent"], 2)
        rect(d, (10, 19, 22, 24), p["accent"], None)
        for x, y in ((13, 16), (19, 14), (17, 22)):
            d.point((x, y), fill=p["paper"])
    elif key == "relic_angler_snow_oil":
        snow(d, 16, 20, p["paper"])
        snow(d, 20, 15, p["accent_light"])
        line(d, [(10, 13), (22, 13)], p["accent_dark"], 1)
        line(d, [(10, 11), (10, 17)], p["light"], 2)
        rect(d, (12, 3, 20, 6), p["accent_dark"], None)
    elif key == "trace_lich_frozen_hex":
        line(d, [(10, 14), (20, 13)], p["dark"])
        line(d, [(11, 18), (18, 17)], p["dark"])
        snow(d, 9, 9, p["paper"])
        snow(d, 22, 20, p["accent_light"])
        line(d, [(8, 23), (12, 25), (16, 24)], p["paper"])
    elif key == "relic_lich_cold_heart":
        poly(d, [(16, 24), (10, 18), (10, 13), (14, 11), (17, 14), (20, 10), (24, 13), (22, 19)], p["accent_light"], p["accent_dark"])
        line(d, [(12, 14), (14, 13)], p["paper"], 2)
        rect(d, (8, 10, 11, 24), p["dark"], None)
        line(d, [(9, 11), (9, 22)], p["accent"])
    elif key == "relic_abomination_rivet_heart":
        for y in (10, 15, 20):
            line(d, [(7, y), (24, y + 2)], p["accent_dark"], 3)
            line(d, [(8, y - 1), (23, y + 1)], p["accent"], 1)
        ellipse(d, (12, 11, 20, 20), p["main"], INK, 2)
        rect(d, (14, 13, 17, 17), p["light"], None)
        stitches(d, ((9, 12), (20, 18)), p["paper"])
    elif key == "treasure_dread_night_rein":
        ellipse(d, (6, 6, 25, 25), None, p["accent_dark"], 2)
        line(d, [(8, 19), (13, 15), (17, 17), (23, 10)], p["accent_light"], 2)
        star(d, 18, 14, p["paper"])
        rect(d, (19, 4, 24, 8), p["main"], INK)
    elif key == "trace_hellhound_ash_claw":
        line(d, [(8, 20), (13, 22), (16, 19)], p["accent_dark"], 3)
        for x, y in ((10, 13), (15, 10), (18, 16), (13, 20)):
            d.point((x, y), fill=p["accent_light"])
        line(d, [(18, 8), (21, 7)], "#d87843", 2)
        line(d, [(8, 15), (11, 11)], p["light"])
    elif key == "relic_hellhound_ember_saliva":
        ellipse(d, (5, 12, 16, 24), p["main"], p["dark"])
        ellipse(d, (14, 5, 26, 18), p["main"], p["dark"])
        poly(d, [(10, 21), (8, 17), (11, 14), (13, 19)], "#e5944b", None)
        poly(d, [(20, 15), (17, 11), (20, 7), (23, 12)], "#f0b65b", None)
        d.point((8, 14), fill=p["paper"])
    elif key == "trace_imp_charcoal_horn":
        line(d, [(10, 21), (13, 15), (12, 10), (17, 7)], p["deep"], 2)
        line(d, [(16, 22), (18, 16), (23, 11)], p["accent_dark"], 1)
        star(d, 24, 7, "#e58b45")
        line(d, [(9, 17), (11, 13)], p["light"])
    elif key == "relic_imp_fire_bottle":
        poly(d, [(16, 25), (11, 20), (14, 15), (13, 10), (18, 14), (21, 9), (23, 18), (20, 24)], "#d96e3f", p["accent_dark"])
        poly(d, [(17, 23), (15, 19), (18, 15), (20, 20)], "#f4c469", None)
        rect(d, (12, 3, 20, 7), p["deep"], INK)
        line(d, [(10, 11), (10, 16)], p["light"])
    elif key == "relic_dancer_fire_ribbon":
        line(d, [(6, 20), (12, 12), (20, 10), (25, 15), (20, 22), (12, 24), (8, 19)], p["accent_dark"], 5)
        line(d, [(6, 20), (12, 12), (20, 10), (25, 15), (20, 22), (12, 24), (8, 19)], p["main"], 3)
        line(d, [(8, 17), (13, 12), (20, 11)], p["accent_light"])
        poly(d, [(23, 20), (28, 22), (24, 27)], "#dc8148", p["accent_dark"])
    elif key == "trace_automaton_heat_pad":
        for x in (10, 15, 20):
            line(d, [(x, 10), (x - 1, 23)], p["accent_dark"])
        for y in (12, 17, 22):
            line(d, [(8, y), (23, y - 1)], p["accent_dark"])
        for x, y in ((6, 10), (24, 11), (7, 23), (22, 24)):
            rect(d, (x - 1, y - 1, x + 1, y + 1), p["deep"], None)
        line(d, [(9, 9), (14, 8)], p["light"])
    elif key == "relic_automaton_constant_core":
        poly(d, [(16, 25), (12, 21), (14, 12), (16, 6), (18, 13), (20, 21)], "#ed9b48", p["accent_dark"])
        line(d, [(16, 21), (16, 12)], "#f8dc8a", 2)
        poly(d, [(6, 18), (11, 14), (12, 24), (8, 26)], p["dark"], None)
        poly(d, [(21, 13), (26, 17), (24, 26), (20, 23)], p["dark"], None)
        line(d, [(8, 18), (10, 17)], p["light"])
    elif key == "trace_prowler_claw_gear":
        for points in (
            [(5, 8), (2, 3), (8, 6)], [(23, 6), (28, 2), (27, 9)],
            [(27, 22), (30, 27), (23, 25)], [(8, 25), (4, 29), (4, 22)],
        ):
            poly(d, points, p["accent_light"], INK)
        ellipse(d, (12, 12, 19, 19), p["dark"], None)
        line(d, [(9, 9), (12, 7)], p["light"])
    elif key == "relic_prowler_wind_spring":
        line(d, [(5, 22), (10, 17), (15, 18), (20, 11), (25, 12)], p["accent_light"], 2)
        line(d, [(7, 25), (14, 23), (21, 17)], p["accent"], 1)
        poly(d, [(22, 7), (28, 5), (26, 11)], p["main"], INK)
        line(d, [(3, 12), (8, 12)], p["paper"])
        line(d, [(2, 16), (7, 16)], p["paper"])
    elif key == "trace_abyss_barbed_membrane":
        poly(d, [(9, 12), (16, 8), (23, 12), (20, 21), (12, 23)], p["accent_light"], p["accent_dark"])
        for x, y, dx in ((5, 13, -3), (8, 22, -2), (23, 10, 3), (24, 20, 3), (14, 26, 1)):
            poly(d, [(x, y), (x + dx, y - 2), (x + 1, y + 2)], p["main"], INK)
        line(d, [(11, 12), (14, 10)], p["paper"])
    elif key == "relic_abyss_original_fluid":
        poly(d, [(10, 22), (13, 14), (19, 12), (23, 17), (20, 24), (13, 25)], p["accent_dark"], None)
        d.arc((10, 12, 23, 25), 20, 330, fill=p["accent_light"], width=2)
        line(d, [(11, 9), (21, 9)], p["accent"], 2)
        line(d, [(10, 12), (10, 17)], p["light"])
        star(d, 20, 18, p["paper"])
    elif key == "trace_drone_wing_powder":
        for x, y in ((11, 15), (17, 13), (21, 18), (14, 21), (19, 24)):
            poly(d, [(x, y - 2), (x + 2, y - 1), (x + 2, y + 1), (x, y + 2), (x - 2, y + 1), (x - 2, y - 1)], p["accent_light"], p["accent_dark"])
        line(d, [(9, 11), (22, 11)], p["accent"], 2)
        line(d, [(10, 24), (13, 25)], p["paper"])
    elif key == "relic_drone_mirror_heart":
        poly(d, [(15, 6), (22, 10), (22, 19), (15, 24), (8, 20), (8, 11)], None, p["accent_light"], 2)
        poly(d, [(15, 10), (19, 12), (19, 17), (15, 20), (11, 17), (11, 13)], p["paper"], p["accent_dark"])
        line(d, [(5, 10), (1, 14), (5, 17)], p["accent"], 2)
        line(d, [(25, 9), (30, 13), (26, 17)], p["accent"], 2)
    elif key == "trace_brimstone_scorch_stone":
        for x, y in ((11, 9), (15, 7), (19, 8), (22, 11)):
            line(d, [(x, y), (x + 1, y + 5)], p["deep"], 2)
        poly(d, [(10, 15), (17, 12), (22, 17), (19, 23), (12, 22)], p["deep"], None)
        line(d, [(7, 20), (10, 17), (8, 13)], p["accent_dark"], 1)
        line(d, [(23, 20), (26, 23)], p["accent_light"])
    elif key == "relic_brimstone_sealed_flame":
        poly(d, [(15, 25), (10, 21), (12, 15), (16, 10), (18, 16), (22, 20), (20, 25)], p["deep"], p["dark"])
        poly(d, [(16, 22), (14, 18), (17, 14), (19, 20)], p["accent_dark"], None)
        line(d, [(11, 9), (14, 6)], p["accent_light"], 2)
        line(d, [(22, 8), (24, 12)], p["paper"])
    elif key == "treasure_fungal_ancestor":
        pass
    elif key == "treasure_basilisk_unblinking":
        ellipse(d, (11, 8, 21, 23), p["accent_light"], p["dark"], 2)
        ellipse(d, (14, 10, 18, 21), p["deep"], None)
        line(d, [(10, 9), (13, 7)], p["paper"], 2)
        for angle_point in ((5, 15), (26, 15), (15, 3), (15, 28)):
            d.point(angle_point, fill=p["accent_dark"])
    elif key == "treasure_rift_ancient_knuckle":
        for x, y in ((11, 19), (16, 14), (21, 9)):
            poly(d, [(x, y - 3), (x + 3, y), (x, y + 3), (x - 3, y)], p["accent_light"], p["accent_dark"])
        line(d, [(8, 22), (12, 18), (10, 15)], p["dark"], 1)
        line(d, [(18, 19), (22, 15)], p["accent"], 1)
        line(d, [(8, 20), (11, 17)], p["light"], 2)
    elif key == "treasure_banshee_silence_cord":
        poly(d, [(5, 13), (14, 9), (25, 12), (21, 18), (12, 21), (4, 18)], p["accent_light"], p["dark"])
        line(d, [(8, 14), (20, 13)], p["paper"], 2)
        poly(d, [(4, 11), (9, 14), (5, 22), (2, 18)], p["deep"], INK)
        poly(d, [(23, 10), (28, 12), (26, 21), (21, 18)], p["deep"], INK)
        line(d, [(13, 17), (18, 16)], p["accent_dark"])
    elif key == "treasure_pit_abyss_seal":
        rect(d, (9, 18, 23, 25), p["accent_dark"], INK)
        poly(d, [(15, 19), (10, 14), (6, 15), (11, 22)], p["accent_light"], p["dark"])
        poly(d, [(17, 19), (22, 14), (26, 15), (21, 22)], p["accent_light"], p["dark"])
        line(d, [(16, 17), (16, 25)], p["paper"], 2)
        for x, y in ((8, 27), (14, 28), (24, 27)):
            star(d, x, y, "#df8545")
    else:
        return _original_details(d, key, p)
    return True


def _original_details(d, key, p):
    """Small material corrections on the original sixty silhouettes."""
    if key == "spoil_mire_gill":
        poly(d, [(20, 23), (23, 26), (20, 29), (18, 26)], p["accent_light"], p["accent_dark"])
        line(d, [(8, 10), (10, 8)], p["light"])
    elif key == "spoil_void_ink_pearl":
        d.arc((3, 9, 28, 23), 195, 345, fill="#b78b58", width=2)
        line(d, [(8, 10), (12, 7)], p["light"], 2)
    elif key == "souvenir_fungal_hat":
        for x in (9, 14, 20, 24):
            line(d, [(x, 15), (15, 21)], p["accent_dark"])
        poly(d, [(24, 7), (28, 10), (25, 12)], (0, 0, 0, 0), None)
        line(d, [(8, 9), (12, 6)], p["light"])
    elif key == "rumor_mushroom_basket":
        for x, y in ((19, 17), (22, 19), (17, 22)):
            d.point((x, y), fill=p["accent_light"])
        line(d, [(9, 10), (14, 13)], p["paper"])
    elif key == "spoil_divider_core":
        line(d, [(14, 9), (12, 15), (17, 18), (14, 23)], p["accent_light"], 2)
        d.point((22, 12), fill=p["paper"])
    elif key == "spoil_bomber_fuse":
        for x, y in ((9, 9), (7, 14), (9, 20), (15, 24)):
            line(d, [(x - 1, y), (x + 1, y + 1)], p["accent_light"])
        line(d, [(22, 5), (25, 5)], p["light"])
    elif key == "spoil_shaman_hex_root":
        rect(d, (19, 10, 23, 14), p["paper"], p["accent_dark"])
        line(d, [(20, 11), (22, 13)], p["accent"])
        line(d, [(11, 12), (14, 8)], p["light"])
    elif key == "spoil_steam_relief_valve":
        rect(d, (13, 13, 18, 18), p["deep"], p["accent_light"])
        rect(d, (15, 14, 16, 17), (0, 0, 0, 0), None)
        for x, y in ((8, 8), (22, 8), (8, 22), (22, 22)):
            d.point((x, y), fill=p["light"])
    elif key == "souvenir_basilisk_scale":
        line(d, [(15, 9), (15, 17)], p["deep"], 2)
        line(d, [(8, 12), (11, 9)], p["light"], 2)
        line(d, [(9, 24), (23, 24)], p["accent"])
    elif key == "rumor_staring_wager":
        ellipse(d, (7, 15, 11, 20), None, p["accent_dark"])
        for x in (6, 8, 10, 12):
            d.point((x, 14), fill=p["accent"])
        line(d, [(18, 10), (22, 10)], p["light"])
    elif key == "spoil_sawblade_tooth":
        poly(d, [(18, 18), (23, 16), (21, 21), (25, 22), (19, 24)], p["accent_light"], p["accent_dark"])
        line(d, [(8, 10), (11, 8)], p["light"])
    elif key == "spoil_sniper_winding_key":
        line(d, [(21, 5), (27, 11)], p["accent_light"], 2)
        line(d, [(24, 4), (27, 7)], p["accent_light"], 2)
        ellipse(d, (8, 8, 12, 12), None, p["light"])
    elif key == "spoil_tesla_insulator":
        poly(d, [(23, 2), (20, 7), (24, 6), (22, 11), (28, 5), (25, 5), (27, 2)], p["paper"], p["accent_dark"])
        line(d, [(11, 8), (17, 8)], p["light"])
    elif key == "spoil_king_clock_pendulum":
        line(d, [(12, 20), (14, 19), (18, 20)], p["accent_light"], 2)
        line(d, [(15, 6), (15, 16)], p["light"])
        rect(d, (12, 2, 19, 3), p["accent_dark"], None)
    elif key == "souvenir_rift_fist_slab":
        line(d, [(5, 20), (10, 17), (8, 12)], p["accent_light"], 2)
        line(d, [(25, 8), (22, 13), (27, 17)], p["accent"], 2)
        line(d, [(8, 6), (14, 5)], p["light"])
    elif key == "rumor_headless_notes":
        rect(d, (14, 8, 21, 15), None, p["dark"])
        line(d, [(15, 19), (22, 19)], p["accent_dark"])
        line(d, [(8, 8), (10, 8)], p["paper"])
    elif key == "spoil_captain_anchor_clasp":
        line(d, [(7, 13), (11, 15), (15, 14)], p["accent"], 2)
        line(d, [(18, 5), (20, 7)], p["light"])
        d.point((24, 22), fill=p["accent_light"])
    elif key == "spoil_hunter_bone_trident":
        for y in (19, 22):
            line(d, [(12, y), (18, y)], p["accent"], 2)
        line(d, [(5, 8), (6, 5)], p["light"])
    elif key == "spoil_siren_cracked_shell":
        line(d, [(18, 5), (15, 12), (19, 15), (14, 23)], p["accent_light"], 2)
        line(d, [(8, 11), (10, 8)], p["paper"])
    elif key == "spoil_crab_red_chela":
        poly(d, [(13, 15), (17, 12), (18, 17)], p["accent_light"], p["accent_dark"])
        poly(d, [(20, 16), (24, 14), (23, 19)], p["accent_light"], p["accent_dark"])
        line(d, [(7, 11), (11, 8)], p["light"])
    elif key == "souvenir_hydra_tooth_crown":
        for x, y in ((7, 17), (12, 12), (18, 10), (23, 14)):
            d.point((x, y), fill=p["light"])
        line(d, [(7, 24), (24, 24)], p["accent_dark"], 2)
    elif key == "rumor_hydra_menu":
        for x in (11, 17, 23):
            line(d, [(x, 7), (x - 1, 23)], p["accent_dark"])
        for y in (11, 16, 21):
            line(d, [(7, y), (24, y)], p["accent_dark"])
        line(d, [(7, 4), (25, 27)], p["accent"], 1)
    elif key == "spoil_mire_bootprint":
        for x, y in ((11, 10), (15, 10), (19, 11), (12, 20), (17, 21)):
            d.point((x, y), fill=p["accent_light"])
        line(d, [(7, 12), (10, 8)], p["light"])
    elif key == "spoil_kraken_ink_sac":
        rect(d, (13, 3, 20, 8), p["accent_dark"], INK)
        line(d, [(14, 4), (19, 4)], p["light"])
        ellipse(d, (12, 15, 19, 22), p["dark"], None)
        line(d, [(10, 12), (14, 11)], p["light"])
    elif key == "spoil_tide_coral_branch":
        for x, y in ((7, 6), (11, 4), (24, 4), (15, 7)):
            star(d, x, y, p["accent_light"])
        line(d, [(14, 19), (14, 24)], p["light"])
    elif key == "spoil_barnacle_armor":
        for x, y, r in ((11, 12, 4), (20, 12, 3), (17, 21, 4)):
            ellipse(d, (x - r + 1, y - r + 1, x + r - 1, y + r - 1), None, p["accent_light"])
        line(d, [(8, 10), (11, 7)], p["light"])
    elif key == "souvenir_bog_spoon":
        ellipse(d, (20, 6, 25, 11), p["accent"], None)
        line(d, [(18, 15), (11, 24)], p["light"])
        d.point((23, 8), fill=p["paper"])
    elif key == "rumor_free_tea_menu":
        ellipse(d, (16, 20, 22, 25), "#8f6846", None)
        ellipse(d, (17, 20, 21, 23), p["accent_light"], None)
        line(d, [(10, 6), (15, 6)], p["paper"])
    elif key == "spoil_rift_sickle":
        line(d, [(20, 7), (17, 10), (21, 12)], p["paper"], 2)
        line(d, [(9, 19), (11, 14)], p["light"], 2)
        line(d, [(6, 24), (5, 27)], p["accent"])
    elif key == "spoil_trickster_grin_mask":
        line(d, [(8, 11), (12, 10), (13, 13)], p["deep"], 2)
        d.arc((9, 10, 23, 23), 10, 155, fill=p["accent_light"], width=2)
        line(d, [(9, 7), (13, 5)], p["light"])
    elif key == "spoil_weaver_star_thread":
        star(d, 25, 18, p["accent_light"], True)
        for y in (11, 15, 19):
            line(d, [(11, y), (20, y - 2)], p["paper"])
        line(d, [(9, 6), (14, 6)], p["light"])
    elif key == "spoil_behemoth_eye":
        ellipse(d, (13, 9, 18, 22), p["deep"], None)
        line(d, [(10, 9), (13, 7)], p["paper"], 2)
        for x, y in ((4, 15), (27, 15), (15, 3), (15, 28)):
            d.point((x, y), fill=p["accent_light"])
    elif key == "souvenir_devourer_bento":
        star(d, 15, 15, p["paper"], True)
        poly(d, [(24, 5), (28, 7), (25, 11)], (0, 0, 0, 0), None)
        line(d, [(7, 9), (11, 7)], p["light"])
    elif key == "rumor_returned_spell":
        rect(d, (13, 17, 20, 22), "#a54e3d", None)
        line(d, [(14, 19), (18, 19), (16, 17)], p["paper"])
        line(d, [(11, 11), (21, 10)], p["dark"])
    elif key == "spoil_reaper_arm_joint":
        for x, y in ((7, 6), (20, 7), (20, 20), (7, 20)):
            ellipse(d, (x - 2, y - 2, x + 2, y + 2), None, p["accent_light"])
        line(d, [(6, 5), (8, 4)], p["light"])
    elif key == "spoil_caller_rust_blades":
        line(d, [(6, 17), (25, 22)], p["accent"], 3)
        line(d, [(19, 22), (23, 26), (21, 28)], p["accent_light"], 2)
        line(d, [(11, 6), (13, 5)], p["light"])
    elif key == "spoil_wraith_door_key":
        rect(d, (9, 7, 16, 15), p["dark"], p["accent_light"])
        line(d, [(19, 20), (22, 23)], p["paper"])
        line(d, [(7, 6), (10, 5)], p["light"])
    elif key == "spoil_gravedigger_blank_stele":
        line(d, [(11, 10), (18, 9)], p["light"], 2)
        line(d, [(10, 14), (21, 14)], p["accent_dark"])
        d.point((8, 25), fill=p["accent_light"])
    elif key == "souvenir_banshee_tuning_fork":
        line(d, [(13, 22), (19, 25), (23, 23)], p["accent"], 3)
        poly(d, [(21, 23), (27, 24), (24, 28)], p["deep"], INK)
        line(d, [(8, 5), (8, 11)], p["light"])
    elif key == "rumor_no_exit_playlist":
        line(d, [(17, 19), (23, 25)], p["accent"], 2)
        line(d, [(23, 19), (17, 25)], p["accent"], 2)
        line(d, [(10, 6), (14, 6)], p["paper"])
    elif key == "spoil_larva_acid_husk":
        snow(d, 23, 6, p["paper"])
        for x, y in ((9, 10), (8, 15), (11, 20)):
            d.point((x, y), fill=p["accent_light"])
        line(d, [(12, 7), (15, 6)], p["light"])
    elif key == "spoil_angler_cold_lantern":
        poly(d, [(21, 12), (25, 17), (22, 23), (18, 18)], p["accent_light"], p["accent_dark"])
        line(d, [(20, 14), (22, 13)], p["paper"])
        line(d, [(6, 5), (10, 5)], p["light"])
    elif key == "spoil_lich_ice_crown":
        line(d, [(8, 23), (23, 23)], p["accent_light"], 2)
        snow(d, 12, 10, p["paper"])
        snow(d, 22, 12, p["paper"])
        line(d, [(7, 20), (10, 18)], p["light"])
    elif key == "spoil_abomination_pot_patch":
        poly(d, [(6, 14), (12, 12), (13, 20), (7, 21)], p["main"], p["accent"])
        stitches(d, ((8, 14), (11, 15), (9, 19), (12, 20)), p["paper"])
        rect(d, (17, 10, 22, 15), p["accent_dark"], p["accent"])
        stitches(d, ((18, 11), (21, 14)), p["paper"])
    elif key == "souvenir_dread_visage":
        line(d, [(8, 12), (22, 11)], p["accent_light"], 2)
        star(d, 20, 11, p["paper"])
        line(d, [(8, 7), (13, 5)], p["light"])
    elif key == "rumor_helmet_heat_log":
        for x in (15, 19, 23):
            line(d, [(x, 9), (x - 1, 13)], p["accent"], 2)
        line(d, [(15, 18), (23, 18)], p["dark"])
        line(d, [(15, 22), (21, 22)], p["dark"])
    elif key == "spoil_hellhound_charred_fang":
        poly(d, [(12, 16), (20, 15), (14, 27), (9, 28)], p["deep"], None)
        line(d, [(11, 8), (19, 7), (20, 11)], "#d77a43", 2)
        line(d, [(13, 18), (11, 23)], p["accent_light"])
    elif key == "spoil_imp_comet_tail":
        for points in (((14, 15), (4, 26)), ((16, 17), (10, 28)), ((18, 18), (14, 25))):
            line(d, points, p["accent"], 2)
        ellipse(d, (3, 24, 7, 28), p["dark"], None)
        line(d, [(20, 7), (23, 10)], p["paper"], 2)
    elif key == "spoil_dancer_whip_tip":
        poly(d, [(22, 5), (27, 4), (26, 11), (23, 14), (21, 10)], "#dc8248", p["accent_dark"])
        line(d, [(23, 6), (25, 8)], p["paper"])
        line(d, [(8, 23), (5, 27)], p["accent"])
    elif key == "spoil_automaton_furnace_door":
        rect(d, (12, 20, 21, 24), "#e28b48", None)
        for x in (11, 15, 19):
            line(d, [(x, 14), (x, 23)], p["accent"], 2)
        line(d, [(9, 8), (13, 5)], p["light"])
    elif key == "souvenir_magma_core":
        line(d, [(15, 4), (13, 12), (18, 15), (14, 27)], "#e5a14f", 3)
        line(d, [(5, 16), (13, 12), (9, 7)], p["accent"], 2)
        line(d, [(18, 15), (26, 13)], p["accent_light"], 2)
        line(d, [(10, 9), (12, 7)], p["paper"])
    elif key == "rumor_eruption_forecast":
        poly(d, [(17, 17), (26, 16), (25, 26), (18, 24)], p["deep"], None)
        for x, y in ((9, 9), (20, 9), (9, 20)):
            star(d, x, y, p["accent"])
        line(d, [(6, 6), (12, 6)], p["paper"])
    elif key == "spoil_prowler_spring_tail":
        d.arc((16, 12, 30, 27), 190, 540, fill=p["accent_light"], width=2)
        for x, y in ((7, 20), (15, 14), (22, 8)):
            ellipse(d, (x - 2, y - 2, x + 2, y + 2), p["dark"], p["accent"])
        line(d, [(4, 25), (2, 28)], p["accent"])
    elif key == "spoil_abyss_suction_cup":
        ellipse(d, (8, 9, 23, 24), None, p["accent_light"], 1)
        ellipse(d, (12, 12, 19, 20), p["dark"], None)
        for x, y in ((5, 3), (27, 8), (25, 27)):
            line(d, [(x, y), (x + 1, y + 3)], p["accent_light"])
    elif key == "spoil_drone_prism_lens":
        line(d, [(15, 5), (10, 20), (23, 10), (15, 24)], p["paper"], 2)
        star(d, 15, 14, p["accent_light"])
        line(d, [(4, 10), (2, 13)], p["light"])
    elif key == "spoil_brimstone_black_horn":
        poly(d, [(13, 19), (17, 15), (20, 19), (17, 23)], p["accent_light"], p["accent_dark"])
        line(d, [(11, 12), (14, 8)], p["light"])
        star(d, 24, 7, p["accent"])
    elif key == "souvenir_pit_meteor_knocker":
        ellipse(d, (9, 14, 23, 27), None, p["accent_light"], 2)
        line(d, [(12, 6), (18, 6)], p["light"], 2)
        poly(d, [(5, 16), (2, 14), (4, 21)], p["accent"], None)
        poly(d, [(26, 16), (29, 14), (28, 21)], p["accent"], None)
    elif key == "rumor_valley_map_edict":
        line(d, [(7, 19), (12, 13), (18, 17), (24, 9)], p["accent_light"], 2)
        line(d, [(23, 4), (27, 8)], "#7b4034", 2)
        for x, y in ((5, 24), (12, 23), (26, 20)):
            d.point((x, y), fill=p["deep"])
    else:
        return False
    return True


def refine_icon(tile, item):
    """Return whether this item received a bespoke silhouette or semantic detail."""
    art = item["art"]
    key = art["shape"]
    if key.startswith("regional_"):
        from regional_spoil_icons import draw_regional_icon
        return draw_regional_icon(tile, item)
    p = palette(art)
    if _custom(tile, key, p):
        return True
    return _details(ImageDraw.Draw(tile), key, p)
