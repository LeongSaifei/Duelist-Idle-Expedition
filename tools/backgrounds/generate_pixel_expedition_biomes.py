"""Generate 10 distinct ukiyo-e Japanese campaign scroll biomes at TRUE NATIVE 768x384.

Each of the 10 regions has its own unmistakable geographical architecture in BOTH vista & strata:
  0 forest         — Rolling misty pine mountains, waterfall, sakura groves, celadon stream & crimson bridge
  1 highland       — Flat-topped stepped red-ochre mesa plateaus, golden pampas plains & dry boulder gully
  2 ruins          — Craggy temple cliffs, broken stone viaduct arches, sunken lantern-lit canal & moss pillars
  3 marsh          — Ultra-low hazy rain horizon, weeping willows, expansive flooded wetland lagoons & reed beds
  4 fungal_cavern  — Hanging stalactite cave vault ceiling, giant bioluminescent mushrooms & glowing spore pools
  5 crystal_cavern — Faceted crystal cave ceiling arches, soaring cobalt prism spires & sapphire underground lake
  6 frostwood      — Snow-blanketed evergreen cedar slopes & partially frozen creek with drifting ice floes
  7 snow_peaks     — Hokusai Mount Fuji alpine peak, cracked glacial ice river & turquoise mountain hot springs
  8 basalt         — Vertical stepped hexagonal basalt columns, volcanic lava falls & branching magma fissures
  9 ashen_fort     — Tiered samurai stone fortress walls (ishigaki), lit Tenshukaku keep & stone-lined siege moat
"""
import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BIOMES_DIR = ROOT / "archive/sources/backgrounds/authoring/source/expedition/biomes"
VALLEY_SRC = ROOT / "archive/sources/backgrounds/authoring/source/expedition/sunlit_valley.png"

W, H = 768, 384

BAYER4 = (
    (0, 8, 2, 10),
    (12, 4, 14, 6),
    (3, 11, 1, 9),
    (15, 7, 13, 5),
)

BIOMES = {
    "forest": dict(
        far=(156, 178, 160), mid=(106, 142, 118), near=(68, 104, 82), fore=(48, 78, 60), ink=(36, 52, 42),
        fol_hi=(104, 146, 92), fol_lo=(54, 92, 64), blossom=(246, 192, 204),
        cloud=(246, 236, 204), mist=(234, 228, 204),
        paper_hi=(238, 228, 202), paper_mid=(228, 216, 186), paper_lo=(214, 200, 168),
        river=(96, 148, 156), river_hi=(174, 210, 212), bank=(204, 190, 154), contour=(152, 136, 106),
        accent=(198, 62, 44), motif="torii", flora="sakura_pine", waterfall=True,
    ),
    "highland": dict(
        far=(196, 172, 142), mid=(168, 128, 92), near=(132, 92, 62), fore=(96, 66, 46), ink=(64, 42, 30),
        fol_hi=(212, 112, 54), fol_lo=(148, 66, 36), blossom=(238, 168, 82),
        cloud=(248, 234, 194), mist=(238, 220, 186),
        paper_hi=(242, 226, 192), paper_mid=(230, 210, 172), paper_lo=(214, 190, 148),
        river=(184, 158, 122), river_hi=(222, 202, 166), bank=(198, 172, 132), contour=(156, 126, 90),
        accent=(206, 76, 42), motif="pagoda", flora="autumn_maple", waterfall=False,
    ),
    "ruins": dict(
        far=(160, 168, 176), mid=(116, 128, 142), near=(82, 96, 110), fore=(58, 70, 84), ink=(36, 44, 56),
        fol_hi=(176, 96, 72), fol_lo=(112, 60, 52), blossom=(126, 154, 128),
        cloud=(224, 224, 218), mist=(204, 210, 218),
        paper_hi=(232, 226, 214), paper_mid=(216, 212, 198), paper_lo=(198, 194, 180),
        river=(86, 126, 154), river_hi=(162, 198, 218), bank=(184, 180, 168), contour=(132, 130, 122),
        accent=(238, 174, 72), motif="ruin_gate", flora="ruin_maple", waterfall=True,
    ),
    "marsh": dict(
        far=(152, 176, 170), mid=(102, 138, 132), near=(68, 106, 102), fore=(48, 78, 76), ink=(32, 54, 54),
        fol_hi=(98, 142, 116), fol_lo=(54, 92, 78), blossom=(186, 178, 134),
        cloud=(228, 232, 220), mist=(208, 218, 210),
        paper_hi=(220, 224, 206), paper_mid=(204, 210, 190), paper_lo=(186, 194, 174),
        river=(84, 138, 144), river_hi=(164, 204, 204), bank=(172, 178, 152), contour=(122, 130, 114),
        accent=(192, 68, 48), motif="dockhouse", flora="willow_reed", waterfall=False,
    ),
    "fungal_cavern": dict(
        far=(98, 122, 128), mid=(72, 98, 104), near=(50, 74, 80), fore=(36, 54, 60), ink=(24, 36, 42),
        fol_hi=(86, 198, 172), fol_lo=(44, 126, 114), blossom=(168, 246, 216),
        cloud=(156, 198, 186), mist=(132, 168, 164),
        paper_hi=(204, 210, 200), paper_mid=(184, 192, 184), paper_lo=(164, 174, 166),
        river=(62, 158, 152), river_hi=(146, 234, 214), bank=(150, 158, 146), contour=(106, 118, 112),
        accent=(238, 192, 86), motif="lantern", flora="fungi", waterfall=True,
    ),
    "crystal_cavern": dict(
        far=(108, 132, 166), mid=(76, 104, 144), near=(52, 78, 116), fore=(36, 56, 88), ink=(22, 36, 62),
        fol_hi=(116, 196, 244), fol_lo=(62, 122, 184), blossom=(208, 244, 255),
        cloud=(182, 208, 236), mist=(154, 182, 214),
        paper_hi=(212, 220, 228), paper_mid=(192, 202, 214), paper_lo=(172, 184, 200),
        river=(66, 128, 192), river_hi=(168, 222, 252), bank=(158, 172, 190), contour=(108, 122, 142),
        accent=(146, 218, 252), motif="spire", flora="crystal", waterfall=True,
    ),
    "frostwood": dict(
        far=(168, 186, 200), mid=(116, 142, 162), near=(74, 102, 124), fore=(50, 74, 92), ink=(34, 52, 68),
        fol_hi=(104, 144, 156), fol_lo=(60, 94, 112), blossom=(246, 248, 252),
        cloud=(242, 242, 236), mist=(226, 234, 238),
        paper_hi=(236, 238, 232), paper_mid=(220, 226, 222), paper_lo=(202, 210, 208),
        river=(98, 148, 182), river_hi=(212, 234, 246), bank=(204, 212, 212), contour=(134, 144, 148),
        accent=(196, 62, 48), motif="torii", flora="frost_pine", waterfall=False,
    ),
    "snow_peaks": dict(
        far=(178, 192, 212), mid=(122, 144, 174), near=(78, 104, 136), fore=(52, 74, 102), ink=(34, 50, 74),
        fol_hi=(132, 166, 186), fol_lo=(82, 112, 136), blossom=(250, 250, 248),
        cloud=(248, 236, 224), mist=(234, 230, 232),
        paper_hi=(242, 238, 230), paper_mid=(226, 224, 218), paper_lo=(208, 208, 204),
        river=(152, 194, 218), river_hi=(236, 246, 252), bank=(216, 218, 214), contour=(138, 142, 150),
        accent=(202, 62, 48), motif="shrine", flora="frost_pine", waterfall=False,
    ),
    "basalt": dict(
        far=(148, 128, 122), mid=(106, 88, 84), near=(74, 60, 58), fore=(52, 40, 40), ink=(32, 24, 24),
        fol_hi=(176, 98, 62), fol_lo=(114, 60, 44), blossom=(246, 158, 72),
        cloud=(238, 204, 172), mist=(216, 176, 152),
        paper_hi=(222, 206, 188), paper_mid=(204, 186, 166), paper_lo=(182, 164, 146),
        river=(218, 92, 34), river_hi=(255, 196, 84), bank=(146, 124, 112), contour=(126, 106, 94),
        accent=(238, 96, 38), motif="crag", flora="dead_pine", waterfall=False,
    ),
    "ashen_fort": dict(
        far=(142, 126, 128), mid=(100, 84, 88), near=(68, 56, 62), fore=(48, 38, 44), ink=(28, 22, 28),
        fol_hi=(184, 78, 58), fol_lo=(118, 48, 40), blossom=(244, 144, 78),
        cloud=(234, 200, 178), mist=(208, 178, 168),
        paper_hi=(220, 204, 190), paper_mid=(202, 186, 170), paper_lo=(180, 164, 150),
        river=(148, 70, 56), river_hi=(238, 146, 84), bank=(150, 134, 124), contour=(124, 106, 98),
        accent=(218, 54, 40), motif="castle", flora="dead_pine", waterfall=False,
    ),
}


def lerp_c(a, b, t):
    t = max(0.0, min(1.0, t))
    return (
        round(a[0] + (b[0] - a[0]) * t),
        round(a[1] + (b[1] - a[1]) * t),
        round(a[2] + (b[2] - a[2]) * t),
    )


def hash2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def bayer(x: int, y: int) -> float:
    return (BAYER4[y & 3][x & 3] + 0.5) / 16.0


def px(p, x: int, y: int, col):
    if 0 <= x < W and 0 <= y < H:
        p[x, y] = (*col, 255) if len(col) == 3 else col


def blend_px(p, x: int, y: int, col, alpha: float):
    if 0 <= x < W and 0 <= y < H and alpha > 0.0:
        old = p[x, y]
        if old[3] == 0:
            p[x, y] = (col[0], col[1], col[2], round(255 * min(1.0, alpha)))
        else:
            a = min(1.0, alpha)
            p[x, y] = (
                round(old[0] * (1.0 - a) + col[0] * a),
                round(old[1] * (1.0 - a) + col[1] * a),
                round(old[2] * (1.0 - a) + col[2] * a),
                max(old[3], round(255 * a)),
            )


def draw_fine_pine(p, bx: int, by: int, scale: float, col_hi, col_lo, trunk_col, seed: int, snow_col=None):
    h = max(14, round(26 * scale))
    lean = 1 if (seed % 2 == 0) else -1
    for i in range(h):
        t = i / max(1, h)
        tx = bx + round(math.sin(t * 2.1) * 3.5 * lean)
        ty = by - i
        px(p, tx, ty, trunk_col)
        if i < h * 0.65:
            px(p, tx + lean, ty, trunk_col)
    pads = [
        (bx + lean * round(6 * scale), by - round(h * 0.44), max(6, round(10 * scale)), max(3, round(3.8 * scale))),
        (bx - lean * round(5 * scale), by - round(h * 0.64), max(7, round(11 * scale)), max(3, round(4.2 * scale))),
        (bx + lean * round(3 * scale), by - round(h * 0.84), max(6, round(9.5 * scale)), max(3, round(3.8 * scale))),
        (bx - lean * round(1 * scale), by - round(h * 1.02), max(5, round(7.0 * scale)), max(2, round(3.2 * scale))),
    ]
    for cx, cy, _, _ in pads[:3]:
        mid_x = (bx + cx) // 2
        px(p, mid_x, cy + 2, trunk_col)
        px(p, (mid_x + cx) // 2, cy + 1, trunk_col)
    for idx_pad, (cx, cy, rx, ry) in enumerate(pads):
        for dy in range(-ry, ry + 1):
            norm_y = dy / max(1.0, ry + 0.4)
            span = round(rx * math.sqrt(max(0.0, 1.0 - norm_y * norm_y)))
            for dx in range(-span, span + 1):
                edge_dist = span - abs(dx)
                if edge_dist == 0 and hash2(cx + dx, cy + dy, seed + idx_pad * 7) > 0.58:
                    continue
                if dy == -ry and (abs(dx) > span - 2):
                    continue
                if snow_col is not None and dy <= -ry + 1 and edge_dist >= 1:
                    c = snow_col if dy == -ry else lerp_c(snow_col, col_hi, 0.35)
                elif dy < 0 and (dx * lean <= 2 or dy == -ry):
                    c = col_hi
                elif dy == ry:
                    c = lerp_c(col_lo, trunk_col, 0.38)
                else:
                    c = col_hi if bayer(cx + dx, cy + dy) < 0.30 and dy <= 0 else col_lo
                px(p, cx + dx, cy + dy, c)


def draw_blossom_tree(p, bx: int, by: int, scale: float, petal_hi, petal_mid, petal_lo, trunk_col, seed: int):
    h = max(14, round(24 * scale))
    lean = 1 if (seed % 2 == 0) else -1
    for i in range(h):
        t = i / max(1, h)
        tx = bx + round(math.sin(t * 1.8) * 3.0 * lean)
        px(p, tx, by - i, trunk_col)
        if i < h * 0.5:
            px(p, tx + lean, by - i, trunk_col)
    puffs = [
        (bx - round(7 * scale), by - round(h * 0.78), max(5, round(8 * scale)), max(4, round(5.5 * scale))),
        (bx + round(6 * scale), by - round(h * 0.82), max(5, round(8.5 * scale)), max(4, round(5.5 * scale))),
        (bx, by - round(h * 1.02), max(6, round(9.5 * scale)), max(4, round(6.0 * scale))),
    ]
    for idx_p, (cx, cy, rx, ry) in enumerate(puffs):
        for dy in range(-ry, ry + 1):
            span = round(rx * math.sqrt(max(0.0, 1.0 - (dy / max(1.0, ry + 0.5)) ** 2)))
            for dx in range(-span, span + 1):
                if abs(dx) == span and hash2(cx + dx, cy + dy, seed + idx_p * 11) > 0.52:
                    continue
                if dy < -ry * 0.25 and dx <= span * 0.3:
                    c = petal_hi
                elif dy > ry * 0.35:
                    c = petal_lo
                else:
                    c = petal_hi if bayer(cx + dx, cy + dy) < 0.28 else petal_mid
                px(p, cx + dx, cy + dy, c)


def draw_willow(p, bx: int, by: int, scale: float, fol_hi, fol_lo, trunk_col, seed: int):
    h = max(15, round(26 * scale))
    lean = 1 if (seed % 2 == 0) else -1
    for i in range(h):
        tx = bx + round(math.sin(i / max(1, h) * 1.6) * 4.5 * lean)
        px(p, tx, by - i, trunk_col)
        if i < h // 2:
            px(p, tx + lean, by - i, trunk_col)
    top_x = bx + round(4.5 * lean)
    top_y = by - h
    for dx in range(-14, 15, 2):
        drop = max(7, round((19 - abs(dx) * 0.75) * scale))
        for d in range(drop):
            fx = top_x + dx + round(math.sin(d * 0.25 + dx) * 0.9)
            fy = top_y + abs(dx) // 4 + d
            c = fol_hi if d < drop // 2 else fol_lo
            px(p, fx, fy, c)


def draw_reed_clump(p, bx: int, by: int, scale: float, stalk_col, plume_col, seed: int):
    """Marsh reeds & cattails (芦苇与蒲棒) or golden highland pampas grass (芒草)."""
    blades = 7
    for i in range(blades):
        ox = round((i - 3) * 2.6 * scale)
        h = max(6, round((11 + (i * 5 + seed * 3) % 9) * scale))
        lean = round((i - 3) * 0.65)
        for dy in range(h):
            t = dy / max(1, h)
            x = bx + ox + round(lean * t * t * 1.6)
            px(p, x, by - dy, stalk_col)
        tip_x = bx + ox + round(lean * 1.6)
        tip_y = by - h
        px(p, tip_x, tip_y, plume_col)
        px(p, tip_x, tip_y - 1, plume_col)
        if i % 2 == 0:
            px(p, tip_x + (1 if lean >= 0 else -1), tip_y - 1, plume_col)


def draw_dead_pine(p, bx: int, by: int, scale: float, trunk_col, ember_col, seed: int):
    """Scorched gnarled dead pine silhouette for volcanic basalt & ashen fort."""
    h = max(12, round(22 * scale))
    lean = 1 if (seed % 2 == 0) else -1
    for i in range(h):
        tx = bx + round(math.sin(i * 0.25) * 2.4 * lean)
        px(p, tx, by - i, trunk_col)
        if i < h // 2:
            px(p, tx + lean, by - i, trunk_col)
    for b_y, b_dir, b_len in [(int(h * 0.52), lean, round(8 * scale)), (int(h * 0.78), -lean, round(7 * scale)), (h - 2, lean, round(5 * scale))]:
        for k in range(1, max(3, b_len)):
            px(p, bx + b_dir * k, by - b_y - k // 2, trunk_col)
        if seed % 3 == 0:
            px(p, bx + b_dir * max(3, b_len), by - b_y - max(3, b_len) // 2, ember_col)


def draw_crystal_or_fungi(p, bx: int, by: int, scale: float, hi, lo, glow, ink, kind: str):
    if kind == "crystal":
        for dx, ch, cw in [(-9, 18, 3), (0, 28, 5), (9, 15, 3)]:
            hs, ws = max(8, round(ch * scale)), max(2, round(cw * scale))
            cx = bx + round(dx * scale)
            for dy in range(hs):
                t = dy / max(1, hs)
                span = ws if t < 0.68 else max(0, round(ws * (1.0 - (t - 0.68) / 0.32)))
                for xx in range(-span, span + 1):
                    c = glow if (xx <= -span + 1 or t > 0.76) else (hi if xx <= 0 else lo)
                    px(p, cx + xx, by - dy, c)
                if span >= 1:
                    px(p, cx - span - 1, by - dy, ink)
                    px(p, cx + span + 1, by - dy, ink)
    else:
        # Colossal tiered bioluminescent mushroom canopies (荧光灵菇)
        st_h = max(8, round(15 * scale))
        for dy in range(st_h):
            px(p, bx - 1, by - dy, (214, 212, 198))
            px(p, bx, by - dy, (236, 234, 218))
            px(p, bx + 1, by - dy, (172, 174, 162))
        cap_rx, cap_ry = max(8, round(13 * scale)), max(4, round(6 * scale))
        cy = by - st_h
        for dy in range(-cap_ry, 3):
            span = round(cap_rx * math.sqrt(max(0.0, 1.0 - (dy / max(1.0, cap_ry + 1.5)) ** 2)))
            for dx in range(-span, span + 1):
                if dy >= 1:
                    c = glow  # Luminous underside gills!
                elif dy < -cap_ry // 2:
                    c = hi
                else:
                    c = lo
                px(p, bx + dx, cy + dy, c)
        for sx in (-cap_rx // 2, 0, cap_rx // 2):
            px(p, bx + sx, cy - cap_ry // 2, glow)
            px(p, bx + sx + 1, cy - cap_ry // 2, glow)


def draw_suyari_cloud(p, x0: int, x1: int, cy: int, half_h: int, body, rim, seed: int):
    for x in range(max(0, x0), min(W, x1)):
        t = (x - x0) / max(1, x1 - x0)
        envelope = math.sin(t * math.pi)
        if envelope <= 0.04:
            continue
        lobe = 0.64 + 0.36 * math.sin(t * math.pi * 3.0 + seed * 0.7) ** 2
        hh = max(1, round(half_h * envelope * lobe))
        for dy in range(-hh, hh + 1):
            yy = cy + dy
            v = abs(dy) / max(1.0, hh + 0.6)
            alpha = (1.0 - v * v) * min(1.0, envelope * 1.45) * 0.76
            if dy == -hh and hh >= 2 and envelope > 0.25:
                blend_px(p, x, yy, rim, alpha * 0.85)
            else:
                blend_px(p, x, yy, lerp_c(body, rim, max(0.0, -dy / max(1, hh)) * 0.42), alpha)


def draw_cavern_stalactite_ceiling(p, cfg: dict, seed: int, is_crystal: bool):
    """Hanging subterranean stalactite cave vault framing the upper viewport (y = 70..168 in 384px vista,
    which maps cleanly to screen y = 0..175px with open skylight rifts in the center!)."""
    rock_hi = cfg["mid"]
    rock_mid = cfg["near"]
    rock_lo = cfg["fore"]
    ink_c = cfg["ink"]
    glow_c = cfg["blossom"]
    accent_c = cfg["fol_hi"]

    for x in range(W):
        u = (x / W) * math.tau
        # Keep dramatic arch framing on sides + 2 natural cavern skylight openings where light shafts pour in!
        rift1 = math.exp(-((x - W * 0.34) / 72.0) ** 2)
        rift2 = math.exp(-((x - W * 0.70) / 64.0) ** 2)
        rift = max(rift1, rift2)
        base_drop = 148.0 - rift * 56.0
        # Multi-frequency hanging stalactite icicles/rock fangs
        fang = (
            abs(math.sin(u * 6.0 + seed)) * 22.0
            + abs(math.cos(u * 13.0 - seed * 1.3)) * 14.0
            + abs(math.sin(u * 29.0 + seed * 2.1)) * 8.0
        )
        bottom_y = round(base_drop + fang * (1.0 - rift * 0.55))
        bottom_y = max(84, min(186, bottom_y))
        for y in range(0, bottom_y + 1):
            t = y / max(1, bottom_y)
            if is_crystal:
                # Smooth diagonal crystalline rock strata + shimmering lower crystal edge (zero grid checkerboard!)
                band = 0.5 + 0.5 * math.sin(x * 0.032 + y * 0.045 + seed)
                c = lerp_c(ink_c, rock_lo, min(1.0, t * 1.15))
                if t > 0.45:
                    c = lerp_c(c, rock_mid if band < 0.65 else rock_hi, (t - 0.45) / 0.55 * 0.72)
                if y >= bottom_y - 4 and (band > 0.52):
                    c = lerp_c(accent_c, glow_c, (y - (bottom_y - 4)) / 4.0)
            else:
                c = ink_c if t < 0.40 else (rock_lo if t < 0.78 else rock_mid)
                if y >= bottom_y - 2 and hash2(x, y, seed + 88) > 0.76:
                    c = lerp_c(accent_c, glow_c, 0.5)
            p[x, y] = (*c, 255)
        px(p, x, bottom_y, ink_c)
        # Hanging root threads or sparkling crystal tips
        if not is_crystal and x % 19 == 3 and rift < 0.45:
            root_len = 8 + (x * 7) % 14
            for d in range(1, root_len):
                blend_px(p, x + round(math.sin(d * 0.4)), bottom_y + d, rock_hi, 0.75 * (1.0 - d / root_len))
        elif is_crystal and x % 23 == 5 and rift < 0.45:
            tip_len = 6 + (x * 5) % 10
            for d in range(1, tip_len):
                px(p, x, bottom_y + d, glow_c if d > tip_len - 3 else accent_c)


def draw_motif(p, motif: str, cx: int, ground_y: int, ink, accent, cloud_col):
    if motif in ("torii", "shrine"):
        for dx in (-18, -17, 17, 18):
            for dy in range(-5, 36):
                px(p, cx + dx, ground_y - dy, accent if abs(dx) == 17 else lerp_c(accent, ink, 0.35))
        for dx in range(-28, 29):
            curve = (dx * dx) // 210
            px(p, cx + dx, ground_y - 36 - curve, ink)
            px(p, cx + dx, ground_y - 35 - curve, accent)
            px(p, cx + dx, ground_y - 34 - curve, accent)
        for dx in range(-22, 23):
            px(p, cx + dx, ground_y - 27, accent)
            px(p, cx + dx, ground_y - 26, lerp_c(accent, ink, 0.25))
        for dy in range(28, 35):
            for dx in (-2, -1, 0, 1, 2):
                px(p, cx + dx, ground_y - dy, ink if abs(dx) == 2 else cloud_col)
    elif motif == "pagoda":
        for tier in range(5):
            ty = ground_y - 2 - tier * 10
            hw = 17 - tier * 2
            for dy in range(0, 6):
                for dx in range(-(hw - 4), hw - 3):
                    px(p, cx + dx, ty - dy, cloud_col if dy in (2, 3) else accent)
            for dx in range(-hw, hw + 1):
                up = 1 if abs(dx) >= hw - 2 else 0
                px(p, cx + dx, ty - 6 - up, ink)
                px(p, cx + dx, ty - 7 - up, lerp_c(ink, cloud_col, 0.28))
        for dy in range(52, 64):
            px(p, cx, ground_y - dy, ink)
    elif motif == "castle":
        # Grand silhouetted Japanese Tenshukaku keep with warm glowing golden castle windows!
        for dy in range(-10, 14):
            hw = 30 - max(0, dy) // 3
            for dx in range(-hw, hw + 1):
                c = ink if (dy % 4 == 0 or abs(dx) == hw) else lerp_c(ink, (118, 102, 96), 0.38)
                px(p, cx + dx, ground_y - dy, c)
        for tier, (ty, hw, h_wall) in enumerate([(14, 24, 11), (26, 18, 10), (37, 12, 9)]):
            for dy in range(h_wall):
                for dx in range(-(hw - 4), hw - 3):
                    is_win = (dy in (3, 4, 5) and abs(dx) in (0, 1, 6, 7) and abs(dx) < hw - 5)
                    c = (252, 206, 104) if is_win else (cloud_col if dy > 2 else accent)
                    px(p, cx + dx, ground_y - ty - dy, c)
            for dx in range(-hw - 3, hw + 4):
                up = 2 if abs(dx) >= hw else (1 if abs(dx) >= hw - 3 else 0)
                px(p, cx + dx, ground_y - ty - h_wall - up, ink)
                px(p, cx + dx, ground_y - ty - h_wall - up - 1, lerp_c(ink, (94, 78, 82), 0.32))
        # Golden shachihoko finials on top roof
        for sx in (-8, 8):
            px(p, cx + sx, ground_y - 49, (246, 202, 104))
            px(p, cx + sx, ground_y - 50, (255, 232, 156))
    elif motif == "ruin_gate":
        # Dramatic broken temple aqueduct / viaduct arches + glowing hanging lantern
        for arch_i in (-1, 0, 1):
            ax = cx + arch_i * 28
            h_p = 32 if arch_i != 1 else 22
            for dy in range(-6, h_p):
                for dx in range(-4, 5):
                    px(p, ax + dx, ground_y - dy, lerp_c(ink, cloud_col, 0.25 if dx < 0 else 0.10))
            if arch_i < 1:
                for dx in range(4, 25):
                    arch = round(math.sin((dx - 4) / 20.0 * math.pi) * 8)
                    for dy in range(18 + arch, 29):
                        px(p, ax + dx, ground_y - dy, lerp_c(ink, cloud_col, 0.18))
        # Warm glowing sanctuary lantern inside left arch
        px(p, cx - 14, ground_y - 16, (255, 224, 118))
        px(p, cx - 13, ground_y - 16, (255, 244, 186))
        px(p, cx - 14, ground_y - 15, (246, 178, 72))
    elif motif == "dockhouse":
        # Stilt marsh watch-boathouse with warm glowing window
        for sx in (-12, -5, 5, 12):
            for dy in range(-4, 10):
                px(p, cx + sx, ground_y - dy, ink)
        for dy in range(10, 22):
            for dx in range(-14, 15):
                is_win = (abs(dx) <= 3 and 13 <= dy <= 17)
                px(p, cx + dx, ground_y - dy, (252, 214, 114) if is_win else lerp_c(ink, cloud_col, 0.24))
        for dx in range(-20, 21):
            slope = (20 - abs(dx)) // 2
            for dy in range(22, 22 + slope + 2):
                px(p, cx + dx, ground_y - dy, ink if dy > 22 + slope else lerp_c(ink, cloud_col, 0.35))
    elif motif in ("lantern", "spire"):
        draw_crystal_or_fungi(p, cx, ground_y + 2, 1.45, cloud_col, ink, accent, ink, "crystal" if motif == "spire" else "fungi")
    elif motif == "crag":
        # Volcanic beacon bastion with blazing molten brazier
        for dy in range(-6, 22):
            hw = 11 - max(0, dy) // 5
            for dx in range(-hw, hw + 1):
                c = ink if abs(dx) == hw or dy % 4 == 0 else lerp_c(ink, cloud_col, 0.22)
                px(p, cx + dx, ground_y - dy, c)
        for dy in range(22, 29):
            span = max(1, 5 - (dy - 22))
            for dx in range(-span, span + 1):
                px(p, cx + dx, ground_y - dy, (255, 228, 124) if abs(dx) <= 1 else accent)


def render_vista(name: str, cfg: dict, seed: int) -> Image.Image:
    """Native 768x384 bespoke per-biome ukiyo-e landscape panorama."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = img.load()

    far_c = cfg["far"]
    mid_c = cfg["mid"]
    near_c = cfg["near"]
    fore_c = cfg["fore"]
    ink_c = cfg["ink"]
    fol_hi = cfg["fol_hi"]
    fol_lo = cfg["fol_lo"]
    blossom = cfg["blossom"]
    cloud_c = cfg["cloud"]
    mist_c = cfg["mist"]
    cloud_rim = lerp_c(cloud_c, (255, 252, 238), 0.62)
    snow_c = (246, 248, 250)

    is_alpine = name in ("snow_peaks", "frostwood")
    is_cavern = name in ("fungal_cavern", "crystal_cavern")
    is_marsh = (name == "marsh")
    is_mesa = (name == "highland")
    is_basalt = (name == "basalt")
    is_fort = (name == "ashen_fort")

    def profile_y(x: int, layer: int) -> int:
        u = (x / W) * math.tau
        if is_marsh:
            # Ultra-low hazy wetland ridges so the misty rain sky dominates!
            bases = (232.0, 274.0, 326.0)
            amps = (22.0, 18.0, 14.0)
            v = math.sin(u * (2.0 + layer) + seed * 1.1 + layer) * 0.6 + math.cos(u * 5.0 - layer) * 0.4
            return round(bases[layer] - amps[layer] * v)
        if is_mesa:
            # Weathered flat-topped red-ochre sandstone mesa plateaus with organic eroded tops!
            bases = (176.0, 236.0, 304.0)
            amps = (54.0, 42.0, 28.0)
            raw = math.sin(u * (2.0 + layer * 0.5) + seed * 0.8 + layer * 1.4) + 0.30 * math.cos(u * 5.0 + layer)
            # Smooth-stepped terrace shoulder + delicate wind-eroded sandstone top undulation
            t_flat = math.tanh(raw * 2.4) * 0.78
            erode = math.sin(u * 11.0 + layer * 2.0) * 0.055 + math.cos(u * 19.0 + seed) * 0.025
            return round(bases[layer] - amps[layer] * (t_flat + erode))
        if is_basalt:
            # Stepped vertical hexagonal basalt column cliffs!
            col_x = (x // 16) * 16 + 8
            cu = (col_x / W) * math.tau
            bases = (152.0, 218.0, 294.0)
            amps = (62.0, 48.0, 34.0)
            v = abs(math.sin(cu * (2.0 + layer) + seed)) * 0.65 + math.cos(cu * 5.0 + layer) * 0.35
            step_jitter = ((col_x * 13 + layer * 7) % 11) - 5
            return round(bases[layer] - amps[layer] * (v - 0.25) + step_jitter)
        if name == "snow_peaks" and layer == 0:
            # Iconic Mount Fuji silhouette + sharp alpine shoulders
            dx = abs(((x + 90) % W) - W * 0.52) / (W * 0.25)
            fuji = math.exp(-dx * dx * 2.5) * 128.0
            shoulder = math.sin(u * 2.0 + 0.6) * 24.0 + math.cos(u * 5.0) * 8.0
            return round(184.0 - fuji - shoulder)
        if name in ("snow_peaks", "crystal_cavern"):
            bases = (156.0, 224.0, 298.0)
            amps = (64.0, 50.0, 34.0)
            v = abs(math.sin(u * (2.0 + layer) + seed * 0.9)) * 0.58 + math.sin(u * (3.0 + layer) + 1.1) * 0.28 + abs(math.cos(u * 7.0)) * 0.14
            return round(bases[layer] - amps[layer] * (v - 0.28))
        # Classic ukiyo-e organic peaks (forest, ruins, fungal, frostwood, ashen_fort)
        bases = (154.0, 226.0, 300.0)
        amps = (60.0, 46.0, 32.0)
        v = math.sin(u * (2.0 + layer) + seed * 0.9 + layer * 1.1) * 0.52 + math.sin(u * (3.0 + layer * 2) + seed * 1.5) * 0.28 + math.cos(u * 7.0 - layer) * 0.14
        return round(bases[layer] - amps[layer] * v)

    # 1. Far range
    far_y = [max(26, min(H - 90, profile_y(x, 0))) for x in range(W)]
    for x in range(W):
        slope = (far_y[(x + 6) % W] - far_y[(x - 6) % W]) / 12.0
        top = far_y[x]
        shade_t = max(0.0, min(0.20, slope * 0.15))
        light_t = max(0.0, min(0.14, -slope * 0.11))
        for yy in range(top, H):
            t = (yy - top) / max(1, H - top)
            c = lerp_c(far_c, mist_c, min(1.0, (t ** 0.82) * 0.58))
            if shade_t > 0.01:
                c = lerp_c(c, ink_c, shade_t * (1.0 - t * 0.6))
            elif light_t > 0.01:
                c = lerp_c(c, cloud_rim, light_t * (1.0 - t * 0.65))
            if is_mesa and ((yy - top) % 14 in (0, 1)):
                c = lerp_c(c, ink_c, 0.12)  # Horizontal sandstone strata bands!
            if is_basalt and (x % 16 == 0):
                c = lerp_c(c, ink_c, 0.24)  # Hexagonal basalt column joint lines!
            if is_alpine:
                snow_depth = 26 + round(math.sin(x * 0.055) * 7 + math.cos(x * 0.13) * 3)
                if yy < top + snow_depth:
                    st = (yy - top) / max(1.0, snow_depth)
                    c = lerp_c(snow_c, c, st ** 1.4)
            p[x, yy] = (*c, 255)
        px(p, x, top, lerp_c(far_c, ink_c, 0.34))

    # 2. First suyari cloud / cavern mist band
    if not is_cavern:
        draw_suyari_cloud(p, 36, 294, (226 if is_marsh else 164) + (seed % 3) * 8, 9, cloud_c, cloud_rim, seed + 1)
        draw_suyari_cloud(p, 424, 712, (216 if is_marsh else 148) + ((seed + 1) % 3) * 8, 10, cloud_c, cloud_rim, seed + 5)

    # 3. Mid range
    mid_y = [max(96, min(H - 50, profile_y(x, 1))) for x in range(W)]
    wf_x = max(range(120, W - 120), key=lambda ix: mid_y[ix]) if cfg.get("waterfall") else -1

    for x in range(W):
        slope = (mid_y[(x + 5) % W] - mid_y[(x - 5) % W]) / 10.0
        top = mid_y[x]
        shade_t = max(0.0, min(0.26, slope * 0.18))
        light_t = max(0.0, min(0.14, -slope * 0.11))
        for yy in range(top, H):
            t = (yy - top) / max(1, H - top)
            c = lerp_c(mid_c, mist_c, min(1.0, (t ** 0.9) * 0.42))
            if shade_t > 0.01:
                c = lerp_c(c, ink_c, shade_t * (1.0 - t * 0.55))
            elif light_t > 0.01:
                c = lerp_c(c, cloud_c, light_t * (1.0 - t * 0.60))
            if is_mesa and ((yy - top) % 11 in (0, 1)):
                c = lerp_c(c, ink_c, 0.15)
            if is_basalt and ((x + 6) % 14 == 0):
                c = lerp_c(c, ink_c, 0.30)
            if is_alpine:
                snow_depth = 15 + round(math.sin(x * 0.085 + 1.0) * 4)
                if yy < top + snow_depth:
                    st = (yy - top) / max(1.0, snow_depth)
                    c = lerp_c(snow_c, c, st ** 1.35)
            p[x, yy] = (*c, 255)
        px(p, x, top, lerp_c(mid_c, ink_c, 0.50))
        px(p, x, top + 1, lerp_c(mid_c, ink_c, 0.24))

    # Waterfall or volcanic lava cascade!
    if wf_x > 0 or is_basalt:
        cx_flow = wf_x if wf_x > 0 else max(range(140, W - 140), key=lambda ix: mid_y[ix])
        wf_top = mid_y[cx_flow] + 6
        for yy in range(wf_top, H - 36):
            spread = 3 + (yy - wf_top) // 24
            for dx in range(-spread, spread + 1):
                if abs(dx) == spread and hash2(cx_flow + dx, yy, seed) > 0.5:
                    continue
                is_hi = abs(dx) <= 1 or (yy + dx * 3) % 7 < 2
                blend_px(p, cx_flow + dx, yy, cfg["river_hi"] if is_hi else cfg["river"], 0.92 if is_hi else 0.78)

    # Terraced samurai castle curtain walls (石垣) climbing the mid-ridge in ashen_fort!
    if is_fort:
        for wx in range(60, W - 60):
            wy = mid_y[wx] + 10
            if (wx // 120) % 2 == 0:
                wall_h = 16
                for dy in range(wall_h):
                    c = ink_c if (dy == 0 or dy % 5 == 0 or (wx + (dy // 5) * 6) % 11 == 0) else lerp_c(mid_c, (152, 138, 132), 0.35)
                    px(p, wx, wy + dy, c)
                # White/smoked plaster parapet & arrow-slits on top
                if wx % 14 < 10:
                    for dy in range(1, 6):
                        px(p, wx, wy - dy, (206, 192, 178) if dy < 5 else ink_c)
                    if wx % 14 in (4, 5):
                        px(p, wx, wy - 3, (252, 196, 98))  # Glowing distant watch-slit!

    # Grounded chapter landmark squarely on highest scenic mid-hill crown
    crown_candidates = [ix for ix in range(130, W - 130) if wf_x < 0 or abs(ix - wf_x) > 72]
    motif_x = min(crown_candidates, key=lambda ix: mid_y[ix])
    draw_motif(p, cfg["motif"], motif_x, mid_y[motif_x] + 5, ink_c, cfg["accent"], cloud_c)

    # Mid-ridge flora
    flora = cfg["flora"]
    for g in range(7):
        gx = (48 + g * 106 + (seed * 31) % 44) % (W - 48) + 24
        if abs(gx - motif_x) < 42 or (wf_x > 0 and abs(gx - wf_x) < 28):
            continue
        for sub in range(2 + (g + seed) % 2):
            tx = max(18, min(W - 18, gx + (sub - 1) * 16 + ((seed + sub * 5) % 6)))
            ty = mid_y[tx] + 3
            sc = 0.68 + (sub % 2) * 0.24
            if flora == "sakura_pine" and sub == 1 and g % 2 == 0:
                draw_blossom_tree(p, tx, ty, sc * 0.9, (252, 224, 230), blossom, (214, 148, 162), ink_c, seed * 10 + g * 3 + sub)
            elif flora in ("autumn_maple", "ruin_maple") and (sub == 0 or g % 2 == 1):
                draw_blossom_tree(p, tx, ty, sc * 0.88, blossom, fol_hi, fol_lo, ink_c, seed * 10 + g * 3 + sub)
            elif flora == "willow_reed":
                draw_willow(p, tx, ty, sc * 0.88, fol_hi, fol_lo, ink_c, seed * 10 + g * 3 + sub)
            elif flora in ("fungi", "crystal"):
                draw_crystal_or_fungi(p, tx, ty, sc * 0.95, fol_hi, fol_lo, blossom, ink_c, "crystal" if flora == "crystal" else "fungi")
            elif flora == "frost_pine":
                draw_fine_pine(p, tx, ty, sc, fol_hi, fol_lo, ink_c, seed * 10 + g * 3 + sub, snow_col=snow_c)
            elif flora == "dead_pine":
                draw_dead_pine(p, tx, ty, sc * 0.85, ink_c, cfg["accent"], seed * 10 + g * 3 + sub)
            else:
                draw_fine_pine(p, tx, ty, sc, fol_hi, fol_lo, ink_c, seed * 10 + g * 3 + sub)

    # 4. Low mist band
    draw_suyari_cloud(p, 118, 422, (292 if is_marsh else 258) + (seed % 2) * 10, 7, cloud_c, cloud_rim, seed + 9)
    draw_suyari_cloud(p, 498, 748, (282 if is_marsh else 248) + ((seed + 1) % 2) * 8, 7, cloud_c, cloud_rim, seed + 13)

    # 5. Near foreground ridge
    near_y = [max(196, min(H - 24, profile_y(x, 2))) for x in range(W)]
    for x in range(W):
        slope = (near_y[(x + 4) % W] - near_y[(x - 4) % W]) / 8.0
        top = near_y[x]
        shade_t = max(0.0, min(0.24, slope * 0.16))
        for yy in range(top, H):
            t = (yy - top) / max(1, H - top)
            c = lerp_c(near_c, fore_c, min(1.0, t * 0.85))
            if shade_t > 0.01:
                c = lerp_c(c, ink_c, shade_t * (1.0 - t * 0.5))
            if is_basalt and ((x + 3) % 12 == 0):
                c = lerp_c(c, ink_c, 0.32)
            if is_alpine and yy < top + 7:
                c = lerp_c(snow_c, near_c, (yy - top) / 8.0 * 0.35)
            p[x, yy] = (*c, 255)
        px(p, x, top, ink_c)
        px(p, x, top + 1, lerp_c(near_c, ink_c, 0.45))

    for g in range(7 if is_marsh else 6):
        gx = (64 + g * 112 + (seed * 37) % 36) % (W - 44) + 22
        sc = 0.90 + (g % 2) * 0.18
        if flora == "sakura_pine" and g % 3 == 1:
            draw_blossom_tree(p, gx, near_y[gx] + 4, sc, (252, 224, 230), blossom, (214, 148, 162), ink_c, seed * 20 + g)
        elif flora in ("autumn_maple", "ruin_maple") and g % 2 == 0:
            draw_blossom_tree(p, gx, near_y[gx] + 4, sc, blossom, fol_hi, fol_lo, ink_c, seed * 20 + g)
        elif flora == "willow_reed":
            draw_willow(p, gx, near_y[gx] + 4, sc, fol_hi, fol_lo, ink_c, seed * 20 + g)
            draw_reed_clump(p, min(W - 14, gx + 18), near_y[min(W - 14, gx + 18)] + 2, sc * 0.95, fol_lo, blossom, seed + g)
        elif flora in ("fungi", "crystal"):
            draw_crystal_or_fungi(p, gx, near_y[gx] + 4, sc * 1.05, fol_hi, fol_lo, blossom, ink_c, "crystal" if flora == "crystal" else "fungi")
        elif flora == "frost_pine":
            draw_fine_pine(p, gx, near_y[gx] + 4, sc, fol_hi, fol_lo, ink_c, seed * 20 + g, snow_col=snow_c)
        elif flora == "dead_pine":
            draw_dead_pine(p, gx, near_y[gx] + 4, sc, ink_c, cfg["accent"], seed * 20 + g)
        else:
            draw_fine_pine(p, gx, near_y[gx] + 4, sc, fol_hi, fol_lo, ink_c, seed * 20 + g)

    # 6. Hanging stalactite / crystal cavern ceiling vault for subterranean regions (4 & 5)!
    if is_cavern:
        draw_cavern_stalactite_ceiling(p, cfg, seed, is_crystal=(name == "crystal_cavern"))

    return img


def draw_taiko_bridge(p, bx: int, by: int, bank_c, ink_c, accent_c, style: str = "crimson"):
    half_span = 20
    for dx in range(-half_span, half_span + 1):
        arch = round(math.cos(dx / float(half_span) * math.pi * 0.5) * (9.0 if style == "crimson" else 4.0))
        blend_px(p, bx + dx, by + 4 - arch // 3, ink_c, 0.24)
        for dy in range(4):
            c = lerp_c(ink_c, accent_c, 0.18) if dy == 3 else (lerp_c(bank_c, ink_c, 0.38) if (dx % 3 != 0) else ink_c)
            px(p, bx + dx, by - arch + dy - 1, c)
        rail_c = accent_c if style == "crimson" else (lerp_c(ink_c, (170, 152, 128), 0.35) if style == "stone" else ink_c)
        px(p, bx + dx, by - arch - 4, rail_c)
        if abs(dx) in (0, 9, 18):
            for post_y in range(1, 6):
                px(p, bx + dx, by - arch - post_y, rail_c)
            if style == "crimson":
                px(p, bx + dx, by - arch - 6, (238, 206, 128))


def render_strata(name: str, cfg: dict, seed: int) -> Image.Image:
    """Native 768x384 bespoke per-biome cartographic lower scroll (和纸舆图下卷)."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    p = img.load()

    p_hi = cfg["paper_hi"]
    p_mid = cfg["paper_mid"]
    p_lo = cfg["paper_lo"]
    river_c = cfg["river"]
    river_hi = cfg["river_hi"]
    bank_c = cfg["bank"]
    contour_c = cfg["contour"]
    fol_hi = cfg["fol_hi"]
    fol_lo = cfg["fol_lo"]
    blossom = cfg["blossom"]
    ink_c = cfg["ink"]
    accent_c = cfg["accent"]
    flora = cfg["flora"]
    snow_c = (246, 248, 250)

    # 1. Base handmade Echizen-washi / stone / snow / ash scroll surface + top crest lip
    for y in range(H):
        vt = y / max(1, H - 1)
        row_base = lerp_c(p_hi, p_mid, min(1.0, vt * 1.45)) if vt < 0.62 else lerp_c(p_mid, p_lo, (vt - 0.62) / 0.38)
        laid = 0.022 if (y % 4 == 0) else 0.0
        for x in range(W):
            c = lerp_c(row_base, (254, 250, 240), laid) if laid > 0.0 else row_base
            n = hash2(x, y, seed + 51)
            if n > 0.975:
                c = lerp_c(c, (254, 248, 236), 0.30)
            elif n < 0.025:
                c = lerp_c(c, contour_c, 0.16)
            lip = 12 + round(math.sin((x / W) * math.tau * 3.0 + seed) * 3.5 + math.cos((x / W) * math.tau * 7.0) * 1.8)
            if y < lip:
                lt = y / max(1.0, lip)
                lip_col = snow_c if flora == "frost_pine" else (ink_c if name in ("basalt", "ashen_fort") else fol_hi)
                c = lerp_c(lip_col, c, min(1.0, lt ** 0.78))
            p[x, y] = (*c, 255)

    # 2. Topographic elevation contours (adapted: blocky stone/hex cracks in basalt/fort, smooth Edo contours elsewhere)
    for band in range(4):
        base_y = 64 + band * 76
        for x in range(W):
            u = (x / W) * math.tau
            if name in ("basalt", "crystal_cavern"):
                cy = round(base_y + (((x // 28) * 17 + band * 11) % 22) - 11 + math.sin(u * 2.0 + band) * 10.0)
            else:
                cy = round(base_y + math.sin(u * 2.0 + seed * 0.8 + band * 1.35) * 18.0 + math.cos(u * 4.0 - band * 0.9) * 6.5)
            if 22 <= cy < H - 16:
                for d in range(1, 7):
                    blend_px(p, x, cy + d, contour_c, 0.075 * (1.0 - d / 7.0))
                if band % 2 == 0 or (x + band * 9) % 14 < 10:
                    blend_px(p, x, cy, contour_c, 0.44)
                    blend_px(p, x, cy - 1, (254, 248, 236), 0.24)

    # 3. BESPOKE BIOME WATER / GEOLOGY FEATURE (10 genuinely different ground stories!)
    river_y = [180] * W
    river_w = [16] * W

    if name == "marsh":
        # Expansive flooded mirror wetland lagoons & branching shallow water channels + sedge islets!
        for x in range(W):
            u = (x / W) * math.tau
            ry1 = round(142 + math.sin(u * 1.0 + 0.5) * 26.0 + math.cos(u * 3.0) * 10.0)
            ry2 = round(244 + math.cos(u * 1.0 - 0.8) * 28.0 + math.sin(u * 2.0) * 14.0)
            rw1 = 26 + round(math.sin(u * 2.0) * 11.0)
            rw2 = 28 + round(math.cos(u * 3.0 + 1.0) * 12.0)
            river_y[x], river_w[x] = ry1, rw1
            for ry, rw in ((ry1, rw1), (ry2, rw2)):
                for dy in range(-rw - 3, rw + 4):
                    yy = ry + dy
                    if not (24 <= yy < H - 14):
                        continue
                    dist = abs(dy)
                    if dist > rw:
                        blend_px(p, x, yy, bank_c, 0.48 * (1.0 - (dist - rw) / 4.0))
                    elif dist >= rw - 2:
                        blend_px(p, x, yy, river_hi, 0.78)
                    else:
                        rc = river_hi if ((dy + 30) % 6 == 0 and (x + dy * 5) % 19 < 7) else river_c
                        blend_px(p, x, yy, rc, 0.82)
        draw_taiko_bridge(p, 260, river_y[260], bank_c, ink_c, accent_c, style="crimson")
        # Dense marsh reed beds & cattails around lagoon edges!
        for rx in range(28, W - 24, 34):
            ry = river_y[rx] + (river_w[rx] + 2 if (rx // 34) % 2 == 0 else -river_w[rx] - 2)
            if 36 < ry < H - 24:
                draw_reed_clump(p, rx, ry, 0.92, fol_lo, blossom, seed + rx)

    elif name == "highland":
        # Dry ochre boulder canyon gully + golden swaying pampas grass plains (NO blue river!)
        for x in range(W):
            u = (x / W) * math.tau
            ry = round(182 + math.sin(u * 1.0 + 1.2) * 38.0 + math.sin(u * 3.0) * 10.0)
            rw = 14 + round(math.sin(u * 2.0) * 4.0)
            river_y[x], river_w[x] = ry, rw
            for dy in range(-rw - 4, rw + 5):
                yy = ry + dy
                if not (24 <= yy < H - 16):
                    continue
                dist = abs(dy)
                if dist == rw or dist == rw - 1:
                    blend_px(p, x, yy, contour_c, 0.56)
                elif dist < rw - 1:
                    c = lerp_c(river_c, river_hi, 0.35 if (x + dy * 3) % 13 < 4 else 0.0)
                    blend_px(p, x, yy, c, 0.78)
        draw_taiko_bridge(p, 356, river_y[356], bank_c, ink_c, accent_c, style="timber")
        # Lush golden autumn pampas grass tufts across the highland!
        for gx in range(32, W - 28, 42):
            gy = 86 + (gx * 53) % 220
            if abs(gy - river_y[gx]) > 22:
                draw_reed_clump(p, gx, gy, 0.85, contour_c, blossom, seed + gx)

    elif name == "ruins":
        # Straight-edged sunken ancient stone-walled temple canal + glowing stone bank lanterns!
        for x in range(W):
            u = (x / W) * math.tau
            ry = round(186 + math.sin(u * 1.0 + 0.4) * 20.0)
            rw = 17
            river_y[x], river_w[x] = ry, rw
            for dy in range(-rw - 5, rw + 6):
                yy = ry + dy
                if not (26 <= yy < H - 18):
                    continue
                dist = abs(dy)
                if dist > rw:
                    # Cut-stone quay embankment blocks
                    stone_c = ink_c if (x % 14 == 0 or dist == rw + 5) else bank_c
                    blend_px(p, x, yy, stone_c, 0.78)
                else:
                    rc = river_hi if ((dy + 20) % 5 == 0 and (x + dy * 7) % 18 < 7) else river_c
                    blend_px(p, x, yy, rc, 0.88)
        draw_taiko_bridge(p, 384, river_y[384], bank_c, ink_c, accent_c, style="stone")
        # Glowing stone lanterns lined along the ancient moonlit canal!
        for lx in range(68, W - 60, 128):
            ly = river_y[lx] - river_w[lx] - 6
            px(p, lx, ly + 2, ink_c); px(p, lx, ly + 1, ink_c)
            px(p, lx - 1, ly, (252, 206, 98)); px(p, lx, ly, (255, 242, 184)); px(p, lx + 1, ly, (252, 206, 98))
            px(p, lx - 1, ly - 1, ink_c); px(p, lx, ly - 1, ink_c); px(p, lx + 1, ly - 1, ink_c)

    elif name == "basalt":
        # Seamless periodic fractured volcanic magma fissures (zero wrap jump across x=768->0!)
        num_segs = W // 32  # 24 periodic segments
        seg_y = [178 + round(math.sin((s / float(num_segs)) * math.tau * 2.0 + 0.5) * 28.0 + math.cos((s / float(num_segs)) * math.tau * 5.0) * 16.0) for s in range(num_segs)]
        for x in range(W):
            seg = (x // 32) % num_segs
            nxt = (seg + 1) % num_segs
            frac = (x % 32) / 32.0
            ry = round(seg_y[seg] + (seg_y[nxt] - seg_y[seg]) * frac + math.sin((x / W) * math.tau * 12.0) * 2.5)
            rw = 8 + round(math.sin((x / W) * math.tau * 3.0) * 3.0)
            river_y[x], river_w[x] = ry, rw
            for dy in range(-rw - 7, rw + 8):
                yy = ry + dy
                if not (26 <= yy < H - 18):
                    continue
                dist = abs(dy)
                if dist > rw:
                    blend_px(p, x, yy, ink_c if dist < rw + 3 else bank_c, 0.52 * (1.0 - (dist - rw) / 8.0))
                elif dist <= rw // 3:
                    blend_px(p, x, yy, river_hi, 0.96)
                else:
                    blend_px(p, x, yy, river_c, 0.90)
        # Branching secondary magma cracks
        for bx in (150, 410, 620):
            cy = river_y[bx]
            dir_y = -1 if bx == 410 else 1
            for step in range(52):
                cx_b = (bx + step * (1 if bx != 620 else -1)) % W
                cy_b = cy + dir_y * round(step * 0.85 + math.sin(step * 0.35) * 3.5)
                w_b = max(1, 3 - step // 18)
                for dy in range(-w_b, w_b + 1):
                    px(p, cx_b, cy_b + dy, river_hi if dy == 0 else river_c)
        draw_taiko_bridge(p, 290, river_y[290], bank_c, ink_c, accent_c, style="timber")

    elif name == "ashen_fort":
        # Fortified straight stone-walled castle moat & smoldering crimson siege trenches!
        for x in range(W):
            u = (x / W) * math.tau
            ry = round(184 + math.sin(u * 1.0) * 26.0)
            rw = 16
            river_y[x], river_w[x] = ry, rw
            for dy in range(-rw - 7, rw + 8):
                yy = ry + dy
                if not (24 <= yy < H - 16):
                    continue
                dist = abs(dy)
                if dist > rw:
                    stone_c = ink_c if (x % 12 == 0 or dist == rw + 7) else bank_c
                    blend_px(p, x, yy, stone_c, 0.80)
                elif dist <= 4 and (x + dy * 5) % 15 < 5:
                    blend_px(p, x, yy, river_hi, 0.92)
                else:
                    blend_px(p, x, yy, river_c, 0.88)
        draw_taiko_bridge(p, 442, river_y[442], bank_c, ink_c, accent_c, style="crimson")

    elif name == "snow_peaks":
        # Cracked frozen glacial ice river + TWO steaming turquoise mountain hot springs (秘汤温泉)!
        for x in range(W):
            u = (x / W) * math.tau
            ry = round(188 + math.sin(u * 1.0 + 0.9) * 34.0 + math.sin(u * 3.0) * 9.0)
            rw = 16 + round(math.sin(u * 2.0) * 4.0)
            river_y[x], river_w[x] = ry, rw
            for dy in range(-rw - 3, rw + 4):
                yy = ry + dy
                if not (24 <= yy < H - 16):
                    continue
                dist = abs(dy)
                if dist > rw:
                    blend_px(p, x, yy, snow_c, 0.72)
                else:
                    # Angular ice-crack fracture lines!
                    is_crack = ((x + dy * 3) % 23 == 0) or ((x - dy * 4) % 31 == 0)
                    c = (252, 254, 255) if is_crack else lerp_c(river_c, river_hi, 0.55 if dist > rw - 4 else 0.15)
                    blend_px(p, x, yy, c, 0.90)
        # Steaming turquoise-jade stone-ringed alpine hot-spring pools!
        for hx, hy, hrx, hry in [(188, 104, 26, 12), (558, 282, 28, 13)]:
            for dy in range(-hry - 3, hry + 4):
                for dx in range(-hrx - 3, hrx + 4):
                    d = (dx / float(hrx)) ** 2 + (dy / float(hry)) ** 2
                    if 0.92 <= d <= 1.38:
                        px(p, hx + dx, hy + dy, snow_c if dy < 0 else contour_c)
                    elif d < 0.92:
                        px(p, hx + dx, hy + dy, (132, 208, 204) if d < 0.55 else (86, 166, 174))
        draw_taiko_bridge(p, 376, river_y[376], bank_c, ink_c, accent_c, style="crimson")

    elif name in ("fungal_cavern", "crystal_cavern"):
        # Subterranean glowing emerald/sapphire underground lake & radiating luminous veins!
        for x in range(W):
            u = (x / W) * math.tau
            ry = round(184 + math.sin(u * 1.0 + seed) * 32.0 + math.cos(u * 2.0) * 14.0)
            rw = 20 + round(math.sin(u * 3.0) * 8.0)
            river_y[x], river_w[x] = ry, rw
            for dy in range(-rw - 4, rw + 5):
                yy = ry + dy
                if not (24 <= yy < H - 16):
                    continue
                dist = abs(dy)
                if dist > rw:
                    blend_px(p, x, yy, bank_c, 0.55 * (1.0 - (dist - rw) / 5.0))
                elif dist >= rw - 2:
                    blend_px(p, x, yy, river_hi, 0.92)
                else:
                    glow_wave = (dy + 20) % 6 == 0 and (x + dy * 5) % 17 < 7
                    blend_px(p, x, yy, river_hi if glow_wave else river_c, 0.90)
        # Glowing spore pools (fungal) or crystal fissure veins (crystal)!
        for px_c, py_c in [(164, 96), (522, 290)]:
            if name == "fungal_cavern":
                for dy in range(-10, 11):
                    for dx in range(-22, 23):
                        d = (dx / 22.0) ** 2 + (dy / 10.0) ** 2
                        if d < 1.0:
                            blend_px(p, px_c + dx, py_c + dy, river_hi if d < 0.45 else river_c, 0.88)
            else:
                for step in range(-26, 27):
                    px(p, px_c + step, py_c + step // 3, river_hi)
                    px(p, px_c + step, py_c + step // 3 + 1, river_c)
        draw_taiko_bridge(p, 310, river_y[310], bank_c, ink_c, accent_c, style="timber")

    else:
        # Forest (clear mountain stream) & Frostwood (partially frozen creek with floating ice floes!)
        for x in range(W):
            u = (x / W) * math.tau
            ry = round(176 + math.sin(u * 1.0 + seed * 1.1) * 44.0 + math.sin(u * 3.0 + seed) * 12.0)
            rw = 15 + round(math.sin(u * 2.0 + seed) * 5.0)
            river_y[x], river_w[x] = ry, rw
            for dy in range(-rw - 4, rw + 5):
                yy = ry + dy
                if not (24 <= yy < H - 16):
                    continue
                dist = abs(dy)
                if dist > rw:
                    blend_px(p, x, yy, snow_c if name == "frostwood" else bank_c, 0.52 * (1.0 - (dist - rw) / 5.0))
                elif dist == rw:
                    blend_px(p, x, yy, contour_c, 0.62)
                elif dist >= rw - 2:
                    blend_px(p, x, yy, river_hi, 0.86)
                else:
                    if name == "frostwood" and ((x // 12 + dy // 4) % 5 == 0) and abs(dy) < rw - 3:
                        rc = snow_c  # Floating winter ice floes!
                    elif (dy + 20) % 5 == 0 and (x + dy * 7) % 17 < 8:
                        rc = river_hi
                    else:
                        rc = river_c
                    blend_px(p, x, yy, rc, 0.88)
        bx = 228 + (seed * 97) % 310
        draw_taiko_bridge(p, bx, river_y[bx], bank_c, ink_c, accent_c, style="crimson")
        # Moored river skiff
        sx = (bx + 260) % (W - 90) + 45
        sy = river_y[sx] + 2
        for dx in range(-9, 10):
            curve = 2 if abs(dx) >= 7 else (1 if abs(dx) >= 5 else 0)
            px(p, sx + dx, sy - curve, ink_c)
            if abs(dx) <= 7:
                px(p, sx + dx, sy + 1 - curve, lerp_c(bank_c, ink_c, 0.42))
                px(p, sx + dx, sy + 2 - curve, ink_c)

    # 4. Fine-detail miniature cartographic flora clusters across the scroll
    for g in range(9):
        gx = (46 + g * 82 + (seed * 29) % 36) % (W - 48) + 24
        gy = 72 + ((g * 71 + seed * 47) % 248)
        if abs(gy - river_y[gx]) < river_w[gx] + 26 or gy < 38 or gy > H - 28:
            gy = 304 if river_y[gx] < 195 else 78
        sc = 0.56 + (g % 2) * 0.14
        if flora == "sakura_pine" and g % 3 == 0:
            draw_blossom_tree(p, gx, gy, sc, (252, 224, 230), blossom, (214, 148, 162), contour_c, seed * 31 + g)
        elif flora in ("autumn_maple", "ruin_maple") and g % 2 == 0:
            draw_blossom_tree(p, gx, gy, sc, blossom, fol_hi, fol_lo, contour_c, seed * 31 + g)
        elif flora == "willow_reed":
            draw_willow(p, gx, gy, sc, fol_hi, fol_lo, contour_c, seed * 31 + g)
        elif flora in ("fungi", "crystal"):
            draw_crystal_or_fungi(p, gx, gy, sc, fol_hi, fol_lo, blossom, contour_c, "crystal" if flora == "crystal" else "fungi")
        elif flora == "frost_pine":
            draw_fine_pine(p, gx, gy, sc, fol_hi, fol_lo, contour_c, seed * 31 + g, snow_col=snow_c)
        elif flora == "dead_pine":
            draw_dead_pine(p, gx, gy, sc, contour_c, accent_c, seed * 31 + g)
        else:
            draw_fine_pine(p, gx, gy, sc, fol_hi, fol_lo, contour_c, seed * 31 + g)

    # 5. Subtle antique Edo compass rose in lower-right margin
    cx, cy = (584 + (seed * 41) % 90) % (W - 72) + 36, 314
    for ang_deg in range(0, 360, 6):
        rad = math.radians(ang_deg)
        blend_px(p, cx + round(math.cos(rad) * 15), cy + round(math.sin(rad) * 15), contour_c, 0.30)
    for d in range(-18, 19):
        blend_px(p, cx + d, cy, contour_c, 0.44)
        blend_px(p, cx, cy + d, contour_c, 0.44)
    for dy in range(-18, -12):
        span = max(0, (dy + 18) // 2)
        for dx in range(-span, span + 1):
            px(p, cx + dx, cy + dy, accent_c)

    return img


def main():
    for idx, (name, cfg) in enumerate(BIOMES.items()):
        vista = render_vista(name, cfg, idx + 1)
        strata = render_strata(name, cfg, idx + 1)
        vista.save(BIOMES_DIR / f"{name}_vista.png", optimize=True)
        strata.save(BIOMES_DIR / f"{name}_strata.png", optimize=True)
        if name == "forest":
            vista.save(VALLEY_SRC, optimize=True)
    print(f"Generated {len(BIOMES)} bespoke native 768x384 biome skeletons in {BIOMES_DIR}")


if __name__ == "__main__":
    main()
