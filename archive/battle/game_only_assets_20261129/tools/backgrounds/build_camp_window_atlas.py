"""Bake camp window openings in source-pixel coordinates into a shared light mask."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2] / "assets/camp/lighting"
LAYOUT = ROOT / "windows.json"
TILE = (256, 224)
COLUMNS, ROWS = 8, 6


def build_tile(entry, source_frames):
    sprite = source_frames / entry["sprite"]
    frame = sprite.with_suffix(".png") if sprite.parent.name == "camp_levels" else sprite / "000.png"
    with Image.open(frame) as image:
        size = image.size
    panes = Image.new("L", size)
    interiors = Image.new("L", size)
    for kind in ("windows", "lanterns", "interiors"):
        draw = ImageDraw.Draw(interiors if kind == "interiors" else panes)
        for left, top, right, bottom in entry.get(kind, []):
            if not (0 <= left < right <= size[0] and 0 <= top < bottom <= size[1]):
                raise ValueError(f"Opening outside {frame}: {(left, top, right, bottom)}")
            bounds = (left, top, right - 1, bottom - 1)
            if kind == "lanterns":
                draw.ellipse(bounds, fill=255)
            else:
                draw.rectangle(bounds, fill=255)
    # Blur in sprite space, before packing tall lanterns and wide facades into equal tiles.
    sources = ImageChops.lighter(panes, interiors.point(lambda value: value * 0.4))
    near = sources.filter(ImageFilter.GaussianBlur(min(size) * 0.048))
    far = sources.filter(ImageFilter.GaussianBlur(min(size) * 0.14))
    spill = Image.blend(near, far, 0.55).point(lambda value: 255 * (value / 255) ** 0.68)
    return Image.merge("RGB", (panes, spill, interiors)).resize(TILE, Image.Resampling.LANCZOS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-frames", type=Path, required=True, help="Original building PNG directory containing camp_levels/ and town/")
    source_frames = parser.parse_args().source_frames
    atlas = Image.new("RGB", (TILE[0] * COLUMNS, TILE[1] * ROWS))
    occupied = set()
    for entry in json.loads(LAYOUT.read_text()):
        tile = entry["tile"]
        if tile in occupied or not 0 <= tile < COLUMNS * ROWS:
            raise ValueError(f"Invalid or duplicate tile {tile}")
        occupied.add(tile)
        atlas.paste(build_tile(entry, source_frames), (tile % COLUMNS * TILE[0], tile // COLUMNS * TILE[1]))
    output = ROOT / "windows.png"
    output.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(output)


if __name__ == "__main__":
    main()
