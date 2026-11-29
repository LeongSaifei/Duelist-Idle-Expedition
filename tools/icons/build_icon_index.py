"""Compile assets/icons into exportable Godot references. Run after adding artwork."""

from pathlib import Path
import argparse
import json
import re
import struct
import tempfile
import os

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


class Directory:
    def __init__(self, root):
        self.root = root
        self.entries = {}

    def add(self, id, owner, **fields):
        source = owner.relative_to(self.root).as_posix()
        if id in self.entries:
            previous = self.entries[id]["owner"]
            raise ValueError(f"duplicate icon {id}: {previous} and {source}")
        self.entries[id] = {"owner": source, **fields}


def build_regions(root, directory):
    """All atlas packs use a qualified ID to reference a shared region."""
    regions = {}
    for key, entry in read(root / "expedition/landmarks/landmarks.json").items():
        directory.add(
            "expedition/" + key,
            root / "expedition/landmarks/landmarks.json",
            image=entry["atlas"],
            region=entry["region"],
        )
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
                directory.add(
                    id,
                    path,
                    image=atlas.relative_to(root).as_posix(),
                    region=[column * tile, row * tile, tile, tile],
                    sheet=[width, height],
                )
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
    directory = Directory(root)
    surfaces = {}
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
            id = f"{purpose}/{package.name}"
            directory.add(
                id,
                images[0],
                image=images[0].relative_to(root).as_posix(),
                animated=(package / "hover.png").exists(),
            )
            key = info.pop("alias", f"{purpose}__{package.name}")
            if not re.fullmatch("[a-z][a-z0-9_]*", key):
                raise ValueError(f"{package}: invalid legacy symbol {key}")
            source = images[0].relative_to(root).as_posix()
            if key in symbols:
                raise ValueError(
                    f"Duplicate short icon ID {key}: {catalog[key]['source']} and {source}"
                )
            surface = info.pop(
                "dark_surface",
                "dark_ivory" if purpose in ("controls", "system") else "dark_color",
            )
            if surface not in ("dark_color", "dark_ivory"):
                raise ValueError(f"{package}: invalid dark_surface {surface}")
            surfaces[key] = surfaces[id] = json.dumps(surface)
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
                directory.add(
                    "achievements/" + key, root / folder / manifest, image=info["atlas"]
                )
                qualified["achievements/" + key] = preload(info["atlas"])
    for family in ["achievements", "almanac", "application"]:
        for path in sorted((root / family).glob("*")):
            if path.suffix not in [".png", ".svg"]:
                continue
            key = f"{family}/{path.stem}"
            if (
                family == "application"
                and path.suffix == ".svg"
                and path.with_suffix(".png").exists()
            ):
                continue
            directory.add(key, path, image=path.relative_to(root).as_posix())
            qualified[key] = preload(path.relative_to(root))
            if family == "achievements":
                badges[path.stem] = qualified[key]
    pack = read(root / "items/pack.json")
    slots = {k: f"Vector2i({x}, {y})" for k, (x, y) in pack["cells"].items()}
    gd = "# Generated by tools/icons/build_icon_index.py\n@tool\nextends RefCounted\n\n"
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
    by_id = {}
    for purpose in PURPOSES:
        path = root / purpose / "provider.json"
        if path.exists():
            script = path.parent / read(path)["script"]
            if script.parent != path.parent or not script.is_file():
                raise ValueError(f"{path}: missing local provider script")
            providers[purpose] = preload(script.relative_to(root))
            config = read(path)
            for series in config["series"]:
                if "table" in series:
                    rows = read(root.parent.parent / series["table"])[series["field"]]
                    keys = [row["id"] for row in rows]
                else:
                    keys = [series["prefix"] + str(i) for i in range(series["count"])]
                for key in keys:
                    id = f"{purpose}/{key}"
                    directory.add(
                        id, path, provider=purpose, variants=series.get("variants", [])
                    )
                    by_id[id] = json.dumps(purpose)
    stamp_pack = root / "almanac/stamps.tres"
    stamps = {}
    for key in re.findall(r'^"([^"]+)": SubResource\(', stamp_pack.read_text(), re.M):
        name, _, variant = key.partition("/")
        stamps.setdefault(name, []).append(variant or "default")
    for key, variants in stamps.items():
        directory.add("almanac/" + key, stamp_pack, variants=variants)
    gd += table("PROVIDER_IDS", by_id)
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
    regions = build_regions(root, directory)
    gd += 'static var REGIONS: Dictionary = preload("res://assets/icons/_generated/regions.tres").get_meta("textures")\n'
    for id, symbol in aliases.items():
        if (
            id.startswith("resources/")
            and "items/" + json.loads(symbol) in directory.entries
        ):
            directory.entries[id]["variants"] = ["inventory"]
    captions = {k: metadata.get(k, {}).get("caption", k) for k in catalog}
    return {
        "directory.json": dump(dict(sorted(directory.entries.items()))),
        "palette.gd": "@tool\nextends RefCounted\n\n"
        + table("SURFACES", surfaces).rstrip()
        + "\n",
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
    outputs = build()
    changed = {
        name: text
        for name, text in outputs.items()
        if not (GENERATED / name).exists() or (GENERATED / name).read_text() != text
    }
    if args.check and changed:
        raise SystemExit(
            f"Stale icon outputs: {', '.join(changed)}. Run python3 tools/icons/build_icon_index.py"
        )
    if changed:
        publish(GENERATED, changed)


def publish(destination, outputs):
    """Stage every output before replacing any live file; restore on write failure."""
    destination.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination, prefix=".build-") as temp:
        staging = Path(temp)
        replaced = []
        for name, text in outputs.items():
            file = staging / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(text, encoding="utf-8")
        try:
            for name in outputs:
                target = destination / name
                target.parent.mkdir(parents=True, exist_ok=True)
                previous = target.read_bytes() if target.exists() else None
                os.replace(staging / name, target)
                replaced.append((target, previous))
        except OSError:
            for target, previous in reversed(replaced):
                if previous is None:
                    target.unlink()
                else:
                    target.write_bytes(previous)
            raise


if __name__ == "__main__":
    main()
