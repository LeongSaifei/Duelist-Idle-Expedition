#!/usr/bin/env python3
"""Offline high-craft pixel art generator for Main Hall Interior ("本阵议事堂 · 营造案台").

Reuses the exact palette, woodgrain, stucco plaster, tatami weaving, and shading
primitives from generate_residence_art.py & generate_camp_interior_art.py so Main Hall,
Kura Storehouse, Recruit Teahouse, and Residence share one cohesive Japanese visual language.

Generates deterministic, nearest-neighbor crisp PNG asset under assets/camp/main_hall/:
  - main_hall_interior.png (560x350 Council & Architect Hall with transparent Kumiko window cutout)
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_residence_art as res  # noqa: E402
import generate_camp_interior_art as ci  # noqa: E402

Canvas = res.Canvas
hex_rgba = res.hex_rgba
lerp_c = res.lerp_c
shade = res.shade
hash2 = res.hash2

ROOT = res.ROOT
OUT_DIR = ROOT / "assets/camp/main_hall"

W, H = 560, 350

# Window cutout coordinates in 560x350 art space (shared with main_hall_interior.gdshader)
WIN_X, WIN_Y, WIN_W, WIN_H = 52, 56, 224, 94

# Palette shortcuts
P_HI, P_MID, P_LO, P_SH = ci.P_HI, ci.P_MID, ci.P_LO, ci.P_SH
B_DEEP, B_DARK, B_MID, B_HI, B_SPEC = ci.B_DEEP, ci.B_DARK, ci.B_MID, ci.B_HI, ci.B_SPEC
FL_DEEP, FL_DARK, FL_MID, FL_HI, FL_WARM = ci.FL_DEEP, ci.FL_DARK, ci.FL_MID, ci.FL_HI, ci.FL_WARM
TAT_SH, TAT_LO, TAT_MID, TAT_HI, TAT_RIM = ci.TAT_SH, ci.TAT_LO, ci.TAT_MID, ci.TAT_HI, ci.TAT_RIM
IND_DEEP, IND_DARK, IND_MID, IND_HI = ci.IND_DEEP, ci.IND_DARK, ci.IND_MID, ci.IND_HI
GOLD_DARK, GOLD_MID, GOLD_HI = ci.GOLD_DARK, ci.GOLD_MID, ci.GOLD_HI
VERM_DARK, VERM_MID, VERM_HI = ci.VERM_DARK, ci.VERM_MID, ci.VERM_HI
CEL_DARK, CEL_MID, CEL_HI = ci.CEL_DARK, ci.CEL_MID, ci.CEL_HI
LAC_DEEP, LAC_DARK, LAC_MID, LAC_HI = ci.LAC_DEEP, ci.LAC_DARK, ci.LAC_MID, ci.LAC_HI

TABLE_DEEP = hex_rgba("2c1c12")
TABLE_DARK = hex_rgba("452c1b")
TABLE_MID = hex_rgba("634028")
TABLE_HI = hex_rgba("825636")
TABLE_SPEC = hex_rgba("a3724b")
PAPER_HI = hex_rgba("f8f1dc")
PAPER_MID = hex_rgba("e8dcbe")
PAPER_LO = hex_rgba("cbbba0")
BLUE_DEEP = hex_rgba("152842")
BLUE_MID = hex_rgba("25456d")
BLUE_HI = hex_rgba("5c8ec0")
LAMP_CORE = hex_rgba("fff5cf")
LAMP_WARM = hex_rgba("f6cc6d")
LAMP_EDGE = hex_rgba("d99a3e")


def draw_coffered_ceiling(c: Canvas) -> None:
    # Dark cedar coffered ceiling (天井) y = 0..42
    c.rect(0, 0, W, 42, B_DEEP)
    for x in range(0, W, 40):
        # Recessed coffer panel
        for yy in range(4, 34):
            for xx in range(x + 4, min(W, x + 36)):
                g = math.sin(xx * 0.10 + yy * 0.25 + hash2(xx // 8, yy // 4, 41) * 2.0)
                col = lerp_c(B_DEEP, B_DARK, 0.55 if g > 0.0 else 0.25)
                if yy <= 7:
                    col = lerp_c(col, B_DEEP, 0.45)
                c.put(xx, yy, col)
        # Vertical cross-rafter rib
        ci.draw_wood_v(c, x, 0, 4, 38, seed=x)
    # Main horizontal tie-beam (長押 / 梁) y = 34..48
    ci.draw_wood_h(c, 0, 34, W, 14, seed=77)
    # Subtle drop shadow below ceiling beam onto stucco wall
    for dy in range(6):
        alpha = 115 - dy * 18
        c.blend_rect(0, 48 + dy, W, 1, (18, 12, 8, max(0, alpha)))


def draw_shoin_window(c: Canvas) -> None:
    # Wide Shoin-style Kumiko lattice shoji window with transparent sky cutout
    x0, y0, ww, wh = WIN_X, WIN_Y, WIN_W, WIN_H
    # Outer dark cedar casing
    ci.draw_wood_h(c, x0 - 6, y0 - 6, ww + 12, 6, seed=101)
    ci.draw_wood_h(c, x0 - 8, y0 + wh, ww + 16, 8, seed=102)
    ci.draw_wood_v(c, x0 - 6, y0, 6, wh, seed=103)
    ci.draw_wood_v(c, x0 + ww, y0, 6, wh, seed=104)
    # Warm sunlit sill lip on bottom casing
    c.rect(x0 - 6, y0 + wh, ww + 12, 2, B_SPEC)
    # Clear window interior to transparent (alpha = 0) so interior_window.gdshaderinc paints live sky/weather!
    for yy in range(y0, y0 + wh):
        for xx in range(x0, x0 + ww):
            c.put(xx, yy, (0, 0, 0, 0))
    # Subtle top interior eave overhang silhouette peeking inside top 6px of window
    c.rect(x0, y0, ww, 4, (24, 17, 13, 210))
    c.rect(x0, y0 + 4, ww, 2, (36, 26, 19, 120))
    # Sliding shoji center divider & delicate Kumiko mullions (leaving large clear views!)
    # 3 vertical bay frames (left sliding panel, wide central clear bay, right sliding panel)
    div_xs = [x0 + 56, x0 + 168]
    for dx in div_xs:
        ci.draw_wood_v(c, dx - 2, y0, 4, wh, seed=dx)
    # Delicate transoms across top third (欄間) & lower shoji rail
    c.rect(x0, y0 + 24, ww, 2, B_DARK)
    c.rect(x0, y0 + 26, ww, 1, B_HI)
    c.rect(x0, y0 + wh - 18, ww, 2, B_DARK)
    c.rect(x0, y0 + wh - 16, ww, 1, B_HI)
    # Fine vertical mullions in top transom + side panels
    for mx in range(x0 + 14, x0 + ww, 14):
        if any(abs(mx - dx) <= 2 for dx in div_xs):
            continue
        # Top transom always has fine lattice
        c.rect(mx, y0 + 4, 2, 20, B_DARK)
        # Side panels (left 56px and right 56px) have light translucent lattice bars
        if mx < x0 + 54 or mx > x0 + 170:
            c.rect(mx, y0 + 26, 1, wh - 44, (62, 43, 29, 215))
            c.rect(mx, y0 + wh - 16, 2, 16, B_DARK)
    # Translucent washi shoji strip at very bottom of window (腰障子)
    for yy in range(y0 + wh - 16, y0 + wh):
        for xx in range(x0, x0 + ww):
            if any(abs(xx - dx) <= 2 for dx in div_xs):
                continue
            c.put(xx, yy, (238, 226, 198, 205 if (yy - y0) % 2 == 0 else 192))
    # Horizontal sill rail on top of translucent shoji
    c.rect(x0, y0 + wh - 17, ww, 2, B_MID)


def draw_wainscot_and_tokonoma(c: Canvas) -> None:
    # Vertical wainscoting (腰板) below y = 166 on left & center wall
    for x in range(0, 326, 12):
        w = min(12, 326 - x)
        for yy in range(166, 218):
            for xx in range(x, x + w):
                dx = xx - x
                g = math.sin(yy * 0.16 + dx * 0.6 + hash2(x, yy // 8, 91) * 1.9)
                if dx == 0:
                    col = B_DEEP
                elif dx == 1:
                    col = B_MID
                else:
                    col = B_DARK if g < 0.0 else lerp_c(B_DARK, B_MID, 0.5)
                if yy < 171:
                    col = lerp_c(col, B_DEEP, 0.45)
                c.put(xx, yy, col)
    # Chair rail molding separating stucco plaster and dark wainscot
    ci.draw_wood_h(c, 0, 162, 326, 5, seed=112)

    # Right-side Tokonoma alcove (床の間, x = 326..544) behind the right wooden-roller scroll Drawer
    # Slightly warmer, recessed earthen plaster so the scroll contrasts crisply
    for yy in range(48, 218):
        for xx in range(326, 544):
            n = hash2(xx // 2, yy // 2, 131)
            base = lerp_c(P_LO, P_MID, 0.55)
            if n < 0.18:
                base = lerp_c(base, P_SH, 0.35)
            elif n > 0.84:
                base = lerp_c(base, P_HI, 0.30)
            if yy < 62:
                base = lerp_c(base, P_SH, (62 - yy) / 14.0 * 0.45)
            if xx < 336:
                base = lerp_c(base, P_SH, (336 - xx) / 10.0 * 0.42)
            c.put(xx, yy, base)

    # Recessed Tokonoma drop-beam (落とし掛け) giving architectural depth behind the right scroll
    ci.draw_wood_h(c, 326, 48, 216, 10, seed=139)
    for dy in range(5):
        c.blend_rect(326, 58 + dy, 216, 1, (18, 12, 8, 90 - dy * 16))

    # Raised dark-lacquer Tokonoma dais (床框) at y = 204..220
    ci.draw_wood_h(c, 322, 204, 224, 16, seed=145)
    c.rect(324, 204, 220, 2, B_SPEC)
    # Subtle decorative celadon ceramic vase & pine sprig tucked at left edge of Tokonoma (visible beside scroll!)
    vx, vy = 340, 204
    # Vase shadow
    c.blend_rect(vx - 8, vy - 2, 20, 4, (16, 11, 8, 120))
    # Vase body
    vase_rows = [
        (-4, 8, CEL_HI), (-5, 10, CEL_MID), (-6, 12, CEL_MID), (-7, 14, CEL_MID),
        (-7, 14, CEL_DARK), (-6, 12, CEL_DARK), (-5, 10, CEL_DARK), (-3, 6, CEL_MID),
        (-2, 4, CEL_HI), (-2, 4, CEL_MID), (-3, 6, CEL_HI),
    ]
    for idx, (ox, rw, col) in enumerate(vase_rows):
        yy = vy - 2 - idx * 2
        c.rect(vx + ox, yy - 2, rw, 2, col)
        c.rect(vx + ox + 1, yy - 2, max(1, rw // 3), 2, CEL_HI)
    # Pine sprig arching gently up-right
    pine_dk = hex_rgba("2c4429")
    pine_md = hex_rgba("45663c")
    pine_hi = hex_rgba("688c54")
    c.rect(vx, vy - 34, 2, 12, B_DARK)
    c.rect(vx - 5, vy - 38, 12, 5, pine_dk)
    c.rect(vx - 4, vy - 39, 10, 4, pine_md)
    c.rect(vx - 2, vy - 40, 6, 2, pine_hi)
    c.rect(vx + 2, vy - 32, 9, 4, pine_dk)
    c.rect(vx + 3, vy - 33, 7, 3, pine_md)

    # Structural cedar pillars (柱) framing the hall
    for px, pw in [(0, 22), (308, 18), (542, 18)]:
        ci.draw_wood_v(c, px, 42, pw, 186, seed=px + 19)
        # Decorative brass nail covers (釘隠) on beam intersections
        cx_nail = px + pw // 2
        c.rect(cx_nail - 2, 40, 4, 4, GOLD_DARK)
        c.rect(cx_nail - 1, 41, 2, 2, GOLD_HI)

    # Subtle hanging architectural banner/plaque on left pillar-wall bay (x = 24..44)
    c.rect(28, 72, 16, 46, B_DEEP)
    c.rect(29, 73, 14, 44, TABLE_MID)
    c.rect(30, 74, 12, 42, TABLE_DARK)
    # Vertical calligraphy glyph dots
    for gy in (80, 88, 96, 104):
        c.rect(34, gy, 4, 2, GOLD_MID)
        c.rect(35, gy + 2, 2, 3, GOLD_DARK)
    c.rect(34, 68, 4, 4, GOLD_MID)


def draw_tatami_floor(c: Canvas) -> None:
    # Tatami floor with perspective-stepped brocade borders (y = 218..350)
    # Dark cedar baseboard (幅木)
    ci.draw_wood_h(c, 0, 216, W, 6, seed=205)
    for yy in range(222, H):
        depth = (yy - 222) / float(H - 222)
        for xx in range(W):
            weave = ((xx // 2) + (yy % 2)) % 2
            noise = hash2(xx // 4, yy // 3, 211)
            base = TAT_HI if weave == 0 else TAT_MID
            if noise < 0.16:
                base = TAT_LO
            elif noise > 0.88:
                base = TAT_RIM
            # Subtle warm floor gradient (slightly brighter near center window, deeper near walls/bottom)
            if yy < 232:
                base = lerp_c(base, TAT_SH, (232 - yy) / 10.0 * 0.45)
            elif yy > 330:
                base = lerp_c(base, TAT_SH, (yy - 330) / 20.0 * 0.35)
            c.put(xx, yy, base)

    # Woven indigo Tatami brocade seams (畳縁)
    for seam_y in (252, 298, 344):
        c.rect(0, seam_y, W, 4, IND_DEEP)
        for xx in range(0, W, 6):
            c.rect(xx, seam_y + 1, 3, 2, IND_MID)
            c.rect(xx + 3, seam_y + 1, 2, 2, IND_DARK)
    # Vertical perspective tatami joints
    for vx, y0, y1 in [(184, 222, 252), (376, 222, 252), (92, 256, 298), (316, 256, 298), (218, 302, 344), (446, 302, 344)]:
        c.rect(vx, y0, 4, y1 - y0, IND_DEEP)
        for yy in range(y0, y1, 4):
            c.rect(vx + 1, yy, 2, 2, IND_MID)


def draw_architect_drafting_table(c: Canvas) -> None:
    """Grand Cedar Architect's Drafting Table / Model Pedestal (营造案台).

    Positioned so CampOverviewArt.$House (centered at art x=181, floor_y=268)
    sits physically on the broad cedar tabletop (x=54..308, top y=246..292)!
    """
    tx, ty, tw, th = 50, 246, 262, 46  # Tabletop top plane: x=50..312, y=246..292
    front_h = 10
    leg_bot = 334

    # 1. Soft floor contact shadow beneath the whole drafting table
    c.blend_rect(tx - 6, leg_bot - 6, tw + 14, 14, (18, 12, 8, 95))
    c.blend_rect(tx + 4, leg_bot + 2, tw - 4, 8, (16, 10, 6, 75))

    # 2. Rear lower trestle shelf & architectural scroll tubes tucked beneath the table
    shelf_y = 312
    # Back legs
    ci.draw_wood_v(c, tx + 22, ty + th, 10, leg_bot - (ty + th) - 4, seed=301)
    ci.draw_wood_v(c, tx + tw - 32, ty + th, 10, leg_bot - (ty + th) - 4, seed=302)
    # Lower storage stretcher plank
    ci.draw_wood_h(c, tx + 18, shelf_y, tw - 36, 8, seed=303)
    # Rolled cyanotype blueprint tubes resting on lower shelf (left-center)
    for rx, rlen, col_m, col_h in [
        (tx + 38, 48, BLUE_MID, BLUE_HI),
        (tx + 44, 46, PAPER_LO, PAPER_HI),
        (tx + 96, 42, BLUE_DEEP, BLUE_MID),
    ]:
        c.rect(rx, shelf_y - 6, rlen, 6, col_m)
        c.rect(rx, shelf_y - 6, rlen, 2, col_h)
        c.rect(rx, shelf_y - 5, 3, 4, PAPER_MID)
        c.rect(rx + rlen - 3, shelf_y - 5, 3, 4, B_DEEP)
        # Red ribbon tie around middle of roll
        c.rect(rx + rlen // 2 - 1, shelf_y - 6, 3, 6, VERM_MID)
    # Timber sample blocks & wooden carpenter's mallet on lower shelf (right)
    c.rect(tx + tw - 92, shelf_y - 8, 22, 8, TABLE_HI)
    c.rect(tx + tw - 92, shelf_y - 8, 22, 2, TABLE_SPEC)
    c.rect(tx + tw - 66, shelf_y - 6, 16, 6, TABLE_MID)
    # Mallet head + handle
    c.rect(tx + tw - 122, shelf_y - 9, 12, 8, TABLE_DARK)
    c.rect(tx + tw - 121, shelf_y - 9, 10, 2, TABLE_HI)
    c.rect(tx + tw - 110, shelf_y - 6, 16, 3, TABLE_SPEC)

    # 3. Front trestle legs & mortise apron
    ci.draw_wood_v(c, tx + 12, ty + th + front_h - 2, 12, leg_bot - (ty + th + front_h) + 2, seed=310)
    ci.draw_wood_v(c, tx + tw - 24, ty + th + front_h - 2, 12, leg_bot - (ty + th + front_h) + 2, seed=311)
    # Brass leg caps (脚金具)
    for lx in (tx + 12, tx + tw - 24):
        c.rect(lx, leg_bot - 5, 12, 5, GOLD_DARK)
        c.rect(lx + 1, leg_bot - 4, 10, 2, GOLD_MID)
    # Under-table shadow cast onto legs & shelf
    c.blend_rect(tx + 12, ty + th + front_h, tw - 24, 6, (16, 10, 6, 110))

    # 4. Grand polished cedar tabletop surface (perspective trapezoid bevel)
    for yy in range(ty, ty + th):
        t = (yy - ty) / float(th)
        inset = int(round((1.0 - t) * 8.0))
        x_l = tx + inset
        x_r = tx + tw - inset
        for xx in range(x_l, x_r):
            g = math.sin(xx * 0.06 + yy * 0.35 + hash2(xx // 16, yy // 3, 320) * 2.2)
            col = TABLE_MID
            if g < -0.52:
                col = TABLE_DARK
            elif g > 0.58:
                col = TABLE_HI
            # Warm window light sheen across center-top of cedar board
            if 0.12 < t < 0.72 and x_l + 24 < xx < x_r - 24:
                col = lerp_c(col, TABLE_SPEC, 0.16)
            if yy == ty or yy == ty + 1:
                col = TABLE_SPEC if yy == ty + 1 else TABLE_DARK
            elif xx == x_l or xx == x_r - 1:
                col = TABLE_DEEP
            c.put(xx, yy, col)

    # Subtle inlaid brass drafting ruler strip along front edge of tabletop
    c.rect(tx + 24, ty + th - 6, tw - 48, 3, TABLE_DARK)
    c.rect(tx + 26, ty + th - 5, tw - 52, 1, GOLD_DARK)
    for tick_x in range(tx + 30, tx + tw - 30, 8):
        c.put(tick_x, ty + th - 6, GOLD_MID)

    # Thick tabletop front fascia apron (y = ty+th .. ty+th+front_h)
    ci.draw_wood_h(c, tx, ty + th, tw, front_h, seed=330)
    c.rect(tx + 2, ty + th, tw - 4, 1, TABLE_SPEC)
    # Recessed brass drawer pulls on front fascia
    for pull_x in (tx + 54, tx + tw // 2 - 8, tx + tw - 70):
        c.rect(pull_x, ty + th + 3, 16, 4, B_DEEP)
        c.rect(pull_x + 2, ty + th + 4, 12, 2, GOLD_MID)
        c.rect(pull_x + 4, ty + th + 4, 4, 1, GOLD_HI)

    # 5. Tabletop Craft Props (kept strictly on far left & far right edges so center model stays spotless!)
    # 5a. Left end: Traditional Japanese Andon Desk Lantern (行灯) at x = 54..74, y = 224..264 (clear of Lv.6+ HQ wing banner!)
    lx, ly = 54, 224
    # Base shadow
    c.blend_rect(lx - 2, ly + 38, 24, 5, (18, 12, 8, 110))
    # Wooden stand base
    c.rect(lx, ly + 35, 20, 5, B_DEEP)
    c.rect(lx + 1, ly + 36, 18, 2, TABLE_HI)
    # Glowing washi paper shade
    c.rect(lx + 2, ly + 6, 16, 29, LAMP_EDGE)
    c.rect(lx + 4, ly + 8, 12, 25, LAMP_WARM)
    c.rect(lx + 6, ly + 12, 8, 16, LAMP_CORE)
    # Dark cedar Andon frame posts & crossbars
    c.rect(lx + 1, ly + 3, 18, 3, B_DEEP)
    c.rect(lx + 2, ly + 4, 16, 1, TABLE_HI)
    c.rect(lx + 1, ly + 6, 2, 30, B_DARK)
    c.rect(lx + 17, ly + 6, 2, 30, B_DARK)
    c.rect(lx + 2, ly + 19, 16, 2, B_DARK)
    # Carrying handle arch
    c.rect(lx + 5, ly, 10, 2, B_DARK)
    c.rect(lx + 5, ly, 2, 4, B_DARK)
    c.rect(lx + 13, ly, 2, 4, B_DARK)

    # 5b. Left-front beside lantern: Sumi inkstone (砚台) & brush
    c.rect(72, 272, 16, 10, LAC_DEEP)
    c.rect(73, 273, 14, 8, LAC_DARK)
    c.rect(75, 275, 10, 5, hex_rgba("141418"))
    c.rect(76, 276, 3, 1, LAC_HI)  # wet ink glint
    # Brush resting diagonally
    c.rect(62, 282, 22, 2, TABLE_SPEC)
    c.rect(84, 282, 4, 2, LAC_DEEP)

    # 5c. Right end: Brass carpenter's L-square (曲尺), vermilion hanko ink box (朱肉印盒) & wooden tallies
    # Brass L-square
    c.rect(274, 258, 24, 3, GOLD_DARK)
    c.rect(275, 258, 22, 1, GOLD_HI)
    c.rect(295, 258, 3, 20, GOLD_DARK)
    c.rect(296, 259, 1, 18, GOLD_HI)
    # Round lacquer cinnabar hanko seal box (朱肉印盒)
    c.blend_rect(276, 279, 14, 4, (16, 10, 6, 100))
    c.rect(277, 272, 12, 8, LAC_DEEP)
    c.rect(278, 273, 10, 6, LAC_MID)
    c.rect(279, 274, 8, 4, VERM_MID)
    c.rect(280, 274, 4, 2, VERM_HI)
    # Small wooden hanko stamp standing beside it
    c.rect(268, 270, 5, 10, TABLE_DARK)
    c.rect(269, 270, 3, 9, TABLE_SPEC)
    c.rect(268, 278, 5, 2, VERM_DARK)


def build_main_hall_interior() -> Canvas:
    c = Canvas(W, H)
    # 1. Warm stucco lime plaster wall across upper room
    ci.draw_plaster_wall(c, 0, 42, 326, 128, seed=55)
    # 2. Coffered cedar ceiling & tie-beam
    draw_coffered_ceiling(c)
    # 3. Wainscoting, right Tokonoma alcove, structural pillars & celadon vase
    draw_wainscot_and_tokonoma(c)
    # 4. Wide Shoin Kumiko window with transparent sky cutout
    draw_shoin_window(c)
    # 5. Woven tatami floor with indigo brocade borders
    draw_tatami_floor(c)
    # 6. Center-left grand cedar architect's drafting table & craft props
    draw_architect_drafting_table(c)
    return c


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    canvas = build_main_hall_interior()
    out_path = OUT_DIR / "main_hall_interior.png"
    canvas.img.save(out_path)
    print(f"Generated {out_path} ({W}x{H})")


if __name__ == "__main__":
    main()
