#!/usr/bin/env python3
"""Deterministic pixel-art cleanup. Originals and animation timing remain untouched."""
from __future__ import annotations
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import sys

import numpy as np
from PIL import Image, ImageDraw
from asset_paths import SOURCE_SPRITES, SOURCE_ANIMATIONS, resolve_source, is_active_role

ROOT = Path(__file__).resolve().parents[2]
STYLE = Path(__file__).with_name("style.json")


def oklab(rgb):
    """sRGB [0,255] to perceptual OKLab; used only to choose existing palette colors."""
    x = np.asarray(rgb, dtype=np.float64) / 255.0
    x = np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)
    lms = x @ np.array([[.4122214708, .2119034982, .0883024619],
                        [.5363325363, .6806995451, .2817188376],
                        [.0514459929, .1073969566, .6299787005]])
    return np.cbrt(lms) @ np.array([[.2104542553, 1.9779984951, .0259040371],
                                   [.7936177850, -2.4285922050, .7827717662],
                                   [-.0040720468, .4505937099, -.8086757660]])


def nearest(colors, palette_lab):
    labs = oklab(colors)
    result = []
    for start in range(0, len(labs), 4096):
        distances = ((labs[start:start + 4096, None, :] - palette_lab[None, :, :]) ** 2).sum(2)
        result.append(distances.argmin(1))
    return np.concatenate(result) if result else np.array([], dtype=int)


def palette_histogram(image, palette_lab, alpha_threshold=1):
    rgba = np.asarray(image.convert("RGBA"))
    rgb = rgba[:, :, :3][rgba[:, :, 3] >= alpha_threshold]
    if not len(rgb):
        return np.zeros(len(palette_lab), dtype=np.int64)
    colors, counts = np.unique(rgb, axis=0, return_counts=True)
    ids = nearest(colors, palette_lab)
    return np.bincount(ids, weights=counts, minlength=len(palette_lab))


def choose_palette(histogram, labs, maximum):
    """Weighted coverage: select from one global palette, once per animation set."""
    if not histogram.any():
        return [0]
    distances = ((labs[:, None, :] - labs[None, :, :]) ** 2).sum(2)
    chosen = [int(histogram.argmax())]
    error = distances[:, chosen[0]]
    for _ in range(min(maximum, int(np.count_nonzero(histogram))) - 1):
        benefits = (np.maximum(error[:, None] - distances, 0) * histogram[:, None]).sum(0)
        benefits[chosen] = -1
        candidate = int(benefits.argmax())
        if benefits[candidate] <= 1e-12:
            break
        chosen.append(candidate)
        error = np.minimum(error, distances[:, candidate])
    return sorted(chosen)


def clean_frame(image, palette, config):
    rgba = np.array(image.convert("RGBA"))
    original = rgba.copy()
    # Opt-in for newly drawn flat pixel sprites. Legacy exports retain their
    # exact alpha; this raster rule is never applied to existing sheets.
    if config.get("alpha_mode") == "binary":
        threshold = int(config.get("alpha_threshold", 128))
        rgba[:, :, 3] = np.where(rgba[:, :, 3] >= threshold, 255, 0)
        rgba[:, :, :3][rgba[:, :, 3] == 0] = 0
    mask = rgba[:, :, 3] > 0
    if not mask.any():
        return Image.fromarray(rgba), 0
    colors, reverse = np.unique(rgba[:, :, :3][mask], axis=0, return_inverse=True)
    ids = np.zeros(mask.shape, dtype=np.int16)
    ids[mask] = nearest(colors, oklab(palette))[reverse]
    labs = oklab(palette)
    distance = np.sqrt(((labs[:, None, :] - labs[None, :, :]) ** 2).sum(2))
    lightness = np.abs(labs[:, None, 0] - labs[None, :, 0])
    for _ in range(config["passes"]):
        padded = np.pad(ids, 1, constant_values=-1)
        padded_mask = np.pad(mask, 1)
        counts = np.zeros((len(palette), *mask.shape), dtype=np.uint8)
        opaque = np.zeros(mask.shape, dtype=np.uint8)
        h, w = mask.shape
        for dy, dx in [(y, x) for y in range(3) for x in range(3) if (y, x) != (1, 1)]:
            neighbor = padded[dy:dy+h, dx:dx+w]
            valid = padded_mask[dy:dy+h, dx:dx+w]
            opaque += valid
            for color in range(len(palette)):
                counts[color] += valid & (neighbor == color)
        cost = distance[ids].transpose(2, 0, 1) ** 2 - config.get("smoothness", 0.004) * counts
        winner = cost.argmin(0)
        majority = np.take_along_axis(counts, winner[None], axis=0)[0]
        own = np.take_along_axis(counts, ids[None], axis=0)[0]
        # Preserve silhouettes, thin lines and high-contrast details such as eyes.
        replace = (mask & (opaque >= config["neighbor_minimum"])
                   & (majority >= config["majority_minimum"]) & (own <= 2)
                   & (distance[ids, winner] <= config["color_distance"])
                   & (lightness[ids, winner] <= config["lightness_distance"]))
        ids[replace] = winner[replace]
    rgba[:, :, :3][mask] = palette[ids[mask]]
    # Default exports retain transparent RGB and alpha exactly as before.
    changed = int(np.count_nonzero(np.any(rgba[:, :, :3] != original[:, :, :3], axis=2) & mask))
    return Image.fromarray(rgba), changed


def frame_regions(image, frame_size):
    fw, fh = frame_size or image.size
    if fw < 1 or fh < 1 or image.width % fw or image.height % fh:
        raise ValueError(f"Invalid frame size {frame_size} for {image.size}")
    for y in range(0, image.height, fh):
        for x in range(0, image.width, fw):
            yield (x, y, x + fw, y + fh)


def process_image(image, palette, config, frame_size=None):
    result = image.convert("RGBA").copy()
    changed = 0
    for box in frame_regions(image, frame_size):
        frame, count = clean_frame(image.crop(box), palette, config)
        result.paste(frame, box[:2])
        changed += count
    return result, changed


def discover(characters, categories, all_characters):
    base = SOURCE_ANIMATIONS
    selected = []
    found = set()
    for resource in sorted(base.rglob("sprite_frames.tres")):
        role = resource.parent.relative_to(base).as_posix()
        parts = role.split("/")
        # Effects are processed with their owner, not treated as separate characters.
        if len(parts) != 3 or not is_active_role(role):
            continue
        if categories and parts[0] not in categories:
            continue
        if not all_characters and not any(c in (role, parts[-1]) for c in characters):
            continue
        found.update(c for c in characters if c in (role, parts[-1]))
        resources = [resource] + sorted(resource.parent.glob("**/sprite_frames.tres"))
        selected.append((role, list(dict.fromkeys(resources))))
    missing = set(characters) - found
    if missing:
        raise ValueError("Unknown character IDs/names: " + ", ".join(sorted(missing)))
    return selected


def png_paths(resources):
    paths = set()
    for resource in resources:
        for uri in re.findall(r'path="(res://[^"]+\.png)"', resource.read_text()):
            path = resolve_source(uri)
            if not path.is_file():
                raise ValueError(f"Missing texture: {uri}")
            if not path.resolve().is_relative_to(SOURCE_SPRITES.resolve()):
                raise ValueError(f"Texture outside sprite source: {uri}")
            paths.add(path)
    return sorted(paths)


def visible_colors(image):
    rgba = np.asarray(image.convert("RGBA"))
    return len(np.unique(rgba[:, :, :3][rgba[:, :, 3] > 0], axis=0))


def comparison(samples, path):
    tiles = []
    for label, before, after in samples:
        box = before.getchannel("A").getbbox()
        if box is None:
            continue
        b, a = before.crop(box), after.crop(box)
        factor = max(1, min(6, 200 // max(b.size)))
        b = b.resize((b.width * factor, b.height * factor), Image.Resampling.NEAREST)
        a = a.resize(b.size, Image.Resampling.NEAREST)
        tile = Image.new("RGB", (480, 270), "#181b20")
        draw = ImageDraw.Draw(tile)
        draw.text((12, 8), label, fill="#e8dfcc")
        draw.text((12, 28), f"BEFORE ({visible_colors(before)} colors)", fill="#a59c8d")
        draw.text((252, 28), f"AFTER ({visible_colors(after)} colors)", fill="#c5aa76")
        for offset, im in [(0, b), (240, a)]:
            tile.paste(im, (offset + (240 - im.width) // 2, 54 + (202 - im.height) // 2), im)
        tiles.append(tile)
    sheet = Image.new("RGB", (960, ((len(tiles)+1)//2)*270), "#111519")
    for index, tile in enumerate(tiles):
        sheet.paste(tile, ((index % 2)*480, (index//2)*270))
    sheet.save(path)


def run(args):
    config = json.loads(args.style.read_text())
    palette = np.array([tuple(bytes.fromhex(c)) for c in config["palette"]], dtype=np.uint8)
    if not 1 <= config["character_colors"] <= len(palette):
        raise ValueError("character_colors must be within the global palette size")
    if not 0 <= config["passes"] <= 4:
        raise ValueError("passes must be between 0 and 4")
    output = args.output.resolve()
    if output == ROOT or output.is_relative_to(ROOT / "assets") or (ROOT / "assets").is_relative_to(output):
        raise ValueError("Output must not overwrite or contain original assets")
    selected = discover(args.character, args.category, args.all)
    if not selected:
        raise ValueError("No characters selected")
    # Resolve all inputs before writing anything, including any new effect references.
    jobs = [(role, resources, png_paths(resources)) for role, resources in selected]
    for _, _, paths in jobs:
        if any(p.resolve().is_relative_to(output) for p in paths):
            raise ValueError("Output overlaps inputs")
    output.mkdir(parents=True, exist_ok=True)
    signature = hashlib.sha256(args.style.read_bytes()).hexdigest()
    registry_path = output / "palettes.json"
    registry = json.loads(registry_path.read_text()) if registry_path.exists() else {"style_sha256": signature, "roles": {}}
    if registry["style_sha256"] != signature:
        raise ValueError("Style changed: choose a new output directory to avoid mixing styles")
    original = json.loads((SOURCE_ANIMATIONS / "catalog.json").read_text())
    sizes = {a["source"]: a["frame_size"] for r in original["roles"] for a in r["animations"]}
    report = {"style": config["name"], "style_sha256": signature, "roles": [], "originals_modified": False}
    samples = []
    for role, resources, paths in jobs:
        # Each effect gets its own subset, selected from the same global palette,
        # so bright sparse particles cannot disappear into the owner's dark colors.
        groups = defaultdict(list)
        for path in paths:
            relative = path.relative_to(SOURCE_SPRITES)
            group = "/".join(relative.parts[:4]) if len(relative.parts) > 5 else role
            groups[group].append(path)
        subsets = {}
        for group, files in groups.items():
            if args.rebuild_palettes or group not in registry["roles"]:
                histogram = sum((palette_histogram(Image.open(p), oklab(palette)) for p in files), np.zeros(len(palette)))
                registry["roles"][group] = choose_palette(histogram, oklab(palette), config["character_colors"])
            subsets[group] = palette[registry["roles"][group]]
        role_report = {"id": role, "images": [], "resources": []}
        remap = {}
        for group, files in groups.items():
            for path in files:
                before = Image.open(path).convert("RGBA")
                relative = path.relative_to(SOURCE_SPRITES)
                target = output / "sprites" / relative
                frame_size = sizes.get("res://assets/sprites/" + relative.as_posix())
                after, changed = process_image(before, subsets[group], config, frame_size)
                target.parent.mkdir(parents=True, exist_ok=True)
                after.save(target)
                remap["res://assets/sprites/" + relative.as_posix()] = target
                role_report["images"].append({"source": str(path.relative_to(ROOT)), "output": str(target), "source_sha256": hashlib.sha256(path.read_bytes()).hexdigest(), "output_sha256": hashlib.sha256(target.read_bytes()).hexdigest(), "size": list(before.size), "colors_before": visible_colors(before), "colors_after": visible_colors(after), "changed_pixels": changed, "alpha_unchanged": np.array_equal(np.asarray(before)[:, :, 3], np.asarray(after)[:, :, 3])})
                if group == role and ("idle" in path.as_posix().lower()) and not any(s[0] == role for s in samples):
                    box = next(frame_regions(before, frame_size))
                    samples.append((role, before.crop(box), after.crop(box)))
        if output.is_relative_to(ROOT):
            for resource in resources:
                contents = resource.read_text()
                for source, target in remap.items():
                    contents = contents.replace('path="' + source + '"', 'path="res://' + target.relative_to(ROOT).as_posix() + '"')
                target = output / "animations" / resource.relative_to(SOURCE_ANIMATIONS)
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(contents)
                role_report["resources"].append(str(target))
        report["roles"].append(role_report)
        print(f"{role}: {len(paths)} images", flush=True)
    registry_path.write_text(json.dumps(registry, indent=2) + "\n")
    (output / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    if samples:
        preferred = ["DrownedCaptain", "Evoker", "WarBear", "Ballista", "Banshee", "AstralDevourer", "Windrunner", "Duelist", "Lich", "StormHawk", "Treant", "SilverWolf"]
        samples.sort(key=lambda s: preferred.index(s[0].split("/")[-1]) if s[0].split("/")[-1] in preferred else len(preferred))
        comparison(samples[:args.preview_count], output / "comparison.png")
    print(f"Done: {len(jobs)} characters. Originals unchanged. Output: {output}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    selection = parser.add_mutually_exclusive_group(required=True)
    selection.add_argument("--character", action="append", default=[], help="Name or full category/group/name; repeatable")
    selection.add_argument("--all", action="store_true", help="Process every indexed character and its effects")
    parser.add_argument("--category", action="append", choices=["Humans", "Monsters", "Familiars"], default=[])
    parser.add_argument("--output", type=Path, default=ROOT / ".local/outputs/sprite_cleanup/v1")
    parser.add_argument("--style", type=Path, default=STYLE)
    parser.add_argument("--rebuild-palettes", action="store_true")
    parser.add_argument("--preview-count", type=int, default=12)
    args = parser.parse_args()
    if args.preview_count < 1:
        parser.error("preview-count must be positive")
    try:
        run(args)
    except (ValueError, OSError) as error:
        parser.exit(1, str(error) + "\n")


if __name__ == "__main__":
    main()
