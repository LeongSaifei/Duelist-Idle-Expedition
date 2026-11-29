"""Compile the expedition's six small pixel props using the landmark palette."""
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/icons"))
from build_expedition_landmarks import isolated_sprite

SOURCE = ROOT / "archive/sources/backgrounds/authoring/source/expedition/scenery.png"
TARGET = ROOT / ".local/artifacts/expedition/legacy/frames/scenery.png"
METADATA = ROOT / ".local/artifacts/expedition/legacy/scenery.json"
NAMES = ["pine", "rocks", "grass", "cairn", "lantern", "campfire"]


def main():
    original = Image.open(SOURCE).convert("RGBA")
    atlas = Image.new("RGBA", (192, 128))
    entries = {}
    for index, name in enumerate(NAMES):
        column, row = index % 3, index // 3
        bounds = (round(column * original.width / 3), round(row * original.height / 2),
                  round((column + 1) * original.width / 3), round((row + 1) * original.height / 2))
        image = original.crop(bounds)
        image.putalpha(image.getchannel("A").point(lambda value: 255 if value >= 220 else 0))
        image = isolated_sprite(image)
        image.thumbnail((56, 56), Image.Resampling.NEAREST)
        atlas.alpha_composite(image, (column * 64 + 32 - image.width // 2, row * 64 + 58 - image.height))
        entries[name] = {"region": [column * 64, row * 64, 64, 64], "foot": [32, 58], "source_region": list(bounds)}
    colors = json.loads((ROOT / "assets/icons/expedition/landmarks/originals/landmarks.palette.json").read_text())["colors"]
    colors += [[246, 215, 156], [213, 150, 88], [255, 243, 201]]
    channels = [channel for color in colors for channel in color]
    palette = Image.new("P", (1, 1))
    palette.putpalette(channels + [0] * (768 - len(channels)))
    alpha = atlas.getchannel("A")
    atlas = atlas.convert("RGB").quantize(palette=palette, dither=Image.Dither.NONE).convert("RGBA")
    atlas.putalpha(alpha)
    atlas.save(TARGET, optimize=True)
    METADATA.write_text(json.dumps({"source": SOURCE.relative_to(ROOT).as_posix(),
                                   "source_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
                                   "atlas": TARGET.relative_to(ROOT).as_posix(),
                                   "native_cell": [64, 64], "sampling": "nearest", "props": entries},
                                  ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("Compiled six expedition props, 192x128 RGBA")


if __name__ == "__main__":
    main()
