"""Compile assets/icons into exportable Godot references. Run after adding artwork."""

from pathlib import Path
import argparse
import json
import re
import struct

ROOT = Path(__file__).resolve().parents[2] / "assets/icons"
GENERATED = ROOT / "_generated"
PURPOSES = (
    "controls",
    "resources",
    "items",
    "keepsakes",
    "combat",
    "camp",
    "expedition",
    "achievements",
    "almanac",
    "system",
    "application",
)


def read(path):
    def unique_fields(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError(f"{path}: duplicate JSON key {key}")
            result[key] = value
        return result

    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_fields)


def dump(value):
    return json.dumps(value, indent=2, ensure_ascii=False) + "\n"


def table(name, entries):
    return (
        "const "
        + name
        + " := {\n"
        + "".join(f'\t"{key}": {value},\n' for key, value in sorted(entries.items()))
        + "}\n\n"
    )


def preload(path):
    return f'preload("res://assets/icons/{path}")'


def png_size(path):
    with path.open("rb") as image:
        header = image.read(24)
    if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path}: invalid PNG header")
    return struct.unpack(">II", header[16:24])


def build_regions(root, reserved):
    """All atlas packs use a qualified ID to reference a shared region."""
    regions = {}
    for key, entry in read(root / "expedition/landmarks/landmarks.json").items():
        regions["expedition/" + key] = (entry["atlas"], entry["region"])
    for purpose in PURPOSES:
        for path in sorted((root / purpose).rglob("pack.json")):
            pack = read(path)
            atlas = path.parent / pack["atlas"]
            if not atlas.resolve().is_relative_to(path.parent.resolve()):
                raise ValueError(f"{path}: atlas must be in the pack directory")
            width, height = png_size(atlas)
            tile = pack["tile"]
            for key, (column, row) in pack["cells"].items():
                id = f"{purpose}/{key}"
                if id in regions or id in reserved:
                    raise ValueError(f"{path}: duplicate icon {id}")
                if (
                    tile <= 0
                    or min(column, row) < 0
                    or (column + 1) * tile > width
                    or (row + 1) * tile > height
                ):
                    raise ValueError(f"{path}: cell outside atlas for {id}")
                regions[id] = (
                    atlas.relative_to(root).as_posix(),
                    [column * tile, row * tile, tile, tile],
                )
    lines = ['[gd_resource type="Resource" format=3]', ""]
    atlases = {
        atlas: str(i + 1)
        for i, atlas in enumerate(sorted({atlas for atlas, _ in regions.values()}))
    }
    for atlas, number in atlases.items():
        lines.append(
            f'[ext_resource type="Texture2D" path="res://assets/icons/{atlas}" id="{number}"]'
        )
    entries = []
    for i, (key, (atlas, rect)) in enumerate(sorted(regions.items())):
        region = ", ".join(map(str, rect))
        lines.extend(
            [
                "",
                f'[sub_resource type="AtlasTexture" id="region_{i}"]',
                f'atlas = ExtResource("{atlases[atlas]}")',
                f"region = Rect2({region})",
                "filter_clip = true",
            ]
        )
        entries.append(f'"{key}": SubResource("region_{i}"),')
    return "\n".join(
        [*lines, "", "[resource]", "metadata/textures = {", *entries, "}", ""]
    )


def build(root=ROOT):
    symbols, aliases, catalog, metadata, clips = {}, {}, {}, {}, {}
    qualified, badges = {}, {}
    for purpose in PURPOSES:
        for package in sorted((root / purpose).glob("*/")):
            files = list(package.glob("icon.*"))
            images = [p for p in files if p.suffix in (".svg", ".png")]
            if (
                not images
                and not (package / "icon.json").exists()
                and not (package / "hover.png").exists()
            ):
                continue
            if len(images) != 1 or not re.fullmatch("[a-z][a-z0-9_]*", package.name):
                raise ValueError(
                    f"{package}: expected a lower-case ID and one icon.svg or icon.png"
                )
            info = (
                read(package / "icon.json") if (package / "icon.json").exists() else {}
            )
            key = info.pop("alias", f"{purpose}__{package.name}")
            if not re.fullmatch("[a-z][a-z0-9_]*", key):
                raise ValueError(f"{package}: invalid legacy symbol {key}")
            if key in symbols:
                raise ValueError(f"Duplicate short icon ID {key}")
            source = images[0].relative_to(root).as_posix()
            symbols[key] = preload(source)
            if purpose == "achievements":
                badges[package.name] = symbols[key]
            aliases[f"{purpose}/{package.name}"] = json.dumps(key)
            entry = {"category": purpose, "source": source}
            hover = package / "hover.png"
            if hover.exists():
                atlas = hover.relative_to(root).as_posix()
                width, height = png_size(hover)
                size = info.get("frame_size", 48)
                count = info.get("frames", 16)
                duration = info.get("duration", 0.8)
                if (
                    min(size, count, duration) <= 0
                    or width % size
                    or height % size
                    or count > width // size * (height // size)
                ):
                    raise ValueError(f"{hover}: invalid frame dimensions or timing")
                clips[key] = (atlas, size, count, width // size, duration)
                entry["frames"] = atlas
                metadata[key] = dict(info, atlas=atlas)
            catalog[key] = entry

    for folder, manifest in [
        ("expedition/landmarks", "landmarks.json"),
        ("achievements/categories", "manifest.json"),
    ]:
        for key, info in read(root / folder / manifest).items():
            metadata[key] = info
            catalog[key] = dict(
                category=folder, source=info["source"], frames=info["atlas"]
            )
            if (
                not (root / info["source"]).is_file()
                or not (root / info["atlas"]).is_file()
            ):
                raise ValueError(f"{key}: missing pack artwork")
            if folder.startswith("achievements"):
                qualified["achievements/" + key] = preload(info["atlas"])
    for family in ["achievements", "almanac", "application"]:
        for path in sorted((root / family).glob("*")):
            if path.suffix not in [".png", ".svg"]:
                continue
            key = f"{family}/{path.stem}"
            if key in aliases:
                raise ValueError(f"{path}: duplicate qualified icon ID {key}")
            if (
                family == "application"
                and path.suffix == ".svg"
                and path.with_suffix(".png").exists()
            ):
                continue
            qualified[key] = preload(path.relative_to(root))
            if family == "achievements":
                badges[path.stem] = qualified[key]
    pack = read(root / "items/pack.json")
    slots = {k: f"Vector2i({x}, {y})" for k, (x, y) in pack["cells"].items()}
    gd = "# Generated by tools/icons/build_icon_index.py\nextends RefCounted\n\n"
    gd += (
        table("SYMBOLS", symbols)
        + table("QUALIFIED_SYMBOLS", aliases)
        + table("PACK_TEXTURES", qualified)
    )
    resource_aliases = {
        id.split("/")[1]: symbol
        for id, symbol in aliases.items()
        if id.startswith("resources/")
    }
    gd += table("RESOURCE_ALIASES", resource_aliases)
    providers = {}
    for purpose in PURPOSES:
        path = root / purpose / "provider.json"
        if path.exists():
            script = path.parent / read(path)["script"]
            if script.parent != path.parent or not script.is_file():
                raise ValueError(f"{path}: missing local provider script")
            providers[purpose] = preload(script.relative_to(root))
    gd += table("PROVIDERS", providers)
    gd += table("BADGES", badges) + table("ITEM_SLOTS", slots)
    gd += f"const ITEM_ATLAS := {preload('items/' + pack['atlas'])}\nconst ITEM_TILE := {pack['tile']}\n"
    bank = ['[gd_resource type="SpriteFrames" format=3 uid="uid://bm7px7g4vw1sr"]', ""]
    animations = []
    for key, (path, size, count, columns, duration) in sorted(clips.items()):
        bank.append(
            f'[ext_resource type="Texture2D" path="res://assets/icons/{path}" id="atlas_{key}"]'
        )
    for key, (_, size, count, columns, duration) in sorted(clips.items()):
        frames = []
        for i in range(count):
            bank.extend(
                [
                    "",
                    f'[sub_resource type="AtlasTexture" id="{key}_{i}"]',
                    f'atlas = ExtResource("atlas_{key}")',
                    f"region = Rect2({i % columns * size}, {i // columns * size}, {size}, {size})",
                    "filter_clip = true",
                ]
            )
            frames.append(
                '{"duration": 1.0, "texture": SubResource("'
                + key
                + "_"
                + str(i)
                + '")}'
            )
        animations.append(
            '{"frames": ['
            + ", ".join(frames)
            + f'], "loop": false, "name": &"{key}", "speed": {count / duration:.8f}'
            + "},"
        )
    bank.extend(["", "[resource]", "animations = [", *animations, "]", ""])
    regions = build_regions(root, aliases.keys() | qualified.keys())
    gd += 'static var REGIONS: Dictionary = preload("res://assets/icons/_generated/regions.tres").get_meta("textures")\n'
    captions = {k: metadata.get(k, {}).get("caption", k) for k in catalog}
    return {
        "regions.tres": regions,
        "index.gd": gd,
        "icon_animations.tres": "\n".join(bank),
        "source/catalog.json": dump({"version": 2, "icons": catalog}),
        "source/manifest.json": dump(captions),
        "frames/manifest.json": dump(metadata),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    for name, content in build().items():
        path = GENERATED / name
        if args.check:
            if not path.exists() or path.read_text() != content:
                raise SystemExit(
                    f"Stale {path}. Run python3 tools/icons/build_icon_index.py"
                )
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content)


if __name__ == "__main__":
    main()
