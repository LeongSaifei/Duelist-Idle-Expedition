# AbyssTentacle 深渊触手

- 阵营：Monsters / Void（魔物 / 虚空）。
- 定位：虚空召唤物、阵地控制。
- 比例：5 头身档位的修长触手，游戏内目标视觉高度 64px；非人形，不含字面上的头部。
- 视角：朝右的四分之三侧面。
- 外观：单根粗壮异界触手，黑曜石倒刺、紫色吸盘、发光复眼，根部为虚空裂口。
- 技能：深渊狂涌·群体缠绕。
- 机制：虚空召唤，大范围缠绕敌人并定身 3 秒。
- 生成方式：Codex 内置 imagegen；参考图与每个动作各请求一次。
- 交付：按纯黑背景 PNG 请求生成，原样保留工具文件；未切片、缩放、重排或补帧间空白，未进行生成后的画面质量复核。
- 帧数是提示词中的请求目标，未经逐帧检测。64px 是后续游戏内目标；原图尚未完成引擎固定网格校准。
- 文件实际格式、尺寸、原始路径和 SHA-256 见 generation.json。
- 格式例外：Attack.png 与 Death.png 的实际编码为 JPEG，工具文件名和 MIME 类型均标为 PNG。遵循原样交付要求，未转码或重新生成。参考图、Idle 与 Hit 为 PNG 编码。

| 动作 | 文件 | 请求帧数 |
| --- | --- | --- |
| Idle | AbyssTentacle_Idle.png | 8 |
| Attack | Attack.png | 8 |
| Hit | Hit.png | 4 |
| Death | Death.png | 8 |

## 角色参考图提示词

```text
Use case: stylized-concept. Asset type: original pixel-art character identity reference for Duelist-Idle-Expedition, a 2.5D dark-fantasy game.
Primary request: exactly ONE full-body AbyssTentacle 深渊触手, Monsters / Void faction. A stationary void-summoned battlefield tentacle that lashes and entangles enemies to root them for 3 seconds. This is an alien TENTACLE, not a humanoid and not an octopus creature with multiple arms. Its proportion category is the tall/slender 5-head tier, intended in-game height about 64px, with no literal humanoid head. One massive tapering muscular appendage rising vertically out of a compact black void aperture on the ground, bending into a sinister S curve toward the RIGHT, with its tip hooked forward. Deep indigo-violet leathery flesh, black-obsidian armored ridges and short backward-facing thorn barbs along the outer edge, a single readable row of lavender suction cups on the inward curve, three small glowing magenta compound-eye nodules embedded along the upper stalk. Violet crystal veins are sparse and chunky, not busy. Broad anchored lower stalk, a graceful long middle curve, narrow whip-like tip. Clearly different from a humanoid blade assassin. Its compact aperture has only a few angular violet rune segments, contained closely around the base; no platform or floor scenery.
Composition: one complete centered character, same right-facing THREE-QUARTER SIDE view used by side-view game sprites, eye-level camera with slight turn to reveal the inner suckers. Not isometric or top-down. Show all of the tip and all of the anchored base, with generous black margins.
Style: authentic low-resolution PIXEL ART, bold square pixel clusters, deliberate stepped edges, restricted black/indigo/violet/lavender palette with magenta eye pinpoints, crisp silhouettes readable at a 64px game target. Preserve generated resolution; this is not a request to resize. No antialiasing, gradients, blur, smooth painting, soft glow or 3D rendering.
Background: pure solid opaque black #000000 throughout. No cast shadow, floor line, landscape, labels, lettering, UI, decorative frame, watermark, other creatures, extra tentacles, or detached object studies. Return one original PNG.
```

## Idle 提示词

```text
Use case: stylized-concept. Asset type: one original uncut pixel-art animation source strip for Duelist-Idle-Expedition.
Reference image 1 is the LOCKED CHARACTER IDENTITY REFERENCE. Create animated poses of exactly this AbyssTentacle 深渊触手, Monsters / Void stationary summon. Preserve ONE muscular tapering indigo-violet tentacle with black obsidian spined outer ridge, lavender inner suction-cup row, three magenta compound-eye nodules along the upper stalk, sparse violet veins, the curved whip tip and compact violet-rune black aperture at its base. No humanoid features, no extra tentacles, no enemies or other characters. Tall slender 5-head-tier proportions, intended in-game height 64px; keep original generated resolution. Every pose has the same design, palette, thickness, camera angle, and pixel scale; bend/stretch or retract physically without rescaling the character.
Wide panoramic canvas, approximately 3:1 aspect ratio. Exactly ONE horizontal row read left to right. Each pose in a separate spacious equal-width area. Consistent RIGHT-FACING THREE-QUARTER SIDE view, eye-level sprite camera, no top-down view, isometric view, or camera rotation. Bases aligned on one ground baseline, stationary anchored creature. All tentacle tips, barbs, base runes and effects fully contained within each pose's allotted area.
Mandatory isolation: the bodies, barbs, tips, rune rings, particles and ALL special effects of neighboring poses must NEVER touch or overlap. Leave a broad band of empty BLACK #000000 between every adjacent pair. Even the widest lash fits in its own area. No trails or lines connecting frames. Generous black margins on all sides. No visible grids, frame borders, numbers, text, watermark, labels or UI.
Authentic dark-fantasy low-resolution PIXEL ART, intentional square pixel clusters, stepped hard edges, limited indigo/purple/lavender palette and magenta eyes. No antialiasing, blur, soft glow, gradients, smooth painting, photograph or 3D render. Opaque pure solid black #000000 background. No scenery, floor plane, cast shadow or background decoration; only each character's compact local aperture is present. Deliver as one original PNG.

Animation Idle:
Exactly EIGHT distinct sequential poses forming one seamless IDLE WRITHING loop 蠕动. The long anchored tentacle undulates slowly in an S-shape. Frame 1: original upright forward-hooked rest curve. 2: lower stalk subtly contracts. 3: a muscular bulge travels upward through the middle. 4: upper curve lifts and tip curls inward a little. 5: ripple passes into the tip; eyes brighten slightly. 6: tip relaxes outward. 7: middle curve returns to rest. 8: matches frame 1 for a seamless loop. Base stays fixed; no locomotion, no new limbs, no flickering between different creature designs. Every area shows the complete rooted tentacle and its aperture.
```

## Attack 提示词

```text
Use case: stylized-concept. Asset type: one original uncut pixel-art animation source strip for Duelist-Idle-Expedition.
Reference image 1 is the LOCKED CHARACTER IDENTITY REFERENCE. Create animated poses of exactly this AbyssTentacle 深渊触手, Monsters / Void stationary summon. Preserve ONE muscular tapering indigo-violet tentacle with black obsidian spined outer ridge, lavender inner suction-cup row, three magenta compound-eye nodules along the upper stalk, sparse violet veins, the curved whip tip and compact violet-rune black aperture at its base. No humanoid features, no extra tentacles, no enemies or other characters. Tall slender 5-head-tier proportions, intended in-game height 64px; keep original generated resolution. Every pose has the same design, palette, thickness, camera angle, and pixel scale; bend/stretch or retract physically without rescaling the character.
Wide panoramic canvas, approximately 3:1 aspect ratio. Exactly ONE horizontal row read left to right. Each pose in a separate spacious equal-width area. Consistent RIGHT-FACING THREE-QUARTER SIDE view, eye-level sprite camera, no top-down view, isometric view, or camera rotation. Bases aligned on one ground baseline, stationary anchored creature. All tentacle tips, barbs, base runes and effects fully contained within each pose's allotted area.
Mandatory isolation: the bodies, barbs, tips, rune rings, particles and ALL special effects of neighboring poses must NEVER touch or overlap. Leave a broad band of empty BLACK #000000 between every adjacent pair. Even the widest lash fits in its own area. No trails or lines connecting frames. Generous black margins on all sides. No visible grids, frame borders, numbers, text, watermark, labels or UI.
Authentic dark-fantasy low-resolution PIXEL ART, intentional square pixel clusters, stepped hard edges, limited indigo/purple/lavender palette and magenta eyes. No antialiasing, blur, soft glow, gradients, smooth painting, photograph or 3D render. Opaque pure solid black #000000 background. No scenery, floor plane, cast shadow or background decoration; only each character's compact local aperture is present. Deliver as one original PNG.

Animation Attack:
Exactly EIGHT distinct sequential poses of a heavy TENTACLE WHIP LASH 抽打, with a brief curling follow-through implying area entanglement. Frame 1: forward-facing upright ready curve. 2: coil the top half backward into a tight windup above the anchored base. 3: accelerate the tip forward and down. 4: maximum forward-downward whip impact toward the right, elastic tentacle arc contained completely within its own wide area, short sharp violet impact pixels near the tip. 5: follow through with tip hooked into a compact grasping curve and one SMALL bounded violet arc suggesting an entangling pulse. 6: recoil toward the base. 7: straighten back upward. 8: original ready posture. Base must remain fixed. The mechanic is area root for 3 seconds but draw no enemies, timers, text or extra tentacles. Effects only appear locally inside their own pose and never connect adjacent frames.
```

## Hit 提示词

```text
Use case: stylized-concept. Asset type: one original uncut pixel-art animation source strip for Duelist-Idle-Expedition.
Reference image 1 is the LOCKED CHARACTER IDENTITY REFERENCE. Create animated poses of exactly this AbyssTentacle 深渊触手, Monsters / Void stationary summon. Preserve ONE muscular tapering indigo-violet tentacle with black obsidian spined outer ridge, lavender inner suction-cup row, three magenta compound-eye nodules along the upper stalk, sparse violet veins, the curved whip tip and compact violet-rune black aperture at its base. No humanoid features, no extra tentacles, no enemies or other characters. Tall slender 5-head-tier proportions, intended in-game height 64px; keep original generated resolution. Every pose has the same design, palette, thickness, camera angle, and pixel scale; bend/stretch or retract physically without rescaling the character.
Wide panoramic canvas, approximately 3:1 aspect ratio. Exactly ONE horizontal row read left to right. Each pose in a separate spacious equal-width area. Consistent RIGHT-FACING THREE-QUARTER SIDE view, eye-level sprite camera, no top-down view, isometric view, or camera rotation. Bases aligned on one ground baseline, stationary anchored creature. All tentacle tips, barbs, base runes and effects fully contained within each pose's allotted area.
Mandatory isolation: the bodies, barbs, tips, rune rings, particles and ALL special effects of neighboring poses must NEVER touch or overlap. Leave a broad band of empty BLACK #000000 between every adjacent pair. Even the widest lash fits in its own area. No trails or lines connecting frames. Generous black margins on all sides. No visible grids, frame borders, numbers, text, watermark, labels or UI.
Authentic dark-fantasy low-resolution PIXEL ART, intentional square pixel clusters, stepped hard edges, limited indigo/purple/lavender palette and magenta eyes. No antialiasing, blur, soft glow, gradients, smooth painting, photograph or 3D render. Opaque pure solid black #000000 background. No scenery, floor plane, cast shadow or background decoration; only each character's compact local aperture is present. Deliver as one original PNG.

Animation Hit:
Exactly FOUR distinct sequential poses of a HIT REACTION by tightening 缩紧. Frame 1: upper stalk flinches backward and tip recoils. 2: maximum defensive contraction, entire upper tentacle tightens into a compact spiral, suckers bunch up, thorn ridge remains visible, magenta eyes narrow. 3: cautiously release the coil and lengthen the upper stalk. 4: return to original upright hooked guard. Keep base anchored and camera fixed. No detached pieces, no permanent damage, no attacker, no blood; one complete readable character in each of four isolated areas.
```

## Death 提示词

```text
Use case: stylized-concept. Asset type: one original uncut pixel-art animation source strip for Duelist-Idle-Expedition.
Reference image 1 is the LOCKED CHARACTER IDENTITY REFERENCE. Create animated poses of exactly this AbyssTentacle 深渊触手, Monsters / Void stationary summon. Preserve ONE muscular tapering indigo-violet tentacle with black obsidian spined outer ridge, lavender inner suction-cup row, three magenta compound-eye nodules along the upper stalk, sparse violet veins, the curved whip tip and compact violet-rune black aperture at its base. No humanoid features, no extra tentacles, no enemies or other characters. Tall slender 5-head-tier proportions, intended in-game height 64px; keep original generated resolution. Every pose has the same design, palette, thickness, camera angle, and pixel scale; bend/stretch or retract physically without rescaling the character.
Wide panoramic canvas, approximately 3:1 aspect ratio. Exactly ONE horizontal row read left to right. Each pose in a separate spacious equal-width area. Consistent RIGHT-FACING THREE-QUARTER SIDE view, eye-level sprite camera, no top-down view, isometric view, or camera rotation. Bases aligned on one ground baseline, stationary anchored creature. All tentacle tips, barbs, base runes and effects fully contained within each pose's allotted area.
Mandatory isolation: the bodies, barbs, tips, rune rings, particles and ALL special effects of neighboring poses must NEVER touch or overlap. Leave a broad band of empty BLACK #000000 between every adjacent pair. Even the widest lash fits in its own area. No trails or lines connecting frames. Generous black margins on all sides. No visible grids, frame borders, numbers, text, watermark, labels or UI.
Authentic dark-fantasy low-resolution PIXEL ART, intentional square pixel clusters, stepped hard edges, limited indigo/purple/lavender palette and magenta eyes. No antialiasing, blur, soft glow, gradients, smooth painting, photograph or 3D render. Opaque pure solid black #000000 background. No scenery, floor plane, cast shadow or background decoration; only each character's compact local aperture is present. Deliver as one original PNG.

Animation Death:
Exactly EIGHT sequential stages of DEATH by RETRACTING INTO THE GROUND 缩入地面, not exploding or dissolving in the air. Frame 1: tall stalk loses tension and droops at its tip. 2: tentacle folds inward and begins to withdraw through its own base aperture. 3: lower half visibly slides down into the aperture, upper stalk half-height. 4: only the curled upper third remains above the base. 5: short coiled section and hooked tip disappear into the opening. 6: only the very tip and its last dim eye glint remain above the shrinking aperture. 7: tentacle fully gone, small closing angular violet aperture only. 8: aperture sealed, one tiny dim violet rune-pixel remnant at the baseline, surrounded by empty black. The progressive reduction is physical retraction below the baseline, NOT rescaling an upright intact tentacle. Exactly eight distinct spaced stages, keep even the tiny final stages at their assigned locations. No portal in the sky, no large cloud, no spreading rubble, no extra tentacles. Last stage holds.
```
