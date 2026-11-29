"""Generate 50 distinct ukiyo-e Japanese miniature pixel-art expedition landmarks (96x96 -> 2x NEAREST -> 192x192).

Each of the 5 stage kinds has an unmistakably distinct architectural silhouette:
  - outpost: tall slender watchtower / beacon / stone lantern / stilt hut / turret
  - pass:    wide open archway / vermilion torii / arched wooden bridge / iron barbican
  - supply:  low wide storehouse / boathouse / supply cart / mine-cart depot / forge
  - camp:    triangular pitched field tent / jinmaku / winter yurt + campfire & banner
  - duel:    imposing multi-tiered shrine hall / pagoda / castle keep / monumental gate

And each of the 10 chapters features bespoke biome architecture, roof curves, props, and mineral palettes.
"""
import json
import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "assets/icons/expedition/landmarks/originals"
REGION_BRIEF = ROOT / "archive/sources/backgrounds/authoring/source/expedition/biomes/regions.art.json"
KINDS = ["outpost", "pass", "supply", "camp", "duel"]

# Logical canvas 96x96 -> 2x NEAREST -> 192x192.
# Keep opaque pixels strictly inside x in [6..89], y in [10..87] (so 2x bounds stay within [12..180] and y <= 176!).
W, H = 96, 96
CX = 48
GROUND = 87  # Bottommost pixel row -> 2x bottom edge = 176 (exact foot anchor!)

# 10 chapter ukiyo-e mineral palettes (high-contrast & vivid so every miniature pops on the scroll):
# wall_hi, wall_mid, wall_lo, wood_hi, wood_mid, wood_lo, roof_hi, roof_mid, roof_lo, accent, accent_hi, ink
PALETTES = {
    "": (  # 0 风林: warm sunlit ivory plaster + rich toasted hinoki + deep pine-malachite roofs + vivid vermilion
        (252, 244, 222), (232, 218, 186), (192, 174, 138),
        (196, 142, 82), (148, 98, 52), (92, 58, 30),
        (82, 146, 104), (48, 104, 74), (28, 66, 48),
        (218, 56, 38), (248, 110, 68), (28, 22, 16),
    ),
    "highland_": (  # 1 秋原: golden sandstone + rich autumn cedar + deep burnt-terracotta roofs + fiery persimmon
        (248, 228, 184), (222, 192, 138), (178, 146, 96),
        (190, 130, 70), (142, 88, 44), (88, 52, 26),
        (196, 98, 52), (156, 66, 34), (104, 42, 22),
        (232, 92, 34), (252, 168, 72), (32, 22, 14),
    ),
    "ruins_": (  # 2 古迹 (月夜): crisp moonlit limestone + aged cedar + deep Prussian-indigo tiles + verdigris & lantern gold
        (236, 236, 226), (202, 204, 194), (156, 162, 156),
        (158, 136, 102), (114, 96, 70), (72, 60, 44),
        (82, 122, 158), (48, 82, 118), (28, 50, 78),
        (78, 168, 138), (144, 218, 186), (20, 24, 34),
    ),
    "marsh_": (  # 3 苇泽 (烟雨): reed-cream plaster + wet dark cypress + rich celadon-teal roofs + vermilion bridge accent
        (236, 232, 208), (204, 202, 172), (160, 160, 132),
        (164, 128, 84), (118, 88, 56), (72, 54, 36),
        (72, 134, 124), (46, 98, 94), (28, 64, 64),
        (206, 66, 46), (242, 124, 82), (22, 28, 26),
    ),
    "fungal_": (  # 4 菌窟 (幽暮): crisp cave limestone + deep oak timber + dark teal-slate roofs + luminous jade-cyan fungi
        (220, 220, 210), (182, 184, 174), (138, 142, 136),
        (156, 116, 76), (112, 78, 50), (70, 48, 30),
        (72, 118, 114), (44, 82, 82), (26, 52, 54),
        (56, 214, 176), (148, 250, 222), (20, 24, 26),
    ),
    "crystal_": (  # 5 晶洞 (星夜): bright quartz white-blue + dark indigo timber + vivid Prussian cobalt crystals
        (238, 244, 252), (200, 214, 232), (154, 172, 198),
        (146, 134, 126), (104, 94, 94), (62, 56, 64),
        (84, 142, 214), (48, 96, 168), (28, 58, 114),
        (72, 182, 248), (176, 236, 255), (18, 24, 40),
    ),
    "frostwood_": (  # 6 霜林 (冬晨): warm frost cedar + contrasting deep indigo-slate eaves under crisp white snow
        (246, 248, 246), (216, 224, 230), (172, 184, 196),
        (182, 134, 86), (134, 94, 58), (82, 56, 36),
        (98, 134, 168), (58, 92, 128), (34, 58, 86),
        (74, 162, 214), (168, 224, 252), (22, 28, 40),
    ),
    "snow_": (  # 7 雪岭 (暮雪): crisp ivory castle plaster + bold Hokusai Prussian-blue roofs + vivid crimson lacquer
        (252, 250, 244), (224, 228, 234), (180, 190, 204),
        (174, 126, 82), (126, 86, 54), (78, 52, 34),
        (84, 130, 184), (46, 86, 142), (28, 54, 96),
        (218, 56, 44), (248, 118, 88), (22, 26, 40),
    ),
    "basalt_": (  # 8 岩谷 (熔霞): dark volcanic basalt + roasted ironwood + blazing molten orange-gold magma
        (194, 182, 170), (154, 142, 134), (112, 102, 98),
        (148, 100, 66), (104, 68, 44), (62, 40, 28),
        (114, 96, 92), (74, 62, 62), (44, 36, 38),
        (242, 98, 32), (255, 192, 72), (22, 16, 16),
    ),
    "ashen_": (  # 9 古垒 (烬夜): ivory-gold castle plaster + jet-black lacquer roofs + imperial crimson & bright gold
        (234, 222, 206), (196, 182, 168), (150, 138, 130),
        (138, 92, 64), (96, 60, 42), (56, 34, 26),
        (92, 80, 84), (54, 46, 52), (30, 26, 32),
        (222, 48, 36), (252, 128, 72), (18, 14, 18),
    ),
}

GOLD = (232, 194, 108)
GOLD_HI = (252, 232, 168)
GOLD_LO = (164, 124, 56)
LANTERN = (252, 212, 114)
LANTERN_HI = (255, 244, 196)
FIRE_OUT = (224, 92, 42)
FIRE_MID = (248, 162, 62)
FIRE_IN = (255, 236, 156)
SNOW_HI = (248, 250, 252)
SNOW_MID = (218, 228, 238)
MOSS = (106, 144, 92)
MOSS_LO = (68, 100, 64)
WATER = (118, 158, 178)
WATER_HI = (176, 208, 222)


def px(img, x: int, y: int, col):
    if 4 <= x <= W - 5 and 8 <= y <= GROUND:
        img.putpixel((x, y), (*col, 255) if len(col) == 3 else col)


def rect(img, x0: int, y0: int, x1: int, y1: int, col):
    for y in range(max(8, y0), min(GROUND, y1) + 1):
        for x in range(max(4, x0), min(W - 5, x1) + 1):
            img.putpixel((x, y), (*col, 255) if len(col) == 3 else col)


def hline(img, x0: int, x1: int, y: int, col):
    rect(img, min(x0, x1), y, max(x0, x1), y, col)


def vline(img, x: int, y0: int, y1: int, col):
    rect(img, x, min(y0, y1), x, max(y0, y1), col)


def line(img, x0: int, y0: int, x1: int, y1: int, col, thick: int = 1):
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        t = i / steps
        x = round(x0 + (x1 - x0) * t)
        y = round(y0 + (y1 - y0) * t)
        if thick <= 1:
            px(img, x, y, col)
        else:
            rect(img, x, y, x + thick - 1, y + thick - 1, col)


def circle(img, cx: int, cy: int, r: int, col):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                px(img, cx + dx, cy + dy, col)


def add_outline(img: Image.Image, ink):
    src = img.copy()
    sp = src.load()
    dp = img.load()
    for y in range(8, GROUND + 1):
        for x in range(4, W - 4):
            if sp[x, y][3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < W and 0 <= ny < H and sp[nx, ny][3] > 0:
                        dp[x, y] = (*ink, 255)
                        break


def draw_japanese_roof(img, cx: int, bottom_y: int, half_w: int, h: int, r_hi, r_mid, r_lo, snow: bool = False, ridge_gold: bool = False):
    """Draw a graceful curved Japanese tiled roof with upturned eaves (反り屋根)."""
    top_y = bottom_y - h
    top_half = max(3, int(half_w * 0.42))
    for dy in range(h + 1):
        t = dy / max(1, h)
        # Concave flare toward wide eaves
        flare = t * t * 0.35 + t * 0.65
        hw = round(top_half + (half_w - top_half) * flare)
        y = top_y + dy
        # Upturned tips on the lowest 2 rows
        col = r_hi if t < 0.25 else (r_mid if t < 0.78 else r_lo)
        if snow and t < 0.55:
            col = SNOW_HI if t < 0.32 else SNOW_MID
        hline(img, cx - hw, cx + hw, y, col)
        # Sunlit left slope highlight + shaded right slope
        px(img, cx - hw, y, SNOW_HI if snow else r_hi)
        if hw >= 4:
            hline(img, cx + max(2, hw // 3), cx + hw, y, r_lo if not snow else SNOW_MID)
        # Vertical roof tile ribs
        if dy >= 2 and dy < h - 1:
            for rx in range(cx - hw + 3, cx + hw - 2, 4):
                px(img, rx, y, r_lo if not snow else (196, 210, 224))
    # Upturned eave tips + crisp underside eave shadow line for 3D overhang volume
    hline(img, cx - half_w + 1, cx + half_w - 1, bottom_y + 1, r_lo)
    for s in (-1, 1):
        px(img, cx + s * (half_w + 1), bottom_y - 1, r_mid)
        px(img, cx + s * (half_w + 1), bottom_y - 2, SNOW_HI if snow else r_hi)
        px(img, cx + s * (half_w + 2), bottom_y - 2, SNOW_HI if snow else r_hi)
    # Ridge cap (大棟)
    ridge_col = GOLD if ridge_gold else (SNOW_HI if snow else r_hi)
    hline(img, cx - top_half - 1, cx + top_half + 1, top_y - 1, r_lo)
    hline(img, cx - top_half, cx + top_half, top_y - 2, ridge_col)
    if ridge_gold:
        for s in (-1, 1):
            px(img, cx + s * (top_half + 1), top_y - 3, GOLD_HI)
            px(img, cx + s * (top_half + 2), top_y - 4, GOLD)
            px(img, cx + s * (top_half + 2), top_y - 5, GOLD_HI)


def draw_stone_base(img, cx: int, half_w: int, h: int, pal, mossy: bool = False):
    w_hi, w_mid, w_lo = pal[0], pal[1], pal[2]
    for dy in range(h):
        t = dy / max(1, h)
        hw = half_w + int(t * 2)
        y = GROUND - h + 1 + dy
        hline(img, cx - hw, cx + hw, y, w_mid if dy < h - 2 else w_lo)
        hline(img, cx - hw, cx - hw + 4, y, w_hi)
        # Masonry mortar seams
        if dy % 3 == 0:
            hline(img, cx - hw + 1, cx + hw - 1, y, w_lo)
            for sx in range(cx - hw + (3 if (dy // 3) % 2 == 0 else 6), cx + hw - 2, 7):
                px(img, sx, y + 1, w_lo)
    if mossy:
        for mx in range(cx - half_w, cx + half_w, 5):
            px(img, mx, GROUND - h + 1, MOSS)
            px(img, mx + 1, GROUND - h + 2, MOSS_LO)


def draw_lantern(img, x: int, y: int):
    # Radiant Japanese paper chochin lantern with bright warm core (auto-glows at night!).
    rect(img, x - 2, y - 2, x + 2, y + 1, (246, 178, 72))
    rect(img, x - 1, y - 2, x + 1, y + 1, LANTERN)
    rect(img, x - 1, y - 1, x, y, LANTERN_HI)
    hline(img, x - 1, x + 1, y - 3, (56, 38, 26))
    hline(img, x - 1, x + 1, y + 2, (56, 38, 26))
    px(img, x, y + 3, (198, 56, 40))


def draw_campfire(img, cx: int, y: int):
    # Crossed logs + warm multi-tone pixel flame
    hline(img, cx - 5, cx + 5, y, (84, 54, 34))
    hline(img, cx - 4, cx + 4, y - 1, (112, 72, 44))
    for dy in range(1, 6):
        w = max(0, 3 - dy // 2)
        hline(img, cx - w, cx + w, y - 1 - dy, FIRE_OUT)
    rect(img, cx - 1, y - 5, cx + 1, y - 2, FIRE_MID)
    px(img, cx, y - 3, FIRE_IN)
    px(img, cx + 1, y - 7, FIRE_MID)


def draw_banner(img, pole_x: int, top_y: int, bot_y: int, banner_col, hi_col, dir_x: int = 1):
    vline(img, pole_x, top_y, bot_y, (86, 62, 40))
    px(img, pole_x, top_y - 1, GOLD_HI)
    # Fluttering war pennant
    for dy in range(10):
        w = 10 - dy // 2
        y = top_y + 1 + dy
        for dx in range(1, w + 1):
            col = hi_col if (dy == 3 or dy == 4) and dx < 5 else banner_col
            px(img, pole_x + dir_x * dx, y, col)


def draw_crystal_cluster(img, cx: int, bot_y: int, h: int, c_mid, c_hi, c_lo):
    # Main central crystal shard + two angled side shards
    for dy in range(h):
        t = dy / max(1, h)
        hw = max(1, round((1.0 - abs(t - 0.72) * 1.15) * (h * 0.24)))
        y = bot_y - h + dy
        hline(img, cx - hw, cx + hw, y, c_mid)
        hline(img, cx - hw, cx - max(0, hw // 2), y, c_hi)
        px(img, cx + hw, y, c_lo)
    # Side shards
    for s, sh in ((-1, int(h * 0.58)), (1, int(h * 0.48))):
        for dy in range(sh):
            t = dy / max(1, sh)
            sx = cx + s * (3 + int((1.0 - t) * 5))
            hw = max(1, round((1.0 - abs(t - 0.7)) * 2.5))
            hline(img, sx - hw, sx + hw, bot_y - sh + dy, c_hi if s < 0 else c_mid)


def draw_fungus_shelf(img, cx: int, y: int, w: int, acc, acc_hi, ink):
    hline(img, cx - w, cx + w, y, acc)
    hline(img, cx - w + 1, cx + w - 1, y - 1, acc_hi)
    hline(img, cx - w + 1, cx + w - 1, y + 1, (54, 96, 86))


def draw_pine_bough(img, cx: int, y: int, w: int, snow: bool = False):
    c_hi = SNOW_HI if snow else (106, 146, 98)
    c_mid = SNOW_MID if snow else (72, 108, 74)
    c_lo = (146, 166, 182) if snow else (46, 72, 52)
    hline(img, cx - w + 1, cx + w - 1, y - 1, c_hi)
    hline(img, cx - w, cx + w, y, c_mid)
    hline(img, cx - w + 1, cx + w - 1, y + 1, c_lo)


# ==============================================================================
# 1. OUTPOST (哨所) — Tall Slender Vertical Landmarks (10 bespoke regional forms)
# ==============================================================================
def draw_outpost(img, r: int, pal):
    w_hi, w_mid, w_lo, wd_hi, wd_mid, wd_lo, r_hi, r_mid, r_lo, acc, acc_hi, ink = pal
    if r == 0:  # Forest: Timber Watchtower (木造望楼) + warm lantern + pine branch
        draw_stone_base(img, CX, 15, 7, pal, mossy=True)
        # 4 tall stilts + diagonal cross-braces
        for sx in (CX - 10, CX - 6, CX + 6, CX + 10):
            vline(img, sx, 46, GROUND - 6, wd_mid if abs(sx - CX) > 7 else wd_lo)
        line(img, CX - 10, 56, CX + 10, 76, wd_hi, 1)
        line(img, CX + 10, 56, CX - 10, 76, wd_lo, 1)
        # Lookout balcony + rail
        rect(img, CX - 15, 44, CX + 15, 47, wd_mid)
        hline(img, CX - 15, CX + 15, 43, wd_hi)
        for rx in range(CX - 14, CX + 15, 4):
            vline(img, rx, 37, 43, wd_hi)
        hline(img, CX - 15, CX + 15, 37, wd_hi)
        # Cabin + glowing window
        rect(img, CX - 10, 29, CX + 10, 43, w_mid)
        rect(img, CX - 9, 29, CX - 4, 43, w_hi)
        rect(img, CX - 3, 33, CX + 3, 39, LANTERN)
        px(img, CX - 1, 35, LANTERN_HI)
        draw_japanese_roof(img, CX, 30, 19, 11, r_hi, r_mid, r_lo)
        draw_lantern(img, CX + 14, 52)
        draw_pine_bough(img, CX - 16, GROUND - 8, 6)
    elif r == 1:  # Highland: Tapered Stone Signal Beacon (荒原烽火台) + fire brazier + ladder
        for y in range(36, GROUND + 1):
            t = (y - 36) / (GROUND - 36)
            hw = round(10 + t * 8)
            hline(img, CX - hw, CX + hw, y, w_mid if y % 4 != 0 else w_lo)
            hline(img, CX - hw, CX - hw + 4, y, w_hi)
        # Timber crown deck + stone merlons + blazing signal brazier
        rect(img, CX - 15, 33, CX + 15, 36, wd_mid)
        hline(img, CX - 15, CX + 15, 32, wd_hi)
        for mx in (CX - 14, CX + 11):
            rect(img, mx, 27, mx + 3, 32, w_hi)
        rect(img, CX - 9, 27, CX + 9, 32, (74, 62, 54))
        hline(img, CX - 8, CX + 8, 27, (112, 86, 62))
        # Fuller blazing signal fire
        for dy in range(1, 11):
            w = max(1, 6 - dy // 2)
            hline(img, CX - w, CX + w, 27 - dy, FIRE_OUT)
        for dy in range(1, 8):
            w = max(0, 4 - dy // 2)
            hline(img, CX - w, CX + w, 27 - dy, FIRE_MID)
        rect(img, CX - 1, 22, CX + 1, 26, FIRE_IN)
        # Side wooden ladder
        vline(img, CX - 13, 40, GROUND, wd_hi)
        vline(img, CX - 9, 40, GROUND, wd_lo)
        for ly in range(44, GROUND, 5):
            hline(img, CX - 13, CX - 9, ly, wd_hi)
    elif r == 2:  # Ruins: Tall Sculpted Mossy Stone Lantern (古社大石灯笼)
        draw_stone_base(img, CX, 15, 8, pal, mossy=True)
        # Slender carved stone shaft
        rect(img, CX - 5, 50, CX + 5, GROUND - 7, w_mid)
        vline(img, CX - 4, 50, GROUND - 7, w_hi)
        vline(img, CX + 4, 50, GROUND - 7, w_lo)
        # Middle lotus platform
        rect(img, CX - 12, 44, CX + 12, 49, w_mid)
        hline(img, CX - 13, CX + 13, 45, w_hi)
        # Firebox (火袋) with warm glowing core
        rect(img, CX - 8, 32, CX + 8, 43, w_mid)
        rect(img, CX - 4, 34, CX + 4, 41, LANTERN)
        rect(img, CX - 2, 36, CX + 2, 39, LANTERN_HI)
        # Sweeping stone umbrella cap (笠) + jewel finial (宝珠)
        draw_japanese_roof(img, CX, 32, 18, 10, w_hi, w_mid, w_lo)
        circle(img, CX, 19, 3, acc)
        px(img, CX - 1, 18, acc_hi)
        # Moss tufts draped on cap
        for mx in range(CX - 14, CX + 6, 4):
            px(img, mx, 26, MOSS)
            px(img, mx + 1, 27, MOSS_LO)
    elif r == 3:  # Marsh: Tall Stilt Reed Watch Hut (高脚芦苇哨亭)
        # Water ripples & reeds at base
        hline(img, CX - 18, CX + 18, GROUND, WATER)
        hline(img, CX - 12, CX + 10, GROUND - 1, WATER_HI)
        for rx in (CX - 16, CX - 13, CX + 14, CX + 17):
            vline(img, rx, GROUND - 12, GROUND, MOSS)
            px(img, rx, GROUND - 13, (152, 134, 92))
        # Tall weathered stilts
        for sx in (CX - 11, CX - 5, CX + 5, CX + 11):
            vline(img, sx, 48, GROUND - 1, wd_mid)
        line(img, CX - 11, 56, CX + 11, 78, wd_lo)
        line(img, CX + 11, 56, CX - 11, 78, wd_lo)
        # Plank deck + narrow hut + thatched steep roof
        rect(img, CX - 14, 46, CX + 14, 49, wd_hi)
        rect(img, CX - 10, 32, CX + 10, 46, wd_mid)
        rect(img, CX - 4, 35, CX + 4, 43, (52, 46, 38))
        draw_japanese_roof(img, CX, 33, 18, 13, r_hi, r_mid, r_lo)
        draw_lantern(img, CX + 13, 54)
    elif r == 4:  # Fungal Cavern: Miner's Slanted-Roof Watch Cabin + Giant Glowing Fungi
        draw_stone_base(img, CX, 16, 10, pal)
        rect(img, CX - 12, 42, CX + 12, GROUND - 9, wd_mid)
        for vx in range(CX - 10, CX + 11, 4):
            vline(img, vx, 42, GROUND - 9, wd_lo)
        rect(img, CX - 4, 52, CX + 4, GROUND - 9, (46, 38, 32))
        # Asymmetric slanted miner roof
        for dx in range(-18, 19):
            ry = 34 + int((dx + 18) * 0.25)
            vline(img, CX + dx, ry, ry + 5, r_mid if dx > 0 else r_hi)
            px(img, CX + dx, ry + 5, r_lo)
        draw_lantern(img, CX + 15, 50)
        draw_fungus_shelf(img, CX - 15, 56, 7, acc, acc_hi, ink)
        draw_fungus_shelf(img, CX - 12, 66, 5, acc, acc_hi, ink)
        draw_fungus_shelf(img, CX + 14, 72, 6, acc, acc_hi, ink)
    elif r == 5:  # Crystal Cavern: Faceted Crystal Beacon Spire (苍晶引路尖塔)
        draw_stone_base(img, CX, 15, 9, pal)
        # Carved stone collar framing a tall soaring cobalt crystal obelisk
        rect(img, CX - 10, 62, CX + 10, GROUND - 8, w_mid)
        draw_crystal_cluster(img, CX, 68, 52, acc, acc_hi, r_lo)
        # Twin floating side crystal shards
        draw_crystal_cluster(img, CX - 13, 52, 16, r_mid, acc_hi, r_lo)
        draw_crystal_cluster(img, CX + 13, 58, 14, r_mid, acc_hi, r_lo)
    elif r == 6:  # Frostwood: Frosted Bell-Post Watchtower (霜林木钟望亭)
        draw_stone_base(img, CX, 14, 7, pal)
        for sx in (CX - 10, CX + 10):
            rect(img, sx - 1, 34, sx + 1, GROUND - 6, wd_mid)
        hline(img, CX - 13, CX + 13, 56, wd_hi)
        # Hanging verdigris temple bell inside open frame
        for dy in range(16):
            hw = 4 + (dy // 4)
            hline(img, CX - hw, CX + hw, 39 + dy, (86, 128, 122) if dy % 4 != 0 else (58, 92, 88))
        hline(img, CX - 6, CX + 6, 54, GOLD)
        # Snow-laden sweeping roof + icicles
        draw_japanese_roof(img, CX, 35, 19, 13, r_hi, r_mid, r_lo, snow=True)
        for ix in (CX - 16, CX - 8, CX + 9, CX + 16):
            vline(img, ix, 36, 39 + (abs(ix) % 3), (186, 224, 248))
    elif r == 7:  # Snow Peaks: Alpine Stacked Stone Cairn & Prayer Flags (雪岭玛尼塔)
        # Stepped snow-dusted mountain cairn
        tiers = [(16, 8), (13, 9), (10, 10), (7, 10), (4, 9)]
        cur_y = GROUND
        for hw, th in tiers:
            rect(img, CX - hw, cur_y - th, CX + hw, cur_y, w_mid)
            hline(img, CX - hw, CX + hw, cur_y - th, SNOW_HI)
            hline(img, CX - hw, CX + hw, cur_y - th + 1, SNOW_MID)
            hline(img, CX + 2, CX + hw, cur_y - 2, w_lo)
            cur_y -= th
        # Wooden prayer pole + fluttering Hokusai-blue & crimson streamers
        vline(img, CX, 14, cur_y + 2, wd_mid)
        draw_banner(img, CX, 15, 28, r_mid, r_hi, 1)
        draw_banner(img, CX, 25, 36, acc, acc_hi, -1)
    elif r == 8:  # Basalt: Obsidian Lava Brazier Tower (玄岩熔火烽塔)
        # Jagged basalt pillar with glowing lava veins
        for y in range(34, GROUND + 1):
            t = (y - 34) / (GROUND - 34)
            hw = round(8 + t * 8 + (2 if (y // 7) % 2 == 0 else 0))
            hline(img, CX - hw, CX + hw, y, r_mid if y % 5 != 0 else r_lo)
            if y % 6 == 0:
                px(img, CX - 2 + (y % 5), y, acc)
                px(img, CX - 1 + (y % 5), y + 1, acc_hi)
        # Iron fire basket + blazing fire
        rect(img, CX - 13, 28, CX + 13, 34, (54, 44, 42))
        for bx in range(CX - 11, CX + 12, 4):
            vline(img, bx, 25, 33, (88, 72, 66))
        draw_campfire(img, CX, 28)
        draw_campfire(img, CX - 4, 29)
        draw_campfire(img, CX + 4, 29)
    else:  # 9 Ashen Fort: Samurai Castle Corner Turret (古垒角楼橹)
        draw_stone_base(img, CX, 18, 16, pal)
        # Tapered white-plaster yagura tower + arrow slits
        rect(img, CX - 12, 44, CX + 12, GROUND - 15, w_mid)
        rect(img, CX - 11, 44, CX - 4, GROUND - 15, w_hi)
        for sx in (CX - 6, CX + 4):
            rect(img, sx, 50, sx + 2, 56, ink)
        draw_japanese_roof(img, CX, 45, 19, 9, r_hi, r_mid, r_lo)
        # Upper watch chamber
        rect(img, CX - 9, 28, CX + 9, 36, w_mid)
        rect(img, CX - 4, 30, CX + 4, 34, acc)
        draw_japanese_roof(img, CX, 29, 16, 10, r_hi, r_mid, r_lo, ridge_gold=True)


# ==============================================================================
# 2. PASS (关隘) — Wide Open Archways / Torii / Bridges (Hollow Passage Center!)
# ==============================================================================
def draw_pass(img, r: int, pal):
    w_hi, w_mid, w_lo, wd_hi, wd_mid, wd_lo, r_hi, r_mid, r_lo, acc, acc_hi, ink = pal
    if r == 0:  # Forest: Classic Sweeping Vermilion Mountain Torii (朱红山门鸟居)
        # Stone plinths + moss rocks
        for s in (-1, 1):
            rect(img, CX + s * 17 - 4, GROUND - 7, CX + s * 17 + 4, GROUND, (96, 94, 86))
            rect(img, CX + s * 17 - 2, 34, CX + s * 17 + 2, GROUND - 7, acc)
            vline(img, CX + s * 17 - 2, 34, GROUND - 7, acc_hi)
        # Lower nuki tie-beam
        rect(img, CX - 26, 44, CX + 26, 48, acc)
        hline(img, CX - 26, CX + 26, 44, acc_hi)
        # Central wooden nameplate tablet (扁额)
        rect(img, CX - 4, 34, CX + 4, 45, (52, 38, 26))
        rect(img, CX - 2, 36, CX + 2, 43, GOLD)
        # Sweeping upper kasagi lintel with black cap
        for dx in range(-32, 33):
            curve = int((dx * dx) / 260.0)
            y = 32 - curve
            vline(img, CX + dx, y, y + 4, acc)
            px(img, CX + dx, y - 1, (48, 38, 32))
            px(img, CX + dx, y, (72, 58, 48))
        # Sacred braided shimenawa rope + white shide zigzags
        for dx in range(-15, 16):
            sag = int(3.0 * (1.0 - (dx / 15.0) ** 2))
            px(img, CX + dx, 49 + sag, GOLD_HI)
            px(img, CX + dx, 50 + sag, GOLD_LO)
        for sx in (CX - 10, CX, CX + 10):
            vline(img, sx, 52, 56, (250, 246, 236))
    elif r == 1:  # Highland: Wind-Carved Canyon Stone Arch + Timber Braces
        for s in (-1, 1):
            for y in range(38, GROUND + 1):
                w = 8 + int(((y - 38) / 48.0) * 6)
                px0 = CX + s * 22 - w // 2
                hline(img, px0, px0 + w, y, w_mid if y % 4 != 0 else w_lo)
                px(img, px0, y, w_hi)
        # Thick rocky lintel arch spanning across
        for dx in range(-28, 29):
            arch = int((dx * dx) / 140.0)
            top = 28 + arch // 2
            bot = 42 + arch
            vline(img, CX + dx, top, min(bot, 50), w_mid if abs(dx) > 6 else w_hi)
        # Timber bracing beams + fluttering wind flags
        hline(img, CX - 24, CX + 24, 44, wd_mid)
        hline(img, CX - 24, CX + 24, 43, wd_hi)
        draw_banner(img, CX - 22, 16, 32, acc, acc_hi, 1)
        draw_banner(img, CX + 22, 18, 32, acc, acc_hi, -1)
    elif r == 2:  # Ruins: Broken Asymmetric Mossy Stone Gate (断壁苔门)
        # Left intact mossy stone pillar
        rect(img, CX - 22, 34, CX - 13, GROUND, w_mid)
        rect(img, CX - 22, 34, CX - 19, GROUND, w_hi)
        # Right taller cracked pillar
        rect(img, CX + 13, 30, CX + 22, GROUND, w_mid)
        rect(img, CX + 19, 30, CX + 22, GROUND, w_lo)
        # Cracked lintel beam tilted slightly
        for dx in range(-28, 27):
            y = 32 - (dx // 14)
            rect(img, CX + dx, y, CX + dx, y + 6, w_mid if dx > -8 else w_hi)
        # Hanging ivy vines + moss cap
        for vx, vh in ((CX - 16, 16), (CX - 6, 12), (CX + 8, 18), (CX + 18, 14)):
            vline(img, vx, 36, 36 + vh, MOSS)
            px(img, vx + 1, 36 + vh // 2, MOSS_LO)
        # Fallen rubble stones at right foot
        rect(img, CX + 24, GROUND - 6, CX + 31, GROUND, w_lo)
        rect(img, CX + 25, GROUND - 7, CX + 29, GROUND - 5, w_hi)
    elif r == 3:  # Marsh: Graceful Arched Wooden Taiko-Bashi Footbridge (泽地木拱桥)
        # Silver-blue water ripples below bridge
        hline(img, CX - 30, CX + 30, GROUND, WATER)
        hline(img, CX - 22, CX + 24, GROUND - 1, WATER_HI)
        # Twin mossy wooden pilings
        for px_c in (CX - 16, CX + 16):
            rect(img, px_c - 2, 64, px_c + 2, GROUND, wd_lo)
            px(img, px_c - 1, 65, MOSS)
        # Graceful arched plank deck + vermilion railings!
        for dx in range(-32, 33):
            t = dx / 32.0
            arch_y = round(54 + t * t * 28)
            vline(img, CX + dx, arch_y, arch_y + 5, wd_mid if dx % 4 != 0 else wd_lo)
            px(img, CX + dx, arch_y, wd_hi)
            # Handrail
            px(img, CX + dx, arch_y - 9, (186, 72, 54))
            px(img, CX + dx, arch_y - 8, (132, 48, 36))
            if dx % 8 == 0:
                vline(img, CX + dx, arch_y - 11, arch_y, wd_mid)
                px(img, CX + dx, arch_y - 12, GOLD_HI)
    elif r == 4:  # Fungal Cavern: Timber-Braced Limestone Cavern Arch
        for s in (-1, 1):
            for y in range(34, GROUND + 1):
                hw = 7 + int(((y - 34) / 52.0) * 6)
                hline(img, CX + s * 20 - hw // 2, CX + s * 20 + hw // 2, y, w_mid)
        # Jagged rocky ceiling arch
        for dx in range(-28, 29):
            arch = int((dx * dx) / 130.0)
            vline(img, CX + dx, 24 + arch // 2, 42 + arch, w_mid if abs(dx) > 10 else w_lo)
        # Heavy mine-shaft timber frame inside portal
        vline(img, CX - 15, 42, GROUND, wd_hi)
        vline(img, CX - 14, 42, GROUND, wd_mid)
        vline(img, CX + 14, 42, GROUND, wd_mid)
        vline(img, CX + 15, 42, GROUND, wd_lo)
        rect(img, CX - 18, 40, CX + 18, 43, wd_hi)
        # Glowing turquoise shelf fungi clinging to arch
        draw_fungus_shelf(img, CX - 20, 48, 6, acc, acc_hi, ink)
        draw_fungus_shelf(img, CX + 19, 54, 6, acc, acc_hi, ink)
        draw_lantern(img, CX, 47)
    elif r == 5:  # Crystal Cavern: Twin Leaning Crystal Cleft Gate (双晶裂隙门)
        # Two giant diagonal cobalt crystal formations leaning inward into a pointed portal!
        for s in (-1, 1):
            for step in range(54):
                t = step / 54.0
                cx_s = CX + s * round(28 - t * 22)
                y = GROUND - step
                hw = max(2, round((1.0 - t * 0.72) * 8))
                hline(img, cx_s - hw, cx_s + hw, y, acc if s < 0 else r_mid)
                hline(img, cx_s - hw, cx_s - max(0, hw // 2), y, acc_hi)
        draw_crystal_cluster(img, CX - 26, GROUND, 20, r_mid, acc_hi, r_lo)
        draw_crystal_cluster(img, CX + 26, GROUND, 18, r_mid, acc_hi, r_lo)
    elif r == 6:  # Frostwood: Snow-Laden Heavy Timber Gate (覆雪木栅关门)
        for s in (-1, 1):
            rect(img, CX + s * 18 - 3, 38, CX + s * 18 + 3, GROUND, wd_mid)
            vline(img, CX + s * 18 - 3, 38, GROUND, wd_hi)
            # Side log palisade spikes
            for ox in (6, 11):
                vline(img, CX + s * (18 + ox), 56, GROUND, wd_lo)
                vline(img, CX + s * (18 + ox) - 1, 58, GROUND, wd_mid)
        rect(img, CX - 24, 44, CX + 24, 48, wd_mid)
        draw_japanese_roof(img, CX, 40, 30, 12, r_hi, r_mid, r_lo, snow=True)
        for ix in (CX - 22, CX - 10, CX + 10, CX + 22):
            vline(img, ix, 41, 45, (186, 224, 248))
    elif r == 7:  # Snow Peaks: Windswept Snow Torii & Stepped Snowdrifts
        for s in (-1, 1):
            rect(img, CX + s * 17 - 2, 34, CX + s * 17 + 2, GROUND, r_mid)
            vline(img, CX + s * 17 - 2, 34, GROUND, r_hi)
            # Snowdrifts around bases
            rect(img, CX + s * 17 - 8, GROUND - 5, CX + s * 17 + 8, GROUND, SNOW_HI)
            hline(img, CX + s * 17 - 8, CX + s * 17 + 8, GROUND, SNOW_MID)
        rect(img, CX - 25, 44, CX + 25, 47, r_mid)
        rect(img, CX - 4, 34, CX + 4, 45, acc)
        px(img, CX, 39, GOLD_HI)
        # Sweeping snow-topped kasagi lintel
        for dx in range(-32, 33):
            curve = int((dx * dx) / 240.0)
            y = 32 - curve
            vline(img, CX + dx, y, y + 4, r_lo)
            vline(img, CX + dx, y - 3, y, SNOW_HI)
    elif r == 8:  # Basalt: Volcanic Chasm Chain-Bridge (裂谷铁索桥)
        # Faint molten magma glow in chasm floor
        hline(img, CX - 16, CX + 16, GROUND, acc)
        hline(img, CX - 10, CX + 10, GROUND - 1, acc_hi)
        # Jagged black basalt cliffs flanking both sides
        for s in (-1, 1):
            rect(img, CX + s * 25 - 7, 46, CX + s * 25 + 7, GROUND, r_mid)
            rect(img, CX + s * 25 - 4, 36, CX + s * 25 + 4, 48, r_hi)
            # Iron chain anchors
            rect(img, CX + s * 21 - 2, 42, CX + s * 21 + 2, 54, (74, 62, 58))
        # Dipping wooden-plank suspension deck & twin iron chains
        for dx in range(-20, 21):
            t = dx / 20.0
            sag = round(6.0 * (1.0 - t * t))
            y = 58 + sag
            vline(img, CX + dx, y, y + 3, wd_mid if dx % 3 != 0 else wd_lo)
            px(img, CX + dx, y - 10 + sag // 2, (108, 96, 92))
            if dx % 5 == 0:
                vline(img, CX + dx, y - 9 + sag // 2, y, (84, 72, 68))
    else:  # 9 Ashen Fort: Fortified Samurai Castle Barbican Gate (黑铁城门)
        # Heavy stone bastions flanking central dark portal
        for s in (-1, 1):
            rect(img, CX + s * 22 - 9, 50, CX + s * 22 + 9, GROUND, w_lo)
            rect(img, CX + s * 22 - 8, 50, CX + s * 22 - 2, GROUND, w_mid)
        # Open dark portal with heavy iron-studded lintel
        rect(img, CX - 13, 52, CX + 13, 57, (54, 42, 38))
        for rx in range(CX - 10, CX + 11, 5):
            px(img, rx, 54, GOLD)
        # Upper gatehouse gallery + sweeping black-tiled roof
        rect(img, CX - 24, 38, CX + 24, 51, w_mid)
        for wx in (CX - 14, CX, CX + 14):
            rect(img, wx - 3, 42, wx + 3, 47, acc)
        draw_japanese_roof(img, CX, 39, 32, 13, r_hi, r_mid, r_lo, ridge_gold=True)


# ==============================================================================
# 3. SUPPLY (补给) — Low Wide Horizontal Landmarks (Carts, Kura, Boathouse, Forge)
# ==============================================================================
def draw_supply(img, r: int, pal):
    w_hi, w_mid, w_lo, wd_hi, wd_mid, wd_lo, r_hi, r_mid, r_lo, acc, acc_hi, ink = pal
    if r == 0:  # Forest: Wayfarer's Two-Wheeled Wooden Supply Cart (林间大八辎重车)
        # Stacked straw rice bales & wooden supply crates
        rect(img, CX - 18, 54, CX + 14, 70, wd_mid)
        rect(img, CX - 16, 46, CX - 2, 56, (226, 198, 134))
        hline(img, CX - 16, CX - 2, 50, (176, 138, 76))
        rect(img, CX, 48, CX + 13, 58, acc)
        hline(img, CX + 1, CX + 12, 53, GOLD)
        # Low arched cloth canopy over cart
        for dx in range(-20, 17):
            arch = int((dx + 2) * (dx + 2) / 90.0)
            vline(img, CX + dx, 36 + arch, 42 + arch, w_hi if dx < 0 else w_mid)
        # Long wooden pull-shafts extending right
        hline(img, CX - 22, CX + 28, 70, wd_hi)
        hline(img, CX - 22, CX + 28, 71, wd_lo)
        # Large spoked wooden cart wheel!
        circle(img, CX - 4, 76, 11, wd_lo)
        circle(img, CX - 4, 76, 9, wd_hi)
        circle(img, CX - 4, 76, 7, (0, 0, 0, 0))
        circle(img, CX - 4, 76, 3, wd_mid)
        line(img, CX - 12, 76, CX + 4, 76, wd_mid)
        line(img, CX - 4, 68, CX - 4, 84, wd_mid)
        line(img, CX - 10, 70, CX + 2, 82, wd_mid)
        line(img, CX + 2, 70, CX - 10, 82, wd_mid)
    elif r == 1:  # Highland: Desert Waystation Lean-To + Stacked Barrels & Jars
        # Back posts & slanted canvas awning
        vline(img, CX - 24, 46, GROUND, wd_mid)
        vline(img, CX + 22, 54, GROUND, wd_lo)
        for dx in range(-26, 26):
            y = 44 + int((dx + 26) * 0.18)
            vline(img, CX + dx, y, y + 6, acc if (dx // 4) % 2 == 0 else w_hi)
        # Wooden barrels & terracotta amphorae beneath shade
        for bx in (CX - 16, CX - 6, CX + 4):
            rect(img, bx - 4, 68, bx + 4, GROUND, wd_mid)
            hline(img, bx - 4, bx + 4, 72, (74, 62, 54))
            hline(img, bx - 4, bx + 4, 81, (74, 62, 54))
        circle(img, CX + 15, 79, 5, acc)
        rect(img, CX + 13, 71, CX + 17, 75, acc_hi)
        rect(img, CX - 10, 58, CX + 2, 68, wd_hi)
    elif r == 2:  # Ruins: Classic White-Plaster Kura Storehouse (古道土藏库)
        draw_stone_base(img, CX, 24, 6, pal, mossy=True)
        rect(img, CX - 22, 50, CX + 22, GROUND - 5, w_hi)
        # Traditional namako-kabe dark lower wainscot
        rect(img, CX - 22, 68, CX + 22, GROUND - 5, (72, 74, 70))
        for nx in range(CX - 20, CX + 21, 6):
            px(img, nx, 73, w_hi)
            px(img, nx + 3, 78, w_hi)
        # Heavy iron vault door
        rect(img, CX - 6, 58, CX + 6, GROUND - 5, (56, 58, 56))
        hline(img, CX - 5, CX + 5, 65, GOLD)
        hline(img, CX - 5, CX + 5, 73, GOLD)
        draw_japanese_roof(img, CX, 52, 29, 14, r_hi, r_mid, r_lo)
    elif r == 3:  # Marsh: Reed-Roof Boathouse & Moored Wooden Skiff (泽畔舟屋与扁舟)
        hline(img, CX - 30, CX + 32, GROUND, WATER)
        hline(img, CX - 24, CX + 28, GROUND - 1, WATER_HI)
        # Squat boathouse on left
        rect(img, CX - 26, 58, CX + 4, GROUND - 1, wd_mid)
        rect(img, CX - 20, 66, CX - 4, GROUND - 1, (48, 44, 38))
        draw_japanese_roof(img, CX - 11, 59, 20, 12, r_hi, r_mid, r_lo)
        # Moored flat-bottomed skiff on right!
        for dy in range(6):
            hw = 14 - dy
            hline(img, CX + 16 - hw, CX + 16 + hw, GROUND - 6 + dy, wd_hi if dy < 2 else wd_mid)
        # Stacked wicker supply baskets
        circle(img, CX - 12, 81, 4, (214, 186, 126))
        circle(img, CX + 14, 79, 3, (214, 186, 126))
    elif r == 4:  # Fungal Cavern: Timber Ore-Lift Scaffold & Crates (矿道木吊架)
        draw_stone_base(img, CX, 26, 6, pal)
        # Sturdy A-frame timber hoist
        for s in (-1, 1):
            line(img, CX + s * 22, GROUND - 5, CX + s * 14, 42, wd_mid, 3)
        rect(img, CX - 22, 42, CX + 22, 46, wd_hi)
        # Pulley wheel + hanging wicker ore basket!
        circle(img, CX - 6, 48, 3, (88, 78, 72))
        vline(img, CX - 6, 50, 62, (176, 152, 110))
        rect(img, CX - 12, 62, CX, 73, (176, 138, 86))
        hline(img, CX - 12, CX, 66, wd_lo)
        # Iron-banded supply chests on right
        rect(img, CX + 5, 68, CX + 20, GROUND - 5, wd_mid)
        hline(img, CX + 5, CX + 20, 72, GOLD)
        draw_fungus_shelf(img, CX - 22, 74, 5, acc, acc_hi, ink)
    elif r == 5:  # Crystal Cavern: Gem-Filled Mine Cart & Timber Shed (晶石矿车)
        # Iron rail tracks
        hline(img, CX - 30, CX + 30, GROUND, (96, 106, 122))
        for tx in range(CX - 28, CX + 29, 6):
            rect(img, tx, GROUND - 2, tx + 2, GROUND, wd_lo)
        # Timber depot shed on left
        rect(img, CX - 26, 54, CX - 2, GROUND - 2, wd_mid)
        draw_japanese_roof(img, CX - 14, 55, 17, 10, r_hi, r_mid, r_lo)
        # Wooden mine cart overflowing with glowing cobalt crystals on right!
        rect(img, CX + 4, 66, CX + 26, 80, wd_hi)
        hline(img, CX + 4, CX + 26, 71, (72, 78, 92))
        circle(img, CX + 9, 83, 4, (72, 78, 92))
        circle(img, CX + 21, 83, 4, (72, 78, 92))
        draw_crystal_cluster(img, CX + 15, 67, 18, acc, acc_hi, r_lo)
    elif r == 6:  # Frostwood: Snow-Roofed Notched Log Granary + Firewood Pile
        # Horizontal notched log cabin
        for ly in range(56, GROUND + 1, 4):
            rect(img, CX - 22, ly, CX + 12, ly + 3, wd_mid)
            hline(img, CX - 22, CX + 12, ly, wd_hi)
            hline(img, CX - 22, CX + 12, ly + 3, wd_lo)
        # Warm glowing window
        rect(img, CX - 14, 62, CX - 6, 70, LANTERN)
        rect(img, CX - 12, 64, CX - 8, 68, LANTERN_HI)
        # Heavy snow roof
        draw_japanese_roof(img, CX - 5, 57, 24, 14, r_hi, r_mid, r_lo, snow=True)
        # Stacked firewood pile on right
        for fy in (GROUND - 3, GROUND - 8, GROUND - 13):
            for fx in range(CX + 15, CX + 28, 4):
                circle(img, fx, fy, 2, wd_hi if fy < GROUND - 8 else wd_mid)
    elif r == 7:  # Snow Peaks: Alpine Runner Sled & Windbreak Supply Shed (雪橇补给棚)
        # Low stone windbreak hut on left
        rect(img, CX - 26, 58, CX, GROUND, w_mid)
        draw_japanese_roof(img, CX - 13, 59, 18, 10, r_hi, r_mid, r_lo, snow=True)
        # Alpine wooden runner sled packed with bundles on right!
        hline(img, CX + 4, CX + 28, GROUND, wd_lo)
        line(img, CX + 28, GROUND, CX + 32, GROUND - 6, wd_hi, 2)
        rect(img, CX + 6, GROUND - 5, CX + 26, GROUND - 2, wd_mid)
        rect(img, CX + 8, GROUND - 15, CX + 24, GROUND - 5, acc)
        hline(img, CX + 8, CX + 24, GROUND - 10, GOLD_HI)
        rect(img, CX + 10, GROUND - 21, CX + 20, GROUND - 15, (238, 224, 186))
    elif r == 8:  # Basalt: Field Smithy & Glowing Forge Hearth (玄岩行军铁炉)
        # Stone forge furnace on left with glowing coal bed
        rect(img, CX - 24, 58, CX - 2, GROUND, r_mid)
        rect(img, CX - 20, 68, CX - 6, 78, acc)
        rect(img, CX - 18, 70, CX - 8, 76, acc_hi)
        # Squat stone chimney + glowing forge lip
        rect(img, CX - 18, 42, CX - 8, 58, r_lo)
        rect(img, CX - 19, 40, CX - 7, 42, r_mid)
        hline(img, CX - 16, CX - 10, 39, acc)
        hline(img, CX - 15, CX - 11, 38, acc_hi)
        # Heavy iron anvil + weapon rack on right
        rect(img, CX + 4, 76, CX + 14, GROUND, wd_lo)
        rect(img, CX + 2, 70, CX + 17, 76, (94, 96, 104))
        hline(img, CX + 3, CX + 16, 70, (176, 182, 194))
        # Standing katana/spear rack
        for sx in (CX + 20, CX + 24, CX + 28):
            vline(img, sx, 54, GROUND, (176, 182, 194))
        hline(img, CX + 18, CX + 30, 74, wd_mid)
    else:  # 9 Ashen Fort: Imperial Siege Munitions Pavilion + War Drum (攻城军械库)
        draw_stone_base(img, CX, 28, 6, pal)
        # Open dark-timber pavilion + hanging taiko war-drum!
        for sx in (CX - 24, CX + 24):
            rect(img, sx - 1, 52, sx + 1, GROUND - 5, wd_mid)
        draw_japanese_roof(img, CX, 53, 30, 11, r_hi, r_mid, r_lo, ridge_gold=True)
        # Big round taiko war drum in center!
        circle(img, CX - 6, 71, 9, acc)
        circle(img, CX - 6, 71, 6, (242, 224, 182))
        circle(img, CX - 6, 71, 2, acc)
        # Spear rack & lacquer chests on right
        rect(img, CX + 7, 70, CX + 20, GROUND - 5, acc)
        hline(img, CX + 7, CX + 20, 74, GOLD_HI)
        for sx in (CX + 10, CX + 15, CX + 19):
            vline(img, sx, 54, 70, (196, 202, 212))


# ==============================================================================
# 4. CAMP (营地) — Pitched Tents, Jinmaku Curtains, Yurts + Campfire & Banners
# ==============================================================================
def draw_camp(img, r: int, pal):
    w_hi, w_mid, w_lo, wd_hi, wd_mid, wd_lo, r_hi, r_mid, r_lo, acc, acc_hi, ink = pal
    if r == 0:  # Forest: Samurai Pitched Field Tent + Jinmaku + Campfire + Banner
        # Classic triangular peaked samurai tent
        for dy in range(34):
            hw = round(2 + dy * 0.62)
            y = GROUND - 34 + dy
            hline(img, CX - 6 - hw, CX - 6 + hw, y, w_hi if dy < 16 else w_mid)
            hline(img, CX - 6 + 2, CX - 6 + hw, y, w_lo)
        # Horizontal clan stripe + dark open entrance
        hline(img, CX - 20, CX + 8, GROUND - 16, r_mid)
        hline(img, CX - 21, CX + 9, GROUND - 14, r_lo)
        for dy in range(16):
            hw = max(1, dy // 3)
            hline(img, CX - 6 - hw, CX - 6 + hw, GROUND - 16 + dy, (46, 38, 30))
        # Tall war banner + warm campfire on right!
        draw_banner(img, CX + 16, 32, GROUND, acc, acc_hi, 1)
        draw_campfire(img, CX + 18, GROUND)
    elif r == 1:  # Highland: Wide Ochre Nomad Pavilion + Guy Ropes + Campfire
        for dy in range(32):
            hw = round(4 + dy * 0.78)
            y = GROUND - 32 + dy
            hline(img, CX - 4 - hw, CX - 4 + hw, y, acc if dy % 6 < 2 else w_mid)
            hline(img, CX - 4 + 4, CX - 4 + hw, y, w_lo)
        rect(img, CX - 10, GROUND - 16, CX + 2, GROUND, (54, 38, 28))
        line(img, CX - 28, GROUND - 1, CX - 22, GROUND - 14, wd_lo)
        draw_campfire(img, CX + 20, GROUND)
        draw_banner(img, CX - 4, 36, 56, acc_hi, GOLD_HI, 1)
    elif r == 2:  # Ruins: Ruined Stone Pillar Lean-To Bivouac + Campfire
        # Tall mossy broken stone column on left
        rect(img, CX - 24, 34, CX - 12, GROUND, w_mid)
        rect(img, CX - 24, 34, CX - 19, GROUND, w_hi)
        hline(img, CX - 25, CX - 11, 34, MOSS)
        vline(img, CX - 20, 35, 44, MOSS_LO)
        # Shaded bivouac shelter interior under draped tarp + pitched roof canvas
        for dx in range(36):
            roof_y = 48 + int(dx * 0.96)
            sx = CX - 12 + dx
            if roof_y < GROUND:
                # Shaded inner shelter & warm lantern-lit interior near pillar
                inner_col = (68, 62, 54) if dx < 14 else (52, 48, 42)
                vline(img, sx, roof_y + 4, GROUND, inner_col)
                # Draped heavy mossy-olive waxed tarp on top
                vline(img, sx, roof_y, min(GROUND, roof_y + 5), r_hi if dx < 16 else r_mid)
                px(img, sx, roof_y, (194, 206, 178) if dx < 12 else r_hi)
        # Timber prop pole & rolled supply pack inside lean-to
        vline(img, CX - 4, 58, GROUND, wd_hi)
        rect(img, CX - 10, GROUND - 8, CX - 2, GROUND, wd_mid)
        hline(img, CX - 10, CX - 2, GROUND - 8, GOLD_HI)
        # Warm lantern hung under eaves + campfire outside right edge
        draw_lantern(img, CX - 7, 56)
        draw_campfire(img, CX + 20, GROUND)
    elif r == 3:  # Marsh: Curved Hoop Canvas Shelter on Dry Timber Deck
        hline(img, CX - 28, CX + 28, GROUND, WATER)
        # Raised timber deck on short stilts
        for sx in (CX - 22, CX - 8, CX + 8, CX + 22):
            vline(img, sx, GROUND - 8, GROUND, wd_lo)
        rect(img, CX - 24, GROUND - 10, CX + 24, GROUND - 7, wd_hi)
        # Domed waxed-canvas hoop tent
        for dx in range(-18, 13):
            t = (dx + 3) / 15.0
            h = round(22 * math.sqrt(max(0.0, 1.0 - t * t)))
            vline(img, CX + dx, GROUND - 10 - h, GROUND - 10, w_hi if dx < -2 else w_mid)
        rect(img, CX - 8, GROUND - 22, CX + 2, GROUND - 10, (54, 48, 40))
        draw_lantern(img, CX + 18, GROUND - 18)
        vline(img, CX + 18, GROUND - 22, GROUND - 10, wd_mid)
    elif r == 4:  # Fungal Cavern: Boulder-Nestled Miner Tent + Giant Glowing Mushroom
        # Big cave boulder on left
        circle(img, CX - 16, GROUND - 14, 15, w_mid)
        circle(img, CX - 19, GROUND - 17, 10, w_hi)
        draw_fungus_shelf(img, CX - 20, GROUND - 26, 9, acc, acc_hi, ink)
        # Pitched miner canvas tent on right
        for dy in range(28):
            hw = round(2 + dy * 0.65)
            y = GROUND - 28 + dy
            hline(img, CX + 6 - hw, CX + 6 + hw, y, wd_hi if dy < 14 else wd_mid)
        rect(img, CX + 2, GROUND - 13, CX + 10, GROUND, (42, 34, 28))
        draw_lantern(img, CX + 6, GROUND - 18)
    elif r == 5:  # Crystal Cavern: Expedition Tent + Glowing Crystal Cluster
        for dy in range(32):
            hw = round(2 + dy * 0.65)
            y = GROUND - 32 + dy
            hline(img, CX - 8 - hw, CX - 8 + hw, y, w_hi if dy < 16 else w_mid)
            if dy in (16, 17, 18):
                hline(img, CX - 8 - hw, CX - 8 + hw, y, r_mid)
        rect(img, CX - 12, GROUND - 14, CX - 4, GROUND, (42, 46, 58))
        draw_crystal_cluster(img, CX + 18, GROUND, 28, acc, acc_hi, r_lo)
        draw_lantern(img, CX + 4, GROUND - 10)
    elif r == 6:  # Frostwood: Domed Snow-Dusted Winter Yurt + Chimney Smoke (霜林暖炉圆帐)
        # Warm domed felt yurt
        for dx in range(-22, 23):
            t = dx / 22.0
            dome_h = round(14 * math.sqrt(max(0.0, 1.0 - t * t)))
            vline(img, CX + dx, GROUND - 18 - dome_h, GROUND, w_hi if dx < 0 else w_mid)
            vline(img, CX + dx, GROUND - 18 - dome_h, GROUND - 14 - dome_h, SNOW_HI)
        # Warm glowing doorway
        rect(img, CX - 5, GROUND - 14, CX + 5, GROUND, LANTERN)
        rect(img, CX - 3, GROUND - 12, CX + 3, GROUND - 2, LANTERN_HI)
        # Little stove pipe with snow-capped hood + frosted pine boughs beside yurt
        rect(img, CX + 5, 44, CX + 7, 56, (72, 68, 66))
        rect(img, CX + 3, 41, CX + 9, 44, SNOW_HI)
        hline(img, CX + 3, CX + 9, 44, SNOW_MID)
        # Decorative winter felt band around yurt
        hline(img, CX - 22, CX + 22, GROUND - 16, r_mid)
        hline(img, CX - 22, CX + 22, GROUND - 15, acc)
        # Frosted pine sapling on right
        vline(img, CX + 25, GROUND - 16, GROUND, wd_lo)
        draw_pine_bough(img, CX + 25, GROUND - 16, 4, snow=True)
        draw_pine_bough(img, CX + 25, GROUND - 11, 6, snow=True)
        draw_pine_bough(img, CX + 25, GROUND - 6, 7, snow=True)
    elif r == 7:  # Snow Peaks: Steep Alpine A-Frame Tent + Bonfire + Summit Flag
        for dy in range(36):
            hw = round(1 + dy * 0.54)
            y = GROUND - 36 + dy
            hline(img, CX - 8 - hw, CX - 8 + hw, y, r_hi if dy < 18 else r_mid)
            hline(img, CX - 8 - hw, CX - 8 - hw + 3, y, SNOW_HI)
        rect(img, CX - 12, GROUND - 14, CX - 4, GROUND, (40, 44, 56))
        draw_campfire(img, CX + 16, GROUND)
        draw_banner(img, CX - 8, 28, 52, acc, acc_hi, 1)
    elif r == 8:  # Basalt: Dark-Canvas War Pavilion + Twin Iron Fire-Pots
        for dy in range(30):
            hw = round(8 + dy * 0.56)
            y = GROUND - 30 + dy
            hline(img, CX - hw, CX + hw, y, r_mid if dy % 5 != 0 else r_lo)
        hline(img, CX - 14, CX + 14, GROUND - 24, acc)
        rect(img, CX - 6, GROUND - 16, CX + 6, GROUND, (28, 22, 20))
        # Twin blazing iron braziers flanking tent!
        for bx in (CX - 25, CX + 25):
            rect(img, bx - 3, GROUND - 8, bx + 3, GROUND, (62, 52, 48))
            draw_campfire(img, bx, GROUND - 8)
    else:  # 9 Ashen Fort: Imperial Command Jinmaku + Crossed War-Banners (本阵大帷幕)
        # Crisp striped imperial curtain wall (阵幕)
        rect(img, CX - 26, GROUND - 20, CX + 26, GROUND, (54, 42, 38))
        hline(img, CX - 26, CX + 26, GROUND - 16, acc)
        hline(img, CX - 26, CX + 26, GROUND - 15, acc_hi)
        hline(img, CX - 26, CX + 26, GROUND - 7, GOLD)
        # Central golden mon crest on curtain
        circle(img, CX, GROUND - 11, 3, GOLD_HI)
        # Inner command tent roof peeking above curtain
        draw_japanese_roof(img, CX, GROUND - 19, 20, 12, r_hi, r_mid, r_lo, ridge_gold=True)
        # Twin tall war banners flanking command post
        draw_banner(img, CX - 24, 30, GROUND, acc, GOLD_HI, -1)
        draw_banner(img, CX + 24, 30, GROUND, acc, GOLD_HI, 1)


# ==============================================================================
# 5. DUEL (首领决斗) — Grand Multi-Tiered Architectural Monuments (Tallest & Boldest!)
# ==============================================================================
def draw_duel(img, r: int, pal):
    w_hi, w_mid, w_lo, wd_hi, wd_mid, wd_lo, r_hi, r_mid, r_lo, acc, acc_hi, ink = pal
    if r == 0:  # Forest: Grand Ancient Forest Shrine Hall (古林本殿) with chigi roof-horns!
        draw_stone_base(img, CX, 28, 9, pal, mossy=True)
        # Stepped wooden entrance stairs
        rect(img, CX - 8, GROUND - 8, CX + 8, GROUND, wd_hi)
        for sy in range(GROUND - 7, GROUND, 2):
            hline(img, CX - 8, CX + 8, sy, wd_lo)
        # Vermilion shrine hall body + twin warm paper sanctum lanterns
        rect(img, CX - 24, 52, CX + 24, GROUND - 8, w_hi)
        for px_c in (CX - 22, CX - 12, CX + 12, CX + 22):
            rect(img, px_c - 1, 52, px_c + 1, GROUND - 8, acc)
        rect(img, CX - 7, 56, CX + 7, GROUND - 8, (54, 36, 26))
        draw_lantern(img, CX - 16, 62)
        draw_lantern(img, CX + 16, 62)
        # Sweeping shrine roof + gilded chigi crossed gable horns!
        draw_japanese_roof(img, CX, 53, 34, 18, r_hi, r_mid, r_lo, ridge_gold=True)
        line(img, CX - 14, 36, CX - 22, 22, GOLD_HI, 2)
        line(img, CX + 14, 36, CX + 22, 22, GOLD_HI, 2)
        # Upper golden shrine crest
        circle(img, CX, 28, 4, acc)
        circle(img, CX, 28, 2, GOLD_HI)
    elif r == 1:  # Highland: Twin-Tiered Amber Mesa Citadel Keep (琥珀崖塞主楼)
        draw_stone_base(img, CX, 28, 12, pal)
        rect(img, CX - 24, 52, CX + 24, GROUND - 11, w_mid)
        rect(img, CX - 24, 52, CX - 12, GROUND - 11, w_hi)
        rect(img, CX - 6, 62, CX + 6, GROUND - 11, (54, 36, 24))
        draw_japanese_roof(img, CX, 53, 32, 11, r_hi, r_mid, r_lo)
        # Second upper fortress tier
        rect(img, CX - 15, 32, CX + 15, 43, w_mid)
        rect(img, CX - 5, 35, CX + 5, 40, acc)
        draw_japanese_roof(img, CX, 33, 24, 11, r_hi, r_mid, r_lo, ridge_gold=True)
        draw_banner(img, CX - 22, 22, 46, acc, GOLD_HI, -1)
        draw_banner(img, CX + 22, 22, 46, acc, GOLD_HI, 1)
    elif r == 2:  # Ruins: Iconic Five-Tier Mossy Japanese Pagoda (暮色五重古塔)!
        draw_stone_base(img, CX, 20, 7, pal, mossy=True)
        # 4 stacked graceful pagoda tiers shrinking gracefully upward + tall bronze spire!
        tiers = [
            (GROUND - 7, 13, 24, 8),
            (GROUND - 21, 11, 21, 7),
            (GROUND - 34, 9, 18, 7),
            (GROUND - 46, 7, 15, 6),
        ]
        for base_y, wall_hw, roof_hw, wall_h in tiers:
            rect(img, CX - wall_hw, base_y - wall_h, CX + wall_hw, base_y, w_mid)
            rect(img, CX - wall_hw, base_y - wall_h, CX - wall_hw + 3, base_y, w_hi)
            rect(img, CX - 2, base_y - wall_h + 2, CX + 2, base_y - 1, LANTERN)
            px(img, CX, base_y - wall_h + 3, LANTERN_HI)
            draw_japanese_roof(img, CX, base_y - wall_h + 1, roof_hw, 7, r_hi, r_mid, r_lo, ridge_gold=(wall_hw <= 9))
        # Tall bronze sōrin spire (相轮) reaching toward top!
        vline(img, CX, 12, GROUND - 58, acc)
        vline(img, CX - 1, 16, GROUND - 58, acc_hi)
        for ry in (16, 20, 24):
            hline(img, CX - 3, CX + 3, ry, GOLD_HI)
    elif r == 3:  # Marsh: Monumental Circular Stone Sluice-Gate + Wooden Waterwheel (泽地古水门)!
        hline(img, CX - 32, CX + 32, GROUND, WATER)
        hline(img, CX - 26, CX + 26, GROUND - 1, WATER_HI)
        # Giant mossy circular stone ring arch!
        circle(img, CX, 56, 27, w_mid)
        circle(img, CX - 2, 54, 24, w_hi)
        circle(img, CX, 58, 17, (0, 0, 0, 0))
        # Dark tunnel arch recess at bottom half
        rect(img, CX - 26, 76, CX + 26, GROUND - 1, w_lo)
        rect(img, CX - 14, 62, CX + 14, GROUND - 1, WATER)
        # Giant wooden sluice waterwheel half-submerged on right!
        circle(img, CX + 14, 70, 14, wd_lo)
        circle(img, CX + 14, 70, 12, wd_hi)
        circle(img, CX + 14, 70, 9, (0, 0, 0, 0))
        circle(img, CX + 14, 70, 4, wd_mid)
        for ang in range(0, 360, 45):
            rad = math.radians(ang)
            line(img, CX + 14, 70, CX + 14 + round(math.cos(rad) * 14), 70 + round(math.sin(rad) * 14), wd_mid)
        # Moss crown on stone floodgate
        for mx in range(CX - 14, CX + 15, 4):
            px(img, mx, 30, MOSS)
            px(img, mx + 1, 31, MOSS_LO)
    elif r == 4:  # Fungal Cavern: Colossal Ancient Stone Seal Ring + Luminous Fungi (幽菌古石环)!
        draw_stone_base(img, CX, 26, 7, pal)
        # Monumental carved circular monolith ring
        circle(img, CX, 52, 26, w_mid)
        circle(img, CX - 2, 50, 23, w_hi)
        circle(img, CX, 52, 15, (38, 46, 46))
        # Glowing turquoise core emblem suspended in center
        circle(img, CX, 52, 5, acc)
        circle(img, CX, 52, 2, acc_hi)
        # Lush glowing shelf mushrooms growing around the stone ring!
        draw_fungus_shelf(img, CX - 25, 48, 8, acc, acc_hi, ink)
        draw_fungus_shelf(img, CX + 24, 42, 8, acc, acc_hi, ink)
        draw_fungus_shelf(img, CX - 20, 68, 9, acc, acc_hi, ink)
        draw_fungus_shelf(img, CX + 21, 66, 9, acc, acc_hi, ink)
        draw_fungus_shelf(img, CX, 27, 9, acc, acc_hi, ink)
    elif r == 5:  # Crystal Cavern: Sovereign Crystal Obelisk Citadel (苍晶圣碑殿)!
        draw_stone_base(img, CX, 28, 10, pal)
        # Stepped quartz altar stairs
        rect(img, CX - 18, 70, CX + 18, GROUND - 9, w_hi)
        rect(img, CX - 12, 64, CX + 12, 70, w_mid)
        # Soaring central crystal spire + twin flanking crystal wings
        draw_crystal_cluster(img, CX, 68, 56, acc, acc_hi, r_lo)
        draw_crystal_cluster(img, CX - 18, 74, 34, r_mid, acc_hi, r_lo)
        draw_crystal_cluster(img, CX + 18, 74, 34, r_mid, acc_hi, r_lo)
        # Golden floating halo diamond at apex
        px(img, CX, 12, GOLD_HI)
        hline(img, CX - 2, CX + 2, 13, GOLD_HI)
        px(img, CX, 14, GOLD)
    elif r == 6:  # Frostwood: Majestic Two-Tier Frozen Shōrō Bell-Tower Shrine (寒林古钟楼)
        draw_stone_base(img, CX, 26, 10, pal)
        # Lower sturdy frosted timber skirt
        rect(img, CX - 22, 58, CX + 22, GROUND - 9, wd_mid)
        draw_japanese_roof(img, CX, 59, 30, 10, r_hi, r_mid, r_lo, snow=True)
        # Open upper bell-chamber pillars + giant verdigris bronze bell!
        for sx in (CX - 14, CX + 14):
            rect(img, sx - 2, 34, sx + 2, 50, wd_hi)
        for dy in range(15):
            hw = 5 + dy // 3
            hline(img, CX - hw, CX + hw, 36 + dy, (84, 130, 124) if dy % 3 != 0 else (56, 92, 88))
        hline(img, CX - 8, CX + 8, 50, GOLD_HI)
        draw_japanese_roof(img, CX, 36, 26, 14, r_hi, r_mid, r_lo, snow=True, ridge_gold=True)
    elif r == 7:  # Snow Peaks: Three-Tiered Snow-Crowned Castle Keep (雪峰天守阁)!
        draw_stone_base(img, CX, 28, 12, pal)
        # Tier 1 white plaster castle body + Hokusai-blue snow roof
        rect(img, CX - 24, 60, CX + 24, GROUND - 11, w_hi)
        rect(img, CX - 5, 66, CX + 5, GROUND - 11, (48, 54, 68))
        draw_japanese_roof(img, CX, 61, 33, 10, r_hi, r_mid, r_lo, snow=True)
        # Tier 2
        rect(img, CX - 17, 42, CX + 17, 52, w_hi)
        for wx in (CX - 9, CX, CX + 9):
            rect(img, wx - 2, 45, wx + 2, 49, r_lo)
        draw_japanese_roof(img, CX, 43, 26, 9, r_hi, r_mid, r_lo, snow=True)
        # Tier 3 crown keep + golden shachihoko finials!
        rect(img, CX - 10, 26, CX + 10, 35, w_hi)
        rect(img, CX - 4, 28, CX + 4, 33, acc)
        draw_japanese_roof(img, CX, 27, 19, 10, r_hi, r_mid, r_lo, snow=True, ridge_gold=True)
    elif r == 8:  # Basalt: Obsidian Magma Citadel Gate (玄岩熔火魔门)
        # Twin towering obsidian horns flanking a blazing magma gate!
        draw_stone_base(img, CX, 28, 8, pal)
        for s in (-1, 1):
            rect(img, CX + s * 18 - 8, 34, CX + s * 18 + 8, GROUND - 7, r_mid)
            rect(img, CX + s * 18 - 4, 20, CX + s * 18 + 4, 36, r_hi)
            # Glowing magma vein down each tower
            vline(img, CX + s * 18, 28, GROUND - 8, acc)
            vline(img, CX + s * 18 - s, 32, GROUND - 10, acc_hi)
        # Central dark arched portal + giant blazing cauldron
        rect(img, CX - 10, 44, CX + 10, GROUND - 7, (32, 24, 22))
        draw_japanese_roof(img, CX, 46, 28, 12, r_hi, r_mid, r_lo, ridge_gold=True)
        draw_campfire(img, CX, GROUND - 8)
        draw_campfire(img, CX - 4, GROUND - 7)
        draw_campfire(img, CX + 4, GROUND - 7)
    else:  # 9 Ashen Fort: Grand Imperial Black-Lacquer Tenshukaku (灰烬黑漆天守阁)!
        draw_stone_base(img, CX, 30, 13, pal)
        # Tier 1 grand dark-lacquer & crimson castle hall
        rect(img, CX - 25, 58, CX + 25, GROUND - 12, w_mid)
        rect(img, CX - 7, 64, CX + 7, GROUND - 12, acc)
        hline(img, CX - 7, CX + 7, 68, GOLD_HI)
        draw_japanese_roof(img, CX, 59, 34, 10, r_hi, r_mid, r_lo, ridge_gold=True)
        # Tier 2
        rect(img, CX - 18, 40, CX + 18, 50, w_mid)
        for wx in (CX - 10, CX, CX + 10):
            rect(img, wx - 2, 43, wx + 2, 47, LANTERN)
        draw_japanese_roof(img, CX, 41, 27, 9, r_hi, r_mid, r_lo, ridge_gold=True)
        # Tier 3 imperial crown + glowing crimson sanctum + twin banners!
        rect(img, CX - 11, 24, CX + 11, 33, acc)
        rect(img, CX - 5, 26, CX + 5, 31, LANTERN)
        draw_japanese_roof(img, CX, 25, 20, 10, r_hi, r_mid, r_lo, ridge_gold=True)
        draw_banner(img, CX - 28, 42, 68, acc, GOLD_HI, -1)
        draw_banner(img, CX + 28, 42, 68, acc, GOLD_HI, 1)


BUILDERS = {
    "outpost": draw_outpost,
    "pass": draw_pass,
    "supply": draw_supply,
    "camp": draw_camp,
    "duel": draw_duel,
}


def seat_on_diorama_terrace(img: Image.Image, region_idx: int, kind: str, pal) -> Image.Image:
    """Seat every miniature landmark on a grounded cut-stone / timber terrace plinth
    with sunlit bevel, masonry seams, and warm flanking shrine lanterns on Duel & night chapters."""
    bbox = img.getbbox()
    if not bbox:
        return img
    w_hi, w_mid, w_lo, wd_hi, wd_mid, wd_lo, r_hi, r_mid, r_lo, acc, acc_hi, ink = pal
    # Measure horizontal footprint near the bottom of the building.
    sp = img.load()
    xs = [x for y in range(max(8, GROUND - 12), GROUND + 1) for x in range(4, W - 4) if sp[x, y][3] > 0]
    if not xs:
        xs = [bbox[0], bbox[2] - 1]
    left_x = max(6, min(xs) - 3)
    right_x = min(W - 7, max(xs) + 3)
    # Shift architecture up cleanly by 4px to make room for the 5px grounded stone terrace.
    terrace_h = 5 if kind == "duel" else 4
    shift_y = min(terrace_h, max(0, bbox[1] - 9))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if shift_y > 0:
        out.alpha_composite(img, (0, -shift_y))
    else:
        out.alpha_composite(img, (0, 0))

    # Choose region-authentic terrace stone / snow / water-pier colors.
    if region_idx in (6, 7):
        top_c, mid_c, bot_c = SNOW_HI, (176, 192, 210), (112, 130, 152)
    elif region_idx == 3:
        top_c, mid_c, bot_c = wd_hi, wd_mid, wd_lo
    elif region_idx in (8, 9):
        top_c, mid_c, bot_c = (146, 132, 126), (96, 86, 84), (56, 48, 50)
    else:
        top_c, mid_c, bot_c = w_hi, w_mid, w_lo

    # Tapered bevelled stone diorama base right at GROUND!
    y_top = GROUND - terrace_h + 1
    for dy in range(terrace_h):
        y = y_top + dy
        expand = dy // 2
        x0 = max(5, left_x - expand)
        x1 = min(W - 6, right_x + expand)
        col = top_c if dy == 0 else (mid_c if dy < terrace_h - 1 else bot_c)
        hline(out, x0, x1, y, col)
        # Left sunlit highlight & right shaded masonry edge
        hline(out, x0, min(x1, x0 + 5), y, top_c if dy < terrace_h - 1 else mid_c)
        hline(out, max(x0, x1 - 5), x1, y, bot_c)
        if dy == 1 or dy == 3:
            for sx in range(x0 + 4, x1 - 3, 6):
                px(out, sx, y, bot_c)
    # Center stepping stone accent (entrance threshold)
    step_hw = 5 if kind == "duel" else 3
    hline(out, CX - step_hw, CX + step_hw, y_top, GOLD_HI if kind == "duel" else top_c)
    if kind == "duel":
        hline(out, CX - step_hw - 1, CX + step_hw + 1, y_top + 1, GOLD)

    # Re-composite the shifted architecture cleanly over the terrace top lip so doors/stairs sit flush!
    if shift_y > 0:
        out.alpha_composite(img, (0, -shift_y))

    # Draw glowing warm lanterns in front of terrace corners on Duel monuments & night/cavern stages!
    is_nocturnal = region_idx in (2, 4, 5, 7, 8, 9)
    if kind == "duel":
        lx0 = max(7, left_x - 1)
        lx1 = min(W - 8, right_x + 1)
        for lx in (lx0, lx1):
            vline(out, lx, y_top - 6, y_top, w_lo)
            draw_lantern(out, lx, y_top - 8)
    elif is_nocturnal and kind in ("pass", "supply", "outpost"):
        lx = min(W - 8, right_x)
        vline(out, lx, y_top - 5, y_top, wd_lo)
        draw_lantern(out, lx, y_top - 7)
    return out


def build_landmark(prefix: str, region_idx: int, kind: str) -> Image.Image:
    pal = PALETTES[prefix]
    ink = pal[11]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    BUILDERS[kind](img, region_idx, pal)
    img = seat_on_diorama_terrace(img, region_idx, kind, pal)
    add_outline(img, ink)
    # 2x strict nearest-neighbor upscale -> 192x192 binary alpha!
    return img.resize((W * 2, H * 2), Image.Resampling.NEAREST)


def main() -> None:
    brief = json.loads(REGION_BRIEF.read_text(encoding="utf-8"))
    regions = brief["regions"]
    SOURCE_DIR.mkdir(parents=True, exist_ok=True)
    generated = 0
    for r in regions:
        prefix = r["prefix"]
        idx = int(r["index"])
        for kind in KINDS:
            filename = f"expedition_{prefix}{kind}.png"
            out_path = SOURCE_DIR / filename
            img = build_landmark(prefix, idx, kind)
            img.save(out_path, optimize=True)
            generated += 1
    print(f"GENERATED {generated} DISTINCT UKIYO-E PIXEL LANDMARK SOURCES -> {SOURCE_DIR}")


if __name__ == "__main__":
    main()
