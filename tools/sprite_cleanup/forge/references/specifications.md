# Logical frames, mixed pixel density and Godot export

## Logical 1× frame profiles

| Tier | Idle body height | Canvas | Default root pivot |
| --- | --- | --- | --- |
| 5head | 58–64px (61) | 162×162 | (81,101) |
| 3.5head | 48–52px (50) | 162×162 | (81,101) |
| 3head | 36–42px (39) | 162×162 | (81,101) |
| 1.5–2head/pet | 18–30px (24) | 100×100 or explicit 90×90 | (50,64) for 100×100; configure 90×90 separately |

Explicit user heights override defaults. Define the standard idle body's measuring convention once; weapons, particles and extended cloak edges are not a body-height ruler. New single-pose resources use twice these canvas, pivot and body-height values; legacy multi-frame sheets stay at density 1. Runtime size is normalized, so resource density does not double the character. The final frame includes generous transparent margins. Crouching is shorter, thrusting is wider and death poses may be horizontal.

## Coordinate contract

The logical body height also sets the visual-detail budget: read [simple_pixel_style.md](simple_pixel_style.md). A 50px character is designed as a simple 50px sprite even when the resource is 100 pixels tall. The 2× resource density and a large source master are not instructions for twice as many scales, facial features or cloth folds. Proportion tiers are body-height ratios, not anatomical head counts.

- One source file contains one pose. Never infer a frame grid or separate touching figures from old sheets.
- Determine base scale once: target idle body height / measured source reference body height.
- Each source frame has an explicit source-space anchor. Source zoom calibration, if needed, uses a documented stable segment (`source_pixel_ratio`), not its overall alpha box.
- Place source anchor at target pivot + explicit target-pixel offset. This preserves intentional airborne/root offsets; do not snap every foot or the lowest visible pixel to y=101.
- The initial manifest exporter uses nearest-neighbor only for logical calibration/staging. The final C exporter reads the original master and uses BOX area reduction at 2× density, then fixed palette processing and native grading/sharpening. It never enlarges the low-resolution staging PNG. Placement still uses the explicit source root and uniformly scaled offsets.
- Alpha bounds may be used only to detect blank images and overflow, not as a centering or scaling target. Reject visible overflow before saving; never shrink-to-fit, clip, enlarge a particular pose canvas to conceal overflow, or auto-regenerate. The planned 2× density transform applies uniformly to the entire asset.
- Independent projectiles/effects use their own manifest and chosen frame profile. Their root may be their center or impact point.

## Godot resources

The staging exporter writes independent logical PNG frames and a SpriteFrames resource with manifest FPS, loop and relative per-frame duration. It also writes an AnimatedSprite2D scene with `texture_filter = 1` (Nearest), `centered = false`, and `offset = -pivot`. Thus the logical staging pivot (81,101) uses offset (-81,-101). Final 2× resources use a 324×324 canvas, offset (-162,-202), scale (0.5,0.5), and pixel_density=2 metadata. Both represent the same world root. Do not restore centered=true with an arbitrary offset.

Import PNGs losslessly without mipmaps; texture filtering is a Godot 4 CanvasItem/project setting, not a requirement to fabricate .import sidecars. Node origin is the unit's world root; parent Y-sort, collision and hitboxes are separate gameplay concerns. Death uses loop=false so playback stops at its final frame. The generated scene is visual-only and does not replace existing combat scenes.

Publish final PNGs to assets/sprites and final resources/catalogs to assets/animations/characters through the maintained pipeline. Keep calibration and version outputs under .tools; historical archives stay immutable. See [processing_pipeline.md](processing_pipeline.md).

No atlas is required. If an atlas is later explicitly requested, pack these known-size final frames by coordinates, never re-slice AI artwork. Eight 162×162 frames would form 1296×162; actual frame counts come from the action plan.

## Automated checks

Check PNG/real alpha, manifest completeness, valid finite scales/anchors, FPS and durations, empty-frame policy, output paths and visible overflow. Preserve originals and stop with a concrete error on failure. Do not run image-overlap inspection, subjective visual-quality loops or automatic image generation retries.
