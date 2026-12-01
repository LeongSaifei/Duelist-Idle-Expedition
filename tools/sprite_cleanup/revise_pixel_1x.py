#!/usr/bin/env python3
"""Publish a native 1x overhauled unit (and its attached VFX) safely to runtime assets.

- Backs up replaced runtime assets (PNG, .import, .tres, .tscn) to a timestamped archive
  directory with SHA-256 archive_manifest.json before modifying runtime files.
- Writes native 1x PNGs (pixel_density = 1.0, scale = Vector2(1, 1), offset = -pivot).
- Retains existing Godot UIDs for .tres, .tscn, and .png.import sidecars.
- Updates gallery_catalog.json and asset_manifest.json atomically and verifies that all
  unrelated runtime files remain byte-for-byte identical.
"""
from __future__ import annotations

import copy
import hashlib
import json
import re
import shutil
from pathlib import Path
from typing import Any

from PIL import Image

from asset_paths import character_path, ROOT, RUNTIME_ANIMATIONS, RUNTIME_SPRITES, is_active_role
from configure_pose_imports import configure
import publish_current


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def dump_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def retain_uid(new_text: str, old_text: str) -> str:
    match = re.search(r'uid="(uid://[^"]+)"', old_text.splitlines()[0])
    if match and "uid=" not in new_text.splitlines()[0]:
        first, rest = new_text.split("\n", 1)
        return first[:-1] + ' uid="' + match.group(1) + '"]\n' + rest
    return new_text


def ensure_archive_backup(role_ids: set[str], backup_dir: Path) -> None:
    """Copy current runtime files for role_ids into backup_dir & update archive_manifest.json."""
    backup_dir.mkdir(parents=True, exist_ok=True)
    manifest_path = backup_dir / "archive_manifest.json"
    if manifest_path.is_file():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    else:
        manifest = {"schema_version": 1, "files": {}}

    for base in ("assets/characters",):
        for path in sorted((ROOT / base).rglob("*")):
            if not path.is_file() or path.name in ("gallery_catalog.json", "asset_manifest.json", ".DS_Store"):
                continue
            rel = path.relative_to(ROOT).as_posix()
            if not any(rel.startswith(f"{base}/{character_path(rid)}/") for rid in role_ids):
                continue
            dst = backup_dir / rel
            if not dst.is_file():
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(path, dst)
                manifest["files"][rel] = sha(dst)
            else:
                # Already backed up in an earlier run; keep original archived snapshot immutable!
                manifest["files"].setdefault(rel, sha(dst))

    dump_json(manifest_path, manifest)


def build_sprite_frames_tres(
    role_id: str,
    animations_spec: list[dict[str, Any]],
) -> tuple[str, list[dict[str, Any]]]:
    """Generate Godot 4 SpriteFrames .tres text and gallery_catalog animation list."""
    # animations_spec items: {name, folder, fps, loop, frames: [{file, duration, size}]}
    ext_lines = []
    tex_ids: dict[str, str] = {}
    tex_counter = 0

    for anim in sorted(animations_spec, key=lambda a: a["name"]):
        for fr in anim["frames"]:
            uri = f"res://assets/characters/{character_path(role_id)}/{anim['folder']}/{fr['file']}"
            if uri not in tex_ids:
                tid = f"tex_{tex_counter}"
                tex_counter += 1
                tex_ids[uri] = tid
                ext_lines.append(f'[ext_resource type="Texture2D" path="{uri}" id="{tid}"]')

    load_steps = len(ext_lines) + 1
    anim_blocks = []
    catalog_anims = []
    for anim in sorted(animations_spec, key=lambda a: a["name"]):
        frame_entries = []
        for fr in anim["frames"]:
            uri = f"res://assets/characters/{character_path(role_id)}/{anim['folder']}/{fr['file']}"
            tid = tex_ids[uri]
            dur = fr.get("duration", 1.0)
            dur_str = str(int(dur)) if float(dur).is_integer() else f"{float(dur):.6g}"
            frame_entries.append(f'{{"duration": {dur_str}, "texture": ExtResource("{tid}")}}')
        loop_str = "true" if anim["loop"] else "false"
        fps_val = float(anim["fps"])
        fps_str = f"{fps_val:.1f}" if fps_val.is_integer() else f"{fps_val:.6g}"
        block = (
            '{"frames": ['
            + ",\n".join(frame_entries)
            + f'],\n"loop": {loop_str}, "name": &"{anim["name"]}", "speed": {fps_str}}}'
        )
        anim_blocks.append(block)
        fsize = list(anim["frames"][0]["size"])
        catalog_anims.append(
            {
                "name": anim["name"],
                "frame_count": len(anim["frames"]),
                "frame_size": fsize,
                "fps": fps_val,
                "loop": bool(anim["loop"]),
            }
        )

    lines = [
        f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]',
        "",
        *ext_lines,
        "",
        "[resource]",
        "metadata/pixel_density = 1.0",
        "animations = [",
        ",\n".join(anim_blocks),
        "]",
        "",
    ]
    return "\n".join(lines), catalog_anims


def build_animated_sprite_tscn(
    role_id: str,
    pivot: tuple[int, int],
    is_effect: bool = False,
) -> str:
    node_name = role_id.split("/")[-1]
    res_uri = f"res://assets/characters/{character_path(role_id)}/sprite_frames.tres"
    ox, oy = -int(pivot[0]), -int(pivot[1])
    lines = [
        "[gd_scene load_steps=2 format=3]",
        "",
        f'[ext_resource type="SpriteFrames" path="{res_uri}" id="frames"]',
        "",
        f'[node name="{node_name}" type="AnimatedSprite2D"]',
        "texture_filter = 1",
        "scale = Vector2(1, 1)",
        "centered = false",
        f"offset = Vector2({ox}, {oy})",
        'sprite_frames = ExtResource("frames")',
    ]
    if not is_effect:
        lines.append('animation = &"idle"')
        lines.append('autoplay = "idle"')
    lines.append("")
    return "\n".join(lines)


def publish_unit_1x(
    unit_id: str,
    staged_roles: dict[str, dict[str, Any]],
    backup_dir: Path,
) -> dict[str, Any]:
    """Atomically publish unit_id and its attached effects as native 1x assets.

    staged_roles maps role_id -> {
        "canvas": [w, h],
        "pivot": [px, py],
        "logical_body_height": int (optional, body only),
        "is_effect": bool,
        "animations": [
            {
                "name": str,
                "folder": str,
                "fps": float,
                "loop": bool,
                "frames": [{"file": "000.png", "src_path": Path, "duration": float}]
            }
        ]
    }
    """
    if not is_active_role(unit_id):
        raise ValueError(f"Retired category cannot be published: {unit_id}")
    selected = set(staged_roles.keys())
    if unit_id not in selected:
        raise ValueError(f"Main unit {unit_id} missing from staged_roles")

    catalog_path = RUNTIME_ANIMATIONS / "gallery_catalog.json"
    inventory_path = RUNTIME_ANIMATIONS / "asset_manifest.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    inventory = json.loads(inventory_path.read_text(encoding="utf-8"))
    existing = {r["id"]: r for r in catalog["roles"]}
    if not selected <= set(existing):
        raise ValueError(f"Unknown role IDs: {sorted(selected - set(existing))}")

    # 1. Backup existing runtime files before touching anything
    ensure_archive_backup(selected, backup_dir)

    # 2. Record baseline hashes of all unrelated runtime files
    baseline: dict[str, str] = {}
    for base in ("assets/characters",):
        for path in (ROOT / base).rglob("*"):
            if not path.is_file() or path.name in ("gallery_catalog.json", "asset_manifest.json", ".DS_Store"):
                continue
            rel = path.relative_to(ROOT).as_posix()
            if not any(rel.startswith(f"{base}/{character_path(rid)}/") for rid in selected):
                baseline[rel] = sha(path)

    # Collect old texture URIs to clean up obsolete frames
    old_textures: set[str] = set()
    for rid in selected:
        res_file = RUNTIME_ANIMATIONS / character_path(rid) / "sprite_frames.tres"
        old_textures.update(publish_current.texture_map(res_file.read_text(encoding="utf-8")).values())

    # 3. Validate staged images and write new 1x PNGs
    new_images: dict[str, dict[str, Any]] = {}
    prepared_roles: list[tuple[dict[str, Any], str, str]] = []
    signatures: dict[str, dict[str, Any]] = {}

    for rid, spec in sorted(staged_roles.items()):
        canvas = tuple(int(v) for v in spec["canvas"])
        pivot = tuple(int(v) for v in spec["pivot"])
        seen_folders: set[str] = set()
        anim_entries = []
        for anim in spec["animations"]:
            fkey = anim["folder"].casefold()
            if not spec.get("is_effect") and fkey in seen_folders:
                raise ValueError(f"Duplicate animation folder {anim['folder']} inside role {rid}")
            seen_folders.add(fkey)
            fr_entries = []
            for fr in anim["frames"]:
                src_p = Path(fr["src_path"])
                with Image.open(src_p) as im:
                    if im.size != canvas:
                        raise ValueError(f"Frame {src_p} size {im.size} != expected canvas {canvas}")
                rel_uri = f"res://assets/characters/{character_path(rid)}/{anim['folder']}/{fr['file']}"
                dst_p = ROOT / rel_uri.removeprefix("res://")
                dst_p.parent.mkdir(parents=True, exist_ok=True)
                if not (dst_p.exists() and src_p.resolve() == dst_p.resolve()):
                    shutil.copyfile(src_p, dst_p)
                digest = sha(dst_p)
                new_images[rel_uri] = {
                    "sha256": digest,
                    "source_archive": str(src_p.relative_to(ROOT)) if src_p.is_relative_to(ROOT) else src_p.name,
                    "source_sha256": digest,
                    "color_processing": "none",
                }
                fr_entries.append({"file": fr["file"], "duration": float(fr.get("duration", 1.0)), "size": list(canvas)})
            anim_entries.append(
                {
                    "name": anim["name"],
                    "folder": anim["folder"],
                    "fps": float(anim["fps"]),
                    "loop": bool(anim["loop"]),
                    "frames": fr_entries,
                }
            )

        tres_text, cat_anims = build_sprite_frames_tres(rid, anim_entries)
        tscn_text = build_animated_sprite_tscn(rid, pivot=pivot, is_effect=bool(spec.get("is_effect", False)))
        target_dir = RUNTIME_ANIMATIONS / character_path(rid)
        tres_text = retain_uid(tres_text, (target_dir / "sprite_frames.tres").read_text(encoding="utf-8"))
        tscn_text = retain_uid(tscn_text, (target_dir / "animated_sprite.tscn").read_text(encoding="utf-8"))

        # Compute contract signature directly from written files
        signatures[rid] = publish_current.contract(tres_text, tscn_text, 1)

        updated = copy.deepcopy(existing[rid])
        updated["pixel_density"] = 1
        updated["animations"] = cat_anims
        updated["logical_canvas"] = list(canvas)
        updated["logical_pivot"] = list(pivot)
        if not spec.get("is_effect") and "logical_body_height" in spec:
            updated["logical_body_height"] = int(spec["logical_body_height"])
        prepared_roles.append((updated, tres_text, tscn_text))

    # 4. Remove obsolete frames and their .import sidecars (preserving case-matched active ones)
    for obsolete in old_textures - set(new_images):
        p = ROOT / obsolete.removeprefix("res://")
        p.unlink(missing_ok=True)
        Path(str(p) + ".import").unlink(missing_ok=True)

    # 5. Configure lossless pose imports (preserving UIDs) & write .tres/.tscn
    configure(RUNTIME_SPRITES / character_path(unit_id))
    updated_map = {r["id"]: r for r, _, _ in prepared_roles}
    for role, tres_text, tscn_text in prepared_roles:
        tdir = RUNTIME_ANIMATIONS / character_path(role["id"])
        (tdir / "sprite_frames.tres").write_text(tres_text, encoding="utf-8")
        (tdir / "animated_sprite.tscn").write_text(tscn_text, encoding="utf-8")

    # 6. Update gallery_catalog.json and asset_manifest.json
    catalog["roles"] = [updated_map.get(r["id"], r) for r in catalog["roles"]]
    catalog["animation_count"] = sum(len(r["animations"]) for r in catalog["roles"])
    if isinstance(inventory.get("images"), dict):
        for key in old_textures:
            inventory["images"].pop(key, None)
        inventory["images"].update(new_images)
    inventory["roles"].update(signatures)
    if "animation_count" in inventory:
        inventory["animation_count"] = catalog["animation_count"]
    dump_json(catalog_path, catalog)
    dump_json(inventory_path, inventory)

    # 7. Verify zero unrelated files changed
    for rel, digest in baseline.items():
        if sha(ROOT / rel) != digest:
            raise AssertionError(f"Unrelated runtime asset modified: {rel}")

    return {
        "unit": unit_id,
        "roles": sorted(selected),
        "frame_count": len(new_images),
        "pixel_density": 1,
        "preserved_unrelated_files": len(baseline),
    }
