#!/usr/bin/env python3
"""
Build & align complete 3-phase (launch / flight / impact) pixel-art projectile VFX
for all 43 projectile-firing roles (39 official ranged + 4 melee skill-shots),
clean baked-in detached projectiles from reworked [NEW] character attack frames,
and update data/expedition/projectile_art.json with calibrated weapon muzzle sockets.

Studio [ORIG] character PNGs and assets/characters/catalog.json are NEVER modified.
"""

import json
import math
import os
import re
from pathlib import Path
from PIL import Image, ImageDraw

WT = Path(__file__).resolve().parents[2]
CHARS = WT / "assets/characters"
PROJ_JSON = WT / "data/expedition/projectile_art.json"
BASIC_JSON = WT / "data/expedition/basic_attacks.json"
CATALOG_JSON = CHARS / "catalog.json"
GALLERY_JSON = CHARS / "gallery_catalog.json"


# ---------------------------------------------------------------------------
# Color & Pixel-Art Primitives (crisp 1px-outlined nearest-neighbor pixel art)
# ---------------------------------------------------------------------------

def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def mix(c1, c2, t: float):
    t = max(0.0, min(1.0, t))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
    )


def lighten(c, t: float):
    return mix(c, (255, 250, 238), t)


def darken(c, t: float):
    return mix(c, (26, 20, 18), t)


def ink_for(c) -> tuple[int, int, int, int]:
    d = mix(c, (28, 22, 18), 0.78)
    return (d[0], d[1], d[2], 255)


def rgba(c, a: int = 255) -> tuple[int, int, int, int]:
    return (c[0], c[1], c[2], max(0, min(255, int(a))))


def put(px, w, h, x, y, col):
    ix, iy = int(round(x)), int(round(y))
    if 0 <= ix < w and 0 <= iy < h:
        if len(col) == 3:
            col = (col[0], col[1], col[2], 255)
        if col[3] <= 0:
            return
        cur = px[ix, iy]
        if cur[3] == 0 or col[3] >= 250:
            px[ix, iy] = col
        else:
            a = col[3] / 255.0
            px[ix, iy] = (
                int(col[0] * a + cur[0] * (1.0 - a)),
                int(col[1] * a + cur[1] * (1.0 - a)),
                int(col[2] * a + cur[2] * (1.0 - a)),
                min(255, cur[3] + col[3]),
            )


def fill_disc(px, w, h, cx, cy, r, col):
    r2 = r * r
    for dy in range(int(-r) - 1, int(r) + 2):
        for dx in range(int(-r) - 1, int(r) + 2):
            if dx * dx + dy * dy <= r2:
                put(px, w, h, cx + dx, cy + dy, col)


def fill_ellipse(px, w, h, cx, cy, rx, ry, col):
    if rx <= 0 or ry <= 0:
        return
    for dy in range(int(-ry) - 1, int(ry) + 2):
        for dx in range(int(-rx) - 1, int(rx) + 2):
            if (dx / rx) ** 2 + (dy / ry) ** 2 <= 1.0:
                put(px, w, h, cx + dx, cy + dy, col)


def draw_ring(px, w, h, cx, cy, r_out, r_in, col):
    ro2, ri2 = r_out * r_out, r_in * r_in
    for dy in range(int(-r_out) - 1, int(r_out) + 2):
        for dx in range(int(-r_out) - 1, int(r_out) + 2):
            d2 = dx * dx + dy * dy
            if ri2 <= d2 <= ro2:
                put(px, w, h, cx + dx, cy + dy, col)


def draw_seg(px, w, h, x0, y0, x1, y1, col, thick=1):
    steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
    for i in range(steps + 1):
        t = i / steps
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t
        if thick <= 1:
            put(px, w, h, x, y, col)
        else:
            fill_disc(px, w, h, x, y, thick * 0.5, col)


def add_outline(im: Image.Image, outline_col: tuple[int, int, int, int], min_alpha=90) -> Image.Image:
    w, h = im.size
    src = im.load()
    out = im.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= min_alpha:
                continue
            touch = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= min_alpha:
                    touch = True
                    break
            if touch:
                dst[x, y] = outline_col
    return out


# ---------------------------------------------------------------------------
# LAUNCH VFX GENERATORS (4 frames, 48x48, crisp weapon/element flash)
# ---------------------------------------------------------------------------

def gen_launch_frames(kind: str, base_hex: str) -> list[Image.Image]:
    c = hex_rgb(base_hex)
    hi = lighten(c, 0.65)
    core = lighten(c, 0.88)
    lo = darken(c, 0.35)
    ink = ink_for(c)
    W = H = 48
    cx, cy = 24, 24
    frames = []

    for fi in range(4):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        t = fi / 3.0

        if kind == "bow_snap":
            # Crisp bowstring snap chevron + twin wind curls
            if fi == 0:
                draw_seg(px, W, H, cx - 3, cy - 6, cx + 1, cy, core, 1)
                draw_seg(px, W, H, cx - 3, cy + 6, cx + 1, cy, core, 1)
                fill_disc(px, W, H, cx + 1, cy, 2.2, core)
                draw_seg(px, W, H, cx + 2, cy, cx + 8, cy, hi, 1)
            elif fi == 1:
                draw_seg(px, W, H, cx - 2, cy - 8, cx + 4, cy - 2, hi, 1.4)
                draw_seg(px, W, H, cx - 2, cy + 8, cx + 4, cy + 2, hi, 1.4)
                draw_seg(px, W, H, cx + 3, cy, cx + 12, cy, core, 1.3)
                put(px, W, H, cx + 6, cy - 5, hi)
                put(px, W, H, cx + 6, cy + 5, hi)
            elif fi == 2:
                draw_seg(px, W, H, cx + 1, cy - 9, cx + 7, cy - 5, c, 1)
                draw_seg(px, W, H, cx + 1, cy + 9, cx + 7, cy + 5, c, 1)
                draw_seg(px, W, H, cx + 6, cy, cx + 13, cy, hi, 1)
                put(px, W, H, cx - 1, cy - 4, lo)
                put(px, W, H, cx - 1, cy + 4, lo)
            else:
                for dx, dy in [(6, -7), (10, -3), (12, 0), (10, 3), (6, 7)]:
                    put(px, W, H, cx + dx, cy + dy, rgba(hi, 190))

        elif kind == "gun_muzzle":
            # Directional black-powder muzzle cone + curling smoke ring
            smoke = mix((130, 122, 114), c, 0.25)
            smoke_lo = darken(smoke, 0.35)
            if fi == 0:
                # Blinding cone flare right out of barrel
                for x in range(0, 12):
                    half = max(1, int(round(1.5 + x * 0.42)))
                    for y in range(-half, half + 1):
                        col = core if abs(y) <= half * 0.45 and x < 8 else (hi if x < 10 else c)
                        put(px, W, H, cx + x, cy + y, col)
                fill_disc(px, W, H, cx + 1, cy, 3.0, core)
            elif fi == 1:
                # 3-prong blast + smoke ring
                draw_seg(px, W, H, cx, cy, cx + 14, cy, core, 2.2)
                draw_seg(px, W, H, cx + 1, cy - 1, cx + 11, cy - 6, hi, 1.6)
                draw_seg(px, W, H, cx + 1, cy + 1, cx + 11, cy + 6, hi, 1.6)
                fill_disc(px, W, H, cx + 3, cy - 5, 2.5, smoke)
                fill_disc(px, W, H, cx + 3, cy + 5, 2.5, smoke)
                put(px, W, H, cx + 15, cy - 3, core)
                put(px, W, H, cx + 14, cy + 4, hi)
            elif fi == 2:
                # Billowing smoke cloud + warm ember sparks
                for sx, sy, sr in [(4, -6, 3.2), (8, -2, 3.0), (5, 5, 3.2), (9, 3, 2.4)]:
                    fill_disc(px, W, H, cx + sx, cy + sy, sr, smoke)
                    fill_disc(px, W, H, cx + sx - 1, cy + sy - 1, sr * 0.55, lighten(smoke, 0.35))
                for sx, sy in [(13, -5), (15, 1), (12, 6), (7, 0)]:
                    put(px, W, H, cx + sx, cy + sy, hi)
            else:
                for sx, sy, sr in [(6, -8, 2.2), (11, -3, 2.0), (7, 7, 2.2), (12, 4, 1.6)]:
                    fill_disc(px, W, H, cx + sx, cy + sy, sr, rgba(smoke_lo, 175))
                put(px, W, H, cx + 15, cy - 4, rgba(c, 180))

        elif kind == "hand_toss":
            # Quick throw arc + wind flick
            if fi == 0:
                for a_deg in range(-75, 35, 8):
                    a = math.radians(a_deg)
                    put(px, W, H, cx + math.cos(a) * 6, cy + math.sin(a) * 7, core if a_deg > -25 else hi)
                    put(px, W, H, cx + math.cos(a) * 5, cy + math.sin(a) * 6, c)
            elif fi == 1:
                for a_deg in range(-55, 65, 7):
                    a = math.radians(a_deg)
                    r = 8.0 + (a_deg + 55) * 0.02
                    put(px, W, H, cx + math.cos(a) * r, cy + math.sin(a) * r, hi if a_deg > 0 else c)
                    put(px, W, H, cx + math.cos(a) * (r - 1.2), cy + math.sin(a) * (r - 1.2), core if a_deg > 10 else lo)
                draw_seg(px, W, H, cx + 6, cy, cx + 12, cy - 1, core, 1)
            elif fi == 2:
                for a_deg in range(-15, 80, 10):
                    a = math.radians(a_deg)
                    put(px, W, H, cx + math.cos(a) * 10, cy + math.sin(a) * 9, c)
                draw_seg(px, W, H, cx + 8, cy - 2, cx + 13, cy - 3, hi, 1)
                put(px, W, H, cx + 10, cy + 4, hi)
            else:
                for dx, dy in [(9, -5), (12, -1), (10, 4), (6, 8)]:
                    put(px, W, H, cx + dx, cy + dy, rgba(c, 170))

        elif kind == "fire_flare":
            # 4-tongue flame crown bursting forward
            hot = (255, 245, 200)
            mid = mix(c, (248, 138, 52), 0.5)
            deep = darken(mid, 0.38)
            if fi == 0:
                fill_disc(px, W, H, cx + 2, cy, 4.2, mid)
                fill_disc(px, W, H, cx + 2, cy, 2.4, hot)
                draw_seg(px, W, H, cx + 4, cy, cx + 10, cy, hot, 1.3)
            elif fi == 1:
                fill_disc(px, W, H, cx + 3, cy, 5.5, deep)
                fill_disc(px, W, H, cx + 4, cy, 4.0, mid)
                fill_disc(px, W, H, cx + 4, cy, 2.0, hot)
                for ang, ln in [(-0.7, 10), (-0.2, 13), (0.25, 12), (0.75, 9)]:
                    draw_seg(px, W, H, cx + 3, cy, cx + 3 + math.cos(ang) * ln, cy + math.sin(ang) * ln, mid, 1.5)
                    draw_seg(px, W, H, cx + 3, cy, cx + 3 + math.cos(ang) * (ln * 0.6), cy + math.sin(ang) * (ln * 0.6), hot, 1.0)
            elif fi == 2:
                draw_ring(px, W, H, cx + 5, cy, 8.2, 5.2, mid)
                draw_ring(px, W, H, cx + 5, cy, 6.2, 4.6, hot)
                for sx, sy in [(13, -5), (15, 0), (13, 5), (9, -8), (9, 8)]:
                    fill_disc(px, W, H, cx + sx, cy + sy, 1.1, hot)
            else:
                for sx, sy in [(7, -9), (12, -6), (15, -1), (13, 5), (8, 8), (4, -4)]:
                    put(px, W, H, cx + sx, cy + sy, mid)
                    put(px, W, H, cx + sx + 1, cy + sy - 1, rgba(deep, 175))

        elif kind == "frost_ring":
            ice_hi = lighten(c, 0.72)
            if fi == 0:
                fill_disc(px, W, H, cx + 2, cy, 3.0, core)
                for k in range(6):
                    a = k * math.pi / 3.0
                    draw_seg(px, W, H, cx + 2, cy, cx + 2 + math.cos(a) * 7, cy + math.sin(a) * 7, ice_hi, 1)
            elif fi == 1:
                draw_ring(px, W, H, cx + 2, cy, 7.5, 5.5, c)
                for k in range(6):
                    a = k * math.pi / 3.0 + 0.25
                    draw_seg(px, W, H, cx + 2 + math.cos(a) * 3, cy + math.sin(a) * 3,
                             cx + 2 + math.cos(a) * 11, cy + math.sin(a) * 11, ice_hi, 1.3)
                fill_disc(px, W, H, cx + 2, cy, 2.0, core)
            elif fi == 2:
                for k in range(6):
                    a = k * math.pi / 3.0 + 0.5
                    rx, ry = cx + 2 + math.cos(a) * 10, cy + math.sin(a) * 10
                    fill_disc(px, W, H, rx, ry, 1.5, ice_hi)
                    put(px, W, H, rx, ry, core)
            else:
                for k in range(6):
                    a = k * math.pi / 3.0 + 0.7
                    put(px, W, H, cx + 2 + math.cos(a) * 12, cy + math.sin(a) * 12, rgba(c, 190))

        elif kind == "lightning_spark":
            if fi == 0:
                fill_disc(px, W, H, cx + 2, cy, 3.2, core)
                draw_seg(px, W, H, cx + 2, cy, cx + 7, cy - 3, hi, 1.2)
                draw_seg(px, W, H, cx + 7, cy - 3, cx + 11, cy - 1, core, 1)
                draw_seg(px, W, H, cx + 2, cy, cx + 8, cy + 4, hi, 1.2)
            elif fi == 1:
                fill_disc(px, W, H, cx + 2, cy, 2.4, core)
                # 3 jagged lightning forks
                for pts in [
                    [(2, 0), (6, -4), (10, -2), (15, -6)],
                    [(2, 0), (7, 1), (11, -1), (16, 1)],
                    [(2, 0), (6, 4), (9, 3), (14, 7)],
                ]:
                    for i in range(len(pts) - 1):
                        draw_seg(px, W, H, cx + pts[i][0], cy + pts[i][1], cx + pts[i+1][0], cy + pts[i+1][1], core if i < 2 else hi, 1.2 if i == 0 else 1)
            elif fi == 2:
                for pts in [
                    [(5, -6), (9, -4), (14, -7)],
                    [(6, 5), (10, 4), (15, 7)],
                    [(8, 0), (13, 1)],
                ]:
                    for i in range(len(pts) - 1):
                        draw_seg(px, W, H, cx + pts[i][0], cy + pts[i][1], cx + pts[i+1][0], cy + pts[i+1][1], hi, 1)
            else:
                for dx, dy in [(11, -7), (15, -2), (14, 5), (9, 7)]:
                    put(px, W, H, cx + dx, cy + dy, core)

        elif kind == "water_cast":
            if fi == 0:
                fill_disc(px, W, H, cx + 2, cy, 4.0, c)
                fill_disc(px, W, H, cx + 3, cy - 1, 2.0, core)
            elif fi == 1:
                for a_deg in range(-65, 70, 9):
                    a = math.radians(a_deg)
                    r = 7.5 + abs(a_deg) * 0.03
                    fill_disc(px, W, H, cx + 2 + math.cos(a) * r, cy + math.sin(a) * r, 1.4, c)
                    put(px, W, H, cx + 2 + math.cos(a) * (r + 1), cy + math.sin(a) * (r + 1), hi)
                fill_disc(px, W, H, cx + 9, cy, 2.0, core)
            elif fi == 2:
                for ang, dist in [(-0.9, 10), (-0.4, 12), (0.0, 13), (0.45, 12), (0.9, 10)]:
                    fill_disc(px, W, H, cx + 2 + math.cos(ang) * dist, cy + math.sin(ang) * dist, 1.3, hi if dist > 11 else c)
            else:
                for ang, dist in [(-0.85, 12), (-0.3, 14), (0.35, 14), (0.85, 12)]:
                    put(px, W, H, cx + 2 + math.cos(ang) * dist, cy + math.sin(ang) * dist, rgba(hi, 195))

        else:  # arcane_bloom (gold / rune / void / clock / spore / lure / gear)
            if fi == 0:
                fill_disc(px, W, H, cx, cy, 3.6, c)
                fill_disc(px, W, H, cx, cy, 2.0, core)
                for k in range(4):
                    a = k * math.pi / 2.0
                    draw_seg(px, W, H, cx, cy, cx + math.cos(a) * 7, cy + math.sin(a) * 7, hi, 1)
            elif fi == 1:
                draw_ring(px, W, H, cx, cy, 8.0, 5.8, c)
                draw_ring(px, W, H, cx, cy, 6.4, 5.4, core)
                for k in range(4):
                    a = k * math.pi / 2.0 + math.pi / 4.0
                    draw_seg(px, W, H, cx + math.cos(a) * 5, cy + math.sin(a) * 5,
                             cx + math.cos(a) * 11, cy + math.sin(a) * 11, hi, 1.2)
            elif fi == 2:
                draw_ring(px, W, H, cx, cy, 10.5, 8.8, hi)
                for k in range(4):
                    a = k * math.pi / 2.0 + 0.35
                    fill_disc(px, W, H, cx + math.cos(a) * 11, cy + math.sin(a) * 11, 1.3, core)
            else:
                for k in range(8):
                    a = k * math.pi / 4.0 + 0.2
                    put(px, W, H, cx + math.cos(a) * 12, cy + math.sin(a) * 12, rgba(hi, 190))

        frames.append(add_outline(im, ink, min_alpha=120))
    return frames


# ---------------------------------------------------------------------------
# FLIGHT VFX GENERATORS (6 frames, 48x48 or 64x48, exact 1:1 weapon scale)
# ---------------------------------------------------------------------------

def gen_flight_frames(kind: str, base_hex: str) -> list[Image.Image]:
    c = hex_rgb(base_hex)
    hi = lighten(c, 0.58)
    core = lighten(c, 0.85)
    lo = darken(c, 0.36)
    ink = ink_for(c)
    W, H = 48, 48
    cx, cy = 24, 24
    frames = []

    for fi in range(6):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        phase = fi * math.tau / 6.0

        if kind == "trap_flight":
            # Spinning folded iron bear-trap (~15x12px)
            ang = phase
            iron = (138, 134, 126)
            iron_hi = (206, 200, 188)
            iron_lo = (78, 72, 66)
            # Central hinged plate + jagged teeth rotated
            for u in range(-6, 7):
                for v in range(-3, 4):
                    if abs(u) + abs(v) * 1.1 <= 7.2:
                        rx = cx + u * math.cos(ang) - v * math.sin(ang)
                        ry = cy + u * math.sin(ang) + v * math.cos(ang)
                        col = iron_hi if (v <= -1 or (abs(u) in (3, 5) and abs(v) == 2)) else (iron_lo if v >= 2 else iron)
                        put(px, W, H, rx, ry, col)
            # Central spring rivet
            fill_disc(px, W, H, cx, cy, 1.5, c)
            put(px, W, H, cx, cy, hi)

        elif kind == "gold_orb":
            # ZenMaster radiant Buddhist dharma seal orb (~16x16px)
            fill_disc(px, W, H, cx, cy, 5.5, lo)
            fill_disc(px, W, H, cx, cy, 4.4, c)
            fill_disc(px, W, H, cx - 1, cy - 1, 2.4, core)
            draw_ring(px, W, H, cx, cy, 7.2, 5.8, hi)
            # 3 orbiting gold prayer beads
            for k in range(3):
                a = phase + k * math.tau / 3.0
                bx, by = cx + math.cos(a) * 7.2, cy + math.sin(a) * 7.2
                fill_disc(px, W, H, bx, by, 1.4, core if k == fi % 3 else hi)

        elif kind == "time_orb":
            # Chronomancer jade-gold hourglass chronosphere (~16x16px)
            gold = (224, 192, 114)
            draw_ring(px, W, H, cx, cy, 7.2, 5.4, gold)
            fill_disc(px, W, H, cx, cy, 5.0, lo)
            fill_disc(px, W, H, cx, cy, 3.8, c)
            # Rotating clock hands inside
            a1 = phase
            a2 = -phase * 0.5
            draw_seg(px, W, H, cx, cy, cx + math.cos(a1) * 4.5, cy + math.sin(a1) * 4.5, core, 1)
            draw_seg(px, W, H, cx, cy, cx + math.cos(a2) * 3.2, cy + math.sin(a2) * 3.2, gold, 1)
            for k in range(4):
                a = k * math.pi / 2.0 + phase * 0.5
                put(px, W, H, cx + math.cos(a) * 7.8, cy + math.sin(a) * 7.8, core)

        elif kind == "arcane_orb":
            # Archon violet star-rune orb (~18x18px)
            fill_disc(px, W, H, cx, cy, 6.2, lo)
            fill_disc(px, W, H, cx, cy, 4.8, c)
            fill_disc(px, W, H, cx - 1, cy - 1, 2.5, core)
            # Rotating 4-point star flare
            for k in range(4):
                a = phase * 0.5 + k * math.pi / 2.0
                draw_seg(px, W, H, cx + math.cos(a) * 3, cy + math.sin(a) * 3,
                         cx + math.cos(a) * 8.5, cy + math.sin(a) * 8.5, hi if k % 2 == 0 else core, 1.2)
            # Trailing arcane sparks
            for k in range(2):
                sx = cx - 8 - (fi + k * 3) % 5
                sy = cy + math.sin(phase + k * 2.5) * 4.0
                put(px, W, H, sx, sy, hi)

        elif kind == "sorcerer_bolt":
            # Sorcerer magenta-violet comet-tailed arcane bolt (~22x12px)
            fill_ellipse(px, W, H, cx + 4, cy, 5.5, 4.0, c)
            fill_ellipse(px, W, H, cx + 5, cy, 3.5, 2.4, hi)
            fill_disc(px, W, H, cx + 6, cy, 1.8, core)
            # Pointed comet head
            draw_seg(px, W, H, cx + 5, cy, cx + 11, cy, core, 1.4)
            # Waving twin arcane ribbon tail
            for dx in range(1, 13):
                wy = math.sin(phase + dx * 0.55) * (1.2 + dx * 0.14)
                col = hi if dx < 5 else (c if dx < 9 else lo)
                put(px, W, H, cx + 2 - dx, cy + wy, col)
                if dx < 9:
                    put(px, W, H, cx + 2 - dx, cy - wy * 0.7, lo)

        elif kind == "hex_flame":
            # Warlock plum-amber cursed flame-wisp (~22x14px)
            amber = (242, 168, 76)
            fill_ellipse(px, W, H, cx + 3, cy, 5.5, 4.5, lo)
            fill_ellipse(px, W, H, cx + 4, cy, 4.0, 3.2, c)
            fill_disc(px, W, H, cx + 5, cy, 2.2, amber)
            put(px, W, H, cx + 6, cy - 1, core)
            # Flickering flame tongues trailing left
            for i in range(3):
                ty = (i - 1) * 2.6 + math.sin(phase + i * 2.1) * 1.4
                ln = 7 + (fi + i * 2) % 5
                draw_seg(px, W, H, cx + 1, cy + ty * 0.5, cx + 1 - ln, cy + ty, c if i == 1 else lo, 1.5 if i == 1 else 1.0)
                put(px, W, H, cx - ln - 1, cy + ty, amber if i == 1 else hi)

        elif kind == "soul_bolt":
            # Necromancer ghostly jade skull-wisp bolt (~22x13px)
            fill_ellipse(px, W, H, cx + 4, cy, 5.0, 4.4, c)
            fill_ellipse(px, W, H, cx + 5, cy - 1, 3.4, 2.8, hi)
            # Tiny spectral skull eyes (dark ink dots)
            put(px, W, H, cx + 6, cy - 1, ink)
            put(px, W, H, cx + 8, cy - 1, ink)
            put(px, W, H, cx + 7, cy + 1, core)
            # Trailing ectoplasm ribbons
            for dx in range(1, 13):
                wy = math.sin(phase + dx * 0.6) * (1.8 + dx * 0.1)
                put(px, W, H, cx + 1 - dx, cy + wy, hi if dx < 6 else lo)
                if dx % 2 == 0 and dx < 10:
                    put(px, W, H, cx + 1 - dx, cy - wy * 0.6, c)

        elif kind == "spark_bolt":
            # Electromancer crackling jagged cyan-white lightning bolt (~26x12px)
            pts = [
                (cx - 12, cy + math.sin(phase) * 2.0),
                (cx - 7, cy - 3.0 if fi % 2 == 0 else cy + 3.0),
                (cx - 2, cy + 2.5 if fi % 2 == 0 else cy - 2.5),
                (cx + 3, cy - 2.2 if fi % 2 == 0 else cy + 2.2),
                (cx + 8, cy + 1.5 if fi % 2 == 0 else cy - 1.5),
                (cx + 12, cy),
            ]
            for i in range(len(pts) - 1):
                draw_seg(px, W, H, pts[i][0], pts[i][1], pts[i+1][0], pts[i+1][1], c, 2.6)
                draw_seg(px, W, H, pts[i][0], pts[i][1], pts[i+1][0], pts[i+1][1], core, 1.1)
            # Side crackle fork
            fx, fy = pts[3]
            draw_seg(px, W, H, fx, fy, fx + 4, fy + (-5 if fi % 2 == 0 else 5), hi, 1)
            fill_disc(px, W, H, cx + 11, cy, 2.0, core)

        elif kind == "flame_jet":
            # Pyromaniac roaring pressurized flame-jet (~26x14px)
            hot = (255, 246, 198)
            orange = (244, 128, 44)
            red = (186, 62, 34)
            fill_ellipse(px, W, H, cx + 5, cy, 6.5, 5.2, red)
            fill_ellipse(px, W, H, cx + 6, cy, 4.8, 3.8, orange)
            fill_ellipse(px, W, H, cx + 7, cy, 2.8, 2.0, hot)
            for dx in range(1, 15):
                wy = math.sin(phase + dx * 0.5) * (1.2 + dx * 0.14)
                r = max(0.8, 3.4 - dx * 0.18)
                col = orange if dx < 6 else (red if dx < 11 else darken(red, 0.25))
                fill_disc(px, W, H, cx + 2 - dx, cy + wy, r, col)
                if dx < 5:
                    put(px, W, H, cx + 3 - dx, cy + wy * 0.5, hot)

        elif kind == "gas_canister":
            # Toxicologist spinning brass-olive gas canister venting fumes (~15x15px)
            brass = (182, 150, 92)
            ang = phase
            for u in range(-4, 5):
                for v in range(-3, 4):
                    rx = cx + u * math.cos(ang) - v * math.sin(ang)
                    ry = cy + u * math.sin(ang) + v * math.cos(ang)
                    col = brass if abs(u) >= 3 else (hi if v < 0 else (lo if v > 1 else c))
                    put(px, W, H, rx, ry, col)
            # Venting green gas puffs trailing behind
            for k in range(2):
                px_g = cx - 6 - (fi + k * 2) % 4
                py_g = cy + math.sin(phase + k * 3.0) * 3.0
                fill_disc(px, W, H, px_g, py_g, 1.8 - k * 0.4, hi if k == 0 else c)

        elif kind == "sonic_wave":
            # Siren iridescent harmonic triple crescent wave (~18x22px)
            for layer, (rad, col, off) in enumerate([(8.5, hi, 3), (6.5, c, 0), (4.5, lo, -3)]):
                shift = math.sin(phase + layer * 1.1) * 1.2
                for a_deg in range(-62, 63, 6):
                    a = math.radians(a_deg)
                    x = cx + off + shift + math.cos(a) * rad
                    y = cy + math.sin(a) * rad * 1.2
                    put(px, W, H, x, y, core if (layer == 0 and abs(a_deg) < 25) else col)
                    put(px, W, H, x - 1, y, col)

        elif kind == "ink_glob":
            # Krakenspawn dark plum-violet dripping ink glob (~18x13px)
            wob = math.sin(phase) * 0.9
            fill_ellipse(px, W, H, cx + 2, cy, 5.6 + wob * 0.4, 4.4 - wob * 0.3, lo)
            fill_ellipse(px, W, H, cx + 3, cy - 1, 3.8, 2.8, c)
            put(px, W, H, cx + 5, cy - 2, hi)
            put(px, W, H, cx + 4, cy - 2, core)
            # Dripping ink tail droplets
            for k in range(3):
                dx = cx - 4 - k * 3 - (fi % 2)
                dy = cy + math.sin(phase + k * 1.8) * 2.2
                fill_disc(px, W, H, dx, dy, max(0.8, 2.2 - k * 0.55), c if k == 0 else lo)

        elif kind == "water_lance":
            # TideCaller surging seafoam-teal water lance (~26x12px)
            foam = (232, 248, 246)
            for dx in range(-11, 13):
                half = max(0.7, (1.0 - abs(dx - 3) / 15.0) * 4.4)
                wy = math.sin(phase + dx * 0.45) * 1.1
                for dy in range(int(-half) - 1, int(half) + 2):
                    if abs(dy) <= half:
                        col = foam if (dx > 6 or dy < -half * 0.5) else (hi if dy <= 0 else (c if dy < half * 0.6 else lo))
                        put(px, W, H, cx + dx, cy + dy + wy, col)
            # Spray droplets
            put(px, W, H, cx - 10, cy - 4 + (fi % 2), foam)
            put(px, W, H, cx - 6, cy + 5 - (fi % 2), hi)

        elif kind == "lure_orb":
            # AnglerCultist glowing chartreuse deep-sea lantern orb (~16x14px)
            pulse = math.sin(phase) * 0.7
            fill_disc(px, W, H, cx + 1, cy, 5.2 + pulse, lo)
            fill_disc(px, W, H, cx + 1, cy, 3.8 + pulse * 0.6, c)
            fill_disc(px, W, H, cx + 2, cy - 1, 2.0, core)
            # Glowing angler filaments trailing behind
            for sgn in (-1, 1):
                for dx in range(1, 8):
                    fy = sgn * (2.5 + dx * 0.3) + math.sin(phase + dx * 0.7) * 1.0
                    put(px, W, H, cx - 2 - dx, cy + fy, hi if dx < 4 else c)

        elif kind == "frost_shard":
            # Lich jagged ice-blue crystal spear (~26x11px)
            for dx in range(-11, 13):
                half = 4.0 * (1.0 - (dx - 2) / 11.0) if dx >= 2 else 4.0 * (1.0 + (dx - 2) / 14.0)
                half = max(0.0, half)
                for dy in range(int(-half) - 1, int(half) + 2):
                    if abs(dy) <= half:
                        glint = ((dx + fi * 4) % 9) < 2
                        col = core if (glint or dy < -half * 0.45) else (hi if dy <= 0 else (c if dy < half * 0.55 else lo))
                        put(px, W, H, cx + dx, cy + dy, col)
            # Trailing ice sparkles
            for k in range(2):
                sx = cx - 10 - (fi + k * 3) % 4
                sy = cy + (-3 if k == 0 else 3)
                put(px, W, H, sx, sy, core)

        elif kind == "spore_cluster":
            # BogHag pulsing mossy toxic spore cluster (~17x16px)
            blobs = [
                (2, 0, 4.0, c), (-3, -3, 3.0, lo), (-2, 4, 2.8, c),
                (5, -3, 2.4, hi), (4, 4, 2.4, lo),
            ]
            for bx, by, br, bcol in blobs:
                ox = bx + math.cos(phase + bx) * 0.8
                oy = by + math.sin(phase + by) * 0.8
                fill_disc(px, W, H, cx + ox, cy + oy, br, bcol)
                put(px, W, H, cx + ox - 1, cy + oy - 1, hi)
            # Floating pollen dots
            for k in range(3):
                a = phase + k * 2.1
                put(px, W, H, cx + math.cos(a) * 8.0, cy + math.sin(a) * 7.0, core if k == 0 else hi)

        elif kind == "gear_orb":
            # ClockworkKing spinning brass 8-tooth saw-gear (~18x18px)
            brass = (224, 174, 92)
            copper = (176, 108, 56)
            fill_disc(px, W, H, cx, cy, 5.5, brass)
            draw_ring(px, W, H, cx, cy, 6.2, 4.6, copper)
            fill_disc(px, W, H, cx, cy, 2.2, core)
            # 8 rotating gear teeth
            for k in range(8):
                a = phase * 0.5 + k * math.pi / 4.0
                tx = cx + math.cos(a) * 7.4
                ty = cy + math.sin(a) * 7.4
                fill_disc(px, W, H, tx, ty, 1.4, lighten(brass, 0.35) if k % 2 == 0 else brass)

        elif kind == "seal_flight":
            # Inquisitor spinning sacred gold judgment seal disk (~18x18px)
            draw_ring(px, W, H, cx, cy, 7.6, 5.6, c)
            draw_ring(px, W, H, cx, cy, 6.0, 5.0, core)
            fill_disc(px, W, H, cx, cy, 3.0, lo)
            # Cross/rune spokes rotating
            for k in range(4):
                a = phase * 0.5 + k * math.pi / 2.0
                draw_seg(px, W, H, cx + math.cos(a) * 2.0, cy + math.sin(a) * 2.0,
                         cx + math.cos(a) * 7.2, cy + math.sin(a) * 7.2, core, 1.1)

        frames.append(add_outline(im, ink, min_alpha=120))
    return frames


# ---------------------------------------------------------------------------
# UPGRADE 7 STATIC 1-FRAME FLIGHT SPRITES TO ANIMATED 4-6 FRAMES
# ---------------------------------------------------------------------------

def upgrade_static_flight(src_png: Path, style: str, base_hex: str, n_frames: int) -> list[Image.Image]:
    base = Image.open(src_png).convert("RGBA")
    w, h = base.size
    bb = base.getbbox()
    if not bb:
        return [base]
    cx = (bb[0] + bb[2]) / 2.0
    cy = (bb[1] + bb[3]) / 2.0
    c = hex_rgb(base_hex)
    hi = lighten(c, 0.62)
    core = lighten(c, 0.88)
    ink = ink_for(c)
    frames = []

    if style == "bottle_spin":
        # Rotate the original green potion flask smoothly + slosh sparkle inside!
        crop = base.crop((max(0, bb[0] - 2), max(0, bb[1] - 2), min(w, bb[2] + 2), min(h, bb[3] + 2)))
        for fi in range(n_frames):
            im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            ang = -(fi * 360.0 / n_frames)
            rot = crop.rotate(ang, resample=Image.NEAREST, expand=True)
            ox = int(round(cx - rot.width / 2.0))
            oy = int(round(cy - rot.height / 2.0))
            im.alpha_composite(rot, (ox, oy))
            px = im.load()
            # Glowing bubble droplet trailing
            bx = bb[0] - 2 - (fi % 3) * 2
            by = cy + math.sin(fi * 1.2) * 3.0
            fill_disc(px, w, h, bx, by, 1.2, hi)
            put(px, w, h, bx, by, core)
            frames.append(im)
        return frames

    if style == "shell_fuse":
        # Keep original iron cannonball + sizzling animated fuse spark & rolling gleam!
        for fi in range(n_frames):
            im = base.copy()
            px = im.load()
            # Rolling metallic highlight on upper-left of shell
            hx = bb[0] + 3 + (fi % 2)
            hy = bb[1] + 3 + ((fi // 2) % 2)
            put(px, w, h, hx, hy, (210, 206, 198, 255))
            # Sizzling sparks at top/back of cannonball
            sx = bb[0] + 1
            sy = bb[1] - 1
            for k in range(3):
                a = math.radians(125 + k * 42 + fi * 28)
                dist = 2.0 + ((fi + k) % 3) * 1.6
                put(px, w, h, sx + math.cos(a) * dist, sy + math.sin(a) * dist,
                    (255, 245, 190, 255) if (fi + k) % 2 == 0 else (244, 146, 56, 255))
            # Small drifting smoke dot behind shell
            put(px, w, h, bb[0] - 3 - fi, cy + (fi % 2) - 1, (148, 138, 128, 210))
            put(px, w, h, bb[0] - 2 - fi, cy + (fi % 2), (108, 100, 94, 190))
            frames.append(im)
        return frames

    # Arrow / Bolt / SniperBolt / Dart: preserve exact original sprite + animated glint + fletch/wake shimmer!
    for fi in range(n_frames):
        im = base.copy()
        px = im.load()
        span = max(4, bb[2] - bb[0])
        # Traveling specular glint along shaft toward tip
        gx = int(bb[0] + span * (0.28 + 0.58 * (fi / max(1, n_frames - 1))))
        for dy in range(-1, 2):
            yy = int(round(cy)) + dy
            if 0 <= gx < w and 0 <= yy < h and px[gx, yy][3] > 180:
                px[gx, yy] = rgba(core, 255)
        # Subtle trailing air/fletch/toxic shimmer behind tail
        tx = bb[0] - 1
        if style == "wind_arrow":
            for k in range(2):
                wy = cy + (-2 if k == 0 else 2) + math.sin(fi * 1.6 + k * 2.5) * 1.0
                draw_seg(px, w, h, tx - 1 - fi, wy, tx - 5 - fi, wy, hi if k == 0 else c, 1)
        elif style == "sniper_bolt":
            draw_seg(px, w, h, tx, cy, tx - 5 - (fi % 3) * 2, cy, core, 1)
            put(px, w, h, bb[2], cy, core)
            put(px, w, h, bb[2] - 1, cy - 1 if fi % 2 == 0 else cy + 1, hi)
        elif style == "poison_dart":
            # Emerald poison gleam at tip + tiny droplet behind
            put(px, w, h, bb[2] - 1, cy, core)
            put(px, w, h, bb[2] - 2, cy, hi)
            put(px, w, h, tx - 1 - fi, cy + (1 if fi % 2 == 0 else -1), hi)
        else:
            # Classic arrow / heavy crossbow bolt air streak
            draw_seg(px, w, h, tx - 1, cy, tx - 3 - (fi % 3), cy, rgba(hi, 220), 1)
            if fi % 2 == 1:
                put(px, w, h, bb[2] - 1, cy, core)
        frames.append(im)
    return frames


# ---------------------------------------------------------------------------
# IMPACT VFX GENERATORS (6 frames, 48x48 or 64x64, crisp 1:1 burst/shatter)
# ---------------------------------------------------------------------------

def gen_impact_frames(kind: str, base_hex: str) -> list[Image.Image]:
    c = hex_rgb(base_hex)
    hi = lighten(c, 0.62)
    core = lighten(c, 0.88)
    lo = darken(c, 0.38)
    ink = ink_for(c)
    W = H = 64 if kind in ("bomb_blast", "spore_burst", "gold_mandala", "void_shatter", "hex_burst") else 48
    cx, cy = W // 2, H // 2
    frames = []

    for fi in range(6):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        t = fi / 5.0

        if kind == "arrow_hit":
            # Crisp directional impact spark + wood/iron splinter rays
            if fi == 0:
                fill_disc(px, W, H, cx, cy, 3.2, core)
                for ang in (-0.9, -0.35, 0.35, 0.9):
                    draw_seg(px, W, H, cx, cy, cx - math.cos(ang) * 7, cy + math.sin(ang) * 7, hi, 1.3)
            elif fi == 1:
                fill_disc(px, W, H, cx, cy, 2.5, core)
                for ang, ln in [(-1.2, 10), (-0.55, 12), (0.0, 9), (0.55, 12), (1.2, 10)]:
                    draw_seg(px, W, H, cx - math.cos(ang) * 2, cy + math.sin(ang) * 2,
                             cx - math.cos(ang) * ln, cy + math.sin(ang) * ln, hi if abs(ang) < 0.8 else c, 1.3)
            elif fi == 2:
                draw_ring(px, W, H, cx, cy, 7.5, 6.0, hi)
                for ang, ln in [(-1.1, 13), (-0.45, 15), (0.45, 15), (1.1, 13)]:
                    draw_seg(px, W, H, cx - math.cos(ang) * 6, cy + math.sin(ang) * 6,
                             cx - math.cos(ang) * ln, cy + math.sin(ang) * ln, c, 1.2)
            elif fi == 3:
                for ang, ln in [(-1.15, 15), (-0.5, 17), (0.5, 17), (1.15, 15)]:
                    draw_seg(px, W, H, cx - math.cos(ang) * 10, cy + math.sin(ang) * 10,
                             cx - math.cos(ang) * ln, cy + math.sin(ang) * ln, lo, 1.0)
            elif fi == 4:
                for ang, dist in [(-1.1, 16), (-0.4, 18), (0.4, 18), (1.1, 16)]:
                    put(px, W, H, cx - math.cos(ang) * dist, cy + math.sin(ang) * dist, c)
            else:
                for ang, dist in [(-0.8, 17), (0.8, 17)]:
                    put(px, W, H, cx - math.cos(ang) * dist, cy + math.sin(ang) * dist, rgba(lo, 170))

        elif kind == "slash_impact":
            # Crisp X-cross steel/spectral slash impact (Skirmisher / BladeCaller)
            span = 6 + fi * 2.8
            if fi <= 2:
                draw_seg(px, W, H, cx - span, cy - span * 0.75, cx + span, cy + span * 0.75, core if fi < 2 else hi, 2.2 - fi * 0.4)
                draw_seg(px, W, H, cx - span * 0.7, cy + span * 0.7, cx + span * 0.7, cy - span * 0.7, hi if fi < 2 else c, 1.6 - fi * 0.3)
                if fi == 0:
                    fill_disc(px, W, H, cx, cy, 3.5, core)
            elif fi <= 4:
                for sgn in (-1, 1):
                    draw_seg(px, W, H, cx + sgn * 5, cy + sgn * 4, cx + sgn * span, cy + sgn * span * 0.75, c, 1.2)
                    draw_seg(px, W, H, cx + sgn * 4, cy - sgn * 4, cx + sgn * span * 0.7, cy - sgn * span * 0.7, lo, 1.0)
            else:
                for dx, dy in [(-13, -9), (13, 9), (-10, 10), (10, -10)]:
                    put(px, W, H, cx + dx, cy + dy, rgba(hi, 180))

        elif kind == "gold_mandala":
            # ZenMaster radiant golden dharma lotus ring burst
            r = 5.0 + t * 18.0
            if fi < 4:
                draw_ring(px, W, H, cx, cy, r + 2.2, max(1.0, r - 0.8), core if fi < 2 else c)
            if fi < 3:
                fill_disc(px, W, H, cx, cy, max(1.5, 6.0 - fi * 1.8), core)
            for k in range(8):
                a = k * math.pi / 4.0 + fi * 0.15
                d0 = max(2.0, r - 3.0)
                d1 = r + 5.0 - fi * 0.4
                if fi < 5:
                    draw_seg(px, W, H, cx + math.cos(a) * d0, cy + math.sin(a) * d0,
                             cx + math.cos(a) * d1, cy + math.sin(a) * d1, hi if k % 2 == 0 else c, 1.5 if fi < 3 else 1.0)
                else:
                    put(px, W, H, cx + math.cos(a) * (r + 2), cy + math.sin(a) * (r + 2), rgba(hi, 180))

        elif kind == "void_shatter":
            # Arcane / Star / Void rune crystal burst
            r = 4.0 + t * 17.0
            if fi < 2:
                fill_disc(px, W, H, cx, cy, 5.5 - fi * 1.5, core)
                draw_ring(px, W, H, cx, cy, r + 3.0, r + 1.0, c)
            elif fi < 4:
                draw_ring(px, W, H, cx, cy, r + 2.0, r - 0.5, hi if fi == 2 else lo)
            for k in range(6):
                a = k * math.pi / 3.0 + fi * 0.22
                rx = cx + math.cos(a) * (r + 2.0)
                ry = cy + math.sin(a) * (r + 2.0)
                if fi < 5:
                    fill_disc(px, W, H, rx, ry, max(0.8, 2.5 - fi * 0.35), core if fi < 2 else (hi if k % 2 == 0 else c))
                else:
                    put(px, W, H, rx, ry, rgba(c, 180))

        elif kind == "hex_burst":
            # Warlock / FlameDancer fiery flame-petal impact burst
            hot = (255, 244, 198)
            mid = mix(c, (242, 126, 48), 0.45)
            r = 4.5 + t * 17.0
            if fi < 3:
                fill_disc(px, W, H, cx, cy, max(2.0, 8.0 - fi * 2.0), mid)
                fill_disc(px, W, H, cx, cy, max(1.0, 4.5 - fi * 1.5), hot)
            for k in range(7):
                a = k * math.tau / 7.0 + fi * 0.14
                d = r * (0.75 + 0.25 * (k % 2))
                sr = max(0.8, 4.2 - fi * 0.65)
                if fi < 5:
                    fill_disc(px, W, H, cx + math.cos(a) * d, cy + math.sin(a) * d - fi * 0.8, sr, mid if k % 2 == 0 else lo)
                    if fi < 3:
                        put(px, W, H, cx + math.cos(a) * d, cy + math.sin(a) * d - fi * 0.8, hot)
                else:
                    put(px, W, H, cx + math.cos(a) * d, cy + math.sin(a) * d - 4, rgba(mid, 180))

        elif kind == "soul_burst":
            # Necromancer rising spectral wisps
            if fi < 3:
                fill_disc(px, W, H, cx, cy, 5.5 - fi * 1.3, c)
                fill_disc(px, W, H, cx, cy, 3.0 - fi * 0.8, core)
            for k in range(5):
                a = -math.pi * 0.85 + k * 0.42
                d = 4.0 + t * 14.0
                wx = cx + math.cos(a) * d * 0.75
                wy = cy + math.sin(a) * d - fi * 1.6
                if fi < 5:
                    fill_disc(px, W, H, wx, wy, max(0.9, 2.8 - fi * 0.4), hi if k % 2 == 0 else c)
                else:
                    put(px, W, H, wx, wy, rgba(c, 175))

        elif kind == "bomb_blast":
            # Swamp Bomber fiery mud-smoke explosion
            hot = (255, 240, 188)
            smoke = (112, 102, 86)
            r = 5.0 + t * 18.0
            if fi < 3:
                fill_disc(px, W, H, cx, cy, 10.0 - fi * 1.5, c)
                fill_disc(px, W, H, cx, cy, 6.0 - fi * 1.5, hot)
            for k in range(8):
                a = k * math.pi / 4.0 + 0.2
                d = r * (0.7 + 0.3 * (k % 2))
                sr = max(1.0, 5.2 - fi * 0.75)
                col = c if (fi < 2 and k % 2 == 0) else (smoke if fi < 5 else darken(smoke, 0.25))
                if fi < 5:
                    fill_disc(px, W, H, cx + math.cos(a) * d, cy + math.sin(a) * d - fi * 0.9, sr, col)
                else:
                    put(px, W, H, cx + math.cos(a) * d, cy + math.sin(a) * d - 5, rgba(smoke, 170))

        elif kind == "spore_burst":
            # Shaman / BogHag expanding toxic spore cloud + popping bubbles
            r = 4.0 + t * 17.0
            for k in range(7):
                a = k * math.tau / 7.0 + fi * 0.1
                d = r * (0.55 + 0.4 * (k % 2))
                sr = max(1.0, 4.8 - fi * 0.65)
                if fi < 5:
                    fill_disc(px, W, H, cx + math.cos(a) * d, cy + math.sin(a) * d - fi * 0.7, sr, c if k % 2 == 0 else lo)
                    if fi < 3:
                        put(px, W, H, cx + math.cos(a) * d - 1, cy + math.sin(a) * d - 1, hi)
                else:
                    put(px, W, H, cx + math.cos(a) * d, cy + math.sin(a) * d - 3, rgba(hi, 180))

        elif kind == "laser_impact":
            # ShieldDrone sharp cyan plasma spark ring + electric forks
            r = 3.5 + t * 13.0
            if fi < 3:
                fill_disc(px, W, H, cx, cy, max(1.5, 4.5 - fi * 1.2), core)
                draw_ring(px, W, H, cx, cy, r + 1.8, max(0.5, r - 0.5), hi if fi < 2 else c)
            for k in range(6):
                a = k * math.pi / 3.0 + fi * 0.3
                if fi < 5:
                    draw_seg(px, W, H, cx + math.cos(a) * (r * 0.4), cy + math.sin(a) * (r * 0.4),
                             cx + math.cos(a) * (r + 4.0), cy + math.sin(a) * (r + 4.0), core if fi < 2 else hi, 1.2 if fi < 3 else 1.0)
                else:
                    put(px, W, H, cx + math.cos(a) * (r + 3.0), cy + math.sin(a) * (r + 3.0), rgba(c, 185))

        frames.append(add_outline(im, ink, min_alpha=120))
    return frames


# ---------------------------------------------------------------------------
# Godot Asset Writers (.png + .png.import + sprite_frames.tres + animated_sprite.tscn)
# ---------------------------------------------------------------------------

def write_import_stub(png_path: Path):
    rel = png_path.relative_to(WT).as_posix()
    imp = png_path.with_suffix(".png.import")
    if imp.exists() and 'importer="expedition.trimmed_pose"' in imp.read_text():
        return
    imp.write_text(
        '[remap]\n\n'
        'importer="expedition.trimmed_pose"\n'
        'type="AtlasTexture"\n\n'
        '[deps]\n\n'
        f'source_file="res://{rel}"\n\n'
        '[params]\n\n'
        'process/fix_alpha_border=true\n'
    )


def write_vfx_folder(folder: Path, anim_specs: list[dict]):
    """
    anim_specs: list of {
      "anim_name": str,
      "sub_folder": str,
      "frames": list[Image.Image],
      "fps": float,
      "loop": bool,
    }
    """
    folder.mkdir(parents=True, exist_ok=True)
    ext_lines = []
    anim_blocks = []
    tex_idx = 0
    canvas_w, canvas_h = 48, 48

    for spec in anim_specs:
        sub = folder / spec["sub_folder"]
        sub.mkdir(parents=True, exist_ok=True)
        # Clean stale PNGs if frame count changed
        keep_names = {f"{i:03d}.png" for i in range(len(spec["frames"]))}
        for old in list(sub.glob("*.png")):
            if old.name not in keep_names:
                old.unlink()
                old_imp = old.with_suffix(".png.import")
                if old_imp.exists():
                    old_imp.unlink()
        frame_entries = []
        for i, im in enumerate(spec["frames"]):
            canvas_w, canvas_h = im.size
            png_path = sub / f"{i:03d}.png"
            im.save(png_path)
            write_import_stub(png_path)
            rel = png_path.relative_to(WT).as_posix()
            tid = f"tex_{tex_idx}"
            tex_idx += 1
            ext_lines.append(f'[ext_resource type="Texture2D" path="res://{rel}" id="{tid}"]')
            frame_entries.append(f'{{"duration": 1.0, "texture": ExtResource("{tid}")}}')
        loop_str = "true" if spec["loop"] else "false"
        frames_joined = ",\n".join(frame_entries)
        anim_blocks.append(
            f'{{"frames": [{frames_joined}],\n'
            f'"loop": {loop_str}, "name": &"{spec["anim_name"]}", "speed": {spec["fps"]:.1f}}}'
        )

    tres_path = folder / "sprite_frames.tres"
    tres_content = (
        f'[gd_resource type="SpriteFrames" load_steps={tex_idx + 1} format=3]\n\n'
        + "\n".join(ext_lines)
        + "\n\n[resource]\n"
        + "metadata/pixel_density = 1.0\n"
        + "animations = [\n"
        + ",\n".join(anim_blocks)
        + "\n]\n"
    )
    tres_path.write_text(tres_content)

    tscn_path = folder / "animated_sprite.tscn"
    tres_rel = tres_path.relative_to(WT).as_posix()
    node_name = folder.name
    ox = -(canvas_w // 2)
    oy = -(canvas_h // 2)
    tscn_content = (
        '[gd_scene load_steps=2 format=3]\n\n'
        f'[ext_resource type="SpriteFrames" path="res://{tres_rel}" id="frames"]\n\n'
        f'[node name="{node_name}" type="AnimatedSprite2D"]\n'
        'texture_filter = 1\n'
        'scale = Vector2(1, 1)\n'
        'centered = false\n'
        f'offset = Vector2({ox}, {oy})\n'
        'sprite_frames = ExtResource("frames")\n'
    )
    tscn_path.write_text(tscn_content)


# ---------------------------------------------------------------------------
# Role Path & Attack Frame Cleanup Helpers
# ---------------------------------------------------------------------------

def role_dir(role_id: str) -> Path:
    parts = role_id.split("/")
    return CHARS / parts[0] / "/".join(parts[2:])


def parse_tres_anims(tres_path: Path) -> dict[str, list[str]]:
    txt = tres_path.read_text()
    ext = {}
    for m in re.finditer(r'path="res://([^"]+)"\s+id="([^"]+)"', txt):
        ext[m.group(2)] = m.group(1)
    anims = {}
    for m in re.finditer(
        r'"frames":\s*\[(.*?)\],\s*"loop":\s*(true|false|0|1),\s*"name":\s*&"([^"]+)",\s*"speed":\s*([0-9.]+)',
        txt,
        re.S,
    ):
        body, name = m.group(1), m.group(3)
        tex_ids = re.findall(r'ExtResource\("([^"]+)"\)', body)
        anims[name] = [ext.get(t, t) for t in tex_ids]
    return anims


def connected_components(im: Image.Image):
    w, h = im.size
    pix = im.getchannel("A").load()
    vis = [[False] * w for _ in range(h)]
    comps = []
    for y in range(h):
        for x in range(w):
            if pix[x, y] > 16 and not vis[y][x]:
                stack = [(x, y)]
                vis[y][x] = True
                pts = []
                minx = maxx = x
                miny = maxy = y
                while stack:
                    cx, cy = stack.pop()
                    pts.append((cx, cy))
                    if cx < minx: minx = cx
                    if cx > maxx: maxx = cx
                    if cy < miny: miny = cy
                    if cy > maxy: maxy = cy
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < w and 0 <= ny < h and not vis[ny][nx] and pix[nx, ny] > 16:
                                vis[ny][nx] = True
                                stack.append((nx, ny))
                comps.append({"count": len(pts), "bbox": (minx, miny, maxx, maxy), "pts": pts})
    comps.sort(key=lambda c: c["count"], reverse=True)
    return comps


# Roles whose f2/f3 baked muzzle blast or ring touches the weapon tip and should also be clipped past f0_max_x + margin
CLIP_PAST_F0_ROLES = {
    "Humans/Ranger/Cannoneer": 1,
    "Humans/Alchemist/Pyromaniac": 2,
    "Monsters/Clockwork/ClockworkSniper": 1,
    "Humans/Ranger/Windrunner": 2,
    "Humans/Warlock/Archon": 1,
    "Humans/Knight/Inquisitor": 1,
    "Monsters/Clockwork/ShieldDrone": 1,
}

# Roles whose attack sprite intentionally extends right as melee/whip/sword (DO NOT strip!)
SKIP_CLEANUP_ROLES = {
    "Monsters/Inferno/FlameDancer",
    "Monsters/Inferno/PitLord",
}


def clean_new_role_attacks(rid: str, anims: dict[str, list[str]], pivot, body_h: float, act_list: list[str]) -> int:
    """Clean baked-in detached floating projectiles from f1/f2/f3 of reworked [NEW] ranged/skill attacks."""
    if rid in SKIP_CLEANUP_ROLES:
        return 0
    cleaned_files = 0
    for act in act_list:
        frames = anims.get(act, [])
        if len(frames) < 4:
            continue
        f0_path = WT / frames[0]
        if not f0_path.exists():
            continue
        f0_im = Image.open(f0_path).convert("RGBA")
        f0_bb = f0_im.getbbox()
        if not f0_bb:
            continue
        f0_max_x = f0_bb[2]

        # Clean f1, f2, f3 (indices 1, 2, 3)
        for fi in (1, 2, 3):
            if fi >= len(frames):
                continue
            fp = WT / frames[fi]
            if not fp.exists():
                continue
            im = Image.open(fp).convert("RGBA")
            modified = False
            px = im.load()
            w, h = im.size

            # 1) For specific roles whose baked orange muzzle cone / pink ring / cyan bar touches weapon tip:
            if rid in CLIP_PAST_F0_ROLES:
                cut_x = f0_max_x + CLIP_PAST_F0_ROLES[rid]
                # Never cut Falconer or non-listed roles; for listed roles, anything strictly right of cut_x
                # in upper/mid body (above foot - 4) is baked VFX (since f0 already holds weapon at full reach!)
                for y in range(max(0, int(pivot[1] - body_h * 1.4)), min(h, int(pivot[1] - 4))):
                    for x in range(max(0, cut_x), w):
                        if px[x, y][3] > 0:
                            px[x, y] = (0, 0, 0, 0)
                            modified = True

            # 2) Remove strictly detached floating right-side projectile components
            comps = connected_components(im)
            if len(comps) > 1:
                main = comps[0]
                main_bb = main["bbox"]
                for c in comps[1:]:
                    bx0, by0, bx1, by1 = c["bbox"]
                    # Must be strictly to the right of pivot + 6 and clearly detached in front of body
                    if bx0 >= pivot[0] + 6 and (bx0 >= main_bb[2] - 4 or bx1 > f0_max_x + 3):
                        if c["count"] < main["count"] * 0.35:
                            # Special guard for Falconer: keep the brown hawk (count > 22, dark brown) in attack!
                            if rid == "Humans/Ranger/Falconer" and act == "attack" and c["count"] > 18:
                                continue
                            for (cx_p, cy_p) in c["pts"]:
                                px[cx_p, cy_p] = (0, 0, 0, 0)
                            modified = True

            if modified:
                im.save(fp)
                cleaned_files += 1
    return cleaned_files


# ---------------------------------------------------------------------------
# Master 43-Role Configuration Table
# ---------------------------------------------------------------------------
# Calibrated muzzle offsets [ux, uy] in body-height units (+x forward, -y upward from feet),
# verified directly against cleanup_preview.png + [ORIG] studio sprites!

ROLE_VFX_PLAN = {
    # --- [ORIG] 10 Studio Ranged Roles (NEVER modify parent PNGs/tres!) ---
    "Humans/Ranger/Marksman": {
        "launch_gen": ("ArrowLaunch", "bow_snap"),
        "flight": ":arrow_move",
        "impact_gen": ("ArrowImpact", "arrow_hit"),
        "muzzle": [0.56, -0.55],
        "rotate": True,
    },
    "Humans/Ranger/Skirmisher": {
        "launch_gen": ("SpearLaunch", "hand_toss"),
        "flight": ":spear_move",
        "impact_gen": ("SpearImpact", "slash_impact"),
        "muzzle": [0.54, -0.60],
        "rotate": True,
    },
    "Humans/Warlock/Sorcerer": {
        "launch_gen": ("ArcaneLaunch", "arcane_bloom"),
        "flight_gen": ("ArcaneOrb", "sorcerer_bolt"),
        "impact_gen": ("ArcaneImpact", "void_shatter"),
        "muzzle": [0.82, -0.58],
        "rotate": True,
    },
    "Humans/Warlock/Warlock": {
        "launch_gen": ("FlameLaunch", "fire_flare"),
        "flight_gen": ("HexFlame", "hex_flame"),
        "impact_gen": ("HexImpact", "hex_burst"),
        "muzzle": [0.76, -0.52],
        "rotate": True,
    },
    "Humans/Warlock/Evoker": {
        "launch_gen": ("OrbLaunch", "arcane_bloom"),
        "flight": ":orb_move",
        "impact": ":orb_explode",
        "muzzle": [0.56, -0.60],
        "rotate": False,
    },
    "Humans/Warlock/Necromancer": {
        "launch_gen": ("SoulLaunch", "arcane_bloom"),
        "flight_gen": ("SoulBolt", "soul_bolt"),
        "impact_gen": ("SoulImpact", "soul_burst"),
        "muzzle": [0.78, -0.52],
        "rotate": True,
    },
    "Monsters/Void/VoidMage": {
        "launch_gen": ("VoidLaunch", "arcane_bloom"),
        "flight": ":poison",
        "impact_gen": ("VoidImpact", "void_shatter"),
        "muzzle": [0.46, -0.60],
        "rotate": False,
    },
    "Monsters/Swamp/Bomber": {
        "launch_gen": ("BombLaunch", "hand_toss"),
        "flight": ":bomb",
        "impact_gen": ("BombImpact", "bomb_blast"),
        "muzzle": [0.44, -0.62],
        "spin": 7.5,
    },
    "Monsters/Swamp/Shaman": {
        "launch_gen": ("SporeLaunch", "arcane_bloom"),
        "flight": ":spore",
        "impact_gen": ("SporeImpact", "spore_burst"),
        "muzzle": [0.48, -0.64],
        "rotate": False,
    },
    "Monsters/Undead/BladeCaller": {
        "launch_gen": ("BladeLaunch", "hand_toss"),
        "flight": ":sword",
        "impact_gen": ("BladeImpact", "slash_impact"),
        "muzzle": [0.52, -0.62],
        "rotate": True,
    },

    # --- [NEW] 29 Official Ranged Roles ---
    "Humans/Ranger/Sharpshooter": {
        "launch": "AimVFX",  # existing 6f crisp reticle flash!
        "flight": "SniperArrow",
        "impact": "ArrowImpact",
        "muzzle": [0.56, -0.60],
        "rotate": True,
    },
    "Humans/Ranger/Windrunner": {
        "launch_gen": ("ArrowLaunch", "bow_snap"),
        "upgrade_static": ("Arrow", "arrow_move", "Arrow_Move", "wind_arrow", 4),
        "flight": "Arrow",
        "impact_gen": ("ArrowImpact", "arrow_hit"),
        "muzzle": [0.48, -0.66],
        "rotate": True,
    },
    "Humans/Ranger/Ballista": {
        "launch_gen": ("BoltLaunch", "bow_snap"),
        "upgrade_static": ("Arrow", "arrow_move", "Arrow_Move", "bolt", 4),
        "flight": "Arrow:arrow_move",
        "impact_gen": ("BoltImpact", "arrow_hit"),
        "muzzle": [0.58, -0.66],
        "rotate": True,
    },
    "Humans/Ranger/Cannoneer": {
        "launch_gen": ("MuzzleBlast", "gun_muzzle"),
        "upgrade_static": ("Shell", "shell_move", "Shell_Move", "shell_fuse", 4),
        "flight": "Shell",
        "impact": "ShellExplosion",
        "muzzle": [0.56, -0.65],
        "rotate": False,
        "spin": 6.0,
    },
    "Humans/Ranger/Falconer": {
        "launch_gen": ("FalconLaunch", "hand_toss"),
        "flight": "Falcon:falcon_fly",
        "impact": "Falcon:falcon_attack",
        "muzzle": [0.46, -0.78],
        "rotate": True,
        "actions": {
            "attack_bow": {
                "launch_gen": ("BowLaunch", "bow_snap"),
                "upgrade_static": ("Arrow", "arrow_move", "Arrow_Move", "arrow", 4),
                "flight": "Arrow",
                "impact_gen": ("ArrowImpact", "arrow_hit"),
                "muzzle": [0.50, -0.64],
                "rotate": True,
            }
        },
    },
    "Humans/Ranger/Trapper": {
        "launch_gen": ("TrapLaunch", "hand_toss"),
        "flight_gen": ("TrapFlight", "trap_flight"),
        "impact": "Trap:trap_close",
        "muzzle": [0.50, -0.64],
        "rotate": False,
        "spin": 9.0,
    },
    "Humans/Alchemist/Bapper": {
        "launch_gen": ("BombLaunch", "hand_toss"),
        "flight": "BombMove",
        "impact": "BombExplode",
        "muzzle": [0.38, -0.64],
        "spin": 8.0,
    },
    "Humans/Monk/ZenMaster": {
        "launch_gen": ("GoldLaunch", "arcane_bloom"),
        "flight_gen": ("GoldOrb", "gold_orb"),
        "impact_gen": ("GoldImpact", "gold_mandala"),
        "muzzle": [0.40, -0.52],
        "rotate": False,
    },
    "Humans/Warlock/Chronomancer": {
        "launch_gen": ("TimeLaunch", "arcane_bloom"),
        "flight_gen": ("TimeOrb", "time_orb"),
        "impact": "TimeField",
        "muzzle": [0.50, -0.68],
        "rotate": False,
    },
    "Humans/Warlock/Archon": {
        "launch_gen": ("ArcaneLaunch", "arcane_bloom"),
        "flight_gen": ("ArcaneOrb", "arcane_orb"),
        "impact": "ArcaneBurst",
        "muzzle": [0.52, -0.66],
        "rotate": False,
    },
    "Humans/Alchemist/MadChemist": {
        "launch_gen": ("TossLaunch", "hand_toss"),
        "upgrade_static_keep_other": ("Bottle", "bottle_move", "Bottle_Move", "bottle_spin", 6),
        "flight": "Bottle:bottle_move",
        "impact": "Bottle:bottle_impact",
        "muzzle": [0.38, -0.72],
        "rotate": False,
        "spin": 0.0,  # rotation is already baked cleanly in 6-frame bottle_move!
    },
    "Humans/Warlock/Pyromancer": {
        "launch_gen": ("FireLaunch", "fire_flare"),
        "flight": "MeteorMove",
        "impact": "MeteorExplode",
        "muzzle": [0.46, -0.60],
        "rotate": True,
    },
    "Humans/Warlock/Electromancer": {
        "launch_gen": ("SparkLaunch", "lightning_spark"),
        "flight_gen": ("SparkBolt", "spark_bolt"),
        "impact": "LightningStrike",
        "muzzle": [0.44, -0.70],
        "rotate": True,
    },
    "Humans/Alchemist/Pyromaniac": {
        "launch_gen": ("FlameLaunch", "fire_flare"),
        "flight_gen": ("FlameJet", "flame_jet"),
        "impact": "GroundFire",
        "muzzle": [0.56, -0.64],
        "rotate": True,
        "actions": {
            "fire_wave": {
                "launch": "FlameLaunch",
                "flight": "FlameWave",
                "impact": "GroundFire",
                "muzzle": [0.56, -0.64],
                "rotate": True,
            }
        },
    },
    "Humans/Alchemist/Toxicologist": {
        "launch_gen": ("TossLaunch", "hand_toss"),
        "flight": "PoisonBottleMove",
        "impact": "PoisonBottleImpact",
        "muzzle": [0.48, -0.76],
        "rotate": False,
        "spin": 8.0,
        "actions": {
            "toss": {
                "launch": "TossLaunch",
                "flight_gen": ("GasCanister", "gas_canister"),
                "impact": "GasCloud",
                "muzzle": [0.48, -0.76],
                "rotate": False,
                "spin": 0.0,
            }
        },
    },
    "Monsters/Clockwork/ClockworkSniper": {
        "launch_gen": ("MuzzleFlash", "gun_muzzle"),
        "upgrade_static": ("Bolt", "bolt_move", "Bolt_Move", "sniper_bolt", 4),
        "flight": "Bolt",
        "impact_gen": ("BoltImpact", "arrow_hit"),
        "muzzle": [0.64, -0.64],
        "rotate": True,
    },
    "Monsters/Clockwork/TeslaCore": {
        "launch_gen": ("SparkLaunch", "lightning_spark"),
        "flight": "Arc",
        "impact": "Pulse",
        "muzzle": [0.54, -0.54],
        "rotate": True,
        "actions": {
            "overload_pulse": {
                "launch": "SparkLaunch",
                "flight": "Pulse",
                "impact": "Pulse",
                "muzzle": [0.54, -0.54],
                "rotate": False,
            }
        },
    },
    "Monsters/Abyssal/Siren": {
        "launch_gen": ("WaterLaunch", "water_cast"),
        "flight": "WaterOrb:water_move",
        "impact": "WaterOrb:water_impact",
        "muzzle": [0.44, -0.54],
        "rotate": True,
        "actions": {
            "charm_song": {
                "launch": "WaterLaunch",
                "flight_gen": ("SonicWave", "sonic_wave"),
                "impact": "CharmSong",
                "muzzle": [0.44, -0.56],
                "rotate": True,
            }
        },
    },
    "Monsters/Abyssal/Krakenspawn": {
        "launch_gen": ("InkLaunch", "water_cast"),
        "flight_gen": ("InkGlob", "ink_glob"),
        "impact": "BlackInk",
        "muzzle": [0.62, -0.40],
        "rotate": True,
    },
    "Monsters/Abyssal/TideCaller": {
        "launch_gen": ("WaterLaunch", "water_cast"),
        "flight_gen": ("WaterLance", "water_lance"),
        "impact": "TidalWave",
        "muzzle": [0.44, -0.62],
        "rotate": True,
        "actions": {
            "wave": {
                "launch": "WaterLaunch",
                "flight": "TidalWave",
                "impact": "TidalWave",
                "muzzle": [0.44, -0.62],
                "rotate": False,
            }
        },
    },
    "Monsters/Void/CosmicWeaver": {
        "launch_gen": ("VoidLaunch", "arcane_bloom"),
        "flight": "StarSeed",
        "impact_gen": ("StarImpact", "void_shatter"),
        "muzzle": [0.56, -0.38],
        "rotate": False,
        "spin": 7.0,
        "actions": {
            "gravity_net": {
                "launch": "VoidLaunch",
                "flight": "StarSeed",
                "impact": "GravityNet",
                "muzzle": [0.56, -0.38],
                "rotate": False,
                "spin": 7.0,
            }
        },
    },
    "Monsters/Abyssal/AnglerCultist": {
        "launch_gen": ("LureLaunch", "arcane_bloom"),
        "flight_gen": ("LureOrb", "lure_orb"),
        "impact": "BlindFlash",
        "muzzle": [0.52, -0.72],
        "rotate": True,
    },
    "Monsters/Undead/Lich": {
        "launch_gen": ("FrostLaunch", "frost_ring"),
        "flight_gen": ("FrostShard", "frost_shard"),
        "impact": "FrostStorm",
        "muzzle": [0.50, -0.82],
        "rotate": True,
    },
    "Monsters/Inferno/FireImp": {
        "launch_gen": ("FireLaunch", "fire_flare"),
        "flight": "FireballSmall",
        "impact": "FireballImpact",
        "muzzle": [0.64, -0.48],
        "rotate": True,
    },
    "Monsters/Inferno/FlameDancer": {
        "launch_gen": ("FireLaunch", "fire_flare"),
        "flight": "FireWhip",
        "impact_gen": ("FireImpact", "hex_burst"),
        "muzzle": [0.52, -0.56],
        "rotate": True,
    },
    "Monsters/Clockwork/ShieldDrone": {
        "launch_gen": ("LaserLaunch", "lightning_spark"),
        "flight": "LaserShot",
        "impact_gen": ("LaserImpact", "laser_impact"),
        "muzzle": [0.54, -0.58],
        "rotate": True,
    },
    "Humans/Assassin/Poisoner": {
        "launch_gen": ("DartLaunch", "hand_toss"),
        "upgrade_static": ("Dart", "dart_move", "Dart_Move", "poison_dart", 4),
        "flight": "Dart",
        "impact_gen": ("DartImpact", "arrow_hit"),
        "muzzle": [0.48, -0.76],
        "rotate": True,
    },
    "Monsters/Swamp/BogHag": {
        "launch_gen": ("TossLaunch", "hand_toss"),
        "flight": "Bottle:bottle_move",
        "impact": "Bottle:bottle_explode",
        "muzzle": [0.56, -0.62],
        "rotate": False,
        "spin": 7.5,
        "actions": {
            "spore": {
                "launch": "TossLaunch",
                "flight_gen": ("SporeCluster", "spore_cluster"),
                "impact_gen": ("SporeImpact", "spore_burst"),
                "muzzle": [0.56, -0.62],
                "rotate": False,
            }
        },
    },
    "Monsters/Clockwork/ClockworkKing": {
        "launch_gen": ("GearLaunch", "arcane_bloom"),
        "flight_gen": ("GearOrb", "gear_orb"),
        "impact": "GearBurst",
        "muzzle": [0.46, -0.68],
        "rotate": False,
        "spin": 0.0,  # rotation already animated in 6f GearOrb
    },
}

# 4 Melee Skill-Shot Roles (used in Codex SPECIAL_SHOTS — NOT added to projectile_art.json!)
SPECIAL_MELEE_PLAN = {
    "Humans/Assassin/Shinobi": {
        "pigment": "#b4cddd",
        "act": "shurikenthrow",
        "launch_gen": ("ShurikenLaunch", "hand_toss"),
        "impact_gen": ("ShurikenImpact", "arrow_hit"),
    },
    "Humans/Knight/Inquisitor": {
        "pigment": "#e4c278",
        "act": "silence_cast",
        "launch_gen": ("SealLaunch", "arcane_bloom"),
        "flight_gen": ("SealFlight", "seal_flight"),
    },
    "Monsters/Abyssal/DrownedCaptain": {
        "pigment": "#7ec4bd",
        "act": "ghost_anchor",
        "launch_gen": ("AnchorLaunch", "water_cast"),
    },
    "Monsters/Inferno/PitLord": {
        "pigment": "#ec8f4e",
        "act": "rain_of_fire",
        "launch_gen": ("MeteorLaunch", "fire_flare"),
    },
}


def process_plan_entry(rdir: Path, entry: dict, pigment: str):
    """Generate/upgrade child VFX folders declared in plan entry, returning resolved phase refs."""
    out_refs = {}

    # Upgrade 1-frame static child VFX (single animation folder)
    if "upgrade_static" in entry:
        child_name, anim_name, sub_dir, style_kind, n_f = entry["upgrade_static"]
        cdir = rdir / child_name
        src_png = cdir / sub_dir / "000.png"
        if not src_png.exists():
            pngs = sorted(cdir.rglob("*.png"))
            src_png = pngs[0]
            sub_dir = src_png.parent.name
        frames = upgrade_static_flight(src_png, style_kind, pigment, n_f)
        # Preserve any secondary animation like arrow_static on Ballista!
        specs = [{"anim_name": anim_name, "sub_folder": sub_dir, "frames": frames, "fps": 12.0, "loop": True}]
        static_dir = cdir / "Arrow_Static"
        if static_dir.exists() and (static_dir / "000.png").exists():
            specs.append({
                "anim_name": "arrow_static",
                "sub_folder": "Arrow_Static",
                "frames": [Image.open(static_dir / "000.png").convert("RGBA")],
                "fps": 1.0,
                "loop": False,
            })
        write_vfx_folder(cdir, specs)

    # Upgrade 1-frame static animation inside multi-animation folder (MadChemist/Bottle: keep bottle_impact!)
    if "upgrade_static_keep_other" in entry:
        child_name, anim_name, sub_dir, style_kind, n_f = entry["upgrade_static_keep_other"]
        cdir = rdir / child_name
        src_png = cdir / sub_dir / "000.png"
        frames = upgrade_static_flight(src_png, style_kind, pigment, n_f)
        imp_dir = cdir / "Bottle_Impact"
        imp_frames = [Image.open(p).convert("RGBA") for p in sorted(imp_dir.glob("*.png"))]
        specs = [
            {"anim_name": "bottle_impact", "sub_folder": "Bottle_Impact", "frames": imp_frames, "fps": 12.0, "loop": False},
            {"anim_name": anim_name, "sub_folder": sub_dir, "frames": frames, "fps": 14.0, "loop": True},
        ]
        write_vfx_folder(cdir, specs)

    if "launch_gen" in entry:
        cname, lkind = entry["launch_gen"]
        frames = gen_launch_frames(lkind, pigment)
        write_vfx_folder(rdir / cname, [{
            "anim_name": cname.lower(),
            "sub_folder": cname,
            "frames": frames,
            "fps": 16.0,
            "loop": False,
        }])
        out_refs["launch"] = cname
    elif "launch" in entry:
        out_refs["launch"] = entry["launch"]

    if "flight_gen" in entry:
        cname, fkind = entry["flight_gen"]
        frames = gen_flight_frames(fkind, pigment)
        write_vfx_folder(rdir / cname, [{
            "anim_name": cname.lower(),
            "sub_folder": cname,
            "frames": frames,
            "fps": 12.0,
            "loop": True,
        }])
        out_refs["flight"] = cname
    elif "flight" in entry:
        out_refs["flight"] = entry["flight"]

    if "impact_gen" in entry:
        cname, ikind = entry["impact_gen"]
        frames = gen_impact_frames(ikind, pigment)
        write_vfx_folder(rdir / cname, [{
            "anim_name": cname.lower(),
            "sub_folder": cname,
            "frames": frames,
            "fps": 14.0,
            "loop": False,
        }])
        out_refs["impact"] = cname
    elif "impact" in entry:
        out_refs["impact"] = entry["impact"]

    for opt in ("muzzle", "rotate", "spin", "launch_rotate", "scale_bias"):
        if opt in entry:
            out_refs[opt] = entry[opt]
    return out_refs


def main():
    proj = json.loads(PROJ_JSON.read_text())
    basic = json.loads(BASIC_JSON.read_text())
    catalog = json.loads(CATALOG_JSON.read_text())
    gallery = json.loads(GALLERY_JSON.read_text())
    gal_by_id = {r["id"]: r for r in gallery["roles"]}
    orig_ids = set(r["id"] if isinstance(r, dict) else r for r in catalog["roles"])

    assert set(ROLE_VFX_PLAN.keys()) == set(proj.keys()), "ROLE_VFX_PLAN must match all 39 ranged roles!"

    total_cleaned = 0
    total_vfx_created = 0

    for rid, plan in ROLE_VFX_PLAN.items():
        rdir = role_dir(rid)
        rec = proj[rid]
        pigment = rec.get("pigment", "#d8c49a")

        # 1) Clean [NEW] attack frames ONLY
        if rid not in orig_ids:
            anims = parse_tres_anims(rdir / "sprite_frames.tres")
            gal = gal_by_id.get(rid, {})
            idle_frames = anims.get("idle", [])
            idle_im = Image.open(WT / idle_frames[0]).convert("RGBA") if idle_frames else None
            idle_bb = idle_im.getbbox() if idle_im else (0, 0, 100, 100)
            pivot = gal.get("logical_pivot", [(idle_bb[0] + idle_bb[2]) / 2.0, idle_bb[3]])
            body_h = gal.get("logical_body_height", max(1.0, idle_bb[3] - idle_bb[1]))
            act_list = list(basic.get(rid, {}).keys())
            total_cleaned += clean_new_role_attacks(rid, anims, pivot, body_h, act_list)

        # 2) Generate/upgrade VFX folders and update projectile_art.json record
        refs = process_plan_entry(rdir, plan, pigment)
        for k, v in refs.items():
            rec[k] = v
            if k in ("launch", "flight", "impact"):
                total_vfx_created += 1

        # 3) Secondary action overrides
        if "actions" in plan:
            rec.setdefault("actions", {})
            for act_name, act_plan in plan["actions"].items():
                act_rec = rec["actions"].get(act_name, {})
                act_pigment = act_rec.get("pigment", pigment)
                act_refs = process_plan_entry(rdir, act_plan, act_pigment)
                for k, v in act_refs.items():
                    act_rec[k] = v
                rec["actions"][act_name] = act_rec

    # 4) 4 Melee Skill-Shot Roles (clean skill frames + generate launch/flight/impact)
    for rid, splan in SPECIAL_MELEE_PLAN.items():
        rdir = role_dir(rid)
        anims = parse_tres_anims(rdir / "sprite_frames.tres")
        gal = gal_by_id.get(rid, {})
        idle_frames = anims.get("idle", [])
        idle_im = Image.open(WT / idle_frames[0]).convert("RGBA") if idle_frames else None
        idle_bb = idle_im.getbbox() if idle_im else (0, 0, 100, 100)
        pivot = gal.get("logical_pivot", [(idle_bb[0] + idle_bb[2]) / 2.0, idle_bb[3]])
        body_h = gal.get("logical_body_height", max(1.0, idle_bb[3] - idle_bb[1]))
        total_cleaned += clean_new_role_attacks(rid, anims, pivot, body_h, [splan["act"]])
        process_plan_entry(rdir, splan, splan["pigment"])

    PROJ_JSON.write_text(json.dumps(proj, indent=2, ensure_ascii=False) + "\n")
    print(f"DONE: cleaned {total_cleaned} attack frames across [NEW] roles; updated all 39 ranged + 4 melee skill-shots.")


if __name__ == "__main__":
    main()
