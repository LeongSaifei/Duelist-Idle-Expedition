"""Compile the approved pixel valley at its native grid, keeping import identity.

The source and prompt remain in authoring/source/expedition. Motion, depth haze,
cloud shadows and river highlights are rendered in Godot, not baked to frames.
"""
from pathlib import Path
import hashlib
import json
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "archive/sources/backgrounds/authoring/source/expedition/sunlit_valley.png"
TARGET = ROOT / "assets/backgrounds/frames/expedition/mountain_valley.png"
METADATA = ROOT / "assets/backgrounds/metadata/expedition/landscape.json"


def main():
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    METADATA.parent.mkdir(parents=True, exist_ok=True)
    image = Image.open(SOURCE).convert("RGB")
    image = image.resize((640, 360), Image.Resampling.NEAREST)
    image = image.quantize(colors=56, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    image.save(TARGET, optimize=True)
    METADATA.write_text(json.dumps({
        "source": SOURCE.relative_to(ROOT).as_posix(),
        "texture": TARGET.relative_to(ROOT).as_posix(),
        "source_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        "projection": "sunlit pixel valley with cool overlapping mountain shadows and an open route clearing",
        "native_size": [640, 360], "palette_colors": 56, "sampling": "nearest",
        "display": {"source_color_mix": 1.0, "painting_strength": 1.0, "pan_frequency": 0.0016, "crop_scale": 0.94},
        "motion": ["distant haze", "moving cloud shadows", "sun shafts", "river highlights", "foreground mist"],
        "shaders": ["assets/ui/shaders/expedition_landscape.gdshader", "assets/ui/shaders/expedition_mist.gdshader"],
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Published {TARGET.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
