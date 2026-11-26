"""Generate 10 ukiyo-e blue-green washi campaign scroll biomes (384x192 -> 2x NEAREST -> 768x384).

Replaces cold grey contour bands and blocky pyramid trees with warm handmade-washi cartography:
- Vistas: Layered mineral-pigment mountains (青绿山水 / 浮世绘), delicate organic pixel pine groves,
  traditional golden suyari-gasumi cloud ribbons (金箔霞云), and chapter architectural silhouettes
  (distant crimson torii, pagoda spire, waterfalls, castle ridges).
- Strata: Warm antique washi cartographic lower scroll (和纸舆图下卷) with winding ink-blue rivers,
  woodblock wave ripples, miniature pine/maple clusters, delicate sepia contour lines, and survey ticks.
"""
import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BIOMES_DIR = ROOT / "assets/backgrounds/authoring/source/expedition/biomes"
VALLEY_SRC = ROOT / "assets/backgrounds/authoring/source/expedition/sunlit_valley.png"

W, H = 384, 192  # 2x NEAREST -> 768x384 (1:1 crisp native pixel craft)

# 10 chapters:
# far_mtn, mid_mtn, near_mtn, ridge_ink, foliage_hi, foliage_lo, cloud_gold,
# map_paper_hi, map_paper_mid, map_paper_lo, river_col, river_hi, contour_ink, accent_prop, motif
BIOMES = {
    "forest": dict(
        far=(172, 186, 166), mid=(124, 152, 128), near=(84, 114, 92), ink=(52, 68, 56),
        fol_hi=(116, 148, 102), fol_lo=(68, 96, 72), cloud=(242, 226, 184),
        paper_hi=(236, 224, 194), paper_mid=(224, 210, 176), paper_lo=(208, 192, 156),
        river=(114, 152, 156), river_hi=(168, 198, 196), contour=(158, 140, 108),
        accent=(184, 68, 48), motif="torii",
    ),
    "highland": dict(
        far=(196, 184, 158), mid=(164, 142, 110), near=(126, 102, 76), ink=(76, 58, 42),
        fol_hi=(194, 120, 68), fol_lo=(140, 78, 48), cloud=(246, 228, 182),
        paper_hi=(238, 224, 192), paper_mid=(226, 208, 172), paper_lo=(210, 188, 148),
        river=(126, 154, 160), river_hi=(180, 202, 202), contour=(164, 138, 102),
        accent=(196, 86, 52), motif="pagoda",
    ),
    "ruins": dict(
        far=(178, 178, 168), mid=(136, 142, 136), near=(98, 106, 102), ink=(58, 62, 60),
        fol_hi=(128, 146, 118), fol_lo=(84, 100, 84), cloud=(238, 226, 194),
        paper_hi=(232, 222, 198), paper_mid=(218, 206, 180), paper_lo=(200, 186, 158),
        river=(110, 142, 148), river_hi=(164, 190, 192), contour=(148, 136, 114),
        accent=(168, 72, 56), motif="ruin_gate",
    ),
    "marsh": dict(
        far=(166, 184, 176), mid=(116, 146, 140), near=(76, 110, 106), ink=(44, 68, 66),
        fol_hi=(104, 144, 124), fol_lo=(62, 98, 86), cloud=(234, 228, 200),
        paper_hi=(226, 222, 198), paper_mid=(210, 208, 182), paper_lo=(192, 190, 162),
        river=(96, 144, 148), river_hi=(158, 196, 196), contour=(138, 138, 116),
        accent=(180, 74, 58), motif="willow",
    ),
    "fungal_cavern": dict(
        far=(158, 162, 168), mid=(112, 122, 130), near=(76, 88, 96), ink=(44, 52, 60),
        fol_hi=(102, 156, 144), fol_lo=(64, 106, 100), cloud=(224, 218, 198),
        paper_hi=(222, 214, 196), paper_mid=(206, 198, 178), paper_lo=(186, 178, 158),
        river=(90, 142, 142), river_hi=(148, 192, 188), contour=(136, 128, 116),
        accent=(196, 144, 78), motif="lantern",
    ),
    "crystal_cavern": dict(
        far=(168, 182, 200), mid=(118, 140, 168), near=(78, 102, 132), ink=(44, 60, 82),
        fol_hi=(128, 170, 202), fol_lo=(82, 122, 154), cloud=(234, 232, 214),
        paper_hi=(226, 224, 208), paper_mid=(210, 210, 194), paper_lo=(192, 194, 178),
        river=(94, 136, 174), river_hi=(162, 196, 222), contour=(134, 138, 134),
        accent=(194, 152, 82), motif="spire",
    ),
    "frostwood": dict(
        far=(176, 188, 196), mid=(128, 148, 162), near=(88, 110, 126), ink=(48, 64, 78),
        fol_hi=(126, 154, 166), fol_lo=(80, 108, 122), cloud=(240, 236, 220),
        paper_hi=(232, 228, 212), paper_mid=(218, 214, 198), paper_lo=(200, 198, 182),
        river=(104, 142, 168), river_hi=(174, 202, 218), contour=(142, 142, 134),
        accent=(186, 70, 56), motif="torii",
    ),
    "snow_peaks": dict(
        far=(184, 196, 208), mid=(132, 152, 174), near=(86, 110, 136), ink=(48, 66, 86),
        fol_hi=(158, 178, 192), fol_lo=(104, 126, 144), cloud=(246, 240, 222),
        paper_hi=(238, 234, 218), paper_mid=(224, 220, 204), paper_lo=(206, 204, 188),
        river=(102, 140, 172), river_hi=(184, 210, 226), contour=(144, 144, 138),
        accent=(192, 68, 54), motif="fuji",
    ),
    "basalt": dict(
        far=(166, 154, 146), mid=(122, 108, 102), near=(84, 72, 68), ink=(46, 38, 36),
        fol_hi=(168, 104, 72), fol_lo=(114, 68, 52), cloud=(236, 216, 186),
        paper_hi=(226, 212, 188), paper_mid=(210, 194, 168), paper_lo=(190, 172, 146),
        river=(156, 98, 72), river_hi=(214, 146, 96), contour=(144, 124, 104),
        accent=(208, 86, 52), motif="crag",
    ),
    "ashen_fort": dict(
        far=(158, 148, 144), mid=(114, 102, 100), near=(78, 68, 68), ink=(42, 34, 36),
        fol_hi=(176, 86, 66), fol_lo=(116, 54, 46), cloud=(236, 214, 184),
        paper_hi=(224, 208, 186), paper_mid=(208, 190, 166), paper_lo=(186, 168, 144),
        river=(142, 82, 72), river_hi=(204, 124, 92), contour=(140, 118, 104),
        accent=(198, 58, 44), motif="castle",
    ),
}


def lerp_c(a, b, t):
    t = max(0.0, min(1.0, t))
    return (round(a[0] + (b[0] - a[0]) * t),
            round(a[1] + (b[1] - a[1]) * t),
            round(a[2] + (b[2] - a[2]) * t))


def hash2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def px(p, x: int, y: int, col):
    if 0 <= x < W and 0 <= y < H:
        p[x, y] = (*col, 255) if len(col) == 3 else col


def blend_px(p, x: int, y: int, col, alpha: float):
    if 0 <= x < W and 0 <= y < H:
        old = p[x, y]
        if old[3] == 0:
            p[x, y] = (col[0], col[1], col[2], round(255 * alpha))
        else:
            p[x, y] = (
                round(old[0] * (1.0 - alpha) + col[0] * alpha),
                round(old[1] * (1.0 - alpha) + col[1] * alpha),
                round(old[2] * (1.0 - alpha) + col[2] * alpha),
                old[3],
            )


def draw_japanese_pine(p, bx: int, by: int, scale: float, col_hi, col_lo, trunk_col, seed: int):
    """Organic wind-swept Japanese black-pine (黒松) with curved trunk & layered flat needle pads."""
    h = max(7, round(13 * scale))
    lean = 1 if (seed % 2 == 0) else -1
    # Curved trunk
    for i in range(h):
        tx = bx + round(math.sin(i / max(1, h) * 1.4) * 2.0 * lean)
        ty = by - i
        px(p, tx, ty, trunk_col)
        if i < h // 2:
            px(p, tx + lean, ty, trunk_col)
    # 3 organic asymmetric flat needle clouds (NOT blocky stacked rectangles!)
    pads = [
        (bx + lean * round(3 * scale), by - round(h * 0.52), max(4, round(5.5 * scale)), max(2, round(2.2 * scale))),
        (bx - lean * round(2 * scale), by - round(h * 0.78), max(4, round(6.0 * scale)), max(2, round(2.5 * scale))),
        (bx + lean * round(1 * scale), by - round(h * 1.02), max(3, round(4.5 * scale)), max(2, round(2.0 * scale))),
    ]
    for cx, cy, rx, ry in pads:
        for dy in range(-ry, ry + 1):
            span = round(rx * math.sqrt(max(0.0, 1.0 - (dy / max(1, ry + 0.5)) ** 2)))
            for dx in range(-span, span + 1):
                if dy == -ry and abs(dx) == span:
                    continue
                is_top = dy <= 0 and (dx * lean <= 1)
                c = col_hi if is_top else col_lo
                px(p, cx + dx, cy + dy, c)


def draw_suyari_cloud(p, x0: int, x1: int, y_mid: int, half_h: int, cloud_col, rim_col):
    """Traditional Japanese ukiyo-e golden suyari-gasumi (すやり霞) flat cloud band with rounded tips."""
    for y in range(y_mid - half_h, y_mid + half_h + 1):
        inset = abs(y - y_mid) * 3
        for x in range(x0 + inset, x1 - inset):
            if 0 <= x < W and 0 <= y < H:
                if y == y_mid - half_h:
                    px(p, x, y, rim_col)
                else:
                    px(p, x, y, cloud_col)


def draw_motif(p, motif: str, cx: int, ground_y: int, ink, accent, cloud_col):
    """Delicate distant architectural/natural silhouette on the mid-ridge for chapter identity."""
    if motif == "torii":
        # Crimson wooden torii gate silhouette
        for dy in range(13):
            px(p, cx - 5, ground_y - dy, accent)
            px(p, cx + 5, ground_y - dy, accent)
        for dx in range(-9, 10):
            px(p, cx + dx, ground_y - 13, ink)
            px(p, cx + dx, ground_y - 12, accent)
        for dx in range(-7, 8):
            px(p, cx + dx, ground_y - 9, accent)
        px(p, cx - 9, ground_y - 14, ink)
        px(p, cx + 9, ground_y - 14, ink)
        px(p, cx, ground_y - 11, ink)
    elif motif == "pagoda":
        # Graceful 3-tier Japanese pagoda spire
        for tier, (ty, hw) in enumerate([(0, 8), (6, 7), (12, 5)]):
            y0 = ground_y - ty
            for dy in range(4):
                for dx in range(-hw + 2, hw - 1):
                    px(p, cx + dx, y0 - dy, ink if dy == 0 else accent)
            for dx in range(-hw - 1, hw + 2):
                px(p, cx + dx, y0 - 4, ink)
            px(p, cx - hw - 1, y0 - 5, ink)
            px(p, cx + hw + 1, y0 - 5, ink)
        for dy in range(17, 24):
            px(p, cx, ground_y - dy, accent)
    elif motif == "castle":
        # Distant dark-tiled tenshu castle keep silhouette
        for dy in range(16):
            hw = 10 if dy < 6 else (7 if dy < 12 else 4)
            for dx in range(-hw, hw + 1):
                px(p, cx + dx, ground_y - dy, ink if dy % 5 == 0 else accent)
        for ty, hw in [(6, 12), (12, 9), (16, 6)]:
            for dx in range(-hw, hw + 1):
                px(p, cx + dx, ground_y - ty, ink)
    elif motif == "ruin_gate":
        for dy in range(11):
            px(p, cx - 6, ground_y - dy, ink)
            px(p, cx - 5, ground_y - dy, ink)
            if dy < 8:
                px(p, cx + 5, ground_y - dy, ink)
                px(p, cx + 6, ground_y - dy, ink)
        for dx in range(-7, 3):
            px(p, cx + dx, ground_y - 11, ink)
    elif motif == "lantern":
        for dy in range(11):
            px(p, cx, ground_y - dy, ink)
        for dx in range(-3, 4):
            px(p, cx + dx, ground_y - 11, ink)
            px(p, cx + dx, ground_y - 6, ink)
        for dy in range(7, 11):
            px(p, cx - 1, ground_y - dy, accent)
            px(p, cx, ground_y - dy, cloud_col)
            px(p, cx + 1, ground_y - dy, accent)


def render_vista(name: str, cfg: dict, seed: int) -> Image.Image:
    """Blue-green ukiyo-e layered mountain panorama on transparent sky."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = img.load()

    far_c = cfg["far"]
    mid_c = cfg["mid"]
    near_c = cfg["near"]
    ink_c = cfg["ink"]
    fol_hi = cfg["fol_hi"]
    fol_lo = cfg["fol_lo"]
    cloud_c = cfg["cloud"]
    cloud_rim = lerp_c(cloud_c, (255, 248, 224), 0.55)
    snow_c = (244, 243, 236)

    is_alpine = name in ("snow_peaks", "frostwood", "crystal_cavern")
    is_sharp = name in ("snow_peaks", "basalt", "crystal_cavern")

    def ridge(x: int, base: float, amp: float, f1: float, f2: float, phase: float) -> int:
        u = (x / W) * math.tau
        if is_sharp:
            v = abs(math.sin(u * f1 + phase)) * 0.65 + math.sin(u * f2 + phase * 1.7) * 0.35
            return round(base - amp * (v - 0.3))
        v = math.sin(u * f1 + phase) * 0.62 + math.sin(u * f2 + phase * 1.6) * 0.28 + math.cos(u * (f2 + 1) - phase) * 0.10
        return round(base - amp * v)

    # 1. Far misty ukiyo-e peak range (Mount Fuji grace in snow_peaks)
    far_y = [0] * W
    for x in range(W):
        if name == "snow_peaks":
            # Iconic graceful swept caldera peak + shoulder peaks
            dx = abs(((x + 40) % W) - W * 0.52) / (W * 0.28)
            fuji = math.exp(-dx * dx * 2.4) * 62.0
            shoulder = math.sin((x / W) * math.tau * 2.0 + 0.6) * 14.0
            y = round(92 - fuji - shoulder)
        else:
            y = ridge(x, 78, 30, 2.0, 3.0, seed * 0.9)
        far_y[x] = max(14, min(H - 50, y))
        for yy in range(far_y[x], H):
            t = (yy - far_y[x]) / max(1, H - far_y[x])
            c = lerp_c(far_c, cloud_c, t * 0.42)
            if is_alpine and yy < far_y[x] + 10 + round(math.sin(x * 0.12) * 3):
                c = lerp_c(snow_c, far_c, (yy - far_y[x]) / 12.0 * 0.35)
            p[x, yy] = (*c, 255)
        # Soft mineral-ink ridge crest
        px(p, x, far_y[x], lerp_c(far_c, ink_c, 0.25))

    # 2. First golden suyari-gasumi woodblock cloud ribbon floating between far & mid ranges
    draw_suyari_cloud(p, 24, 152, 84 + (seed % 3) * 4, 4, cloud_c, cloud_rim)
    draw_suyari_cloud(p, 218, 356, 74 + ((seed + 1) % 3) * 4, 4, cloud_c, cloud_rim)

    # 3. Mid-ground mineral-pigment hills with delicate pine silhouettes & architectural motif
    mid_y = [0] * W
    for x in range(W):
        y = ridge(x, 114, 24, 2.0, 5.0, seed * 1.7 + 1.1)
        mid_y[x] = max(46, min(H - 26, y))
        for yy in range(mid_y[x], H):
            t = (yy - mid_y[x]) / max(1, H - mid_y[x])
            c = lerp_c(mid_c, lerp_c(mid_c, cloud_c, 0.32), t)
            if is_alpine and yy < mid_y[x] + 6 + round(math.sin(x * 0.18 + 1.0) * 2):
                c = lerp_c(snow_c, mid_c, 0.22)
            # Subtle woodblock slope grain (diagonal ink flecks on shadowed right faces)
            slope = mid_y[x] - mid_y[max(0, x - 2)]
            if slope > 0 and hash2(x, yy, seed + 11) > 0.88:
                c = lerp_c(c, ink_c, 0.18)
            p[x, yy] = (*c, 255)
        px(p, x, mid_y[x], lerp_c(mid_c, ink_c, 0.40))

    # Place chapter architectural landmark on a scenic mid-hill crown
    motif_x = 96 + (seed * 37) % 190
    draw_motif(p, cfg["motif"], motif_x, mid_y[motif_x] + 1, ink_c, cfg["accent"], cloud_c)

    # Organic Japanese pine clusters along mid-ridge (clustered naturally in 2s & 3s, never uniform grid!)
    if name not in ("basalt",):
        for g in range(5):
            gx = (28 + g * 74 + (seed * 19) % 30) % (W - 24) + 12
            if abs(gx - motif_x) < 22:
                continue
            for sub in range(2 + (g + seed) % 2):
                tx = max(10, min(W - 10, gx + (sub - 1) * 9 + ((seed + sub) % 3)))
                ty = mid_y[tx] + 2
                draw_japanese_pine(p, tx, ty, 0.72 + (sub % 2) * 0.22, fol_hi, fol_lo, ink_c, seed * 10 + g * 3 + sub)

    # 4. Second low mist-gold cloud streak separating mid & near hills
    draw_suyari_cloud(p, 74, 210, 128 + (seed % 2) * 5, 3, cloud_c, cloud_rim)
    draw_suyari_cloud(p, 268, 372, 122 + ((seed + 1) % 2) * 4, 3, cloud_c, cloud_rim)

    # 5. Near rich blue-green foreground ridge + graceful pine groves
    near_y = [0] * W
    for x in range(W):
        y = ridge(x, 148, 18, 3.0, 4.0, seed * 2.3 + 2.4)
        near_y[x] = max(92, min(H - 12, y))
        for yy in range(near_y[x], H):
            t = (yy - near_y[x]) / max(1, H - near_y[x])
            c = lerp_c(near_c, ink_c, t * 0.26)
            if is_alpine and yy < near_y[x] + 4:
                c = lerp_c(snow_c, near_c, 0.30)
            p[x, yy] = (*c, 255)
        px(p, x, near_y[x], ink_c)

    for g in range(4):
        gx = (52 + g * 88 + (seed * 23) % 28) % (W - 24) + 12
        draw_japanese_pine(p, gx, near_y[gx] + 2, 0.92, fol_hi, fol_lo, ink_c, seed * 20 + g)
        if g % 2 == 0:
            draw_japanese_pine(p, min(W - 10, gx + 12), near_y[min(W - 1, gx + 12)] + 3, 0.70, fol_hi, fol_lo, ink_c, seed * 20 + g + 7)

    return img.resize((W * 2, H * 2), Image.Resampling.NEAREST)


def render_strata(name: str, cfg: dict, seed: int) -> Image.Image:
    """Warm antique washi cartographic lower scroll (和纸舆图下卷) with rivers, pine groves, ripples & delicate ink contours."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    p = img.load()

    p_hi = cfg["paper_hi"]
    p_mid = cfg["paper_mid"]
    p_lo = cfg["paper_lo"]
    river_c = cfg["river"]
    river_hi = cfg["river_hi"]
    contour_c = cfg["contour"]
    fol_hi = cfg["fol_hi"]
    fol_lo = cfg["fol_lo"]
    ink_c = cfg["ink"]
    accent_c = cfg["accent"]

    # 1. Warm antique washi base with soft depth gradient & subtle handmade paper fibers
    for y in range(H):
        vt = y / max(1, H - 1)
        row_base = lerp_c(p_hi, p_mid, min(1.0, vt * 1.4)) if vt < 0.65 else lerp_c(p_mid, p_lo, (vt - 0.65) / 0.35)
        for x in range(W):
            n = hash2(x, y, seed + 51)
            c = row_base
            if n > 0.955:
                c = lerp_c(row_base, (252, 246, 232), 0.35)
            elif n < 0.045:
                c = lerp_c(row_base, contour_c, 0.16)
            # Top grass/moss transition lip right beneath the road
            if y < 6 + round(math.sin((x / W) * math.tau * 3.0 + seed) * 2.0):
                c = lerp_c(fol_hi, row_base, y / 8.0)
            p[x, y] = (*c, 255)

    # 2. Delicate cartographic sepia contour lines (thin 1px refined ink, NOT heavy dark stripes!)
    for band in range(3):
        base_y = 32 + band * 48
        for x in range(W):
            u = (x / W) * math.tau
            cy = round(base_y + math.sin(u * 2.0 + seed * 0.8 + band * 1.3) * 9.0 + math.cos(u * 4.0 - band) * 3.5)
            if 10 <= cy < H - 8:
                # Dashed cartographic contour feel (delicate & airy)
                if (x + band * 7) % 11 < 8:
                    blend_px(p, x, cy, contour_c, 0.42)
                    blend_px(p, x, cy + 1, (250, 244, 228), 0.25)

    # 3. Winding ukiyo-e Prussian-blue / celadon cartographic river meandering across the lower map!
    river_y = [0] * W
    for x in range(W):
        u = (x / W) * math.tau
        ry = round(84 + math.sin(u * 1.0 + seed * 1.1) * 22.0 + math.sin(u * 3.0 + seed) * 6.0)
        rw = 7 + round(math.sin(u * 2.0 + seed) * 2.5)
        river_y[x] = ry
        for dy in range(-rw, rw + 1):
            yy = ry + dy
            if 14 <= yy < H - 10:
                if abs(dy) == rw:
                    blend_px(p, x, yy, contour_c, 0.55)
                elif abs(dy) == rw - 1:
                    blend_px(p, x, yy, river_hi, 0.82)
                else:
                    rc = river_c
                    # Classic woodblock horizontal water wave lines inside the river
                    if (dy + 10) % 3 == 0 and (x + dy * 5) % 9 < 4:
                        rc = river_hi
                    blend_px(p, x, yy, rc, 0.78)

    # 4. Miniature wooden arched footbridge crossing the river!
    bx = 110 + (seed * 53) % 165
    by = river_y[bx]
    for dx in range(-9, 10):
        arch = round(math.cos(dx / 9.0 * math.pi * 0.5) * 4.0)
        for dy in range(3):
            px(p, bx + dx, by - arch + dy - 1, lerp_c(ink_c, accent_c, 0.38 if dy == 0 else 0.1))
        if abs(dx) in (4, 8):
            px(p, bx + dx, by - arch - 2, accent_c)

    # 5. Subtle cartographic miniature pine/foliage clusters & antique map compass mark
    for g in range(6):
        gx = (26 + g * 62 + (seed * 17) % 24) % (W - 24) + 12
        gy = 36 + ((g * 37 + seed * 29) % 120)
        if abs(gy - river_y[gx]) < 16 or gy < 20 or gy > H - 14:
            gy = 148 if river_y[gx] < 95 else 42
        draw_japanese_pine(p, gx, gy, 0.62, fol_hi, fol_lo, contour_c, seed * 31 + g)
        if g % 2 == 0:
            draw_japanese_pine(p, min(W - 8, gx + 9), gy + 2, 0.48, fol_hi, fol_lo, contour_c, seed * 31 + g + 5)

    # Delicate antique compass rose / survey cross etched in lower-right cartography margin
    cx, cy = (290 + (seed * 23) % 50) % (W - 36) + 18, 152
    for d in range(-10, 11):
        blend_px(p, cx + d, cy, contour_c, 0.48)
        blend_px(p, cx, cy + d, contour_c, 0.48)
    for d in range(-5, 6):
        blend_px(p, cx + d, cy + d, contour_c, 0.30)
        blend_px(p, cx + d, cy - d, contour_c, 0.30)
    px(p, cx, cy - 10, accent_c)
    px(p, cx, cy, accent_c)

    return img.resize((W * 2, H * 2), Image.Resampling.NEAREST)


def main():
    for idx, (name, cfg) in enumerate(BIOMES.items()):
        vista = render_vista(name, cfg, idx + 1)
        strata = render_strata(name, cfg, idx + 1)
        vista.save(BIOMES_DIR / f"{name}_vista.png", optimize=True)
        strata.save(BIOMES_DIR / f"{name}_strata.png", optimize=True)
        if name == "forest":
            vista.save(VALLEY_SRC, optimize=True)
    print(f"Generated {len(BIOMES)} ukiyo-e blue-green washi biomes (768x384) in {BIOMES_DIR}")


if __name__ == "__main__":
    main()
