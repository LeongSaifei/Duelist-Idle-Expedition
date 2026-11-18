"""Opt individual HD pose PNGs into lossless trimming, retaining Godot resource UIDs."""
import argparse
import hashlib
import re
from pathlib import Path

from asset_paths import ROOT, RUNTIME_SPRITES


def configure(folder: Path) -> int:
    changed = 0
    for image in sorted(folder.rglob("*.png")):
        if not image.stem.isdecimal():
            continue
        sidecar = image.with_suffix(".png.import")
        old = sidecar.read_text(encoding="utf-8") if sidecar.exists() else ""
        if 'importer="expedition.trimmed_pose"' in old and "process/fix_alpha_border=" in old:
            continue
        uri = "res://" + image.relative_to(ROOT).as_posix()
        digest = hashlib.md5(uri.encode()).hexdigest()
        output = f"res://.godot/imported/{image.name}-{digest}.res"
        uid = re.search(r'^uid="[^"]+"$', old, re.MULTILINE)
        identity = uid[0] + "\n" if uid else ""
        alpha_border = "false" if "process/fix_alpha_border=false" in old else "true"
        config = (
            '[remap]\n\nimporter="expedition.trimmed_pose"\ntype="AtlasTexture"\n'
            f'{identity}path="{output}"\n\n[deps]\n\nsource_file="{uri}"\n'
            f'dest_files=["{output}"]\n\n[params]\n\nprocess/fix_alpha_border={alpha_border}\n'
        )
        sidecar.write_bytes(config.encode())
        changed += 1
    return changed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", nargs="?", type=Path, default=RUNTIME_SPRITES)
    print("Configured pose imports:", configure(parser.parse_args().folder.resolve()))
