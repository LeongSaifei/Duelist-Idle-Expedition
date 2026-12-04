#!/usr/bin/env python3
"""Validate a native-size transparent pixel-art sprite strip without modifying it."""

import argparse
from PIL import Image


def validate(path, frames, width, height, min_gap):
    if frames < 1 or width < 1 or height < 1 or min_gap < 0:
        raise ValueError('Frames, canvas dimensions and gap must be valid positive values')
    with Image.open(path) as source:
        if source.format != 'PNG' or source.mode not in ('RGBA', 'LA', 'P') or 'A' not in source.getbands() and 'transparency' not in source.info:
            raise ValueError('Expected a PNG with an alpha channel')
        image = source.convert('RGBA')
    expected = (frames * width, height)
    if image.size != expected:
        raise ValueError(f'Expected {expected[0]}x{expected[1]} px, got {image.width}x{image.height} px')

    alpha = image.getchannel('A')
    bounds = []
    for index in range(frames):
        box = alpha.crop((index * width, 0, (index + 1) * width, height)).getbbox()
        if box is None:
            raise ValueError(f'Frame {index + 1} is empty')
        bounds.append(box)

    gaps = [(width - bounds[i][2]) + bounds[i + 1][0] for i in range(frames - 1)]
    failures = [(i + 1, gap) for i, gap in enumerate(gaps) if gap < min_gap]
    if failures:
        detail = ', '.join(f'{index}-{index + 1}: {gap}px' for index, gap in failures)
        raise ValueError(f'Visible frame gap below {min_gap}px: {detail}')
    print(f'PASS {path}: {frames} frames, {width}x{height} px each, min gap {min(gaps) if gaps else "n/a"}px')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', required=True)
    parser.add_argument('--frames', type=int, required=True)
    parser.add_argument('--canvas-size', default='162x162')
    parser.add_argument('--min-gap', type=int, default=50)
    args = parser.parse_args()
    try:
        width, height = map(int, args.canvas_size.lower().split('x'))
        validate(args.input, args.frames, width, height, args.min_gap)
    except (ValueError, OSError) as exc:
        parser.error(str(exc))


if __name__ == '__main__':
    main()
