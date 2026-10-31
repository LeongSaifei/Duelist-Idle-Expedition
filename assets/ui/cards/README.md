# Humans illustrated card covers

`humans/` contains one finished illustration for every top-level Humans role in
`assets/animations/characters/gallery_catalog.json` (50 covers). These are cover
portraits, separate from the untouched pixel animations on the center stage.

The illustrations were generated individually with the built-in ImageGen tool on
2026-10-31, using a labeled contact sheet of the canonical pixel characters as
identity reference. Shared direction: hand-painted gouache, fine paper grain,
mature proportions, readable waist-up framing, parchment atmosphere, restrained
ivory light and teal shadows. No text, borders or UI are baked into the pictures.
The slot-card framing is a UI treatment inspired by collectible card slots; no
commercial-game art is used.

`humans/manifest.json` records each character ID, source animation resource,
illustration filename, generated source identifier, reference coordinates, SHA-256
and the prompt template. `humans/prompts.json` preserves all 50 exact prompts;
`reference/human_pixel_identity.jpg` preserves the labeled reference sheet. ShadowBlade received
an additional correction: pointed charcoal-purple hood, concealed face with golden
eyes, violet-black leather, bronze trim and curved dagger; remove red headband,
ribbons and sash while retaining the series' gouache finish.

To prepare new identity references, run:

```sh
Godot --path . --script tools/ui/prepare_human_card_references.gd
```

References and intermediate output go to `.local/artifacts/roster-redesign/`.
That tool never overwrites production illustrations. Copy selected ImageGen
outputs into the matching stable filename, retain the existing `.import` identity,
update the manifest hash and provenance, then reimport. Runtime imports limit the
long edge to 512 pixels; the original finished PNGs remain available here.
Card artwork uses linear filtering; character animation retains nearest filtering.

Validation and isolated native preview:

```sh
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/ui/preview_roster_redesign.gd -- --smoke-test --drag-smoke
```

Drag an owned roster card onto an empty deployment slot. Drag a deployed slot
back to the roster to recall it. Changes apply immediately through the existing capacity and eligibility rules,
without confirmation dialogs, and never start an expedition. Clicking a filled slot only selects its
member for inspection. Unowned/unimplemented covers remain inspectable but do not
offer deployment.

## Floating paper presentation

Character cards now keep a fixed input/drag rectangle and an independent visual
surface. `floating_card_stock.gdshader` supplies fixed paper fibers, fine grain,
directional relief lighting and a restrained moving light patch. A separate
`floating_card_shadow.gdshader` casts a broad soft shadow onto the surface below.
Selection lifts the visual sheet; hover gives a smaller lift and pointer-driven
foreshortening/tilt. No selected outline, red side stripe or generic button glow
is drawn over these cards. Their existing PNGs and import identities are unchanged.

The reduced-motion setting removes pointer tilt, transitions and shader time
variation while retaining static selection depth. Decoration passes input through;
layout, clicking and drag targets stay fixed. The visual-only demo uses no saves:

```sh
Godot --path . --script tools/ui/preview_floating_cards.gd -- --smoke-test
```

It writes native frames and selected-card screenshots under
`.local/artifacts/floating-cards/` for comparison and motion review.

## Roster display and deployment layout

The center column contains a narrow information rail (name, class, level and
status), a full animation display beside it, and a horizontal deployment-card
row underneath. Deployment portraits use the same floating stock as roster cards;
labels are hidden and the member name/class/level are available on hover. The row
stays beneath the display even at compact window sizes.

Permanent animation button rows are hidden in the roster. Right-click the display
to choose an action or pause/resume. Other read-only almanac screens retain their
existing playback controls.

Roster animations use one category-wide, density-normalized ruler computed from
all Humans animation bounds, with a shared foot baseline. There is no per-character
close-up fitting, so changing characters or actions preserves original relative
sizes. The source frames and pixel densities are unchanged.
