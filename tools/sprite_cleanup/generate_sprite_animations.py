#!/usr/bin/env python3
"""Generate Godot SpriteFrames/AnimatedSprite2D assets without image dependencies.

Only scans PNGs directly inside character folders under the three named groups.
Existing split frames, reference images and original PNG contents are untouched.
Non-square sheets require explicit dimensions in sprite_animation_settings.json.
"""

import argparse
import json
import re
import struct
from pathlib import Path
from asset_paths import ACTIVE_CATEGORIES

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "archive/character_assets_20261026/source/sprites"
OUTPUT = ROOT / ".tools/sprite_cleanup/legacy_generated"
SETTINGS = Path(__file__).with_name("sprite_animation_settings.json")
GROUPS = ACTIVE_CATEGORIES


def quoted(value):
    return json.dumps(value, ensure_ascii=False)


def action_name(stem, role):
    if stem.lower().startswith(role.lower() + "_"):
        stem = stem[len(role) + 1:]
    stem = re.sub(r"([A-Z]+)([A-Z][a-z])", r"\1_\2", stem)
    stem = re.sub(r"([a-z0-9])([A-Z])", r"\1_\2", stem)
    return stem.lower()


def png_size(path):
    with path.open("rb") as source:
        header = source.read(24)
    if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError(f"Invalid PNG: {path}")
    return struct.unpack(">II", header[16:24])


def collect(settings):
    roles = []
    for group in GROUPS:
        folders = sorted({p.parent for p in (SOURCES / group).rglob("*.png")})
        for folder in folders:
            # Character directories are exactly Group / Category / Character.
            relative = folder.relative_to(SOURCES)
            if len(relative.parts) != 3:
                continue  # Independent-pose folders are handled by the C exporter.
            role_id = relative.as_posix()
            animations = []
            names = set()
            for source in sorted(folder.glob("*.png")):
                sheet_id = source.relative_to(SOURCES).as_posix()
                width, height = png_size(source)
                frame_size = settings["sheet_frame_sizes"].get(sheet_id)
                if frame_size is None:
                    frame_size = settings["role_frame_sizes"].get(role_id, [height, height])
                fw, fh = frame_size
                if fw <= 0 or fh != height or width % fw != 0:
                    raise ValueError(f"Set explicit frame size for {sheet_id}: {width}x{height}")
                name = action_name(source.stem, folder.name)
                if name in names:
                    raise ValueError(f"Duplicate action {role_id}/{name}")
                names.add(name)
                overrides = settings["animation_overrides"].get(sheet_id, {})
                fps = overrides.get("fps", settings["fps_by_action"].get(name, settings["default_fps"]))
                if fps <= 0:
                    raise ValueError(f"FPS must be positive: {sheet_id}")
                animations.append({
                    "name": name, "source": "res://" + source.relative_to(ROOT).as_posix(),
                    "frame_size": [fw, fh], "frame_count": width // fw,
                    "fps": fps, "loop": overrides.get("loop", name in settings["loop_actions"]),
                })
            if "idle" not in names:
                raise ValueError(f"Missing idle animation: {role_id}")
            roles.append({"id": role_id, "name": folder.name, "animations": animations})
    if not roles:
        raise ValueError("No character sprite sheets found")
    return roles


def render_role(role):
    animations = role["animations"]
    frame_total = sum(a["frame_count"] for a in animations)
    lines = [f'[gd_resource type="SpriteFrames" load_steps={len(animations) + frame_total + 1} format=3]', ""]
    for i, action in enumerate(animations):
        lines.append(f'[ext_resource type="Texture2D" path={quoted(action["source"])} id="tex_{i}"]')
    lines.append("")
    for i, action in enumerate(animations):
        fw, fh = action["frame_size"]
        for frame in range(action["frame_count"]):
            lines.extend([
                f'[sub_resource type="AtlasTexture" id="frame_{i}_{frame}"]',
                f'atlas = ExtResource("tex_{i}")',
                f"region = Rect2({frame * fw}, 0, {fw}, {fh})", "",
            ])
    lines.extend(["[resource]", "animations = [{"])
    entries = []
    for i, action in enumerate(animations):
        frames = ", ".join('{"duration": 1.0, "texture": SubResource("frame_%d_%d")}' % (i, frame)
                           for frame in range(action["frame_count"]))
        entries.append(f'"frames": [{frames}],\n"loop": {str(action["loop"]).lower()},\n'
                       f'"name": &{quoted(action["name"])},\n"speed": {float(action["fps"])}')
    lines.append("\n}, {\n".join(entries))
    lines.extend(["}]", ""])
    directory = OUTPUT / role["id"]
    resource = directory / "sprite_frames.tres"
    scene = directory / "animated_sprite.tscn"
    resource_uri = "res://" + resource.relative_to(ROOT).as_posix()
    scene_text = (
        '[gd_scene load_steps=2 format=3]\n\n'
        f'[ext_resource type="SpriteFrames" path={quoted(resource_uri)} id="frames"]\n\n'
        f'[node name={quoted(role["name"])} type="AnimatedSprite2D"]\n'
        'texture_filter = 1\nsprite_frames = ExtResource("frames")\n'
        'animation = &"idle"\nautoplay = "idle"\n'
    )
    role["resource"] = resource_uri
    role["scene"] = "res://" + scene.relative_to(ROOT).as_posix()
    return {resource: "\n".join(lines), scene: scene_text}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify generated files without writing")
    args = parser.parse_args()
    settings = json.loads(SETTINGS.read_text(encoding="utf-8"))
    roles = collect(settings)
    outputs = {}
    for role in roles:
        outputs.update(render_role(role))
    catalog = {"roles": roles, "role_count": len(roles),
               "animation_count": sum(len(r["animations"]) for r in roles),
               "frame_count": sum(a["frame_count"] for r in roles for a in r["animations"])}
    outputs[OUTPUT / "catalog.json"] = json.dumps(catalog, ensure_ascii=False, indent=2) + "\n"
    stale = []
    for path, contents in outputs.items():
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != contents:
                stale.append(str(path.relative_to(ROOT)))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(contents, encoding="utf-8")
    if stale:
        raise SystemExit("Generated assets are out of date:\n" + "\n".join(stale))
    print(f'{catalog["role_count"]} roles, {catalog["animation_count"]} animations, '
          f'{catalog["frame_count"]} frames; ' + ("verified" if args.check else "generated"))


if __name__ == "__main__":
    main()
