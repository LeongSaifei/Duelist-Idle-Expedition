#!/usr/bin/env python3
"""Offline handcrafted 2x pixel-art generator for ShopCloseupStage fixtures & props.

Generates crisp 2x integer pixel art matching assets/shop/interior/yorozuya_base.png (560x350 -> 1120x700)
into assets/shop/closeup/*.png using pure Python stdlib (zlib + struct), deterministic seeds.
"""
from pathlib import Path
import math, struct, zlib

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets/shop/closeup"


def hex_rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def clampi(v: int, lo: int = 0, hi: int = 255) -> int:
    return lo if v < lo else (hi if v > hi else v)


def mix_c(c1, c2, t: float):
    t = max(0.0, min(1.0, t))
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
        int(c1[3] + (c2[3] - c1[3]) * t),
    )


def shade(c, f: float):
    return (
        clampi(int(c[0] * f)),
        clampi(int(c[1] * f)),
        clampi(int(c[2] * f)),
        c[3],
    )


def h2d(x: int, y: int, seed: int = 17) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def bayer2(x: int, y: int) -> float:
    return ((0, 2), (3, 1))[y & 1][x & 1] / 4.0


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
        if a <= 0:
            return
        idx = (y * self.w + x) * 4
        if a >= 255:
            self.buf[idx] = r
            self.buf[idx + 1] = g
            self.buf[idx + 2] = b
            self.buf[idx + 3] = 255
        else:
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

    def rect(self, x: int, y: int, w: int, h: int, col):
        for py in range(max(0, y), min(self.h, y + h)):
            for px in range(max(0, x), min(self.w, x + w)):
                self.px(px, py, col)

    def hline(self, x: int, y: int, length: int, col):
        for px in range(max(0, x), min(self.w, x + length)):
            self.px(px, y, col)

    def vline(self, x: int, y: int, length: int, col):
        for py in range(max(0, y), min(self.h, y + length)):
            self.px(x, py, col)

    def frame(self, x: int, y: int, w: int, h: int, col):
        self.hline(x, y, w, col)
        self.hline(x, y + h - 1, w, col)
        self.vline(x, y, h, col)
        self.vline(x + w - 1, y, h, col)

    def circle(self, cx: float, cy: float, r: float, col):
        r2 = r * r
        for py in range(max(0, int(cy - r - 1)), min(self.h, int(cy + r + 2))):
            for px in range(max(0, int(cx - r - 1)), min(self.w, int(cx + r + 2))):
                if (px - cx) ** 2 + (py - cy) ** 2 <= r2:
                    self.px(px, py, col)

    def fill_wood(self, x: int, y: int, w: int, h: int, c_dark, c_mid, c_hi, horizontal=True, seed=19, knots=None):
        """Hand-crafted pixel woodgrain with plank variation and subtle knots."""
        knots = knots or []
        for py in range(max(0, y), min(self.h, y + h)):
            for px in range(max(0, x), min(self.w, x + w)):
                lx = px - x
                ly = py - y
                u = (lx * 0.045) if horizontal else (ly * 0.045)
                v = (ly * 0.42) if horizontal else (lx * 0.42)
                wave = math.sin(v + math.sin(u * 1.1 + seed) * 0.72)
                for kx, ky, kr in knots:
                    d = math.hypot((lx - kx) * (0.45 if horizontal else 1.0), (ly - ky) * (1.0 if horizontal else 0.45))
                    if d < kr:
                        wave -= (1.0 - d / kr) * 1.6 * math.cos(d * 1.2)
                grain = 0.5 + 0.24 * wave + (h2d(px, py, seed) - 0.5) * 0.20
                # Quantized pixel wood bands
                if grain < 0.34:
                    col = mix_c(c_dark, c_mid, grain / 0.34)
                elif grain < 0.72:
                    col = mix_c(c_mid, c_hi, (grain - 0.34) / 0.38 * 0.65)
                else:
                    col = c_hi
                self.px(px, py, col)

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
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
        path.write_bytes(png)


def draw_brass_corner(cv: Canvas, x: int, y: int, sx: int, sy: int):
    """Draw a tiny hammered antique brass L-bracket with corner pin."""
    b_dk = hex_rgba("704e1e")
    b_md = hex_rgba("bd8f3e")
    b_hi = hex_rgba("f6dc8d")
    for i in range(6):
        cv.px(x + sx * i, y, b_md)
        cv.px(x + sx * i, y + sy, b_dk)
        cv.px(x, y + sy * i, b_md)
        cv.px(x + sx, y + sy * i, b_dk)
    cv.px(x, y, b_hi)
    cv.px(x + sx, y, b_hi)
    cv.px(x, y + sy, b_hi)
    cv.px(x + sx * 4, y, b_hi)
    cv.px(x, y + sy * 4, b_hi)


## 1. Foreground Cedar Merchant Counter (560 x 108 -> 1120 x 216 at y=484)
def gen_counter():
    cv = Canvas(560, 108)
    # Top shadow lip fading into scene
    for dy in range(4):
        cv.hline(0, dy, 560, (12, 7, 4, 24 + dy * 28))

    # Top surface plank strip (y=4..17): warm sunlit cedar bevel
    cv.fill_wood(0, 4, 560, 14, hex_rgba("3c2618"), hex_rgba("523622"), hex_rgba("69472e"), True, seed=31,
                 knots=[(95, 9, 7), (310, 10, 6), (470, 8, 8)])
    # Sunlit front edge & antique brass inlay wire
    cv.hline(0, 4, 560, hex_rgba("cfa86a", 195))
    cv.hline(0, 5, 560, hex_rgba("8f683d", 180))
    cv.hline(0, 16, 560, hex_rgba("1f120a"))
    cv.hline(0, 17, 560, hex_rgba("593b25"))

    # Main counter desktop body (y=18..108) with 3 wide horizontal keyaki planks
    plank_ys = [18, 46, 76, 108]
    for i in range(3):
        y0, y1 = plank_ys[i], plank_ys[i + 1]
        cv.fill_wood(0, y0, 560, y1 - y0, hex_rgba("2c1c12"), hex_rgba("3f291b"), hex_rgba("533725"), True,
                     seed=41 + i * 17, knots=[(140 + i * 110, (y1 - y0) // 2, 8), (420 - i * 80, 12, 7)])
        if i > 0:
            cv.hline(0, y0, 560, hex_rgba("1b1009", 210))
            cv.hline(0, y0 + 1, 560, hex_rgba("6c4c2f", 95))

    # Subtle vertical joint pegs along top edge & lower depth darkening
    for bx in range(40, 560, 120):
        cv.rect(bx, 6, 3, 2, hex_rgba("c9a255", 160))
        cv.px(bx, 6, hex_rgba("fae39e", 190))
    for py in range(74, 108):
        a = int(((py - 74) / 34.0) ** 1.5 * 92)
        cv.hline(0, py, 560, (12, 7, 4, a))

    # Cozy miniature Edo brass tabletop candlestick / oil saucer on far-left counter edge (x=22..38, y=20..44)
    cx, cy = 28, 34
    # Warm cast pool on cedar
    for py in range(cy - 14, cy + 16):
        for px in range(cx - 18, cx + 18):
            d = math.hypot((px - cx) * 0.9, (py - cy) * 1.1)
            if d < 16.0:
                cv.px(px, py, (255, 198, 105, int((1.0 - d / 16.0) ** 2 * 56)))
    # Saucer base
    cv.rect(cx - 8, cy + 5, 16, 3, hex_rgba("2b1b0c"))
    cv.rect(cx - 7, cy + 4, 14, 3, hex_rgba("966d28"))
    cv.hline(cx - 6, cy + 4, 12, hex_rgba("e6bd62"))
    # Handle ring
    cv.frame(cx + 6, cy + 2, 4, 4, hex_rgba("c2943c"))
    # Beeswax taper candle
    cv.rect(cx - 2, cy - 5, 4, 10, hex_rgba("ede0c0"))
    cv.vline(cx - 2, cy - 5, 10, hex_rgba("fff7e3"))
    cv.vline(cx + 1, cy - 5, 10, hex_rgba("bfa982"))
    # Flame tear
    cv.rect(cx - 1, cy - 9, 2, 4, hex_rgba("ffae3b"))
    cv.px(cx, cy - 10, hex_rgba("ffe37a"))
    cv.px(cx - 1, cy - 7, hex_rgba("fff6cc"))

    cv.save_png(OUT_DIR / "closeup_counter.png")


## 2. Daily Crimson-Felt Stall (398 x 196 -> 796 x 392)
def gen_daily_stall():
    w, h = 398, 196
    cv = Canvas(w, h)
    # Soft outer drop shadow
    cv.rect(3, 4, w - 3, h - 4, (14, 6, 4, 110))

    # Main crimson felt body (緋毛氈) with vertical drapery folds & subtle Asanoha diamond weave
    c_dk = hex_rgba("521612")
    c_md = hex_rgba("70221c")
    c_hi = hex_rgba("872d24")
    for py in range(2, h - 6):
        for px in range(2, w - 4):
            # Subtle vertical velvet drapery folds
            fold = math.sin(px * 0.14) * 0.22 + math.sin(px * 0.045 + 1.1) * 0.18
            # Subtle traditional diamond Jacquard weave
            dx = abs((px % 12) - 6)
            dy = abs((py % 12) - 6)
            weave = 0.14 if (dx + dy == 6 or dx + dy == 5) else 0.0
            noise = (h2d(px, py, 73) - 0.5) * 0.12
            # Warm center candlelight illumination & edge vignette
            nx = (px - w * 0.5) / (w * 0.5)
            ny = (py - h * 0.45) / (h * 0.55)
            light = max(0.0, 1.0 - (nx * nx * 0.45 + ny * ny * 0.35))
            v = max(0.0, min(1.0, 0.35 + light * 0.42 + fold * 0.25 + weave + noise))
            col = mix_c(c_dk, c_md, v / 0.55) if v < 0.55 else mix_c(c_md, c_hi, (v - 0.55) / 0.45)
            cv.px(px, py, col)

    # Top deep eave shadow beneath the bamboo noren rod
    for dy in range(28):
        a = int((1.0 - dy / 28.0) ** 1.6 * 130)
        cv.hline(2, 2 + dy, w - 6, (22, 8, 6, a))

    # Ornate gold brocade lower table runner trim (金襴縁)
    trim_y = h - 20
    cv.hline(2, trim_y - 1, w - 6, hex_rgba("380d0a"))
    cv.rect(2, trim_y, w - 6, 4, hex_rgba("b58738"))
    for px in range(4, w - 8, 6):
        cv.rect(px, trim_y + 1, 3, 2, hex_rgba("f5d682"))
        cv.px(px + 4, trim_y + 1, hex_rgba("80581d"))
    cv.hline(2, trim_y + 4, w - 6, hex_rgba("45120e"))
    # Deep crimson fringe skirt below trim
    cv.rect(2, trim_y + 5, w - 6, 9, hex_rgba("4c1511"))
    for px in range(4, w - 6, 3):
        cv.vline(px, trim_y + 5, 9, hex_rgba("3a0e0b"))
    cv.hline(2, h - 6, w - 6, hex_rgba("210806"))

    # Solid carved dark-cedar display ledge spanning beneath all 4 lacquer pedestals (y=116..132)
    lx, ly, lw, lh = 10, 116, w - 22, 14
    # Deep cast shadow below ledge on crimson felt
    for sy in range(10):
        cv.hline(lx + 2, ly + lh + sy, lw - 2, (24, 7, 5, int((1.0 - sy / 10.0) * 145)))
    # Carved wooden bracket supports under ledge
    for bx in [36, 140, 246, 348]:
        cv.fill_wood(bx, ly + lh, 12, 12, hex_rgba("26160d"), hex_rgba("3b2416"), hex_rgba("523420"), False, seed=bx)
        cv.rect(bx + 2, ly + lh + 2, 8, 2, hex_rgba("c29749", 140))
        cv.hline(bx, ly + lh + 11, 12, hex_rgba("180d07"))
    # Ledge timber plank
    cv.fill_wood(lx, ly, lw, lh, hex_rgba("2d1b10"), hex_rgba("472d1c"), hex_rgba("634029"), True, seed=89,
                 knots=[(102, 6, 5), (294, 7, 6)])
    cv.hline(lx, ly, lw, hex_rgba("d9b26e", 215))
    cv.hline(lx, ly + 1, lw, hex_rgba("8f673c", 180))
    cv.hline(lx, ly + lh - 2, lw, hex_rgba("23140b"))
    cv.hline(lx, ly + lh - 1, lw, hex_rgba("160c06"))
    # Decorative brass studs along ledge front
    for sx in range(lx + 14, lx + lw - 10, 46):
        cv.rect(sx, ly + 6, 2, 2, hex_rgba("d9b05d"))
        cv.px(sx, ly + 6, hex_rgba("fff0b8"))

    # Subtle vertical wood side trim edges
    cv.vline(2, 2, h - 8, hex_rgba("a67f43", 120))
    cv.vline(w - 5, 2, h - 8, hex_rgba("300d0a", 180))

    cv.save_png(OUT_DIR / "closeup_daily_stall.png")


## 3. Full-Wall 3-Tier Carved Cedar Staples Cabinet (464 x 206 -> 928 x 412)
def gen_staples_cabinet():
    w, h = 464, 206
    cv = Canvas(w, h)
    # Outer frame shadow
    cv.rect(3, 4, w - 3, h - 4, (10, 6, 3, 120))

    # Outer thick walnut-cedar cabinet carcass
    cv.fill_wood(0, 0, w - 3, h - 3, hex_rgba("2a1a10"), hex_rgba("422a1b"), hex_rgba("5c3c27"), True, seed=101)
    cv.hline(1, 0, w - 5, hex_rgba("d8b26e", 185))
    cv.hline(1, 1, w - 5, hex_rgba("8c6438", 160))
    cv.hline(0, h - 4, w - 3, hex_rgba("1a0f08"))

    # Deep dark mahogany plank interior backwall (x=8..w-11, y=8..h-11)
    ix, iy, iw, ih = 8, 8, w - 19, h - 19
    cv.fill_wood(ix, iy, iw, ih, hex_rgba("1b110b"), hex_rgba("261810"), hex_rgba("332116"), False, seed=113)
    # Vertical backwall board tongue-and-groove seams
    for px in range(ix + 24, ix + iw - 12, 28):
        cv.vline(px, iy, ih, hex_rgba("120a06", 190))
        cv.vline(px + 1, iy, ih, hex_rgba("3c2618", 95))

    # Side shadow gradients inside cabinet recess
    for dx in range(10):
        a = int((1.0 - dx / 10.0) * 115)
        cv.vline(ix + dx, iy, ih, (10, 5, 3, a))
        cv.vline(ix + iw - 1 - dx, iy, ih, (10, 5, 3, a))

    # 3 Cedar shelves at exact logical positions:
    # Logical tier bottoms were y=66 + (62 + tier*128 + 56) -> relative to y=66: 118, 246, 374 -> in 2x px: 59, 123, 187!
    shelf_ys = [59, 123, 187]
    for si, sy in enumerate(shelf_ys):
        # Deep ambient occlusion shadow cast downward from shelf above (top of each bay)
        bay_top = iy if si == 0 else (shelf_ys[si - 1] + 9)
        for dy in range(12):
            a = int((1.0 - dy / 12.0) ** 1.5 * 135)
            cv.hline(ix, bay_top + dy, iw, (10, 5, 3, a))
        # Subtle warm lamplight glow on backwall right behind items
        bay_mid_y = (bay_top + sy) // 2
        for py in range(bay_top + 4, sy - 1):
            for px in range(ix + 38, ix + iw - 16):
                dist_y = abs(py - bay_mid_y) / max(1.0, (sy - bay_top) * 0.5)
                glow = max(0.0, 1.0 - dist_y * dist_y)
                if glow > 0.05:
                    cv.px(px, py, (224, 174, 108, int(glow * 18)))
        # Thick beveled cedar shelf plank (9px tall in 2x = 18px logical)
        cv.fill_wood(ix - 1, sy, iw + 2, 9, hex_rgba("3b2415"), hex_rgba("593923"), hex_rgba("785033"), True,
                     seed=131 + si * 23, knots=[(130 + si * 70, 4, 5), (340 - si * 40, 5, 5)])
        # Top warm light catch bevel & underside shadow lip
        cv.hline(ix - 1, sy, iw + 2, hex_rgba("dfb976", 205))
        cv.hline(ix - 1, sy + 1, iw + 2, hex_rgba("9e7344", 185))
        cv.hline(ix - 1, sy + 7, iw + 2, hex_rgba("29180e"))
        cv.hline(ix - 1, sy + 8, iw + 2, hex_rgba("180d07"))
        # Left carved wooden category plaque recessed plate (x=14..42)
        px0, py0 = ix + 6, bay_top + 14
        cv.rect(px0 + 1, py0 + 1, 28, 13, (12, 6, 3, 140))
        cv.fill_wood(px0, py0, 28, 13, hex_rgba("2f1e13"), hex_rgba("452c1c"), hex_rgba("593a25"), True, seed=150 + si)
        cv.hline(px0, py0, 28, hex_rgba("c9a259", 150))
        cv.px(px0 + 2, py0 + 6, hex_rgba("d9b25d"))
        cv.px(px0 + 25, py0 + 6, hex_rgba("d9b25d"))

    # Hammered antique brass corner L-brackets on outer cabinet
    draw_brass_corner(cv, 2, 2, 1, 1)
    draw_brass_corner(cv, w - 6, 2, -1, 1)
    draw_brass_corner(cv, 2, h - 6, 1, -1)
    draw_brass_corner(cv, w - 6, h - 6, -1, -1)

    cv.save_png(OUT_DIR / "closeup_staples_cabinet.png")


## 4. Sell Desk: Left Indigo Sashiko Furoshiki Cloth + Right Velvet Brass-Pinned Appraisal Mat (468 x 198 -> 936 x 396)
def gen_sell_desk():
    w, h = 468, 198
    cv = Canvas(w, h)

    # LEFT HALF: Indigo Sashiko Furoshiki Cloth (x=2..224, y=2..193)
    cx0, cy0, cw, ch = 2, 2, 222, 191
    cv.rect(cx0 + 3, cy0 + 4, cw, ch, (10, 6, 4, 118))
    c_dk = hex_rgba("172436")
    c_md = hex_rgba("22354f")
    c_hi = hex_rgba("2e4766")
    for py in range(cy0, cy0 + ch):
        for px in range(cx0, cx0 + cw):
            lx, ly = px - cx0, py - cy0
            # Diagonal indigo cotton twill + subtle Shippo (Seven Treasures) circles + cloth ripples
            twill = 0.08 if ((lx + ly) % 4 == 0) else 0.0
            ripple = math.sin(lx * 0.065 + ly * 0.04) * 0.14 + math.cos(ly * 0.09) * 0.09
            # Subtle traditional Shippo weave motif
            rx = (lx % 18) - 9
            ry = (ly % 18) - 9
            d1 = abs(math.hypot(rx, ry) - 9.0)
            shippo = 0.10 if d1 < 0.7 else 0.0
            nx = (lx - cw * 0.5) / (cw * 0.5)
            ny = (ly - ch * 0.5) / (ch * 0.5)
            light = max(0.0, 1.0 - (nx * nx + ny * ny) * 0.34)
            v = max(0.0, min(1.0, 0.34 + light * 0.42 + ripple + twill + shippo + (h2d(px, py, 211) - 0.5) * 0.10))
            col = mix_c(c_dk, c_md, v / 0.55) if v < 0.55 else mix_c(c_md, c_hi, (v - 0.55) / 0.45)
            cv.px(px, py, col)

    # Woven hem shadow + pale ecru hand-stitched Sashiko border dashes & corner crosses
    cv.hline(cx0, cy0, cw, hex_rgba("4c6f94", 150))
    cv.hline(cx0, cy0 + ch - 1, cw, hex_rgba("101926"))
    cv.vline(cx0, cy0, ch, hex_rgba("3c5a7a", 130))
    cv.vline(cx0 + cw - 1, cy0, ch, hex_rgba("101926"))
    stitch = hex_rgba("dce6f2", 125)
    stitch_hi = hex_rgba("f2ead8", 165)
    for sx in range(cx0 + 8, cx0 + cw - 8, 8):
        cv.hline(sx, cy0 + 5, 4, stitch)
        cv.hline(sx, cy0 + ch - 6, 4, stitch)
    for sy in range(cy0 + 8, cy0 + ch - 8, 8):
        cv.vline(cx0 + 5, sy, 4, stitch)
        cv.vline(cx0 + cw - 6, sy, 4, stitch)
    # Embroidered Sashiko crosses at all 4 corners
    for (kx, ky) in [(cx0 + 10, cy0 + 10), (cx0 + cw - 11, cy0 + 10), (cx0 + 10, cy0 + ch - 11), (cx0 + cw - 11, cy0 + ch - 11)]:
        cv.hline(kx - 2, ky, 5, stitch_hi)
        cv.vline(kx, ky - 2, 5, stitch_hi)

    # RIGHT HALF: Cedar-rimmed Deep Indigo Appraisal Velvet Mat for the Brass Scale (x=236..464, y=2..193)
    mx0, my0, mw, mh = 236, 2, 228, 191
    cv.rect(mx0 + 3, my0 + 4, mw, mh, (10, 6, 4, 125))
    # Outer thin dark cedar frame
    cv.fill_wood(mx0, my0, mw, mh, hex_rgba("2b1b11"), hex_rgba("422a1b"), hex_rgba("573824"), True, seed=227)
    cv.hline(mx0 + 1, my0, mw - 2, hex_rgba("cca462", 180))
    cv.hline(mx0, my0 + mh - 1, mw, hex_rgba("160d07"))
    # Recessed dark navy-slate velvet pad with warm overhead spotlight gradient
    px0, py0, pw, ph = mx0 + 5, my0 + 5, mw - 10, mh - 10
    v_dk = hex_rgba("121926")
    v_md = hex_rgba("1b2738")
    v_hi = hex_rgba("293a52")
    for py in range(py0, py0 + ph):
        for px in range(px0, px0 + pw):
            lx, ly = px - px0, py - py0
            nx = (lx - pw * 0.48) / (pw * 0.55)
            ny = (ly - ph * 0.42) / (ph * 0.55)
            spot = max(0.0, 1.0 - (nx * nx + ny * ny) * 0.65)
            # Subtle velvet texture
            v = max(0.0, min(1.0, 0.24 + spot * 0.62 + (h2d(px, py, 241) - 0.5) * 0.12))
            col = mix_c(v_dk, v_md, v / 0.5) if v < 0.5 else mix_c(v_md, v_hi, (v - 0.5) / 0.5)
            # Warm golden lamplight glow tint near center
            if spot > 0.25:
                col = mix_c(col, hex_rgba("4f4130"), (spot - 0.25) * 0.28)
            cv.px(px, py, col)
    # Recessed inner shadow rim + subtle gold inlay pinstripe + brass corner pins
    cv.hline(px0, py0, pw, hex_rgba("0b1018"))
    cv.vline(px0, py0, ph, hex_rgba("0b1018"))
    cv.frame(px0 + 3, py0 + 3, pw - 6, ph - 6, hex_rgba("c9a255", 72))
    draw_brass_corner(cv, mx0 + 1, my0 + 1, 1, 1)
    draw_brass_corner(cv, mx0 + mw - 2, my0 + 1, -1, 1)
    draw_brass_corner(cv, mx0 + 1, my0 + mh - 2, 1, -1)
    draw_brass_corner(cv, mx0 + mw - 2, my0 + mh - 2, -1, -1)

    cv.save_png(OUT_DIR / "closeup_sell_desk.png")


## 5. Caravan Wooden Cart Bed (442 x 196 -> 884 x 392)
def gen_caravan_cart():
    w, h = 442, 196
    cv = Canvas(w, h)
    cv.rect(3, 4, w - 3, h - 4, (10, 6, 3, 125))

    # Heavy weathered cedar cart frame
    cv.fill_wood(0, 0, w - 3, h - 3, hex_rgba("2e1e12"), hex_rgba("48301e"), hex_rgba("63432b"), True, seed=307)
    cv.hline(1, 0, w - 5, hex_rgba("d9b372", 185))
    cv.hline(0, h - 4, w - 3, hex_rgba("1c1109"))

    # Forged iron corner straps & rivets on cart frame
    iron_dk, iron_md, iron_hi = hex_rgba("22201e"), hex_rgba("383430"), hex_rgba("5e5852")
    for ix in [10, w - 19]:
        cv.rect(ix, 2, 6, h - 7, iron_md)
        cv.vline(ix, 2, h - 7, iron_hi)
        cv.vline(ix + 5, 2, h - 7, iron_dk)
        for ry in [10, 60, 120, 178]:
            cv.rect(ix + 2, ry, 2, 2, hex_rgba("8c8379"))

    # Striped indigo-teal woven canvas cart bed interior
    bx, by, bw, bh = 16, 12, w - 35, h - 26
    for py in range(by, by + bh):
        for px in range(bx, bx + bw):
            lx = px - bx
            stripe = 1 if (lx % 12) in (0, 1) else 0
            base = hex_rgba("354f59") if stripe else hex_rgba("283e47")
            ny = (py - (by + bh * 0.5)) / (bh * 0.5)
            nx = (px - (bx + bw * 0.5)) / (bw * 0.5)
            vig = 1.0 - (nx * nx * 0.25 + ny * ny * 0.22)
            col = shade(base, vig + (h2d(px, py, 317) - 0.5) * 0.12)
            cv.px(px, py, col)
    cv.hline(bx, by, bw, hex_rgba("172429"))
    cv.hline(bx, by + 1, bw, hex_rgba("172429", 140))

    # Festive hemp rope & colorful triangular pennants strung along top of wagon
    pen_cols = [hex_rgba("b53e2b"), hex_rgba("d9a644"), hex_rgba("2a4d6e"), hex_rgba("e8dac0"), hex_rgba("4a7352")]
    for px in range(bx + 2, bx + bw - 2):
        sag = int(math.sin((px - bx) / float(bw) * math.pi) * 5.0)
        cv.px(px, by + 4 + sag, hex_rgba("c9b082"))
    for pi in range(11):
        cx = bx + 26 + pi * 35
        sag = int(math.sin((cx - bx) / float(bw) * math.pi) * 5.0)
        py0 = by + 5 + sag
        pc = pen_cols[pi % len(pen_cols)]
        pc_hi = shade(pc, 1.18)
        for dy in range(10):
            hw = max(0, 5 - dy // 2)
            cv.hline(cx - hw, py0 + dy, hw * 2 + 1, pc)
            if hw > 0:
                cv.px(cx - hw, py0 + dy, pc_hi)

    # 3 Deeply recessed cedar cargo crate niches matching slot layout
    # Slot centers: start_x=174, gap=268, +112 -> logical cx=286, 554, 822 -> relative to cart x=118: 168, 436, 704 -> 2x: 84, 218, 352
    for ci, cx in enumerate([84, 218, 352]):
        nx0, ny0, nw, nh = cx - 47, 36, 94, 128
        cv.rect(nx0 + 2, ny0 + 3, nw, nh, (12, 16, 20, 110))
        # Wooden crate rim
        cv.fill_wood(nx0, ny0, nw, nh, hex_rgba("301f13"), hex_rgba("4a311f"), hex_rgba("63432c"), True, seed=340 + ci * 13)
        cv.hline(nx0, ny0, nw, hex_rgba("cfa865", 175))
        cv.hline(nx0, ny0 + nh - 1, nw, hex_rgba("1c1109"))
        # Dark cloth-lined interior well
        cv.rect(nx0 + 4, ny0 + 4, nw - 8, nh - 8, hex_rgba("1e2d36"))
        cv.hline(nx0 + 4, ny0 + 4, nw - 8, hex_rgba("111a20"))
        # Hemp rope handles on left/right crate walls
        cv.vline(nx0 + 1, ny0 + 50, 14, hex_rgba("c7ae7e"))
        cv.vline(nx0 + nw - 2, ny0 + 50, 14, hex_rgba("c7ae7e"))

    draw_brass_corner(cv, 2, 2, 1, 1)
    draw_brass_corner(cv, w - 6, 2, -1, 1)
    draw_brass_corner(cv, 2, h - 6, 1, -1)
    draw_brass_corner(cv, w - 6, h - 6, -1, -1)
    cv.save_png(OUT_DIR / "closeup_caravan_cart.png")


## 6. Black-Lacquer Urushi Tray with Gold Maki-e Floral Corners (82 x 72 -> 164 x 144)
def gen_lacquer_tray():
    w, h = 82, 72
    cv = Canvas(w, h)
    # Soft drop shadow
    cv.rect(2, 3, w - 2, h - 3, (8, 4, 2, 115))
    # Outer glossy black urushi lacquer rim
    cv.rect(0, 0, w - 2, h - 3, hex_rgba("1c120d"))
    cv.rect(1, 1, w - 4, h - 5, hex_rgba("2c1b14"))
    # Specular lacquer top-left sheen
    cv.hline(2, 0, w - 6, hex_rgba("6e4e39"))
    cv.hline(3, 1, w - 8, hex_rgba("d9b36a", 155))
    cv.vline(1, 2, h - 7, hex_rgba("4f3425"))
    cv.hline(1, h - 4, w - 4, hex_rgba("0f0906"))

    # Recessed crimson-urushi silk bed (x=5..w-7, y=5..h-8)
    bx, by, bw, bh = 5, 5, w - 12, h - 13
    for py in range(by, by + bh):
        for px in range(bx, bx + bw):
            nx = (px - (bx + bw * 0.5)) / (bw * 0.5)
            ny = (py - (by + bh * 0.5)) / (bh * 0.5)
            glow = max(0.0, 1.0 - (nx * nx + ny * ny) * 0.45)
            c = mix_c(hex_rgba("3d1410"), hex_rgba("66221a"), glow * 0.85 + (h2d(px, py, 401) - 0.5) * 0.08)
            cv.px(px, py, c)
    # Inner bevel shadows
    cv.hline(bx, by, bw, hex_rgba("210a08"))
    cv.hline(bx, by + 1, bw, hex_rgba("210a08", 130))
    cv.vline(bx, by, bh, hex_rgba("210a08"))
    cv.hline(bx, by + bh - 1, bw, hex_rgba("8f3a2e", 135))

    # Gold Maki-e (蒔絵) subtle corner arabesques & inner hairline frame
    gold_lo = hex_rgba("b58738", 160)
    gold_hi = hex_rgba("f7dc8d", 220)
    cv.frame(bx + 2, by + 2, bw - 4, bh - 4, hex_rgba("c99c4a", 90))
    for (cx, cy, sx, sy) in [
        (bx + 3, by + 3, 1, 1), (bx + bw - 4, by + 3, -1, 1),
        (bx + 3, by + bh - 4, 1, -1), (bx + bw - 4, by + bh - 4, -1, -1),
    ]:
        cv.px(cx, cy, gold_hi)
        cv.px(cx + sx * 2, cy, gold_lo)
        cv.px(cx, cy + sy * 2, gold_lo)
        cv.px(cx + sx * 3, cy + sy, gold_hi)
        cv.px(cx + sx, cy + sy * 3, gold_hi)
        cv.px(cx + sx * 5, cy, gold_lo)
        cv.px(cx, cy + sy * 5, gold_lo)

    cv.save_png(OUT_DIR / "prop_lacquer_tray.png")


## 7. Antique Edo Zenibako Coin Box Body (58 x 60) + Separate Animated Lid (58 x 16)
def gen_zenibako():
    # Body
    w, h = 58, 60
    cv = Canvas(w, h)
    cv.rect(2, 3, w - 2, h - 3, (8, 4, 2, 120))
    # Dark interior well visible when lid lifts!
    cv.rect(3, 2, w - 8, 12, hex_rgba("140c07"))
    # Glimmering gold coin rim tucked inside the open coin well
    for gx in range(10, w - 14, 5):
        cv.rect(gx, 9, 4, 3, hex_rgba("d4a03a"))
        cv.hline(gx, 9, 3, hex_rgba("fae18c"))
    # Front wooden chest body (y=11..h-3)
    cv.fill_wood(1, 11, w - 4, h - 14, hex_rgba("2c1b10"), hex_rgba("452b1a"), hex_rgba("5e3c25"), True, seed=457)
    cv.hline(1, 11, w - 4, hex_rgba("8f673c"))
    cv.hline(1, h - 4, w - 4, hex_rgba("170d07"))
    # Hammered forged-iron vertical straps + corner bands
    i_dk, i_md, i_hi = hex_rgba("1d1b1a"), hex_rgba("302d2b"), hex_rgba("54504c")
    for ix in [7, w - 15]:
        cv.rect(ix, 11, 5, h - 14, i_md)
        cv.vline(ix, 11, h - 14, i_hi)
        cv.vline(ix + 4, 11, h - 14, i_dk)
        for ry in [16, 30, 44, 52]:
            cv.rect(ix + 1, ry, 2, 2, hex_rgba("857e76"))
            cv.px(ix + 1, ry, hex_rgba("b5ada4"))
    # Lower horizontal iron band
    cv.rect(1, h - 9, w - 4, 4, i_md)
    cv.hline(1, h - 9, w - 4, i_hi)
    # Ornate hammered brass lock plate (錠前) at center
    lx, ly = w // 2 - 7, 23
    cv.rect(lx + 1, ly + 1, 14, 15, (14, 8, 4, 140))
    cv.rect(lx, ly, 14, 14, hex_rgba("a67a2e"))
    cv.frame(lx, ly, 14, 14, hex_rgba("704e1a"))
    cv.hline(lx + 1, ly + 1, 12, hex_rgba("f5da88"))
    cv.vline(lx + 1, ly + 1, 12, hex_rgba("d9af52"))
    # Keyhole
    cv.rect(lx + 5, ly + 4, 4, 3, hex_rgba("21140b"))
    cv.rect(lx + 6, ly + 7, 2, 4, hex_rgba("21140b"))
    # Corner rivets on lock plate
    for (rx, ry) in [(lx + 2, ly + 2), (lx + 11, ly + 2), (lx + 2, ly + 11), (lx + 11, ly + 11)]:
        cv.px(rx, ry, hex_rgba("fff0b8"))
    cv.save_png(OUT_DIR / "prop_zenibako.png")

    # Separate Lid (slides/lifts slightly when swallowing coins!)
    lw, lh = 58, 15
    lid = Canvas(lw, lh)
    lid.rect(1, 2, lw - 2, lh - 2, (10, 5, 3, 90))
    lid.fill_wood(0, 0, lw - 2, lh - 2, hex_rgba("3c2617"), hex_rgba("593a24"), hex_rgba("734e32"), True, seed=463)
    lid.hline(1, 0, lw - 4, hex_rgba("dfc07e", 215))
    lid.hline(0, 1, lw - 2, hex_rgba("9c7344"))
    lid.hline(0, lh - 3, lw - 2, hex_rgba("21130a"))
    # Iron strap caps on lid
    for ix in [6, lw - 14]:
        lid.rect(ix, 0, 5, lh - 2, i_md)
        lid.vline(ix, 0, lh - 2, i_hi)
    # Recessed brass-rimmed coin drop slot on top center of lid
    sx = lw // 2 - 9
    lid.rect(sx - 1, 4, 20, 5, hex_rgba("b58738"))
    lid.hline(sx - 1, 4, 20, hex_rgba("fae091"))
    lid.rect(sx, 5, 18, 3, hex_rgba("140c07"))
    lid.save_png(OUT_DIR / "prop_zenibako_lid.png")


## 8. Sculpted Antique Brass Suzu Lucky Bell (36 x 38 -> 72 x 76)
def gen_suzu_bell():
    w, h = 36, 38
    cv = Canvas(w, h)
    cx, cy = 18.0, 20.0
    # Top brass hanging ring
    for a_i in range(36):
        ang = a_i / 36.0 * math.tau
        px = int(round(cx + math.cos(ang) * 4.0))
        py = int(round(4.5 + math.sin(ang) * 3.2))
        cv.px(px, py, hex_rgba("f5dc8a") if py < 4 else hex_rgba("9c7126"))
    # Spherical metallic pixel-shaded bell body
    r = 13.5
    for py in range(5, h - 2):
        for px in range(2, w - 2):
            dx = (px - cx) / r
            dy = (py - cy) / (r * 0.96)
            d2 = dx * dx + dy * dy
            if d2 <= 1.0:
                nz = math.sqrt(max(0.0, 1.0 - d2))
                # Directional top-left warm candlelight + subtle rim light
                ndotl = max(0.0, -dx * 0.48 - dy * 0.56 + nz * 0.68)
                spec = pow(max(0.0, -dx * 0.42 - dy * 0.62 + nz * 0.66), 7.0)
                rim = pow(1.0 - nz, 2.4) * 0.35 if dx > 0.1 else 0.0
                lum = ndotl * 0.85 + spec * 0.72 + rim
                # Quantized pixel metallic ramp
                if lum < 0.24:
                    col = hex_rgba("4d330e")
                elif lum < 0.45:
                    col = hex_rgba("82591c")
                elif lum < 0.68:
                    col = hex_rgba("bf8e34")
                elif lum < 0.88:
                    col = hex_rgba("e6bc5a")
                else:
                    col = hex_rgba("fff1b5")
                # Subtle outline darkening on outer edge
                if d2 > 0.86:
                    col = shade(col, 0.68)
                cv.px(px, py, col)
    # Raised decorative double equator ridge
    cv.hline(5, 19, 26, hex_rgba("fff0b2"))
    cv.hline(5, 20, 26, hex_rgba("c9983c"))
    cv.hline(6, 21, 24, hex_rgba("6e4a16"))
    # Subtle embossed decorative upper wave dots
    for dx in [-6, 0, 6]:
        cv.px(int(cx + dx), 14, hex_rgba("fff3bd"))
        cv.px(int(cx + dx), 15, hex_rgba("8c621f"))
    # Deep acoustic mouth slit with twin round end-holes
    cv.circle(cx - 6.0, 27.0, 2.2, hex_rgba("211306"))
    cv.circle(cx + 6.0, 27.0, 2.2, hex_rgba("211306"))
    cv.rect(int(cx - 6), 26, 13, 2, hex_rgba("211306"))
    cv.hline(int(cx - 5), 28, 11, hex_rgba("f0cc75", 160))
    cv.save_png(OUT_DIR / "prop_suzu_bell.png")


## 9. Ornate Turned Brass Balance Scale Pedestal & Column (88 x 154 -> 176 x 308)
def gen_scale_pillar():
    w, h = 88, 154
    cv = Canvas(w, h)
    cx = w // 2
    b_dk, b_lo, b_md, b_hi, b_sp = hex_rgba("543810"), hex_rgba("8a6120"), hex_rgba("c99a3e"), hex_rgba("f0cf73"), hex_rgba("fff4c2")

    def draw_turned_band(y0: int, bh: int, half_w: int):
        for py in range(y0, y0 + bh):
            v_frac = (py - y0) / max(1.0, float(bh - 1))
            for dx in range(-half_w, half_w + 1):
                nx = dx / max(1.0, float(half_w))
                # Cylindrical metallic highlight slightly left of center
                cyl = math.exp(-((nx + 0.34) ** 2) / 0.18)
                rim = math.exp(-((nx - 0.78) ** 2) / 0.08) * 0.45
                lum = 0.25 + cyl * 0.78 + rim - abs(nx) * 0.22
                if v_frac < 0.22:
                    lum += 0.16
                elif v_frac > 0.80:
                    lum -= 0.20
                if lum < 0.26:
                    c = b_dk
                elif lum < 0.46:
                    c = b_lo
                elif lum < 0.70:
                    c = b_md
                elif lum < 0.90:
                    c = b_hi
                else:
                    c = b_sp
                cv.px(cx + dx, py, c)

    # Shadow under stepped base
    cv.rect(cx - 40, h - 8, 80, 6, (8, 5, 3, 125))
    # 3-tier stepped antique brass base
    draw_turned_band(h - 14, 8, 36)
    draw_turned_band(h - 21, 7, 30)
    draw_turned_band(h - 26, 5, 18)
    # Turned central column with decorative collars
    draw_turned_band(24, h - 50, 4)
    draw_turned_band(h - 32, 6, 8)
    draw_turned_band(h - 72, 4, 6)
    draw_turned_band(34, 4, 6)
    # Fulcrum saddle & sculpted lotus finial on top
    draw_turned_band(18, 8, 7)
    draw_turned_band(11, 7, 5)
    draw_turned_band(6, 5, 3)
    draw_turned_band(3, 3, 1)
    cv.px(cx, 2, b_sp)

    cv.save_png(OUT_DIR / "prop_scale_pillar.png")


## 10. Crimson Embroidered Curio Coin-Pouch (36 x 38 -> 72 x 76)
def gen_curio_pouch():
    w, h = 36, 38
    cv = Canvas(w, h)
    cx, cy = 18.0, 22.0
    # Sleek elliptical ground contact shadow
    for py in range(30, 37):
        for px in range(6, 31):
            if ((px - cx) / 11.0) ** 2 + ((py - 33.5) / 3.0) ** 2 <= 1.0:
                cv.px(px, py, (10, 5, 3, 95))
    # Plump gathered crimson silk belly
    for py in range(11, 35):
        for px in range(4, 32):
            dx = (px - cx) / 12.5
            dy = (py - cy) / 11.5
            if dx * dx + dy * dy <= 1.0:
                pleat = math.sin(dx * 10.0) * 0.14
                nz = math.sqrt(max(0.0, 1.0 - dx * dx - dy * dy))
                lum = max(0.0, -dx * 0.4 - dy * 0.4 + nz * 0.72 + pleat)
                if lum < 0.30:
                    col = hex_rgba("4f1712")
                elif lum < 0.54:
                    col = hex_rgba("87281e")
                elif lum < 0.78:
                    col = hex_rgba("b53b2c")
                else:
                    col = hex_rgba("d95b45")
                cv.px(px, py, col)
    # Embroidered gold diamond & corner dots on pouch belly
    g_md, g_hi = hex_rgba("d9aa48"), hex_rgba("fff0b0")
    for i in range(4):
        cv.px(int(cx) - i, 21 + i, g_md)
        cv.px(int(cx) + i, 21 + i, g_md)
        cv.px(int(cx) - i, 27 - i, g_md)
        cv.px(int(cx) + i, 27 - i, g_md)
    cv.px(int(cx), 24, g_hi)
    # Gathered ruffled neck & golden drawstring ribbon
    cv.rect(12, 7, 12, 5, hex_rgba("9e3226"))
    for rx in [13, 16, 19, 22]:
        cv.vline(rx, 7, 5, hex_rgba("c94c3a"))
    cv.rect(11, 11, 14, 2, g_md)
    cv.hline(12, 11, 12, g_hi)
    # Trailing silk cord tassels
    cv.vline(14, 13, 5, g_hi)
    cv.vline(21, 13, 6, g_md)
    cv.px(14, 18, hex_rgba("f5d278"))
    cv.px(21, 19, hex_rgba("f5d278"))
    cv.save_png(OUT_DIR / "prop_curio_pouch.png")


## 11. Carved Rosewood Soroban Frame (40 x 26 -> 80 x 52)
def gen_abacus():
    w, h = 40, 26
    cv = Canvas(w, h)
    cv.rect(1, 2, w - 1, h - 2, (10, 5, 3, 110))
    cv.fill_wood(0, 0, w - 2, h - 2, hex_rgba("21130b"), hex_rgba("361f12"), hex_rgba("4f2f1c"), True, seed=503)
    cv.hline(1, 0, w - 4, hex_rgba("b58c55", 170))
    # Dark interior bed
    cv.rect(3, 3, w - 8, h - 8, hex_rgba("1d120b"))
    # 5 vertical pale bamboo rods
    for ci in range(5):
        rx = 7 + ci * 6
        cv.vline(rx, 3, h - 8, hex_rgba("a68453"))
    # Horizontal pale bamboo divider beam (梁) with ivory tally dots
    cv.rect(3, 8, w - 8, 2, hex_rgba("d9b878"))
    cv.hline(3, 8, w - 8, hex_rgba("f5dfb0"))
    for dot_x in [7, 19, 31]:
        cv.px(dot_x, 8, hex_rgba("2b1b10"))
    # Tiny brass corner caps
    for (kx, ky) in [(0, 0), (w - 4, 0), (0, h - 4), (w - 4, h - 4)]:
        cv.rect(kx, ky, 2, 2, hex_rgba("cfa34c"))
    cv.save_png(OUT_DIR / "prop_abacus.png")


## 12. Real Handcrafted Edge-Peeking Adjacent Fixtures (34 x 145 -> 68 x 290)
def gen_edge_peeks():
    w, h = 34, 145
    # Daily peek: indigo noren top flap + crimson felt + gold trim + timber edge
    c = Canvas(w, h)
    c.rect(0, 4, w, h - 8, hex_rgba("6e221b"))
    for py in range(4, h - 4):
        for px in range(w):
            if (px + py) % 6 == 0:
                c.px(px, py, hex_rgba("822a22"))
    # Indigo noren flap at top
    c.rect(0, 4, w - 2, 34, hex_rgba("243b59"))
    c.hline(0, 3, w, hex_rgba("b89150"))
    c.hline(0, 36, w - 2, hex_rgba("e6d4b0", 110))
    c.circle(16, 21, 7, hex_rgba("f0e2c0", 145))
    c.circle(16, 21, 5, hex_rgba("243b59"))
    # Gold brocade band near bottom
    c.rect(0, h - 22, w, 4, hex_rgba("d4a84e"))
    c.vline(w - 2, 4, h - 8, hex_rgba("e6c278", 160))
    c.save_png(OUT_DIR / "prop_edge_daily.png")

    # Staples peek: 3-tier carved cedar cabinet end-profile with tiny silhouettes
    c = Canvas(w, h)
    c.fill_wood(0, 4, w, h - 8, hex_rgba("2a1a10"), hex_rgba("422a1b"), hex_rgba("5c3c27"), True, seed=601)
    c.rect(3, 10, w - 6, h - 20, hex_rgba("1c120b"))
    for sy in [44, 86, 126]:
        c.fill_wood(2, sy, w - 4, 6, hex_rgba("3d2516"), hex_rgba("5c3b24"), hex_rgba("785033"), True, seed=sy)
        c.hline(2, sy, w - 4, hex_rgba("dfb976", 190))
    # Tiny ceramic jar & box silhouettes on peeking shelves
    c.rect(10, 28, 12, 16, hex_rgba("5d8270"))
    c.rect(13, 25, 6, 3, hex_rgba("e0d4b8"))
    c.rect(9, 70, 14, 16, hex_rgba("c9a25e"))
    c.hline(9, 77, 14, hex_rgba("9c3426"))
    c.vline(15, 70, 16, hex_rgba("9c3426"))
    c.save_png(OUT_DIR / "prop_edge_staples.png")

    # Sell peek: indigo Sashiko cloth + brass balance scale arm & pan silhouette
    c = Canvas(w, h)
    c.rect(0, 4, w, h - 8, hex_rgba("1f3147"))
    for sy in range(10, h - 10, 8):
        c.vline(4, sy, 4, hex_rgba("dce6f2", 120))
        c.vline(w - 5, sy, 4, hex_rgba("dce6f2", 120))
    # Brass balance arm + pan silhouette
    c.hline(4, 54, w - 8, hex_rgba("e8c468"))
    c.vline(16, 54, 42, hex_rgba("c99c42"))
    c.hline(7, 74, 18, hex_rgba("f5dc8a"))
    c.rect(9, 75, 14, 4, hex_rgba("b88832"))
    c.save_png(OUT_DIR / "prop_edge_sell.png")

    # Caravan peek: weathered timber rail + iron strap + crimson merchant pennant
    c = Canvas(w, h)
    c.fill_wood(0, 4, w, h - 8, hex_rgba("301f13"), hex_rgba("4a311f"), hex_rgba("63432c"), True, seed=641)
    c.rect(4, 10, w - 8, h - 20, hex_rgba("2b434d"))
    c.rect(8, 28, 18, 12, hex_rgba("a83928"))
    c.hline(8, 28, 18, hex_rgba("f0d284"))
    c.circle(17, 78, 8, hex_rgba("d4a448"))
    c.circle(17, 78, 5, hex_rgba("2b434d"))
    c.save_png(OUT_DIR / "prop_edge_caravan.png")


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    gen_counter()
    gen_daily_stall()
    gen_staples_cabinet()
    gen_sell_desk()
    gen_caravan_cart()
    gen_lacquer_tray()
    gen_zenibako()
    gen_suzu_bell()
    gen_scale_pillar()
    gen_curio_pouch()
    gen_abacus()
    gen_edge_peeks()
    files = sorted(p.name for p in OUT_DIR.glob("*.png"))
    print(f"GENERATED {len(files)} shop closeup pixel-art textures in {OUT_DIR}:")
    for f in files:
        print(" -", f)


if __name__ == "__main__":
    main()
