"""Compile target-grid pixel art and hover frames into one atlas per logical size."""
from collections import defaultdict
from hashlib import sha256
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw

from build_icon_index import GENERATED, ROOT, build, display_pack_specs, read

POLICY = read(ROOT / "size_policy.json")
SIZES = POLICY["general_sizes"]
PURPOSES = POLICY["general_purposes"]


def open_art(path):
    if path.suffix == ".png":
        return Image.open(path).convert("RGBA")
    svg = ET.parse(path).getroot()
    image = Image.new("RGBA", (int(svg.get("width")), int(svg.get("height"))))
    draw = ImageDraw.Draw(image)
    for shape in svg.iter():
        if shape.tag.rsplit("}", 1)[-1] != "rect":
            continue
        x, y, w, h = (int(shape.get(key, "0")) for key in ("x", "y", "width", "height"))
        draw.rectangle((x, y, x + w - 1, y + h - 1), fill=shape.get("fill"))
    if not image.getbbox():
        raise ValueError(f"{path}: no supported pixel rectangles")
    return image


def axis_weights(source, target):
    for offset in range(target):
        left, right = offset * source, (offset + 1) * source
        yield [(i, min(right, (i + 1) * target) - max(left, i * target))
               for i in range(left // target, (right - 1) // target + 1)]


def fit(source, size, *, preserve_translucent=False):
    """Draw a hard palette pixel from area coverage, with extra weight on narrow ink."""
    if size % source.width == 0 and size % source.height == 0:
        return source.resize((size, size), Image.Resampling.NEAREST)
    image = Image.new("RGBA", (size, size))
    source_pixels = source.load()
    target = image.load()
    cols, rows = list(axis_weights(source.width, size)), list(axis_weights(source.height, size))
    area = source.width * source.height
    ink_limit = 150 if preserve_translucent else 90
    for y, ys in enumerate(rows):
        for x, xs in enumerate(cols):
            colors = defaultdict(int)
            coverage = 0
            for sy, yw in ys:
                for sx, xw in xs:
                    color = source_pixels[sx, sy]
                    if color[3] == 0:
                        continue
                    weight = xw * yw * (255 if preserve_translucent else color[3])
                    coverage += weight
                    colors[color] += weight * (5 if max(color[:3]) < ink_limit else 4)
            if coverage * 3 >= area * 255:
                target[x, y] = max(colors, key=colors.get)
    return image


def compile_display_packs(target, sources, source):
    result = {}
    for group, spec in display_pack_specs(ROOT).items():
        for metadata in (spec["config"], spec["catalog"]):
            sources[metadata] = sha256((ROOT / metadata).read_bytes()).hexdigest()
        images = {name: source(ROOT / name) for name in {row[0] for row in spec["entries"].values()}}
        normal = source(ROOT / spec["normal"]) if "normal" in spec else None
        columns = 8
        cells = {id: (i % columns, i // columns) for i, id in enumerate(sorted(spec["entries"]))}
        rows = (len(cells) + columns - 1) // columns
        atlases, normals = {}, {}
        for size in read(ROOT / spec["config"])["sizes"]:
            cell = size + 2
            sheet = Image.new("RGBA", (columns * cell, rows * cell))
            normal_sheet = Image.new("RGBA", sheet.size) if normal is not None else None
            for id, (x, y) in cells.items():
                image_name, region = spec["entries"][id]
                image = images[image_name]
                offset = (x * cell + 1, y * cell + 1)
                if region:
                    left, top, width, height = region
                    crop = (left, top, left + width, top + height)
                    image = image.crop(crop)
                    normal_sheet.paste(normal.crop(crop).resize((size, size), Image.Resampling.NEAREST), offset)
                sheet.paste(fit(image, size), offset)
            output = target / f"{group}-{size}.png"
            sheet.save(output, optimize=True)
            atlases[str(size)] = sha256(output.read_bytes()).hexdigest()
            if normal_sheet is not None:
                output = target / f"landmark-normals-{size}.png"
                normal_sheet.save(output, optimize=True)
                normals[str(size)] = sha256(output.read_bytes()).hexdigest()
        result[group] = {"atlases": atlases, "normals": normals, "cells": cells}
    return result


def compile_small_stamps(target, sources, source):
    # Keep the original slot numbering shared by all three stamp states.
    sheet = source(ROOT / "almanac/stamps.png")
    tile, size = 24, 14
    columns, rows = sheet.width // tile, sheet.height // tile
    atlas = Image.new("RGBA", (columns * size, rows * size))
    for y in range(rows):
        for x in range(columns):
            left, top = x * tile, y * tile
            frame = sheet.crop((left, top, left + tile, top + tile))
            atlas.paste(fit(frame, size, preserve_translucent=True), (x * size, y * size))

    table_path = "almanac/stamps.tres"
    overrides_path = "almanac/sizes/stamps-14.json"
    for name in (table_path, overrides_path):
        sources[name] = sha256((ROOT / name).read_bytes()).hexdigest()
    table = (ROOT / table_path).read_text()
    keys = dict(re.findall(r'^"([^"]+)": SubResource\("([^"]+)"\)', table, re.M))
    regions = {name: (int(x), int(y)) for name, x, y in re.findall(
        r'\[sub_resource type="AtlasTexture" id="([^"]+)"\]\natlas = [^\n]+\nregion = Rect2\((\d+), (\d+), 24, 24\)',
        table)}
    overrides = read(ROOT / overrides_path)
    palette = {token: tuple(bytes.fromhex(color)) for token, color in overrides["palette"].items()}
    palette["."] = (0, 0, 0, 0)
    slots = set()
    for key, pixels in overrides["tiles"].items():
        x, y = regions[keys[key]]
        if (x, y) in slots or len(pixels) != size or any(len(row) != size for row in pixels):
            raise ValueError(f"{key}: expected a single {size} × {size} override per stamp slot.")
        slots.add((x, y))
        frame = Image.new("RGBA", (size, size))
        frame.putdata([palette[token] for row in pixels for token in row])
        atlas.paste(frame, (x // tile * size, y // tile * size))
    path = target / "almanac-stamps-14.png"
    atlas.save(path, optimize=True)
    return sha256(path.read_bytes()).hexdigest()


def main():
    catalogue = json.loads(build(include_sizes=False)["source/catalog.json"])["icons"]
    entries, sources = {}, {}
    tiles = {size: {} for size in SIZES}

    def source(path):
        sources[path.relative_to(ROOT).as_posix()] = sha256(path.read_bytes()).hexdigest()
        return open_art(path)

    for key, info in sorted(catalogue.items()):
        if info["category"] not in PURPOSES:
            continue
        path = ROOT / info["source"]
        original = source(path)
        config = path.parent / "icon.json"
        settings = read(config) if config.is_file() else {}
        extra_sizes = settings.get("display_sizes", [])
        if any(type(size) is not int or size in SIZES or not 1 <= size <= 128 for size in extra_sizes):
            raise ValueError(f"{config}: display_sizes must list only additional integer sizes")
        if config.is_file():
            sources[config.relative_to(ROOT).as_posix()] = sha256(config.read_bytes()).hexdigest()
        supported = sorted(set(SIZES) | set(extra_sizes))
        still = []
        if info.get("frames"):
            hover = path.parent / "hover.png"
            clip = source(hover)
            edge, count = settings.get("frame_size", 48), settings.get("frames", 16)
            columns = clip.width // edge
            for i in range(count):
                left, top = i % columns * edge, i // columns * edge
                still.append(clip.crop((left, top, left + edge, top + edge)))
        entries[key] = {"row": len(entries), "frames": len(still), "sizes": supported}
        for size in supported:
            rows = tiles.setdefault(size, {})
            override = path.parent / "sizes" / f"{size}.png"
            if size in extra_sizes and not override.is_file():
                raise ValueError(f"{override}: additional sizes require dedicated static artwork")
            neutral = source(override) if override.is_file() else fit(original, size)
            if neutral.size != (size, size) or not neutral.getbbox():
                raise ValueError(f"{override}: expected nonempty {size} × {size} size art")
            sized_frames = [neutral]
            if still:
                override = path.parent / "sizes" / f"{size}-hover.png"
                if override.is_file():
                    strip = source(override)
                    if strip.size != (size * len(still), size):
                        raise ValueError(f"{override}: expected a single row of {len(still)} frames")
                    sized_frames += [strip.crop((i * size, 0, (i + 1) * size, size)) for i in range(len(still))]
                else:
                    if size in extra_sizes:
                        raise ValueError(f"{override}: additional sizes require matching hover artwork")
                    sized_frames += [fit(frame, size) for frame in still]
                sized_frames[1] = sized_frames[-1] = neutral
            rows[entries[key]["row"]] = sized_frames

    target = GENERATED / "sizes"
    target.mkdir(exist_ok=True)
    output = {}
    for size, rows in tiles.items():
        cell = size + 2
        atlas = Image.new("RGBA", (max(map(len, rows.values())) * cell, len(entries) * cell))
        for row, frames in rows.items():
            for column, frame in enumerate(frames):
                atlas.paste(frame, (column * cell + 1, row * cell + 1))
        path = target / f"{size}.png"
        atlas.save(path, optimize=True)
        output[str(size)] = sha256(path.read_bytes()).hexdigest()

    pack = read(ROOT / "items/pack.json")
    sources["items/pack.json"] = sha256((ROOT / "items/pack.json").read_bytes()).hexdigest()
    sheet = source(ROOT / "items" / pack["atlas"])
    edge = pack["tile"]
    item_output = {}
    for size in POLICY["item_sizes"]:
        cell = size + 2
        atlas = Image.new("RGBA", (sheet.width // edge * cell, sheet.height // edge * cell))
        for column, row in pack["cells"].values():
            left, top = column * edge, row * edge
            frame = sheet.crop((left, top, left + edge, top + edge))
            atlas.paste(fit(frame, size), (column * cell + 1, row * cell + 1))
        path = target / f"items-{size}.png"
        atlas.save(path, optimize=True)
        item_output[str(size)] = sha256(path.read_bytes()).hexdigest()
    display = compile_display_packs(target, sources, source)
    stamps = compile_small_stamps(target, sources, source)
    manifest = {"entries": entries, "sources": sources, "atlases": output, "items": item_output,
                "display": display, "almanac-stamps-14.png": stamps}
    (target / "manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    project = ROOT.parent.parent
    preview = project / ".local/artifacts/icon-sizes.png"
    preview.parent.mkdir(parents=True, exist_ok=True)
    overview = Image.new("RGB", (680, len(entries) * 27 + 29), "#f4ead3")
    caption = ImageDraw.Draw(overview)
    for column, size in enumerate(SIZES):
        caption.text((175 + column * 71, 9), str(size), "#3e2d21")
        for row, (key, frames) in enumerate(zip(entries, tiles[size].values())):
            top = row * 27 + 28
            frame = frames[0]
            overview.paste(frame, (175 + column * 71, top), frame)
            if column == 0:
                caption.text((10, top + 2), key, "#3e2d21")
    overview.save(preview)


if __name__ == "__main__":
    main()
