#!/usr/bin/env python3
"""Export anchored single-pose PNGs to fixed canvases and Godot 4 resources.

Requires Pillow. Never infers anchors, slices source sheets, fits pose bounds,
clips visible pixels, removes backgrounds or invokes image generation.
"""
import argparse
import json
import math
import re
from pathlib import Path

from PIL import Image

PROJECT = Path(__file__).resolve().parents[4]
NEAREST = Image.Resampling.NEAREST


def number(value, label, positive=False):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise ValueError(f'{label}: expected a number')
    if not math.isfinite(value) or positive and value <= 0:
        raise ValueError(f'{label}: invalid value {value}')
    return value


def pair(value, label):
    if not isinstance(value, list) or len(value) != 2:
        raise ValueError(f'{label}: expected [x, y]')
    return tuple(number(v, label) for v in value)


def load_png(path):
    with Image.open(path) as source:
        if source.format != 'PNG':
            raise ValueError(f'{path}: expected PNG')
        if 'A' not in source.getbands() and 'transparency' not in source.info:
            raise ValueError(f'{path}: missing alpha transparency')
        image = source.convert('RGBA')
    if image.getchannel('A').getextrema()[0] != 0:
        raise ValueError(f'{path}: requires genuinely transparent pixels (alpha 0)')
    return image


def resource_path(path, project):
    try:
        return 'res://' + path.relative_to(project).as_posix()
    except ValueError as exc:
        raise ValueError(f'Export path is outside Godot project: {path}') from exc


def export(manifest_path, sprite_dir, animation_dir, project, dry_run=False):
    manifest_path = Path(manifest_path).resolve()
    project = Path(project).resolve()
    sprite_dir = Path(sprite_dir).resolve()
    animation_dir = Path(animation_dir).resolve()
    config = json.loads(manifest_path.read_text())
    if config.get('schema_version') != 1:
        raise ValueError('Expected schema_version: 1')
    name = config['unit_name']
    if not re.fullmatch(r'[A-Z][a-zA-Z]*', name):
        raise ValueError('unit_name must be PascalCase without digits')
    canvas = pair(config['canvas'], 'canvas')
    if any(v <= 0 or int(v) != v for v in canvas):
        raise ValueError('Canvas dimensions must be positive integers')
    canvas = tuple(map(int, canvas))
    pivot = pair(config['pivot'], 'pivot')
    if any(not 0 <= pivot[i] < canvas[i] for i in (0, 1)):
        raise ValueError('Pivot must lie inside the target canvas')
    ref = config['scale_reference']
    reference_image = load_png((manifest_path.parent / ref['source']).resolve())
    if reference_image.getchannel('A').getbbox() is None:
        raise ValueError('Scale reference image must contain a visible body')
    source_height = number(ref['body_height_px'], 'reference body height', True)
    target_height = number(ref['target_height_px'], 'target body height', True)
    if source_height > reference_image.height or target_height > canvas[1]:
        raise ValueError('Reference or target body height exceeds its canvas')
    scale = target_height / source_height
    alpha_threshold = config.get('alpha_threshold', 1)
    if not isinstance(alpha_threshold, int) or not 1 <= alpha_threshold <= 255:
        raise ValueError('alpha_threshold must be an integer from 1 to 255')
    animations = config['animations']
    if not isinstance(animations, dict) or not animations:
        raise ValueError('At least one animation is required')
    resource_path(sprite_dir, project)
    frames_resource = animation_dir / 'sprite_frames.tres'
    resource_path(frames_resource, project)
    for dest in (sprite_dir, animation_dir):
        if dest.exists() and (not dest.is_dir() or any(dest.iterdir())):
            raise ValueError(f'Choose a new or empty output directory: {dest}')
    if sprite_dir == animation_dir or sprite_dir in animation_dir.parents or animation_dir in sprite_dir.parents:
        raise ValueError('Sprite and animation output directories must be separate')

    # Preflight every source and visible pixel before writing any output.
    prepared, report, clips, texture_lines = [], [], [], []
    seen = set()
    for action, definition in animations.items():
        if not re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*', action):
            raise ValueError(f'Invalid animation name: {action}')
        clip_name = action.lower()
        if clip_name in seen:
            raise ValueError(f'Duplicate case-insensitive animation name: {action}')
        seen.add(clip_name)
        fps = number(definition['fps'], f'{action} fps', True)
        loop = definition['loop']
        if not isinstance(loop, bool):
            raise ValueError(f'{action}: loop must be true or false')
        frames = definition['frames']
        if not frames:
            raise ValueError(f'{action}: no frames')
        frame_lines = []
        for index, frame in enumerate(frames):
            source_path = (manifest_path.parent / frame['source']).resolve()
            image = load_png(source_path)
            anchor = pair(frame['anchor'], f'{action}/{index} source anchor')
            # This virtual root can be outside the image for offset/airborne poses.
            offset = pair(frame.get('offset', [0, 0]), 'target offset')
            calibration = number(frame.get('source_pixel_ratio', 1), 'source_pixel_ratio', True)
            effective_scale = scale / calibration
            size = tuple(max(1, round(v * effective_scale)) for v in image.size)
            scaled = image.resize(size, NEAREST)
            # An explicit binary-alpha profile defines visibility before geometry
            # checks, so almost-transparent source specks cannot cause false
            # overflow. The original master is never modified or auto-fitted.
            bounds = scaled.getchannel('A').point(lambda a: 255 if a >= alpha_threshold else 0).getbbox()
            if bounds is None and not frame.get('allow_empty', False):
                raise ValueError(f'{action}/{index}: empty after sampling')
            left = round(pivot[0] + offset[0] - anchor[0] * effective_scale)
            top = round(pivot[1] + offset[1] - anchor[1] * effective_scale)
            result = Image.new('RGBA', canvas, (0, 0, 0, 0))
            visible = None
            if bounds is not None:
                visible = [left + bounds[0], top + bounds[1], left + bounds[2], top + bounds[3]]
                if visible[0] < 0 or visible[1] < 0 or visible[2] > canvas[0] or visible[3] > canvas[1]:
                    raise ValueError(f'{action}/{index}: visible pixels overflow {canvas}: {visible}; correct source layout/anchor, do not auto-fit')
                result.alpha_composite(scaled.crop(bounds), (visible[0], visible[1]))
            dest = sprite_dir / action / f'{index:03d}.png'
            duration = number(frame.get('duration', 1), 'relative frame duration', True)
            texture_id = f'tex_{len(prepared)}'
            texture_lines.append(f'[ext_resource type="Texture2D" path={json.dumps(resource_path(dest, project))} id="{texture_id}"]')
            frame_lines.append('{"duration": ' + str(duration) + ', "texture": ExtResource("' + texture_id + '")}')
            prepared.append((dest, result))
            report.append({'action': action, 'frame': index, 'source': str(source_path),
                           'output': resource_path(dest, project), 'canvas': canvas,
                           'source_anchor': anchor, 'offset': offset, 'scale': effective_scale,
                           'visible_bounds': visible})
        clips.append('{"frames": [' + ',\n'.join(frame_lines) + '],\n"loop": ' + str(loop).lower()
                     + ', "name": &' + json.dumps(clip_name) + ', "speed": ' + str(fps) + '}')
    first = 'idle' if 'idle' in seen else next(iter(animations)).lower()
    tres = (f'[gd_resource type="SpriteFrames" load_steps={len(prepared) + 1} format=3]\n\n'
            + '\n'.join(texture_lines) + '\n\n[resource]\nanimations = [\n'
            + ',\n'.join(clips) + '\n]\n')
    scene = ('[gd_scene load_steps=2 format=3]\n\n'
             '[ext_resource type="SpriteFrames" path=' + json.dumps(resource_path(frames_resource, project))
             + ' id="frames"]\n\n[node name=' + json.dumps(name) + ' type="AnimatedSprite2D"]\n'
             'texture_filter = 1\ncentered = false\n'
             f'offset = Vector2({-pivot[0]}, {-pivot[1]})\n'
             'sprite_frames = ExtResource("frames")\nanimation = &' + json.dumps(first) + '\n')
    if 'idle' in seen and animations[next(a for a in animations if a.lower() == 'idle')]['loop']:
        scene += 'autoplay = "idle"\n'
    summary = {'unit_name': name, 'manifest_path': str(manifest_path), 'reference_scale': scale, 'canvas': canvas, 'pivot': pivot,
               'frame_count': len(prepared), 'frames': report}
    if 'processing' in config:
        summary['processing'] = config['processing']
    if not dry_run:
        for path, image in prepared:
            path.parent.mkdir(parents=True, exist_ok=True)
            image.save(path)
        animation_dir.mkdir(parents=True, exist_ok=True)
        frames_resource.write_text(tres)
        (animation_dir / 'animated_sprite.tscn').write_text(scene)
        (animation_dir / 'export_report.json').write_text(json.dumps(summary, ensure_ascii=False, indent=2))
    return summary


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--manifest', type=Path, required=True)
    p.add_argument('--sprite-dir', type=Path, required=True)
    p.add_argument('--animation-dir', type=Path, required=True)
    p.add_argument('--project-root', type=Path, default=PROJECT)
    p.add_argument('--dry-run', action='store_true', help='Preflight only; write nothing')
    args = p.parse_args()
    try:
        report = export(args.manifest, args.sprite_dir, args.animation_dir, args.project_root, args.dry_run)
    except (ValueError, KeyError, TypeError, OSError) as exc:
        p.error(str(exc))
    print(f'{"Preflight" if args.dry_run else "Exported"}: {report["unit_name"]}, '
          f'{report["frame_count"]} frames, {report["canvas"]}, pivot {report["pivot"]}')


if __name__ == '__main__':
    main()
