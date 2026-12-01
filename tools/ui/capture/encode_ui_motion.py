"""Encode Godot's isolated UI capture as an animated review artifact (Pillow)."""
from pathlib import Path
import argparse
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument('--source', default='.local/artifacts/ui-motion-frames')
parser.add_argument('--out', default='docs/UI/ui-motion-preview.gif')
args = parser.parse_args()
source = ROOT / args.source
frames = []
for path in sorted(source.glob('frame-*.png')):
    with Image.open(path) as image:
        paper = Image.new('RGBA', image.size, (222, 208, 175, 255))
        paper.alpha_composite(image.convert('RGBA'))
        frames.append(paper.convert('RGB').quantize(colors=128, method=Image.Quantize.MEDIANCUT))
if not frames:
    raise SystemExit('No frames; run tools/ui/capture/record_ui_motion.gd with -- --smoke-test first.')
target = ROOT / args.out
target.parent.mkdir(parents=True, exist_ok=True)
frames[0].save(target, save_all=True, append_images=frames[1:], duration=50, loop=0, optimize=True, disposal=2)
print(f'Encoded {len(frames)} frames, {target.stat().st_size:,} bytes: {target}')
