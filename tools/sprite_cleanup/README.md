# 游戏素材处理与发布

游戏只使用两个正式目录：

- `assets/sprites/`：全部当前 PNG。
- `assets/animations/characters/`：全部当前 SpriteFrames、独立角色场景、图录和校验清单。

当前角色、附属效果及动画数量以 `assets/animations/characters/gallery_catalog.json` 为准，PNG 与资源契约以同目录 `asset_manifest.json` 为准。早期 38 套多帧图集保持已有样式；后期独立帧资源使用 C 方案二倍精度、统一调色及锐化。逻辑体型、锚点与动画时间信息保持不变。

## 按角色新增素材

新角色可先准备含手工源锚点的 `animation.json`，再调用单角色发布器：

```sh
python3 tools/sprite_cleanup/publish_single_unit.py \
  --unit Humans/Samurai/NewUnit \
  --manifest docs/ANIMATION/sprite/concepts/NewUnit/animation.json
```

角色 manifest 可通过 `effects` 数组声明所属效果，例如 `{"id":"Humans/Samurai/NewUnit/Impact","manifest":"effects/Impact.json"}`。发布器对角色和这些效果调用现有锚定导出、C 方案与原生调色函数，合并图录和哈希清单，不重建其他角色。中间结果放在 `.tools/sprite_cleanup/work/versions/<stamp>/<Unit>_{hd,tone}/`，正式文件仍发布到上面的规范目录。

该入口只接受尚无同 ID 暂存和正式贴图的新资源；已有资源需先保存可恢复历史，再按既有更新流程处理。它不生图、不猜锚点、不做条带切割或审美重试。发布后仍须补齐图鉴、登记素材表，并执行导入和下方的验证命令。

## 历史与制作目录

旧的 `assets/sprites`、制作版动画和 `assets/pixel_style` 已原样归档到 `archive/character_assets_20261026/`。此目录不导入、不打包。高分辨率母图仍在制作文档的 concepts 目录中。

`asset_paths.py` 区分只读归档、工作目录和正式目录。后续生成的中间版本写入被 Git 忽略的 `.tools/sprite_cleanup/work/versions/`，不覆盖历史文件。`publish_current.py` 将最新版本发布到正式目录，保留早期多帧图集的现有效果。

## 重新生成现有独立帧

```sh
./tools/sprite_cleanup/cleanup_sprites.sh --hd --rebuild
./tools/sprite_cleanup/cleanup_sprites.sh --tone --rebuild
```

`--hd` 读取原始母图和旧导出报告，以 BOX 面积平均缩小到原来的二倍目标精度，再使用整套动画共用的 24 色子集及有限碎色清理。所有帧画布、根枢轴和偏移同步放大二倍。若母图丢失则报错，不放大低清图片冒充母图。新角色或重做角色可先用锚定导出器写入 `.tools/sprite_cleanup/work/source/{sprites,animations/characters}/`；HD 导出自动合并暂存与历史制作输入，同 ID 暂存优先，并将新增角色及附属效果加入图录。

`--tone` 从未调色的 HD 输入重建以下原生 Core Image 滤镜，完成后自动发布到正式目录：

| 顺序 | 滤镜 | 参数 |
| --- | --- | --- |
| 1 | CISepiaTone | intensity 27% |
| 2 | CIGloom | radius 10px，intensity 55% |
| 3 | CIHueAdjust | angle 30° |
| 4 | CIBloom | radius 15px，intensity 80% |
| 5 | CIUnsharpMask / Sharpen | radius 2.5px，intensity 30% |

参数见 `tone_profile.json`；半径按逻辑像素计，二倍精度输入使用 20 / 30 / 5 个资源像素。输入输出为 sRGB，工作空间为线性 sRGB。最终恢复源 alpha 和透明区域 RGB，不改变轮廓或画布，不在滤镜后再次减色。

每次重建均读取未调色输入，不重复叠加旧效果。旧图集不经过这条链。

精确重建滤镜需要 macOS 与 Xcode 命令行工具。Python 仅依赖 Pillow、numpy。`cleanup_sprites.sh` 自动选择可用解释器；Swift 可执行程序在 `.tools/` 缓存。运行游戏只需要普通 PNG，不依赖 macOS 或 Python。

## 发布与验证

```sh
# 从最新工作版 / 归档最终版发布；不需要原始大图
python3 tools/sprite_cleanup/publish_current.py
# 验证正式贴图、路径与归档原文件
python3 tools/sprite_cleanup/verify_current.py --archive
# 验证制作阶段
python3 tools/sprite_cleanup/verify_hd.py
python3 tools/sprite_cleanup/verify_tone.py
python3 -m unittest discover -s tools/sprite_cleanup -p 'test_*.py'
# 导入、更新图录并验证游戏
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tools/sprite_cleanup/generate_gallery_catalog.gd
Godot --headless --path . --script tests/test_runner.gd
Godot --headless --path . --script tests/sprites/test_gallery.gd
```

运行上述 Python 命令时使用已安装依赖的解释器。缺少依赖可建立 `.tools/sprite-cleanup` 虚拟环境并安装 `requirements.txt`。

发布器在写入前校验全部图片和动画结构，统一复制到正式目录。`asset_manifest.json` 记录图片哈希、来源、精度、所有动作帧尺寸 / 时长 / FPS / 循环及独立场景的 scale / offset。首次整理还与迁移前的 Godot 原生快照逐项比较，确保目录变化不改变角色表现。

在 Godot 编辑器中可直接浏览 `assets/sprites` 或拖入 `assets/animations/characters/.../animated_sprite.tscn`。正式高精度场景自带 scale=0.5；图鉴通过 pixel_density 统一像素尺度。

## 第一版清理工具

`cleanup.py --all` 仍能从归档制作源生成基础像素清理结果到 `.local/outputs/sprite_cleanup/v1/`；`promote.py` 只更新工作目录中的 V1，不覆盖归档或当前游戏素材。`tools/sprite_cleanup/generate_sprite_animations.py` 仅处理原制作源的横向图集，结果写入 `.tools/sprite_cleanup/legacy_generated/`。不要用其输出覆盖高精度正式资源。

参考滤镜：[Apple Core Image Filter Reference](https://developer.apple.com/library/archive/documentation/GraphicsImaging/Reference/CoreImageFilterReference/index.html)。


## 技能流程的独立验证

```sh
python3 tools/sprite_cleanup/forward_smoke.py
```

在临时项目中构造一套旧图集、一个新角色和一个所属特效，调用真实锚定导出、HD、五项原生滤镜和发布器，再由 Godot 检查精度、动作与根位置；不生图、不登记正式表格、不写当前游戏素材。可用 `SPRITE_FORGE_GODOT` 指定 Godot 可执行文件。
