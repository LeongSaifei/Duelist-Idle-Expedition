#!/usr/bin/env python3
"""Offline handcrafted pixel-art generator for:
1) assets/ui/samurai/items/item_icons_atlas.png (256x160 = 8x5 grid of 32x32 Japanese pixel item icons)
2) assets/ui/samurai/shop/yorozuya_base.png (560x350 Yorozuya merchant shop interior w/ transparent lattice windows)
3) assets/ui/samurai/shop/yorozuya_tier_mid.png (560x350 Camp Lv.5+ prosperity overlay)
4) assets/ui/samurai/shop/yorozuya_tier_high.png (560x350 Camp Lv.8+ grand merchant overlay)

Pure Python stdlib (zlib + struct), deterministic seed, crisp pixel art (TEXTURE_FILTER_NEAREST).
"""
from pathlib import Path
import math, struct, zlib

ROOT = Path(__file__).resolve().parents[2]
ITEMS_DIR = ROOT / "assets/ui/samurai/items"
SHOP_DIR = ROOT / "assets/ui/samurai/shop"


def hex_rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix_c(c1, c2, t: float):
    t = max(0.0, min(1.0, t))
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
        int(c1[3] + (c2[3] - c1[3]) * t),
    )


def h2d(x: int, y: int, seed: int = 13) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


class Canvas:
    def __init__(self, w: int, h: int, bg=(0, 0, 0, 0)):
        self.w = w
        self.h = h
        self.buf = bytearray(w * h * 4)
        if bg != (0, 0, 0, 0):
            r, g, b, a = bg
            for i in range(0, len(self.buf), 4):
                self.buf[i] = r
                self.buf[i + 1] = g
                self.buf[i + 2] = b
                self.buf[i + 3] = a

    def px(self, x: int, y: int, col):
        if x < 0 or y < 0 or x >= self.w or y >= self.h:
            return
        r, g, b, a = col
        idx = (y * self.w + x) * 4
        if a >= 255:
            self.buf[idx] = r
            self.buf[idx + 1] = g
            self.buf[idx + 2] = b
            self.buf[idx + 3] = 255
        elif a > 0:
            da = self.buf[idx + 3]
            if da == 0:
                self.buf[idx] = r
                self.buf[idx + 1] = g
                self.buf[idx + 2] = b
                self.buf[idx + 3] = a
            else:
                fa = a / 255.0
                fda = da / 255.0
                out_a = fa + fda * (1.0 - fa)
                if out_a > 0:
                    self.buf[idx] = int((r * fa + self.buf[idx] * fda * (1.0 - fa)) / out_a)
                    self.buf[idx + 1] = int((g * fa + self.buf[idx + 1] * fda * (1.0 - fa)) / out_a)
                    self.buf[idx + 2] = int((b * fa + self.buf[idx + 2] * fda * (1.0 - fa)) / out_a)
                    self.buf[idx + 3] = int(out_a * 255)

    def clear_rect(self, x: int, y: int, w: int, h: int):
        for py in range(max(0, y), min(self.h, y + h)):
            for px in range(max(0, x), min(self.w, x + w)):
                idx = (py * self.w + px) * 4
                self.buf[idx:idx + 4] = b"\x00\x00\x00\x00"

    def rect(self, x: int, y: int, w: int, h: int, col):
        for py in range(y, y + h):
            for px in range(x, x + w):
                self.px(px, py, col)

    def hline(self, x: int, y: int, length: int, col):
        for px in range(x, x + length):
            self.px(px, y, col)

    def vline(self, x: int, y: int, length: int, col):
        for py in range(y, y + length):
            self.px(x, py, col)

    def frame(self, x: int, y: int, w: int, h: int, col):
        self.hline(x, y, w, col)
        self.hline(x, y + h - 1, w, col)
        self.vline(x, y, h, col)
        self.vline(x + w - 1, y, h, col)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, col):
        x0, x1 = int(cx - rx - 1), int(cx + rx + 2)
        y0, y1 = int(cy - ry - 1), int(cy + ry + 2)
        for py in range(y0, y1):
            for px in range(x0, x1):
                dx = (px + 0.5 - cx) / max(0.5, rx)
                dy = (py + 0.5 - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    self.px(px, py, col)

    def line(self, x0: int, y0: int, x1: int, y1: int, col):
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.px(x0, y0, col)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def wood_rect(self, x: int, y: int, w: int, h: int, base, dark, light, vertical=False, seed=7):
        for py in range(y, y + h):
            for px in range(x, x + w):
                grain = math.sin(((px if vertical else py) * 0.65) + h2d(px // 2, py // 2, seed) * 2.1)
                n = h2d(px, py, seed + 19)
                c = base
                if grain > 0.45:
                    c = mix_c(base, light, 0.32)
                elif grain < -0.45:
                    c = mix_c(base, dark, 0.38)
                if n > 0.88:
                    c = mix_c(c, dark, 0.25)
                self.px(px, py, c)

    def outline_tile(self, ox: int, oy: int, tw: int, th: int, outline_col):
        """Adds crisp 1px dark umber pixel outline around opaque pixels inside a tile."""
        alpha_grid = [[0] * tw for _ in range(th)]
        for y in range(th):
            for x in range(tw):
                alpha_grid[y][x] = self.buf[((oy + y) * self.w + (ox + x)) * 4 + 3]
        for y in range(th):
            for x in range(tw):
                if alpha_grid[y][x] > 20:
                    continue
                touch = False
                for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < th and 0 <= nx < tw and alpha_grid[ny][nx] > 180:
                        touch = True
                        break
                if touch:
                    self.px(ox + x, oy + y, outline_col)

    def save_png(self, path: Path):
        path.parent.mkdir(parents=True, exist_ok=True)
        raw = bytearray()
        stride = self.w * 4
        for y in range(self.h):
            raw.append(0)
            start = y * stride
            raw.extend(self.buf[start:start + stride])

        def chunk(tag: bytes, data: bytes) -> bytes:
            crc = zlib.crc32(tag + data) & 0xFFFFFFFF
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        idat = zlib.compress(bytes(raw), 9)
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
        path.write_bytes(png)


# ── Shared Japanese Mineral Palette ──────────────────────────────────────────
INK = hex_rgba("241a13")
GOLD_D = hex_rgba("8d6223")
GOLD_M = hex_rgba("cf9b42")
GOLD_L = hex_rgba("f6dc8b")
WOOD_D = hex_rgba("4f3522")
WOOD_M = hex_rgba("82593a")
WOOD_L = hex_rgba("b8885e")
CEDAR_L = hex_rgba("d3aa7b")
IRON_D = hex_rgba("3b434d")
IRON_M = hex_rgba("6d7987")
IRON_L = hex_rgba("b6c3d0")
RED_D = hex_rgba("70231b")
RED_M = hex_rgba("b73c2d")
RED_L = hex_rgba("e67458")
JADE_D = hex_rgba("2c5340")
JADE_M = hex_rgba("4e8669")
JADE_L = hex_rgba("96cfb0")
BLUE_D = hex_rgba("2b3f5c")
BLUE_M = hex_rgba("4d6f99")
BLUE_L = hex_rgba("99bde0")
PURP_D = hex_rgba("4d3661")
PURP_M = hex_rgba("815ea3")
PURP_L = hex_rgba("ccaee8")
PAPER_D = hex_rgba("c9b99c")
PAPER_M = hex_rgba("ebe0c7")
PAPER_L = hex_rgba("fbf6e8")
AMBER_D = hex_rgba("8f4e18")
AMBER_M = hex_rgba("d9842b")
AMBER_L = hex_rgba("ffd273")
LACQ_D = hex_rgba("241b1a")
LACQ_M = hex_rgba("40312e")
LACQ_L = hex_rgba("6a534d")
SHAD = hex_rgba("1c140e", 72)


def draw_item_atlas():
    c = Canvas(256, 192)

    def tile(col_i: int, row_i: int):
        return col_i * 32, row_i * 32

    def shadow(ox: int, oy: int, w: int = 18):
        c.ellipse(ox + 16, oy + 27, w * 0.5, 2.2, SHAD)

    # ── ROW 0: 8 RESOURCES ───────────────────────────────────────────────────
    # (0,0) coin — gold koban & square-hole copper coins
    ox, oy = tile(0, 0)
    shadow(ox, oy, 20)
    c.ellipse(ox + 13, oy + 16, 7.5, 9.5, GOLD_D)
    c.ellipse(ox + 13, oy + 15, 6.2, 8.2, GOLD_M)
    c.ellipse(ox + 12, oy + 13, 3.8, 5.2, GOLD_L)
    for ry in range(11, 21, 3):
        c.hline(ox + 9, oy + ry, 7, GOLD_D)
    c.ellipse(ox + 20, oy + 21, 6.0, 5.5, GOLD_D)
    c.ellipse(ox + 20, oy + 20, 4.8, 4.4, GOLD_M)
    c.rect(ox + 19, oy + 19, 3, 3, INK)
    c.px(ox + 18, oy + 17, GOLD_L)

    # (1,0) wood — stacked cut cedar logs with rope
    ox, oy = tile(1, 0)
    shadow(ox, oy, 22)
    for lx, ly in ((6, 17), (15, 17), (10, 10)):
        c.rect(ox + lx, oy + ly, 11, 7, WOOD_D)
        c.rect(ox + lx + 1, oy + ly + 1, 9, 5, WOOD_M)
        c.hline(ox + lx + 1, oy + ly + 1, 8, WOOD_L)
        c.ellipse(ox + lx + 10, oy + ly + 3.5, 2.5, 3.2, CEDAR_L)
        c.px(ox + lx + 10, oy + ly + 3, WOOD_D)
    c.rect(ox + 12, oy + 10, 2, 14, PAPER_D)
    c.vline(ox + 13, oy + 10, 14, PAPER_L)

    # (2,0) iron — stacked forged iron ingots
    ox, oy = tile(2, 0)
    shadow(ox, oy, 22)
    for ix, iy in ((5, 17), (14, 17), (9, 10)):
        c.rect(ox + ix, oy + iy + 2, 12, 6, IRON_D)
        c.rect(ox + ix + 1, oy + iy + 1, 10, 4, IRON_M)
        c.hline(ox + ix + 2, oy + iy + 1, 8, IRON_L)
        c.px(ox + ix + 3, oy + iy + 2, PAPER_L)

    # (3,0) hide — rolled warm-tanned leather hide
    ox, oy = tile(3, 0)
    shadow(ox, oy, 20)
    c.rect(ox + 6, oy + 9, 18, 14, hex_rgba("78492c"))
    c.rect(ox + 7, oy + 10, 16, 12, hex_rgba("a86d44"))
    c.hline(ox + 7, oy + 10, 15, hex_rgba("d49a6a"))
    c.ellipse(ox + 23, oy + 16, 3.0, 6.5, hex_rgba("5e361e"))
    c.ellipse(ox + 23, oy + 16, 1.8, 4.0, hex_rgba("c98d5c"))
    c.rect(ox + 13, oy + 9, 3, 14, PAPER_D)
    c.vline(ox + 14, oy + 9, 14, PAPER_L)

    # (4,0) dust — violet crystal dust pouch with sparkling motes
    ox, oy = tile(4, 0)
    shadow(ox, oy, 18)
    c.ellipse(ox + 16, oy + 19, 8.2, 7.2, PURP_D)
    c.ellipse(ox + 15, oy + 18, 6.8, 5.8, PURP_M)
    c.ellipse(ox + 13, oy + 16, 3.2, 2.8, PURP_L)
    c.rect(ox + 12, oy + 9, 8, 4, PAPER_D)
    c.rect(ox + 13, oy + 7, 6, 3, PURP_L)
    c.rect(ox + 11, oy + 12, 10, 2, GOLD_M)
    for sx, sy in ((9, 7), (22, 6), (24, 12), (16, 4)):
        c.px(ox + sx, oy + sy, PAPER_L)

    # (5,0) ash — ceramic bowl with sacred pale ash & incense wisps
    ox, oy = tile(5, 0)
    shadow(ox, oy, 20)
    c.ellipse(ox + 16, oy + 19, 9.2, 6.0, IRON_D)
    c.ellipse(ox + 16, oy + 18, 8.0, 4.8, hex_rgba("635a55"))
    c.ellipse(ox + 16, oy + 15, 7.2, 3.2, PAPER_D)
    c.ellipse(ox + 16, oy + 14, 5.5, 2.2, PAPER_L)
    c.line(ox + 14, oy + 12, ox + 12, oy + 6, PAPER_M)
    c.line(ox + 18, oy + 11, ox + 20, oy + 5, PAPER_L)

    # (6,0) amber — glowing teardrop amber resin with leaf inside
    ox, oy = tile(6, 0)
    shadow(ox, oy, 16)
    c.ellipse(ox + 16, oy + 17, 7.8, 9.2, AMBER_D)
    c.ellipse(ox + 15.5, oy + 16.5, 6.5, 7.8, AMBER_M)
    c.ellipse(ox + 13.5, oy + 13, 2.8, 3.8, AMBER_L)
    c.line(ox + 15, oy + 15, ox + 18, oy + 20, WOOD_D)
    c.px(ox + 13, oy + 12, PAPER_L)

    # (7,0) metal — radiant celestial Mithril crystal cluster
    ox, oy = tile(7, 0)
    shadow(ox, oy, 20)
    c.rect(ox + 13, oy + 7, 6, 17, BLUE_M)
    c.rect(ox + 14, oy + 6, 4, 16, BLUE_L)
    c.rect(ox + 15, oy + 7, 2, 10, PAPER_L)
    c.rect(ox + 7, oy + 13, 5, 11, BLUE_D)
    c.rect(ox + 8, oy + 12, 3, 10, BLUE_L)
    c.rect(ox + 20, oy + 12, 5, 12, BLUE_D)
    c.rect(ox + 21, oy + 11, 3, 10, BLUE_L)
    c.px(ox + 10, oy + 7, PAPER_L)
    c.px(ox + 23, oy + 8, PAPER_L)

    # ── ROW 1: 6 CONSUMABLE SUPPLIES ─────────────────────────────────────────
    # (0,1) timber_bundle — bound cedar pack with brass tag
    ox, oy = tile(0, 1)
    shadow(ox, oy, 22)
    c.wood_rect(ox + 6, oy + 9, 20, 16, WOOD_M, WOOD_D, WOOD_L, vertical=False, seed=21)
    for y_sep in (14, 20):
        c.hline(ox + 6, oy + y_sep, 20, WOOD_D)
    c.rect(ox + 9, oy + 8, 3, 18, PAPER_D)
    c.rect(ox + 20, oy + 8, 3, 18, PAPER_D)
    c.rect(ox + 14, oy + 13, 4, 6, GOLD_M)
    c.px(ox + 15, oy + 14, GOLD_L)

    # (1,1) sandglass — brass frame hourglass with golden star sand
    ox, oy = tile(1, 1)
    shadow(ox, oy, 18)
    c.rect(ox + 8, oy + 5, 16, 3, GOLD_D)
    c.hline(ox + 9, oy + 6, 14, GOLD_L)
    c.rect(ox + 8, oy + 23, 16, 3, GOLD_D)
    c.hline(ox + 9, oy + 24, 14, GOLD_L)
    c.vline(ox + 9, oy + 8, 15, GOLD_M)
    c.vline(ox + 22, oy + 8, 15, GOLD_M)
    for dy in range(0, 7):
        w = 10 - dy
        c.hline(ox + 16 - w // 2, oy + 8 + dy, w, BLUE_L)
        if dy >= 3:
            c.hline(ox + 16 - (w - 2) // 2, oy + 8 + dy, max(1, w - 2), GOLD_M)
    for dy in range(0, 7):
        w = 4 + dy
        c.hline(ox + 16 - w // 2, oy + 16 + dy, w, BLUE_L)
        if dy >= 2:
            c.hline(ox + 16 - (w - 2) // 2, oy + 16 + dy, max(1, w - 2), GOLD_L)
    c.vline(ox + 16, oy + 14, 7, GOLD_L)

    # (2,1) fortune_omamori — cinnabar & gold Shinto blessing charm
    ox, oy = tile(2, 1)
    shadow(ox, oy, 16)
    c.rect(ox + 10, oy + 10, 12, 16, RED_D)
    c.rect(ox + 11, oy + 11, 10, 14, RED_M)
    c.rect(ox + 12, oy + 9, 8, 3, RED_M)
    c.rect(ox + 14, oy + 13, 4, 9, PAPER_M)
    c.vline(ox + 16, oy + 14, 7, INK)
    c.rect(ox + 11, oy + 11, 10, 1, GOLD_L)
    c.rect(ox + 11, oy + 23, 10, 1, GOLD_L)
    c.line(ox + 16, oy + 5, ox + 13, oy + 9, GOLD_L)
    c.line(ox + 16, oy + 5, ox + 19, oy + 9, GOLD_L)
    c.rect(ox + 14, oy + 8, 4, 2, GOLD_M)

    # (3,1) artisan_crate — brass-bound master craft supply chest
    ox, oy = tile(3, 1)
    shadow(ox, oy, 22)
    c.wood_rect(ox + 5, oy + 9, 22, 16, WOOD_M, WOOD_D, WOOD_L, seed=33)
    c.hline(ox + 5, oy + 14, 22, WOOD_D)
    for bx, by in ((5, 9), (24, 9), (5, 22), (24, 22)):
        c.rect(ox + bx, oy + by, 3, 3, GOLD_M)
        c.px(ox + bx, oy + by, GOLD_L)
    c.rect(ox + 13, oy + 12, 6, 5, GOLD_D)
    c.rect(ox + 14, oy + 13, 4, 3, GOLD_L)
    c.px(ox + 16, oy + 14, INK)

    # (4,1) reroll_talisman — hinoki wooden plaque with vermilion seal & silk cord
    ox, oy = tile(4, 1)
    shadow(ox, oy, 16)
    c.wood_rect(ox + 10, oy + 7, 12, 19, CEDAR_L, WOOD_M, PAPER_L, vertical=True, seed=41)
    c.rect(ox + 12, oy + 5, 8, 3, CEDAR_L)
    c.rect(ox + 14, oy + 10, 4, 10, RED_M)
    c.px(ox + 15, oy + 12, PAPER_L)
    c.px(ox + 16, oy + 15, PAPER_L)
    c.px(ox + 15, oy + 18, PAPER_L)
    c.line(ox + 13, oy + 5, ox + 16, oy + 3, RED_L)
    c.line(ox + 19, oy + 5, ox + 16, oy + 3, RED_L)

    # (5,1) swift_edict — indigo & gold imperial scroll with cinnabar wax seal
    ox, oy = tile(5, 1)
    shadow(ox, oy, 22)
    c.rect(ox + 6, oy + 10, 20, 12, PAPER_M)
    c.hline(ox + 6, oy + 11, 20, PAPER_L)
    c.hline(ox + 6, oy + 20, 20, PAPER_D)
    c.rect(ox + 4, oy + 9, 3, 14, BLUE_D)
    c.vline(ox + 5, oy + 9, 14, BLUE_L)
    c.rect(ox + 25, oy + 9, 3, 14, BLUE_D)
    c.vline(ox + 26, oy + 9, 14, BLUE_L)
    c.rect(ox + 4, oy + 8, 3, 2, GOLD_L)
    c.rect(ox + 25, oy + 8, 3, 2, GOLD_L)
    c.rect(ox + 4, oy + 22, 3, 2, GOLD_L)
    c.rect(ox + 25, oy + 22, 3, 2, GOLD_L)
    c.ellipse(ox + 16, oy + 16, 3.6, 3.6, RED_M)
    c.px(ox + 15, oy + 15, RED_L)

    # (6,1) temper_sand — glazed dark ceramic bowl of shimmering tamahagane sand w/ gold scoop
    ox, oy = tile(6, 1)
    shadow(ox, oy, 20)
    c.ellipse(ox + 16, oy + 20, 8.2, 5.4, LACQ_D)
    c.ellipse(ox + 15.5, oy + 19.5, 7.0, 4.4, LACQ_M)
    c.hline(ox + 10, oy + 18, 12, GOLD_M)
    c.ellipse(ox + 16, oy + 15.5, 6.2, 3.4, IRON_D)
    c.ellipse(ox + 16, oy + 14.5, 5.4, 2.8, IRON_M)
    for sx, sy in ((13, 14), (16, 13), (19, 14), (15, 16), (18, 15)):
        c.px(ox + sx, oy + sy, IRON_L)
    c.px(ox + 14, oy + 13, GOLD_L)
    c.px(ox + 17, oy + 15, AMBER_L)
    c.line(ox + 18, oy + 14, ox + 25, oy + 7, GOLD_D)
    c.line(ox + 18, oy + 13, ox + 24, oy + 7, GOLD_L)
    c.rect(ox + 13, oy + 20, 6, 4, RED_M)
    c.px(ox + 15, oy + 21, GOLD_L)

    # (7,1) weather_incense — green bamboo tube holding 3 aromatic incense sticks w/ pale curls
    ox, oy = tile(7, 1)
    shadow(ox, oy, 16)
    c.rect(ox + 11, oy + 14, 10, 12, JADE_D)
    c.rect(ox + 12, oy + 15, 8, 10, JADE_M)
    c.vline(ox + 13, oy + 15, 10, JADE_L)
    c.hline(ox + 11, oy + 19, 10, GOLD_M)
    c.hline(ox + 11, oy + 20, 10, RED_M)
    for ix, iy in ((13, 8), (16, 6), (19, 9)):
        c.vline(ox + ix, oy + iy, 15 - iy, WOOD_D)
        c.vline(ox + ix, oy + iy + 1, 14 - iy, AMBER_M)
        c.px(ox + ix, oy + iy, RED_L)
    # Soft drifting incense smoke curls
    for px_s, py_s in ((15, 4), (16, 3), (17, 4), (18, 5), (13, 6), (12, 5)):
        c.px(ox + px_s, oy + py_s, PAPER_L)
    c.px(ox + 16, oy + 2, PAPER_M)

    # ── ROW 2: 4 NEIGHBOR GIFTS + 4 BATTLE OILS ──────────────────────────────
    # (0,2) uji_tea_box — paulownia tea box with jade leaf & crimson cord
    ox, oy = tile(0, 2)
    shadow(ox, oy, 20)
    c.wood_rect(ox + 7, oy + 9, 18, 16, CEDAR_L, WOOD_M, PAPER_L, seed=51)
    c.hline(ox + 7, oy + 13, 18, WOOD_M)
    c.rect(ox + 15, oy + 9, 2, 16, RED_M)
    c.ellipse(ox + 16, oy + 17, 4.2, 3.2, JADE_M)
    c.px(ox + 15, oy + 16, JADE_L)
    c.rect(ox + 13, oy + 7, 6, 2, RED_L)

    # (1,2) wagashi_box — black lacquer box with pink sakura & matcha sweets
    ox, oy = tile(1, 2)
    shadow(ox, oy, 22)
    c.rect(ox + 5, oy + 10, 22, 15, LACQ_D)
    c.rect(ox + 6, oy + 11, 20, 13, LACQ_M)
    c.rect(ox + 7, oy + 12, 18, 11, PAPER_M)
    c.ellipse(ox + 11, oy + 16, 3.2, 3.0, hex_rgba("e8929b"))
    c.px(ox + 10, oy + 15, PAPER_L)
    c.ellipse(ox + 20, oy + 16, 3.2, 3.0, JADE_M)
    c.px(ox + 19, oy + 15, JADE_L)
    c.ellipse(ox + 16, oy + 20, 3.2, 2.5, AMBER_L)
    c.hline(ox + 6, oy + 10, 20, GOLD_M)

    # (2,2) whetstone_gift — blue-grey honing stone in cedar box
    ox, oy = tile(2, 2)
    shadow(ox, oy, 22)
    c.wood_rect(ox + 5, oy + 14, 22, 10, WOOD_M, WOOD_D, WOOD_L, seed=61)
    c.rect(ox + 7, oy + 10, 18, 8, BLUE_D)
    c.rect(ox + 8, oy + 11, 16, 6, IRON_M)
    c.hline(ox + 9, oy + 11, 14, IRON_L)
    c.line(ox + 11, oy + 12, ox + 20, oy + 15, PAPER_L)
    c.rect(ox + 14, oy + 18, 4, 6, RED_M)

    # (3,2) carved_inu — carved hinoki lucky dog figurine with red bib
    ox, oy = tile(3, 2)
    shadow(ox, oy, 18)
    c.ellipse(ox + 16, oy + 20, 6.2, 5.5, CEDAR_L)
    c.ellipse(ox + 16, oy + 12, 5.2, 4.6, PAPER_M)
    c.rect(ox + 11, oy + 7, 3, 4, WOOD_M)
    c.rect(ox + 18, oy + 7, 3, 4, WOOD_M)
    c.px(ox + 14, oy + 11, INK)
    c.px(ox + 18, oy + 11, INK)
    c.px(ox + 16, oy + 13, INK)
    c.rect(ox + 12, oy + 16, 8, 3, RED_M)
    c.rect(ox + 15, oy + 18, 2, 2, GOLD_L)

    # (4..7, 2) 4 Battle Oils — bespoke glazed ceramic flasks
    oil_specs = [
        (4, RED_D, RED_M, RED_L, "tall"),
        (5, BLUE_D, BLUE_M, BLUE_L, "squat"),
        (6, JADE_D, JADE_M, JADE_L, "gourd"),
        (7, hex_rgba("6e221a"), hex_rgba("c9432b"), GOLD_L, "ampoule"),
    ]
    for ci, cd, cm, cl, shape in oil_specs:
        ox, oy = tile(ci, 2)
        shadow(ox, oy, 16)
        if shape == "tall":
            c.rect(ox + 10, oy + 12, 12, 13, cd)
            c.rect(ox + 11, oy + 13, 10, 11, cm)
            c.vline(ox + 12, oy + 13, 9, cl)
            c.rect(ox + 13, oy + 7, 6, 5, cd)
            c.rect(ox + 14, oy + 5, 4, 3, WOOD_L)
        elif shape == "squat":
            c.ellipse(ox + 16, oy + 19, 8.0, 6.2, cd)
            c.ellipse(ox + 15.5, oy + 18.5, 6.8, 5.0, cm)
            c.ellipse(ox + 13, oy + 17, 2.2, 2.6, cl)
            c.rect(ox + 13, oy + 9, 6, 4, cd)
            c.rect(ox + 14, oy + 7, 4, 3, PAPER_M)
        elif shape == "gourd":
            c.ellipse(ox + 16, oy + 20, 7.0, 5.5, cd)
            c.ellipse(ox + 15.5, oy + 19.5, 5.8, 4.4, cm)
            c.ellipse(ox + 16, oy + 12, 4.6, 4.0, cd)
            c.ellipse(ox + 15.5, oy + 11.5, 3.6, 3.0, cm)
            c.px(ox + 13, oy + 18, cl)
            c.px(ox + 14, oy + 10, cl)
            c.rect(ox + 13, oy + 14, 6, 2, RED_M)
            c.rect(ox + 14, oy + 6, 4, 3, WOOD_L)
        else:
            c.ellipse(ox + 16, oy + 18, 7.2, 7.2, cd)
            c.ellipse(ox + 15.5, oy + 17.5, 6.0, 6.0, cm)
            c.rect(ox + 11, oy + 16, 10, 3, GOLD_M)
            c.hline(ox + 12, oy + 17, 8, GOLD_L)
            c.rect(ox + 13, oy + 7, 6, 5, GOLD_D)
            c.rect(ox + 14, oy + 5, 4, 3, GOLD_L)

    # ── ROW 3: 6 FORGED INSCRIPTION MEDALLIONS ───────────────────────────────
    ins_specs = [
        (0, BLUE_D, BLUE_M, BLUE_L, "shield"),   # ins_ironwall
        (1, JADE_D, JADE_M, JADE_L, "wind"),     # ins_gale
        (2, PURP_D, BLUE_M, PAPER_L, "arrow"),   # ins_farshot
        (3, RED_D, RED_M, AMBER_L, "flame"),     # ins_ember
        (4, AMBER_D, AMBER_M, GOLD_L, "cleave"), # ins_breaker
        (5, WOOD_D, GOLD_M, PAPER_L, "ward"),    # ins_ward
    ]
    for ci, cd, cm, cl, emblem in ins_specs:
        ox, oy = tile(ci, 3)
        shadow(ox, oy, 18)
        # Octagonal brass/lacquer tsuba medallion
        c.ellipse(ox + 16, oy + 16, 9.8, 9.8, GOLD_D)
        c.ellipse(ox + 16, oy + 16, 8.6, 8.6, cd)
        c.ellipse(ox + 15.5, oy + 15.5, 7.2, 7.2, cm)
        c.rect(ox + 14, oy + 4, 4, 3, GOLD_L)
        if emblem == "shield":
            c.rect(ox + 12, oy + 11, 8, 9, IRON_L)
            c.rect(ox + 13, oy + 12, 6, 7, cd)
            c.vline(ox + 16, oy + 12, 7, cl)
        elif emblem == "wind":
            c.line(ox + 11, oy + 13, ox + 21, oy + 13, cl)
            c.line(ox + 10, oy + 17, ox + 20, oy + 17, PAPER_L)
            c.line(ox + 13, oy + 20, ox + 21, oy + 20, cl)
        elif emblem == "arrow":
            c.line(ox + 11, oy + 20, ox + 21, oy + 10, cl)
            c.rect(ox + 18, oy + 10, 3, 3, GOLD_L)
            c.line(ox + 11, oy + 17, ox + 14, oy + 20, cl)
        elif emblem == "flame":
            c.ellipse(ox + 16, oy + 18, 4.0, 4.5, AMBER_M)
            c.ellipse(ox + 16, oy + 16, 2.5, 4.5, cl)
            c.px(ox + 16, oy + 11, PAPER_L)
        elif emblem == "cleave":
            c.line(ox + 11, oy + 11, ox + 21, oy + 21, cl)
            c.line(ox + 12, oy + 11, ox + 21, oy + 20, PAPER_L)
            c.line(ox + 19, oy + 12, ox + 13, oy + 18, RED_L)
        else:
            c.rect(ox + 13, oy + 10, 6, 12, PAPER_M)
            c.rect(ox + 15, oy + 12, 2, 8, RED_M)

    # (6,3) recruit_invite — folded washi tea invitation card w/ crimson cord, seal & tea sprig
    ox, oy = tile(6, 3)
    shadow(ox, oy, 20)
    c.rect(ox + 6, oy + 9, 20, 16, PAPER_D)
    c.rect(ox + 7, oy + 10, 18, 14, PAPER_L)
    c.hline(ox + 7, oy + 13, 18, PAPER_M)
    c.vline(ox + 15, oy + 10, 14, RED_M)
    c.vline(ox + 16, oy + 10, 14, RED_L)
    c.hline(ox + 7, oy + 16, 18, GOLD_M)
    c.ellipse(ox + 16, oy + 16, 3.5, 3.5, RED_M)
    c.px(ox + 15, oy + 15, GOLD_L)
    c.ellipse(ox + 21, oy + 11, 3.0, 2.2, JADE_M)
    c.px(ox + 21, oy + 10, JADE_L)
    c.line(ox + 18, oy + 13, ox + 22, oy + 10, JADE_D)

    # (7,3) war_drum_order — vermilion & gold taiko command drum w/ crossed hinoki drumsticks
    ox, oy = tile(7, 3)
    shadow(ox, oy, 20)
    c.line(ox + 7, oy + 23, ox + 24, oy + 8, WOOD_D)
    c.line(ox + 8, oy + 23, ox + 25, oy + 8, CEDAR_L)
    c.line(ox + 24, oy + 23, ox + 7, oy + 8, WOOD_D)
    c.line(ox + 23, oy + 23, ox + 6, oy + 8, CEDAR_L)
    c.ellipse(ox + 16, oy + 16, 7.6, 7.6, RED_D)
    c.ellipse(ox + 16, oy + 16, 6.4, 6.4, RED_M)
    c.ellipse(ox + 16, oy + 16, 4.8, 4.8, PAPER_M)
    c.ellipse(ox + 15.5, oy + 15.5, 4.0, 4.0, PAPER_L)
    # Minimal gold tomoe crest dots on drumhead
    for dx, dy in ((16, 13), (13, 17), (18, 17)):
        c.rect(ox + dx, oy + dy, 2, 2, GOLD_D)
        c.px(ox + dx, oy + dy, RED_M)
    c.hline(ox + 12, oy + 24, 8, GOLD_L)

    # ── ROW 4: 6 WIND & ELEGANCE CURIOS ──────────────────────────────────────
    # (0,4) celadon_censer — jade-celadon tripod incense burner w/ gold lid
    ox, oy = tile(0, 4)
    shadow(ox, oy, 20)
    c.ellipse(ox + 16, oy + 18, 7.6, 5.6, JADE_D)
    c.ellipse(ox + 15.5, oy + 17.5, 6.4, 4.6, JADE_M)
    c.ellipse(ox + 13.5, oy + 16, 2.4, 2.0, JADE_L)
    c.rect(ox + 11, oy + 23, 2, 4, JADE_D)
    c.rect(ox + 19, oy + 23, 2, 4, JADE_D)
    c.rect(ox + 15, oy + 24, 2, 3, JADE_D)
    c.ellipse(ox + 16, oy + 12, 5.8, 2.8, GOLD_M)
    c.rect(ox + 15, oy + 8, 2, 3, GOLD_L)

    # (1,4) makie_inro — black lacquer & gold tiered medicine case w/ red bead
    ox, oy = tile(1, 4)
    shadow(ox, oy, 16)
    c.rect(ox + 10, oy + 11, 12, 15, LACQ_D)
    c.rect(ox + 11, oy + 12, 10, 13, LACQ_M)
    for gy in (15, 19, 22):
        c.hline(ox + 11, oy + gy, 10, GOLD_M)
    c.line(ox + 12, oy + 21, ox + 19, oy + 14, GOLD_L)
    c.px(ox + 18, oy + 14, PAPER_L)
    c.line(ox + 16, oy + 11, ox + 16, oy + 5, RED_M)
    c.ellipse(ox + 16, oy + 7, 2.2, 2.2, RED_L)

    # (2,4) brocade_tea_jar — crimson & gold brocade silk wrapped tea caddy
    ox, oy = tile(2, 4)
    shadow(ox, oy, 18)
    c.ellipse(ox + 16, oy + 19, 7.4, 7.0, RED_D)
    c.ellipse(ox + 15.5, oy + 18.5, 6.2, 5.8, RED_M)
    for dy in (-2, 2):
        c.px(ox + 13, oy + 18 + dy, GOLD_L)
        c.px(ox + 18, oy + 19 - dy, GOLD_L)
    c.rect(ox + 12, oy + 10, 8, 3, GOLD_M)
    c.rect(ox + 13, oy + 7, 6, 4, WOOD_D)
    c.hline(ox + 14, oy + 8, 4, PAPER_L)

    # (3,4) amber_netsuke — carved golden amber pendant with silk cord
    ox, oy = tile(3, 4)
    shadow(ox, oy, 16)
    c.ellipse(ox + 16, oy + 19, 7.0, 6.2, AMBER_D)
    c.ellipse(ox + 15.5, oy + 18.5, 5.8, 5.0, AMBER_M)
    c.ellipse(ox + 13.5, oy + 16.5, 2.4, 2.2, AMBER_L)
    c.px(ox + 13, oy + 16, PAPER_L)
    c.line(ox + 13, oy + 13, ox + 16, oy + 6, PURP_L)
    c.line(ox + 19, oy + 13, ox + 16, oy + 6, PURP_L)
    c.ellipse(ox + 16, oy + 10, 1.8, 1.8, GOLD_L)

    # (4,4) ancient_mirror — bronze antique star mirror with patina
    ox, oy = tile(4, 4)
    shadow(ox, oy, 18)
    c.ellipse(ox + 16, oy + 16, 9.2, 9.2, JADE_D)
    c.ellipse(ox + 16, oy + 16, 7.8, 7.8, IRON_M)
    c.ellipse(ox + 15.5, oy + 15.5, 6.2, 6.2, IRON_L)
    c.line(ox + 12, oy + 12, ox + 19, oy + 19, PAPER_L)
    c.ellipse(ox + 16, oy + 16, 2.0, 2.0, GOLD_M)
    c.px(ox + 13, oy + 11, PAPER_L)

    # (5,4) gold_leaf_fan — open ceremonial gold-leaf fan with maple accent
    ox, oy = tile(5, 4)
    shadow(ox, oy, 22)
    for dy in range(0, 13):
        half_w = 2 + int(dy * 0.92)
        y_pos = oy + 23 - dy
        for dx in range(-half_w, half_w + 1):
            px = ox + 16 + dx
            if dy < 4:
                c.px(px, y_pos, WOOD_D)
            else:
                col = GOLD_L if (abs(dx) % 3 == 0) else GOLD_M
                if dy > 10:
                    col = GOLD_D
                c.px(px, y_pos, col)
    c.ellipse(ox + 18, oy + 14, 2.6, 2.2, RED_M)
    c.px(ox + 17, oy + 13, RED_L)
    c.rect(ox + 15, oy + 23, 2, 3, RED_M)

    # ── ROW 5: 8 SEASONAL KEEPSAKES & SPECIALTIES (Spring / Summer / Autumn / Winter) ──
    SAKURA_D = hex_rgba("b85e74")
    SAKURA_M = hex_rgba("eb9cb0")
    SAKURA_L = hex_rgba("fad7e0")
    FIREFLY_L = hex_rgba("e6ff8a")
    ICE_D = hex_rgba("4a7999")
    ICE_M = hex_rgba("8ec6e6")
    ICE_L = hex_rgba("e2f5ff")

    # (0,5) sakura_mochi — cedar bento box with leaf-wrapped pink sakura mochi & blossom
    ox, oy = tile(0, 5)
    shadow(ox, oy, 22)
    c.wood_rect(ox + 6, oy + 14, 20, 12, WOOD_M, WOOD_D, CEDAR_L, seed=61)
    c.rect(ox + 7, oy + 13, 18, 2, CEDAR_L)
    c.ellipse(ox + 13, oy + 14, 4.6, 3.6, SAKURA_M)
    c.ellipse(ox + 12.5, oy + 13, 2.8, 2.0, SAKURA_L)
    c.rect(ox + 9, oy + 14, 8, 3, JADE_D)
    c.hline(ox + 10, oy + 15, 6, JADE_M)
    c.ellipse(ox + 20, oy + 14, 4.2, 3.4, SAKURA_M)
    c.ellipse(ox + 19.5, oy + 13, 2.4, 1.8, SAKURA_L)
    c.rect(ox + 17, oy + 14, 7, 3, JADE_D)
    c.hline(ox + 18, oy + 15, 5, JADE_M)
    c.px(ox + 16, oy + 9, SAKURA_L)
    c.px(ox + 15, oy + 10, SAKURA_M)
    c.px(ox + 17, oy + 10, SAKURA_M)
    c.px(ox + 16, oy + 11, GOLD_L)

    # (1,5) sakura_branch_fan — round bamboo uchiwa fan painted with cherry blossoms
    ox, oy = tile(1, 5)
    shadow(ox, oy, 16)
    c.rect(ox + 15, oy + 20, 2, 8, WOOD_D)
    c.vline(ox + 16, oy + 20, 8, WOOD_L)
    c.ellipse(ox + 16, oy + 13, 9.0, 7.8, PAPER_D)
    c.ellipse(ox + 16, oy + 12.5, 8.0, 6.8, PAPER_L)
    c.line(ox + 11, oy + 17, ox + 20, oy + 10, WOOD_D)
    for bx, by in ((13, 12), (17, 10), (20, 13), (15, 15)):
        c.ellipse(ox + bx, oy + by, 2.2, 2.0, SAKURA_M)
        c.px(ox + bx, oy + by, SAKURA_L)
    c.px(ox + 11, oy + 10, GOLD_L)
    c.px(ox + 21, oy + 16, GOLD_M)

    # (2,5) furin_chime — hand-blown blue glass wind chime w/ goldfish & washi tanzaku
    ox, oy = tile(2, 5)
    shadow(ox, oy, 14)
    c.vline(ox + 16, oy + 4, 4, RED_M)
    c.ellipse(ox + 16, oy + 11, 6.8, 5.8, BLUE_M)
    c.ellipse(ox + 15.5, oy + 10.5, 5.5, 4.6, BLUE_L)
    c.ellipse(ox + 13.5, oy + 9, 2.2, 2.0, ICE_L)
    c.hline(ox + 10, oy + 15, 12, BLUE_D)
    c.px(ox + 18, oy + 12, RED_L)
    c.px(ox + 19, oy + 12, RED_M)
    c.vline(ox + 16, oy + 15, 4, PAPER_D)
    c.rect(ox + 14, oy + 18, 4, 9, PAPER_L)
    c.hline(ox + 14, oy + 18, 4, RED_M)
    c.vline(ox + 16, oy + 20, 5, BLUE_M)

    # (3,5) firefly_lantern — woven bamboo cage glowing with summer fireflies
    ox, oy = tile(3, 5)
    shadow(ox, oy, 18)
    c.line(ox + 13, oy + 8, ox + 16, oy + 5, WOOD_D)
    c.line(ox + 19, oy + 8, ox + 16, oy + 5, WOOD_D)
    c.rect(ox + 9, oy + 9, 14, 15, JADE_D)
    c.rect(ox + 10, oy + 10, 12, 13, BLUE_D)
    c.ellipse(ox + 16, oy + 16, 4.8, 4.6, JADE_M)
    for fx, fy in ((13, 14), (18, 16), (15, 19)):
        c.ellipse(ox + fx, oy + fy, 2.0, 2.0, JADE_L)
        c.px(ox + fx, oy + fy, FIREFLY_L)
    for gx in (12, 16, 20):
        c.vline(ox + gx, oy + 9, 15, WOOD_L)
    c.rect(ox + 8, oy + 8, 16, 2, WOOD_D)
    c.rect(ox + 8, oy + 23, 16, 3, WOOD_D)
    c.hline(ox + 9, oy + 24, 14, CEDAR_L)

    # (4,5) osmanthus_sake — ceramic gourd sake flask & red cup w/ golden osmanthus
    ox, oy = tile(4, 5)
    shadow(ox, oy, 20)
    c.ellipse(ox + 13, oy + 20, 6.2, 6.2, PAPER_D)
    c.ellipse(ox + 12.5, oy + 19.5, 5.2, 5.2, PAPER_L)
    c.ellipse(ox + 13, oy + 11, 3.6, 4.0, PAPER_M)
    c.rect(ox + 11, oy + 6, 4, 3, AMBER_D)
    c.hline(ox + 10, oy + 14, 6, RED_M)
    for gx, gy in ((11, 19), (14, 18), (13, 22)):
        c.rect(ox + gx, oy + gy, 2, 2, GOLD_L)
    c.ellipse(ox + 22, oy + 22, 4.4, 3.2, RED_D)
    c.ellipse(ox + 22, oy + 21, 3.6, 2.2, RED_M)
    c.ellipse(ox + 22, oy + 20.5, 2.4, 1.2, AMBER_L)

    # (5,5) maple_comb — curved vermilion lacquer kushi comb w/ autumn maple leaf
    ox, oy = tile(5, 5)
    shadow(ox, oy, 22)
    c.ellipse(ox + 16, oy + 14, 10.5, 4.8, RED_D)
    c.ellipse(ox + 16, oy + 13.5, 9.4, 3.8, RED_M)
    c.rect(ox + 7, oy + 15, 18, 9, RED_D)
    for tx in range(8, 25, 2):
        c.vline(ox + tx, oy + 16, 8, CEDAR_L)
        c.vline(ox + tx + 1, oy + 16, 8, LACQ_D)
    c.hline(ox + 7, oy + 15, 18, GOLD_M)
    c.ellipse(ox + 18, oy + 12, 3.2, 2.4, GOLD_L)
    c.px(ox + 17, oy + 11, RED_L)
    c.px(ox + 19, oy + 12, AMBER_M)
    c.px(ox + 12, oy + 13, GOLD_L)

    # (6,5) yuzu_brazier_pack — tied black binchotan charcoal bundle & golden yuzu fruits
    ox, oy = tile(6, 5)
    shadow(ox, oy, 22)
    for bx, by in ((7, 13), (12, 10), (17, 13)):
        c.rect(ox + bx, oy + by, 5, 12, LACQ_D)
        c.rect(ox + bx + 1, oy + by + 1, 3, 10, LACQ_M)
        c.vline(ox + bx + 1, oy + by + 2, 8, IRON_M)
    c.rect(ox + 7, oy + 16, 15, 2, PAPER_D)
    c.hline(ox + 7, oy + 16, 15, PAPER_L)
    c.ellipse(ox + 19, oy + 21, 4.8, 4.4, AMBER_M)
    c.ellipse(ox + 18.5, oy + 20, 3.6, 3.2, GOLD_L)
    c.px(ox + 17, oy + 19, PAPER_L)
    c.rect(ox + 19, oy + 16, 2, 2, JADE_M)
    c.ellipse(ox + 12, oy + 22, 3.8, 3.4, AMBER_M)
    c.ellipse(ox + 11.5, oy + 21.5, 2.6, 2.2, GOLD_L)

    # (7,5) snow_crystal_jade — carved frost-blue magatama jewel on silver cord
    ox, oy = tile(7, 5)
    shadow(ox, oy, 16)
    c.line(ox + 16, oy + 5, ox + 16, oy + 10, IRON_L)
    c.ellipse(ox + 16, oy + 14, 6.2, 6.2, ICE_D)
    c.ellipse(ox + 15.5, oy + 13.5, 5.0, 5.0, ICE_M)
    c.ellipse(ox + 18.5, oy + 20.5, 4.8, 4.2, ICE_D)
    c.ellipse(ox + 18.0, oy + 20.0, 3.6, 3.2, ICE_M)
    c.ellipse(ox + 13, oy + 20, 3.0, 3.0, (0, 0, 0, 0))
    c.clear_rect(ox + 11, oy + 18, 4, 4)
    c.ellipse(ox + 15.5, oy + 12.5, 2.0, 2.0, ICE_L)
    c.rect(ox + 15, oy + 13, 2, 2, BLUE_D)
    c.px(ox + 11, oy + 11, PAPER_L)
    c.px(ox + 22, oy + 15, ICE_L)

    # Crisp 1px dark umber outline per tile
    for r in range(6):
        for col_i in range(8):
            c.outline_tile(col_i * 32, r * 32, 32, 32, INK)

    out_path = ITEMS_DIR / "item_icons_atlas.png"
    c.save_png(out_path)
    print(f"Wrote {out_path} ({c.w}x{c.h})")


def draw_yorozuya_shop():
    W, H = 560, 350
    base = Canvas(W, H)

    # Palette tailored for warm Japanese Yorozuya merchant house
    CEIL_D = hex_rgba("231811")
    CEIL_M = hex_rgba("362418")
    BEAM_D = hex_rgba("2e1f15")
    BEAM_M = hex_rgba("4c3423")
    BEAM_L = hex_rgba("6d4c33")
    PLASTER_L = hex_rgba("d9ccb2")
    PLASTER_M = hex_rgba("c2b397")
    PLASTER_D = hex_rgba("9e8e74")
    WAIN_D = hex_rgba("452f1f")
    WAIN_M = hex_rgba("63442d")
    WAIN_L = hex_rgba("825c3e")
    FLOOR_D = hex_rgba("3c332c")
    FLOOR_M = hex_rgba("52473e")
    FLOOR_L = hex_rgba("6a5d52")
    TATAMI_D = hex_rgba("78774e")
    TATAMI_M = hex_rgba("969463")
    TATAMI_L = hex_rgba("b2af7a")
    NOREN_D = hex_rgba("24344d")
    NOREN_M = hex_rgba("344d70")
    NOREN_L = hex_rgba("4e6f99")

    # 1. Ceiling rafters (y = 0..56)
    base.wood_rect(0, 0, W, 54, CEIL_M, CEIL_D, BEAM_M, vertical=True, seed=101)
    for rx in range(18, W, 38):
        base.wood_rect(rx, 0, 10, 52, BEAM_M, BEAM_D, BEAM_L, vertical=True, seed=rx)
    # Main horizontal tie beam (y = 50..64)
    base.wood_rect(0, 50, W, 14, BEAM_M, BEAM_D, BEAM_L, vertical=False, seed=102)
    base.hline(0, 50, W, BEAM_L)
    base.hline(0, 63, W, CEIL_D)

    # 2. Warm lime-plaster back wall (y = 64..192)
    for y in range(64, 192):
        grad = (y - 64) / 128.0
        for x in range(W):
            n = h2d(x // 2, y // 2, 109)
            col = mix_c(PLASTER_L, PLASTER_M, grad * 0.65)
            if n > 0.78:
                col = mix_c(col, PLASTER_D, 0.22)
            elif n < 0.16:
                col = mix_c(col, PAPER_L, 0.14)
            base.px(x, y, col)

    # 3. Cedar wainscoting (y = 192..234)
    base.wood_rect(0, 192, W, 42, WAIN_M, WAIN_D, WAIN_L, vertical=True, seed=105)
    base.hline(0, 192, W, BEAM_L)
    base.hline(0, 193, W, BEAM_D)
    for px in range(0, W, 18):
        base.vline(px, 194, 40, WAIN_D)

    # 4. Flagstone shop floor (y = 234..350) + woven tatami mat runner in front of counter
    for y in range(234, H):
        row_i = (y - 234) // 18
        off = 22 if (row_i % 2 == 1) else 0
        for x in range(W):
            tile_x = (x + off) % 44
            tile_y = (y - 234) % 18
            if tile_x == 0 or tile_y == 0:
                col = FLOOR_D
            else:
                n = h2d((x + off) // 44, row_i, 117)
                col = mix_c(FLOOR_M, FLOOR_L, n * 0.55)
                if tile_y == 1:
                    col = mix_c(col, FLOOR_L, 0.35)
                if h2d(x, y, 121) > 0.86:
                    col = mix_c(col, FLOOR_D, 0.25)
            base.px(x, y, col)
    # Warm woven tatami mat behind & under counter area with brocade border (畳縁)
    base.rect(194, 240, 174, 48, NOREN_D)
    for tx in range(198, 366, 6):
        base.px(tx, 241, GOLD_M)
        base.px(tx + 3, 286, GOLD_M)
    for y in range(244, 284):
        for x in range(198, 364):
            w_stripe = 1 if (y % 2 == 0) else 0
            col = TATAMI_M if w_stripe == 0 else TATAMI_L
            if h2d(x // 2, y, 130) > 0.82:
                col = TATAMI_D
            base.px(x, y, col)
    # Soft counter cast shadow on tatami
    for sy_sh in range(258, 266):
        alpha_f = 0.34 * (1.0 - (sy_sh - 258) / 8.0)
        for sx_sh in range(198, 364):
            base.px(sx_sh, sy_sh, (28, 20, 14, int(alpha_f * 255)))

    # 5. Four structural cedar pillars with brass joinery plates
    for px in (12, 184, 368, 534):
        base.wood_rect(px, 50, 14, 196, BEAM_M, BEAM_D, BEAM_L, vertical=True, seed=px)
        base.rect(px + 2, 54, 10, 8, IRON_D)
        base.px(px + 4, 56, GOLD_L)
        base.px(px + 9, 56, GOLD_L)
        base.px(px + 4, 59, GOLD_L)
        base.px(px + 9, 59, GOLD_L)
        base.rect(px - 2, 240, 18, 6, FLOOR_D)

    # 6. Clerestory Wooden Lattice Windows WITH TRANSPARENT CUTOUTS (live daylight/moon!)
    win_rects = [(214, 72, 132, 46), (48, 72, 108, 42)]
    for wx, wy, ww, wh in win_rects:
        base.wood_rect(wx - 4, wy - 4, ww + 8, wh + 8, BEAM_M, BEAM_D, BEAM_L, seed=wx)
        base.clear_rect(wx, wy, ww, wh)
        # Fine wooden shoji/lattice mullions
        cols = 6 if ww > 120 else 5
        rows = 3
        for ci in range(1, cols):
            mx = wx + (ww * ci) // cols
            base.rect(mx, wy, 2, wh, BEAM_D)
        for ri in range(1, rows):
            my = wy + (wh * ri) // rows
            base.rect(wx, my, ww, 2, BEAM_D)
        # Window sill highlight
        base.hline(wx - 4, wy + wh + 3, ww + 8, BEAM_L)

    # 7. LEFT ZONE (x=28..178): Daily Bargain Stall (日替特惠摊)
    # Hanging indigo noren curtain valance above stall with woven folds & hemp cord ties
    for i in range(4):
        nx = 32 + i * 36
        base.rect(nx, 118, 32, 26, NOREN_M)
        for dy in range(26):
            # Subtle fabric pleat shading
            base.px(nx + 2, 118 + dy, NOREN_L)
            base.px(nx + 3, 118 + dy, mix_c(NOREN_M, NOREN_L, 0.45))
            base.px(nx + 30, 118 + dy, NOREN_D)
            if dy % 4 == 0:
                base.hline(nx + 1, 118 + dy, 30, (255, 250, 235, 14))
        base.hline(nx, 118, 32, NOREN_D)
        base.hline(nx, 143, 32, NOREN_D)
        base.hline(nx + 1, 141, 30, NOREN_L)
        # White traditional crest circle with inner dot
        base.ellipse(nx + 16, 131, 5.2, 5.2, PAPER_M)
        base.ellipse(nx + 16, 131, 3.1, 3.1, NOREN_M)
        base.px(nx + 16, 131, PAPER_L)
        # Bamboo loops on top
        base.rect(nx + 5, 114, 3, 5, PAPER_D)
        base.rect(nx + 24, 114, 3, 5, PAPER_D)
    base.wood_rect(26, 115, 152, 4, BEAM_D, CEIL_D, BEAM_L)
    base.rect(25, 114, 3, 6, GOLD_D)
    base.rect(176, 114, 3, 6, GOLD_D)

    # Tiered cedar display stand with draped crimson felt runner (緋毛氈) & gold brocade hem
    base.wood_rect(34, 180, 140, 62, WAIN_M, WAIN_D, WAIN_L, seed=201)
    for vx in (68, 104, 140):
        base.vline(vx, 192, 48, WAIN_D)
    base.rect(40, 177, 128, 14, RED_M)
    base.rect(40, 187, 128, 4, RED_D)
    base.hline(40, 177, 128, RED_L)
    base.hline(40, 190, 128, GOLD_M)
    for gx_hem in range(42, 166, 6):
        base.px(gx_hem, 189, GOLD_L)
    # Goods displayed on stall: wicker baskets, cloth bolts, tea jars, wooden gift boxes
    base.rect(44, 162, 28, 15, WOOD_L)
    base.frame(44, 162, 28, 15, WOOD_D)
    for wy in (166, 170, 174):
        base.hline(45, wy, 26, WOOD_M)
    for gx in range(47, 70, 5):
        base.ellipse(gx, 162, 3.0, 2.5, IRON_M)
        base.px(gx - 1, 161, IRON_L)
    # Cloth bolts (indigo, jade, crimson) with wrapped paper bands
    for idx, col in enumerate((BLUE_M, JADE_M, RED_M)):
        bx = 80 + idx * 14
        base.rect(bx, 152, 11, 25, col)
        base.hline(bx, 152, 11, PAPER_L)
        base.vline(bx + 2, 154, 21, mix_c(col, PAPER_L, 0.35))
        base.rect(bx, 163, 11, 3, PAPER_M)
    # Glazed ceramics & wrapped gift boxes on right end of stall
    base.ellipse(136, 168, 7, 9, JADE_M)
    base.ellipse(134, 165, 2.2, 3.0, JADE_L)
    base.rect(133, 157, 6, 4, GOLD_M)
    base.rect(148, 163, 18, 14, CEDAR_L)
    base.rect(156, 163, 2, 14, RED_M)
    base.rect(148, 169, 18, 2, RED_M)
    # Hanging price slip wooden tags with red cord ties on front edge
    for tx in (54, 96, 142):
        base.vline(tx + 7, 190, 4, RED_L)
        base.rect(tx, 194, 14, 19, PAPER_M)
        base.frame(tx, 194, 14, 19, WOOD_D)
        base.rect(tx + 2, 196, 10, 3, RED_M)
        base.vline(tx + 7, 201, 9, INK)

    # 8. CENTER ZONE (x=196..362): Proprietor Counter & Consignment Desk (掌柜柜台与回收台)
    # Back low credenza with hanging shop plaque ("万屋")
    base.wood_rect(210, 156, 140, 38, WAIN_M, WAIN_D, WAIN_L, seed=210)
    base.wood_rect(246, 122, 68, 22, BEAM_D, CEIL_D, BEAM_L, seed=211)
    base.frame(248, 124, 64, 18, GOLD_M)
    # Stylized brush-stroke emblem on wooden signboard
    base.hline(262, 130, 14, GOLD_L)
    base.vline(269, 130, 8, GOLD_L)
    base.rect(282, 129, 12, 8, GOLD_L)
    base.rect(285, 131, 6, 4, BEAM_D)

    # Main foreground cedar shop counter (y = 212..258) — Proprietor stands cleanly behind y=180..212!
    base.wood_rect(198, 212, 164, 46, WAIN_M, WAIN_D, WAIN_L, seed=220)
    base.wood_rect(194, 206, 172, 8, BEAM_L, BEAM_M, CEDAR_L, seed=221)
    base.hline(194, 206, 172, PAPER_D)
    base.rect(198, 258, 164, 4, FLOOR_D)
    # Countertop props: Wooden Abacus (算盘), Open Daifukucho Ledger (大福账), Brass Balance Scale (天平秤), Coin Chest
    # Abacus (left)
    base.rect(206, 198, 28, 10, WOOD_D)
    base.rect(208, 200, 24, 6, PAPER_D)
    for ax in range(210, 231, 4):
        base.vline(ax, 200, 6, WOOD_D)
        base.px(ax, 201, AMBER_M)
        base.px(ax, 204, AMBER_L)
    # Daifukucho Ledger (center-left)
    base.rect(244, 199, 26, 9, PAPER_M)
    base.hline(244, 199, 26, PAPER_L)
    base.vline(257, 199, 9, WOOD_M)
    base.rect(247, 201, 7, 1, INK)
    base.rect(260, 201, 7, 1, RED_M)
    # Brass Balance Scale (right of counter — consignment icon!)
    base.rect(314, 203, 14, 4, GOLD_D)
    base.vline(321, 184, 20, GOLD_M)
    base.hline(308, 187, 26, GOLD_L)
    base.ellipse(310, 196, 4.5, 2.0, GOLD_M)
    base.ellipse(332, 195, 4.5, 2.0, GOLD_M)
    base.line(310, 187, 310, 195, GOLD_D)
    base.line(332, 187, 332, 194, GOLD_D)
    # Iron-bound money chest beside counter
    base.wood_rect(334, 232, 24, 22, BEAM_M, BEAM_D, BEAM_L, seed=230)
    base.rect(334, 236, 24, 3, IRON_D)
    base.rect(344, 235, 4, 6, GOLD_L)

    # 9. RIGHT ZONE (x=384..530): Tiered Staples & Apothecary Cabinet (常备百货架)
    base.wood_rect(386, 74, 144, 168, BEAM_D, CEIL_D, BEAM_M, seed=240)
    # Inner shelf recess shadows & carved wood shelf planks with brackets
    for sy in (110, 146, 182, 218):
        base.rect(390, sy - 30, 136, 6, (20, 13, 9, 110))
        base.wood_rect(390, sy, 136, 5, WAIN_L, WAIN_D, CEDAR_L, seed=sy)
        base.hline(390, sy, 136, CEDAR_L)
        base.rect(390, sy + 5, 6, 4, BEAM_M)
        base.rect(520, sy + 5, 6, 4, BEAM_M)
    # Shelf 1 (y=80..110): Glazed tea jars & porcelain vases with paper seal necks
    for idx, col in enumerate((JADE_M, BLUE_M, RED_M, AMBER_M, JADE_L)):
        jx = 398 + idx * 25
        base.ellipse(jx + 7, 98, 6.5, 9.0, col)
        base.ellipse(jx + 5, 94, 2.0, 2.8, mix_c(col, PAPER_L, 0.5))
        base.rect(jx + 4, 87, 6, 3, PAPER_M)
        base.hline(jx + 4, 90, 6, RED_M)
    # Shelf 2 (y=116..146): Paulownia gift boxes & wagashi chests
    for idx in range(4):
        bx = 396 + idx * 32
        base.wood_rect(bx, 124, 26, 20, CEDAR_L if idx % 2 == 0 else LACQ_M, WOOD_D, PAPER_L, seed=bx)
        base.rect(bx + 12, 124, 2, 20, RED_M if idx % 2 == 0 else GOLD_M)
        base.rect(bx + 4, 132, 18, 2, RED_D if idx % 2 == 0 else GOLD_D)
    # Shelf 3 (y=152..182): Rolled scrolls, hourglasses & omamori charms
    for idx in range(5):
        sx = 398 + idx * 25
        if idx % 2 == 0:
            base.rect(sx, 162, 18, 16, PAPER_M)
            base.rect(sx - 2, 160, 3, 20, BLUE_D)
            base.rect(sx + 17, 160, 3, 20, BLUE_D)
            base.ellipse(sx + 9, 170, 2.5, 2.5, RED_M)
        else:
            base.rect(sx + 4, 158, 12, 20, RED_M)
            base.rect(sx + 8, 162, 4, 10, PAPER_M)
            base.hline(sx + 4, 159, 12, GOLD_L)
    # Shelf 4 (y=188..218): Apothecary wooden drawers with brass pulls & paper labels
    for r in range(2):
        for col_i in range(4):
            dx = 394 + col_i * 33
            dy = 188 + r * 14
            base.wood_rect(dx, dy, 30, 12, WAIN_M, WAIN_D, WAIN_L, seed=dx + dy)
            base.rect(dx + 11, dy + 4, 8, 4, GOLD_D)
            base.rect(dx + 12, dy + 5, 6, 2, GOLD_L)

    # Hanging Warm Paper Chochin Lantern (right pillar)
    lx, ly = 374, 72
    base.vline(lx, 62, 10, IRON_D)
    base.rect(lx - 6, ly, 12, 3, IRON_D)
    base.ellipse(lx, ly + 13, 8.5, 11.0, hex_rgba("f0c478"))
    base.ellipse(lx, ly + 13, 6.0, 8.5, hex_rgba("ffebb8"))
    for rib in (ly + 7, ly + 13, ly + 19):
        base.hline(lx - 7, rib, 14, hex_rgba("c28942"))
    base.rect(lx - 5, ly + 23, 10, 3, IRON_D)
    base.vline(lx, ly + 26, 6, RED_M)

    base.save_png(SHOP_DIR / "yorozuya_base.png")
    print(f"Wrote {SHOP_DIR / 'yorozuya_base.png'}")

    # ── TIER MID OVERLAY (Camp Lv.5+): Left warm lantern + Daruma + Hanging scroll ──
    mid = Canvas(W, H)
    # Second lantern on left pillar
    lx2, ly2 = 191, 72
    mid.vline(lx2, 62, 10, IRON_D)
    mid.rect(lx2 - 6, ly2, 12, 3, IRON_D)
    mid.ellipse(lx2, ly2 + 13, 8.5, 11.0, hex_rgba("f0c478"))
    mid.ellipse(lx2, ly2 + 13, 6.0, 8.5, hex_rgba("ffebb8"))
    for rib in (ly2 + 7, ly2 + 13, ly2 + 19):
        mid.hline(lx2 - 7, rib, 14, hex_rgba("c28942"))
    mid.rect(lx2 - 5, ly2 + 23, 10, 3, IRON_D)
    mid.vline(lx2, ly2 + 26, 6, RED_M)
    # Lucky crimson Daruma doll on back credenza
    mid.ellipse(226, 148, 7.5, 8.5, RED_M)
    mid.ellipse(226, 145, 4.5, 3.2, PAPER_L)
    mid.px(224, 145, INK)
    mid.px(228, 145, INK)
    mid.hline(222, 152, 8, GOLD_L)
    # Decorative flower vase on floor beside right shelf
    mid.ellipse(382, 240, 7, 10, BLUE_M)
    mid.rect(379, 227, 6, 4, BLUE_L)
    mid.line(382, 227, 376, 214, JADE_M)
    mid.line(382, 227, 388, 216, JADE_M)
    mid.ellipse(376, 213, 3, 2.5, hex_rgba("f0a3ac"))
    mid.ellipse(388, 215, 2.5, 2.5, hex_rgba("f0a3ac"))
    mid.save_png(SHOP_DIR / "yorozuya_tier_mid.png")
    print(f"Wrote {SHOP_DIR / 'yorozuya_tier_mid.png'}")

    # ── TIER HIGH OVERLAY (Camp Lv.8+): Beckoning Maneki-neko + Gold leaf screen & festive brass trim ──
    high = Canvas(W, H)
    # Beckoning golden Maneki-neko on counter corner
    high.ellipse(344, 195, 6.2, 8.2, PAPER_L)
    high.rect(340, 185, 3, 4, PAPER_L)
    high.rect(346, 185, 3, 4, PAPER_L)
    high.rect(339, 196, 10, 2, RED_M)
    high.ellipse(344, 199, 2.4, 2.8, GOLD_L)
    high.px(342, 191, INK)
    high.px(346, 191, INK)
    # Festive braided shimenawa / gold cord under tie beam
    for x in range(202, 358, 6):
        y_off = int(math.sin((x - 202) / 156.0 * math.pi) * 6.0)
        high.rect(x, 65 + y_off, 6, 3, GOLD_M)
        high.px(x + 2, 65 + y_off, GOLD_L)
    for tx in (232, 280, 328):
        high.rect(tx, 71, 4, 8, PAPER_L)
        high.rect(tx + 1, 79, 4, 6, PAPER_M)
    # Golden folding screen shimmer accent behind right counter
    high.rect(322, 128, 34, 28, GOLD_M)
    high.frame(322, 128, 34, 28, WOOD_D)
    high.vline(339, 128, 28, WOOD_D)
    high.ellipse(332, 140, 4, 3, RED_M)
    high.ellipse(346, 144, 5, 4, JADE_M)
    high.save_png(SHOP_DIR / "yorozuya_tier_high.png")
    print(f"Wrote {SHOP_DIR / 'yorozuya_tier_high.png'}")


if __name__ == "__main__":
    draw_item_atlas()
    draw_yorozuya_shop()
