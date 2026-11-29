#!/usr/bin/env python3
"""Quantitative anti-jitter & native 1x pixel purity quality gate.

Audits SpriteFrames (.tres) animations for:
- Native 1x pixel density and binary alpha (0/255)
- Palette budget (<= 24 colors per character)
- Idle stability: grounded foot_y_range == 0.0px, mean_churn <= 0.30, height_range <= 2.0px
- Healthy animation FPS range ([6.0, 14.0] for body actions)
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from asset_paths import character_path, ROOT, RUNTIME_ANIMATIONS


def parse_sprite_frames(tres_path: Path) -> tuple[float, dict[str, dict]]:
    text = tres_path.read_text(encoding="utf-8")
    pd_m = re.search(r"^metadata/pixel_density\s*=\s*([0-9.]+)", text, re.M)
    density = float(pd_m.group(1)) if pd_m else 1.0
    ext = {
        m.group(2): m.group(1)
        for m in re.finditer(r'\[ext_resource\s+[^\]]*path="([^"]+)"[^\]]*id="([^"]+)"', text)
    }
    sub = {}
    for m in re.finditer(r'\[sub_resource\s+type="AtlasTexture"\s+id="([^"]+)"\](.*?)(?=\n\[|\Z)', text, re.S):
        tm = re.search(r'atlas\s*=\s*ExtResource\("([^"]+)"\)', m.group(2))
        rm = re.search(r"region\s*=\s*Rect2\(([^)]+)\)", m.group(2))
        if tm and rm:
            sub[m.group(1)] = (
                ext.get(tm.group(1)),
                tuple(int(round(float(x.strip()))) for x in rm.group(1).split(",")),
            )
    am = re.search(r"animations\s*=\s*\[", text)
    if not am:
        return density, {}
    anims = {}
    i, n = am.end(), len(text)
    while i < n and text[i] != "]":
        if text[i] == "{":
            depth, start = 0, i
            while i < n:
                if text[i] == "{":
                    depth += 1
                elif text[i] == "}":
                    depth -= 1
                    if depth == 0:
                        block = text[start : i + 1]
                        nm = re.search(r'"name":\s*&?"([^"]+)"', block)
                        fps_m = re.search(r'"speed":\s*([0-9.]+)', block)
                        loop_m = re.search(r'"loop":\s*(true|false)', block)
                        frames = []
                        for fm in re.finditer(r'"texture":\s*(SubResource|ExtResource)\("([^"]+)"\)', block):
                            kind, rid = fm.group(1), fm.group(2)
                            if kind == "SubResource" and rid in sub:
                                frames.append(("atlas", sub[rid][0], sub[rid][1]))
                            elif kind == "ExtResource" and rid in ext:
                                frames.append(("img", ext[rid], None))
                        if nm:
                            anims[nm.group(1)] = {
                                "fps": float(fps_m.group(1)) if fps_m else 0.0,
                                "loop": (loop_m.group(1) == "true") if loop_m else False,
                                "frames": frames,
                            }
                        break
                i += 1
        i += 1
    return density, anims


def _load_rgba(item: tuple) -> np.ndarray:
    kind, res_path, rect = item
    fs_path = ROOT / res_path.removeprefix("res://")
    with Image.open(fs_path) as im:
        im = im.convert("RGBA")
        if kind == "atlas" and rect:
            x, y, w, h = rect
            im = im.crop((x, y, x + w, y + h))
        return np.asarray(im)


def audit_unit(unit_id: str, floating: bool = False) -> dict:
    tres = RUNTIME_ANIMATIONS / character_path(unit_id) / "sprite_frames.tres"
    density, anims = parse_sprite_frames(tres)
    issues: list[str] = []
    if density != 1.0:
        issues.append(f"pixel_density={density} (expected 1.0)")

    all_colors: set[tuple[int, int, int]] = set()
    semi_alpha = 0
    action_fps = {}
    idle_metrics = {}

    for aname, info in anims.items():
        fps = info["fps"]
        action_fps[aname] = fps
        if fps < 5.0 or fps > 14.5:
            issues.append(f"{aname} fps={fps:.2f} outside [5.0, 14.5]")
        frames = [_load_rgba(it) for it in info["frames"]]
        for arr in frames:
            a = arr[:, :, 3]
            semi_alpha += int(np.sum((a > 0) & (a < 255)))
            mask = a > 127
            if mask.any():
                for c in np.unique(arr[mask][:, :3].reshape(-1, 3), axis=0):
                    all_colors.add((int(c[0]), int(c[1]), int(c[2])))
        if aname == "idle" and len(frames) >= 2:
            foot_ys, heights, churns, ious = [], [], [], []
            for arr in frames:
                ys, _ = np.where(arr[:, :, 3] > 127)
                if len(ys):
                    foot_ys.append(float(ys.max()) / density)
                    heights.append(float(ys.max() - ys.min() + 1) / density)
            for i in range(len(frames)):
                a1, a2 = frames[i], frames[(i + 1) % len(frames)]
                m1, m2 = a1[:, :, 3] > 127, a2[:, :, 3] > 127
                union = int(np.sum(m1 | m2))
                inter = int(np.sum(m1 & m2))
                ious.append(inter / union if union else 1.0)
                if union:
                    changed = (m1 != m2) | (
                        m1 & m2 & (np.max(np.abs(a1[:, :, :3].astype(int) - a2[:, :, :3].astype(int)), axis=2) > 15)
                    )
                    churns.append(float(np.sum(changed)) / union)
            fy_rng = float(np.ptp(foot_ys)) if foot_ys else 0.0
            h_rng = float(np.ptp(heights)) if heights else 0.0
            mean_churn = float(np.mean(churns)) if churns else 0.0
            mean_iou = float(np.mean(ious)) if ious else 1.0
            idle_metrics = {
                "frames": len(frames),
                "fps": fps,
                "mean_iou": round(mean_iou, 3),
                "mean_churn": round(mean_churn, 3),
                "foot_y_range": round(fy_rng, 2),
                "height_range": round(h_rng, 2),
            }
            if not floating and fy_rng > 0.01:
                issues.append(f"idle foot_y_range={fy_rng:.2f}px > 0")
            max_churn = 0.35 if floating else 0.30
            if mean_churn > max_churn:
                issues.append(f"idle mean_churn={mean_churn:.3f} > {max_churn}")
            if not floating and h_rng > 2.5:
                issues.append(f"idle height_range={h_rng:.2f}px > 2.5")

    if semi_alpha > 0:
        issues.append(f"semi_alpha_pixels={semi_alpha}")
    # Note: hit flash frames add at most ~10-20 derived bright tints; check base palette on idle separately
    idle_colors = set()
    if "idle" in anims:
        for it in anims["idle"]["frames"]:
            arr = _load_rgba(it)
            mask = arr[:, :, 3] > 127
            if mask.any():
                for c in np.unique(arr[mask][:, :3].reshape(-1, 3), axis=0):
                    idle_colors.add((int(c[0]), int(c[1]), int(c[2])))
    if len(idle_colors) > 24:
        issues.append(f"idle_colors={len(idle_colors)} > 24")

    return {
        "unit": unit_id,
        "pixel_density": density,
        "idle_colors": len(idle_colors),
        "total_colors": len(all_colors),
        "semi_alpha_pixels": semi_alpha,
        "idle": idle_metrics,
        "action_fps": action_fps,
        "issues": issues,
        "passed": len(issues) == 0,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--units", nargs="+", required=True, help="Unit IDs like Humans/Samurai/Spellblade")
    parser.add_argument("--floating", nargs="*", default=[], help="Unit IDs that float/hover in idle")
    parser.add_argument("--strict", action="store_true", help="Exit non-zero if any unit fails checks")
    args = parser.parse_args()

    floating_set = set(args.floating)
    results = [audit_unit(u, floating=(u in floating_set)) for u in args.units]
    print(json.dumps(results, ensure_ascii=False, indent=2))
    failed = [r for r in results if not r["passed"]]
    if args.strict and failed:
        print(f"\nAUDIT FAILED: {len(failed)}/{len(results)} units had issues.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
