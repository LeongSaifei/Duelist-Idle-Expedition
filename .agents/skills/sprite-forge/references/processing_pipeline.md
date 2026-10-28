# 二倍精度、统一调色与正式发布

执行前读取项目 `tools/sprite_cleanup/README.md` 和实际参数文件；以下步骤使用仓库现有工具，不另写近似滤镜。操作均为本地处理，不消耗生图额度。

造型先遵守 [简约像素规格](simple_pixel_style.md)。这条链只统一资源精度与最终色调，不能把高细节立绘变成用户选定的简约像素造型。2×输出不能被解释为增加细节预算；固定Bloom/Gloom也不能成为在母图中画大面积光雾的理由。本规范保留当前运行精度和滤镜参数，不因修改提示词就批量处理已有素材。

## 1. 输入与范围

- 新角色先按 [export_workflow.md](export_workflow.md) 导出到 `.tools/sprite_cleanup/work/source/`。
- `build_hd.py` 自动合并暂存和历史制作报告，暂存覆盖同 ID；自动将新增角色 / 效果加入完整图录。
- 早期 AtlasTexture 多帧图集保持其已有精度和效果。不能为了统一流程而拆条带、重新调色或覆盖原图集。
- 保留高分辨率母图。只有低清成品而没有母图时，不能声称完成 C 方案高清重导出。

## 2. C 方案

```sh
./tools/sprite_cleanup/cleanup_sprites.sh --hd --rebuild
```

从母图依据原标尺与源锚点重新采样，使用 BOX 面积平均而非大比例最近邻压缩。整套角色或一个独立特效共用 24 色子集（公共 80 色材质色板）及有界内部碎色合并。不得逐帧独立选色、自动 fit、拉伸、裁切溢出或以 Alpha 底部重新对齐。

资源画布、净高、根枢轴、显式偏移均为逻辑值的 2 倍：48px 身体 → 96px，162×162 → 324×324，(81,101) → (162,202)。帧数、FPS、loop 和 duration 不变。

输出暂存在 `.tools/sprite_cleanup/work/versions/samurai_hd_v2/`；不是正式交付目录。

## 3. 固定调色与锐化

```sh
./tools/sprite_cleanup/cleanup_sprites.sh --tone --rebuild
```

从未调色的 HD 输入，按 `tools/sprite_cleanup/tone_profile.json` 顺序烘焙原生 Core Image：

| 顺序 | 效果 | 当前参数 |
| --- | --- | --- |
| 1 | Sepia / CISepiaTone | 27% |
| 2 | Gloom / CIGloom | 半径 10px，55% |
| 3 | Hue / CIHueAdjust | 30° |
| 4 | Bloom / CIBloom | 半径 15px，80% |
| 5 | Sharpen / CIUnsharpMask | 半径 2.5px，30% |

半径单位为逻辑像素；2× 输入实际使用 20 / 30 / 5 个资源像素。不要重复叠加已有调色，不使用 HSV 旋转或普通模糊冒充 Core Image，不在最终滤镜后再次减色。最终恢复源 Alpha 和全透明区域 RGB，保持透明轮廓。

该命令会调用 `publish_current.py` 自动发布正式文件。需要 macOS / Xcode；缺少原生滤镜环境时，保留母图和 HD 成果并准确报告尚未完成调色，不生成近似成品冒充完整流程。

## 4. 正式目录与混合精度

- PNG：`assets/sprites/{Category}/{Subclass}/{Unit}/{Action}/000.png`。
- SpriteFrames / 角色场景：`assets/animations/characters/{Category}/{Subclass}/{Unit}/`。
- 旧图集 pixel_density=1，新独立帧 pixel_density=2；图录和 SpriteFrames 均携带精度信息。
- 新独立场景 `scale=(0.5,0.5)`、`offset=-2×逻辑 pivot`，不改变世界体型；PixelActor 用逻辑像素比较卡片比例。
- `catalog.json` 保留原成员绑定范围；完整 `gallery_catalog.json` 收录新增角色及附属效果。浏览新角色不等于赋予其战斗数据。
- `asset_manifest.json` 记录实际文件哈希、角色精度、动画契约与来源。
- 发布前保留既有正式文件的可恢复版本；当前发布来源留在工作版本目录，历史只读文件留在 `archive/`。不要只生成中间目录后让用户自行改引用。

## 5. 图鉴、清单与检查

新增角色时补齐 `scripts/views/character_library.gd` 的中文名、必要动作译名，以及 `data/character_almanac.json` 的完整 ID 条目：summary、role、skill_name、skill、advice、story；需要时用 action 指定已有代表动作。文案保持角色设定，不捏造已实装伤害、生命、概率或价格。独立特效不建角色卡。

```sh
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tools/sprite_cleanup/generate_gallery_catalog.gd
Godot --headless --path . --script tests/test_runner.gd
Godot --headless --path . --script tests/sprites/test_gallery.gd
# 下面的 python3 应使用具备依赖的解释器
python3 tools/sprite_cleanup/verify_current.py --archive
python3 tools/sprite_cleanup/verify_hd.py
python3 tools/sprite_cleanup/verify_tone.py
python3 .agents/skills/sprite-forge/scripts/register_sprite.py \
  --faction Humans --subclass Assassin --name-en Duelist --name-cn 决斗家 \
  --folder assets/sprites/Humans/Assassin/Duelist
```

`Godot` 表示实际检测到的 Godot 4 可执行文件，不假设此命令已在 PATH。验证针对文件、几何、精度、时间与引用，不触发生图审美 / 重叠检查循环。需要批量时按角色逐个完成母图与暂存，再统一执行本地后处理；生图工具限额中断时登记实际待补项。
