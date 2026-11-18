# 背景动画制作与重建

正交战斗棋盘使用独立的 [战损石庭场景包工作流](../metadata/shrine_board/README.md)，入口为 `tools/backgrounds/build_shrine_board.py`；下文的旧横版背景生成器不处理棋盘素材。

当前目录只保存离线制作输入、中间图集和制作说明。
完整目录导航见 [../README.md](../README.md)。游戏帧图在 `../frames/`，
完整图集在 `../atlases/`，Godot定义在 `assets/animations/backgrounds/`。

## 制作输入

- `source/`：水流、雾、光影、门帘、炉火的生成源图，以及居民八姿势源图。
- `source/environment-prompts.json`：环境纹理实际生成提示词。
- `source/town-life/prompts.json`：六类居民实际生成提示词。
- `source/first-batch-notes.md`：第一批素材的历史生成记录。
- `seeds/`：第一批门帘和炉火的四帧完整图集，用于构造建筑底图。
- [TOWN_LIFE.md](TOWN_LIFE.md)：15个town物件的逐项动作说明。

素材使用内置 image_gen 生成，再由Godot离线脚本提取、最近邻缩放和局部合成。
枝叶与布料使用原图像素的局部重采样；人物通过脚底对齐、三像素网格和建筑遮挡合入。
固定建筑、山体和地基不做整体位移，帧图保留原裁剪尺寸。
AnimatedTexture使用独立PNG帧，避免嵌套AtlasTexture的裁剪兼容问题。

## 生成顺序

在项目根目录执行，`godot`替换为本机Godot 4可执行文件：

```sh
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd
godot --headless --path . --script tools/backgrounds/generate_background_animations.gd
godot --headless --path . --editor --import
```

`generate_background_assets.gd`负责静态裁剪、唯一场景和素材目录；
`generate_background_animations.gd`负责帧图、完整图集、动画纹理和动画清单。
两者不重复生成场景文件。所有路径统一使用 `scripts/backgrounds/background_paths.gd`。

仅重建town可给第二条命令追加 `-- --town-only`。
已有完整图集时，可追加 `-- --asset=town/palisade_gate` 只重建寨门及它在完整图集中的区域，其他物件沿用现有帧。
寨门使用 `door_style: gate`：双扇门向两侧打开，户外门洞透明，48帧、8fps及原尺寸和锚点保持不变。
离线生成脚本通过Image读取源PNG；运行游戏时仅加载导入后的Texture2D。

## 验证与预览

```sh
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd -- --check
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --headless --path . --script tests/backgrounds/test_background_animations.gd
godot --path . scenes/dev/previews/background_animation_preview.tscn -- --smoke-test
godot --path . scenes/dev/previews/background_animation_preview.tscn -- --town-life --smoke-test
```

检查覆盖98个物件、1384张独立帧和264张完整图集的尺寸、帧率、帧差异、透明度、
树草根部、唯一场景与营地/横版场景加载。town额外验证48帧周期和明显的活动变化。
GPU预览逐页检查所有物件，并可为15个town物件保存48张完整周期截图。
