# Single-pose prompting

Every generation request produces exactly ONE character pose, or ONE projectile/effect state. Never ask the image model for an animation strip, sequence, collage, panels or a sprite sheet.

## Prompt structure

```text
Image 1: STYLE ONLY, the bundled simple_pixel_reference.png (or the user's explicit replacement). Copy pixel construction and simplicity, not the mage, hood, outfit, staff, book or scenery.
Image 2 if supplied: canonical character identity reference. Keep species, anatomy, main outfit, weapons and palette; simplify any dense detail to Image 1's style.
Image 3 if both above are supplied: pose/layout reference. Use its coordinates and body scale, not its appearance. If no identity image is supplied, the pose guide is Image 2.
Subject: character, role and user-specified weapons/anatomy.
Pose: ONE precise instant of Action/frame index, including limb positions and weapon position.
Camera: fixed right-facing three-quarter side view; match canonical camera and physical body scale.
Composition: entire subject and effects visible with transparent margins. Do not zoom to fill the image.
Style: simple low-resolution 2D pixel sprite designed at {target_height}px logical body height. Large source image looks like a nearest-neighbor enlargement of that tiny sprite, not a pixel-filtered illustration. Large flat connected clusters, consistent square pixel steps, minimal facial marks, a few solid colors per main material, about 12–18 design colors (up to 24 for complex subjects), flat unlit color regions and selective dark boundaries, without lighting shadows or highlights. No individual fur strands, scales, engraving, microtexture, glossy shading, smooth gradients or dense glow haze. Japanese samurai/yokai cues stay simple and subordinate to the reference's visual complexity. 2x export density does not increase detail.
Output: PNG with genuine alpha transparency; alpha 0 outside the subject. No scenery, floor, ground shadow, contact shadow, cast shadow, drop shadow, ambient occlusion, halo, text, opaque background or painted checkerboard.
```

Set `transparent_background: true` in the actual tool call. Do not place `pixel art` in the negative prompt. Logical game canvas, body scale and root coordinates are deterministic export metadata, not guarantees of generated pixel positions. Preserve source masters for the final 2× C export. Do not request the model to bake sepia, gloom, hue rotation, bloom or sharpening; the local filter chain applies them consistently afterward.

Read [simple_pixel_style.md](simple_pixel_style.md) first. `generate_prompt.py` returns `reference_images` with explicit roles: attach those files in that order to the actual image tool; writing their paths in the prompt does not attach them. View local inputs before using them. A proportion such as two head-heights tall never requests two anatomical heads; head count comes from the species brief.

For independent projectiles/VFX, use the style image only by default. Refer to the character in text for the main colors; do not attach the full caster as an identity reference unless the requested image includes that caster. Specify exactly one effect state, no character or companion, sparse hard-edged pixel clusters and a clearly identified emitter/impact center. This avoids inheriting a full character in an intended standalone effect.

## Action planning examples

- Idle: neutral → inhale → exhale; reuse a file or adjust duration for holds.
- Thrust: ready → anticipation → maximum thrust → recovery. Make the impact frame short.
- Parry/riposte: guard → contact → deflection → counterthrust → recovery.
- Run: alternating foot contacts and passing/airborne poses; keep game translation separate.
- Hit: recoil → maximum flinch → recovery.
- Death: stagger → buckle → fall → settled corpse; final hold and loop=false.
- Projectile: single independent object, consistent local center; code handles travel.

Choose a few essential keyframes first. Additional distinct poses require a concrete motion need; do not automatically generate eight frames, interpolate with optical flow, or redraw the whole action after a quality check. Use duration and planned reuse when suitable; a sparse keyframe sequence is not guaranteed to look smooth.

## Art direction

Samurai-inspired visual language applies to all classes: lamellar/lacquer accents, tied cords, Japanese clothing construction and restrained clan/yokai motifs as appropriate. Preserve the user's rapier, crossbow, blowpipe, claws or quadrupedal body. Use role-specific clothing rather than adding a katana or helmet to every character.

## Source layout and anchors

Ask for the same camera and relative body scale. A shared source canvas or textual coordinates alone do not prove the model complied. Record each actual source anchor explicitly. If source zoom changes, measure `source_pixel_ratio` from a stable anatomical segment or layout marker, never the changing full-pose bounds. Anchor assignment is coordinate annotation, not an aesthetic quality review. If it cannot be established reliably, report that limitation instead of promising jitter-free output.
