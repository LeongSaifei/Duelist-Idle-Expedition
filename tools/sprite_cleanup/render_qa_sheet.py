#!/usr/bin/env python3
"""Automatic Visual QA Contact Sheet & Live Animated GIF Generator for forged/upgraded units.

Generates:
  1. Static 2x nearest-neighbor contact sheet showing Idle / Move / Attack1 / Skill / Hit + color & churn badges
  2. Live animated GIF cycling through Idle -> Move -> Attack1 -> Skill -> Hit simultaneously across all units
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from asset_paths import character_path, ROOT, RUNTIME_SPRITES


def _load_seq(unit_dir: Path, candidates: list[str]) -> tuple[str, list[Image.Image]]:
    dirs = {d.name.lower(): d for d in unit_dir.iterdir() if d.is_dir()}
    for c in candidates:
        if c in dirs:
            pngs = sorted(dirs[c].glob("*.png"))
            if pngs:
                return dirs[c].name, [Image.open(p).convert("RGBA") for p in pngs]
    # Fallback: first non-idle/non-hit/non-death/non-move folder for skill
    for k, d in sorted(dirs.items()):
        if k not in ("idle", "run", "walk", "float", "move", "crawl", "hit", "death", "attack", "attack1"):
            pngs = sorted(d.glob("*.png"))
            if pngs:
                return d.name, [Image.open(p).convert("RGBA") for p in pngs]
    return "Idle", [Image.open(p).convert("RGBA") for p in sorted(dirs["idle"].glob("*.png"))]


def _crop_frame(im: Image.Image, scale: int = 2) -> Image.Image:
    w, h = im.size
    if w >= 140:
        box = (30, 22, 144, 110)  # 114x88
    else:
        box = (0, 6, w, min(h, 94))
    crop = im.crop(box)
    return crop.resize((crop.width * scale, crop.height * scale), Image.NEAREST)


def render_qa_bundle(unit_ids: list[str], out_png: Path, out_gif: Path | None = None, title: str = "BATCH VISUAL QA") -> None:
    scale = 2
    cw, ch = 114 * scale, 88 * scale
    cols = 5
    W = 20 + cols * (cw + 8)
    H = 52 + len(unit_ids) * (ch + 24)

    sheet = Image.new("RGBA", (W, H), (24, 22, 28, 255))
    dr = ImageDraw.Draw(sheet)
    dr.text((16, 14), f"{title} ({len(unit_ids)} units, 2x nearest)", fill=(242, 234, 206, 255))

    unit_seqs = []
    for r_i, uid in enumerate(unit_ids):
        udir = RUNTIME_SPRITES / character_path(uid)
        _, seq_idle = _load_seq(udir, ["idle"])
        m_name, seq_move = _load_seq(udir, ["run", "walk", "float", "move", "crawl"])
        a1_name, seq_a1 = _load_seq(udir, ["attack1", "attack"])
        sk_name, seq_sk = _load_seq(udir, ["attack2"])
        _, seq_hit = _load_seq(udir, ["hit"])

        # Metrics badge from Idle
        a0 = np.asarray(seq_idle[0])
        occ = a0[:, :, 3] > 127
        uniq = len(np.unique(a0[occ, :3].reshape(-1, 3), axis=0))
        rgb = a0[occ, :3].astype(np.float32) / 255.0
        mx, mn = rgb.max(axis=1), rgb.min(axis=1)
        p90s = float(np.percentile(np.where(mx > 1e-5, (mx - mn) / np.maximum(mx, 1e-5), 0.0), 90))
        churns = []
        arrs = [np.asarray(f) for f in seq_idle]
        for i in range(len(arrs)):
            u1, u2 = arrs[i], arrs[(i + 1) % len(arrs)]
            m1, m2 = u1[:, :, 3] > 127, u2[:, :, 3] > 127
            churns.append(int(np.sum(np.any(u1 != u2, axis=-1) & (m1 | m2))) / max(1, int(np.sum(m1 | m2))))
        mean_ch = float(np.mean(churns))

        y0 = 46 + r_i * (ch + 24)
        dr.text((16, y0 - 15), f"{uid}  [{uniq} cols | p90_sat={p90s:.2f} | idle_churn={mean_ch:.2f}]", fill=(224, 232, 244, 255))

        panels = [
            ("Idle f0", seq_idle[0]),
            (f"{m_name} f1", seq_move[min(1, len(seq_move) - 1)]),
            (f"{a1_name} peak", seq_a1[min(2, len(seq_a1) - 1)]),
            (f"{sk_name} peak", seq_sk[min(2, len(seq_sk) - 1)]),
            ("Hit f0", seq_hit[0]),
        ]
        for c_i, (lbl, im) in enumerate(panels):
            x0 = 16 + c_i * (cw + 8)
            dr.rectangle([x0, y0, x0 + cw, y0 + ch], fill=(40, 36, 46, 255), outline=(76, 70, 88, 255))
            zoom = _crop_frame(im, scale=scale)
            sheet.alpha_composite(zoom, (x0 + max(0, (cw - zoom.width) // 2), y0 + max(0, ch - zoom.height)))
            dr.text((x0 + 6, y0 + 5), lbl, fill=(214, 200, 172, 230))

        unit_seqs.append((uid.split("/")[-1], {"Idle": seq_idle, "Move": seq_move, "Attack1": seq_a1, "Skill": seq_sk, "Hit": seq_hit}))

    out_png.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_png)
    print(f"Saved QA contact sheet: {out_png}")

    if out_gif is not None and unit_seqs:
        # Compact live grid GIF (up to 6 units per GIF for readable size)
        show = unit_seqs[:6]
        g_cols = min(3, len(show))
        g_rows = (len(show) + g_cols - 1) // g_cols
        gw = 16 + g_cols * (cw + 12) + 8
        gh = 44 + g_rows * (ch + 20) + 8
        timeline = [("Idle", 12), ("Move", 10), ("Attack1", 10), ("Skill", 10), ("Hit", 6)]
        gif_frames = []
        for act, ticks in timeline:
            for t in range(ticks):
                fr = Image.new("RGBA", (gw, gh), (24, 22, 28, 255))
                gdr = ImageDraw.Draw(fr)
                gdr.text((16, 12), f"{title} LIVE PREVIEW  |  {act.upper()}", fill=(242, 234, 206, 255))
                for idx, (uname, smap) in enumerate(show):
                    ri, ci = divmod(idx, g_cols)
                    x0 = 16 + ci * (cw + 12)
                    y0 = 40 + ri * (ch + 20)
                    gdr.rectangle([x0, y0, x0 + cw, y0 + ch], fill=(40, 36, 46, 255), outline=(88, 82, 100, 255))
                    seq = smap[act]
                    zoom = _crop_frame(seq[t % len(seq)], scale=scale)
                    fr.alpha_composite(zoom, (x0 + max(0, (cw - zoom.width) // 2), y0 + max(0, ch - zoom.height)))
                    gdr.text((x0 + 6, y0 + 5), uname, fill=(236, 226, 200, 240))
                gif_frames.append(fr.convert("P", palette=Image.ADAPTIVE, colors=256))
        out_gif.parent.mkdir(parents=True, exist_ok=True)
        gif_frames[0].save(out_gif, save_all=True, append_images=gif_frames[1:], duration=105, loop=0, disposal=2)
        print(f"Saved QA animated GIF: {out_gif} ({len(gif_frames)} frames)")


def main() -> int:
    ap = argparse.ArgumentParser(description="Render visual QA contact sheet & animated GIF for units")
    ap.add_argument("--units", nargs="+", required=True)
    ap.add_argument("--out-png", type=Path, required=True)
    ap.add_argument("--out-gif", type=Path, default=None)
    ap.add_argument("--title", default="OPTION C v3 VISUAL QA")
    args = ap.parse_args()
    render_qa_bundle(args.units, args.out_png, args.out_gif, args.title)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
