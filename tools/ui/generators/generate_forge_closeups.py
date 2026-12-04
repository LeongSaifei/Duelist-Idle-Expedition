#!/usr/bin/env python3
"""Offline high-craft 560x350 close-up pixel art generator for the 4 Forge Workshop stations.

Generates 4 crisp nearest-neighbor PNG tabletops under assets/forge/:
  - closeup_smelt.png         (Tatara furnace, bamboo material baskets, box bellows, ingot molds)
  - closeup_inscriptions.png  (Dark-lacquer blade rack, cast-iron anvil, salvage hearth, crest rail)
  - closeup_doctrines.png     (Edo walnut workbench, unrolled linen/washi scroll, inkstone & seal box)
  - closeup_oils.png          (Cedar apothecary shelf, hammered copper cauldron, firebox & banner rack)
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

from generate_forge_art import (
    W, H, hx, lerp_c, shade, h2, bayer, blend_px, fill_rect,
)

ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = ROOT / "assets/forge/closeup"

# Shared Japanese smithy material palette
INK = hx("170f0b")
DARK_WOOD = hx("2b1b12")
WALNUT_DK = hx("362216")
WALNUT = hx("4d311f")
WALNUT_HI = hx("6b472d")
CEDAR_DK = hx("593a24")
CEDAR = hx("7a5233")
CEDAR_HI = hx("a3734b")
PLASTER = hx("cfc2a7")
PLASTER_SH = hx("a6977d")
BRICK_DK = hx("5e281d")
BRICK = hx("8c3c2a")
BRICK_HI = hx("b5553a")
MORTAR = hx("4a382c")
STONE_DK = hx("322f2c")
STONE = hx("47433e")
STONE_HI = hx("635d55")
IRON_DK = hx("1f1e21")
IRON = hx("38373d")
IRON_HI = hx("62636e")
IRON_SPEC = hx("9699a8")
COPPER_DK = hx("6e311c")
COPPER = hx("ab5430")
COPPER_HI = hx("db824d")
COPPER_SPEC = hx("f7bd83")
GOLD_DK = hx("7d5b24")
GOLD = hx("ba8d3c")
GOLD_HI = hx("ebca75")
WASHI = hx("f2e8d2")
WASHI_MID = hx("e4d6b8")
WASHI_SH = hx("c9b796")
SEAL = hx("a83223")
SEAL_HI = hx("cf4d38")
INDIGO_DK = hx("1d2b3d")
INDIGO = hx("2e4461")
INDIGO_HI = hx("4b6a91")
BAMBOO_DK = hx("6e5432")
BAMBOO = hx("9c7b49")
BAMBOO_HI = hx("c9a76b")


def wood_plank_rect(px, x: int, y: int, rw: int, rh: int, base: tuple, dark: tuple, hi: tuple, seed: int = 1, horiz: bool = True) -> None:
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(W, x + rw), min(H, y + rh)
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            t_grad = (yy - y0) / max(1.0, rh - 1.0) if horiz else (xx - x0) / max(1.0, rw - 1.0)
            wave = math.sin((xx * 0.08 + yy * 0.55) if horiz else (yy * 0.08 + xx * 0.55)) * 0.5 + 0.5
            grain = h2(xx // (4 if horiz else 1), yy // (1 if horiz else 4), seed)
            mix_v = 0.5 * wave + 0.5 * grain
            col = lerp_c(dark, base, 0.35 + 0.65 * mix_v)
            if (horiz and yy == y0) or (not horiz and xx == x0):
                col = lerp_c(col, hi, 0.45)
            elif (horiz and yy == y1 - 1) or (not horiz and xx == x1 - 1):
                col = lerp_c(col, INK, 0.42)
            elif t_grad < 0.25 and mix_v > 0.72:
                col = lerp_c(col, hi, 0.22)
            px[xx, yy] = col


def stone_surface(px, x: int, y: int, rw: int, rh: int, seed: int = 7) -> None:
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(W, x + rw), min(H, y + rh)
    for yy in range(y0, y1):
        for xx in range(x0, x1):
            n = h2(xx // 2, yy // 2, seed)
            speck = h2(xx, yy, seed + 13)
            depth = (yy - y0) / max(1.0, rh - 1.0)
            c = lerp_c(STONE, STONE_DK, depth * 0.55 + (0.35 if n < 0.35 else 0.0))
            if speck > 0.88:
                c = lerp_c(c, STONE_HI, 0.42)
            elif speck < 0.10:
                c = lerp_c(c, INK, 0.35)
            px[xx, yy] = c


def soft_ao(px, x: int, y: int, rw: int, rh: int, alpha: int = 110) -> None:
    for i in range(4):
        a = int(alpha * (1.0 - i / 4.0))
        fill_rect(px, x - i, y - i, rw + i * 2, rh + i * 2, (12, 7, 4, a // 3))


def draw_rivet(px, cx: int, cy: int, brass: bool = True) -> None:
    c_dk = GOLD_DK if brass else IRON_DK
    c_md = GOLD if brass else IRON
    c_hi = GOLD_HI if brass else IRON_SPEC
    fill_rect(px, cx - 2, cy - 2, 4, 4, c_dk)
    fill_rect(px, cx - 1, cy - 1, 2, 2, c_md)
    blend_px(px, cx - 1, cy - 1, c_hi)


def draw_vignette_frame(px, top_beam_h: int = 24) -> None:
    # Dark cedar rafters framing the top eave (where receding icon plaques hang!)
    wood_plank_rect(px, 0, 0, W, top_beam_h, WALNUT_DK, DARK_WOOD, WALNUT, seed=91, horiz=True)
    for bx in range(18, W, 62):
        wood_plank_rect(px, bx, 0, 12, top_beam_h + 4, DARK_WOOD, INK, WALNUT, seed=bx, horiz=False)
    fill_rect(px, 0, top_beam_h, W, 3, (12, 7, 4, 150))
    fill_rect(px, 0, top_beam_h + 3, W, 3, (12, 7, 4, 70))
    # Subtle side timber vignette pillars
    for sx in (0, W - 8):
        wood_plank_rect(px, sx, 0, 8, H, DARK_WOOD, INK, WALNUT_DK, seed=sx + 5, horiz=False)
    # Soft bottom edge shadow
    fill_rect(px, 0, H - 5, W, 5, (10, 6, 3, 140))


def draw_brick_wall(px, x: int, y: int, rw: int, rh: int, seed: int = 31) -> None:
    fill_rect(px, x, y, rw, rh, MORTAR)
    bh = 10
    bw = 22
    row = 0
    for yy in range(y, y + rh, bh):
        off = (bw // 2) if (row % 2 == 1) else 0
        for xx in range(x - off, x + rw, bw):
            bx0 = max(x, xx + 1)
            by0 = max(y, yy + 1)
            bx1 = min(x + rw, xx + bw - 1)
            by1 = min(y + rh, yy + bh - 1)
            if bx1 <= bx0 or by1 <= by0:
                continue
            v = h2(xx, yy, seed)
            base = lerp_c(BRICK_DK, BRICK_HI, 0.25 + v * 0.65)
            fill_rect(px, bx0, by0, bx1 - bx0, by1 - by0, base)
            fill_rect(px, bx0, by0, bx1 - bx0, 1, lerp_c(base, BRICK_HI, 0.35))
            fill_rect(px, bx0, by1 - 1, bx1 - bx0, 1, lerp_c(base, INK, 0.38))
        row += 1


def draw_bamboo_basket(px, x: int, y: int, rw: int, rh: int, seed: int) -> None:
    # Cast shadow
    fill_rect(px, x + 2, y + 3, rw, rh, (10, 6, 3, 130))
    # Outer woven bamboo shell
    for yy in range(y, y + rh):
        for xx in range(x, x + rw):
            weave = ((xx // 4 + yy // 3) % 2)
            col = lerp_c(BAMBOO_DK, BAMBOO, 0.35 + 0.5 * weave)
            if yy < y + 4:
                col = lerp_c(BAMBOO, BAMBOO_HI, 0.55 if yy == y + 1 else 0.25)
            elif yy >= y + rh - 3:
                col = lerp_c(BAMBOO_DK, INK, 0.42)
            if xx < x + 3 or xx >= x + rw - 3:
                col = lerp_c(col, BAMBOO_DK, 0.45)
            px[xx, yy] = col
    # Recessed dark basket interior
    fill_rect(px, x + 5, y + 5, rw - 10, rh - 10, hx("21150e"))
    fill_rect(px, x + 5, y + 5, rw - 10, 3, (10, 5, 2, 160))
    fill_rect(px, x + 6, y + rh - 6, rw - 12, 1, (190, 152, 96, 55))


def draw_iron_mold(px, x: int, y: int, rw: int, rh: int) -> None:
    fill_rect(px, x + 2, y + 3, rw, rh, (10, 6, 3, 145))
    fill_rect(px, x, y, rw, rh, IRON_DK)
    fill_rect(px, x + 1, y + 1, rw - 2, rh - 2, IRON)
    fill_rect(px, x + 2, y + 1, rw - 4, 2, IRON_HI)
    fill_rect(px, x + 2, y + rh - 2, rw - 4, 1, INK)
    # Recessed ingot cavity
    fill_rect(px, x + 6, y + 6, rw - 12, rh - 12, hx("17161a"))
    fill_rect(px, x + 6, y + 6, rw - 12, 3, (8, 7, 10, 175))
    fill_rect(px, x + 7, y + rh - 7, rw - 14, 1, (150, 155, 172, 65))
    # Corner foundry lugs
    draw_rivet(px, x + 4, y + 4, brass=False)
    draw_rivet(px, x + rw - 4, y + 4, brass=False)


# ── 1. 材料熔炉特写台 (closeup_smelt.png) ─────────────────────────────────────
def build_closeup_smelt() -> Image.Image:
    img = Image.new("RGBA", (W, H), DARK_WOOD)
    px = img.load()

    # Smoked plaster & dark timber backwall with subtle warm hearth bounce near center
    for yy in range(24, 176):
        for xx in range(0, W):
            v = h2(xx // 3, yy // 3, 11)
            fine = h2(xx, yy, 17)
            c = lerp_c(hx("3d3126"), hx("261c14"), (yy - 24) / 152.0 * 0.55 + v * 0.25)
            # Subtle soot shadow near upper ceiling rafters & furnace chimney
            if yy < 54:
                c = lerp_c(c, INK, (54 - yy) / 30.0 * 0.30)
            if fine > 0.92:
                c = lerp_c(c, hx("544334"), 0.22)
            px[xx, yy] = c
    # Stone hearth bench deck (y=172..350) with warm forge-heat reflection near center
    stone_surface(px, 0, 172, W, H - 172, seed=19)
    fill_rect(px, 0, 172, W, 3, STONE_HI)
    fill_rect(px, 0, 175, W, 5, (14, 10, 8, 135))
    # Flagstone joints on deck
    for jx in (188, 372):
        fill_rect(px, jx, 174, 2, H - 174, (18, 14, 12, 150))
        fill_rect(px, jx + 2, 174, 1, H - 174, (110, 102, 92, 42))
    for jy in (254, 304):
        fill_rect(px, 190, jy, 182, 1, (18, 14, 12, 95))

    # Left wooden shelf backing for 6 woven bamboo material baskets (x=14..182, y=64..272)
    wood_plank_rect(px, 14, 62, 168, 212, WALNUT_DK, DARK_WOOD, WALNUT, seed=21, horiz=False)
    for row_y in (76, 140, 204):
        wood_plank_rect(px, 16, row_y + 52, 164, 7, CEDAR, CEDAR_DK, CEDAR_HI, seed=row_y, horiz=True)
        for col_x in (22, 102):
            draw_bamboo_basket(px, col_x, row_y, 74, 52, seed=row_y + col_x)

    # Central Red-Brick Tatara Furnace (x=196..364, y=34..206)
    soft_ao(px, 200, 42, 160, 164, 130)
    draw_brick_wall(px, 204, 38, 152, 166, seed=41)
    # Tapered brick chimney hood at top
    draw_brick_wall(px, 224, 20, 112, 22, seed=43)
    # Iron lintel bands & rivets
    for ly in (38, 86, 198):
        fill_rect(px, 200, ly, 160, 6, IRON_DK)
        fill_rect(px, 202, ly + 1, 156, 3, IRON)
        fill_rect(px, 202, ly + 1, 156, 1, IRON_HI)
        for rx in (210, 250, 310, 350):
            draw_rivet(px, rx, ly + 3, brass=True)
    # Shimenawa twisted straw rope across furnace forehead
    for sx in range(214, 346):
        sy = 72 + int(math.sin((sx - 214) / 132.0 * math.pi) * 6.0)
        twist = ((sx // 4) % 2)
        c = BAMBOO_HI if twist == 0 else BAMBOO
        fill_rect(px, sx, sy, 2, 5, BAMBOO_DK)
        fill_rect(px, sx, sy, 2, 3, c)
    # 3 white shide paper zigzags
    for px_sh in (244, 280, 316):
        fill_rect(px, px_sh - 2, 79, 5, 6, WASHI)
        fill_rect(px, px_sh - 1, 85, 5, 5, WASHI_MID)

    # Arched Hearth Cavity with Glowing Charcoal & Roaring Fire Core (x=232..328, y=104..192)
    fill_rect(px, 228, 100, 104, 96, INK)
    for yy in range(104, 192):
        for xx in range(232, 328):
            dx = (xx - 280) / 48.0
            dy = (yy - 166) / 56.0
            if yy < 126 and dx * dx + ((126 - yy) / 22.0) ** 2 > 1.05:
                px[xx, yy] = BRICK_DK
                continue
            dist = math.sqrt(dx * dx * 0.85 + dy * dy)
            flame = max(0.0, 1.0 - dist + math.sin(xx * 0.24) * 0.12 - max(0.0, (148 - yy) / 58.0) * 0.35)
            dith = bayer(xx, yy) * 0.14
            v = flame + dith
            if v > 0.86:
                c = hx("fff4c2")
            elif v > 0.65:
                c = hx("ffbe4f")
            elif v > 0.42:
                c = hx("eb6a24")
            elif v > 0.20:
                c = hx("962916")
            else:
                c = hx("2b120d")
            px[xx, yy] = c
    # Charcoal heap & iron grate bars in hearth
    for gx in range(240, 322, 16):
        fill_rect(px, gx, 104, 3, 86, IRON_DK)
        fill_rect(px, gx + 1, 104, 1, 86, IRON)

    # Carved Stone Molten Channel connecting furnace tap-hole to right ingot rack (x=326..396, y=154..176)
    fill_rect(px, 326, 156, 68, 22, STONE_DK)
    fill_rect(px, 326, 154, 68, 4, STONE_HI)
    fill_rect(px, 326, 174, 68, 4, INK)
    # Recessed molten trough inside stone channel
    fill_rect(px, 328, 160, 64, 12, hx("29140e"))
    fill_rect(px, 328, 163, 64, 6, hx("6e2614"))

    # Lower-Center Wooden Box Bellows ("ふいご", x=204..346, y=214..270)
    soft_ao(px, 204, 214, 142, 56, 130)
    wood_plank_rect(px, 204, 214, 142, 56, CEDAR, CEDAR_DK, CEDAR_HI, seed=55, horiz=True)
    # Iron corner straps & brass air pipe feeding into furnace base
    fill_rect(px, 210, 204, 16, 12, IRON_DK)
    fill_rect(px, 212, 204, 12, 12, IRON)
    fill_rect(px, 214, 204, 4, 12, IRON_HI)
    for sx in (204, 336):
        fill_rect(px, sx, 214, 10, 56, IRON_DK)
        fill_rect(px, sx + 2, 216, 6, 52, IRON)
        draw_rivet(px, sx + 5, 224, brass=True)
        draw_rivet(px, sx + 5, 260, brass=True)
    # Recessed piston slot on right face of bellows box (dynamic handle slides out from here!)
    fill_rect(px, 338, 232, 12, 20, INK)
    fill_rect(px, 340, 234, 8, 16, hx("24170f"))

    # Recessed cabinet for the custom batch controls.
    wood_plank_rect(px, 210, 274, 130, 22, WALNUT_DK, DARK_WOOD, WALNUT, seed=63, horiz=True)
    fill_rect(px, 214, 277, 122, 16, DARK_WOOD)

    # Brass Batch Slide Ruler recessed into stone bench below bellows (x=194..366, y=300..332)
    fill_rect(px, 194, 300, 172, 32, DARK_WOOD)
    wood_plank_rect(px, 196, 302, 168, 28, WALNUT_DK, DARK_WOOD, WALNUT, seed=61, horiz=True)
    fill_rect(px, 202, 314, 156, 4, INK)
    fill_rect(px, 202, 315, 156, 2, GOLD_DK)

    # Right Cast-Iron Ingot Mold Rack (x=378..546, y=62..274)
    wood_plank_rect(px, 378, 62, 168, 212, hx("2e2b2b"), hx("1d1b1c"), STONE, seed=71, horiz=False)
    for row_y in (76, 140, 204):
        fill_rect(px, 380, row_y + 52, 164, 6, IRON_DK)
        fill_rect(px, 380, row_y + 52, 164, 2, IRON_HI)
        for col_x in (384, 464):
            draw_iron_mold(px, col_x, row_y, 74, 52)

    # Cooling Quench Basin on bottom-right deck (x=400..526, y=286..332)
    fill_rect(px, 400, 286, 126, 44, STONE_DK)
    fill_rect(px, 402, 288, 122, 40, STONE)
    fill_rect(px, 408, 294, 110, 28, hx("1e2c36"))
    fill_rect(px, 412, 298, 102, 20, hx("2d4454"))
    fill_rect(px, 422, 302, 36, 2, hx("78a0b8"))
    fill_rect(px, 470, 308, 28, 2, hx("5e849c"))

    draw_vignette_frame(px)
    return img


# ── 2. 刀铭铁砧特写台 (closeup_inscriptions.png) ──────────────────────────────
def build_closeup_inscriptions() -> Image.Image:
    img = Image.new("RGBA", (W, H), DARK_WOOD)
    px = img.load()

    # Warm dark timber workshop wall (y=24..168)
    wood_plank_rect(px, 0, 24, W, 148, WALNUT_DK, DARK_WOOD, WALNUT, seed=101, horiz=False)
    # Heavy stone & timber anvil floor/bench (y=168..350)
    stone_surface(px, 0, 168, W, H - 168, seed=103)
    fill_rect(px, 0, 168, W, 3, STONE_HI)

    # Top Wide Dark-Lacquer Inscription Blade Rack (x=28..532, y=34..148)
    soft_ao(px, 28, 34, 504, 114, 130)
    wood_plank_rect(px, 28, 34, 504, 114, hx("21150e"), INK, WALNUT, seed=105, horiz=True)
    # Recessed velvet-dark display interior with subtle vertical wood grain & upper eaves shadow
    fill_rect(px, 36, 42, 488, 98, hx("170f0b"))
    for yy in range(42, 54):
        fill_rect(px, 36, yy, 488, 1, (10, 6, 4, int(120 * (1.0 - (yy - 42) / 12.0))))
    # Two subtle horizontal cedar crossbars (live hanging plaques render exact aligned brass pins!)
    for ry in (44, 136):
        wood_plank_rect(px, 32, ry, 496, 6, CEDAR, CEDAR_DK, CEDAR_HI, seed=ry, horiz=True)
    # Subtle brass end-mounts only at far ends of the cedar rail
    draw_rivet(px, 38, 47, brass=True)
    draw_rivet(px, 522, 47, brass=True)

    # Left: Smoldering Salvage Hearth Mouth (x=22..134, y=160..254)
    soft_ao(px, 22, 160, 112, 94, 120)
    draw_brick_wall(px, 24, 162, 108, 90, seed=111)
    fill_rect(px, 22, 160, 112, 5, IRON)
    fill_rect(px, 22, 160, 112, 2, IRON_HI)
    # Recessed glowing charcoal opening
    fill_rect(px, 38, 178, 80, 62, INK)
    for yy in range(182, 236):
        for xx in range(42, 114):
            dx = (xx - 78) / 36.0
            dy = (yy - 216) / 28.0
            d = math.sqrt(dx * dx + dy * dy)
            v = max(0.0, 1.0 - d) + bayer(xx, yy) * 0.16
            if v > 0.72:
                c = hx("ff8538")
            elif v > 0.45:
                c = hx("b8371c")
            elif v > 0.22:
                c = hx("591b10")
            else:
                c = hx("210d09")
            px[xx, yy] = c
    for gx in range(48, 110, 14):
        fill_rect(px, gx, 182, 2, 54, IRON_DK)

    # Center: Massive Cast-Iron Japanese Anvil on Banded Cedar Stump (x=156..404, y=156..262)
    # Banded cedar stump base (x=214..346, y=214..262)
    soft_ao(px, 214, 214, 132, 48, 140)
    wood_plank_rect(px, 214, 214, 132, 48, WALNUT, DARK_WOOD, WALNUT_HI, seed=121, horiz=False)
    for band_y in (224, 246):
        fill_rect(px, 212, band_y, 136, 5, IRON_DK)
        fill_rect(px, 214, band_y + 1, 132, 2, IRON_HI)
        for rx in (224, 260, 300, 336):
            draw_rivet(px, rx, band_y + 2, brass=False)

    # Anvil waist & foot (x=208..352, y=198..218)
    fill_rect(px, 208, 202, 144, 16, IRON_DK)
    fill_rect(px, 224, 196, 112, 20, IRON)
    fill_rect(px, 232, 198, 96, 4, IRON_HI)
    # Anvil main face & left tapered horn + right heel (x=162..394, y=166..200)
    # Left tapered horn (x=162..204)
    for xx in range(162, 206):
        frac = (xx - 162) / 44.0
        top_y = int(176 - frac * 10)
        bot_y = int(184 + frac * 14)
        fill_rect(px, xx, top_y, 1, bot_y - top_y, IRON)
        blend_px(px, xx, top_y, IRON_SPEC)
        blend_px(px, xx, top_y + 1, IRON_HI)
        blend_px(px, xx, bot_y - 1, IRON_DK)
    # Main broad anvil table (x=204..388, y=166..198)
    fill_rect(px, 204, 166, 184, 34, IRON_DK)
    fill_rect(px, 204, 166, 184, 28, IRON)
    # Gleaming hammered steel top face (y=166..176)
    for yy in range(166, 177):
        for xx in range(206, 386):
            n = h2(xx // 2, yy // 2, 131)
            c = lerp_c(IRON_HI, IRON_SPEC, 0.35 + n * 0.45 - (yy - 166) * 0.04)
            px[xx, yy] = c
    fill_rect(px, 206, 166, 180, 2, hx("c4c8d6"))
    # Hardy square hole on right heel
    fill_rect(px, 362, 170, 8, 5, INK)

    # Right: Wooden Water Quenching Bucket & Tongs (x=422..536, y=166..256)
    soft_ao(px, 424, 170, 108, 84, 120)
    wood_plank_rect(px, 426, 176, 104, 78, CEDAR, CEDAR_DK, CEDAR_HI, seed=141, horiz=False)
    for by in (192, 232):
        fill_rect(px, 424, by, 108, 5, IRON_DK)
        fill_rect(px, 426, by + 1, 104, 2, IRON_HI)
    # Dark water surface inside bucket top
    fill_rect(px, 434, 178, 88, 16, hx("1c2a33"))
    fill_rect(px, 438, 180, 80, 12, hx("2a4252"))
    fill_rect(px, 446, 183, 30, 2, hx("80abc2"))
    # Forging tongs resting diagonally against bucket rim
    for i in range(44):
        tx = 492 + i // 2
        ty = 156 + i
        fill_rect(px, tx, ty, 3, 2, IRON_DK)
        blend_px(px, tx + 1, ty, IRON_SPEC)

    # Bottom Polished Walnut Samurai Crest Rail with carved upper index lip for up to 50 heroes (x=20..540, y=262..342)
    soft_ao(px, 20, 262, 520, 80, 135)
    wood_plank_rect(px, 20, 262, 520, 80, WALNUT, DARK_WOOD, WALNUT_HI, seed=151, horiz=True)
    # Upper index header channel (y=266..280 -> 2x y=532..560)
    fill_rect(px, 26, 266, 508, 15, hx("1e130c"))
    fill_rect(px, 26, 281, 508, 1, (212, 168, 92, 72))
    # Main recessed dark-lacquer crest slot (y=283..336 -> 2x y=566..672)
    fill_rect(px, 26, 283, 508, 53, hx("170f0b"))
    fill_rect(px, 28, 283, 504, 2, (8, 5, 3, 175))
    fill_rect(px, 28, 334, 504, 2, (186, 141, 60, 72))
    draw_rivet(px, 24, 266, brass=True)
    draw_rivet(px, 536, 266, brass=True)
    draw_rivet(px, 24, 338, brass=True)
    draw_rivet(px, 536, 338, brass=True)

    draw_vignette_frame(px)
    return img


# ── 3. 工坊技艺案台特写 (closeup_doctrines.png) ───────────────────────────────
def build_closeup_doctrines() -> Image.Image:
    img = Image.new("RGBA", (W, H), WALNUT_DK)
    px = img.load()

    # Rich horizontal walnut craftsman desk surface across entire frame
    wood_plank_rect(px, 0, 24, W, H - 24, WALNUT, WALNUT_DK, WALNUT_HI, seed=201, horiz=True)
    # Subtle plank seam lines
    for sy in (98, 186, 274):
        fill_rect(px, 0, sy, W, 2, (16, 10, 6, 125))
        fill_rect(px, 0, sy + 2, W, 1, (140, 96, 58, 45))

    # Top-left sculpted bronze oil dish lamp clear of the blue scroll roller cap (x=8..32, y=34..66)
    fill_rect(px, 12, 54, 18, 8, (10, 6, 3, 120))
    fill_rect(px, 10, 48, 22, 10, GOLD_DK)
    fill_rect(px, 12, 50, 18, 6, GOLD)
    fill_rect(px, 14, 50, 14, 2, GOLD_HI)
    # Tapered warm wick flame (pixel-sculpted teardrop, no harsh yellow square!)
    fill_rect(px, 19, 44, 4, 5, hx("e87a24"))
    fill_rect(px, 20, 40, 2, 7, hx("ffd97d"))
    fill_rect(px, 20, 42, 2, 3, hx("fff6d6"))

    # Center Wide Unrolled Craft Scroll (x=42..518, y=50..292)
    soft_ao(px, 46, 54, 468, 238, 145)
    # Brocade silk border backing (indigo-gold Edo mount with woven diamond motif)
    fill_rect(px, 48, 54, 464, 234, INDIGO_DK)
    fill_rect(px, 50, 56, 460, 230, INDIGO)
    for bx in range(54, 506, 8):
        for by in (57, 281):
            px[bx, by] = GOLD_DK
            px[bx + 2, by + 1] = GOLD
            px[bx + 4, by] = GOLD_DK
    fill_rect(px, 52, 60, 456, 1, GOLD)
    fill_rect(px, 52, 280, 456, 1, GOLD_DK)

    # Warm handmade washi paper sheet inside scroll (x=58..502, y=62..280) with subtle kozo fibers & lamp warmth
    for yy in range(62, 280):
        for xx in range(58, 502):
            f = h2(xx // 2, yy // 2, 211)
            fiber = h2(xx // 5, yy, 223)
            edge = min(xx - 58, 501 - xx, yy - 62, 279 - yy)
            c = lerp_c(WASHI, WASHI_MID, f * 0.42)
            if fiber > 0.90:
                c = lerp_c(c, hx("fbf5e6"), 0.35)
            elif fiber < 0.06:
                c = lerp_c(c, WASHI_SH, 0.25)
            # Subtle warm oil-lamp glow bathing the top-left corner of the scroll
            ld = math.sqrt(((xx - 56) / 145.0) ** 2 + ((yy - 60) / 110.0) ** 2)
            if ld < 1.0:
                c = lerp_c(c, hx("fff0c8"), (1.0 - ld) * 0.22)
            # Subtle center folio fold crease at x=246 (2x x=492)
            cd = abs(xx - 246)
            if cd < 5:
                c = lerp_c(c, WASHI_SH, (1.0 - cd / 5.0) * 0.28)
            if edge < 7:
                c = lerp_c(c, WASHI_SH, (7 - edge) / 7.0 * 0.52)
            px[xx, yy] = c
    # Delicate double vermilion-and-gold Edo woodblock margin lines on scroll
    fill_rect(px, 65, 69, 430, 1, (168, 50, 35, 115))
    fill_rect(px, 65, 272, 430, 1, (168, 50, 35, 115))
    fill_rect(px, 65, 69, 1, 204, (168, 50, 35, 115))
    fill_rect(px, 494, 69, 1, 204, (168, 50, 35, 115))
    fill_rect(px, 68, 72, 424, 1, (186, 141, 60, 68))
    fill_rect(px, 68, 269, 424, 1, (186, 141, 60, 68))
    fill_rect(px, 68, 72, 1, 198, (186, 141, 60, 68))
    fill_rect(px, 491, 72, 1, 198, (186, 141, 60, 68))
    # Traditional Edo folded-manual center spine ("中缝鱼尾" at x=246)
    fill_rect(px, 245, 72, 1, 198, (168, 50, 35, 85))
    fill_rect(px, 247, 72, 1, 198, (186, 141, 60, 70))
    for fy in (86, 252):
        fill_rect(px, 243, fy, 7, 3, (168, 50, 35, 145))
        fill_rect(px, 244, fy + 3, 5, 2, (168, 50, 35, 120))
        fill_rect(px, 245, fy + 5, 3, 1, (168, 50, 35, 95))
    # Corner ornamental brass-vermilion fretwork dots inside scroll frame
    for cx, cy in ((71, 75), (487, 75), (71, 265), (487, 265)):
        fill_rect(px, cx, cy, 3, 3, (168, 50, 35, 120))
        px[cx + 1, cy + 1] = GOLD_HI

    # Left & Right Turned Cedar + Indigo-Cap Scroll Rollers (x=34..54 & x=506..526, y=42..300)
    for rx in (36, 506):
        fill_rect(px, rx + 2, 46, 18, 254, (10, 6, 3, 130))
        wood_plank_rect(px, rx, 52, 18, 238, CEDAR, CEDAR_DK, CEDAR_HI, seed=rx, horiz=False)
        # Top & bottom indigo lacquer roller caps with brass end-pins
        for cy in (42, 286):
            fill_rect(px, rx - 1, cy, 20, 14, INDIGO_DK)
            fill_rect(px, rx + 1, cy + 2, 16, 10, INDIGO)
            fill_rect(px, rx + 3, cy + 2, 4, 10, INDIGO_HI)
            fill_rect(px, rx + 7, cy + 5, 4, 4, GOLD_HI)

    # Bottom-Left Carved Slate Inkstone ("砚台", x=58..132, y=300..338) & Wolf-Hair Brush
    fill_rect(px, 60, 304, 72, 34, (10, 6, 3, 135))
    fill_rect(px, 58, 302, 72, 34, IRON_DK)
    fill_rect(px, 62, 305, 64, 28, STONE_DK)
    # Glossy black sumi ink pool
    fill_rect(px, 68, 308, 32, 20, hx("101114"))
    fill_rect(px, 72, 311, 14, 4, hx("3c424d"))
    # Bamboo brush resting across inkstone
    fill_rect(px, 120, 316, 98, 5, BAMBOO_DK)
    fill_rect(px, 120, 317, 98, 2, BAMBOO_HI)
    fill_rect(px, 104, 315, 16, 7, WASHI)
    fill_rect(px, 98, 317, 8, 4, hx("1a1817"))

    # Bottom-Center Brass Paperweight Bar (x=232..362, y=312..330)
    fill_rect(px, 234, 315, 128, 16, (10, 6, 3, 130))
    fill_rect(px, 232, 312, 128, 16, GOLD_DK)
    fill_rect(px, 234, 313, 124, 12, GOLD)
    fill_rect(px, 236, 314, 120, 3, GOLD_HI)
    draw_rivet(px, 244, 320, brass=True)
    draw_rivet(px, 348, 320, brass=True)

    # Bottom-Right Open Round Porcelain Vermilion Inkbox ("朱泥印盒", x=394..434, y=300..336) beside Seal Rest
    for yy in range(300, 336):
        for xx in range(394, 434):
            dx = (xx - 414) / 18.0
            dy = (yy - 318) / 15.0
            d = dx * dx + dy * dy
            if d <= 1.0:
                if d > 0.72:
                    px[xx, yy] = hx("f0ece4") if dy < 0 else hx("b8b1a4")
                elif d > 0.60:
                    px[xx, yy] = INDIGO
                else:
                    px[xx, yy] = lerp_c(SEAL, SEAL_HI, max(0.0, 0.5 - dy * 0.5))

    # Dedicated Carved Dark-Walnut Hanko Seal Rest ("印台", x=446..522, y=296..340) for the rectangular seal button
    soft_ao(px, 446, 298, 76, 42, 130)
    wood_plank_rect(px, 446, 296, 76, 42, WALNUT_DK, DARK_WOOD, WALNUT, seed=247, horiz=True)
    fill_rect(px, 450, 300, 68, 34, hx("1c120b"))
    fill_rect(px, 450, 300, 68, 2, (8, 5, 3, 185))
    fill_rect(px, 450, 332, 68, 2, (186, 141, 60, 75))
    draw_rivet(px, 450, 300, brass=True)
    draw_rivet(px, 518, 300, brass=True)
    draw_rivet(px, 450, 334, brass=True)
    draw_rivet(px, 518, 334, brass=True)

    draw_vignette_frame(px)
    return img


# ── 4. 战备药油铜釜特写台 (closeup_oils.png) ──────────────────────────────────
def build_closeup_oils() -> Image.Image:
    img = Image.new("RGBA", (W, H), DARK_WOOD)
    px = img.load()

    # Warm dark cedar apothecary wall (y=24..168)
    wood_plank_rect(px, 0, 24, W, 146, WALNUT_DK, DARK_WOOD, WALNUT, seed=301, horiz=False)
    # Stone & cedar alchemy bench top (y=168..350)
    wood_plank_rect(px, 0, 168, W, H - 168, hx("3d271a"), DARK_WOOD, WALNUT, seed=303, horiz=True)
    fill_rect(px, 0, 168, W, 3, CEDAR_HI)

    # Hanging dried herb bundles on far left & right timber posts
    for hx_pos in (24, 524):
        fill_rect(px, hx_pos + 4, 28, 2, 24, BAMBOO)
        for j in range(3):
            ox = hx_pos + j * 4
            fill_rect(px, ox, 46 + j * 2, 4, 24, hx("476643") if j != 1 else hx("618257"))
            fill_rect(px, ox + 1, 52 + j * 2, 2, 14, hx("8aa876"))

    # Upper Recessed Apothecary Shelf Bay for 4 Glazed Ceramic Oil Bottles (x=54..506, y=34..136)
    soft_ao(px, 54, 34, 452, 102, 130)
    fill_rect(px, 54, 34, 452, 102, hx("1f140d"))
    wood_plank_rect(px, 58, 38, 444, 78, hx("291b12"), hx("1a110b"), WALNUT_DK, seed=309, horiz=True)
    # 3 vertical cedar dividers creating 4 cozy apothecary cubbies
    for dx in (167, 279, 391):
        wood_plank_rect(px, dx, 36, 6, 80, CEDAR_DK, DARK_WOOD, CEDAR, seed=dx, horiz=False)
    # Thick beveled cedar shelf plank (y=114..134)
    wood_plank_rect(px, 48, 114, 464, 18, CEDAR, CEDAR_DK, CEDAR_HI, seed=311, horiz=True)
    fill_rect(px, 50, 132, 460, 5, (10, 6, 3, 145))

    # Left Tabletop Prop: Wooden Mortar & Pestle ("药臼", x=56..134, y=184..246)
    fill_rect(px, 68, 206, 52, 36, (10, 6, 3, 125))
    wood_plank_rect(px, 66, 202, 52, 36, CEDAR, CEDAR_DK, CEDAR_HI, seed=321, horiz=True)
    fill_rect(px, 72, 202, 40, 8, hx("24170f"))
    # Angled pestle
    for i in range(28):
        fill_rect(px, 94 + i // 2, 178 + i, 5, 3, BAMBOO)
        blend_px(px, 95 + i // 2, 178 + i, BAMBOO_HI)

    # Right Tabletop Prop: Bamboo Oil Ladle & Spice Jars (x=426..504, y=184..246)
    for jx, col_j in ((436, hx("6b4b38")), (468, hx("4d5f6e"))):
        fill_rect(px, jx, 204, 24, 34, INK)
        fill_rect(px, jx + 2, 206, 20, 30, col_j)
        fill_rect(px, jx + 4, 208, 5, 24, lerp_c(col_j, WASHI, 0.35))
        fill_rect(px, jx + 4, 198, 16, 6, BAMBOO)

    # Center: Hammered Red-Copper Cauldron ("红铜药釜", x=186..374, y=146..256)
    # Brick Firebox Cradle beneath cauldron (x=212..348, y=214..256)
    soft_ao(px, 210, 214, 140, 44, 135)
    draw_brick_wall(px, 214, 216, 132, 40, seed=331)
    # Firebox glowing hearth vent (interactive fuel-door sits right here!)
    fill_rect(px, 242, 224, 76, 26, INK)
    for yy in range(226, 248):
        for xx in range(244, 316):
            dx = (xx - 280) / 36.0
            dy = (yy - 240) / 16.0
            v = max(0.0, 1.0 - math.sqrt(dx * dx + dy * dy)) + bayer(xx, yy) * 0.14
            px[xx, yy] = hx("ffca66") if v > 0.72 else (hx("eb6826") if v > 0.42 else hx("732112"))
    # Iron firebox frame
    fill_rect(px, 240, 222, 80, 3, IRON_HI)
    fill_rect(px, 240, 248, 80, 3, IRON_DK)

    # Copper Cauldron Body (wide hammered curved bowl, x=192..368, y=156..226)
    for yy in range(158, 226):
        t_y = (yy - 158) / 68.0
        half_w = int(86.0 - (t_y * t_y) * 20.0)
        x0 = 280 - half_w
        x1 = 280 + half_w
        for xx in range(x0, x1):
            nx = (xx - 280) / max(1.0, float(half_w))
            ham = h2(xx // 4, yy // 4, 341)
            # Specular highlight on left-center curve, warm copper bounce on lower rim
            lit = max(0.0, 1.0 - abs(nx + 0.34) * 1.45)
            c = lerp_c(COPPER_DK, COPPER, 0.35 + (1.0 - abs(nx)) * 0.50 + ham * 0.14)
            if lit > 0.55:
                c = lerp_c(c, COPPER_HI, (lit - 0.55) * 1.6)
            if lit > 0.82 and t_y < 0.65:
                c = lerp_c(c, COPPER_SPEC, 0.55)
            if t_y > 0.78:
                c = lerp_c(c, hx("ff7a33"), (t_y - 0.78) * 1.5)
            if xx <= x0 + 1 or xx >= x1 - 2 or yy >= 224:
                c = INK
            px[xx, yy] = c
    # Brass side carrying rings
    for rx in (184, 366):
        fill_rect(px, rx, 174, 10, 16, GOLD_DK)
        fill_rect(px, rx + 2, 176, 6, 12, GOLD)
        fill_rect(px, rx + 4, 178, 2, 8, DARK_WOOD)
    # Elliptical Copper Rim & Dark Liquid Cavity (live colored soup rendered in Godot!)
    for yy in range(146, 184):
        for xx in range(192, 368):
            dx = (xx - 280) / 86.0
            dy = (yy - 165) / 18.0
            d = dx * dx + dy * dy
            if 0.74 <= d <= 1.04:
                c = COPPER_SPEC if dy < -0.2 else (COPPER_HI if dy < 0.3 else COPPER_DK)
                if d > 0.96:
                    c = INK
                px[xx, yy] = c
            elif d < 0.74:
                px[xx, yy] = hx("21120e")

    # Bottom Twin War-Banner Stand ("双队军旗座", x=44..516, y=264..338)
    soft_ao(px, 44, 264, 472, 74, 130)
    wood_plank_rect(px, 44, 264, 472, 74, WALNUT, DARK_WOOD, WALNUT_HI, seed=351, horiz=True)
    # Left slot (Team 1) & Right slot (Team 2) recessed velvet trays
    fill_rect(px, 54, 272, 218, 58, hx("241612"))
    fill_rect(px, 288, 272, 218, 58, hx("161d26"))
    draw_rivet(px, 280, 278, brass=True)
    draw_rivet(px, 280, 322, brass=True)

    draw_vignette_frame(px)
    return img


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_closeup_smelt().save(OUT_DIR / "closeup_smelt.png")
    build_closeup_inscriptions().save(OUT_DIR / "closeup_inscriptions.png")
    build_closeup_doctrines().save(OUT_DIR / "closeup_doctrines.png")
    build_closeup_oils().save(OUT_DIR / "closeup_oils.png")
    print("FORGE CLOSEUP ART GENERATED in", OUT_DIR)


if __name__ == "__main__":
    main()
