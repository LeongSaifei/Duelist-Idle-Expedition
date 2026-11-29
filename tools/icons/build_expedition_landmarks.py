"""Compile fifty front-facing pixel landmarks onto a shared native grid.

Use --extract-sheet once to recover individual originals from the generated
master. Normal rebuilds preserve edits to those individual source images.
"""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/icons/expedition/landmarks/originals"
FRAMES = ROOT / "assets/icons/expedition/landmarks"
KINDS = ["outpost", "pass", "supply", "camp", "duel"]
CAPTIONS = ["外围巡哨", "纵深推进", "补给截断", "前锋营寨", "区域决斗"]
REGION_BRIEF = ROOT / 'archive/sources/backgrounds/authoring/source/expedition/biomes/regions.art.json'
CELL = (192, 192)
FOOT = (96, 176)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()



def isolated_sprite(image):
    """Recover the cell's main connected silhouette without adjacent-cell flecks."""
    pixels = image.load()
    remaining = {(x, y) for y in range(image.height) for x in range(image.width)
                 if pixels[x, y][3] >= 128}
    largest = set()
    while remaining:
        pending = [remaining.pop()]
        component = set(pending)
        while pending:
            x, y = pending.pop()
            for dx, dy in [(-1, -1), (0, -1), (1, -1), (-1, 0),
                           (1, 0), (-1, 1), (0, 1), (1, 1)]:
                point = (x + dx, y + dy)
                if point in remaining:
                    remaining.remove(point)
                    component.add(point)
                    pending.append(point)
        if len(component) > len(largest):
            largest = component
    if not largest:
        raise ValueError("Landmark cell has no opaque sprite")
    alpha = Image.new("L", image.size)
    alpha.putdata([255 if (x, y) in largest else 0
                   for y in range(image.height) for x in range(image.width)])
    image.putalpha(alpha)
    return image.crop(alpha.getbbox())

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--extract-sheet", action="store_true")
    args = parser.parse_args()
    definitions = []
    regions = json.loads(REGION_BRIEF.read_text(encoding='utf-8'))['regions']
    REGIONS = [(region['prefix'], region['name']) for region in regions]
    for row, (prefix, caption) in enumerate(REGIONS):
        for column, kind in enumerate(KINDS):
            key = f"expedition_{prefix}{kind}"
            definitions.append((key, row, column, f"{caption}\u2004{CAPTIONS[column]}"))
    master_path = SOURCE / "expedition_landmark_sheet.png"
    master = Image.open(master_path).convert("RGBA")
    atlas = Image.new("RGBA", (CELL[0] * len(KINDS), CELL[1] * len(REGIONS)))
    entries = {}
    for key, row, column, caption in definitions:
        source = SOURCE / (key + ".png")
        master_region = (
            round(column * master.width / len(KINDS)),
            round(row * master.height / len(REGIONS)),
            round((column + 1) * master.width / len(KINDS)),
            round((row + 1) * master.height / len(REGIONS)),
        )
        if args.extract_sheet:
            master.crop(master_region).save(source, optimize=True)
        image = Image.open(source).convert("RGBA")
        # The camp preserves the full cutout, including separate sacks, rails
        # and stone chips. Do not discard these as smaller connected components.
        image.putalpha(image.getchannel("A").point(lambda a:255 if a>=220 else 0))
        if not image.getbbox():raise ValueError(f"Empty landmark: {key}")
        image = image.crop(image.getbbox())
        # Boss Duel landmarks get grander 1.16x diorama presence within the 192x192 cell.
        box_limit = (186, 174) if KINDS[column] == "duel" else (164, 154)
        image.thumbnail(box_limit, Image.Resampling.NEAREST)
        # The native pixel frame has opaque pixels and genuinely empty gutters.
        image.putalpha(image.getchannel("A").point(lambda alpha: 255 if alpha >= 128 else 0))
        origin = (column * CELL[0] + FOOT[0] - image.width // 2,
                  row * CELL[1] + FOOT[1] - image.height)
        atlas.alpha_composite(image, origin)
        entry = {
            "caption": caption,
            "stage_id": f"stage_{row * 5 + column + 1:03d}",
            "region_index": row,
            "art_index": row * 5 + column,
            "art_only": row >= 3,
            "landmark_kind": KINDS[column],
            "atlas": "expedition/landmarks/expedition_landmarks.png",
            "region": [column * CELL[0], row * CELL[1], *CELL],
            "foot": list(FOOT),
            "native_size": list(CELL),
            "kind": "static_landmark",
            "source": source.relative_to(ROOT / "assets/icons").as_posix(),
            "source_sha256": digest(source),
            "master_region": [column * CELL[0],row * CELL[1],(column+1)*CELL[0],(row+1)*CELL[1]],
            "sampling": "nearest",
            "palette": "authored camp colors preserved",
            "extraction": "full authored cutout with separate detail pieces",
        }
        entries[key] = entry

    atlas.save(master_path,optimize=True)
    atlas.save(FRAMES / "expedition_landmarks.png", optimize=True)
    (FRAMES / "landmarks.json").write_text(json.dumps(entries, ensure_ascii=False, indent=2) + "\n")

if __name__ == "__main__":
    main()
