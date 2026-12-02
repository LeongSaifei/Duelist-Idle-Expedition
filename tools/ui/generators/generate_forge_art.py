#!/usr/bin/env python3
"""Offline high-craft 560x350 pixel art generator for the Forge Workshop ("锻造坊").

Generates crisp nearest-neighbor PNG assets under assets/forge/:
  - smithy_base.png       (560x350 interior with transparent clerestory window cutouts)
  - smithy_tier_mid.png   (560x350 transparent overlay unlocked at Camp Lv.5+)
  - smithy_tier_high.png  (560x350 transparent overlay unlocked at Camp Lv.8+)
  - oil_bottles_atlas.png (128x48 = 4 bespoke 32x48 glazed ceramic battle-oil flasks)
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets/forge/interior"

W, H = 560, 350

BAYER4 = (
    (0, 8, 2, 10),
    (12, 4, 14, 6),
    (3, 11, 1, 9),
    (15, 7, 13, 5),
)


def hx(code: str, a: int = 255) -> tuple[int, int, int, int]:
    c = code.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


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


def h2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def bayer(x: int, y: int) -> float:
    return (BAYER4[y & 3][x & 3] + 0.5) / 16.0


def blend_px(px, x: int, y: int, col: tuple[int, int, int, int], w: int = W, h: int = H) -> None:
    if x < 0 or y < 0 or x >= w or y >= h:
        return
    a = col[3] / 255.0
    if a <= 0.0:
        return
    if a >= 0.999:
        px[x, y] = col
        return
    dst = px[x, y]
    da = dst[3] / 255.0
    oa = a + da * (1.0 - a)
    if oa <= 0.0:
        return
    r = int(round((col[0] * a + dst[0] * da * (1.0 - a)) / oa))
    g = int(round((col[1] * a + dst[1] * da * (1.0 - a)) / oa))
    b = int(round((col[2] * a + dst[2] * da * (1.0 - a)) / oa))
    px[x, y] = (r, g, b, int(round(oa * 255)))


def fill_rect(px, x: int, y: int, rw: int, rh: int, col: tuple[int, int, int, int], w: int = W, h: int = H) -> None:
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(w, x + rw), min(h, y + rh)
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            blend_px(px, xx, yy, col, w, h)


def clear_rect(px, x: int, y: int, rw: int, rh: int, w: int = W, h: int = H) -> None:
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(w, x + rw), min(h, y + rh)
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            px[xx, yy] = (0, 0, 0, 0)


def wood_rect(px, x: int, y: int, rw: int, rh: int, base: tuple[int, int, int, int], vertical: bool = False, seed: int = 1, edge_ao: bool = True) -> None:
    dark = shade(base, 0.72)
    hi = shade(base, 1.24)
    for yy in range(max(0, y), min(H, y + rh)):
        for xx in range(max(0, x), min(W, x + rw)):
            u = (yy - y) if vertical else (xx - x)
            v = (xx - x) if vertical else (yy - y)
            wave = math.sin(v * 0.55 + h2(v // 2, seed, 7) * 3.1 + math.sin(u * 0.14 + seed) * 1.4)
            grain = wave * 0.5 + 0.5
            n = h2(xx, yy, seed + 13)
            t = grain * 0.65 + n * 0.35
            if t < bayer(xx, yy) * 0.45:
                c = dark
            elif t > 0.74 + bayer(xx, yy) * 0.18:
                c = hi
            else:
                c = base
            if edge_ao:
                if yy == y:
                    c = lerp_c(c, hi, 0.40)
                elif yy == y + rh - 1:
                    c = lerp_c(c, dark, 0.55)
                if xx == x or xx == x + rw - 1:
                    c = lerp_c(c, dark, 0.42)
            px[xx, yy] = c


def draw_shadow_oval(px, cx: int, cy: int, rx: int, ry: int, alpha: int = 88) -> None:
    for yy in range(max(0, cy - ry), min(H, cy + ry + 1)):
        for xx in range(max(0, cx - rx), min(W, cx + rx + 1)):
            d = ((xx - cx) / max(1.0, rx)) ** 2 + ((yy - cy) / max(1.0, ry)) ** 2
            if d <= 1.0:
                fall = (1.0 - d) ** 0.7
                if fall > bayer(xx, yy) * 0.35:
                    blend_px(px, xx, yy, (18, 12, 8, int(alpha * fall)))


# Palette aligned with Residence Hall & Camp Craft
INK = hx("211711")
BEAM_DEEP = hx("251810")
BEAM_DARK = hx("3d281a")
BEAM_MID = hx("573a25")
BEAM_HI = hx("755135")
PLASTER_HI = hx("dbd0b8")
PLASTER_MID = hx("cbbda2")
PLASTER_LO = hx("b5a587")
STONE_DARK = hx("49433d")
STONE_MID = hx("605951")
STONE_HI = hx("787066")
BRICK_DARK = hx("632d1f")
BRICK_MID = hx("8d422d")
BRICK_HI = hx("b35b3d")
MORTAR = hx("3c241b")
IRON_DEEP = hx("26292e")
IRON_DARK = hx("3a3f47")
IRON_MID = hx("5c6570")
IRON_HI = hx("8f9ba8")
STEEL_EDGE = hx("d5dfe6")
GOLD_DARK = hx("916724")
GOLD_MID = hx("c9963a")
GOLD_HI = hx("f4d87e")
COPPER_DARK = hx("6e3922")
COPPER_MID = hx("a85c34")
COPPER_HI = hx("db8751")
EMBER_DEEP = hx("8a2210")
EMBER_MID = hx("d4491c")
EMBER_HI = hx("f58c2c")
EMBER_CORE = hx("fff0a8")
WASHI = hx("f2e7ce")
WASHI_SH = hx("d6c5a3")
SEAL = hx("a83928")
INDIGO = hx("354c66")


def build_base() -> Image.Image:
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()

    # 1. Ceiling cavity & smoked rafters (y: 0..64)
    fill_rect(px, 0, 0, W, 62, BEAM_DEEP)
    for rx in range(18, W, 38):
        wood_rect(px, rx, 0, 12, 54, BEAM_DARK, vertical=True, seed=rx)
        fill_rect(px, rx + 12, 0, 3, 54, (15, 10, 6, 130))
    # Main horizontal tie-beam with iron strap brackets & brass studs
    wood_rect(px, 0, 48, W, 16, BEAM_MID, vertical=False, seed=48)
    fill_rect(px, 0, 64, W, 6, (22, 14, 8, 95))
    for bx in (16, 168, 366, 536):
        fill_rect(px, bx - 2, 47, 18, 18, IRON_DARK)
        fill_rect(px, bx, 49, 14, 14, IRON_MID)
        fill_rect(px, bx + 2, 51, 3, 3, GOLD_HI)
        fill_rect(px, bx + 9, 51, 3, 3, GOLD_HI)
        fill_rect(px, bx + 2, 58, 3, 3, GOLD_MID)
        fill_rect(px, bx + 9, 58, 3, 3, GOLD_MID)

    # 2. Weathered Kyoto clay plaster wall (y: 64..186) with organic smoke patina above Tatara
    for y in range(64, 186):
        v_grad = (y - 64) / 122.0
        for x in range(W):
            mottle = (h2(x // 6, y // 6, 3) + h2(x // 12, y // 12, 11)) * 0.5
            c = lerp_c(PLASTER_HI, PLASTER_LO, v_grad * 0.38 + mottle * 0.28)
            # Subtle warm smoke patina rising near chimney left
            if x < 176:
                smoke = max(0.0, 1.0 - abs(x - 86) / 96.0) * (1.0 - v_grad * 0.5)
                c = lerp_c(c, hx("786452"), smoke * 0.34)
            # Gentle Bayer micro grain
            if h2(x, y, 29) < 0.14:
                c = shade(c, 0.96)
            px[x, y] = c
    # Top shadow cast by beam
    for dy in range(8):
        fill_rect(px, 0, 64 + dy, W, 1, (26, 18, 12, max(0, 75 - dy * 9)))

    # 3. Smoked-cedar wainscoting dado (y: 186..234)
    wood_rect(px, 0, 184, W, 6, BEAM_MID, vertical=False, seed=184)
    fill_rect(px, 0, 190, W, 2, (20, 13, 8, 110))
    for wx in range(0, W, 14):
        base_plank = lerp_c(BEAM_DARK, BEAM_MID, 0.25 + h2(wx, 190, 5) * 0.45)
        wood_rect(px, wx, 190, 13, 44, base_plank, vertical=True, seed=wx + 3, edge_ao=False)
        fill_rect(px, wx + 13, 190, 1, 44, BEAM_DEEP)
    wood_rect(px, 0, 230, W, 6, BEAM_DARK, vertical=False, seed=230)

    # 4. Two clerestory kumiko lattice windows with transparent sky cutouts!
    for wx in (194, 396):
        # Outer timber frame & recessed sill shadow
        fill_rect(px, wx - 4, 72, 86, 48, (28, 18, 12, 80))
        wood_rect(px, wx - 5, 70, 86, 48, BEAM_DARK, vertical=False, seed=wx)
        clear_rect(px, wx, 75, 76, 38)
        # Carved kumiko lattice bars (vertical + horizontal)
        for lx in range(wx + 12, wx + 72, 13):
            fill_rect(px, lx, 75, 2, 38, BEAM_DARK)
            fill_rect(px, lx + 2, 75, 1, 38, BEAM_HI)
        for ly in (87, 100):
            fill_rect(px, wx, ly, 76, 2, BEAM_DARK)
            fill_rect(px, wx, ly + 2, 76, 1, BEAM_HI)
        # Extended lower cedar window sill
        wood_rect(px, wx - 9, 116, 94, 5, BEAM_MID, vertical=False, seed=wx + 9)
        fill_rect(px, wx - 7, 121, 90, 3, (22, 14, 8, 70))

    # 5. Vertical structural timber pillars
    for cx in (8, 168, 366, 538):
        wood_rect(px, cx, 62, 14, 174, BEAM_MID, vertical=True, seed=cx + 21)
        fill_rect(px, cx + 14, 62, 4, 174, (20, 13, 8, 78))
        # Iron base shoe
        fill_rect(px, cx - 1, 224, 16, 12, IRON_DARK)
        fill_rect(px, cx + 1, 225, 12, 2, IRON_HI)

    # 6. Flagstone basalt hearth floor (y: 236..350) with perspective courses & contact AO
    fill_rect(px, 0, 236, W, H - 236, hx("2e2924"))
    rows = [
        (236, 15, 42),
        (251, 17, 48),
        (268, 19, 54),
        (287, 21, 60),
        (308, 22, 68),
        (330, 20, 74),
    ]
    for ri, (ry, rh, tw) in enumerate(rows):
        off = (ri * 23) % tw
        x = -off
        idx = 0
        while x < W:
            x0, x1 = max(0, x + 1), min(W, x + tw - 1)
            y0, y1 = ry + 1, min(H, ry + rh - 1)
            tone_v = h2(idx, ri, 41)
            base_s = lerp_c(STONE_DARK, STONE_HI, 0.25 + tone_v * 0.55)
            # Depth perspective darkening near back wall
            if ri == 0:
                base_s = shade(base_s, 0.86)
            for yy in range(y0, y1):
                for xx in range(x0, x1):
                    c = base_s
                    n = h2(xx, yy, 77)
                    if n < 0.16:
                        c = shade(c, 0.90)
                    elif n > 0.86:
                        c = shade(c, 1.09)
                    if yy == y0:
                        c = lerp_c(c, STONE_HI, 0.45)
                    elif yy == y1 - 1:
                        c = lerp_c(c, hx("2a2521"), 0.50)
                    px[xx, yy] = c
            x += tw
            idx += 1
    # Wall-to-floor ambient occlusion band
    for dy in range(10):
        fill_rect(px, 0, 236 + dy, W, 1, (18, 12, 8, max(0, 90 - dy * 9)))

    # 7. Workstation 1 (Left): Red-Brick Tatara Smelter Furnace & Box Bellows
    _paint_tatara_furnace(px)

    # 8. Workstation 2 (Center): Carved Weapon/Inscription Rack, Tool Wall, Anvil & Quenching Barrel
    _paint_anvil_and_rack(px)

    # 9. Workstation 3 (Back-Right): Armory Blueprint Drafting Desk & Kabuto Shelf
    _paint_doctrine_desk(px)

    # 10. Workstation 4 (Front-Right): Hammered Copper Oil Cauldron & Lacquer Bottle Cabinet
    _paint_oil_cauldron(px)

    # 11. Hanging Chōchin paper lantern on left-center beam (x=175, y=62..94)
    _paint_lantern(px, 184, 62)

    # 12. Subtle foreground wood threshold molding at bottom edge
    wood_rect(px, 0, H - 8, W, 8, BEAM_DEEP, vertical=False, seed=342, edge_ao=False)
    fill_rect(px, 0, H - 8, W, 1, BEAM_MID)

    return img


def _paint_tatara_furnace(px) -> None:
    # Floor contact AO shadow
    draw_shadow_oval(px, 94, 256, 78, 18, 120)

    # Tapered red-brick chimney hood (y: 56..126)
    for row in range(70):
        half_w = 24 + int(row * 0.44)
        cx = 86
        rx = cx - half_w
        rw = half_w * 2
        y = 56 + row
        is_mortar = (row % 6 == 0)
        for xx in range(rx, rx + rw):
            if is_mortar or ((xx + (row // 6) * 7) % 14 == 0):
                px[xx, y] = MORTAR
            else:
                v = h2(xx // 14, row // 6, 17)
                c = lerp_c(BRICK_DARK, BRICK_HI, 0.25 + v * 0.65)
                # Edge shading for 3D cylindrical/trapezoid volume
                edge_d = min(xx - rx, rx + rw - 1 - xx)
                if edge_d < 4:
                    c = shade(c, 0.72 + edge_d * 0.06)
                elif row % 6 == 1:
                    c = shade(c, 1.12)
                px[xx, y] = c
        px[rx - 1, y] = INK
        px[rx + rw, y] = INK

    # Riveted wrought-iron chimney straps
    for by in (74, 102, 124):
        bw = 66 + (by - 56) // 2 + 6
        x0 = 86 - bw // 2
        fill_rect(px, x0, by, bw, 6, IRON_DEEP)
        fill_rect(px, x0 + 1, by + 1, bw - 2, 4, IRON_DARK)
        fill_rect(px, x0 + 2, by + 1, bw - 4, 1, IRON_HI)
        for rx in range(x0 + 6, x0 + bw - 6, 14):
            px[rx, by + 2] = IRON_HI
            px[rx, by + 3] = IRON_MID

    # Main brick furnace masonry body (x: 30..142, y: 126..234)
    fill_rect(px, 29, 125, 114, 110, INK)
    for y in range(126, 234):
        brow = (y - 126) // 8
        in_row = (y - 126) % 8
        shift = 9 if brow % 2 else 0
        for x in range(30, 142):
            if in_row == 0 or ((x - 30 + shift) % 18 == 0):
                px[x, y] = MORTAR
            else:
                v = h2((x - 30 + shift) // 18, brow, 31)
                c = lerp_c(BRICK_DARK, BRICK_HI, 0.22 + v * 0.68)
                # Soot darkening above hearth mouth
                if 50 <= x <= 122 and 126 <= y <= 156:
                    soot = max(0.0, 1.0 - abs(x - 86) / 40.0) * (1.0 - (156 - y) / 34.0)
                    c = lerp_c(c, hx("291813"), soot * 0.65)
                if in_row == 1:
                    c = shade(c, 1.12)
                elif in_row == 7:
                    c = shade(c, 0.85)
                if x < 34 or x > 137:
                    c = shade(c, 0.78)
                px[x, y] = c

    # Heavy cut-stone plinth base (x: 26..146, y: 230..252)
    fill_rect(px, 25, 229, 122, 24, INK)
    for sx in range(26, 146, 24):
        sw = min(23, 146 - sx)
        c = lerp_c(STONE_DARK, STONE_HI, 0.35 + h2(sx, 230, 9) * 0.45)
        fill_rect(px, sx, 230, sw, 22, c)
        fill_rect(px, sx, 230, sw, 2, STONE_HI)
        fill_rect(px, sx, 249, sw, 3, STONE_DARK)

    # Arched blazing hearth mouth (x: 50..122, y: 154..228)
    fill_rect(px, 48, 152, 76, 78, IRON_DEEP)
    fill_rect(px, 50, 154, 72, 74, IRON_DARK)
    fill_rect(px, 51, 154, 70, 2, IRON_HI)
    # Recessed black-red firebox
    fill_rect(px, 54, 158, 64, 66, hx("1e0d08"))
    # Multi-layer molten coal bed & glowing flame core
    for y in range(166, 224):
        for x in range(56, 116):
            dx = (x - 86) / 28.0
            dy = (y - 210) / 24.0
            d = math.sqrt(dx * dx + dy * dy)
            n = h2(x // 2, y // 2, 55) * 0.22
            val = 1.0 - d + n
            if val > 0.78:
                px[x, y] = EMBER_CORE
            elif val > 0.56:
                px[x, y] = EMBER_HI
            elif val > 0.34:
                px[x, y] = EMBER_MID
            elif val > 0.14:
                px[x, y] = EMBER_DEEP
    # Cast-iron hearth grate bars with warm fire-side rim highlights
    for gx in (62, 74, 86, 98, 110):
        fill_rect(px, gx, 158, 3, 66, IRON_DEEP)
        fill_rect(px, gx + 1, 162, 1, 58, IRON_MID)
        fill_rect(px, gx, 192, 1, 28, EMBER_MID)

    # Wooden Japanese box bellows (箱鞴) right of furnace (x: 126..162, y: 196..250)
    draw_shadow_oval(px, 146, 252, 24, 6, 100)
    fill_rect(px, 125, 195, 38, 54, INK)
    wood_rect(px, 126, 196, 36, 52, BEAM_MID, vertical=False, seed=126)
    wood_rect(px, 130, 206, 26, 14, BEAM_DARK, vertical=False, seed=130)
    # Brass corner cleats
    for bx, by in ((127, 197), (156, 197), (127, 242), (156, 242)):
        fill_rect(px, bx, by, 5, 5, GOLD_MID)
        px[bx + 1, by + 1] = GOLD_HI
    # Iron piston rod & wooden T-handle
    fill_rect(px, 156, 211, 14, 4, IRON_DARK)
    fill_rect(px, 156, 211, 14, 1, IRON_HI)
    wood_rect(px, 168, 205, 5, 16, BEAM_HI, vertical=True, seed=168)

    # Woven bamboo charcoal basket & glowing ore chunks (x: 24..58, y: 242..274)
    draw_shadow_oval(px, 41, 274, 20, 5, 110)
    fill_rect(px, 25, 249, 32, 23, INK)
    for y in range(250, 271):
        for x in range(26, 56):
            weave = ((x // 3) + (y // 2)) % 2
            px[x, y] = hx("6e4c2e") if weave == 0 else hx("4f341d")
    fill_rect(px, 24, 247, 34, 4, BEAM_HI)
    # Charcoal & iron ore mound
    for cx, cy in ((30, 244), (36, 242), (42, 243), (48, 245), (34, 246), (44, 246)):
        fill_rect(px, cx, cy, 6, 5, IRON_DEEP)
        fill_rect(px, cx + 1, cy, 3, 2, IRON_MID)
        if cx == 36:
            px[cx + 2, cy + 1] = GOLD_HI


def _paint_anvil_and_rack(px) -> None:
    # 1. Carved dark-walnut blade & inscription wall rack (x: 190..352, y: 124..196)
    fill_rect(px, 193, 127, 162, 72, (20, 13, 8, 85))
    fill_rect(px, 189, 123, 164, 74, INK)
    wood_rect(px, 190, 124, 162, 72, BEAM_DARK, vertical=False, seed=190)
    # Recessed dark back panel
    wood_rect(px, 195, 129, 152, 62, hx("2b1c13"), vertical=True, seed=195, edge_ao=False)
    # Two horizontal carved blade rests + vertical support cradles
    for sy in (146, 168):
        wood_rect(px, 196, sy, 150, 5, BEAM_MID, vertical=False, seed=sy)
        for ux in (218, 314):
            wood_rect(px, ux, sy - 6, 4, 8, BEAM_HI, vertical=True, seed=ux)

    # Top Master Katana (curved edge, hamon wave highlight, gilded tsuba, crimson silk tsuka)
    for i in range(88):
        bx = 206 + i
        curve = -1 if i < 14 else (0 if i < 68 else 0)
        by = 139 + curve
        px[bx, by - 1] = STEEL_EDGE
        px[bx, by] = IRON_HI
        px[bx, by + 1] = IRON_MID if (i % 7 < 4) else STEEL_EDGE  # subtle hamon wave!
        px[bx, by + 2] = IRON_DARK
    # Habaki brass collar + Tsuba handguard + Crimson tsuka-ito diamond wrap
    fill_rect(px, 294, 138, 4, 4, GOLD_MID)
    fill_rect(px, 298, 134, 4, 12, GOLD_DARK)
    fill_rect(px, 299, 135, 2, 10, GOLD_HI)
    fill_rect(px, 302, 137, 28, 6, SEAL)
    for dx in range(304, 328, 4):
        px[dx, 139] = hx("2b1812")
        px[dx + 1, 140] = hx("2b1812")
    fill_rect(px, 330, 137, 3, 6, GOLD_MID)

    # Second Wakizashi (indigo silk wrap)
    for i in range(66):
        bx = 216 + i
        px[bx, 161] = STEEL_EDGE
        px[bx, 162] = IRON_HI
        px[bx, 163] = IRON_DARK
    fill_rect(px, 282, 158, 4, 10, GOLD_HI)
    fill_rect(px, 286, 160, 22, 5, INDIGO)
    for dx in range(288, 306, 4):
        px[dx, 162] = hx("1d2738")

    # Hanging iron blacksmith tools to the right of the rack (tongs + mallet on wall pegs, x=356..364)
    # 2. Heavy Oak Stump + Forged Horned Anvil (x: 204..284, y: 214..278)
    draw_shadow_oval(px, 250, 274, 42, 10, 125)
    # Aged oak tree-stump base with iron hoops
    fill_rect(px, 229, 232, 44, 42, INK)
    wood_rect(px, 230, 233, 42, 40, BEAM_MID, vertical=True, seed=230)
    # Cylindrical volume shading on stump
    for y in range(233, 273):
        fill_rect(px, 230, y, 5, 1, (255, 220, 170, 32))
        fill_rect(px, 265, y, 7, 1, (18, 10, 6, 95))
    for hy in (244, 260):
        fill_rect(px, 228, hy, 46, 5, IRON_DEEP)
        fill_rect(px, 229, hy + 1, 44, 3, IRON_DARK)
        fill_rect(px, 230, hy + 1, 30, 1, IRON_HI)

    # Sculpted steel anvil (stepped foot, waist, broad face, tapered left horn)
    fill_rect(px, 227, 226, 48, 8, IRON_DEEP)
    fill_rect(px, 229, 227, 44, 6, IRON_DARK)
    fill_rect(px, 234, 222, 34, 6, IRON_DARK)
    # Anvil main face
    fill_rect(px, 218, 212, 62, 12, IRON_DEEP)
    fill_rect(px, 219, 213, 60, 10, IRON_MID)
    fill_rect(px, 220, 213, 58, 3, IRON_HI)
    fill_rect(px, 220, 213, 52, 1, STEEL_EDGE)
    # Tapered horn extending left
    fill_rect(px, 208, 214, 12, 7, IRON_DARK)
    fill_rect(px, 204, 215, 14, 4, IRON_MID)
    fill_rect(px, 206, 215, 12, 2, IRON_HI)
    # White-hot glowing blade blank resting on the anvil
    fill_rect(px, 234, 210, 28, 3, EMBER_MID)
    fill_rect(px, 237, 210, 22, 2, EMBER_HI)
    fill_rect(px, 241, 210, 12, 2, EMBER_CORE)

    # 3. Cedar Quenching Water Barrel (x: 298..340, y: 226..274)
    draw_shadow_oval(px, 319, 273, 24, 7, 115)
    fill_rect(px, 299, 228, 40, 44, INK)
    for bx in range(300, 338, 6):
        c = lerp_c(BEAM_DARK, BEAM_HI, 0.25 + (1.0 - abs(bx - 314) / 26.0) * 0.55)
        wood_rect(px, bx, 229, 5, 42, c, vertical=True, seed=bx, edge_ao=False)
        fill_rect(px, bx + 5, 229, 1, 42, BEAM_DEEP)
    for hy in (240, 257):
        fill_rect(px, 298, hy, 42, 4, IRON_DEEP)
        fill_rect(px, 299, hy + 1, 40, 2, IRON_MID)
        fill_rect(px, 300, hy + 1, 22, 1, IRON_HI)
    # Shimmering quenching water ellipse inside rim
    fill_rect(px, 301, 225, 36, 7, hx("274457"))
    fill_rect(px, 303, 226, 32, 5, hx("3d6882"))
    fill_rect(px, 307, 227, 14, 2, hx("7eaec7"))
    fill_rect(px, 311, 227, 6, 1, hx("c9e4f0"))


def _paint_doctrine_desk(px) -> None:
    # 1. Wall Armory Shelf with Samurai Kabuto Helmet, Treatise Scrolls & Steel Ingots (x: 382..528, y: 124..160)
    fill_rect(px, 384, 155, 144, 6, (20, 13, 8, 80))
    wood_rect(px, 382, 148, 146, 7, BEAM_MID, vertical=False, seed=382)
    # Support brackets
    for bx in (394, 510):
        wood_rect(px, bx, 155, 6, 10, BEAM_DARK, vertical=True, seed=bx)
    # Sculpted Samurai Kabuto Helmet (x: 394..424, y: 124..148)
    fill_rect(px, 396, 132, 24, 16, IRON_DEEP)
    fill_rect(px, 398, 133, 20, 13, IRON_DARK)
    fill_rect(px, 401, 133, 12, 4, IRON_HI)
    # Layered shikoro neck guard plates
    for py in (141, 144, 146):
        fill_rect(px, 394, py, 28, 2, IRON_MID)
        fill_rect(px, 396, py + 1, 24, 1, SEAL)
    # Gilded Crescent Maedate Crest!
    fill_rect(px, 406, 124, 4, 10, GOLD_MID)
    fill_rect(px, 399, 126, 18, 3, GOLD_HI)
    fill_rect(px, 397, 124, 4, 4, GOLD_HI)
    fill_rect(px, 415, 124, 4, 4, GOLD_HI)

    # Rolled Armory Treatise Scrolls with crimson cord (x: 438..472)
    for sx in (438, 449, 460):
        fill_rect(px, sx, 134, 9, 14, INK)
        fill_rect(px, sx + 1, 135, 7, 12, WASHI)
        fill_rect(px, sx + 6, 135, 2, 12, WASHI_SH)
        fill_rect(px, sx + 1, 140, 7, 2, SEAL)

    # Stacked Forged Steel Billets (x: 484..522)
    for ix, iy in ((484, 140), (502, 140), (493, 133)):
        fill_rect(px, ix, iy, 16, 8, IRON_DEEP)
        fill_rect(px, ix + 1, iy + 1, 14, 6, IRON_MID)
        fill_rect(px, ix + 2, iy + 1, 12, 2, STEEL_EDGE)

    # 2. Heavy Walnut Drafting Table (x: 382..528, y: 178..234)
    draw_shadow_oval(px, 455, 236, 72, 8, 95)
    wood_rect(px, 390, 192, 10, 42, BEAM_DARK, vertical=True, seed=390)
    wood_rect(px, 510, 192, 10, 42, BEAM_DARK, vertical=True, seed=510)
    # Cross stretcher
    wood_rect(px, 398, 218, 114, 5, BEAM_DEEP, vertical=False, seed=398)
    # Desktop slab
    fill_rect(px, 381, 179, 148, 15, INK)
    wood_rect(px, 382, 180, 146, 13, BEAM_MID, vertical=False, seed=382)
    # Unrolled military schematic scroll pinned flat on desktop
    fill_rect(px, 398, 173, 94, 14, INK)
    fill_rect(px, 399, 174, 92, 12, WASHI)
    fill_rect(px, 399, 183, 92, 3, WASHI_SH)
    # Indigo schematic diagram + vermilion hanko stamp
    fill_rect(px, 408, 177, 42, 2, INDIGO)
    fill_rect(px, 408, 180, 28, 1, INDIGO)
    fill_rect(px, 458, 176, 12, 7, SEAL)
    fill_rect(px, 460, 178, 8, 3, WASHI)
    # Wooden scroll rollers at left & right ends
    wood_rect(px, 393, 172, 6, 16, BEAM_DARK, vertical=True, seed=393)
    wood_rect(px, 490, 172, 6, 16, BEAM_DARK, vertical=True, seed=490)
    fill_rect(px, 394, 171, 4, 2, GOLD_MID)
    fill_rect(px, 491, 171, 4, 2, GOLD_MID)
    # Brass calipers & inkstone
    fill_rect(px, 502, 175, 16, 8, IRON_DEEP)
    fill_rect(px, 504, 177, 8, 3, GOLD_HI)


def _paint_oil_cauldron(px) -> None:
    # 1. Low stone brazier & hammered copper oil cauldron (x: 382..446, y: 230..286)
    draw_shadow_oval(px, 414, 284, 34, 8, 125)
    fill_rect(px, 390, 258, 48, 25, INK)
    fill_rect(px, 391, 259, 46, 23, STONE_MID)
    fill_rect(px, 391, 259, 46, 2, STONE_HI)
    fill_rect(px, 391, 279, 46, 3, STONE_DARK)
    # Glowing charcoal air vent
    fill_rect(px, 401, 266, 26, 9, hx("210f0a"))
    fill_rect(px, 404, 268, 20, 6, EMBER_MID)
    fill_rect(px, 408, 269, 12, 4, EMBER_CORE)

    # Hammered copper cauldron belly with curved specular lighting
    fill_rect(px, 389, 235, 50, 26, INK)
    for y in range(236, 260):
        for x in range(390, 438):
            rel = (x - 390) / 48.0
            if rel < 0.28:
                c = lerp_c(COPPER_MID, COPPER_HI, rel / 0.28)
            elif rel < 0.45:
                c = COPPER_HI
            elif rel < 0.78:
                c = lerp_c(COPPER_HI, COPPER_MID, (rel - 0.45) / 0.33)
            else:
                c = lerp_c(COPPER_MID, COPPER_DARK, (rel - 0.78) / 0.22)
            # Subtle hammered dimple pattern
            if ((x // 3) + (y // 3)) % 3 == 0 and h2(x // 3, y // 3, 61) > 0.65:
                c = shade(c, 1.08)
            if y > 255:
                c = shade(c, 0.78)
            px[x, y] = c
    # Broad copper rim + simmering golden amber oil surface
    fill_rect(px, 385, 230, 58, 7, INK)
    fill_rect(px, 386, 231, 56, 5, COPPER_HI)
    fill_rect(px, 388, 232, 52, 3, GOLD_MID)
    fill_rect(px, 392, 232, 36, 2, GOLD_HI)
    fill_rect(px, 398, 232, 14, 1, EMBER_CORE)

    # 2. Lacquered Apothecary Oil-Bottle Cabinet (x: 454..536, y: 224..288)
    draw_shadow_oval(px, 495, 286, 46, 8, 125)
    fill_rect(px, 453, 223, 84, 63, INK)
    wood_rect(px, 454, 224, 82, 61, BEAM_DARK, vertical=False, seed=454)
    # Two dark recessed cubbies
    fill_rect(px, 458, 228, 74, 24, hx("22160f"))
    fill_rect(px, 458, 256, 74, 24, hx("22160f"))
    wood_rect(px, 456, 251, 78, 5, BEAM_MID, vertical=False, seed=251)
    # 4 distinctive miniature glazed oil flasks on upper shelf
    flasks = [
        (464, hx("b8432e"), hx("eb7e5c")),
        (482, hx("4d6f8a"), hx("8bb3cf")),
        (500, hx("437d5f"), hx("7dc49d")),
        (518, hx("8f2d22"), hx("e6b85c")),
    ]
    for fx, base_c, hi_c in flasks:
        fill_rect(px, fx, 237, 10, 14, INK)
        fill_rect(px, fx + 1, 238, 8, 12, base_c)
        fill_rect(px, fx + 2, 239, 2, 8, hi_c)
        fill_rect(px, fx + 3, 232, 4, 6, WASHI)
        fill_rect(px, fx + 2, 237, 6, 2, GOLD_MID)
    # Bronze mortar, pestle & reserve oil jars on lower shelf
    for jx in (464, 488, 512):
        fill_rect(px, jx, 263, 14, 15, INK)
        fill_rect(px, jx + 1, 264, 12, 13, COPPER_DARK)
        fill_rect(px, jx + 3, 265, 4, 9, COPPER_HI)
        fill_rect(px, jx + 2, 262, 10, 3, COPPER_MID)


def _paint_lantern(px, cx: int, y: int) -> None:
    # Iron chain + warm Japanese Chōchin paper lantern
    fill_rect(px, cx - 1, y, 2, 8, IRON_DARK)
    fill_rect(px, cx - 5, y + 8, 10, 3, BEAM_DEEP)
    fill_rect(px, cx - 7, y + 11, 14, 16, hx("e8b55a"))
    fill_rect(px, cx - 5, y + 12, 10, 14, hx("fae098"))
    fill_rect(px, cx - 3, y + 14, 6, 10, hx("fff6d4"))
    for ry in (y + 14, y + 18, y + 22):
        fill_rect(px, cx - 7, ry, 14, 1, hx("ba7d32"))
    fill_rect(px, cx - 5, y + 27, 10, 3, BEAM_DEEP)
    fill_rect(px, cx - 1, y + 30, 2, 4, SEAL)


def build_tier_mid() -> Image.Image:
    """Transparent upgrade overlay for Camp Lv.5+."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    # Gilded samurai kamon crest plaque centered above blade rack
    fill_rect(px, 250, 114, 42, 11, INK)
    wood_rect(px, 251, 115, 40, 9, BEAM_DARK, vertical=False, seed=250)
    fill_rect(px, 256, 118, 30, 3, GOLD_MID)
    fill_rect(px, 268, 116, 6, 7, GOLD_HI)
    # Warm glowing paper Andon desk lamp on right drafting table
    fill_rect(px, 514, 154, 14, 25, INK)
    wood_rect(px, 515, 155, 12, 23, BEAM_DARK, vertical=False, seed=514)
    fill_rect(px, 517, 158, 8, 16, hx("fae4a0"))
    fill_rect(px, 519, 160, 4, 12, hx("fff9dc"))
    # Gilded brass studs on furnace straps
    for by in (74, 102, 124):
        bw = 66 + (by - 56) // 2 + 6
        x0 = 86 - bw // 2
        fill_rect(px, x0 + 5, by + 2, 4, 2, GOLD_HI)
        fill_rect(px, x0 + bw - 9, by + 2, 4, 2, GOLD_HI)
    return img


def build_tier_high() -> Image.Image:
    """Transparent upgrade overlay for Camp Lv.8+ (Sacred Shimenawa + 2nd Lantern)."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    # Sacred braided Shimenawa straw rope across Tatara furnace lintel!
    for i in range(92):
        rx = 40 + i
        sag = int(math.sin((i / 91.0) * math.pi) * 5.0)
        ry = 134 + sag
        thick = 5 if 22 < i < 70 else 3
        for dy in range(thick):
            c = hx("d9b86c") if ((i + dy) % 3 == 0) else (hx("b58d43") if ((i + dy) % 3 == 1) else hx("7d5c28"))
            px[rx, ry + dy] = c
    # 4 crisp white zig-zag paper Shide hanging from Shimenawa
    for sx in (52, 74, 96, 118):
        fill_rect(px, sx, 140, 4, 4, WASHI)
        fill_rect(px, sx - 2, 144, 4, 4, WASHI)
        fill_rect(px, sx, 148, 4, 4, WASHI_SH)
    # Right-side glowing Chōchin paper lantern above drafting desk
    _paint_lantern(px, 382, 62)
    return img


def build_oil_bottles_atlas() -> Image.Image:
    """128x48 atlas = 4 bespoke 32x48 glazed ceramic battle-oil flasks."""
    aw, ah = 128, 48
    img = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
    px = img.load()

    def frect(x0, y0, rw, rh, col):
        fill_rect(px, x0, y0, rw, rh, col, aw, ah)

    # 0. Whetstone Fire Oil (磨刀火油): Squat vermilion gourd flask with gold neck ring
    ox = 0
    frect(ox + 12, 6, 8, 6, INK)
    frect(ox + 13, 7, 6, 4, hx("8f623a"))  # cork
    frect(ox + 11, 12, 10, 5, INK)
    frect(ox + 12, 13, 8, 3, GOLD_MID)
    frect(ox + 13, 13, 4, 2, GOLD_HI)
    frect(ox + 7, 17, 18, 22, INK)
    frect(ox + 5, 21, 22, 15, INK)
    frect(ox + 8, 18, 16, 20, hx("b83e2b"))
    frect(ox + 6, 22, 20, 13, hx("b83e2b"))
    frect(ox + 8, 22, 5, 12, hx("e87551"))
    frect(ox + 9, 23, 2, 7, hx("ffd9b3"))
    frect(ox + 21, 22, 5, 13, hx("7d2418"))
    frect(ox + 8, 36, 16, 3, hx("5c1a11"))
    frect(ox + 10, 26, 12, 6, WASHI)
    frect(ox + 13, 28, 6, 2, SEAL)

    # 1. Ironwax (玄甲封蜡): Sturdy iron-slate hexagonal apothecary jar with brass cap
    ox = 32
    frect(ox + 10, 8, 12, 5, INK)
    frect(ox + 11, 9, 10, 3, GOLD_MID)
    frect(ox + 12, 9, 5, 1, GOLD_HI)
    frect(ox + 9, 13, 14, 4, INK)
    frect(ox + 10, 14, 12, 2, IRON_HI)
    frect(ox + 6, 17, 20, 23, INK)
    frect(ox + 7, 18, 18, 21, hx("46657d"))
    frect(ox + 8, 19, 5, 18, hx("789db8"))
    frect(ox + 9, 20, 2, 10, hx("c4dceb"))
    frect(ox + 20, 19, 5, 19, hx("2c4254"))
    frect(ox + 7, 24, 18, 3, GOLD_MID)
    frect(ox + 12, 29, 8, 6, WASHI)
    frect(ox + 14, 31, 4, 2, INDIGO)

    # 2. Windbalm (疾行风膏): Slender celadon-jade long-necked bottle with fluttering ribbon
    ox = 64
    frect(ox + 13, 5, 6, 5, INK)
    frect(ox + 14, 6, 4, 3, hx("8f623a"))
    frect(ox + 12, 10, 8, 9, INK)
    frect(ox + 13, 11, 6, 7, hx("4c8767"))
    frect(ox + 14, 11, 2, 6, hx("8cd1aa"))
    # Fluttering ribbon tail
    frect(ox + 19, 14, 6, 3, WASHI)
    frect(ox + 22, 17, 4, 3, WASHI_SH)
    frect(ox + 8, 19, 16, 21, INK)
    frect(ox + 9, 20, 14, 19, hx("407a5c"))
    frect(ox + 10, 21, 4, 15, hx("7bc49c"))
    frect(ox + 11, 22, 2, 8, hx("ccf2dc"))
    frect(ox + 19, 21, 4, 17, hx("274f3b"))
    frect(ox + 11, 27, 10, 5, WASHI)
    frect(ox + 14, 29, 4, 1, hx("366b4f"))

    # 3. Vermilion War Elixir (破阵朱砂): Royal cinnabar & gold-banded war gourd with tassel
    ox = 96
    frect(ox + 12, 5, 8, 5, INK)
    frect(ox + 13, 6, 6, 3, GOLD_HI)
    frect(ox + 10, 10, 12, 8, INK)
    frect(ox + 11, 11, 10, 6, hx("9e2c22"))
    frect(ox + 12, 12, 3, 4, hx("de5a45"))
    frect(ox + 11, 17, 10, 3, GOLD_MID)
    frect(ox + 12, 17, 5, 2, GOLD_HI)
    frect(ox + 6, 20, 20, 20, INK)
    frect(ox + 7, 21, 18, 18, hx("8f261e"))
    frect(ox + 8, 22, 5, 14, hx("cf4c3a"))
    frect(ox + 9, 23, 2, 8, hx("f7b59e"))
    frect(ox + 20, 22, 5, 16, hx("591510"))
    # Golden war-crest diamond on belly
    frect(ox + 13, 26, 6, 6, GOLD_MID)
    frect(ox + 14, 27, 4, 4, GOLD_HI)
    frect(ox + 15, 28, 2, 2, SEAL)
    # Red silk tassel
    frect(ox + 21, 18, 3, 7, SEAL)

    return img


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_base().save(OUT_DIR / "smithy_base.png")
    build_tier_mid().save(OUT_DIR / "smithy_tier_mid.png")
    build_tier_high().save(OUT_DIR / "smithy_tier_high.png")
    build_oil_bottles_atlas().save(OUT_DIR / "oil_bottles_atlas.png")
    import generate_forge_closeups
    generate_forge_closeups.main()
    print("FORGE ART GENERATED in", OUT_DIR)


if __name__ == "__main__":
    main()
