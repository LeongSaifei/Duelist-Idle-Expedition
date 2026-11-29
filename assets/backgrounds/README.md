# 背景素材目录

图片统一放在本目录，Godot 定义统一放在 `assets/backgrounds/animations/`。
新增 [四季远景与环境组件](metadata/map_themes/README.md)，由关卡美术工作区组合美术方案、背景、昼夜和外围景组；地图源文件继续决定尺寸与规则。使用流程见 [关卡主题](../../docs/battle/MAP_THEMES.md)。
原图、制作源素材和生成结果分开保存。当前现役营地前景装饰使用 `frames/deco/`；战斗棋盘素材使用 `atlases/shrine_board/`、`frames/map_themes/fieldwork/` 与 `frames/map_themes/marsh_ferry/`；远征行军图使用 `frames/expedition/` 与 `frames/expedition_landmarks/`。

旧版逐级营地建筑图片已归档，可查阅 旧版图片及制作源图。正式本阵建筑由 [CampBuildingsProcedural](../../scripts/views/camp/camp_buildings_procedural.gd) 按等级生成。

[可变尺寸地图美术编辑器](../../scenes/dev/battle/map_art_editor.tscn) 已复用该素材并接入正式战斗渲染，操作见 [说明](../../docs/battle/MAP_ART_EDITOR.md)。

| 目录 | 内容 | 使用方式 |
| --- | --- | --- |
| 原始透明图集 | 历史切片母版，另有旧 JPEG 参考图归档 | 离线制作输入 |
| `frames/<分类>/<物件>/` | 每个物件的循环 PNG 帧 | 游戏实际加载的图片 |
| `atlases/<图集名>/` | 与对应原图严格同尺寸的完整动画图集 | 完整图集导出 |
| [制作源图](../../archive/sources/backgrounds/authoring/source/) | 生成源图、姿势参考和提示词 | 离线制作输入 |
| 中间图集 | 第一批门帘和炉火的四帧中间图集 | 生成记录 |
| 历史预览 | GIF 对照 | 查看制作记录 |
| `metadata/` | 切片布局、素材目录、动画清单和动作配置 | 脚本读取 |

Godot 背景动画定义放在 `assets/backgrounds/animations/`：

```text
assets/backgrounds/animations/
  textures/<分类>/<物件>.tres   # AnimatedTexture，引用 backgrounds/frames 中的图片
  scenes/<分类>/<物件>.tscn     # 可直接拖入场景的 Sprite2D，底部中心锚点
```

例如草丛动画图片为 `frames/deco/grass/`，
草丛动画定义：`assets/backgrounds/animations/textures/deco/grass.tres`；
草丛场景：`assets/backgrounds/animations/scenes/deco/grass.tscn`。

现行物件与播放规格以 `metadata/catalog.json` 和 `metadata/manifest.json` 为准。原图和早期切片、静态定义及预览保存在对应归档目录。

## 查看与编辑

- 城镇生活动图
- 逐建筑动作说明
- 制作、重建与验证说明
- `metadata/layout.json`：原始图集的人工切片区域。
- `metadata/catalog.json`：原图、静态裁剪、动画纹理和唯一场景路径。
- `metadata/manifest.json`：每个物件的尺寸、帧数、帧率和完整图集位置。
- `metadata/profiles.json`：环境效果、居民活动区域、路线与遮挡配置。

Godot中运行 `scenes/dev/previews/background_animation_preview.tscn` 可查看全部素材，
添加 `-- --town-life` 启动参数可在一页查看15个town物件。
所有脚本的目录定义集中在 `scripts/backgrounds/background_paths.gd`。
