#!/usr/bin/env python3
"""Offline high-craft pixel art & tactile material texture generator for Residence Hall ("居所").

Generates deterministic, nearest-neighbor crisp PNG assets for residence, forge and shared UI textures:
  - ui/textures/walnut_grain.png      (128x128 seamless dark walnut urushi woodgrain overlay)
  - ui/textures/washi_paper.png       (128x128 seamless handmade Echizen washi kozo-fiber overlay)
  - ui/textures/bamboo_grain.png      (128x128 seamless pale hinoki/bamboo reed texture overlay)
  - residence/room_floor1.png      (560x350 1F 大堂 interior with transparent courtyard doorway cutout)
  - residence/room_floor2.png      (560x350 2F 雅阁 interior with transparent Marumado window cutout)
  - residence/room_floor3.png      (560x350 3F 阁楼 interior with transparent skylight cutout)
  - residence/room_stair_up.png    (132x296 right Kaidan-dansu box-staircase & landing overlay)
  - residence/room_top_right.png   (132x296 top-floor right-wall Tansu & screen when no upstairs)
  - residence/zabuton_owned.png    (64x20 plump indigo-pine silk brocade zabuton cushion)
  - ui/textures/zabuton_guest.png    (64x20 hand-braided straw enza circular floor mat)
  - forge/weapons_atlas.png    (768x224 = 8 classes x 4 forging tiers at 96x56 each)
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "assets/ui/textures"
RES_DIR = ROOT / "assets/residence/interior"

BAYER4 = (
    (0, 8, 2, 10),
    (12, 4, 14, 6),
    (3, 11, 1, 9),
    (15, 7, 13, 5),
)


def hex_rgba(code: str, alpha: int = 255) -> tuple[int, int, int, int]:
    c = code.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), alpha)


def lerp_c(a: tuple[int, int, int, int], b: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
        int(round(a[3] + (b[3] - a[3]) * t)),
    )


def shade(c: tuple[int, int, int, int], mul: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(round(c[0] * mul)))),
        max(0, min(255, int(round(c[1] * mul)))),
        max(0, min(255, int(round(c[2] * mul)))),
        c[3],
    )


def hash2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def value_noise_periodic(x: float, y: float, period_x: int, period_y: int, seed: int = 0) -> float:
    xi = int(math.floor(x))
    yi = int(math.floor(y))
    xf = x - xi
    yf = y - yi
    u = xf * xf * (3.0 - 2.0 * xf)
    v = yf * yf * (3.0 - 2.0 * yf)
    x0 = xi % period_x
    x1 = (xi + 1) % period_x
    y0 = yi % period_y
    y1 = (yi + 1) % period_y
    c00 = hash2(x0, y0, seed)
    c10 = hash2(x1, y0, seed)
    c01 = hash2(x0, y1, seed)
    c11 = hash2(x1, y1, seed)
    nx0 = c00 + (c10 - c00) * u
    nx1 = c01 + (c11 - c01) * u
    return nx0 + (nx1 - nx0) * v


def fbm_periodic(x: float, y: float, px: int, py: int, seed: int = 0) -> float:
    v = 0.0
    amp = 0.55
    freq = 1
    for oct_i in range(3):
        v += amp * value_noise_periodic(x * freq, y * freq, px * freq, py * freq, seed + oct_i * 31)
        freq *= 2
        amp *= 0.5
    return v / 0.9625


class Canvas:
    def __init__(self, w: int, h: int, fill: tuple[int, int, int, int] = (0, 0, 0, 0)):
        self.w = w
        self.h = h
        self.img = Image.new("RGBA", (w, h), fill)
        self.px = self.img.load()

    def put(self, x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = col

    def blend(self, x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            a = col[3] / 255.0
            if a <= 0.0:
                return
            if a >= 0.999:
                self.px[x, y] = col
                return
            d = self.px[x, y]
            if d[3] == 0:
                self.px[x, y] = col
                return
            out_a = a + (d[3] / 255.0) * (1.0 - a)
            if out_a <= 0.0:
                return
            r = int(round((col[0] * a + d[0] * (d[3] / 255.0) * (1.0 - a)) / out_a))
            g = int(round((col[1] * a + d[1] * (d[3] / 255.0) * (1.0 - a)) / out_a))
            b = int(round((col[2] * a + d[2] * (d[3] / 255.0) * (1.0 - a)) / out_a))
            self.px[x, y] = (r, g, b, int(round(out_a * 255.0)))

    def rect(self, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
        x0 = max(0, x)
        y0 = max(0, y)
        x1 = min(self.w, x + w)
        y1 = min(self.h, y + h)
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                self.px[xx, yy] = col

    def blend_rect(self, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
        x0 = max(0, x)
        y0 = max(0, y)
        x1 = min(self.w, x + w)
        y1 = min(self.h, y + h)
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                self.blend(xx, yy, col)

    def clear_rect(self, x: int, y: int, w: int, h: int) -> None:
        self.rect(x, y, w, h, (0, 0, 0, 0))

    def dither_vgrad(self, x: int, y: int, w: int, h: int, top: tuple[int, int, int, int], bot: tuple[int, int, int, int]) -> None:
        if h <= 0 or w <= 0:
            return
        for dy in range(h):
            t = dy / max(1.0, float(h - 1))
            yy = y + dy
            if yy < 0 or yy >= self.h:
                continue
            for dx in range(w):
                xx = x + dx
                if xx < 0 or xx >= self.w:
                    continue
                b = (BAYER4[yy & 3][xx & 3] + 0.5) / 16.0
                steps = 4.0
                qt = min(1.0, math.floor(t * steps + b * 0.85) / steps)
                self.px[xx, yy] = lerp_c(top, bot, qt)

    def line(self, x0: int, y0: int, x1: int, y1: int, col: tuple[int, int, int, int], blend_mode: bool = False) -> None:
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            if blend_mode:
                self.blend(x0, y0, col)
            else:
                self.put(x0, y0, col)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def circle_fill(self, cx: int, cy: int, r: int, col: tuple[int, int, int, int], blend_mode: bool = False) -> None:
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if dx * dx + dy * dy <= r * r:
                    if blend_mode:
                        self.blend(cx + dx, cy + dy, col)
                    else:
                        self.put(cx + dx, cy + dy, col)

    def ellipse_fill(self, cx: float, cy: float, rx: float, ry: float, col: tuple[int, int, int, int], blend_mode: bool = False) -> None:
        x0 = int(math.floor(cx - rx))
        x1 = int(math.ceil(cx + rx))
        y0 = int(math.floor(cy - ry))
        y1 = int(math.ceil(cy + ry))
        for yy in range(y0, y1 + 1):
            for xx in range(x0, x1 + 1):
                nx = (xx - cx) / max(0.5, rx)
                ny = (yy - cy) / max(0.5, ry)
                if nx * nx + ny * ny <= 1.0:
                    if blend_mode:
                        self.blend(xx, yy, col)
                    else:
                        self.put(xx, yy, col)

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        self.img.save(path, "PNG", optimize=True)
        print(f"GENERATED: {path.relative_to(ROOT)} ({self.w}x{self.h})")


# ==============================================================================
# 1. TACTILE MATERIAL TEXTURES (128x128 SEAMLESS)
# ==============================================================================
def build_walnut_grain() -> None:
    size = 128
    c = Canvas(size, size)
    for y in range(size):
        for x in range(size):
            u = x / size
            v = y / size
            # Refined straight-grained Japanese keyaki/walnut lacquer texture (gentle organic wave, never zebra-like)
            warp = 0.011 * math.sin(2.0 * math.pi * u) + 0.005 * math.sin(4.0 * math.pi * u + 1.3)
            kx = min(abs(u - 0.34), 1.0 - abs(u - 0.34)) * 2.5
            ky = min(abs(v - 0.42), 1.0 - abs(v - 0.42)) * 5.0
            knot = math.exp(-(kx * kx + ky * ky) * 18.0) * 0.028
            ring_pos = (v + warp + knot) * 16.0
            n = fbm_periodic(x / 16.0, y / 8.0, 8, 16, seed=11)
            grain = math.sin(ring_pos * math.pi * 2.0 + n * 1.9)
            pore = hash2(x, y, 77)
            if grain < -0.52:
                alpha = int(18 + (-grain - 0.52) * 32)
                c.put(x, y, (18, 9, 4, min(40, alpha)))
            elif grain > 0.68:
                alpha = int(8 + (grain - 0.68) * 24)
                c.put(x, y, (238, 198, 138, min(20, alpha)))
            elif pore > 0.94:
                c.put(x, y, (22, 11, 5, 18))
    c.save(TEX_DIR / "walnut_grain.png")


def build_washi_paper() -> None:
    size = 128
    c = Canvas(size, size)
    # Soft cloudy handmade pulp density
    for y in range(size):
        for x in range(size):
            n = fbm_periodic(x / 16.0, y / 16.0, 8, 8, seed=29)
            speck = hash2(x, y, 91)
            if n < 0.42:
                a = int((0.42 - n) * 58)
                c.put(x, y, (116, 92, 62, min(28, a)))
            elif n > 0.60:
                a = int((n - 0.60) * 85)
                c.put(x, y, (255, 251, 240, min(34, a)))
            if speck > 0.985:
                c.blend(x, y, (132, 102, 68, 34))
    # Organic curved kozo mulberry fibers (periodic wrapping)
    for i in range(44):
        sx = int(hash2(i, 1, 203) * size)
        sy = int(hash2(i, 2, 203) * size)
        ang = hash2(i, 3, 203) * math.pi * 2.0
        length = 5 + int(hash2(i, 4, 203) * 10)
        curv = (hash2(i, 5, 203) - 0.5) * 0.25
        is_light = (i % 3 == 0)
        col = (255, 252, 244, 42) if is_light else (130, 102, 68, 26)
        fx, fy = float(sx), float(sy)
        for step in range(length):
            c.blend(int(round(fx)) % size, int(round(fy)) % size, col)
            ang += curv
            fx += math.cos(ang)
            fy += math.sin(ang)
    c.save(TEX_DIR / "washi_paper.png")


def build_bamboo_grain() -> None:
    size = 128
    c = Canvas(size, size)
    for y in range(size):
        row_h = hash2(0, y, 405)
        for x in range(size):
            n = fbm_periodic(x / 32.0, y / 8.0, 4, 16, seed=53)
            if y % 3 == 0:
                a = int(14 + row_h * 14)
                c.put(x, y, (118, 92, 58, a))
            elif y % 3 == 1 and n > 0.54:
                c.put(x, y, (255, 250, 232, 28))
            if hash2(x, y, 509) > 0.992:
                c.blend(x, y, (108, 82, 48, 32))
    c.save(TEX_DIR / "bamboo_grain.png")


# ==============================================================================
# 2. FLOOR CUSHIONS (64x20 ZABUTON & ENZA)
# ==============================================================================
def build_cushions() -> None:
    # A. Owned Hero: Plump Silk Brocade Zabuton (deep indigo-pine silk + woven diamond + gold corner tassels)
    z = Canvas(64, 20)
    # Soft grounded drop shadow
    z.ellipse_fill(32.0, 14.5, 28.5, 4.6, (28, 18, 10, 82), True)
    z.ellipse_fill(32.0, 14.0, 24.0, 3.6, (20, 13, 7, 105), True)

    # Plump trapezoid silhouette with front thickness edge
    c_deep = hex_rgba("1d2e2d")
    c_side = hex_rgba("2a423e")
    c_mid = hex_rgba("385751")
    c_hi = hex_rgba("51766d")
    c_rim = hex_rgba("709488")
    c_gold = hex_rgba("d9b262")
    c_gold_hi = hex_rgba("f6dfa0")
    c_pat = hex_rgba("476b63")

    for y in range(5, 16):
        # Perspective widening from top (y=5) to front belly (y=12) then tucking under (y=15)
        if y <= 12:
            t = (y - 5) / 7.0
            hw = int(round(20.0 + t * 6.5))
        else:
            t = (y - 12) / 3.0
            hw = int(round(26.5 - t * 2.5))
        x0 = 32 - hw
        x1 = 32 + hw
        for x in range(x0, x1):
            if y >= 13:
                col = c_deep if y == 15 else c_side
            elif y == 12:
                col = c_side
            elif y == 5:
                col = c_rim if abs(x - 32) < hw - 2 else c_hi
            else:
                # Subtle domed cushion shading + diamond brocade motif
                nx = (x - 32) / max(1.0, float(hw))
                ny = (y - 8.5) / 4.0
                dome = max(0.0, 1.0 - (nx * nx * 0.55 + ny * ny * 0.65))
                if dome > 0.55:
                    col = c_hi
                elif dome > 0.22:
                    col = c_mid
                else:
                    col = c_side
                # Subtle diamond silk weave
                if ((x + y) % 6 == 0 or (x - y) % 6 == 0) and 6 < y < 12 and abs(x - 32) < hw - 3:
                    col = c_pat
            z.put(x, y, col)
    # Center silk tuft dimple
    z.rect(30, 8, 4, 2, c_deep)
    z.put(31, 8, c_gold)
    z.put(32, 8, c_gold_hi)
    # Piped gold-threaded edge along front crest & 4 tiny corner tassels
    for x in range(7, 57):
        if x % 3 != 0:
            z.blend(x, 12, (217, 178, 98, 95))
    for tx, ty in [(9, 5), (54, 5), (5, 13), (58, 13)]:
        z.put(tx, ty, c_gold_hi)
        z.put(tx, ty + 1, c_gold)
        z.put(tx + (1 if tx > 32 else -1), ty + 1, hex_rgba("9c7334"))
    z.save(RES_DIR / "zabuton_owned.png")

    # B. Unowned / Guest Hero: Hand-Braided Straw Enza Circular Mat
    e = Canvas(64, 20)
    e.ellipse_fill(32.0, 14.5, 25.0, 4.4, (32, 22, 12, 72), True)
    s_deep = hex_rgba("70593a")
    s_dark = hex_rgba("8f734c")
    s_mid = hex_rgba("b5986a")
    s_hi = hex_rgba("cfba89")
    s_rim = hex_rgba("e3d4aa")
    for y in range(6, 16):
        for x in range(8, 56):
            nx = (x - 32.0) / 23.0
            ny_top = (y - 9.5) / 4.2
            ny_bot = (y - 11.2) / 4.2
            in_top = nx * nx + ny_top * ny_top <= 1.0
            in_bot = nx * nx + ny_bot * ny_bot <= 1.0
            if in_bot and not in_top and y >= 11:
                e.put(x, y, s_deep if (x % 3 == 0) else s_dark)
            elif in_top:
                dist = math.sqrt(nx * nx + ny_top * ny_top)
                ring = int(dist * 7.5)
                weave = ((x + ring * 2) % 3 == 0)
                if dist > 0.88:
                    col = s_dark if ny_top > 0.2 else s_rim
                elif ring % 2 == 0:
                    col = s_hi if not weave else s_mid
                else:
                    col = s_mid if not weave else s_dark
                if ny_top < -0.45 and dist < 0.85:
                    col = lerp_c(col, s_rim, 0.35)
                e.put(x, y, col)
    e.put(32, 9, s_deep)
    e.put(31, 9, s_dark)
    e.save(TEX_DIR / "zabuton_guest.png")


# ==============================================================================
# 3. RESIDENCE 3-FLOOR INTERIORS (560x350 HIGH-CRAFT PIXEL ART)
# ==============================================================================
P_HI = hex_rgba("f4ecd9")
P_MID = hex_rgba("e8dec6")
P_LO = hex_rgba("d1c3a5")
P_SH = hex_rgba("b5a484")

B_DEEP = hex_rgba("261911")
B_DARK = hex_rgba("422c1d")
B_MID = hex_rgba("63432c")
B_HI = hex_rgba("875f40")
B_SPEC = hex_rgba("a67953")

FL_DEEP = hex_rgba("543924")
FL_DARK = hex_rgba("6d4b30")
FL_MID = hex_rgba("8c6240")
FL_HI = hex_rgba("ab7d54")
FL_WARM = hex_rgba("be9063")

TAT_SH = hex_rgba("968961")
TAT_LO = hex_rgba("aba076")
TAT_MID = hex_rgba("c4b88d")
TAT_HI = hex_rgba("d6cb9f")
TAT_LIT = hex_rgba("e2d8b0")

IND_DEEP = hex_rgba("1b293b")
IND_DARK = hex_rgba("263a52")
IND_MID = hex_rgba("385273")
IND_HI = hex_rgba("547499")

VERM_DEEP = hex_rgba("632219")
VERM_DARK = hex_rgba("852f23")
VERM_MID = hex_rgba("ad4232")
VERM_HI = hex_rgba("d15c47")

GOLD_D = hex_rgba("946d29")
GOLD_M = hex_rgba("cfa146")
GOLD_H = hex_rgba("f5dc8e")

PINE_D = hex_rgba("243a28")
PINE_M = hex_rgba("3c5e40")
PINE_H = hex_rgba("5e855c")
PINE_L = hex_rgba("82a878")

IRON_D = hex_rgba("26292e")
IRON_M = hex_rgba("484f59")
IRON_H = hex_rgba("788491")
IRON_L = hex_rgba("b0bcc7")


def draw_wood_v(c: Canvas, x: int, y: int, w: int, h: int, seed: int = 1) -> None:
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
                g = math.sin(yy * 0.22 + dx * 1.4 + seed) + (hash2(xx, yy // 3, seed) - 0.5) * 0.8
                col = B_HI if g > 0.72 else (B_DARK if g < -0.58 else B_MID)
            c.put(xx, yy, col)
    # Soft cast shadow onto wall to the right
    c.blend_rect(x + w, y, 2, h, (26, 17, 11, 58))
    c.blend_rect(x + w + 2, y, 2, h, (26, 17, 11, 24))


def draw_wood_h(c: Canvas, x: int, y: int, w: int, h: int, seed: int = 2) -> None:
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
                g = math.sin(xx * 0.14 + dy * 1.6 + seed) + (hash2(xx // 4, yy, seed) - 0.5) * 0.8
                col = B_HI if g > 0.75 else (B_DARK if g < -0.55 else B_MID)
            c.put(xx, yy, col)
    # Cast shadow underneath beam
    c.blend_rect(x, y + h, w, 3, (26, 17, 11, 68))
    c.blend_rect(x, y + h + 3, w, 3, (26, 17, 11, 30))


def draw_room_shell(c: Canvas, wall_y: int = 176, seed: int = 10) -> None:
    W, H = c.w, c.h
    # 1. Warm handmade lime-plaster wall with organic trowel mottling & vertical eave falloff
    for y in range(42, wall_y):
        fy = (y - 42) / max(1.0, float(wall_y - 42))
        for x in range(W):
            n = fbm_periodic(x / 40.0, y / 28.0, 14, 10, seed=seed)
            # Slightly warmer center wall, softer corners
            edge = abs(x - W * 0.48) / (W * 0.52)
            base = lerp_c(P_HI, P_MID, 0.35 + edge * 0.45 + (1.0 - fy) * 0.15)
            if n < 0.44:
                col = lerp_c(base, P_LO, (0.44 - n) * 1.35)
            elif n > 0.60:
                col = lerp_c(base, P_HI, (n - 0.60) * 1.1)
            else:
                col = base
            # Subtle stucco dither tooth
            if hash2(x, y, seed + 5) > 0.94:
                col = lerp_c(col, P_LO, 0.25)
            c.put(x, y, col)

    # Soft ambient shadow below ceiling beam and above cedar wainscot
    for k, a in [(0, 62), (1, 46), (2, 32), (3, 20), (4, 12), (5, 6)]:
        c.blend_rect(0, 44 + k, W, 1, (38, 25, 16, a))
    for k, a in [(0, 26), (1, 14), (2, 6)]:
        c.blend_rect(0, wall_y - 29 - k, W, 1, (38, 25, 16, a))

    # 2. Angled perspective left/right side walls (diorama enclosure)
    c.rect(0, 44, 24, wall_y - 44, P_LO)
    c.blend_rect(0, 44, 24, wall_y - 44, (42, 28, 19, 32))
    draw_wood_v(c, 24, 44, 10, wall_y - 44, seed=seed + 1)

    c.rect(W - 26, 44, 26, wall_y - 44, P_LO)
    c.blend_rect(W - 26, 44, 26, wall_y - 44, (42, 28, 19, 36))
    draw_wood_v(c, W - 36, 44, 10, wall_y - 44, seed=seed + 2)

    # 3. Exposed ceiling timber rafters & heavy Nagashi tie-beam
    c.rect(0, 0, W, 34, B_DEEP)
    for rx in range(12, W, 42):
        # Recessed shadow recess + wood ceiling plank hint between rafters
        c.rect(rx - 28, 0, 28, 32, hex_rgba("342317"))
        c.blend_rect(rx - 28, 0, 28, 8, (18, 10, 5, 95))
        draw_wood_v(c, rx, 0, 12, 34, seed=rx)
    draw_wood_h(c, 0, 32, W, 13, seed=seed + 3)
    # Decorative wrought-iron / antique brass Kugikakushi stud plates along tie-beam
    for kx in range(28, W - 20, 84):
        c.rect(kx, 36, 5, 5, B_DEEP)
        c.rect(kx + 1, 37, 3, 3, GOLD_D)
        c.put(kx + 1, 37, GOLD_H)
        c.put(kx + 2, 38, GOLD_M)

    # 4. Tongue-and-groove Cedar Wainscot along back wall (腰板)
    for y in range(wall_y - 26, wall_y):
        for x in range(W):
            plank_i = x // 10
            local_x = x % 10
            tint = 0.94 + (hash2(plank_i, 3, seed) * 0.13)
            base = shade(B_MID, tint)
            if local_x == 0:
                col = B_DEEP
            elif local_x == 1:
                col = shade(B_HI, tint)
            else:
                g = math.sin(y * 0.25 + plank_i * 1.9)
                col = shade(base, 1.06 if g > 0.6 else (0.93 if g < -0.6 else 1.0))
            c.put(x, y, col)
    draw_wood_h(c, 0, wall_y - 29, W, 4, seed=seed + 4)

    # 5. Perspective-Gradated Aged Cedar Floorboards (縁側・板の間)
    plank_rows = []
    yy = wall_y
    row_h = 11.0
    while yy < H:
        rh = max(8, int(round(row_h)))
        plank_rows.append((int(yy), min(H, int(yy) + rh)))
        yy += rh
        row_h += 1.65

    for r_idx, (y0, y1) in enumerate(plank_rows):
        rh = y1 - y0
        # Slight warm depth progression toward foreground
        depth_t = r_idx / max(1.0, float(len(plank_rows) - 1))
        for y in range(y0, y1):
            dy = y - y0
            for x in range(W):
                # Staggered board butt joints widening slightly in foreground
                seg_w = int(round(88 + depth_t * 36))
                offset = (r_idx * 47) % seg_w
                seg_id = (x + offset) // seg_w
                seg_local = (x + offset) % seg_w
                board_var = 0.92 + hash2(seg_id, r_idx, seed + 7) * 0.16
                base = lerp_c(FL_DARK, FL_MID, 0.35 + depth_t * 0.45)
                base = shade(base, board_var)
                if dy == 0:
                    col = FL_DEEP
                elif dy == 1:
                    col = shade(FL_HI, board_var * 0.96)
                elif seg_local == 0:
                    col = FL_DEEP
                elif seg_local == 1:
                    col = shade(FL_HI, board_var * 0.92)
                else:
                    g = math.sin((x + seg_id * 17) * 0.08 + dy * 0.9)
                    col = shade(base, 1.05 if g > 0.65 else (0.94 if g < -0.65 else 1.0))
                c.put(x, y, col)
        # Subtle wooden dowel nails near board joints
        seg_w = int(round(88 + depth_t * 36))
        offset = (r_idx * 47) % seg_w
        for x in range(seg_w - offset, W - 4, seg_w):
            if y0 + 3 < y1 - 2:
                c.put(x + 3, y0 + 3, FL_DEEP)
                c.put(x + 3, y1 - 3, FL_DEEP)

    # Strong baseboard AO shadow where back wall meets cedar floor
    for k, a in [(0, 128), (1, 96), (2, 70), (3, 46), (4, 28), (5, 16), (6, 8)]:
        c.blend_rect(0, wall_y + k, W, 1, (22, 14, 8, a))

    # Subtle side-wall perspective trim
    for row in range(wall_y, H):
        depth = (row - wall_y) / max(1.0, float(H - wall_y))
        side_w = int(round(20.0 * max(0.0, 1.0 - depth * 1.45)))
        if side_w > 0:
            c.rect(0, row, side_w, 1, B_DARK)
            c.put(side_w, row, B_DEEP)
            c.rect(W - side_w, row, side_w, 1, B_DARK)
            c.put(W - side_w - 1, row, B_DEEP)

    # 6. Raised Hand-Woven Tatami Platform (x=26..434, y=194..326)
    # Soft drop shadow cast by tatami thickness onto floorboards
    tx0, ty0, tw, th = 26, 194, 408, 132
    c.blend_rect(tx0 + 2, ty0 + th, tw, 4, (22, 13, 7, 118))
    c.blend_rect(tx0 + 4, ty0 + th + 4, tw - 2, 3, (22, 13, 7, 56))
    c.blend_rect(tx0 + tw, ty0 + 3, 4, th, (22, 13, 7, 96))
    c.blend_rect(tx0 - 2, ty0 + 2, 2, th, (22, 13, 7, 56))

    # Tatami subtle 2x3 traditional woven mat orientation (very soft tonal reed shifts, ZERO blue grid lines!)
    # Perimeter refined dark olive-indigo woven cloth trim (畳縁, 3px recessed cloth — classy, not neon!)
    heri_dark = hex_rgba("2c373b")
    heri_mid = hex_rgba("3d4c52")
    heri_pat = hex_rgba("516369")

    for y in range(ty0, ty0 + th):
        for x in range(tx0, tx0 + tw):
            on_top = y < ty0 + 3
            on_bot = y >= ty0 + th - 4
            on_left = x < tx0 + 3
            on_right = x >= tx0 + tw - 3
            if on_top or on_bot or on_left or on_right:
                if y == ty0 + th - 1 or x == tx0 + tw - 1:
                    col = hex_rgba("1d2426")
                elif y == ty0 or x == tx0:
                    col = heri_pat
                else:
                    is_motif = ((x + y) % 5 == 0 and (x - y) % 5 == 0)
                    col = heri_pat if is_motif else (heri_dark if (y == ty0 + th - 2) else heri_mid)
                c.put(x, y, col)
                continue
            # Woven Igusa rush texture: subtle mat zones (top half & bottom half, whisper-soft reed direction)
            in_front = (y >= ty0 + th // 2)
            # Soft radial warmth from center-back window onto tatami
            dx_c = (x - 245.0) / 220.0
            dy_c = (y - 220.0) / 130.0
            warmth = max(0.0, 1.0 - (dx_c * dx_c * 0.55 + dy_c * dy_c * 0.45))
            reed = (y % 2 == 0)
            n = value_noise_periodic(x / 18.0, y / 10.0, 32, 20, seed=seed + 19)
            base = lerp_c(TAT_LO, TAT_HI, 0.35 + warmth * 0.45)
            if in_front:
                base = shade(base, 0.975)
            if reed:
                col = lerp_c(base, TAT_LIT, 0.14 + n * 0.10)
            else:
                col = lerp_c(base, TAT_SH, 0.16 + (1.0 - n) * 0.10)
            # Subtle organic horizontal reed flecks
            if hash2(x // 3, y, seed + 23) > 0.93:
                col = lerp_c(col, TAT_SH, 0.22)
            c.put(x, y, col)

    # Whisper-soft natural center mat seam (hairline reed join, not a bold line)
    mid_y = ty0 + th // 2
    c.blend_rect(tx0 + 3, mid_y, tw - 6, 1, (78, 66, 42, 62))
    c.blend_rect(tx0 + 3, mid_y + 1, tw - 6, 1, (242, 232, 198, 42))
    # Subtle side mat seams (traditional ashikaga layout feel)
    for vx in [tx0 + 136, tx0 + 272]:
        c.blend_rect(vx, ty0 + 3, 1, mid_y - ty0 - 3, (78, 66, 42, 34))
        c.blend_rect(vx + 36, mid_y + 1, 1, ty0 + th - mid_y - 5, (78, 66, 42, 34))

    # Subtle bottom front tatami edge lip thickness
    c.rect(tx0 + 1, ty0 + th - 2, tw - 2, 2, hex_rgba("5e5238"))
    c.blend_rect(tx0 + 1, ty0 + th - 1, tw - 2, 1, (20, 14, 8, 90))


def draw_kaidan_dansu(c: Canvas, ox: int = 0, oy: int = 0) -> None:
    """High-craft wooden Box-Staircase (階段箪笥) at canonical coords (442..552, 46..326) shifted by (ox, oy)."""
    # Upper landing doorway & shoji portal (x=496..554, y=46..126)
    ux = 496 - ox
    uy = 46 - oy
    # Outer portal wooden jamb
    draw_wood_v(c, ux, uy, 6, 78, seed=71)
    draw_wood_v(c, ux + 54, uy, 5, 78, seed=72)
    draw_wood_h(c, ux, uy, 59, 5, seed=73)
    # Warm glowing upstairs shoji inside landing
    c.dither_vgrad(ux + 6, uy + 5, 48, 69, hex_rgba("f5e5ba"), hex_rgba("e2c78e"))
    # Mini indigo noren valence at top of portal
    for f in range(3):
        fx = ux + 7 + f * 15
        c.rect(fx, uy + 5, 14, 13, IND_MID)
        c.rect(fx, uy + 5, 14, 2, IND_HI)
        c.rect(fx, uy + 16, 14, 2, IND_DEEP)
        c.blend_rect(fx + 1, uy + 18, 13, 2, (24, 16, 10, 65))
    # Shoji lattice mullions below noren
    for gx in range(ux + 18, ux + 52, 12):
        c.rect(gx, uy + 18, 2, 56, B_MID)
        c.put(gx, uy + 18, B_HI)
    for gy in range(uy + 30, uy + 72, 12):
        c.rect(ux + 6, gy, 48, 2, B_MID)
        c.rect(ux + 6, gy, 48, 1, B_HI)

    # 6 Stepped Tansu Cabinets + Thick Beveled Cypress Treads
    steps = 6
    step_h = 33
    base_y = 320 - oy
    right_x = 552 - ox

    # Cast shadow of staircase onto floor & back wall
    c.blend_rect(437 - ox, base_y - step_h, 6, step_h + 6, (22, 14, 8, 92))
    c.blend_rect(440 - ox, base_y, 114, 6, (22, 14, 8, 110))

    for s in range(steps):
        sy = base_y - (s + 1) * step_h
        sx = (442 + s * 12) - ox
        sw = right_x - sx
        # Vertical cabinet timber face
        for yy in range(sy + 7, base_y):
            for xx in range(sx, right_x):
                g = math.sin(yy * 0.18 + xx * 0.08 + s)
                base = B_DARK if (xx < sx + 3 or xx >= right_x - 2) else B_MID
                col = shade(base, 1.07 if g > 0.65 else (0.92 if g < -0.6 else 1.0))
                c.put(xx, yy, col)
        # Beveled cypress stair tread with overhang nosing
        tread_x = sx - 4
        tread_w = sw + 4
        c.rect(tread_x, sy, tread_w, 7, FL_MID)
        c.rect(tread_x, sy, tread_w, 2, FL_WARM)
        c.rect(tread_x, sy + 2, tread_w, 1, FL_HI)
        c.rect(tread_x, sy + 6, tread_w, 1, B_DEEP)
        c.blend_rect(sx, sy + 7, sw, 3, (22, 13, 7, 110))
        # Left vertical structural riser post
        c.rect(sx, sy + 7, 3, base_y - (sy + 7), B_DARK)
        c.rect(sx + 1, sy + 7, 1, base_y - (sy + 7), B_HI)

    # Inset Tansu drawers & twin sliding-door cupboard with iron hardware
    drawers = [
        (506 - ox, base_y - 6 * step_h + 12, 38, 22, "drawer"),
        (506 - ox, base_y - 4 * step_h + 6, 38, 46, "doors"),
        (506 - ox, base_y - 2 * step_h + 4, 38, 48, "big_drawer"),
        (482 - ox, base_y - 3 * step_h + 12, 20, 22, "small"),
        (470 - ox, base_y - 2 * step_h + 12, 28, 26, "small"),
        (448 - ox, base_y - step_h + 10, 18, 18, "small"),
    ]
    for dx, dy, dw, dh, kind in drawers:
        # Recessed dark frame
        c.rect(dx - 1, dy - 1, dw + 2, dh + 2, B_DEEP)
        c.dither_vgrad(dx, dy, dw, dh, B_DARK, hex_rgba("301f14"))
        c.rect(dx, dy, dw, 1, B_MID)
        # Corner iron kanagu plates
        for cx_p, cy_p in [(dx, dy), (dx + dw - 3, dy), (dx, dy + dh - 3), (dx + dw - 3, dy + dh - 3)]:
            c.rect(cx_p, cy_p, 3, 2, IRON_D)
            c.put(cx_p + 1, cy_p, IRON_H)
        if kind == "doors":
            mid = dx + dw // 2
            c.rect(mid, dy + 1, 2, dh - 2, B_DEEP)
            for px_p in [mid - 5, mid + 4]:
                c.rect(px_p, dy + dh // 2 - 3, 3, 6, IRON_D)
                c.put(px_p + 1, dy + dh // 2 - 2, IRON_H)
        else:
            cx_p = dx + dw // 2
            cy_p = dy + dh // 2
            c.rect(cx_p - 6, cy_p - 2, 12, 4, IRON_D)
            c.rect(cx_p - 4, cy_p - 1, 8, 2, IRON_M)
            c.rect(cx_p - 3, cy_p + 1, 6, 2, IRON_H)

    # Diagonal turned wooden handrail & balusters
    p0x, p0y = 440 - ox, base_y - step_h - 24
    p1x, p1y = 504 - ox, base_y - steps * step_h - 24
    for post_s in range(steps):
        px_p = (442 + post_s * 12) - ox
        py_bot = base_y - (post_s + 1) * step_h
        py_top = py_bot - 24
        c.rect(px_p - 1, py_top, 3, 24, B_DARK)
        c.rect(px_p, py_top, 1, 24, B_HI)
    # Thick angled top rail (3px tall)
    for dy_r, col_r in [(-1, B_SPEC), (0, B_HI), (1, B_MID), (2, B_DEEP)]:
        c.line(p0x, p0y + dy_r, p1x, p1y + dy_r, col_r)


def draw_top_right_tansu(c: Canvas, ox: int = 0, oy: int = 0) -> None:
    """Refined top-floor right wall furnishings (tall keyaki tansu chest & woven lantern stand) when no upstairs."""
    tx = 456 - ox
    ty = 112 - oy
    tw, th = 78, 86
    c.blend_rect(tx + 3, ty + th, tw, 5, (20, 12, 6, 100))
    c.rect(tx, ty, tw, th, B_DARK)
    c.rect(tx, ty, tw, 3, B_HI)
    c.rect(tx, ty + th - 2, tw, 2, B_DEEP)
    for r in range(3):
        ry = ty + 8 + r * 25
        c.rect(tx + 5, ry, tw - 10, 21, hex_rgba("352216"))
        c.rect(tx + 5, ry, tw - 10, 1, B_MID)
        # Iron handles
        for hx in [tx + 20, tx + tw - 28]:
            c.rect(hx, ry + 8, 8, 4, IRON_D)
            c.rect(hx + 1, ry + 9, 6, 2, IRON_H)
    # Rolled crimson-tied scrolls sitting on top of the tansu
    for i, sx in enumerate([tx + 12, tx + 24, tx + 36]):
        c.rect(sx, ty - 7, 10, 7, P_HI if i % 2 == 0 else P_MID)
        c.rect(sx + 3, ty - 7, 4, 7, VERM_MID if i != 1 else IND_MID)
        c.rect(sx, ty - 1, 10, 1, P_SH)
    # Small ceramic flower vase on right of tansu
    vx = tx + 56
    c.rect(vx + 2, ty - 14, 8, 14, hex_rgba("4a6e63"))
    c.rect(vx + 4, ty - 18, 4, 4, hex_rgba("6a9486"))
    c.rect(vx + 3, ty - 12, 2, 10, hex_rgba("7da899"))
    c.line(vx + 6, ty - 18, vx + 12, ty - 28, B_DARK)
    c.circle_fill(vx + 12, ty - 28, 3, PINE_M)
    c.put(vx + 11, ty - 29, PINE_H)


def draw_floor1_hall() -> None:
    c = Canvas(560, 350)
    draw_room_shell(c, wall_y=176, seed=101)
    wy = 176

    # 1. Carved Kumiko Transom (組子欄間, x=128..388, y=46..66)
    sx, sy, sw, sh = 128, 66, 260, wy - 66
    c.rect(sx - 4, 46, sw + 8, 22, B_DARK)
    c.rect(sx, 48, sw, 18, P_HI)
    c.blend_rect(sx, 48, sw, 4, (56, 36, 22, 48))
    # Delicate Asanoha/lattice diamond Kumiko pattern
    for tx in range(sx + 4, sx + sw - 6, 12):
        c.rect(tx, 48, 2, 18, B_MID)
        c.put(tx, 48, B_HI)
        # Inner diamond lattice
        c.line(tx + 2, 57, tx + 6, 51, B_DARK)
        c.line(tx + 6, 51, tx + 10, 57, B_DARK)
        c.line(tx + 2, 57, tx + 6, 63, B_DARK)
        c.line(tx + 6, 63, tx + 10, 57, B_DARK)
        c.put(tx + 6, 57, B_MID)
    draw_wood_h(c, sx - 4, 65, sw + 8, 5, seed=110)
    draw_wood_v(c, sx - 5, 46, 6, wy - 44, seed=111)
    draw_wood_v(c, sx + sw - 1, 46, 6, wy - 44, seed=112)

    # 2. Left & Right Backlit Translucent Shoji Sliding Doors (障子戸)
    for panel_x in [sx + 1, sx + sw - 65]:
        # Translucent backlit warm washi gradient (brighter toward open doorway)
        is_left = (panel_x < sx + 50)
        for yy in range(sy + 4, wy - 24):
            for xx in range(panel_x, panel_x + 64):
                near_open = ((xx - panel_x) / 64.0) if is_left else (1.0 - (xx - panel_x) / 64.0)
                fy = (yy - (sy + 4)) / float(wy - 28 - sy)
                col = lerp_c(hex_rgba("ede2c5"), hex_rgba("fbf4e1"), near_open * 0.55 + (1.0 - fy) * 0.35)
                if hash2(xx, yy, 130) > 0.94:
                    col = lerp_c(col, P_LO, 0.25)
                c.put(xx, yy, col)
        # Outer stile frame
        c.rect(panel_x, sy + 4, 3, wy - 28 - sy, B_MID)
        c.rect(panel_x + 61, sy + 4, 3, wy - 28 - sy, B_MID)
        # Fine kumiko lattice bars with soft paper shadows
        for gx in range(panel_x + 16, panel_x + 60, 15):
            c.rect(gx, sy + 4, 2, wy - 28 - sy, B_MID)
            c.rect(gx, sy + 4, 1, wy - 28 - sy, B_HI)
            c.blend_rect(gx + 2, sy + 4, 1, wy - 28 - sy, (90, 68, 42, 48))
        for gy in range(sy + 18, wy - 26, 14):
            c.rect(panel_x + 3, gy, 58, 2, B_MID)
            c.rect(panel_x + 3, gy, 58, 1, B_HI)
            c.blend_rect(panel_x + 3, gy + 2, 58, 2, (90, 68, 42, 42))
        # Recessed oval bronze Hikite finger pull
        hx = panel_x + (54 if is_left else 6)
        c.rect(hx, wy - 44, 4, 8, B_DEEP)
        c.rect(hx + 1, wy - 43, 2, 6, GOLD_D)
        # Lower cedar kick-panel (腰板)
        c.rect(panel_x, wy - 24, 64, 24, B_MID)
        c.rect(panel_x, wy - 24, 64, 2, B_HI)
        for kx in range(panel_x + 8, panel_x + 60, 10):
            c.rect(kx, wy - 22, 1, 21, B_DARK)
            c.rect(kx + 1, wy - 22, 1, 21, B_HI)

    # 3. Transparent Center Doorway Vista Cutout (x=193..323, y=70..158)
    # Runtime composites live sky, misty mountains, tiled wall, seasonal tree & stone lantern right behind this!
    open_x, open_w = sx + 65, sw - 130
    c.clear_rect(open_x, sy + 4, open_w, wy - 18 - (sy + 4))

    # Wooden Veranda Step (縁側) along bottom of doorway opening
    c.dither_vgrad(open_x, wy - 18, open_w, 18, FL_WARM, FL_DARK)
    c.rect(open_x, wy - 18, open_w, 1, hex_rgba("d9b282"))
    c.rect(open_x, wy - 10, open_w, 1, FL_DEEP)
    c.rect(open_x, wy - 9, open_w, 1, FL_HI)
    for vx in range(open_x + 22, open_x + open_w, 26):
        c.blend_rect(vx, wy - 18, 1, 18, (60, 38, 20, 68))

    # 4. Draped 4-Flap Machiya Noren (暖簾) with curved hems, fabric folds & bamboo rod
    rod_y = sy + 6
    c.rect(open_x - 3, rod_y, open_w + 6, 3, B_DARK)
    c.rect(open_x - 3, rod_y, open_w + 6, 1, B_SPEC)
    for f in range(4):
        fx = open_x + 3 + f * 31
        fw = 28
        # Tie loops around bamboo pole
        for lx in [fx + 4, fx + fw - 7]:
            c.rect(lx, rod_y - 1, 3, 4, IND_DARK)
            c.put(lx + 1, rod_y - 1, IND_HI)
        # Draped cloth body with gentle catenary bottom hem & vertical fold pleats
        for dx in range(fw):
            nx = (dx - fw * 0.5) / (fw * 0.5)
            hem_h = int(round(30.0 - (1.0 - nx * nx) * 2.2))
            fold = math.sin(dx * 0.48 + f * 1.1)
            for dy in range(hem_h):
                yy = rod_y + 3 + dy
                if dy == 0:
                    col = IND_DEEP
                elif dy >= hem_h - 2:
                    col = IND_DEEP
                elif dy == hem_h - 3:
                    col = IND_DARK
                else:
                    col = IND_HI if fold > 0.55 else (IND_DARK if fold < -0.55 else IND_MID)
                    # Subtle linen crosshatch texture
                    if (dx + dy) % 4 == 0 and fold > -0.2:
                        col = lerp_c(col, IND_HI, 0.18)
                c.put(fx + dx, yy, col)
        # Crisp武家菱纹 diamond mon crest centered on flap
        mx, my = fx + 14, rod_y + 18
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                d = abs(dx) + abs(dy)
                if 2 <= d <= 5:
                    c.put(mx + dx, my + dy, P_HI if dy < 0 else P_MID)
                elif d <= 1:
                    c.put(mx + dx, my + dy, IND_DARK)

    # 5. Left-Wall High-Craft Props: Lacquered Armor Chest (x=14..42) + Curved Katana Rack (x=50..116)
    # 5a. Iron-bound Gusoku Armor Chest tucked by left pillar
    cx_b, cy_b = 14, wy - 28
    c.blend_rect(cx_b + 2, wy, 30, 4, (22, 13, 7, 92))
    c.dither_vgrad(cx_b, cy_b, 28, 28, B_DARK, B_DEEP)
    c.rect(cx_b - 1, cy_b, 30, 5, B_MID)
    c.rect(cx_b - 1, cy_b, 30, 1, B_SPEC)
    c.rect(cx_b, cy_b + 5, 28, 1, B_DEEP)
    # Iron corner clasps & crimson silk binding cord
    for ix in [cx_b, cx_b + 24]:
        c.rect(ix, cy_b + 1, 4, 4, IRON_D)
        c.rect(ix, cy_b + 23, 4, 5, IRON_D)
        c.put(ix + 1, cy_b + 2, IRON_H)
    c.rect(cx_b + 8, cy_b + 5, 2, 23, VERM_MID)
    c.rect(cx_b + 18, cy_b + 5, 2, 23, VERM_MID)
    c.rect(cx_b + 7, cy_b + 14, 14, 2, VERM_HI)
    c.rect(cx_b + 12, cy_b + 13, 4, 4, GOLD_M)

    # 5b. Sculpted Ebony Katana-Kake Weapon Rack (x=52..118, y=134..180)
    kx, ky = 52, wy - 42
    c.blend_rect(kx + 4, wy, 58, 5, (20, 12, 6, 98))
    # Shaped base plinth with curved feet
    c.rect(kx + 4, wy - 5, 58, 5, B_DEEP)
    c.rect(kx + 6, wy - 5, 54, 2, B_MID)
    c.rect(kx + 8, wy - 5, 50, 1, B_HI)
    # Two curved wooden upright brackets
    for ux_k in [kx + 14, kx + 48]:
        c.rect(ux_k, ky + 6, 5, 32, B_DEEP)
        c.rect(ux_k + 1, ky + 6, 3, 31, B_DARK)
        c.rect(ux_k + 1, ky + 7, 1, 28, B_HI)
        # Decorative carved crest crossbar
        c.rect(kx + 18, ky + 28, 30, 5, B_DARK)
        c.rect(kx + 19, ky + 29, 28, 2, B_MID)
        c.rect(kx + 31, ky + 29, 4, 3, GOLD_M)
    # Upper Sword: Curved Katana (vermilion lacquered saya + golden tsuba + white-diamond wrapped hilt)
    for dx in range(62):
        # Gentle upward samurai sori curve
        curve = int(round(-((dx - 30) / 28.0) ** 2 * 2.2))
        px_s = kx + 2 + dx
        py_s = ky + 10 + curve
        if dx < 44:
            # Vermilion saya scabbard with top gloss highlight
            c.put(px_s, py_s, VERM_HI)
            c.put(px_s, py_s + 1, VERM_MID)
            c.put(px_s, py_s + 2, VERM_DEEP)
            if dx in (16, 17, 18):
                c.put(px_s, py_s + 1, GOLD_M)
        elif dx in (44, 45):
            # Ornate gilded Tsuba handguard
            c.rect(px_s, py_s - 2, 1, 7, GOLD_M if dx == 44 else GOLD_D)
            c.put(px_s, py_s - 2, GOLD_H)
        else:
            # Diamond-wrapped Tsuka hilt
            c.put(px_s, py_s, B_DEEP)
            c.put(px_s, py_s + 1, P_HI if (dx % 2 == 0) else IND_DARK)
            c.put(px_s, py_s + 2, B_DEEP)
            if dx == 61:
                c.rect(px_s, py_s, 2, 3, GOLD_M)
    # Lower Sword: Drawn Steel Wakizashi showing gleaming blade edge
    for dx in range(52):
        curve = int(round(-((dx - 24) / 26.0) ** 2 * 1.6))
        px_s = kx + 7 + dx
        py_s = ky + 21 + curve
        if dx < 36:
            c.put(px_s, py_s, IRON_L if dx > 2 else hex_rgba("e6eef5"))
            c.put(px_s, py_s + 1, IRON_H)
            c.put(px_s, py_s + 2, IRON_M)
        elif dx in (36, 37):
            c.rect(px_s, py_s - 2, 1, 6, IRON_D)
            c.put(px_s, py_s - 1, GOLD_H)
        else:
            c.put(px_s, py_s, IND_DEEP)
            c.put(px_s, py_s + 1, VERM_HI if (dx % 2 == 0) else IND_DEEP)
            c.put(px_s, py_s + 2, IND_DEEP)

    # 6. Right-Wall High-Craft Props: Low Lacquer Tea Tray (x=366..390) + Keyaki Hibachi & Tetsubin (x=394..434)
    # 6a. Small lacquered chabon tea tray tucked beside hearth
    tx_t, ty_t = 365, wy - 9
    c.blend_rect(tx_t + 1, wy, 25, 3, (22, 13, 7, 84))
    c.rect(tx_t, ty_t + 5, 25, 4, B_DEEP)
    c.rect(tx_t + 1, ty_t + 5, 23, 2, VERM_DARK)
    c.rect(tx_t + 2, ty_t + 5, 21, 1, VERM_HI)
    # Tiny celadon kyusu teapot + two white yunomi teacups
    c.rect(tx_t + 4, ty_t, 8, 5, hex_rgba("52786a"))
    c.rect(tx_t + 5, ty_t - 1, 6, 1, hex_rgba("78a393"))
    c.put(tx_t + 12, ty_t + 1, hex_rgba("52786a"))  # handle
    c.put(tx_t + 3, ty_t + 2, hex_rgba("78a393"))   # spout
    for cup_x in [tx_t + 15, tx_t + 20]:
        c.rect(cup_x, ty_t + 2, 3, 3, P_HI)
        c.put(cup_x + 1, ty_t + 2, hex_rgba("6d915c"))  # green matcha tea inside!

    # 6b. Keyaki Wooden Hibachi Brazier + Glowing Embers + Cast-Iron Tetsubin Kettle
    hx, hy = 395, wy - 28
    c.blend_rect(hx + 2, wy, 40, 5, (20, 12, 6, 112))
    # Beveled hardwood brazier box with side handles & bottom drawer
    c.dither_vgrad(hx, hy + 4, 38, 24, B_MID, B_DEEP)
    c.rect(hx - 1, hy + 3, 40, 3, B_HI)
    c.rect(hx - 1, hy + 3, 40, 1, B_SPEC)
    c.rect(hx + 4, hy + 19, 30, 6, B_DARK)
    c.rect(hx + 16, hy + 21, 6, 2, GOLD_M)
    # Recessed bronze ash liner + layered glowing charcoal ember bed
    c.rect(hx + 5, hy + 7, 28, 8, hex_rgba("2b1d17"))
    c.rect(hx + 7, hy + 9, 24, 5, hex_rgba("7d2414"))
    c.rect(hx + 10, hy + 10, 18, 3, hex_rgba("d9551e"))
    c.rect(hx + 13, hy + 11, 12, 2, hex_rgba("ff9c38"))
    c.rect(hx + 16, hy + 11, 6, 1, hex_rgba("fff0a6"))
    # Cast-iron hobnail Tetsubin kettle perched on brass trivet
    kx_t, ky_t = hx + 11, hy - 8
    # Curved arched iron handle
    c.line(kx_t + 3, ky_t + 2, kx_t + 5, ky_t - 4, IRON_M)
    c.line(kx_t + 5, ky_t - 4, kx_t + 11, ky_t - 4, IRON_H)
    c.line(kx_t + 11, ky_t - 4, kx_t + 13, ky_t + 2, IRON_M)
    # Kettle rounded body with arare hobnail dots & spout
    c.ellipse_fill(kx_t + 8, ky_t + 7, 7.5, 5.2, IRON_D)
    c.ellipse_fill(kx_t + 7.5, ky_t + 6.5, 6.0, 4.0, IRON_M)
    for dy_k in [5, 7, 9]:
        for dx_k in [4, 7, 10]:
            c.put(kx_t + dx_k, ky_t + dy_k, IRON_H)
    c.rect(kx_t + 5, ky_t + 1, 6, 2, IRON_H)
    c.put(kx_t + 7, ky_t, GOLD_M)  # bronze lid knob
    # Spout on left
    c.line(kx_t + 1, ky_t + 7, kx_t - 3, ky_t + 3, IRON_M)
    c.line(kx_t + 1, ky_t + 6, kx_t - 2, ky_t + 2, IRON_H)

    c.save(RES_DIR / "room_floor1.png")


def draw_left_down_stairwell(c: Canvas, wy: int = 176) -> None:
    """Grounded recessed left descending stairway portal (x=4..52, y=72..194) for upper floors."""
    lx, ly, lw, lh = 4, 72, 48, 122
    draw_wood_v(c, lx, ly, 5, lh, seed=210)
    draw_wood_v(c, lx + lw - 5, ly, 5, lh, seed=211)
    draw_wood_h(c, lx, ly, lw, 5, seed=212)
    # Recessed staircase shaft descending into warm downstairs lantern glow
    c.dither_vgrad(lx + 5, ly + 5, lw - 10, lh - 5, hex_rgba("2e2017"), hex_rgba("6e4e32"))
    # Upper warm shoji transom glimpse
    c.rect(lx + 8, ly + 10, lw - 16, 18, hex_rgba("c9ab77"))
    c.rect(lx + 8, ly + 10, lw - 16, 4, IND_DARK)
    # 6 perspective descending cypress steps
    for s in range(6):
        sy = ly + 36 + s * 13
        sx = lx + 7 + s * 2
        sw = (lw - 14) - s * 3
        c.rect(sx, sy, sw, 5, lerp_c(FL_DARK, FL_WARM, s / 5.0))
        c.rect(sx, sy, sw, 1, lerp_c(FL_MID, hex_rgba("ebd09e"), s / 5.0))
        c.blend_rect(sx, sy + 5, sw, 4, (20, 12, 6, 110))
    # Subtle side handrail
    c.line(lx + 7, ly + 28, lx + 17, ly + 106, B_HI)
    c.blend_rect(lx + 2, ly + lh, lw + 4, 5, (20, 12, 6, 88))


def draw_floor2_parlor() -> None:
    c = Canvas(560, 350)
    draw_room_shell(c, wall_y=176, seed=202)
    wy = 176
    draw_left_down_stairwell(c, wy)

    # 1. Tokonoma Scroll Alcove (床の間, x=64..174, y=52..176)
    ax, ay, aw, ah = 64, 52, 110, wy - 52
    # Recessed shaded plaster bay
    for y in range(ay, wy - 18):
        for x in range(ax, ax + aw):
            n = fbm_periodic(x / 24.0, y / 24.0, 8, 8, seed=220)
            col = lerp_c(P_LO, P_SH, 0.25 + (1.0 - n) * 0.35)
            c.put(x, y, col)
    c.blend_rect(ax, ay, aw, 6, (26, 17, 11, 74))
    c.blend_rect(ax, ay, 5, ah - 18, (26, 17, 11, 52))
    draw_wood_v(c, ax - 3, ay, 5, ah, seed=221)
    # Natural gnarled Tokobashira timber pillar on right side of alcove
    draw_wood_v(c, ax + aw - 2, ay, 6, ah, seed=222)
    draw_wood_h(c, ax - 3, ay - 2, aw + 7, 4, seed=223)

    # Elevated dark urushi lacquered dais (床板)
    c.dither_vgrad(ax + 2, wy - 20, aw - 4, 20, hex_rgba("5e261d"), B_DEEP)
    c.rect(ax + 2, wy - 20, aw - 4, 2, hex_rgba("964030"))
    c.rect(ax + 2, wy - 18, aw - 4, 1, VERM_DEEP)

    # 1a. Masterwork Kakejiku Silk Hanging Scroll with Atmospheric Sumi-e Mountains!
    kx, ky, kw, kh = 84, 58, 56, 78
    c.blend_rect(kx + 2, ky + 3, kw, kh, (24, 16, 10, 62))
    # Hanging silk cord + top rod
    c.line(kx + kw // 2, ky - 4, kx + 10, ky + 2, B_DARK)
    c.line(kx + kw // 2, ky - 4, kx + kw - 10, ky + 2, B_DARK)
    c.rect(kx - 2, ky, kw + 4, 3, B_DARK)
    c.rect(kx - 2, ky, kw + 4, 1, B_HI)
    # Brocade silk mounting
    c.dither_vgrad(kx, ky + 3, kw, kh - 6, hex_rgba("4a5d6b"), hex_rgba("2f3e4a"))
    # Inner gold silk trim
    c.rect(kx + 5, ky + 9, kw - 10, kh - 18, GOLD_D)
    # Inner Xuan-paper painting canvas (kx+6..kx+50, ky+10..ky+66)
    px0, py0, pw, ph = kx + 6, ky + 10, kw - 12, kh - 20
    c.dither_vgrad(px0, py0, pw, ph, hex_rgba("f4ebd6"), hex_rgba("e2d4b5"))
    # Soft circular vermilion sun & red calligraphy seal
    c.circle_fill(px0 + 32, py0 + 11, 4, VERM_MID)
    c.circle_fill(px0 + 31, py0 + 10, 2, VERM_HI)
    c.rect(px0 + 4, py0 + 6, 3, 5, VERM_MID)  # painter's hanko seal
    # Atmospheric sumi-e ink mountain layers (organic ridgelines, NOT straight triangles!)
    for dx in range(pw):
        # Far mist peak
        fh = int(round(20 + 10 * math.sin(dx * 0.14 + 0.5) + 5 * math.cos(dx * 0.31)))
        for dy in range(max(0, ph - fh), ph):
            mist = (dy - (ph - fh)) / max(1.0, float(fh))
            col = lerp_c(hex_rgba("707572"), hex_rgba("d6ccb4"), mist * 0.72)
            c.put(px0 + dx, py0 + dy, col)
        # Near ink cliff
        nh = int(round(12 + 8 * math.sin(dx * 0.19 + 2.4) + 3 * math.sin(dx * 0.45)))
        if dx < 28:
            for dy in range(max(0, ph - nh), ph):
                mist = (dy - (ph - nh)) / max(1.0, float(nh))
                col = lerp_c(hex_rgba("3c403e"), hex_rgba("8c8a7e"), mist * 0.65)
                c.put(px0 + dx, py0 + dy, col)
    # Delicate crooked ink pine silhouette on left foreground cliff
    c.line(px0 + 7, py0 + ph - 4, px0 + 10, py0 + ph - 16, hex_rgba("2b2d2c"))
    c.line(px0 + 10, py0 + ph - 14, px0 + 18, py0 + ph - 16, hex_rgba("2b2d2c"))
    c.ellipse_fill(px0 + 16, py0 + ph - 17, 5, 2, hex_rgba("333a35"))
    c.ellipse_fill(px0 + 9, py0 + ph - 19, 4, 2, hex_rgba("333a35"))
    # Bottom roller bar with ivory end caps (軸先)
    c.rect(kx - 4, ky + kh - 3, kw + 8, 4, B_DARK)
    c.rect(kx - 4, ky + kh - 3, 4, 4, P_HI)
    c.rect(kx + kw, ky + kh - 3, 4, 4, P_HI)

    # 1b. Sculpted Black Pine Bonsai (黒松盆栽, x=144..170) & Celadon Incense Censer (x=72..86)
    # Celadon tri-legged censer on left of dais
    c.rect(74, wy - 28, 12, 8, hex_rgba("5c8272"))
    c.rect(75, wy - 28, 10, 2, hex_rgba("8cb5a3"))
    c.rect(73, wy - 29, 14, 2, GOLD_M)
    c.put(75, wy - 20, hex_rgba("3e5c50"))
    c.put(84, wy - 20, hex_rgba("3e5c50"))
    # Glazed indigo ceramic bonsai tray + gnarled S-curve trunk + layered needle clouds
    c.rect(144, wy - 27, 22, 7, IND_DARK)
    c.rect(143, wy - 28, 24, 2, IND_HI)
    c.rect(146, wy - 29, 18, 2, PINE_D)  # moss mound
    c.line(154, wy - 29, 151, wy - 37, B_DARK)
    c.line(155, wy - 29, 152, wy - 37, B_MID)
    c.line(151, wy - 37, 158, wy - 44, B_DARK)
    c.line(152, wy - 37, 159, wy - 44, B_MID)
    c.line(158, wy - 44, 152, wy - 51, B_DARK)
    for bx, by, brx, bry in [(147, wy - 41, 7, 3), (160, wy - 46, 8, 4), (153, wy - 53, 9, 4)]:
        c.ellipse_fill(bx, by + 1, brx, bry, PINE_D)
        c.ellipse_fill(bx, by, brx - 1, bry - 1, PINE_M)
        c.ellipse_fill(bx - 1, by - 1, max(2, brx - 3), max(1, bry - 2), PINE_H)

    # 2. Ornate Circular Marumado Window (悟り円窓, cx=262, cy=115, r=42)
    # Transparent center cutout so live Mt. Fuji + sky + clouds/moon render cleanly behind it!
    cx, cy, r = 262, 115, 42
    for dy in range(-r - 7, r + 8):
        for dx in range(-r - 7, r + 8):
            d2 = dx * dx + dy * dy
            if d2 <= r * r:
                c.put(cx + dx, cy + dy, (0, 0, 0, 0))
            elif d2 <= (r + 5) * (r + 5):
                # Sculpted round dark-cedar jamb catching top-left light
                ang_lit = (-dx * 0.5 - dy * 0.85) / (r + 5)
                if d2 > (r + 3.5) ** 2:
                    col = B_DEEP if ang_lit < 0 else B_MID
                elif ang_lit > 0.25:
                    col = B_HI
                elif ang_lit < -0.25:
                    col = B_DEEP
                else:
                    col = B_DARK
                c.put(cx + dx, cy + dy, col)
            elif d2 <= (r + 7) * (r + 7) and dy > 0:
                c.blend(cx + dx, cy + dy, (26, 17, 11, 56))
    # Cylindrical bamboo vertical mullions with tiny node rings across window
    for ox in [-19, 0, 19]:
        hh = int(math.sqrt(max(0.0, float(r * r - ox * ox))))
        for yy in range(cy - hh, cy + hh):
            c.put(cx + ox - 1, yy, B_HI if (yy % 14 != 0) else B_DEEP)
            c.put(cx + ox, yy, B_MID if (yy % 14 != 0) else B_HI)
            c.put(cx + ox + 1, yy, B_DARK)
    # Horizontal bamboo crossbar
    c.rect(cx - r, cy - 1, r * 2, 3, B_DARK)
    c.rect(cx - r, cy - 1, r * 2, 1, B_HI)
    # Low lacquered window tea table beneath round window
    c.blend_rect(cx - 28, wy - 2, 58, 4, (22, 13, 7, 92))
    c.rect(cx - 26, wy - 16, 52, 4, B_DARK)
    c.rect(cx - 26, wy - 16, 52, 1, B_HI)
    c.rect(cx - 22, wy - 12, 4, 12, B_DEEP)
    c.rect(cx + 18, wy - 12, 4, 12, B_DEEP)
    # Two ceramic cups & scroll resting on window table
    c.rect(cx - 12, wy - 20, 4, 4, P_HI)
    c.rect(cx + 8, wy - 20, 4, 4, P_HI)
    c.rect(cx - 4, wy - 19, 8, 3, IND_MID)

    # 3. 4-Fold Kano-School Gold-Leaf Pine Byobu Screen (狩野派金箔松屏風, x=330..428, y=98..176)
    by_x, by_y = 330, wy - 76
    c.blend_rect(by_x + 3, wy, 96, 5, (22, 13, 7, 92))
    gold_hi = hex_rgba("f0d68a")
    gold_mid = hex_rgba("dbb963")
    gold_sh = hex_rgba("bf9a45")
    gold_seam = hex_rgba("a68134")
    for fold in range(4):
        fx = by_x + fold * 24
        fy = by_y + (2 if fold % 2 == 1 else 0)
        fh = 74 - (2 if fold % 2 == 1 else 0)
        p_top = gold_hi if fold % 2 == 0 else gold_mid
        p_bot = gold_mid if fold % 2 == 0 else gold_sh
        # Black lacquer border frame around each fold
        c.rect(fx, fy, 24, fh, B_DEEP)
        c.dither_vgrad(fx + 2, fy + 2, 20, fh - 4, p_top, p_bot)
        # Gold-leaf foil grid seams (金箔継ぎ目)
        for gy in range(fy + 18, fy + fh - 6, 18):
            c.rect(fx + 2, gy, 20, 1, gold_seam)
        c.blend_rect(fx + 11, fy + 2, 1, fh - 4, (145, 110, 42, 65))
        # Tiny brass hinge clips
        if fold > 0:
            c.rect(fx - 1, fy + 16, 2, 4, GOLD_H)
            c.rect(fx - 1, fy + fh - 22, 2, 4, GOLD_H)
    # Dramatic Kano-school sweeping ancient pine tree spanning across the 4 folds!
    # Thick textured dark-bark trunk & reaching limbs
    trunk_pts = [
        (by_x + 76, by_y + 70, by_x + 72, by_y + 46),
        (by_x + 72, by_y + 46, by_x + 56, by_y + 36),
        (by_x + 56, by_y + 36, by_x + 34, by_y + 32),
        (by_x + 34, by_y + 32, by_x + 16, by_y + 38),
        (by_x + 72, by_y + 48, by_x + 86, by_y + 36),
    ]
    for x0, y0, x1, y1 in trunk_pts:
        for t_off in range(-2, 3):
            c.line(x0, y0 + t_off, x1, y1 + t_off, B_DARK if t_off >= 0 else B_MID)
    # Multi-layered Kano pine needle cloud pads
    for px_c, py_c, rx_c, ry_c in [
        (by_x + 18, by_y + 34, 12, 5),
        (by_x + 38, by_y + 26, 15, 6),
        (by_x + 58, by_y + 22, 14, 6),
        (by_x + 76, by_y + 28, 13, 6),
        (by_x + 85, by_y + 38, 10, 5),
    ]:
        for dy in range(-ry_c - 1, ry_c + 2):
            for dx in range(-rx_c - 1, rx_c + 2):
                nx = dx / float(rx_c)
                ny = dy / float(ry_c)
                if nx * nx + ny * ny <= 1.0:
                    gx, gy = px_c + dx, py_c + dy
                    if by_x + 3 <= gx <= by_x + 92 and by_y + 4 <= gy <= by_y + 68:
                        if (gx - by_x) % 24 in (0, 1, 22, 23):
                            continue
                        col = PINE_L if dy < -ry_c * 0.45 else (PINE_H if dy < 0 else (PINE_D if dy > ry_c * 0.45 else PINE_M))
                        c.put(gx, gy, col)

    c.save(RES_DIR / "room_floor2.png")


def draw_floor3_attic() -> None:
    c = Canvas(560, 350)
    draw_room_shell(c, wall_y=176, seed=303)
    wy = 176
    draw_left_down_stairwell(c, wy)

    # 1. Heavy Diagonal Attic Timber Trusses (合掌組梁)
    for bx, d in [(44, 1), (104, 1), (392, -1), (452, -1)]:
        for step in range(44):
            rx = bx + int(d * step * 0.55)
            ry = 44 + step
            c.rect(rx, ry, 7, 3, B_DARK)
            c.rect(rx + 2, ry, 2, 2, B_HI)
            if step in (6, 36):
                c.rect(rx + 2, ry, 3, 3, IRON_M)

    # 2. Wide Multi-Pane Attic Skylight (x=176..356, y=64..132, transparent sky cutout!)
    sk_x, sk_y, sk_w, sk_h = 176, 64, 180, 68
    draw_wood_h(c, sk_x - 6, sk_y - 5, sk_w + 12, 5, seed=310)
    draw_wood_h(c, sk_x - 6, sk_y + sk_h, sk_w + 12, 5, seed=311)
    draw_wood_v(c, sk_x - 6, sk_y, 6, sk_h, seed=312)
    draw_wood_v(c, sk_x + sk_w, sk_y, 6, sk_h, seed=313)
    c.clear_rect(sk_x, sk_y, sk_w, sk_h)
    # Inner mullions
    for mx in [sk_x + 58, sk_x + 118]:
        draw_wood_v(c, mx, sk_y, 4, sk_h, seed=mx)
    draw_wood_h(c, sk_x, sk_y + sk_h // 2 - 2, sk_w, 4, seed=315)

    # 3. Left & Right Chronicle & Scroll Bookshelves (巻物書架)
    book_cols = [
        VERM_DARK, IND_MID, hex_rgba("a68b58"), PINE_M,
        hex_rgba("6e4a32"), hex_rgba("7a6d56"), VERM_MID, IND_DARK,
    ]
    for s_idx, sx in enumerate([64, 368]):
        sw, sh = 86, wy - 68
        c.blend_rect(sx + 2, wy, sw, 5, (20, 12, 6, 94))
        c.rect(sx, 68, sw, sh, B_DARK)
        c.rect(sx, 68, sw, 3, B_HI)
        for row in range(3):
            ry = 74 + row * 31
            c.rect(sx + 4, ry, sw - 8, 25, B_DEEP)
            c.rect(sx + 4, ry + 25, sw - 8, 4, B_MID)
            c.rect(sx + 4, ry + 25, sw - 8, 1, B_HI)
            bx = sx + 7
            idx = row * 7 + s_idx * 5
            while bx < sx + sw - 12:
                if idx % 5 == 4:
                    # Horizontal stacked scrolls tied with crimson ribbon
                    c.rect(bx, ry + 17, 14, 7, P_HI)
                    c.rect(bx + 5, ry + 17, 4, 7, VERM_MID)
                    c.rect(bx + 1, ry + 10, 12, 6, P_MID)
                    c.rect(bx + 5, ry + 10, 3, 6, IND_MID)
                    bx += 16
                else:
                    bw = 5 + (idx % 3) * 2
                    bh = 15 + (idx % 4) * 2
                    bc = book_cols[idx % len(book_cols)]
                    c.rect(bx, ry + 25 - bh, bw, bh, bc)
                    c.rect(bx, ry + 25 - bh, 1, bh, shade(bc, 1.25))
                    # White title slip on Japanese stab-bound book spine
                    c.rect(bx + 2, ry + 25 - bh + 2, max(1, bw - 3), 5, P_HI)
                    bx += bw + 1
                idx += 1

    # 4. Iron-Clasped Center Attic Tansu Chests beneath Skylight (x=218..314)
    tx, ty = 216, wy - 32
    c.blend_rect(tx + 2, wy, 98, 5, (20, 12, 6, 102))
    c.dither_vgrad(tx, ty, 96, 32, B_MID, B_DEEP)
    c.rect(tx - 1, ty, 98, 3, B_HI)
    for dx in [tx + 6, tx + 52]:
        c.rect(dx, ty + 6, 38, 21, B_DARK)
        c.rect(dx, ty + 6, 38, 1, B_HI)
        c.rect(dx + 14, ty + 14, 10, 4, IRON_D)
        c.rect(dx + 15, ty + 15, 8, 2, IRON_H)
    for cx_i in [tx, tx + 92]:
        c.rect(cx_i, ty + 1, 4, 5, IRON_D)
        c.rect(cx_i, ty + 26, 4, 6, IRON_D)

    c.save(RES_DIR / "room_floor3.png")


def build_stair_and_top_overlays() -> None:
    st = Canvas(132, 296)
    draw_kaidan_dansu(st, ox=428, oy=36)
    st.save(RES_DIR / "room_stair_up.png")

    top = Canvas(132, 296)
    draw_top_right_tansu(top, ox=428, oy=36)
    top.save(RES_DIR / "room_top_right.png")


# ==============================================================================
# 4. HIGH-CRAFT 8-CLASS x 4-TIER WEAPON FORGE ATLAS (768x224 = 96x56 EACH)
# ==============================================================================
ARCHETYPES = [
    "bulwark", "paladin", "commander", "archer",
    "assassin", "musketeer", "sorcerer", "samurai",
]

TIER_METAL = [
    # (dark, mid, hi, glint, cloth_dark, cloth_mid, cloth_hi, trim)
    (hex_rgba("454c54"), hex_rgba("747e8a"), hex_rgba("aeb8c2"), hex_rgba("d8e1e8"),
     hex_rgba("524436"), hex_rgba("78644f"), hex_rgba("9c856b"), hex_rgba("a89274")),
    (hex_rgba("4d5f73"), hex_rgba("8ca3bd"), hex_rgba("cfe2f2"), hex_rgba("f2f9ff"),
     hex_rgba("22354a"), hex_rgba("345070"), hex_rgba("4d7099"), hex_rgba("d9b25f")),
    (hex_rgba("3b5878"), hex_rgba("78a9d6"), hex_rgba("c2e5ff"), hex_rgba("ffffff"),
     hex_rgba("69221a"), hex_rgba("963226"), hex_rgba("bf493b"), hex_rgba("ebd083")),
    (hex_rgba("73511c"), hex_rgba("c99838"), hex_rgba("f7dc84"), hex_rgba("fffbe0"),
     hex_rgba("731b18"), hex_rgba("ad2c24"), hex_rgba("d94638"), hex_rgba("fff0a8")),
]


def draw_weapon_cell(c: Canvas, ox: int, oy: int, kind: str, tier: int) -> None:
    md, mm, mh, mg, cd, cm, ch, ct = TIER_METAL[tier]
    # 1. Silk brocade cloth runner resting on dark ebony rack plinth
    c.blend_rect(ox + 10, oy + 47, 76, 6, (10, 6, 3, 128))
    # Brocade silk mat trapezoid
    for dy in range(9):
        hw = 33 + dy
        for dx in range(-hw, hw):
            px_c = ox + 48 + dx
            py_c = oy + 42 + dy
            if dy == 0 or dy == 8:
                col = ct if (abs(dx) < hw - 2 and dx % 2 == 0) else cd
            elif abs(dx) >= hw - 2:
                col = ct
            else:
                col = ch if ((dx + dy) % 5 == 0) else (cm if dy < 5 else cd)
            c.put(px_c, py_c, col)

    # 2. Carved Ebony Katana-Kake Stand Posts (left & right cradles)
    stand_d, stand_m, stand_h = hex_rgba("1c120c"), hex_rgba("3d281b"), hex_rgba("694832")
    c.rect(ox + 16, oy + 43, 64, 4, stand_d)
    c.rect(ox + 17, oy + 43, 62, 1, stand_h)
    for ux in [ox + 25, ox + 66]:
        c.rect(ux, oy + 29, 5, 16, stand_d)
        c.rect(ux + 1, oy + 29, 3, 15, stand_m)
        c.rect(ux + 1, oy + 30, 1, 13, stand_h)
        if tier >= 2:
            c.rect(ux + 1, oy + 38, 3, 2, ct)
    # Subtle warm forge halo behind high-tier weapons
    if tier >= 2:
        glow = (255, 224, 132, 26 if tier == 3 else 16)
        c.ellipse_fill(ox + 48, oy + 24, 34, 14, glow, True)

    wood_d, wood_m, wood_h = hex_rgba("4f3320"), hex_rgba("7d5234"), hex_rgba("ad7951")
    hilt_c = VERM_MID if tier >= 1 else hex_rgba("5c3d2e")
    hilt_d = VERM_DEEP if tier >= 1 else B_DEEP
    gold_c = ct if tier >= 1 else GOLD_D

    # 3. Intricate 96x56 Class Weapon Silhouettes
    if kind == "bulwark":
        # Heavy Broadsword laid horizontally across rack + Heraldic Heater Shield standing right
        # Broadsword blade (ox+12..ox+56, y=26..30)
        for dx in range(44):
            x = ox + 12 + dx
            tip = (dx < 6)
            if tip:
                h_half = max(0, dx // 2)
                for dy in range(-h_half, h_half + 1):
                    c.put(x, oy + 28 + dy, mg if dy < 0 else (mm if dy == 0 else md))
            else:
                c.put(x, oy + 26, mg)
                c.put(x, oy + 27, mh)
                c.put(x, oy + 28, md)  # recessed fuller groove
                c.put(x, oy + 29, mm)
                c.put(x, oy + 30, md)
        # Ornate gilded crossguard + leather grip + pommel
        c.rect(ox + 56, oy + 21, 3, 15, gold_c)
        c.rect(ox + 57, oy + 22, 1, 13, mg)
        for gx in range(59, 71):
            c.rect(ox + gx, oy + 27, 1, 3, hilt_c if gx % 2 == 0 else hilt_d)
        c.circle_fill(ox + 72, oy + 28, 3, gold_c)
        c.put(ox + 71, oy + 27, mg)
        # Heater Shield propped gracefully on right (ox+60..84, oy+8..36)
        for dy in range(28):
            hw = 11 if dy < 15 else max(1, int(round(11.0 * (1.0 - ((dy - 15) / 13.0) ** 1.4))))
            for dx in range(-hw, hw + 1):
                sx, sy = ox + 72 + dx, oy + 8 + dy
                on_edge = (abs(dx) >= hw - 1 or dy <= 1 or dy >= 26)
                if on_edge:
                    col = gold_c if (dx < 0 or dy < 2) else md
                elif abs(dx) <= 1 or (8 <= dy <= 11):
                    col = ct if tier >= 1 else mh
                else:
                    col = cm if dx < 0 else cd
                c.put(sx, sy, col)

    elif kind == "paladin":
        # Ceremonial War Halberd spanning diagonally across rack with crimson tassel
        for dx in range(74):
            x = ox + 10 + dx
            y = oy + 30 - int(round(dx * 0.08))
            c.put(x, y, wood_h)
            c.put(x, y + 1, wood_m)
            c.put(x, y + 2, wood_d)
            if dx in (16, 42, 62):
                c.rect(x, y, 2, 3, gold_c)
        # Piercing spear point on right + crescent axe head + beak spike
        for dx in range(14):
            h_s = max(0, 3 - dx // 4)
            for dy in range(-h_s, h_s + 1):
                c.put(ox + 78 + dx, oy + 25 + dy, mg if dy <= 0 else mm)
        # Crescent halberd axe blade (below shaft)
        for dy in range(14):
            for dx in range(-9, 10):
                d2 = dx * dx + (dy - 2) * (dy - 2)
                if 32 <= d2 <= 96 and dy >= 1:
                    col = mg if d2 >= 78 else (mh if d2 >= 56 else mm)
                    c.put(ox + 70 + dx, oy + 27 + dy, col)
        # Upper curved fluke hook
        c.line(ox + 68, oy + 24, ox + 62, oy + 14, mh)
        c.line(ox + 69, oy + 24, ox + 64, oy + 15, mm)
        # Crimson silk tassel hanging under collar
        for tx in range(58, 63):
            c.rect(ox + tx, oy + 28, 1, 8 + (tx % 2) * 2, VERM_HI if tx % 2 == 0 else VERM_DARK)

    elif kind == "commander":
        # Graceful Curved Tachi Sword + Open Crimson/Gold Gunsen War Fan behind it
        # Open War Fan (ox+54..84, oy+8..26)
        fcx, fcy = ox + 69, oy + 26
        for dy in range(-17, 1):
            for dx in range(-16, 17):
                d = math.sqrt(dx * dx + dy * dy)
                ang = math.atan2(-dy, dx)
                if 5.0 <= d <= 17.0 and 0.35 <= ang <= math.pi - 0.35:
                    if d > 15.6:
                        col = gold_c
                    elif (abs(dx) <= 4 and -13 <= dy <= -6):
                        col = GOLD_H  # gold sun disc on crimson fan
                    elif int(ang * 7) % 2 == 0:
                        col = VERM_HI
                    else:
                        col = VERM_MID
                    c.put(fcx + dx, fcy + dy, col)
        # Sweeping Tachi Blade across rack (ox+10..ox+84)
        for dx in range(72):
            curve = int(round(-((dx - 34) / 34.0) ** 2 * 3.8))
            x = ox + 11 + dx
            y = oy + 28 + curve
            if dx < 52:
                # Gleaming edge with subtle hamon temper wave!
                hamon = (dx % 5 in (1, 2))
                c.put(x, y, mg if (dx > 3 or tier >= 2) else mh)
                c.put(x, y + 1, mh if not hamon else mg)
                c.put(x, y + 2, mm)
                c.put(x, y + 3, md)
            elif dx in (52, 53):
                c.rect(x, y - 3, 1, 9, gold_c)
                c.put(x, y - 3, mg)
            else:
                c.put(x, y, hilt_d)
                c.put(x, y + 1, P_HI if dx % 3 == 0 else hilt_c)
                c.put(x, y + 2, hilt_c if dx % 3 == 0 else hilt_d)
                c.put(x, y + 3, hilt_d)

    elif kind == "archer":
        # Asymmetric Curved Japanese Yumi Longbow + Fletched Bamboo Arrows & Quiver
        # Curved bow resting slightly angled across display
        for i in range(66):
            t = i / 65.0
            bx = ox + 14 + i
            # True S-curve yumi belly & recurved tips
            arch = -math.sin(t * math.pi) * 12.0 + math.sin(t * math.pi * 3.0) * 2.2
            by = int(round(oy + 29 + arch))
            is_wrap = (abs(t - 0.42) < 0.08 or abs(t - 0.12) < 0.03 or abs(t - 0.88) < 0.03)
            c.put(bx, by, hilt_c if is_wrap else wood_h)
            c.put(bx, by + 1, hilt_d if is_wrap else wood_m)
            c.put(bx, by + 2, B_DEEP if is_wrap else wood_d)
        # Taut hemp bowstring
        c.line(ox + 15, oy + 29, ox + 79, oy + 29, P_HI, blend_mode=False)
        # Pair of crisp fletched bamboo arrows below bow
        for ay in [oy + 34, oy + 38]:
            c.rect(ox + 22, ay, 48, 2, wood_h if ay == oy + 34 else wood_m)
            c.rect(ox + 22, ay + 1, 48, 1, wood_d)
            # Steel broadhead arrow tip (right)
            c.rect(ox + 70, ay - 1, 4, 4, mh)
            c.rect(ox + 74, ay, 3, 2, mg)
            # Crimson & ivory feather fletching (left)
            c.rect(ox + 16, ay - 1, 7, 1, P_HI)
            c.rect(ox + 17, ay + 2, 7, 1, VERM_HI)

    elif kind == "assassin":
        # Twin Tiered Curved Shinobi Wakizashi + Steel Shuriken Star
        for row_i, (sx0, sy0, length) in enumerate([(15, 20, 56), (22, 31, 52)]):
            for dx in range(length):
                curve = int(round(-((dx - length * 0.5) / (length * 0.5)) ** 2 * 2.0))
                x = ox + sx0 + dx
                y = oy + sy0 + curve
                if dx < length - 16:
                    c.put(x, y, mg if row_i == 0 else mh)
                    c.put(x, y + 1, mh if row_i == 0 else mm)
                    c.put(x, y + 2, md)
                elif dx in (length - 16, length - 15):
                    c.rect(x, y - 2, 1, 6, gold_c if row_i == 0 else IRON_H)
                else:
                    c.put(x, y, IND_DEEP)
                    c.put(x, y + 1, (VERM_HI if row_i == 0 else IND_HI) if dx % 2 == 0 else IND_DEEP)
                    c.put(x, y + 2, IND_DEEP)
        # 4-point steel Shuriken resting on left cloth corner
        scx, scy = ox + 17, oy + 37
        for d in range(-4, 5):
            c.put(scx + d, scy, mh if abs(d) < 3 else mg)
            c.put(scx, scy + d, mh if abs(d) < 3 else mg)
        c.put(scx, scy, stand_d)

    elif kind == "musketeer":
        # Inlaid Tanegashima Matchlock Arquebus (鉄管重銃)
        # Long octagonal blued-steel barrel (ox+10..ox+60, oy+22..26)
        c.rect(ox + 10, oy + 22, 50, 5, md)
        c.rect(ox + 10, oy + 22, 50, 1, mg)
        c.rect(ox + 10, oy + 23, 50, 1, mh)
        # Flared reinforced muzzle lip
        c.rect(ox + 8, oy + 21, 3, 7, mm)
        c.rect(ox + 8, oy + 21, 2, 2, mg)
        # Brass barrel bands & sight
        for bx in [20, 36, 52]:
            c.rect(ox + bx, oy + 22, 3, 6, gold_c)
            c.rect(ox + bx, oy + 22, 2, 1, mg)
        # Curved serpentine matchlock trigger hammer
        c.line(ox + 56, oy + 21, ox + 59, oy + 16, gold_c)
        c.put(ox + 58, oy + 15, VERM_HI)  # glowing slow-match cord tip!
        # Carved cherrywood stock & cheek butt curving gently downward-right
        for dx in range(38):
            drop = int(round(max(0.0, (dx - 14) * 0.28)))
            thick = 4 + (dx // 10)
            x = ox + 46 + dx
            y = oy + 25 + drop
            c.rect(x, y, 1, thick, wood_m)
            c.put(x, y, wood_h)
            c.put(x, y + thick - 1, wood_d)
        # Brass crest medallion on buttstock
        c.circle_fill(ox + 73, oy + 34, 2, gold_c)
        c.put(ox + 72, oy + 33, mg)

    elif kind == "sorcerer":
        # Astral Crystal Staff with Brass Crescent Rings & Hanging Ofuda Talisman
        for dx in range(56):
            x = ox + 12 + dx
            y = oy + 29 + int(round(math.sin(dx * 0.14) * 1.1))
            c.put(x, y, wood_h)
            c.put(x, y + 1, wood_m)
            c.put(x, y + 2, wood_d)
            if dx % 16 == 8:
                c.rect(x, y, 2, 3, gold_c)
        # Flowing paper ofuda charm hanging near staff head
        c.rect(ox + 58, oy + 31, 4, 10, P_HI)
        c.put(ox + 59, oy + 33, VERM_MID)
        c.put(ox + 60, oy + 36, VERM_MID)
        c.put(ox + 59, oy + 39, VERM_MID)
        # Ornate gilded crescent finial cradling multi-faceted arcane crystal orb
        ocx, ocy = ox + 75, oy + 26
        for dy in range(-9, 10):
            for dx in range(-9, 10):
                d = math.sqrt(dx * dx + dy * dy)
                if 7.2 <= d <= 9.5 and dx < 6:
                    c.put(ocx + dx, ocy + dy, GOLD_H if dy < 0 else gold_c)
        # Multi-faceted glowing orb
        orb_d = hex_rgba("2a6d9c") if tier < 3 else hex_rgba("8252b8")
        orb_m = hex_rgba("5cc0f0") if tier < 3 else hex_rgba("c285ff")
        orb_h = hex_rgba("c9f5ff") if tier < 3 else hex_rgba("f8e8ff")
        c.ellipse_fill(ocx + 1, ocy, 6, 6, (orb_m[0], orb_m[1], orb_m[2], 55), True)
        c.circle_fill(ocx + 1, ocy, 4, orb_d)
        c.circle_fill(ocx, ocy - 1, 3, orb_m)
        c.rect(ocx - 1, ocy - 2, 2, 2, orb_h)

    elif kind == "samurai":
        # Extra-long Curved Odachi Field Greatsword + Lacquered Scabbard Below
        # Lower crimson-lacquered saya resting on rack base
        for dx in range(62):
            curve = int(round(-((dx - 31) / 31.0) ** 2 * 2.2))
            x = ox + 17 + dx
            y = oy + 36 + curve
            c.put(x, y, VERM_HI)
            c.put(x, y + 1, VERM_MID)
            c.put(x, y + 2, VERM_DEEP)
            if dx in (20, 21, 22, 46, 47):
                c.rect(x, y, 1, 3, gold_c)
        # Sweeping Masterwork Odachi Blade above
        for dx in range(82):
            curve = int(round(-((dx - 40) / 40.0) ** 2 * 4.2))
            x = ox + 7 + dx
            y = oy + 24 + curve
            if dx < 58:
                wave = (dx % 4 in (1, 2))
                c.put(x, y, mg)
                c.put(x, y + 1, mg if wave else mh)
                c.put(x, y + 2, mm)
                c.put(x, y + 3, md)
            elif dx in (58, 59):
                c.rect(x, y - 3, 1, 9, gold_c)
                c.put(x, y - 3, mg)
            else:
                c.put(x, y, hilt_d)
                c.put(x, y + 1, GOLD_H if dx % 3 == 0 else hilt_c)
                c.put(x, y + 2, hilt_c if dx % 3 == 0 else hilt_d)
                c.put(x, y + 3, hilt_d)


def build_weapons_atlas() -> None:
    cw, ch = 96, 56
    atlas = Canvas(cw * len(ARCHETYPES), ch * 4)
    for tier in range(4):
        for idx, kind in enumerate(ARCHETYPES):
            draw_weapon_cell(atlas, idx * cw, tier * ch, kind, tier)
    atlas.save(ROOT / "assets/forge/interior/weapons_atlas.png")


def main() -> None:
    build_walnut_grain()
    build_washi_paper()
    build_bamboo_grain()
    build_cushions()
    draw_floor1_hall()
    draw_floor2_parlor()
    draw_floor3_attic()
    build_stair_and_top_overlays()
    build_weapons_atlas()


if __name__ == "__main__":
    main()
