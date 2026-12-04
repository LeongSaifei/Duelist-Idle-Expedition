"""Compile assets/icons into exportable Godot references. Run after adding artwork."""

from pathlib import Path
from hashlib import sha256
from fnmatch import fnmatchcase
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


def display_pack_specs(root):
    badges = read(root / "achievements/manifest.json")["entries"]
    categories = read(root / "achievements/categories/manifest.json")
    landmarks = read(root / "expedition/landmarks/landmarks.json")
    return {
        "achievements": {
            "config": "achievements/display.json",
            "catalog": "achievements/manifest.json",
            "entries": {f"achievements/{key}": (f"achievements/{row['file']}", None) for key, row in badges.items()},
        },
        "achievement-categories": {
            "config": "achievements/categories/display.json",
            "catalog": "achievements/categories/manifest.json",
            "entries": {f"achievements/{key}": (row["atlas"], None) for key, row in categories.items()},
        },
        "landmarks": {
            "config": "expedition/landmarks/display.json",
            "catalog": "expedition/landmarks/landmarks.json",
            "entries": {f"expedition/{key}": (row["atlas"], row["region"]) for key, row in landmarks.items()},
            "normal": "../expedition/map/frames/layers/landmarks_normal.png",
        },
    }


def build_sizes(root, catalog, directory):
    policy = read(root / "size_policy.json")
    generated = root / "_generated" / "sizes"
    manifest = read(generated / "manifest.json")
    common = {key: info for key, info in catalog.items() if info["category"] in policy["general_purposes"]}
    if set(common) != set(manifest["entries"]):
        raise ValueError("Size atlases do not cover every general icon. Run tools/icons/build_icon_sizes.py.")
    available = {size for entry in manifest["entries"].values() for size in entry["sizes"]}
    if set(map(int, manifest["atlases"])) != available or set(map(int, manifest["items"])) != set(policy["item_sizes"]):
        raise ValueError("Size atlas dimensions disagree with the size policy.")
    for name, digest in manifest["sources"].items():
        if sha256((root / name).read_bytes()).hexdigest() != digest:
            raise ValueError(f"{name}: artwork changed. Rebuild the icon sizes.")
    tracked = set(manifest["sources"])
    for key, info in common.items():
        source = root / info["source"]
        paths = [source, *source.parent.glob("sizes/*.png")]
        config = source.parent / "icon.json"
        settings = {}
        if config.is_file():
            paths.append(config)
            settings = read(config)
        if info.get("frames"):
            paths.append(root / info["frames"])
        expected_sizes = sorted(set(policy["general_sizes"]) | set(settings.get("display_sizes", [])))
        entry = manifest["entries"][key]
        if entry["sizes"] != expected_sizes or entry["frames"] != (settings.get("frames", 16) if info.get("frames") else 0):
            raise ValueError(f"{source}: registered sizes or animation frames have not been compiled.")
        if any(path.relative_to(root).as_posix() not in tracked for path in paths):
            raise ValueError(f"{source}: uncompiled size artwork.")
    for group, prefix in [("atlases", ""), ("items", "items-")]:
        for size, digest in manifest[group].items():
            if sha256((generated / f"{prefix}{size}.png").read_bytes()).hexdigest() != digest:
                raise ValueError(f"{group} {size}: generated size atlas was modified.")
    stamp_atlas = "almanac-stamps-14.png"
    stamp_sources = {"almanac/stamps.png", "almanac/stamps.tres", "almanac/sizes/stamps-14.json"}
    if not stamp_sources <= tracked or sha256((generated / stamp_atlas).read_bytes()).hexdigest() != manifest.get(stamp_atlas):
        raise ValueError("Almanac stamps: regenerate the 14 px size atlas.")
    rows = {key: str(value["row"]) for key, value in manifest["entries"].items()}
    by_image = {info["source"]: manifest["entries"][key]["sizes"] for key, info in common.items()}
    displays, display_atlases, landmark_normals = {}, {}, {}
    for group, spec in display_pack_specs(root).items():
        saved = manifest["display"][group]
        sizes = read(root / spec["config"])["sizes"]
        if set(map(int, saved["atlases"])) != set(sizes) or set(saved["cells"]) != set(spec["entries"]):
            raise ValueError(f"{group}: out-of-date display atlas coverage.")
        required = {spec["config"], spec["catalog"], *(image for image, _ in spec["entries"].values())}
        if "normal" in spec:
            required.add(spec["normal"])
            if set(map(int, saved["normals"])) != set(sizes):
                raise ValueError(f"{group}: missing display normal atlases.")
        if not required <= tracked:
            raise ValueError(f"{group}: untracked display source artwork.")
        for kind, files in ((group, saved["atlases"]), ("landmark-normals", saved.get("normals", {}))):
            for size, digest in files.items():
                name = f"{kind}-{size}.png"
                width, height = png_size(generated / name)
                cell = int(size) + 2
                if sha256((generated / name).read_bytes()).hexdigest() != digest or any(
                    min(x, y) < 0 or (x + 1) * cell > width or (y + 1) * cell > height
                    for x, y in saved["cells"].values()
                ):
                    raise ValueError(f"{name}: modified or invalid display atlas.")
                reference = preload(f"_generated/sizes/{name}")
                if kind == group:
                    display_atlases[f"{group}/{size}"] = reference
                else:
                    landmark_normals[size] = reference
        for id, (x, y) in saved["cells"].items():
            displays[id] = f'["{group}", Vector2i({x}, {y})]'
            directory.entries[id]["sizes"] = sizes
    for id, entry in directory.entries.items():
        if "sizes" in entry:
            continue
        if entry.get("image") in by_image:
            entry["sizes"] = by_image[entry["image"]]
        elif id.startswith(("items/", "keepsakes/")):
            entry["sizes"] = policy["item_sizes"]
        else:
            specialty = {size for pattern, sizes in policy["specialty"].items() if fnmatchcase(id, pattern) for size in sizes}
            if specialty:
                entry["sizes"] = sorted(specialty, key=str)
        if "inventory" in entry.get("variants", []):
            entry["variant_sizes"] = {"inventory": policy["item_sizes"]}
    return (
        "# Generated by tools/icons/build_icon_index.py\n@tool\nextends RefCounted\n\n"
        + "const GENERAL_SIZES := " + json.dumps(policy["general_sizes"]) + "\n"
        + "const ITEM_SIZES := " + json.dumps(policy["item_sizes"]) + "\n"
        + table("SPECIALTY", {key: json.dumps(sizes) for key, sizes in policy["specialty"].items()})
        + table("ROWS", rows)
        + table("EXTRA", {key: json.dumps([size for size in entry["sizes"] if size not in policy["general_sizes"]])
                          for key, entry in manifest["entries"].items() if len(entry["sizes"]) > len(policy["general_sizes"])})
        + table("GENERAL", {size: preload(f"_generated/sizes/{size}.png") for size in manifest["atlases"]})
        + table("ITEMS", {size: preload(f"_generated/sizes/items-{size}.png") for size in manifest["items"]})
        + f"const ALMANAC_STAMPS_SMALL := {preload('_generated/sizes/' + stamp_atlas)}\n"
        + table("DISPLAY_CELLS", displays)
        + table("TEXT_SOURCE_SIZES", {
            id: json.dumps([size for size in entry["sizes"] if isinstance(size, int)])
            for id, entry in directory.entries.items()
            if entry.get("sizes") and id not in displays
            and not id.startswith(("items/", "keepsakes/"))
            and entry.get("image") not in by_image
        })
        + table("DISPLAY_ATLASES", display_atlases)
        + table("LANDMARK_NORMALS", landmark_normals).removesuffix("\n")
    )


def build(root=ROOT, include_sizes=True):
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
            symbols[key] = json.dumps("res://assets/icons/" + source)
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
                qualified["achievements/" + key] = json.dumps("res://assets/icons/" + info["atlas"])
    for family in ["achievements", "almanac", "application"]:
        for path in sorted((root / family).glob("*")):
            if path.suffix not in [".png", ".svg"]:
                continue
            if family == "almanac" and path.name == "stamps.png":
                continue
            key = f"{family}/{path.stem}"
            if (
                family == "application"
                and path.suffix == ".svg"
                and path.with_suffix(".png").exists()
            ):
                continue
            directory.add(key, path, image=path.relative_to(root).as_posix())
            qualified[key] = json.dumps("res://assets/icons/" + path.relative_to(root).as_posix())
            if family == "achievements":
                badges[path.stem] = qualified[key]
    pack = read(root / "items/pack.json")
    slots = {k: f"Vector2i({x}, {y})" for k, (x, y) in pack["cells"].items()}
    gd = "# Generated by tools/icons/build_icon_index.py\n@tool\nextends RefCounted\n\n"
    gd += (
        table("SYMBOL_PATHS", symbols)
        + table("QUALIFIED_SYMBOLS", aliases)
        + table("PACK_PATHS", qualified)
    )
    resource_aliases = {
        id.split("/")[1]: symbol
        for id, symbol in aliases.items()
        if id.startswith("resources/")
    }
    gd += table("RESOURCE_ALIASES", resource_aliases)
    providers = {}
    by_id = {}
    sized_provider_ids = {}
    for purpose in PURPOSES:
        path = root / purpose / "provider.json"
        if path.exists():
            script = path.parent / read(path)["script"]
            if script.parent != path.parent or not script.is_file():
                raise ValueError(f"{path}: missing local provider script")
            providers[purpose] = preload(script.relative_to(root).as_posix())
            config = read(path)
            for series in config["series"]:
                if "table" in series:
                    rows = read(root.parent.parent / series["table"])[series["field"]]
                    where = series.get("where", {})
                    if where:
                        rows = [row for row in rows if all(row.get(k) == v for k, v in where.items())]
                    keys = [row["id"] for row in rows]
                elif "keys" in series:
                    keys = list(series["keys"])
                else:
                    keys = [series["prefix"] + str(i) for i in range(series["count"])]
                variants = series.get("variants", [])
                sizes = series.get("sizes")
                if sizes is not None and (
                    not isinstance(sizes, list)
                    or not sizes
                    or any(type(size) is not int or size <= 0 for size in sizes)
                    or sizes != sorted(set(sizes))
                ):
                    raise ValueError(f"{path}: provider sizes must be positive, unique and sorted")
                for key in keys:
                    id = f"{purpose}/{key}"
                    fields = dict(provider=purpose, variants=variants)
                    if sizes is not None:
                        fields["sizes"] = sizes
                        sized_provider_ids[id] = json.dumps(dict(sizes=sizes, variants=variants))
                    directory.add(id, path, **fields)
                    by_id[id] = json.dumps(purpose)
    stamp_pack = root / "almanac/stamps.tres"
    stamps = {}
    for key in re.findall(r'^"([^"]+)": SubResource\(', stamp_pack.read_text(), re.M):
        name, _, variant = key.partition("/")
        stamps.setdefault(name, []).append(variant or "default")
    for key, variants in stamps.items():
        directory.add("almanac/" + key, stamp_pack, variants=variants)
    gd += table("PROVIDER_IDS", by_id)
    gd += table("SIZED_PROVIDER_IDS", sized_provider_ids)
    gd += table("PROVIDERS", providers)
    gd += table("BADGE_PATHS", badges) + table("ITEM_SLOTS", slots)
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
    # Playback needs only the selected sheet. Keep timing and coordinates in
    # sync with the complete SpriteFrames resource generated above.
    gd += table("HOVER_CLIPS", {
        key: json.dumps({"sheet": "res://assets/icons/" + path, "size": size,
                         "columns": columns, "count": count, "fps": round(count / duration, 8)})
        for key, (path, size, count, columns, duration) in clips.items()
    })
    regions = build_regions(root, directory)
    gd += 'static var REGIONS: Dictionary = preload("res://assets/icons/_generated/regions.tres").get_meta("textures")\n'
    for id, symbol in aliases.items():
        if (
            id.startswith("resources/")
            and "items/" + json.loads(symbol) in directory.entries
        ):
            directory.entries[id]["variants"] = ["inventory"]
    captions = {k: metadata.get(k, {}).get("caption", k) for k in catalog}
    sized = {}
    if include_sizes and (root / "size_policy.json").is_file():
        sized["sizes.gd"] = build_sizes(root, catalog, directory)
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
        **sized,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--rebuild-sizes", action="store_true", help="Compile size-specific artwork before publishing the index")
    args = parser.parse_args()
    if args.rebuild_sizes:
        if args.check:
            parser.error("--check and --rebuild-sizes cannot be used together")
        from build_icon_sizes import main as compile_sizes
        compile_sizes()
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
