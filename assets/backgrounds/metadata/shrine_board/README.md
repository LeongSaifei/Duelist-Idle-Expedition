# 战斗棋盘 · 浮世绘卷和纸场景包

当前程序地图默认采用暖和纸、富士淡墨远景、桧木/枯山水/焦木区域铺地、青磁灵泉、注连绳与纸垂。岛底现为青墨整体斧劈石体与祥云托底，已撤掉浮石和尖牙；砂地带景石和汀步。最新增加北侧石塔、左阵幕枪架与右石垣瞭望橹，以及真实飘叶粒子和灯光节点。运行 `scenes/dev/battle/map_art_editor.tscn` 按 F6 即可查看。精确色表位于 `manifest.json` 的 `palette`；材质和背景重建入口为统一 `build_shrine_board.py`，新增导出器 `washi_material_builder.py`。

新增母版 `washi_floor.png`、`fuji_wash.png` 与各自提示词保存在 authoring/source/shrine_board。具体操作见 [当前默认美术](../../../../docs/battle/MAP_ART_EDITOR.md#当前默认浮世绘卷与和纸墨彩)。下文保留固定画幅与此前素材版本的说明，不代表当前程序地图仍使用黑色背景。


新增可变尺寸版本已接入地图编辑器与正式战斗，操作见 [地图美术编辑说明](../../../../docs/battle/MAP_ART_EDITOR.md)。打开 `scenes/dev/battle/map_art_editor.tscn` 后按 F6；下文的固定画幅场景继续保留为美术参考。

第三版已组合成完整场景：灰石、板岩、砂石、破损铺地和苔藓形成区域变化；河面由跨格河岸衔接；石桥和木桥有桥台、侧壁与阴影；外围包含神社门、树林、断墙、战旗、悬崖、雾和河流出口。

`assembled_0.png` / `assembled.gif` 由实际素材生成，固定画幅组合场景已进行原生渲染检查。正式远征使用上方说明中的动态版本，不拉伸这张固定围框；寻路、碰撞仍由战斗核心决定。

[验收记录](VALIDATION.md)

## 文件位置

以下路径相对仓库根目录。

| 用途 | 位置 |
| --- | --- |
| 全景、河岸桥梁近景、地面近景 | `assets/backgrounds/previews/shrine_board/` |
| 独立图片 | `assets/backgrounds/frames/shrine_board/` |
| 图集 | `assets/backgrounds/atlases/shrine_board/` |
| 原始母版与实际提示词 | `assets/backgrounds/authoring/source/shrine_board/` |
| 清单、锚点、图集区域与组合布局 | `assets/backgrounds/metadata/shrine_board/` |
| Godot 组合场景 | `scenes/dev/previews/shrine_board.tscn` |
| 水面、环境效果 SpriteFrames | `assets/animations/backgrounds/textures/shrine_board/` |
| 图片导出入口 | `tools/backgrounds/build_shrine_board.py` |
| 场景层组合器 | `tools/backgrounds/shrine_scene_builder.py` |
| 原生预览和加载检查 | `tools/backgrounds/preview_shrine_board.gd` |

## 清单

共 **434 张独立 PNG、21 张图集、3 份 SpriteFrames、1 份固定画幅组合场景**，另有独立地图美术编辑入口。

| 分类 | 数量 | 规格与说明 |
| --- | ---: | --- |
| 基础灰石 / 泥地 / 苔藓地 | 16 / 4 / 4 | 64×64 |
| 板岩 / 砂石 / 破损地 / 苔藓侵蚀石 | 各 4 | 64×64，成片使用，避免随机棋盘色块 |
| 泥地 / 苔藓过渡层 | 各 47 | 64×64，场景合成时加入柔边和透明度控制 |
| 小地图河流图块 | 47×4 帧 | 64×64，4fps；独立图块库，当前整场景未使用这套内嵌河岸图块 |
| 跨格河岸 | 12 | 4 个直岸、4 个凸角、4 个凹角，透明并跨越逻辑格边界 |
| 石桥 / 木桥 | 各 2 个方向 | 横桥 192×128、竖桥 128×192，桥台和阴影包含在图内 |
| 棋盘边缘 | 16 | 64×64 的暴露边组合；整场景已由外围环境覆盖，供自组地图使用 |
| 地面贴花 | 8 | 64×64，透明 |
| 装饰物 | 12 | 128×128，脚底锚点 (64,120) |
| 灯光 / 薄雾效果 | 各 4 帧 | 128×128 / 256×128；4fps / 2fps |
| 外围环境 | 1 整体 + 4 象限 | 整体 1408×1152，象限 704×576；两种方式任选其一 |
| 河流出口瀑布 | 1 | 192×288，透明；当前是静态插画 |
| 自适应外围物件 | 8 | 128×192 透明画布，松树、枫树、断墙、门、苔石、灌木、旗栏、石阶 |
| 场景层图片 | 9 | 各 1408×1152；5 张静态层、4 张水面帧 |

图集不带 gutter。保持 nearest、关闭 mipmap，使用整数倍显示。线性缩放需另做挤边图集。

## 空岛模块

`frames/shrine_board/island/` 新增 14 张 PNG：6 种 64×168 前侧直边、2 种侧边、4 个转角，以及 2 种 64×16 后缘薄边。图集为 `atlases/shrine_board/floating_island.png`。直边变体左右 RGBA 接缝列完全相同；顶部 attachment_y=0，对齐岛面边界，岩体向下延伸。每段上边对应一个逻辑格，不按整张地图缩放。

可变尺寸编辑器默认生成自然岛面与闭合岩壁环；坡度、端点与贴图 UV 由 `scripts/battle_art/board_art_island.gd` 和共享绘制器控制，不应把岩壁当成普通铺地旋转。可切换旧石庭地面。透明母版 `floating_cliff.png` 使用内置 imagegen 生成，原始 alpha 保留；统一生成器调用 `tools/backgrounds/floating_island_builder.py` 导出、规范接缝并打包。

## 两种使用方式

**直接查看完整场景**：打开 `scenes/dev/previews/shrine_board.tscn`，或运行下方原生预览命令。组合场景使用已经从独立素材生成的分层图片；水面在单独的 AnimatedSprite2D 中播放，保持全局同步。改布局后执行图片导出入口，即可统一重建图层、清单与场景。

**自行组合地图**：从 `ground/` 选择地面，从 `transitions/` 加地表过渡；铺设连续水面，在水陆边界叠加 `banks/`，最后放桥、装饰与外围。`manifest.json` 是每张图的路径、图集区域 `[x,y,w,h]`、尺寸和锚点的权威索引。

8 邻域位标志 N=1、E=2、S=4、W=8、NE=16、SE=32、SW=64、NW=128，表示邻格属于同地形。对角位仅在相邻两个正交位都存在时保留，256 种输入归一化为 47 种形状。它不是 Godot 内置 terrain peering 的位编号。

`river_animated.png` 每行一种形状、四列为 0–3 帧，行号按照 `blob_masks` 数组，不能把掩码当行号。小地图图块和场景分层水面是两种替代方案，勿同时绘制。

`banks/east` 等直岸名称表示水在该方向。凹角名称表示源图 L 形陆岸的朝向，单独水角位于其对角方向；使用清单中的 `anchor` 对齐地图顶点，不能一律用图片中心。`example_layout.json` 的河岸 `center` 表示地图边界对齐点，摆放位置应减去对应锚点。

横桥逻辑占 2×1 格，竖桥占 1×2 格，视觉画布更大以容纳桥台、扶手、侧壁和阴影。垂直桥由独立绘图裁出，未简单旋转横桥，光照保持一致。`passable` 仅为用途说明，未绑定战斗系统。

## 场景尺寸与图层

画布 1408×1152。铺地区为 16×9 格，每格 64×64，原点 (192,288)。外围边缘有装饰铺地；推荐部署矩形为格坐标 `[1,1,14,7]`，其余边缘留给环境。两座横桥的可通行格记录在 `example_layout.json`，已检查左右地块可以通过桥连通。

顺序：底色 → 地面 → 全局水面 → 河岸 → 桥 → 地面装饰 → 外围环境 → 瀑布。正式接角色时，需根据角色脚底添加 Y 排序及桥栏、树木等前景遮挡，当前分层预览未完成角色遮挡接入。

外围整体和四象限是同一幅美术的两种导出方式，不要重复叠加。该环境围框为此尺寸专门绘制，未声明可以任意缩放成任意棋盘；需要其他尺寸时应重组外围美术。逻辑格保持等比，不要分别拉伸 X/Y。

## 生成来源与重建

当前 20 张内置 imagegen 母版（新增和纸地面、富士淡墨背景和透明祥云）：完整石板、地表材质、装饰图集、多材质铺地、河岸拼块、桥梁、外围环境、瀑布、自适应外围物件、透明空岛岩壁，以及新增板岩/杉木地面、古根、扁平卵石和独立鸟居。实际提示词见 `prompts.json`、`refinement_prompts.json`、`scene_kit_prompts.json`、`adaptive_props_prompt.json`、`floating_cliff_prompt.json`。旧碎纹母版及原始哈希在 `archive/backgrounds/shrine_board/first_pass/`。

母版通过确定性裁剪、Lanczos 缩小、RGBA 遮罩合成和图集打包导出。石板保留完整绘制表面；连续材质做边缘统一。外围画面保持母版原始像素密度，只补透明边至 1408×1152。重建无需再次调用 AI 或 API。

```sh
uv run --with pillow python tools/backgrounds/build_shrine_board.py
uv run --with pillow python tools/backgrounds/build_shrine_board.py --check
python3 tools/check_asset_layout.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import --quit
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tools/backgrounds/preview_shrine_board.gd -- --check
/Applications/Godot.app/Contents/MacOS/Godot --path . --script tools/backgrounds/preview_shrine_board.gd
```

原生预览加 `-- --smoke-test` 会截取实际 Godot 渲染并退出，截图位于 `.local/artifacts/shrine-board-v3-native.png`。不读写玩家存档。

验证包括图片尺寸、RGBA、图集区域一致性、透明边界、连续材质接缝、94 组兼容小地图河岸连接、母版哈希、文件清单完整性、桥梁连通性，以及 Godot 场景加载和真实渲染。瀑布、旗帜、树林当前静态；动态水面为 4 帧，未模拟水动力。

程序地图材质与古根修订详见 [地图编辑器说明](../../../../docs/battle/MAP_ART_EDITOR.md#神社板岩与古根渲染修订)，新增导出器 `tools/backgrounds/temple_material_builder.py` 由统一构建入口调用。

## 精修石桥

`bridges/ishi_horizontal`、`bridges/ishi_vertical` 是新生成的独立透明石桥，包含石板厚度、受光侧面、桥台和水面接触阴影。源图及完整提示词在 `authoring/source/shrine_board/ishi_*.png`、`ishi_bridges_prompts.json`；运行图为 192×128 / 128×192，中心锚点不变。`tools/backgrounds/ishi_bridge_builder.py` 负责透明裁切、等比缩放、留边与图集登记，已由统一 `build_shrine_board.py` 调用；也可单独运行，仅更新两张桥和对应清单、源图哈希。正式程序地图优先使用这组石桥；不改变桥格通行规则。
