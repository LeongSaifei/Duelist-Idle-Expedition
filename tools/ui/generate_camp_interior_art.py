#!/usr/bin/env python3
"""Offline high-craft pixel art generator for Camp Interiors ("招贤茶寮" & "土藏库房").

Reuses the exact palette, Bayer dithering, woodgrain, stucco, and tatami weaving
primitives from generate_residence_art.py so Residence Hall, Tea House, and Kura
Storehouse share one cohesive Japanese skeuomorphic visual language.

Generates deterministic, nearest-neighbor crisp PNG assets under assets/camp/storehouse/ and assets/camp/teahouse/:
  - teahouse_interior.png      (560x350 Tea House interior with transparent veranda cutout)
  - storehouse_interior.png    (560x350 Kura Storehouse interior with transparent door & vent cutouts)
  - storehouse_goods_atlas.png (288x384 = 8 resources x 3 fullness tiers at 96x48 each, zero black outlines)
  - storehouse_handcart.png    (48x36 shaded supply handcart & straw-hatted courier)
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_residence_art as res  # noqa: E402

Canvas = res.Canvas
hex_rgba = res.hex_rgba
lerp_c = res.lerp_c
shade = res.shade
hash2 = res.hash2

ROOT = res.ROOT
CAMP_DIR = ROOT / "assets/camp"

# Shared palette shortcuts
P_HI = res.P_HI
P_MID = res.P_MID
P_LO = res.P_LO
P_SH = res.P_SH

B_DEEP = res.B_DEEP
B_DARK = res.B_DARK
B_MID = res.B_MID
B_HI = res.B_HI
B_SPEC = res.B_SPEC

FL_DEEP = res.FL_DEEP
FL_DARK = res.FL_DARK
FL_MID = res.FL_MID
FL_HI = res.FL_HI
FL_WARM = res.FL_WARM

TAT_SH = res.TAT_SH
TAT_LO = res.TAT_LO
TAT_MID = res.TAT_MID
TAT_HI = res.TAT_HI
TAT_RIM = res.TAT_LIT

IND_DEEP = res.IND_DEEP
IND_DARK = res.IND_DARK
IND_MID = res.IND_MID
IND_HI = res.IND_HI

LAC_DEEP = hex_rgba("1e1a1c")
LAC_DARK = hex_rgba("2e2a30")
LAC_MID = hex_rgba("44404a")
LAC_HI = hex_rgba("635e6b")

IRON_DEEP = hex_rgba("191c21")
IRON_DARK = res.IRON_D
IRON_MID = res.IRON_M
IRON_HI = res.IRON_H

GOLD_DARK = res.GOLD_D
GOLD_MID = res.GOLD_M
GOLD_HI = res.GOLD_H

VERM_DARK = res.VERM_DARK
VERM_MID = res.VERM_MID
VERM_HI = res.VERM_HI

CEL_DARK = hex_rgba("4d6b5d")
CEL_MID = hex_rgba("6e9180")
CEL_HI = hex_rgba("a3c4b3")

BAY_COL_X = (100, 212, 324, 436)
BAY_COL_W = 106
BAY_ROW_TOP_Y = (78, 172)
BAY_SHELF_H = 56
BAY_FASCIA_H = 36


def draw_wood_v(c: Canvas, x: int, y: int, w: int, h: int, seed: int = 0) -> None:
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            dx = xx - x
            if dx == 0:
                col = B_DARK
            elif dx == 1 and w >= 4:
                col = B_HI
            elif dx == w - 1:
                col = B_DEEP
            elif dx == w - 2 and w >= 5:
                col = B_DARK
            else:
                g = math.sin((yy * 0.14) + dx * 0.7 + hash2(dx, yy // 10, seed) * 2.4)
                col = B_DARK if g < -0.55 else (B_HI if g > 0.65 else B_MID)
            c.put(xx, yy, col)


def draw_wood_h(c: Canvas, x: int, y: int, w: int, h: int, seed: int = 0) -> None:
    for yy in range(y, y + h):
        dy = yy - y
        for xx in range(x, x + w):
            if dy == 0:
                col = B_DARK
            elif dy == 1 and h >= 4:
                col = B_HI
            elif dy == h - 1:
                col = B_DEEP
            elif dy == h - 2 and h >= 5:
                col = B_DARK
            else:
                g = math.sin((xx * 0.08) + dy * 0.8 + hash2(xx // 14, dy, seed) * 2.1)
                col = B_DARK if g < -0.58 else (B_HI if g > 0.62 else B_MID)
            c.put(xx, yy, col)


def draw_plaster_wall(c: Canvas, x: int, y: int, w: int, h: int, seed: int = 10) -> None:
    c.rect(x, y, w, h, P_MID)
    for yy in range(y, y + h):
        eave_t = max(0.0, 1.0 - (yy - y) / 16.0)
        for xx in range(x, x + w):
            n = hash2(xx // 2, yy // 2, seed)
            col = P_MID
            if n < 0.14:
                col = lerp_c(P_MID, P_LO, 0.45)
            elif n > 0.88:
                col = lerp_c(P_MID, P_HI, 0.55)
            if eave_t > 0.0:
                col = lerp_c(col, P_SH, eave_t * 0.48)
            c.put(xx, yy, col)


def draw_tea_lantern(c: Canvas, cx: int, top_y: int) -> None:
    # Cord & wooden cap
    c.rect(cx, top_y, 1, 8, B_DEEP)
    c.rect(cx - 5, top_y + 7, 11, 2, B_DEEP)
    c.rect(cx - 4, top_y + 8, 9, 1, B_HI)
    # Warm softly rounded chochin paper lantern
    for dy in range(14):
        hw = 6 if 2 <= dy <= 11 else 5
        for dx in range(-hw, hw + 1):
            dist = math.sqrt((dx / max(1.0, hw)) ** 2 + ((dy - 6.5) / 7.5) ** 2)
            if abs(dx) == hw:
                col = B_DARK
            elif dy in (4, 9):
                col = VERM_MID if abs(dx) < hw - 1 else VERM_DARK
            elif dist < 0.42:
                col = hex_rgba("fffbe6")
            elif dist < 0.72:
                col = hex_rgba("fae3a7")
            else:
                col = hex_rgba("e6c278")
            c.put(cx + dx, top_y + 9 + dy, col)
    c.rect(cx - 5, top_y + 23, 11, 2, B_DEEP)
    c.rect(cx - 4, top_y + 23, 9, 1, B_MID)
    # Crimson silk tassel
    c.rect(cx - 1, top_y + 25, 3, 2, VERM_MID)
    c.put(cx, top_y + 27, VERM_HI)


def draw_kura_lantern(c: Canvas, cx: int, top_y: int) -> None:
    # Iron chain + hexagonal Kura oil/paper lantern
    c.rect(cx, top_y, 1, 8, IRON_DEEP)
    c.rect(cx - 4, top_y + 7, 9, 2, IRON_DEEP)
    c.rect(cx - 3, top_y + 8, 7, 1, IRON_HI)
    for dy in range(11):
        hw = 5 if 1 <= dy <= 9 else 4
        for dx in range(-hw, hw + 1):
            if abs(dx) == hw:
                col = IRON_DARK
            elif dx in (-2, 2):
                col = hex_rgba("704b27")
            else:
                dist = math.sqrt((dx / 5.0) ** 2 + ((dy - 5.0) / 5.5) ** 2)
                if dist < 0.45:
                    col = hex_rgba("fff9de")
                elif dist < 0.78:
                    col = hex_rgba("fae09e")
                else:
                    col = hex_rgba("e3b966")
            c.put(cx + dx, top_y + 9 + dy, col)
    c.rect(cx - 4, top_y + 20, 9, 2, IRON_DEEP)
    c.rect(cx - 1, top_y + 22, 3, 2, VERM_MID)


def draw_tea_table(c: Canvas, x: int, y: int, w: int, h: int) -> None:
    # Soft grounded tatami AO shadow
    c.blend_rect(x + 2, y + h, w - 4, 3, (30, 18, 10, 72))
    c.blend_rect(x + 4, y + h + 2, w - 8, 2, (24, 14, 8, 38))
    lac_dp = hex_rgba("2c1710")
    lac_dk = hex_rgba("452317")
    lac_md = hex_rgba("633322")
    lac_hi = hex_rgba("8c4d35")
    lac_spec = hex_rgba("b36b4d")
    # Gently curved feet
    for lx in (x + 5, x + w - 9):
        c.rect(lx, y + 6, 4, h - 6, lac_dk)
        c.rect(lx, y + 6, 1, h - 6, lac_md)
        c.rect(lx + 3, y + 6, 1, h - 6, lac_dp)
        c.rect(lx + 1, y + 6, 2, 2, lac_dp)
    # Cross stretcher rail under apron
    c.rect(x + 9, y + 8, w - 18, 2, lac_dp)
    # Top slab with beveled lacquer sheen
    c.rect(x, y, w, 7, lac_dk)
    c.rect(x + 1, y + 1, w - 2, 4, lac_md)
    c.rect(x + 2, y + 1, w - 4, 1, lac_hi)
    c.rect(x + 4, y + 1, w - 12, 1, lac_spec)
    c.rect(x + 1, y + 6, w - 2, 1, lac_dp)
    # Celadon kyusu teapot, two white yunomi cups with matcha, and tiny wagashi plate
    cx = x + w // 2
    # Teapot shadow + body
    c.blend_rect(cx - 15, y, 11, 2, (24, 12, 8, 65))
    c.rect(cx - 14, y - 5, 8, 5, CEL_MID)
    c.rect(cx - 13, y - 6, 6, 1, CEL_HI)
    c.rect(cx - 13, y - 5, 3, 2, CEL_HI)
    c.rect(cx - 14, y - 1, 8, 1, CEL_DARK)
    c.rect(cx - 12, y - 7, 4, 1, CEL_DARK)  # lid knob
    c.rect(cx - 17, y - 4, 3, 2, CEL_MID)   # spout
    c.put(cx - 17, y - 4, CEL_HI)
    c.rect(cx - 6, y - 4, 3, 1, B_DARK)     # side handle
    # Two yunomi cups
    for ux in (cx + 1, cx + 9):
        c.blend_rect(ux, y, 5, 1, (24, 12, 8, 60))
        c.rect(ux, y - 4, 5, 4, hex_rgba("efe6d1"))
        c.rect(ux, y - 4, 2, 3, hex_rgba("faf5e6"))
        c.rect(ux + 4, y - 4, 1, 4, hex_rgba("c9bda3"))
        c.rect(ux + 1, y - 4, 3, 1, hex_rgba("6d9458"))  # green tea surface
    # Small lacquer sweet dish on right
    c.rect(cx + 17, y - 1, 7, 1, lac_hi)
    c.rect(cx + 19, y - 3, 3, 2, hex_rgba("e8a6b0"))  # pink sakura mochi wagashi
    c.put(cx + 20, y - 3, hex_rgba("fae0e4"))


# ==============================================================================
# 1. TEA HOUSE INTERIOR ("招贤茶寮", 560x350)
# ==============================================================================
def build_teahouse_interior() -> None:
    W, H = 560, 350
    WALL_Y = 178
    c = Canvas(W, H, P_MID)

    # 1. Warm stucco lime-plaster wall
    draw_plaster_wall(c, 0, 44, W, WALL_Y - 44, seed=31)
    # Perspective side walls & timber posts
    c.rect(0, 44, 20, WALL_Y - 44, P_LO)
    c.blend_rect(0, 44, 14, WALL_Y - 44, (45, 32, 20, 28))
    draw_wood_v(c, 20, 44, 9, WALL_Y - 44, seed=1)
    c.rect(W - 20, 44, 20, WALL_Y - 44, P_LO)
    c.blend_rect(W - 14, 44, 14, WALL_Y - 44, (45, 32, 20, 28))
    draw_wood_v(c, W - 29, 44, 9, WALL_Y - 44, seed=2)

    # 2. Ceiling rafters & heavy tie-beam (y=0..44)
    c.rect(0, 0, W, 32, B_DEEP)
    for rx in range(14, W, 40):
        draw_wood_v(c, rx, 0, 11, 32, seed=rx)
    draw_wood_h(c, 0, 31, W, 13, seed=7)
    c.blend_rect(0, 44, W, 4, (24, 15, 8, 52))

    # 3. Cedar wainscot (腰板) along lower back wall (y=152..178)
    draw_wood_h(c, 0, WALL_Y - 26, W, 4, seed=12)
    for px in range(0, W, 9):
        c.rect(px, WALL_Y - 22, 8, 22, B_MID)
        c.rect(px, WALL_Y - 22, 1, 22, B_HI)
        c.rect(px + 8, WALL_Y - 22, 1, 22, B_DARK)
    c.blend_rect(0, WALL_Y - 22, W, 3, (26, 16, 9, 45))

    # 4. Left Entrance Archway with Billowing Indigo Noren (x=38..116, y=64..178)
    nx, ny, nw = 38, 64, 78
    nh = WALL_Y - ny
    draw_wood_v(c, nx - 6, 44, 6, WALL_Y - 44, seed=21)
    draw_wood_v(c, nx + nw, 44, 6, WALL_Y - 44, seed=22)
    draw_wood_h(c, nx - 6, ny - 6, nw + 12, 6, seed=23)
    # Warm shaded plaster vestibule behind noren
    c.rect(nx, ny, nw, nh, hex_rgba("453121"))
    c.rect(nx + 5, ny + 4, nw - 10, nh - 4, hex_rgba("684d35"))
    c.dither_vgrad(nx + 12, ny + 14, nw - 24, nh - 16, hex_rgba("e6d5b3"), hex_rgba("c9b38b"))
    c.blend_rect(nx + 12, ny + 14, nw - 24, 18, (35, 22, 12, 55))
    # Floor sill inside doorway
    c.rect(nx + 5, WALL_Y - 6, nw - 10, 6, FL_DARK)
    # Bamboo hanging rod
    c.rect(nx - 2, ny + 2, nw + 4, 3, hex_rgba("ad7f4f"))
    c.rect(nx - 2, ny + 2, nw + 4, 1, hex_rgba("d4a972"))
    # 3 Draped billowing indigo noren flaps with soft folds & mon crest
    flap_w = 24
    for fi in range(3):
        fx = nx + 2 + fi * 25
        flap_h = 43 + (1 if fi == 1 else 0)
        c.blend_rect(fx + 1, ny + 7, flap_w, flap_h + 2, (20, 14, 9, 55))
        for dy in range(flap_h):
            t = dy / max(1.0, float(flap_h - 1))
            sway = int(round(math.sin(t * math.pi * 0.85) * 1.2))
            for dx in range(flap_w):
                fold = math.sin((dx / float(flap_w)) * math.pi * 2.0 + fi * 0.6)
                if dx == 0 or dx == flap_w - 1:
                    col = IND_DEEP
                elif dy < 3:
                    col = IND_HI if dy == 1 else IND_DARK
                elif dy >= flap_h - 2:
                    col = IND_DEEP if dy == flap_h - 1 else IND_DARK
                else:
                    col = IND_HI if fold > 0.45 else (IND_DARK if fold < -0.45 else IND_MID)
                c.put(fx + dx + sway, ny + 5 + dy, col)
        # Fine diamond mon crest on each flap
        mcx = fx + flap_w // 2 + 1
        mcy = ny + 26
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                d = abs(dx) + abs(dy)
                if 2 <= d <= 5:
                    c.put(mcx + dx, mcy + dy, P_HI if d <= 4 else P_LO)
                elif d == 0:
                    c.put(mcx + dx, mcy + dy, P_HI)

    # 5. Center Shoji Veranda Window with Kumiko Diamond Transom & Transparent Vista Cutout
    wx, wy, ww = 156, 68, 240
    wh = WALL_Y - 26 - wy  # 84
    # Kumiko diamond lattice transom (y=48..64)
    c.rect(wx, 48, ww, 16, B_DEEP)
    c.rect(wx + 2, 50, ww - 4, 12, P_HI)
    for kx in range(wx + 6, wx + ww - 8, 12):
        c.rect(kx, 50, 1, 12, B_MID)
        cx_k = kx + 6
        cy_k = 56
        for d in range(4):
            c.put(cx_k - d, cy_k - (3 - d), B_DARK)
            c.put(cx_k + d, cy_k - (3 - d), B_DARK)
            c.put(cx_k - d, cy_k + (3 - d), B_DARK)
            c.put(cx_k + d, cy_k + (3 - d), B_DARK)
        c.put(cx_k, cy_k, B_MID)
    draw_wood_h(c, wx - 6, wy - 5, ww + 12, 5, seed=31)
    draw_wood_v(c, wx - 6, 44, 6, WALL_Y - 44, seed=32)
    draw_wood_v(c, wx + ww, 44, 6, WALL_Y - 44, seed=33)

    # Flanking translucent shoji sliding doors (left 48px & right 48px)
    for side_x in (wx, wx + ww - 48):
        c.rect(side_x, wy, 48, wh, B_DARK)
        c.dither_vgrad(side_x + 2, wy + 2, 44, wh - 4, hex_rgba("faf0d7"), hex_rgba("e6d5b2"))
        for gx in range(side_x + 13, side_x + 44, 11):
            c.rect(gx, wy + 2, 1, wh - 4, B_MID)
            c.rect(gx + 1, wy + 2, 1, wh - 4, (255, 250, 236, 95))
        for gy in range(wy + 13, wy + wh - 4, 12):
            c.rect(side_x + 2, gy, 44, 1, B_MID)
        # Wooden finger pull recess (引手)
        pull_x = side_x + 39 if side_x == wx else side_x + 5
        c.rect(pull_x, wy + wh // 2 - 4, 3, 8, B_DEEP)
        c.rect(pull_x + 1, wy + wh // 2 - 3, 1, 6, GOLD_DARK)
    # Inner mullions framing the open center veranda vista
    draw_wood_v(c, wx + 46, wy, 4, wh, seed=34)
    draw_wood_v(c, wx + ww - 50, wy, 4, wh, seed=35)
    # TRANSPARENT CENTER CUTOUT (x=206..346, y=70..150) for live seasonal courtyard!
    c.clear_rect(wx + 50, wy + 2, ww - 100, wh - 4)
    # Beveled cedar sill below shoji
    draw_wood_h(c, wx - 4, wy + wh - 2, ww + 8, 5, seed=36)

    # 6. Right Tea Alcove (茶席, x=418..524)
    ax, aw = 418, 102
    draw_plaster_wall(c, ax, 52, aw, WALL_Y - 52, seed=41)
    c.blend_rect(ax, 52, aw, WALL_Y - 52, (48, 36, 24, 36))
    c.rect(ax, 52, aw, 4, B_DEEP)
    c.blend_rect(ax, 56, aw, 6, (28, 18, 10, 48))
    draw_wood_v(c, ax - 5, 44, 5, WALL_Y - 44, seed=42)
    # Recessed floor dais inside tokonoma
    c.rect(ax, WALL_Y - 12, aw, 12, hex_rgba("5c3224"))
    c.rect(ax, WALL_Y - 12, aw, 2, hex_rgba("7d4734"))

    # Hanging sumi-e bamboo & plum blossom scroll (掛軸)
    sx, sy = ax + 12, 60
    c.blend_rect(sx + 2, sy + 4, 32, 63, (26, 18, 12, 48))
    # Top silk brocade mounting & wooden roller bar
    c.rect(sx - 2, sy, 36, 2, B_DEEP)
    c.put(sx - 3, sy, P_HI)
    c.put(sx + 34, sy, P_HI)
    c.rect(sx, sy + 2, 32, 62, hex_rgba("c2b08a"))
    c.rect(sx + 1, sy + 3, 30, 60, hex_rgba("d4c49e"))
    # Inner ivory scroll paper
    c.dither_vgrad(sx + 4, sy + 8, 24, 48, hex_rgba("f7f0de"), hex_rgba("ebe0c7"))
    # Misty ink mountain washes + swaying bamboo stalk & leaves
    for mx in range(24):
        mh = 9 + int(round(math.sin(mx * 0.25) * 4.0 + math.cos(mx * 0.55) * 2.0))
        c.blend_rect(sx + 4 + mx, sy + 56 - mh, 1, mh, (96, 90, 80, 75))
    c.line(sx + 11, sy + 52, sx + 14, sy + 16, hex_rgba("3c3932"))
    c.line(sx + 12, sy + 52, sx + 15, sy + 16, hex_rgba("524d43"))
    # Bamboo nodes & delicate leaves
    for ny_b in (sy + 26, sy + 37, sy + 46):
        c.rect(sx + 11, ny_b, 4, 1, hex_rgba("292621"))
    c.line(sx + 14, sy + 25, sx + 22, sy + 21, hex_rgba("4a473e"))
    c.line(sx + 14, sy + 26, sx + 20, sy + 27, hex_rgba("5c584e"))
    c.line(sx + 12, sy + 34, sx + 6, sy + 31, hex_rgba("4a473e"))
    c.line(sx + 12, sy + 35, sx + 7, sy + 38, hex_rgba("5c584e"))
    # Tiny crimson plum blossoms & vermilion artist hanko seal
    for bx_p, by_p in ((sx + 19, sy + 18), (sx + 22, sy + 22), (sx + 8, sy + 28)):
        c.put(bx_p, by_p, VERM_HI)
        c.put(bx_p + 1, by_p, hex_rgba("f0a8a8"))
    c.rect(sx + 21, sy + 47, 3, 4, VERM_MID)
    # Bottom roller bar with ivory end caps
    c.rect(sx - 2, sy + 64, 36, 3, B_DEEP)
    c.rect(sx - 1, sy + 64, 34, 1, B_MID)
    c.rect(sx - 3, sy + 64, 2, 3, P_HI)
    c.rect(sx + 33, sy + 64, 2, 3, P_HI)

    # Staggered chigaidana tea shelf on right of scroll (x=ax+50..ax+96)
    draw_wood_h(c, ax + 50, 96, 46, 4, seed=45)
    c.blend_rect(ax + 50, 100, 46, 3, (26, 16, 10, 46))
    # Celadon tea jar
    c.rect(ax + 54, 86, 10, 10, CEL_MID)
    c.rect(ax + 55, 86, 4, 8, CEL_HI)
    c.rect(ax + 55, 85, 8, 1, CEL_DARK)
    c.rect(ax + 57, 83, 4, 2, B_DARK)
    # Vermilion natsume lacquer caddy with gold lid rim
    c.rect(ax + 68, 88, 9, 8, VERM_DARK)
    c.rect(ax + 69, 88, 6, 7, VERM_MID)
    c.rect(ax + 69, 88, 3, 4, VERM_HI)
    c.rect(ax + 69, 87, 7, 1, GOLD_MID)
    # Bamboo chasen tea whisk beside it
    c.rect(ax + 82, 89, 5, 7, hex_rgba("d1b47b"))
    c.rect(ax + 83, 89, 2, 6, hex_rgba("ebd29d"))
    c.rect(ax + 82, 93, 5, 1, B_DARK)

    # Sunken Keyaki Tea Brazier (茶釜炉) + Hobnail Cast-Iron Tetsubin Kettle
    hx, hy = ax + 22, WALL_Y - 30
    c.blend_rect(hx - 6, hy + 28, 64, 4, (22, 14, 8, 70))
    draw_wood_h(c, hx - 4, hy + 17, 58, 13, seed=49)
    # Ash bed & glowing charcoal embers (bright saturated orange/gold so shader/daylight keeps them warm)
    c.rect(hx + 3, hy + 19, 44, 8, hex_rgba("3d3832"))
    c.rect(hx + 8, hy + 21, 34, 5, hex_rgba("8f2512"))
    c.rect(hx + 11, hy + 22, 28, 3, hex_rgba("e85c1e"))
    c.rect(hx + 16, hy + 22, 18, 2, hex_rgba("ffcf5c"))
    c.rect(hx + 22, hy + 22, 6, 1, hex_rgba("fff7bf"))
    # Cast-iron hobnail tetsubin kettle
    kx, ky = hx + 16, hy + 6
    c.ellipse_fill(kx + 8.5, ky + 9.0, 9.0, 6.2, IRON_DARK)
    c.ellipse_fill(kx + 8.0, ky + 8.2, 7.6, 5.0, IRON_MID)
    c.ellipse_fill(kx + 6.5, ky + 7.2, 4.0, 2.6, IRON_HI)
    # Subtle arare hobnail dots
    for dx in range(2, 15, 3):
        c.put(kx + dx, ky + 10, IRON_HI)
        c.put(kx + dx + 1, ky + 12, IRON_DEEP)
    # Kettle lid + brass knob
    c.rect(kx + 5, ky + 2, 7, 2, IRON_DARK)
    c.rect(kx + 6, ky + 2, 5, 1, IRON_HI)
    c.rect(kx + 7, ky + 1, 3, 1, GOLD_MID)
    # Arched iron bail handle
    c.line(kx + 3, ky + 4, kx + 5, ky - 2, IRON_DARK)
    c.line(kx + 5, ky - 2, kx + 12, ky - 2, IRON_MID)
    c.line(kx + 12, ky - 2, kx + 14, ky + 4, IRON_DARK)
    # Curved spout on right
    c.rect(kx + 16, ky + 7, 4, 2, IRON_DARK)
    c.rect(kx + 18, ky + 5, 2, 2, IRON_MID)
    # Bamboo hishaku ladle resting on left rim of hearth
    c.line(hx + 4, hy + 19, hx + 15, hy + 14, hex_rgba("caa86c"))
    c.rect(hx + 1, hy + 16, 4, 4, hex_rgba("d9bc82"))
    c.rect(hx + 2, hy + 16, 2, 1, hex_rgba("f0dcab"))

    # 7. Two Warm Hanging Paper Tea Lanterns
    draw_tea_lantern(c, 136, 44)
    draw_tea_lantern(c, 408, 44)

    # 8. Cedar Veranda Strip & High-Craft Woven Tatami Hall Floor (y=178..350)
    draw_wood_h(c, 0, WALL_Y, W, 11, seed=61)
    c.blend_rect(0, WALL_Y, W, 3, (24, 15, 8, 65))
    tat_y = WALL_Y + 11
    for py in range(tat_y, H):
        depth = (py - tat_y) / max(1.0, float(H - tat_y))
        for px in range(W):
            reed = (py + ((px // 6) & 1)) % 2
            n = hash2(px // 4, py // 2, 73)
            base = TAT_HI if reed == 0 else TAT_MID
            if n < 0.20:
                base = lerp_c(base, TAT_LO, 0.45)
            elif n > 0.85:
                base = lerp_c(base, TAT_RIM, 0.35)
            # Subtle foreground warmth & back contact shade
            if depth < 0.08:
                base = lerp_c(base, TAT_SH, (1.0 - depth / 0.08) * 0.42)
            c.put(px, py, base)

    # Indigo brocade top heri trim & subtle horizontal tatami mat seams (clean open expanse!)
    c.rect(0, tat_y, W, 4, IND_DEEP)
    c.rect(0, tat_y + 1, W, 2, IND_MID)
    c.rect(0, tat_y + 1, W, 1, IND_HI)
    # Soft woven mat divider seam midway down floor + faint vertical tatami joins
    seam_y = tat_y + 78
    c.blend_rect(0, seam_y, W, 2, (98, 86, 58, 92))
    c.blend_rect(0, seam_y + 2, W, 1, (238, 228, 194, 65))
    for vx in (186, 374):
        c.blend_rect(vx, tat_y + 4, 1, seam_y - tat_y - 4, (110, 98, 68, 72))
    c.blend_rect(280, seam_y + 2, 1, H - seam_y - 2, (110, 98, 68, 72))

    # Perspective cedar side border boards
    for py in range(tat_y, H):
        depth = (py - tat_y) / max(1.0, float(H - tat_y))
        sw = int(round(18.0 - min(1.0, depth * 1.15) * 12.0))
        for dx in range(sw):
            col = FL_DARK if dx < sw - 2 else (FL_DEEP if dx == sw - 1 else FL_MID)
            c.put(dx, py, col)
            c.put(W - 1 - dx, py, col)
        # Subtle shadow cast from side frame onto tatami
        c.blend(sw, py, (35, 24, 14, 48))
        c.blend(W - 1 - sw, py, (35, 24, 14, 48))

    # Two richly shaded low lacquer tea tables at far bottom-left & bottom-right
    draw_tea_table(c, 22, H - 46, 58, 18)
    draw_tea_table(c, W - 82, H - 46, 58, 18)

    c.save(CAMP_DIR / "teahouse" / "teahouse_interior.png")


# ==============================================================================
# 2. KURA STOREHOUSE INTERIOR ("土藏库房", 560x350)
# ==============================================================================
def build_storehouse_interior() -> None:
    W, H = 560, 350
    FLOOR_Y = 274
    c = Canvas(W, H, P_MID)

    # 1. Thick stuccoed lime-plaster (漆喰) interior wall
    draw_plaster_wall(c, 0, 38, W, FLOOR_Y - 38, seed=81)
    c.blend_rect(0, 38, 10, FLOOR_Y - 38, (40, 30, 20, 42))
    c.blend_rect(W - 12, 38, 12, FLOOR_Y - 38, (40, 30, 20, 42))

    # 2. Heavy dark-cedar Kura rafters & main lintel beam (y=0..38)
    c.rect(0, 0, W, 28, B_DEEP)
    for rx in range(14, W, 38):
        draw_wood_v(c, rx, 0, 10, 28, seed=100 + rx)
    draw_wood_h(c, 0, 26, W, 12, seed=101)
    c.blend_rect(0, 38, W, 4, (24, 16, 9, 55))

    # 3. Three High Barred Kura Ventilation Windows (transparent sky cutout behind iron bars!)
    for wx in (122, 266, 412):
        wy, ww, wh = 44, 66, 22
        # Stepped thick plaster & black-lacquer fireproof reveal
        c.rect(wx - 4, wy - 3, ww + 8, wh + 6, P_SH)
        c.rect(wx - 2, wy - 2, ww + 4, wh + 4, LAC_DEEP)
        c.rect(wx - 2, wy - 2, ww + 4, 1, LAC_HI)
        c.rect(wx - 3, wy + wh + 2, ww + 6, 2, P_HI)
        c.blend_rect(wx - 4, wy + wh + 4, ww + 8, 3, (35, 25, 15, 42))
        # Clear opening to transparent for live sky/clouds/stars!
        c.clear_rect(wx, wy, ww, wh)
        # Iron security bars painted crisp over the transparent cutout
        for bx in range(wx + 7, wx + ww - 4, 8):
            c.rect(bx, wy, 2, wh, IRON_DARK)
            c.rect(bx, wy, 1, wh, IRON_HI)
        c.rect(wx, wy + wh // 2, ww, 2, IRON_DARK)
        c.rect(wx, wy + wh // 2, ww, 1, IRON_MID)

    # 4. Left Open Black-Lacquered Kura Vault Doorway (土蔵大扉, x=16..82, y=78..274)
    gx, gy, gw = 16, 78, 66
    gh = FLOOR_Y - gy
    # 3-step fireproof lacquer jamb frame
    c.blend_rect(gx - 7, gy - 6, gw + 16, gh + 6, (20, 14, 10, 48))
    c.rect(gx - 6, gy - 6, gw + 12, gh + 6, LAC_DEEP)
    c.rect(gx - 4, gy - 4, gw + 8, gh + 4, LAC_MID)
    c.rect(gx - 4, gy - 4, gw + 8, 2, LAC_HI)
    c.rect(gx - 2, gy - 2, gw + 4, gh + 2, LAC_DARK)
    # Clear doorway interior to transparent for live seasonal courtyard vista!
    c.clear_rect(gx + 8, gy, gw - 8, gh - 5)
    # Folded-back heavy black-lacquer vault door slab on left jamb with iron strap hinges & brass rivets
    c.rect(gx - 2, gy, 10, gh - 4, LAC_DEEP)
    c.rect(gx, gy + 2, 7, gh - 8, LAC_MID)
    c.rect(gx + 1, gy + 2, 2, gh - 8, LAC_HI)
    for by in (gy + 22, gy + 68, gy + 120, gy + 166):
        c.rect(gx - 1, by, 10, 3, IRON_DEEP)
        c.rect(gx, by, 8, 1, IRON_HI)
        c.put(gx + 6, by + 1, GOLD_HI)
    # Chiseled granite stone threshold slab
    c.rect(gx - 4, FLOOR_Y - 5, gw + 8, 5, hex_rgba("6e6a62"))
    c.rect(gx - 3, FLOOR_Y - 5, gw + 6, 1, hex_rgba("9c968b"))
    c.rect(gx - 4, FLOOR_Y - 1, gw + 8, 1, hex_rgba("45413b"))

    # 5. Architectural 4x2 Cedar Storage Bay Rack Wall (exact coordinates preserved!)
    c.rect(94, 72, 454, FLOOR_Y - 72, B_DEEP)
    draw_wood_h(c, 92, 71, 458, 7, seed=111)

    alc_deep = hex_rgba("22170f")
    alc_dark = hex_rgba("2d1f15")
    alc_mid = hex_rgba("3a281c")
    alc_plank = hex_rgba("453022")

    for row_i in range(2):
        top_y = BAY_ROW_TOP_Y[row_i]
        shelf_bot = top_y + BAY_SHELF_H
        fascia_bot = shelf_bot + BAY_FASCIA_H
        for col_i in range(4):
            bx = BAY_COL_X[col_i]
            # Deep cedar planked alcove interior with realistic soft AO gradient
            for py in range(top_y, shelf_bot):
                dy = py - top_y
                for px in range(bx, bx + BAY_COL_W):
                    dx = px - bx
                    plank_edge = ((dx + 3) % 12 == 0)
                    col = alc_dark if plank_edge else (alc_plank if ((dx + 3) % 12 == 1) else alc_mid)
                    # Top overhead shelf shadow (deepest at top)
                    if dy < 10:
                        col = lerp_c(col, alc_deep, (1.0 - dy / 10.0) * 0.72)
                    # Left & right corner AO
                    edge_d = min(dx, BAY_COL_W - 1 - dx)
                    if edge_d < 6:
                        col = lerp_c(col, alc_deep, (1.0 - edge_d / 6.0) * 0.58)
                    c.put(px, py, col)
            # Subtle warm shelf reflection strip just above shelf surface
            c.blend_rect(bx + 2, shelf_bot - 8, BAY_COL_W - 4, 3, (175, 130, 82, 26))
            # Thick cedar shelf deck plank catching overhead lantern light
            draw_wood_h(c, bx - 1, shelf_bot - 5, BAY_COL_W + 2, 6, seed=130 + row_i * 10 + col_i)
            c.rect(bx, shelf_bot - 4, BAY_COL_W, 1, FL_HI)
            # Wooden fascia apron panel where the carved wooden tally plaque mounts flush
            c.rect(bx, shelf_bot + 1, BAY_COL_W, BAY_FASCIA_H - 1, hex_rgba("352418"))
            c.rect(bx, shelf_bot + 1, BAY_COL_W, 2, B_DEEP)
            c.rect(bx, fascia_bot - 2, BAY_COL_W, 2, B_DEEP)
            # Carved timber corbel brackets under each shelf corner
            for cx_b in (bx + 2, bx + BAY_COL_W - 6):
                c.rect(cx_b, shelf_bot + 1, 4, 5, B_MID)
                c.rect(cx_b, shelf_bot + 1, 4, 1, B_HI)
                c.rect(cx_b, shelf_bot + 5, 4, 1, B_DEEP)

    # Heavy vertical cedar divider posts
    for idx, px in enumerate((94, 206, 318, 430, 542)):
        draw_wood_v(c, px, 72, 6, FLOOR_Y - 72, seed=150 + idx)

    # Heavy baseboard plinth along rack base
    draw_wood_h(c, 92, 264, 458, 10, seed=160)

    # 6. Four Hanging Kura Lanterns
    for lx in (104, 234, 378, 514):
        draw_kura_lantern(c, lx, 38)

    # 7. Weathered Wide Cedar Floorboards & Recessed Handcart Track (y=274..350)
    for py in range(FLOOR_Y, H):
        for px in range(W):
            g = math.sin(px * 0.055 + hash2(px // 18, py // 6, 177) * 2.5)
            col = FL_DARK if g < -0.52 else (FL_HI if g > 0.65 else FL_MID)
            c.put(px, py, col)
    # Deep rack contact shadow along top of floor
    c.blend_rect(0, FLOOR_Y, W, 3, (18, 11, 6, 165))
    c.blend_rect(0, FLOOR_Y + 3, W, 4, (24, 15, 8, 82))
    plank_ys = (284, 296, 310, 326, 342)
    for idx, py in enumerate(plank_ys):
        c.rect(0, py, W, 1, FL_DEEP)
        c.rect(0, py + 1, W, 1, FL_WARM)
        off = (idx * 47) % 88
        jx = 24 + off
        next_y = plank_ys[idx + 1] if idx + 1 < len(plank_ys) else H
        while jx < W - 12:
            c.rect(jx, py + 1, 1, next_y - py - 1, FL_DEEP)
            c.put(jx - 2, py + 3, B_DEEP)
            c.put(jx + 2, py + 3, B_DEEP)
            jx += 88

    # Recessed iron-bound timber wheel tracks (y=312..325)
    c.rect(18, 312, W - 36, 13, FL_DARK)
    c.rect(18, 313, W - 36, 2, B_DEEP)
    c.rect(18, 315, W - 36, 1, IRON_MID)
    c.rect(18, 322, W - 36, 2, B_DEEP)
    c.rect(18, 324, W - 36, 1, IRON_MID)

    c.save(CAMP_DIR / "storehouse" / "storehouse_interior.png")


# ==============================================================================
# 3. OUTLINE-FREE HIGH-CRAFT STOREHOUSE GOODS ATLAS (288x384 = 3 tiers x 8 rows)
#    Each cell is 96x48 (rendered crisp 2x inside 212x112 bay alcove)
# ==============================================================================
def _draw_senryobako(c: Canvas, x: int, y: int, open_coins: bool = False) -> None:
    """Shaded lacquered Japanese coin chest (千両箱) with brass fittings & zero black outlines."""
    w, h = 24, 16
    c.blend_rect(x + 1, y + h, w - 2, 2, (16, 10, 5, 95))
    # Main chestnut wood body
    for yy in range(h):
        for xx in range(w):
            if yy < 5:
                col = hex_rgba("a66f34") if yy == 0 else (hex_rgba("8c5927") if yy < 4 else hex_rgba("5e3816"))
            else:
                col = hex_rgba("784b20") if xx < w - 3 else hex_rgba("593514")
            if xx == 0:
                col = shade(col, 1.12)
            elif xx == w - 1:
                col = shade(col, 0.72)
            c.put(x + xx, y + yy, col)
    # Brass corner clasps & center lock plate
    for bx in (x, x + w - 4):
        c.rect(bx, y, 4, 4, GOLD_MID)
        c.rect(bx, y, 2, 2, GOLD_HI)
        c.rect(bx, y + h - 4, 4, 4, GOLD_DARK)
        c.rect(bx, y + h - 4, 2, 2, GOLD_MID)
    c.rect(x + w // 2 - 3, y + 4, 6, 5, GOLD_DARK)
    c.rect(x + w // 2 - 2, y + 5, 4, 3, GOLD_HI)
    c.put(x + w // 2, y + 6, B_DEEP)
    # Overflowing gold koban coins on top if abundant
    if open_coins:
        for cx_k, cy_k in ((x + 5, y - 2), (x + 10, y - 3), (x + 15, y - 2), (x + 8, y - 1), (x + 13, y - 1)):
            c.rect(cx_k, cy_k, 5, 2, GOLD_MID)
            c.rect(cx_k + 1, cy_k, 3, 1, hex_rgba("fff2b2"))


def _draw_cedar_log(c: Canvas, x: int, y: int) -> None:
    """Single seasoned cedar log end-on with warm concentric grain & bark."""
    c.blend_rect(x + 1, y + 8, 12, 2, (16, 10, 5, 80))
    # Bark body
    c.rect(x + 1, y, 12, 8, hex_rgba("6e4729"))
    c.rect(x, y + 1, 14, 6, hex_rgba("59381e"))
    c.rect(x + 2, y, 10, 2, hex_rgba("8c5d37"))
    # Pale golden sawn end-grain face
    c.rect(x + 2, y + 2, 10, 5, hex_rgba("d4ad74"))
    c.rect(x + 3, y + 2, 7, 3, hex_rgba("e8c790"))
    c.rect(x + 5, y + 3, 4, 2, hex_rgba("b58750"))
    c.put(x + 7, y + 4, hex_rgba("78522d"))


def _draw_iron_ingot(c: Canvas, x: int, y: int) -> None:
    """Chamfered trapezoidal forged steel/iron ingot (锻铁锭)."""
    c.blend_rect(x + 1, y + 8, 18, 2, (14, 10, 8, 85))
    c.rect(x + 2, y, 16, 2, hex_rgba("c5d4de"))       # top bevel catch-light
    c.rect(x + 1, y + 2, 18, 3, hex_rgba("8a9ba8"))    # upper face
    c.rect(x + 3, y + 2, 8, 1, hex_rgba("e1edf5"))     # specular metallic streak
    c.rect(x, y + 5, 20, 3, hex_rgba("546370"))        # lower shaded side
    c.rect(x + 1, y + 7, 18, 1, hex_rgba("36414a"))


def _draw_hide_roll(c: Canvas, x: int, y: int) -> None:
    """Rolled tanned leather pelt bound with cord (鞣制兽皮卷)."""
    c.blend_rect(x + 1, y + 11, 22, 2, (16, 10, 6, 82))
    c.rect(x + 1, y, 22, 11, hex_rgba("965e35"))
    c.rect(x + 2, y + 1, 20, 4, hex_rgba("bd7f4d"))
    c.rect(x + 3, y + 1, 16, 2, hex_rgba("d69d6b"))
    c.rect(x + 1, y + 8, 22, 3, hex_rgba("693f21"))
    # Cream fur-lined spiral end on right
    c.rect(x + 19, y + 2, 4, 7, hex_rgba("e3d1b3"))
    c.rect(x + 20, y + 3, 2, 5, hex_rgba("8c5630"))
    c.put(x + 21, y + 5, hex_rgba("4d2d16"))
    # Leather cinch strap & brass buckle
    c.rect(x + 9, y, 3, 11, hex_rgba("4a2b17"))
    c.rect(x + 9, y + 4, 3, 3, GOLD_MID)
    c.put(x + 10, y + 5, GOLD_HI)


def _draw_dust_phial(c: Canvas, x: int, y: int) -> None:
    """Glass apothecary jar glowing with indigo-violet crystal dust."""
    c.blend_rect(x + 1, y + 22, 12, 2, (14, 10, 8, 85))
    # Cork stopper & glass neck
    c.rect(x + 4, y, 6, 3, hex_rgba("b58a5b"))
    c.rect(x + 5, y, 3, 2, hex_rgba("d9b382"))
    c.rect(x + 3, y + 3, 8, 2, hex_rgba("c9d9eb"))
    # Glass vessel body
    c.rect(x + 1, y + 5, 12, 17, hex_rgba("3c4f82"))
    c.rect(x + 2, y + 6, 10, 15, hex_rgba("5c78c4"))
    # Glowing crystal dust settled in lower 3/4
    c.rect(x + 2, y + 10, 10, 11, hex_rgba("7898eb"))
    c.rect(x + 3, y + 12, 8, 7, hex_rgba("a6c2ff"))
    c.put(x + 5, y + 14, hex_rgba("eef4ff"))
    c.put(x + 9, y + 16, hex_rgba("dce8ff"))
    c.put(x + 7, y + 11, hex_rgba("eef4ff"))
    # Crisp vertical glass highlight on left shoulder
    c.rect(x + 2, y + 6, 1, 12, hex_rgba("e6f0ff"))
    c.rect(x + 1, y + 21, 12, 1, hex_rgba("283459"))


def _draw_ash_urn(c: Canvas, x: int, y: int) -> None:
    """Refined pale celadon & ivory sacred ash ceramic urn with crimson cord."""
    c.blend_rect(x + 2, y + 20, 14, 2, (16, 11, 7, 88))
    # Wood lid + finial
    c.rect(x + 5, y, 8, 2, B_DARK)
    c.rect(x + 7, y - 1, 4, 1, B_HI)
    # Rounded ceramic amphora silhouette
    rows = ((5, 8), (3, 12), (2, 14), (1, 16), (1, 16), (1, 16), (2, 14), (2, 14), (3, 12), (3, 12), (4, 10), (4, 10))
    for i, (dx, rw) in enumerate(rows):
        yy = y + 2 + i * 1
        c.rect(x + dx, yy, rw, 2, hex_rgba("ccc7ba"))
        c.rect(x + dx, yy, max(2, rw // 2), 2, hex_rgba("e6e1d5"))
        c.rect(x + dx + rw - 3, yy, 3, 2, hex_rgba("9c9689"))
    # Soft warm highlight on left belly
    c.rect(x + 3, y + 5, 3, 5, hex_rgba("faf6eb"))
    # Crimson silk seal cord tied around neck
    c.rect(x + 3, y + 4, 12, 2, VERM_MID)
    c.rect(x + 7, y + 5, 4, 3, VERM_HI)
    c.put(x + 8, y + 8, VERM_DARK)
    # Base ring
    c.rect(x + 4, y + 18, 10, 2, hex_rgba("878175"))


def _draw_amber_chunk(c: Canvas, x: int, y: int, w: int, h: int) -> None:
    """Warm translucent honey-amber resin crystal chunk."""
    c.blend_rect(x + 1, y + h, w - 2, 2, (16, 10, 5, 82))
    for dy in range(h):
        inset = 2 if dy < 2 else (1 if dy == 2 or dy == h - 1 else 0)
        for dx in range(inset, w - inset):
            nx = (dx - w * 0.42) / max(1.0, w * 0.5)
            ny = (dy - h * 0.42) / max(1.0, h * 0.5)
            d = math.sqrt(nx * nx + ny * ny)
            if d < 0.42:
                col = hex_rgba("ffe594")
            elif d < 0.72:
                col = hex_rgba("eb9d34")
            elif dy > h - 3:
                col = hex_rgba("7d410e")
            else:
                col = hex_rgba("b86718")
            c.put(x + dx, y + dy, col)
    c.rect(x + 3, y + 2, max(2, w // 4), 2, hex_rgba("fff7d1"))


def _draw_mithril_pedestal(c: Canvas, ox: int, oy: int, count: int) -> None:
    """Carved dark-slate celestial pedestal holding 0, 1, or 3 radiant mithril ingots."""
    px, py = ox + 16, oy + 36
    pw = 64
    # Ground shadow & carved 2-tier slate base
    c.blend_rect(px + 2, py + 7, pw - 4, 2, (10, 8, 8, 95))
    c.rect(px, py + 3, pw, 5, hex_rgba("3b424d"))
    c.rect(px + 1, py + 3, pw - 2, 2, hex_rgba("5e6878"))
    c.rect(px + 6, py, pw - 12, 4, hex_rgba("4c5563"))
    c.rect(px + 7, py, pw - 14, 1, hex_rgba("8290a3"))
    # Subtle rune inlay on front of pedestal
    c.rect(px + pw // 2 - 8, py + 5, 16, 1, hex_rgba("6394b5") if count > 0 else hex_rgba("596473"))
    if count <= 0:
        # Clean empty velvet cushion inset — ZERO floating grey box!
        c.rect(px + 14, py - 1, pw - 28, 2, hex_rgba("2a3240"))
        return
    # Radiant silver-azure mithril crystal ingots
    slots = [(ox + 38, py - 10)] if count == 1 else [(ox + 26, py - 10), (ox + 50, py - 10), (ox + 38, py - 21)]
    for ix, iy in slots:
        # Soft azure glow halo behind crystal
        c.ellipse_fill(ix + 10.0, iy + 5.0, 13.0, 8.0, (120, 200, 255, 36), True)
        # Faceted mithril bar
        c.rect(ix + 2, iy, 16, 2, hex_rgba("eefaff"))
        c.rect(ix + 1, iy + 2, 18, 4, hex_rgba("a3dcfa"))
        c.rect(ix + 3, iy + 2, 9, 2, hex_rgba("ffffff"))
        c.rect(ix, iy + 6, 20, 4, hex_rgba("528cb5"))
        c.rect(ix + 1, iy + 9, 18, 1, hex_rgba("2e5473"))


def build_storehouse_goods_atlas() -> None:
    CW, CH = 96, 48
    c = Canvas(CW * 3, CH * 8)

    for tier in range(3):
        ox = tier * CW
        # Row 0: Gold Senryobako chests
        oy = 0 * CH
        if tier == 0:
            _draw_senryobako(c, ox + 36, oy + 27, False)
        elif tier == 1:
            _draw_senryobako(c, ox + 21, oy + 27, False)
            _draw_senryobako(c, ox + 50, oy + 27, True)
        else:
            _draw_senryobako(c, ox + 11, oy + 27, True)
            _draw_senryobako(c, ox + 36, oy + 27, False)
            _draw_senryobako(c, ox + 61, oy + 27, True)
            _draw_senryobako(c, ox + 36, oy + 12, True)

        # Row 1: Seasoned Cedar Logs
        oy = 1 * CH
        counts = (2, 3, 4)[tier]
        row_specs = [(counts, oy + 35)]
        if tier >= 1:
            row_specs.append((counts - 1, oy + 27))
        if tier >= 2:
            row_specs.append((counts - 2, oy + 19))
        for n_logs, ly in row_specs:
            start_x = ox + (CW - n_logs * 15) // 2
            for i in range(n_logs):
                _draw_cedar_log(c, start_x + i * 15, ly)
        # Hemp rope tying middle bundle
        if tier >= 1:
            c.blend_rect(ox + 26, oy + 33, 44, 2, (208, 174, 114, 150))

        # Row 2: Forged Iron Ingots
        oy = 2 * CH
        icounts = (2, 3, 4)[tier]
        irows = [(icounts, oy + 35)]
        if tier >= 1:
            irows.append((icounts - 1, oy + 27))
        if tier >= 2:
            irows.append((icounts - 2, oy + 19))
        for n_ing, iy in irows:
            start_x = ox + (CW - n_ing * 21) // 2
            for i in range(n_ing):
                _draw_iron_ingot(c, start_x + i * 21, iy)

        # Row 3: Tanned Hide Rolls
        oy = 3 * CH
        if tier == 0:
            _draw_hide_roll(c, ox + 22, oy + 32)
            _draw_hide_roll(c, ox + 50, oy + 32)
        elif tier == 1:
            _draw_hide_roll(c, ox + 20, oy + 32)
            _draw_hide_roll(c, ox + 50, oy + 32)
            _draw_hide_roll(c, ox + 35, oy + 21)
        else:
            _draw_hide_roll(c, ox + 11, oy + 32)
            _draw_hide_roll(c, ox + 36, oy + 32)
            _draw_hide_roll(c, ox + 61, oy + 32)
            _draw_hide_roll(c, ox + 23, oy + 21)
            _draw_hide_roll(c, ox + 49, oy + 21)

        # Row 4: Crystal Dust Apothecary Phials
        oy = 4 * CH
        if tier == 0:
            _draw_dust_phial(c, ox + 31, oy + 21)
            _draw_dust_phial(c, ox + 51, oy + 21)
        elif tier == 1:
            for dx in (22, 41, 60):
                _draw_dust_phial(c, ox + dx, oy + 21)
        else:
            # Stepped dark cedar apothecary tray + 4 glowing phials
            c.rect(ox + 12, oy + 40, 72, 4, B_DARK)
            c.rect(ox + 13, oy + 40, 70, 1, B_HI)
            for dx in (16, 33, 50, 67):
                _draw_dust_phial(c, ox + dx, oy + 19)

        # Row 5: Sacred Ash Celadon Urns
        oy = 5 * CH
        if tier == 0:
            _draw_ash_urn(c, ox + 39, oy + 23)
        elif tier == 1:
            _draw_ash_urn(c, ox + 26, oy + 23)
            _draw_ash_urn(c, ox + 52, oy + 23)
        else:
            _draw_ash_urn(c, ox + 16, oy + 23)
            _draw_ash_urn(c, ox + 39, oy + 20)
            _draw_ash_urn(c, ox + 62, oy + 23)

        # Row 6: Amber Resin Chunks on Dark Cedar Tray
        oy = 6 * CH
        c.rect(ox + 16, oy + 39, 64, 5, B_DARK)
        c.rect(ox + 17, oy + 39, 62, 1, B_HI)
        c.rect(ox + 20, oy + 38, 56, 2, VERM_DARK)  # deep crimson cloth liner
        if tier == 0:
            _draw_amber_chunk(c, ox + 40, oy + 24, 16, 15)
        elif tier == 1:
            _draw_amber_chunk(c, ox + 28, oy + 25, 16, 14)
            _draw_amber_chunk(c, ox + 50, oy + 22, 18, 17)
        else:
            _draw_amber_chunk(c, ox + 21, oy + 26, 15, 13)
            _draw_amber_chunk(c, ox + 38, oy + 19, 20, 20)
            _draw_amber_chunk(c, ox + 60, oy + 25, 15, 14)

        # Row 7: Mithril Celestial Pedestal (Col 0 = empty pedestal, Col 1 = 1 ingot, Col 2 = 3 ingots)
        oy = 7 * CH
        _draw_mithril_pedestal(c, ox, oy, (0, 1, 3)[tier])

    c.save(CAMP_DIR / "storehouse" / "storehouse_goods_atlas.png")


# ==============================================================================
# 4. SHADED SUPPLY HANDCART & COURIER (48x36)
# ==============================================================================
def build_storehouse_handcart() -> None:
    c = Canvas(48, 36)
    # Soft floor shadow
    c.ellipse_fill(22.0, 32.5, 19.0, 2.4, (18, 11, 6, 90), True)
    # Wooden cart bed & slatted rails
    c.rect(14, 18, 22, 10, B_MID)
    c.rect(14, 18, 22, 2, B_HI)
    c.rect(14, 26, 22, 2, B_DARK)
    for sx in (17, 23, 29, 34):
        c.rect(sx, 19, 1, 7, B_DARK)
    # Push handles extending left toward courier
    c.rect(8, 20, 7, 2, B_HI)
    c.rect(8, 21, 7, 1, B_DARK)
    # Cargo: mini gold coffer + bundle of cedar logs
    c.rect(17, 11, 10, 7, hex_rgba("8f5c27"))
    c.rect(18, 11, 8, 2, hex_rgba("b57a3b"))
    c.rect(17, 11, 2, 2, GOLD_HI)
    c.rect(25, 11, 2, 2, GOLD_HI)
    c.rect(21, 14, 2, 2, GOLD_HI)
    c.rect(28, 13, 7, 5, hex_rgba("9c6a3e"))
    c.rect(29, 13, 5, 2, hex_rgba("d9b279"))
    # Spoked wooden wheels with iron rims
    for wx in (18, 30):
        c.circle_fill(wx, 29, 4, IRON_DARK)
        c.circle_fill(wx, 29, 3, B_MID)
        c.put(wx, 29, GOLD_MID)
        c.put(wx - 2, 29, B_DEEP)
        c.put(wx + 2, 29, B_DEEP)
        c.put(wx, 27, B_DEEP)
        c.put(wx, 31, B_DEEP)
    # Straw-hatted courier walking on left (facing right)
    # Legs & sandals
    c.rect(4, 25, 3, 7, IND_DEEP)
    c.rect(8, 26, 3, 6, IND_DARK)
    # Indigo haori tunic & sash
    c.rect(3, 16, 8, 10, IND_MID)
    c.rect(4, 16, 4, 8, IND_HI)
    c.rect(3, 22, 8, 2, hex_rgba("c9ab77"))
    # Arm reaching cart handle
    c.rect(9, 18, 4, 3, IND_MID)
    c.rect(12, 19, 2, 2, hex_rgba("e8c49e"))
    # Head & braided conical kasa straw hat
    c.rect(5, 12, 4, 4, hex_rgba("e8c49e"))
    c.rect(1, 10, 12, 2, hex_rgba("cca766"))
    c.rect(3, 8, 8, 2, hex_rgba("e0be7e"))
    c.rect(5, 7, 4, 1, hex_rgba("f2d79b"))
    c.save(CAMP_DIR / "storehouse" / "storehouse_handcart.png")


def main() -> None:
    for room in ("storehouse", "teahouse"):
        (CAMP_DIR / room).mkdir(parents=True, exist_ok=True)
    build_teahouse_interior()
    build_storehouse_interior()
    build_storehouse_goods_atlas()
    build_storehouse_handcart()
    print("ALL CAMP INTERIOR PIXEL ASSETS GENERATED.")


if __name__ == "__main__":
    main()
