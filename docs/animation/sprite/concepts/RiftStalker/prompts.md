# RiftStalker 裂隙刃魔

- 阵营：Monsters / Void（魔物 / 虚空）
- 定位：相位刺客
- 比例：3 头身，游戏内目标视觉高度 42px。
- 视角：朝右的四分之三侧面。
- 外观：黑曜石外骨骼甲壳、双臂一体化螳螂紫晶刃。
- 机制：闪烁至后排，以双刃剪切造成无视护甲的暴击。
- 生成方式：Codex 内置 imagegen。参考图与每个动作各请求一次。
- 交付：按纯黑背景 PNG 请求生成，原样保留工具输出和实际尺寸；未切片、未缩放、未重排、未补帧间空白。按照 sprite-forge 流程不进行生成后的画面质量复核。
- 格式例外：基本文件信息显示 Run.png 实际为 JPEG 编码，工具的文件名和 MIME 类型均标为 PNG。遵循原样交付要求，未重新生成或转码；其余六张图片（含参考图）为 PNG 编码。各文件的实际格式、尺寸、原始路径与 SHA-256 见 generation.json。
- 下列帧数为生成请求中的目标帧数，未经逐帧检测；原始条带尚未完成引擎固定网格校准。

| 动作 | 文件 | 请求帧数 |
| --- | --- | --- |
| Idle | RiftStalker_Idle.png | 8 |
| Attack1 | Attack1.png | 8 |
| Run | Run.png | 8 |
| Roll | Roll.png | 6 |
| Hit | Hit.png | 4 |
| Death | Death.png | 8 |

## 角色参考图提示词

```text
Use case: stylized-concept.
Asset type: Pixel-art character reference for the dark-fantasy 2.5D game Duelist-Idle-Expedition.
Primary request: One single full-body reference sprite of RiftStalker 裂隙刃魔, Monsters / Void faction, a phase assassin. Compact and dangerous bipedal alien mantis demon, exactly three-head-tall stylized proportions, designed to read at approximately 42 pixels tall in the game (visual design target, not an instruction to resample this output). Obsidian black and dark indigo segmented chitin armor, large angular insectoid head, swept-back short pointed crest, two narrow glowing violet eyes, slim waist, compact digitigrade insectoid legs with claw feet. Both FOREARMS are integrated curved mantis scythe blades of luminous purple crystal, no handheld swords and no hands holding weapons. Large recognizable violet hooked cutting edges, lavender and tiny almost-white pixel highlights, deeper violet blade interiors. Each scythe arm folds tightly along the thorax in a compact alert predator guard. No cape, no extra limbs. The signature is blink to the enemy backline for an armor-ignoring critical double-blade scissor attack. Hint at phase power with only a few tiny disconnected violet square motes close to the body.
Composition: exactly ONE character centered, fully visible from head crest to clawed feet, stable right-facing three-quarter SIDE view; eye-level side-game camera with only enough turn to see both blade arms. Not isometric and not top-down. Plenty of pure black margin. No additional views, no panels, no text.
Style: authentic hard-edged low-resolution PIXEL ART with deliberate large square pixel clusters and a small palette, readable chunky three-head silhouette, angular stepped edges, no antialiasing, no smooth painting, no gradients, no blur, no 3D render.
Scene/backdrop: pure solid black #000000 background throughout, absolutely no floor, ground shadow, scenery, border, labels, watermark, or UI. Return an original PNG.
```

## Idle 提示词

```text
Use case: stylized-concept. Asset type: original uncut 2D pixel-art animation source strip for Duelist-Idle-Expedition.
Input image 1 is the locked CHARACTER IDENTITY REFERENCE, not a sprite sheet to copy. Create new sequential animation poses of exactly this same RiftStalker 裂隙刃魔 (Monsters / Void), phase assassin. Preserve its obsidian and indigo segmented chitin, swept-back angular mantis head crest, narrow violet eyes, slim waist, digitigrade two legs and clawed feet, and precisely TWO integrated violet crystal mantis FOREARM SCYTHE BLADES. No handheld weapons, extra limbs, costume changes, or added enemies. Compact three-head-tall agile silhouette, game design target about 42px tall, while retaining the original generated PNG resolution.
Use a wide panoramic canvas, target aspect 3:1. Exactly ONE horizontal row, ordered from left to right. Every pose occupies its own equal-width spacious area; no drawn cell borders, no text, no frame numbers. Keep the same sprite scale and right-facing three-quarter SIDE view, eye-level side-game camera, no camera rotation and no isometric or top-down view. Grounded feet use one consistent baseline. Full body, blades, and all effects stay completely inside each pose area with generous black margin on BOTH sides.
MANDATORY ISOLATION: adjacent poses must NEVER touch or overlap; this includes bodies, weapons, blades, limbs, and ALL effects or particles. A broad clearly visible band of pure BLACK #000000 background must separate every neighboring pair. Even the maximum slash extension must fit inside its own area. No shared horizontal trails crossing between poses. Black canvas also above and below.
Style: low-resolution dark-fantasy PIXEL ART, intentional chunky square pixel clusters, clear angular stepped edges, limited indigo/violet/lavender palette, tiny near-white blade highlights, crisp hard edges. Pure solid black #000000 opaque background, no scenery, floor line, ground shadow, transparent checkerboard, gradients, antialiasing, blur, soft glow, smooth painting, 3D render, watermark, or labels. Any violet light is rendered as bounded hard-edged pixels. Deliver the entire source strip as one original PNG.

Animation: Idle.
Exactly EIGHT distinct full-body sequential poses forming one seamless IDLE breathing loop. Frame 1: low ready stance, crystal blades folded along the thorax. 2: slight inhale, chest lifts one pixel-unit. 3: shoulders subtly rise, blade edges brighten. 4: maximum inhale, crest steady. 5: chest begins to lower. 6: blades gently settle inward. 7: body returns toward original crouch. 8: matches the beginning for a smooth loop. Feet stay planted and head nearly level. Small controlled motion only, every frame has the complete same character.
```

## Attack1 提示词

```text
Use case: stylized-concept. Asset type: original uncut 2D pixel-art animation source strip for Duelist-Idle-Expedition.
Input image 1 is the locked CHARACTER IDENTITY REFERENCE, not a sprite sheet to copy. Create new sequential animation poses of exactly this same RiftStalker 裂隙刃魔 (Monsters / Void), phase assassin. Preserve its obsidian and indigo segmented chitin, swept-back angular mantis head crest, narrow violet eyes, slim waist, digitigrade two legs and clawed feet, and precisely TWO integrated violet crystal mantis FOREARM SCYTHE BLADES. No handheld weapons, extra limbs, costume changes, or added enemies. Compact three-head-tall agile silhouette, game design target about 42px tall, while retaining the original generated PNG resolution.
Use a wide panoramic canvas, target aspect 3:1. Exactly ONE horizontal row, ordered from left to right. Every pose occupies its own equal-width spacious area; no drawn cell borders, no text, no frame numbers. Keep the same sprite scale and right-facing three-quarter SIDE view, eye-level side-game camera, no camera rotation and no isometric or top-down view. Grounded feet use one consistent baseline. Full body, blades, and all effects stay completely inside each pose area with generous black margin on BOTH sides.
MANDATORY ISOLATION: adjacent poses must NEVER touch or overlap; this includes bodies, weapons, blades, limbs, and ALL effects or particles. A broad clearly visible band of pure BLACK #000000 background must separate every neighboring pair. Even the maximum slash extension must fit inside its own area. No shared horizontal trails crossing between poses. Black canvas also above and below.
Style: low-resolution dark-fantasy PIXEL ART, intentional chunky square pixel clusters, clear angular stepped edges, limited indigo/violet/lavender palette, tiny near-white blade highlights, crisp hard edges. Pure solid black #000000 opaque background, no scenery, floor line, ground shadow, transparent checkerboard, gradients, antialiasing, blur, soft glow, smooth painting, 3D render, watermark, or labels. Any violet light is rendered as bounded hard-edged pixels. Deliver the entire source strip as one original PNG.

Animation: Attack1.
Exactly EIGHT distinct sequential full-body poses showing one fast DOUBLE-BLADE SCISSOR ATTACK, 双刃剪切, from anticipation through recovery. Frame 1: low assassin guard. 2: coil the torso and raise the two forearm scythes just above and below the chest, preparing the scissor. 3: compact forward lunge, both violet blades sweep toward one target point. 4: impact, the two blades CROSS in a clear X just in front of the torso, a short violet space-rift with near-white pixel core INSIDE this pose only. 5: blades pass through the cross, brief follow-through. 6: stop momentum and retract both arms. 7: restore crouch and guard. 8: settled original ready stance. Each pose is a complete independent depiction. Make the strike sharp and readable, no enemy drawn, no long slash ribbon between poses.
```

## Run 提示词

```text
Use case: stylized-concept. Asset type: original uncut 2D pixel-art animation source strip for Duelist-Idle-Expedition.
Input image 1 is the locked CHARACTER IDENTITY REFERENCE, not a sprite sheet to copy. Create new sequential animation poses of exactly this same RiftStalker 裂隙刃魔 (Monsters / Void), phase assassin. Preserve its obsidian and indigo segmented chitin, swept-back angular mantis head crest, narrow violet eyes, slim waist, digitigrade two legs and clawed feet, and precisely TWO integrated violet crystal mantis FOREARM SCYTHE BLADES. No handheld weapons, extra limbs, costume changes, or added enemies. Compact three-head-tall agile silhouette, game design target about 42px tall, while retaining the original generated PNG resolution.
Use a wide panoramic canvas, target aspect 3:1. Exactly ONE horizontal row, ordered from left to right. Every pose occupies its own equal-width spacious area; no drawn cell borders, no text, no frame numbers. Keep the same sprite scale and right-facing three-quarter SIDE view, eye-level side-game camera, no camera rotation and no isometric or top-down view. Grounded feet use one consistent baseline. Full body, blades, and all effects stay completely inside each pose area with generous black margin on BOTH sides.
MANDATORY ISOLATION: adjacent poses must NEVER touch or overlap; this includes bodies, weapons, blades, limbs, and ALL effects or particles. A broad clearly visible band of pure BLACK #000000 background must separate every neighboring pair. Even the maximum slash extension must fit inside its own area. No shared horizontal trails crossing between poses. Black canvas also above and below.
Style: low-resolution dark-fantasy PIXEL ART, intentional chunky square pixel clusters, clear angular stepped edges, limited indigo/violet/lavender palette, tiny near-white blade highlights, crisp hard edges. Pure solid black #000000 opaque background, no scenery, floor line, ground shadow, transparent checkerboard, gradients, antialiasing, blur, soft glow, smooth painting, 3D render, watermark, or labels. Any violet light is rendered as bounded hard-edged pixels. Deliver the entire source strip as one original PNG.

Animation: Run.
Exactly EIGHT distinct sequential full-body poses forming one seamless RUN loop toward the right, running in place within each frame area. Compact forward-leaning phase-assassin sprint, forearm scythes tucked tightly against thorax with tips safely inward. Frame 1: left foot forward contact, right leg back. 2: left-foot down and weight absorption. 3: right knee passes forward under torso. 4: airborne drive, right leg reaches forward. 5: right foot forward contact, left leg back. 6: right-foot down and weight absorption. 7: left knee passes forward. 8: airborne drive back toward frame 1. Clear alternating digitigrade leg positions, consistent character scale and baseline. At most two or three tiny purple square motes tight behind each body, no shared trail.
```

## Roll 提示词

```text
Use case: stylized-concept. Asset type: original uncut 2D pixel-art animation source strip for Duelist-Idle-Expedition.
Input image 1 is the locked CHARACTER IDENTITY REFERENCE, not a sprite sheet to copy. Create new sequential animation poses of exactly this same RiftStalker 裂隙刃魔 (Monsters / Void), phase assassin. Preserve its obsidian and indigo segmented chitin, swept-back angular mantis head crest, narrow violet eyes, slim waist, digitigrade two legs and clawed feet, and precisely TWO integrated violet crystal mantis FOREARM SCYTHE BLADES. No handheld weapons, extra limbs, costume changes, or added enemies. Compact three-head-tall agile silhouette, game design target about 42px tall, while retaining the original generated PNG resolution.
Use a wide panoramic canvas, target aspect 3:1. Exactly ONE horizontal row, ordered from left to right. Every pose occupies its own equal-width spacious area; no drawn cell borders, no text, no frame numbers. Keep the same sprite scale and right-facing three-quarter SIDE view, eye-level side-game camera, no camera rotation and no isometric or top-down view. Grounded feet use one consistent baseline. Full body, blades, and all effects stay completely inside each pose area with generous black margin on BOTH sides.
MANDATORY ISOLATION: adjacent poses must NEVER touch or overlap; this includes bodies, weapons, blades, limbs, and ALL effects or particles. A broad clearly visible band of pure BLACK #000000 background must separate every neighboring pair. Even the maximum slash extension must fit inside its own area. No shared horizontal trails crossing between poses. Black canvas also above and below.
Style: low-resolution dark-fantasy PIXEL ART, intentional chunky square pixel clusters, clear angular stepped edges, limited indigo/violet/lavender palette, tiny near-white blade highlights, crisp hard edges. Pure solid black #000000 opaque background, no scenery, floor line, ground shadow, transparent checkerboard, gradients, antialiasing, blur, soft glow, smooth painting, 3D render, watermark, or labels. Any violet light is rendered as bounded hard-edged pixels. Deliver the entire source strip as one original PNG.

Animation: Roll.
Exactly SIX distinct sequential poses showing one PHASE DODGE ROLL toward the right, 相位翻滚, from takeoff through rematerialization. Frame 1: deep crouch with both violet scythe arms folding tightly over chest. 2: tuck head and knees into a compact forward roll, push off the ground. 3: rotating tightly curled body facing downward, broken violet square pixels around its compact silhouette signify partial phase shift; keep the actual body visible. 4: inverted tucked roll wrapped in a SMALL angular violet phase crescent local to this pose, no large portal. 5: body rematerializes into a low landing, one clawed foot reaches the baseline, blades remain folded. 6: rise into the right-facing ready crouch, two scythe forearms visible again. A forward tumble in the side-view plane, not a camera turn. Every stage is its own separate complete pose, including the rolled body and all local effects.
```

## Hit 提示词

```text
Use case: stylized-concept. Asset type: original uncut 2D pixel-art animation source strip for Duelist-Idle-Expedition.
Input image 1 is the locked CHARACTER IDENTITY REFERENCE, not a sprite sheet to copy. Create new sequential animation poses of exactly this same RiftStalker 裂隙刃魔 (Monsters / Void), phase assassin. Preserve its obsidian and indigo segmented chitin, swept-back angular mantis head crest, narrow violet eyes, slim waist, digitigrade two legs and clawed feet, and precisely TWO integrated violet crystal mantis FOREARM SCYTHE BLADES. No handheld weapons, extra limbs, costume changes, or added enemies. Compact three-head-tall agile silhouette, game design target about 42px tall, while retaining the original generated PNG resolution.
Use a wide panoramic canvas, target aspect 3:1. Exactly ONE horizontal row, ordered from left to right. Every pose occupies its own equal-width spacious area; no drawn cell borders, no text, no frame numbers. Keep the same sprite scale and right-facing three-quarter SIDE view, eye-level side-game camera, no camera rotation and no isometric or top-down view. Grounded feet use one consistent baseline. Full body, blades, and all effects stay completely inside each pose area with generous black margin on BOTH sides.
MANDATORY ISOLATION: adjacent poses must NEVER touch or overlap; this includes bodies, weapons, blades, limbs, and ALL effects or particles. A broad clearly visible band of pure BLACK #000000 background must separate every neighboring pair. Even the maximum slash extension must fit inside its own area. No shared horizontal trails crossing between poses. Black canvas also above and below.
Style: low-resolution dark-fantasy PIXEL ART, intentional chunky square pixel clusters, clear angular stepped edges, limited indigo/violet/lavender palette, tiny near-white blade highlights, crisp hard edges. Pure solid black #000000 opaque background, no scenery, floor line, ground shadow, transparent checkerboard, gradients, antialiasing, blur, soft glow, smooth painting, 3D render, watermark, or labels. Any violet light is rendered as bounded hard-edged pixels. Deliver the entire source strip as one original PNG.

Animation: Hit.
Exactly FOUR distinct sequential full-body poses showing one HIT REACTION. Frame 1: sudden impact, head and chest snap slightly backward, bent knees. 2: maximum compact recoil, chitin silhouette partially phase-flickers through a few tiny violet square gaps and fragments immediately beside the body, both integrated blades still attached. 3: regain footing, lean forward and bring blades back inward. 4: recover original low assassin guard. One complete character in each of four areas, no attacker drawn, no blood, no permanent damage or identity change.
```

## Death 提示词

```text
Use case: stylized-concept. Asset type: original uncut 2D pixel-art animation source strip for Duelist-Idle-Expedition.
Input image 1 is the locked CHARACTER IDENTITY REFERENCE, not a sprite sheet to copy. Create new sequential animation poses of exactly this same RiftStalker 裂隙刃魔 (Monsters / Void), phase assassin. Preserve its obsidian and indigo segmented chitin, swept-back angular mantis head crest, narrow violet eyes, slim waist, digitigrade two legs and clawed feet, and precisely TWO integrated violet crystal mantis FOREARM SCYTHE BLADES. No handheld weapons, extra limbs, costume changes, or added enemies. Compact three-head-tall agile silhouette, game design target about 42px tall, while retaining the original generated PNG resolution.
Use a wide panoramic canvas, target aspect 3:1. Exactly ONE horizontal row, ordered from left to right. Every pose occupies its own equal-width spacious area; no drawn cell borders, no text, no frame numbers. Keep the same sprite scale and right-facing three-quarter SIDE view, eye-level side-game camera, no camera rotation and no isometric or top-down view. Grounded feet use one consistent baseline. Full body, blades, and all effects stay completely inside each pose area with generous black margin on BOTH sides.
MANDATORY ISOLATION: adjacent poses must NEVER touch or overlap; this includes bodies, weapons, blades, limbs, and ALL effects or particles. A broad clearly visible band of pure BLACK #000000 background must separate every neighboring pair. Even the maximum slash extension must fit inside its own area. No shared horizontal trails crossing between poses. Black canvas also above and below.
Style: low-resolution dark-fantasy PIXEL ART, intentional chunky square pixel clusters, clear angular stepped edges, limited indigo/violet/lavender palette, tiny near-white blade highlights, crisp hard edges. Pure solid black #000000 opaque background, no scenery, floor line, ground shadow, transparent checkerboard, gradients, antialiasing, blur, soft glow, smooth painting, 3D render, watermark, or labels. Any violet light is rendered as bounded hard-edged pixels. Deliver the entire source strip as one original PNG.

Animation: Death.
Exactly EIGHT distinct sequential animation stages of DEATH by VOID COLLAPSE. Frame 1: fatal stagger, chest recoils, both scythe arms droop. 2: knees buckle, bright violet cracks emerge within the chitin. 3: kneel, crest lowered, blade light weakens. 4: body folds down and begins breaking into a few angular black-indigo and purple chitin pieces, all kept near the original silhouette. 5: body and attached blades collapse inward into a compact violet-rimmed micro singularity with recognizable head/armor shards. 6: smaller hard-edged violet void ring pulling in the last shards. 7: tiny fading purple fissure and two particles, close to the ground baseline. 8: one tiny dim violet pixel remnant, with empty black space around it, an almost vanished final hold. The eight stages are all clearly separated, including the small late stages, so the timing reads from left to right. No explosion, no large smoke cloud, no connecting effects. All remaining body/shards/effects visible within their own stage.
```
