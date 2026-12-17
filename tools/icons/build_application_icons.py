#!/usr/bin/env python3
"""Build cross-platform macOS (.icns), Windows (.ico), and runtime (.png) application icons.

Design & platform conventions:
- macOS (.icns) & runtime (.png): 1024x1024 canvas with an Apple HIG 824x824
  superellipse (squircle, n=5.0), subtle top rim highlight, and soft contact shadow.
  Packaged via macOS `iconutil` into all 10 Retina iconset slots (16px..512px@2x).
- Windows (.ico): 1024x1024 canvas with a fuller 944x944 rounded tile (n=5.2,
  no outer drop shadow) so taskbar/Explorer icons match native Windows visual weight.
  Packaged into a 7-size PNG-in-ICO container (16, 24, 32, 48, 64, 128, 256 px).
- Small sizes (<=64px) receive gentle contrast and unsharp-mask clarity tuning.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path
import platform
import shutil
import struct
import subprocess
import sys

import numpy as np
from PIL import Image, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
APP_DIR = ROOT / "assets/icons/application"
DEFAULT_SOURCE = APP_DIR / "originals/expedition-guild-source.png"
ICONSET_DIR = ROOT / ".local/artifacts/application.iconset"
STEM = "expedition-guild"

MACOS_LOGICAL_SIZES = [16, 32, 128, 256, 512]
MACOS_DENSITIES = [1, 2]
WINDOWS_SIZES = [16, 24, 32, 48, 64, 128, 256]


def squircle_mask(size: int, n: float = 5.0, supersample: int = 4) -> Image.Image:
    """Return an antialiased superellipse alpha mask of shape (size, size)."""
    big = size * supersample
    coords = np.linspace(-1.0, 1.0, big, dtype=np.float32)
    xx, yy = np.meshgrid(coords, coords)
    dist = (np.abs(xx) ** n + np.abs(yy) ** n) ** (1.0 / n)
    alpha = np.clip((1.0 - dist) * (big * 0.5), 0.0, 1.0)
    mask = Image.fromarray((alpha * 255.0).astype(np.uint8), mode="L")
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def compose_tile(
    source: Image.Image,
    *,
    canvas_size: int = 1024,
    body_size: int = 824,
    squircle_n: float = 5.0,
    add_shadow: bool = True,
    rim_strength: float = 0.30,
) -> Image.Image:
    """Place square artwork into a superellipse tile with subtle rim light and optional shadow."""
    art = source.convert("RGBA").resize((body_size, body_size), Image.Resampling.LANCZOS)
    mask = squircle_mask(body_size, n=squircle_n)

    inner_mask = squircle_mask(body_size - 4, n=squircle_n)
    rim_canvas = Image.new("L", (body_size, body_size), 0)
    rim_canvas.paste(inner_mask, (2, 2))
    rim_arr = np.clip(
        np.array(mask, dtype=np.int16) - np.array(rim_canvas, dtype=np.int16),
        0,
        255,
    ).astype(np.uint8)
    grad = np.linspace(1.0, 0.18, body_size, dtype=np.float32)[:, None]
    rim_alpha = (rim_arr.astype(np.float32) * grad * rim_strength).astype(np.uint8)
    hl_arr = np.zeros((body_size, body_size, 4), dtype=np.uint8)
    hl_arr[..., 0] = 255
    hl_arr[..., 1] = 246
    hl_arr[..., 2] = 226
    hl_arr[..., 3] = rim_alpha
    highlight = Image.fromarray(hl_arr, mode="RGBA")

    tile = Image.new("RGBA", (body_size, body_size), (0, 0, 0, 0))
    tile.paste(art, (0, 0), mask)
    tile = Image.alpha_composite(tile, highlight)

    canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    offset = (canvas_size - body_size) // 2

    if add_shadow:
        shadow_layer = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
        shadow_shape = Image.new("RGBA", (body_size, body_size), (12, 16, 24, 96))
        shadow_layer.paste(shadow_shape, (offset, offset + int(canvas_size * 0.016)), mask)
        shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(radius=canvas_size * 0.022))
        canvas = Image.alpha_composite(canvas, shadow_layer)

    canvas.paste(tile, (offset, offset), tile)
    return canvas


def resize_with_clarity(master: Image.Image, pixels: int) -> Image.Image:
    """Downscale icon and apply gentle readability polish for small desktop sizes."""
    if master.size == (pixels, pixels):
        return master.copy()

    # Preserve crisp silhouette while boosting subtle detail clarity at small icon sizes.
    resized = master.resize((pixels, pixels), Image.Resampling.LANCZOS)
    if pixels <= 64:
        rgb = resized.convert("RGB")
        alpha = resized.getchannel("A")
        if pixels <= 24:
            rgb = ImageEnhance.Contrast(rgb).enhance(1.08)
            rgb = ImageEnhance.Color(rgb).enhance(1.08)
            rgb = rgb.filter(ImageFilter.UnsharpMask(radius=0.7, percent=115, threshold=2))
        else:
            rgb = ImageEnhance.Contrast(rgb).enhance(1.05)
            rgb = ImageEnhance.Color(rgb).enhance(1.05)
            rgb = rgb.filter(ImageFilter.UnsharpMask(radius=0.9, percent=95, threshold=2))
        resized = rgb.convert("RGBA")
        resized.putalpha(alpha)
    return resized


def png_bytes(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def write_ico(windows_master: Image.Image, dest: Path) -> None:
    """Write a multi-resolution PNG-encoded ICO file for Windows desktop & taskbar."""
    entries: list[tuple[int, bytes]] = []
    for size in WINDOWS_SIZES:
        frame = resize_with_clarity(windows_master, size)
        entries.append((size, png_bytes(frame)))

    header = struct.pack("<HHH", 0, 1, len(entries))
    offset = 6 + len(entries) * 16
    directory = bytearray()
    payload = bytearray()
    for size, data in entries:
        dim = 0 if size == 256 else size
        directory.extend(struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(data), offset))
        payload.extend(data)
        offset += len(data)

    dest.write_bytes(header + bytes(directory) + bytes(payload))


def build_icns(macos_master: Image.Image, dest: Path) -> None:
    """Generate the 10-slot macOS Retina iconset and package `.icns` via `iconutil`."""
    if ICONSET_DIR.exists():
        shutil.rmtree(ICONSET_DIR)
    ICONSET_DIR.mkdir(parents=True, exist_ok=True)

    for logical in MACOS_LOGICAL_SIZES:
        for density in MACOS_DENSITIES:
            suffix = "@2x" if density == 2 else ""
            out = ICONSET_DIR / f"icon_{logical}x{logical}{suffix}.png"
            frame = resize_with_clarity(macos_master, logical * density)
            frame.save(out, format="PNG", optimize=True)

    if platform.system() != "Darwin":
        print("Non-macOS host detected: generated .iconset only; run on macOS to package .icns.")
        return

    subprocess.run(
        ["/usr/bin/iconutil", "-c", "icns", str(ICONSET_DIR), "-o", str(dest)],
        check=True,
    )


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def update_manifest(source_rel: str) -> None:
    files = [
        source_rel,
        f"{STEM}.png",
        f"{STEM}.icns",
        f"{STEM}.ico",
        "menu_bar.svg",
    ]
    digests = {
        rel: sha256_file(APP_DIR / rel)
        for rel in files
        if (APP_DIR / rel).is_file()
    }
    manifest = {
        "id": STEM,
        "created": "2026-12-17",
        "generator": "tools/icons/build_application_icons.py (PIL superellipse composition + macOS iconutil + 7-size PNG-in-ICO).",
        "artwork": "Moonlit Japanese camp gate (kabukimon) in crisp pixel art: warm glowing central paper lantern, crimson mountain-sun and jade-diamond expedition banners, full moon halo, and stone sanctuary path.",
        "prompts": "prompts.json",
        "master": source_rel,
        "runtime": f"{STEM}.png",
        "native_macos": f"{STEM}.icns",
        "native_windows": f"{STEM}.ico",
        "menu_bar": "menu_bar.svg",
        "macos_logical_sizes": MACOS_LOGICAL_SIZES,
        "macos_densities": MACOS_DENSITIES,
        "windows_sizes": WINDOWS_SIZES,
        "sha256": digests,
    }
    (APP_DIR / "manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Build macOS & Windows application icons.")
    parser.add_argument(
        "--source",
        type=Path,
        default=DEFAULT_SOURCE,
        help="Path to square full-bleed master artwork image.",
    )
    args = parser.parse_args()

    source_path = args.source.resolve()
    if not source_path.is_file():
        print(f"ERROR: source artwork not found: {source_path}", file=sys.stderr)
        return 1

    src = Image.open(source_path).convert("RGBA")
    if src.width != src.height:
        print(f"ERROR: source artwork must be square, got {src.size}", file=sys.stderr)
        return 1

    # Gentle master vibrance & clarity tune for crisp cross-platform desktop contrast.
    src_rgb = src.convert("RGB")
    src_rgb = ImageEnhance.Contrast(src_rgb).enhance(1.04)
    src_rgb = ImageEnhance.Color(src_rgb).enhance(1.04)
    src = src_rgb.convert("RGBA")

    macos_master = compose_tile(
        src,
        canvas_size=1024,
        body_size=824,
        squircle_n=5.0,
        add_shadow=True,
        rim_strength=0.32,
    )
    windows_master = compose_tile(
        src,
        canvas_size=1024,
        body_size=944,
        squircle_n=5.2,
        add_shadow=False,
        rim_strength=0.28,
    )

    runtime_png = APP_DIR / f"{STEM}.png"
    icns_path = APP_DIR / f"{STEM}.icns"
    ico_path = APP_DIR / f"{STEM}.ico"

    macos_master.save(runtime_png, format="PNG", optimize=True)
    write_ico(windows_master, ico_path)
    build_icns(macos_master, icns_path)

    source_rel = (
        source_path.relative_to(APP_DIR).as_posix()
        if source_path.is_relative_to(APP_DIR)
        else DEFAULT_SOURCE.relative_to(APP_DIR).as_posix()
    )
    update_manifest(source_rel)

    print(
        f"Built application icons:\n"
        f"  runtime : {runtime_png.relative_to(ROOT)} ({runtime_png.stat().st_size:,} bytes)\n"
        f"  macOS   : {icns_path.relative_to(ROOT)} ({icns_path.stat().st_size:,} bytes)\n"
        f"  Windows : {ico_path.relative_to(ROOT)} ({ico_path.stat().st_size:,} bytes)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
