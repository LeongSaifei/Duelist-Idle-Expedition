# 背景动画资源

2026-10-27。全部 **98 个背景物件** 已有循环动画。所有 PNG、图集、源图和 GIF 均位于
`assets/backgrounds/animated/`；Godot 动画定义单独位于 `assets/animations/backgrounds/`。

| 分类 | 数量 | 主要变化 |
| --- | ---: | --- |
| far | 16 | 薄雾流动、瀑布水流 |
| mid | 42 | 枝叶摆动、水车辐条转动、门帘与悬挂物变化、灯光、局部光影 |
| near | 19 | 竹木枝叶、旗面、布帘、纸垂、局部光影 |
| town | 15 | 居民进出、递茶、打铁、搬货、提桶、参拜、巡视、瞭望、灯火与飞虫 |
| deco | 6 | 草叶与花丛摆动、苔石与碎石表面的局部光影 |

环境素材每个有 8 张 PNG；town 的全部15个物件升级为每个48帧、8 fps、6秒的生活循环。
全部使用原裁剪尺寸和底部中心锚点，不改变场景布局。
town 循环保留原有窗光、炉火和环境细节，合入六类 AI 生成居民的动作，并错开起始相位。
原先五个物件的四个环境关键帧增加四个局部颜色过渡帧，作为人物活动下方的建筑底图。
固定建筑、山石、木桶和桥梁本体保持固定，使用局部环境光影变化，不做整体晃动。
树草底部保持固定。旗面、门帘、悬挂物和水车仅在指定区域变化。
石灯和町灯的透明灯孔内补有暖光，外轮廓保持原样。

## 文件结构

```text
assets/backgrounds/animated/
  far/<id>/000.png ... 007.png
  mid/<id>/000.png ... 007.png
  near/<id>/000.png ... 007.png
  town/<id>/000.png ... 047.png
  deco/<id>/000.png ... 007.png
  atlases/<环境原图名>/000.png ... 007.png
  atlases/town_01...03/000.png ... 047.png
  manifest.json                # 全部98个物件、尺寸、区域、帧率和动画类型
  profiles.json                # 逐物件的区域和效果配置
  source/                      # AI生成源图、提示词、第一批生成记录
  previews/                    # 动图预览

assets/animations/backgrounds/
  <分类>/<id>.tres              # AnimatedTexture，引用 backgrounds 下的帧图
  <分类>/<id>.tscn              # 可直接拖入场景的 Sprite2D
```

`atlases/` 中 18 组 PNG 的每一帧都与对应原图集严格同尺寸（包括透明留白）。
独立物件帧则与原有 `assets/backgrounds/godot/<id>.tres` 的裁剪尺寸一致。
AnimatedTexture 使用独立帧 PNG，避免嵌套 AtlasTexture 的渲染代理裁剪兼容问题。
原始 `assets/backgrounds/*.png` 和静态 AtlasTexture 均保留。

已有 `assets/backgrounds/godot/<id>.tscn` 全部引用 `assets/animations/backgrounds/` 中的动画；营地、横版场景、
背景素材图鉴和角色背景中的对应引用也已更新。游戏运行时只加载 PNG 与 Godot 资源，
无需运行离线生成脚本。

## 生成方式与提示词

使用**内置 image_gen**，没有使用 CLI/API 回退。

- 第一批门帘与炉火：实际生成提示词及原始输出说明在 [source/first-batch-notes.md](source/first-batch-notes.md)。
- 水流、薄雾、斑驳光影：完整实际提示词在 [source/environment-prompts.json](source/environment-prompts.json)。
- 六类居民的完整实际提示词在 [source/town-life/prompts.json](source/town-life/prompts.json)，对应的八姿势源图也保存在同目录。
- 循环效果图是 4 列 × 2 行的八帧纹理。提取时去除透明边缘的孤立彩色噪点，再以最近邻缩放合入指定区域。
- 枝叶与布料摆动使用原图的局部像素重采样，保留原有造型与像素风格；水流、雾和光影使用生成纹理。
- 不逐帧重绘整座建筑，以控制生成模型的位置与形状漂移。每个物件采用哪一种效果，在 manifest 中逐项记录。
- 居民源图按连通区域去除孤立噪点、对齐脚底，再用最近邻重采样到三像素网格。每个建筑分别配置行走路线、门、遮挡、柜台与活动区域。
- 居民进出包含隐入门口、等待、返回、关门等阶段；递茶和参拜有停顿。原画布外不新增地面或场景空间。

## 查看

在 Godot 打开 `scenes/background_animation_preview.tscn`，按 F6。
默认显示十二个代表素材，每格左侧原图、右侧动画。顶部可切换全部98个物件或按分类筛选，并可翻页。

添加 `-- --town-life` 启动参数可在一页显示全部15个 town 物件的原图/生活动画对比。
生活动图在 [previews/town-life.gif](previews/town-life.gif)，逐建筑动作说明见 [TOWN_LIFE.md](TOWN_LIFE.md)。

## 重建与验证

在项目根目录执行，`godot` 替换为本机 Godot 4 可执行文件：

```sh
godot --headless --path . --script tools/generate_background_animations.gd
godot --headless --path . --editor --import
godot --headless --path . --script tools/generate_background_assets.gd
godot --headless --path . --script tests/backgrounds/test_background_animations.gd
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --headless --path . --script tools/generate_background_assets.gd -- --check
godot --path . scenes/background_animation_preview.tscn -- --smoke-test
godot --path . scenes/background_animation_preview.tscn -- --town-life --smoke-test
```

仅重建 town 时可使用 `--script tools/generate_background_animations.gd -- --town-only`。

检查覆盖98个物件、1384张独立帧、264张完整图集的尺寸、资源帧率、帧差异、结构透明度、
树草根部锚点、两套预制体和相关场景加载。GPU smoke test 记录精选动画八张截图，
再逐页检查全部98个物件的画面变化并保存九页截图。
town 额外检查48帧周期和可见的实质活动变化，允许人物与灯虫在指定局部活动区改变透明度，
其余建筑外轮廓保持原样。town 的 GPU 检查会保存48张全物件对比截图。

离线脚本通过 Image 读取源 PNG，产生的“不能在导出时读取 PNG”提示不适用于这些作者工具；
游戏场景实际引用的是导入后的 Texture2D 资源。
