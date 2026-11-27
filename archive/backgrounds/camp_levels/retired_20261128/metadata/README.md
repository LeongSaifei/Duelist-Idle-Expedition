# Original camp headquarters · Lv.1–39

[Backgrounds Index](../../README.md) · [Camp Headquarters UI](../../../../docs/UI/camp-headquarters.md)

Each level is a separate original image generated with the built-in `image_gen` tool. All 39 levels use front-facing 2D pixel art matching the adjacent town buildings: only front walls, horizontal eaves, flat shading, natural timber colors and transparent backgrounds. The progression retains thatched huts at Lv.1–5, tiled lodges at Lv.6–11, two-storey residences at Lv.12–20, three-storey keeps at Lv.21–29 and taller keeps at Lv.30–39. All generation and material-correction prompts are preserved in `../../authoring/source/camp_levels/prompts.json`.

- Original transparent cutouts: `assets/backgrounds/authoring/source/camp_levels/level_01.png` through `level_39.png`.
- Runtime sprites: `assets/backgrounds/frames/camp_levels/`, 512×448 RGBA, fixed foot anchor (256,416), maximum subject box 456×384.
- Manifest: `manifest.json` records the source rectangle, original and runtime hashes, and foot anchor for each level.
- Contact sheet: `assets/backgrounds/previews/camp_levels/all_levels.png`.

Rebuild (originals remain unchanged):

```sh
Godot --headless --path . --script tools/backgrounds/build_camp_levels.gd
Godot --headless --editor --path . --import
Godot --path . --script tools/backgrounds/preview_camp_levels.gd
python3 tools/check_asset_layout.py
```

The runtime `camp_overview_art.gd` keeps the house rigid and grounded while animating independent smoke, windborne leaves, cloud lighting and amber light flicker. Settings freeze the illustration's own clock and shader; hidden pages stop processing. No gameplay economy values or unlock conditions are changed. Upgrades swap to the next artwork immediately and use a brief light transition.

The 10 expedition regions cap camp level at 37 (with artwork prepared through Lv.39). Extending camp progression beyond Lv.39 requires additional per-level images and compiler/renderer range extensions; economy rules are not capped by this artwork set.

2026-11-08 continuity pass: levels 11, 24 and 31 were regenerated using the immediately preceding level as the structural reference. The existing core, upper roof massing and side tower remain, with incremental extensions. Exact prompts replace the corresponding entries in `prompts.json`; previous source PNGs and prompt records are archived at `archive/backgrounds/camp_levels/pre_refinement_20261108/`. The camp dock now shares these same per-level runtime sprites with the headquarters page.

`headquarters_tone.gdshaderinc` passes the authored colors through unchanged to the headquarters page’s own light shader. The camp dock uses `preserve_base_color` to bypass only the static desaturation, brown shadow lift and fixed brightness offset. Environmental light, foreground rays, hover outlines and press highlights remain active. Neighboring buildings retain their existing shader. Each surface retains its own environmental light and motion; overview amber flicker remains subtle. The extra headquarters grade was removed after in-game review on 2026-11-10 because it made the new front-facing sprite visibly grayer than the surrounding town art.

2026-11-10 front-view pass: Lv.1 uses `town/forge/000.png` as the palette and flat perspective reference. Lv.2–39 were redrawn using the new Lv.1 and forge as style references, retaining each level’s floor count, wings and entrance additions. The original Lv.1 is preserved at `archive/backgrounds/camp_levels/pre_flat_front_20261110/`; the original Lv.2–39 and their prompts are preserved at `archive/backgrounds/camp_levels/pre_flat_upgrades_20261110/`. The compiler downsamples each sprite to a maximum 228×192 subject then doubles it with nearest sampling into the existing 512×448 canvas, retaining the (256,416) foot anchor and true transparency. Both runtime surfaces and the contact sheet use nearest filtering for every level. Prompt and reference paths are recorded in `prompts.json`.

The overview shader now multiplies the graded sampled texture by the vertex tint only. Fragment `COLOR` already contains the sampled texture in Godot; the former multiplication applied texture RGB and alpha twice, darkening and intensifying the illustration.

The dock fits the visible sprite bounds instead of the transparent canvas into a maximum 160×100 area (reduced only to fit small windows). The fixed foot anchor lands 20 pixels above the entrance’s bottom, matching the forge and pavilion; the house is centered over its plaque. Lv.1 is about 35% larger than its former 73-pixel visible height at 1280×160. Shadow strips follow the new foundation. The parasol bench moves clear of the larger facade and hides when the entrance has insufficient space. `tests/ui/test_headquarters_layout.gd` verifies all 39 levels at 900×144, 1280×160 and 1920×200. Transparent margins are excluded from facility geometry checks.

Roof material review completed on 2026-11-11: Lv.27, 29, 31, 32, 33, 35, 36 and 37 now use charcoal-gray ceramic roofs on every tier and attached wing. Built-in image_gen edited only roof coverings, preserving the front-facing 2D architecture. The former warm-roof sprites, their source hashes and prompt snapshot are archived at `archive/backgrounds/camp_levels/pre_gray_roofs_20261111/`. Exact edit prompts and reference paths are recorded in `prompts.json`; `material_review_pending` is empty.

`tests/ui/test_headquarters_colors.gd` verifies the ungraded base against a direct-render reference with environmental lighting disabled, then separately checks that sunlight, hover and press effects remain visible for Lv.1, 6, 12, 21, 30 and 39. Run this test with a renderer, without `--headless`.
