#!/usr/bin/env python3
"""Generate four restrained 32 px program-pixel drafts for expedition supplies."""
from pathlib import Path
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/icons/items/expedition_supplies"
TILE = 32
INK = "#302820"
IVORY = "#f4e8c9"
ITEM_IDS = ["wind_reading_feather", "field_medkit", "merchant_order_tag", "hanami_bento"]


def polygon(draw, points, fill, outline=INK, width=1):
    draw.polygon(points, fill=fill)
    if outline:
        draw.line(points + [points[0]], fill=outline, width=width)


def feather(draw):
    # An asymmetric pale flight feather tied to a short vermilion travel cord.
    polygon(draw, [(7, 24), (6, 17), (9, 9), (17, 3), (25, 2), (24, 10),
                   (20, 18), (12, 23)], "#d8e1d2")
    polygon(draw, [(8, 21), (13, 11), (24, 3), (18, 14), (12, 22)], "#f2edda", None)
    draw.line([(5, 28), (11, 20), (17, 12), (24, 4)], fill="#665541", width=2)
    for points in ([(12, 17), (7, 16)], [(15, 13), (9, 12)], [(18, 9), (13, 8)],
                   [(15, 15), (21, 13)], [(12, 20), (18, 18)]):
        draw.line(points, fill="#879b8d", width=1)
    draw.line([(6, 24), (3, 22), (4, 19)], fill="#a44d3c", width=2)
    draw.rectangle((4, 23, 8, 26), fill="#a44d3c", outline=INK)


def medkit(draw):
    # Soft folded canvas, leather handles and a stitched red cross.
    draw.line([(10, 9), (11, 5), (20, 5), (22, 10)], fill="#674b37", width=3)
    polygon(draw, [(5, 10), (25, 9), (28, 24), (23, 28), (6, 26), (3, 20)], "#b9a47c")
    polygon(draw, [(5, 10), (25, 9), (24, 15), (6, 16)], "#d7c79d")
    draw.line([(7, 16), (5, 24)], fill="#7f694c", width=1)
    draw.line([(24, 15), (26, 23)], fill="#7f694c", width=1)
    draw.rectangle((11, 13, 21, 23), fill="#e5d8b5", outline=INK)
    draw.rectangle((14, 14, 17, 22), fill="#9e4638")
    draw.rectangle((12, 16, 20, 19), fill="#9e4638")
    draw.point((7, 12), fill=IVORY)
    draw.line([(9, 26), (20, 27)], fill="#6e593f", width=1)


def order_tag(draw):
    # A notched wooden order slip with a real cord and two stamped marks.
    draw.arc((3, 1, 23, 16), 185, 345, fill="#6d5138", width=2)
    draw.line([(20, 8), (23, 12)], fill="#6d5138", width=2)
    polygon(draw, [(8, 7), (25, 8), (26, 25), (21, 28), (7, 26), (6, 12)], "#b5824d")
    polygon(draw, [(9, 8), (23, 9), (23, 24), (9, 24)], "#d2aa6d", None)
    draw.ellipse((12, 9, 16, 13), fill=INK)
    draw.ellipse((13, 10, 15, 12), fill="#7b6041")
    for y, end in ((16, 21), (19, 19), (22, 21)):
        draw.line([(11, y), (end, y)], fill="#725034", width=1)
    draw.rectangle((19, 20, 23, 24), fill="#a64d3d")
    draw.line([(7, 13), (10, 12)], fill="#ead5a6", width=1)


def bento(draw):
    # A low lacquer lunch box; the blossom and cloth knot carry the silhouette.
    polygon(draw, [(5, 13), (24, 11), (28, 16), (25, 26), (7, 27), (3, 21)], "#633c35")
    polygon(draw, [(4, 13), (23, 9), (28, 14), (25, 19), (6, 20), (2, 17)], "#a5524b")
    draw.line([(7, 20), (25, 19)], fill="#d09b79", width=1)
    draw.line([(8, 25), (23, 24)], fill="#392b27", width=2)
    polygon(draw, [(14, 10), (10, 5), (14, 3), (18, 8), (23, 5), (25, 9), (19, 13)], "#e7c9c0")
    for x, y in ((13, 6), (17, 5), (20, 8), (17, 11), (13, 10)):
        draw.rectangle((x - 1, y - 1, x + 1, y + 1), fill="#f1ded0")
    draw.point((17, 8), fill="#c89145")
    draw.line([(7, 15), (11, 14)], fill="#e3a392", width=1)


def main():
    painters = [feather, medkit, order_tag, bento]
    atlas = Image.new("RGBA", (TILE * 2, TILE * 2), (0, 0, 0, 0))
    cells = {}
    for index, (item_id, painter) in enumerate(zip(ITEM_IDS, painters)):
        tile = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
        painter(ImageDraw.Draw(tile))
        assert tile.getbbox(), item_id
        column, row = index % 2, index // 2
        atlas.paste(tile, (column * TILE, row * TILE))
        cells["expedition_supplies/" + item_id] = [column, row]
    OUT.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT / "supplies_atlas.png", optimize=True)
    (OUT / "pack.json").write_text(json.dumps({
        "atlas": "supplies_atlas.png", "tile": TILE, "cells": cells,
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    preview = Image.new("RGBA", (256, 128), "#e8dcc2")
    for index, item_id in enumerate(ITEM_IDS):
        column, row = cells["expedition_supplies/" + item_id]
        tile = atlas.crop((column * TILE, row * TILE, (column + 1) * TILE, (row + 1) * TILE))
        preview.alpha_composite(tile.resize((96, 96), Image.Resampling.NEAREST), (index * 64, 12))
    preview_path = ROOT / ".local/artifacts/expedition-supplies-atlas.png"
    preview_path.parent.mkdir(parents=True, exist_ok=True)
    preview.convert("RGB").save(preview_path, optimize=True)
    print("Generated 4 distinct expedition supply drafts in a 2 × 2, 32 px atlas")


if __name__ == "__main__":
    main()
