"""Bake roof faces and signed vertical distances to the nearest eave in each column.

Artists mark surfaces on a 160 x 120 sprite grid. A five-number face is
[left, right, eave_y, rise, ridge_inset]. Curved roofs use explicit polygons.
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parents[2] / "assets/camp/lighting"
TILE = (320, 240)
GRID = (8, 7)


def build_tile(entry, source_frames):
    sprite = source_frames / entry["sprite"]
    source = sprite.with_suffix(".png") if sprite.parent.name == "camp_levels" else sprite / "000.png"
    with Image.open(source) as image:
        silhouette = image.convert("RGBA").getchannel("A").resize(TILE, Image.Resampling.NEAREST)
    faces = Image.new("L", TILE)
    draw = ImageDraw.Draw(faces)
    for face in entry["surfaces"]:
        if isinstance(face[0], int):
            left, right, edge, rise, inset = face
            face = [(left, edge), (left + inset, edge - rise),
                    (right - inset, edge - rise), (right, edge)]
        draw.polygon([(x * 2, y * 2) for x, y in face], fill=255)
    faces = ImageChops.darker(faces, silhouette)
    distance = Image.new("L", TILE, 255)
    surface = faces.load()
    field = distance.load()
    for x in range(TILE[0]):
        edges = [y for y in range(TILE[1] - 1)
                 if surface[x, y] >= 128 and surface[x, y + 1] < 128]
        if not edges:
            continue
        for y in range(TILE[1]):
            nearest = min(edges, key=lambda edge: abs(y - edge))
            field[x, y] = max(0, min(255, 128 + y - nearest))
    return Image.merge("RGB", (faces, distance, Image.new("L", TILE)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-frames", type=Path, required=True, help="Original building PNG directory containing camp_levels/ and town/")
    source_frames = parser.parse_args().source_frames
    atlas = Image.new("RGB", (GRID[0] * TILE[0], GRID[1] * TILE[1]), (0, 255, 0))
    entries = json.loads((ROOT / "roofs.json").read_text())
    occupied = set()
    for entry in entries:
        index = entry["tile"]
        if index in occupied or not 0 <= index < GRID[0] * GRID[1]:
            raise ValueError(f"Invalid or duplicate roof tile {index}")
        occupied.add(index)
        atlas.paste(build_tile(entry, source_frames), (index % GRID[0] * TILE[0], index // GRID[0] * TILE[1]))
    atlas.save(ROOT / "roofs.png")


if __name__ == "__main__":
    main()
