# Single-pose prompting

Every generation request produces exactly ONE character pose, or ONE projectile/effect state. Never ask the image model for an animation strip, sequence, collage, panels or a sprite sheet.

## Prompt structure

```text
Image 1: canonical character identity reference. Match face, anatomy, outfit, weapons and palette.
Image 2 if supplied: pose/layout reference. Use its coordinates and body scale, not its appearance.
Subject: character, role and user-specified weapons/anatomy.
Pose: ONE precise instant of Action/frame index, including limb positions and weapon position.
Camera: fixed right-facing three-quarter side view; match canonical camera and physical body scale.
Composition: entire subject and effects visible with transparent margins. Do not zoom to fill the image.
Style: Japanese samurai-inspired pixel art, clear silhouette, large deliberate pixel clusters, limited material palette, hard edges. No dense microtexture, dithering or scattered highlight noise.
Output: PNG with genuine alpha transparency; no scenery, floor, shadows, text, opaque background or painted checkerboard.
```

Set `transparent_background: true` in the actual tool call. Do not place `pixel art` in the negative prompt. Logical game canvas, body scale and root coordinates are deterministic export metadata, not guarantees of generated pixel positions. Preserve source masters for the final 2× C export. Do not request the model to bake sepia, gloom, hue rotation, bloom or sharpening; the local filter chain applies them consistently afterward.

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
