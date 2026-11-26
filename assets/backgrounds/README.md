# 背景素材目录

图片统一放在本目录，Godot 定义统一放在 `assets/animations/backgrounds/`。
新增 [四季远景与环境组件](metadata/map_themes/README.md)，由关卡美术工作区组合美术方案、背景、昼夜和外围景组；地图源文件继续决定尺寸与规则。使用流程见 [关卡主题](../../docs/battle/MAP_THEMES.md)。
原图、制作源素材和生成结果分开保存。原有横版环境分类使用 far、mid、near、town、deco；正交棋盘素材使用独立的 shrine_board 主题。

新增 [原创营地建筑 Lv.1–39](metadata/camp_levels/README.md)：每级独立透明图片、共用落地基线，包含生成提示词、运行图片、哈希清单与全等级预览；本阵页按实际等级切换，并用 Shader 和独立时钟播放环境动态。

新增的 [战斗棋盘素材包](metadata/shrine_board/README.md) 包含多种 64×64 地块、地表过渡、跨格河岸、立体石桥与木桥、连续外围环境及水流动画，附有可直接打开的 [Godot 固定画幅参考场景](../../scenes/dev/previews/shrine_board.tscn)。

[可变尺寸地图美术编辑器](../../scenes/dev/battle/map_art_editor.tscn) 已复用该素材并接入正式战斗渲染，操作见 [说明](../../docs/battle/MAP_ART_EDITOR.md)。固定画幅围框仍作为独立美术参考，不参与任意尺寸地图的外围生成。

| 目录 | 内容 | 使用方式 |
| --- | --- | --- |
| `originals/` | 18张原始透明 PNG 图集，如 `deco_01.png`（早期 JPEG 参考图已归档至 `archive/backgrounds/legacy_sources_20261127/`） | 保留原图，不覆盖 |
| `frames/<分类>/<物件>/` | 每个物件的循环 PNG 帧 | 游戏实际加载的图片 |
| `atlases/<图集名>/` | 与对应原图严格同尺寸的完整动画图集 | 完整图集导出 |
| `authoring/source/` | AI生成源图、居民姿势源图和实际提示词 | 离线制作输入 |
| `authoring/seeds/` | 第一批门帘和炉火的四帧中间图集 | 生成脚本的中间结果 |
| `previews/` | GIF对比预览 | 查看效果 |
| `metadata/` | 切片布局、素材目录、动画清单和动作配置 | 脚本读取 |

Godot 定义按用途分开，每个物件只保留一份场景：

```text
assets/animations/backgrounds/
  static/<分类>/<物件>.tres     # 原图的静态 AtlasTexture，用于静态对比
  textures/<分类>/<物件>.tres   # AnimatedTexture，引用 backgrounds/frames 中的图片
  scenes/<分类>/<物件>.tscn     # 可直接拖入场景的 Sprite2D，底部中心锚点
```

例如原图：`originals/deco_01.png`；草丛动画图片：`frames/deco/grass/`；
草丛动画定义：`assets/animations/backgrounds/textures/deco/grass.tres`；
草丛场景：`assets/animations/backgrounds/scenes/deco/grass.tscn`。

共98个物件：83个环境物件每个8帧，15个town物件每个48帧、6秒生活循环。
图片尺寸和场景锚点沿用原版。原图与动画原始来源的记录保存在制作目录。

## 查看与编辑

- [城镇生活动图](previews/town-life.gif)
- [逐建筑动作说明](authoring/TOWN_LIFE.md)
- [制作、重建与验证说明](authoring/README.md)
- `metadata/layout.json`：原始图集的人工切片区域。
- `metadata/catalog.json`：原图、静态裁剪、动画纹理和唯一场景路径。
- `metadata/manifest.json`：每个物件的尺寸、帧数、帧率和完整图集位置。
- `metadata/profiles.json`：环境效果、居民活动区域、路线与遮挡配置。

Godot中运行 `scenes/dev/previews/background_animation_preview.tscn` 可查看全部素材，
添加 `-- --town-life` 启动参数可在一页查看15个town物件。
所有脚本的目录定义集中在 `scripts/backgrounds/background_paths.gd`。
