# 背景环境动画 · 第一批历史记录

以下为五个关键帧来源的历史记录。当前资源位置、98个物件的完整状态与重建步骤以 [../README.md](../README.md) 为准。

2026-10-27。使用内置 image_gen 编辑原图，再由 Godot 离线脚本提取局部细节。
原始图集保持不变；生成模型的完整建筑图不直接作为游戏帧使用，因为位置和形状会漂移。

| 物件 | 动画 | 独立帧尺寸 | 播放速度 |
| --- | --- | --- | --- |
| town/row_house | 窗光变化 | 355 × 418 | 4 fps |
| town/cloth_shop | 门帘变化 | 264 × 343 | 4 fps |
| town/tea_shop | 门帘变化 | 331 × 338 | 4 fps |
| town/plaster_storehouse | 窗光变化 | 309 × 423 | 4 fps |
| town/forge | 炉火变化 | 346 × 270 | 6 fps |

每个物件 4 帧，自动循环。`town_01/000.png` 到 `003.png` 是与原图完全同尺寸的
1743 × 545 透明图集；`town_02/` 的四张图集是 2783 × 390。
`town/<id>/` 是按原有 AtlasTexture 区域裁出的独立帧，透明度逐像素保留。
屋顶、墙体、地基均取自原图，只改窗内、门帘和炉膛区域。

`town/*.tres` 使用 AnimatedTexture，兼容现有 Texture2D 接口。
帧必须使用独立 PNG：AnimatedTexture 渲染代理不能正确保留嵌套 AtlasTexture 的裁剪区域。
原有 `godot/town/*.tres` 仍是静态资源；这五个物件的 `.tscn` 已接入动画。
营地 `camp_dock.tscn` 的铁匠铺也已接入。其他 93 个物件目前仍是静态素材。

## 预览与重建

在 Godot 打开 `scenes/dev/previews/background_animation_preview.tscn`，按 F6。
上排是静态原图，下排是动画。`scenes/dev/previews/background_side_scroller.tscn` 中的茶铺与铁匠铺也会播放。

在项目根目录执行（`godot` 替换为本机 Godot 可执行文件）：

```sh
godot --headless --path . --script tools/backgrounds/generate_background_animations.gd
godot --headless --path . --editor --import
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd
godot --headless --path . --script tests/backgrounds/test_background_animations.gd
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd -- --check
godot --path . scenes/dev/previews/background_animation_preview.tscn -- --smoke-test
```

测试检查五个资源的加载、帧差异、尺寸、原图透明度、预制体和营地加载。
有界面的 smoke test 检查真实渲染输出具有至少三种不同画面，并保存八张截图。
离线生成脚本使用 Image 读取 PNG，不用于导出的游戏运行时。

## 生成提示词

模式：内置 image_gen；两次 edit；透明背景。下列为实际提交的完整提示词。

### town_01-generated.png

输入：`assets/backgrounds/originals/town_01.png`。

```text
Use case: precise-object-edit. Asset type: production pixel art game background animation atlas. Input image is the EDIT TARGET: a 1744 by 544 transparent atlas with four Japanese town buildings. Create an animation strip with EXACTLY FOUR ROWS, each row is a complete copy of this same 1744x544 atlas, total canvas 1744x2176. All four buildings must stay in identical pixel coordinates and identical scale in all four rows; keep roof tiles, wood beams, foundations, silhouette, palette and sharp pixel grid unchanged. Only animate subtle environmental details: the indigo hanging doorway curtains on the second and third building flutter a few pixels, warm amber interior light softly fluctuates behind the lattice window of the first building, and a tiny soft warm light flickers behind the small upper window of the fourth white warehouse. No added objects. Row 1: neutral curtain; row 2: slight breeze right; row 3: neutral; row 4: slight breeze left. This must loop from row4 to row1. Keep all changes locally confined to those curtains and window interiors. No roof movement, building deformation, translations, camera motion, new smoke, ground shadows, labels, text, frame dividers or background. Truly transparent background. The result is an animation spritesheet, not a presentation. Preserve all four original building identities, geometry, original positions and empty margins as closely as possible.
```

提示词中的输入尺寸来自最初目测，实际原图是 1743 × 545，生成图是 1637 × 961。
最终导出使用实际原图尺寸。只提取生成图的蓝色门帘，窗光按生成图的暖色方向处理。

### forge-generated.png

输入：`source/forge-original.png`，按原静态资源的 Rect2(810, 60, 346, 270) 裁出。

```text
Use case: precise-object-edit. Asset type: looping pixel art forge animation spritesheet. Edit target: reference Japanese forge building. Produce a strict 2 columns x 2 rows evenly divided sprite atlas, containing four animation frames of THIS SAME forge. In each equal cell the forge is at exactly identical position, size and baseline. Preserve architecture, roof, chimney, beams, anvil, foundation and crisp pixel palette. Change ONLY the warm orange yellow flame inside the dark furnace opening, from small flame to tall split tongues to medium flame to shorter curled flame. This is a calm working forge with low fire, not an explosion. Small flame variations should be clearly legible. No external fire or smoke. Same building and same crop in all four frames. Tight bounding box of each forge fills its cell, as the reference. Transparent empty background, no captions or dividers, no new objects, no blur, no gradients. Exactly four evenly spaced cells. We will extract furnace interiors into the original fixed building so only fire should vary.
```

生成图 1420 × 1108，只提取四帧炉膛局部，以最近邻缩放后合入原图。
