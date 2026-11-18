# 可变尺寸棋盘与地图美术编辑器

> **当前入口已改为关卡美术工作区**：`scenes/dev/battle/map_art_editor.tscn` 按 F6。它只读源地图的尺寸和通行规则，提供主题、四季、昼夜、背景、景组和局部美术。按关卡独立保存，不再在此入口调整地图大小或改河流。完整操作见 [关卡主题说明](MAP_THEMES.md)。以下尺寸、地形和桥梁规则编辑说明属于旧战斗测试台的兼容工具。

## 打开

在 Godot 中打开 `scenes/dev/battle/map_art_editor.tscn`，按 F6。窗口会自动恢复为普通开发窗口，默认载入正式远征的“碎石隘口”地图副本，不读取或改动玩家存档。

也可以在项目根目录运行：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . res://scenes/dev/battle/map_art_editor.tscn
```

“应用”会把校验后的草稿交给独立战斗测试台，随后可选择阵营、职业并点击合法位置添加单位，双方均有人后再显式开始战斗。“返回”丢弃草稿并回到测试台；只有“另存为 JSON”会写文件。

## 操作

- 调整宽、高后点“应用尺寸”。编辑器支持每边 **1～32 格**，可自由组合长宽；超过上限会拒绝，加载时不会静默裁剪。画布等比适配，所有格子保持正方形。
- 选择河流、陆地、我方部署、敌方部署、禁止部署或固定输出位画笔，左键拖动绘制；右键恢复陆地。河流不可部署，固定输出位沿用既有职业限制。
- 滚轮围绕鼠标缩放，中键拖动画布，“适应窗口”复位。绘制、选择、对角缝提示与单位显示共用相同的格子变换。
- 顶部切换“美术与部署 / 纯美术 / 逻辑格”。部署提示有淡色、区域外轮廓与两种角标，避免只靠颜色辨认；测试台开战后部署提示在约 0.2 秒内淡出。正式战斗不绘制部署色。
- 可选择神社石庭、荒废石庭主题，修改种子、开关外围。种子只改变材质和外围装饰，不改变河流、部署区、单位或战斗数值。
- 在左栏选择地面材质或装饰，再点“使用选中美术笔刷”。手绘格默认锁定，保存材质及具体变体；“重新生成”只清除未锁定覆盖并更新种子。锁定、解锁、清除也有独立画笔。
- 同一菜单中选择“外围 · 松树”等笔刷后，点击棋盘外对应边段即可固定树木、墙、门等物件，重新生成会保留。“外围 · 留白”隐藏该段物件；“清除美术”在外围点击可恢复自动分布。尺寸变化时越界外围覆盖也会裁剪，可以撤销。
- 桥梁工具选择方向、材质和 1～4 格跨度。它只接受从点击格向右或向下的连续河流；放置会把对应地形明确改为可通行陆地、清除部署与单位，水面仍从桥下经过。清除桥会恢复对应河流，撤销可恢复整次修改。桥台保持原比例，长桥用桥面重复段延长。
- 撤销、重做最多保留 40 步草稿修改，包括绘制、种子、主题、尺寸、示例切换与文件加载。连续拖画按收到的绘制段记录。
- 示例包括弯河、断续河段、无河、水池、横长和竖长地图，以及正式远征的营地外道、碎石隘口。载入示例明确替换当前草稿，可以撤销。

## 悬浮空岛边缘

顶部「悬浮空岛 / 石庭地面」切换外围表现。默认使用悬浮空岛；关闭「外围」会同时隐藏岛体与外围景物。样式随地图保存，支持撤销、重做。正式战斗也使用同一套拼接规则。

空岛以 64px 逻辑格为单位重复边缘模块，不拉伸一张完整岛图。前侧为约 0.68 格厚的轻薄石台，东西侧使用柔和明暗，后缘使用薄边，四角使用斜接几何；邻接段共用顶点和深度端点，直边六种变体共享相同 RGBA 接缝列。岛面外围以自然轮廓裁切苔地，逻辑棋盘内的地砖、河形和部署区保持原样。外围景物仍落在岛面上，薄雾延伸至悬垂岩体下方。

「适应窗口」为岛底额外预留高度，1×1、横长、竖长及 32×32 地图仍保持方格。种子改变岩壁组合和边缘起伏。当前逻辑棋盘为矩形，空岛自然轮廓只作用于外围，未新增可行走格或碰撞。

- PNG 模块：`assets/backgrounds/frames/shrine_board/island/`（14 张）。
- 图集：`assets/backgrounds/atlases/shrine_board/floating_island.png`。
- 透明母版及实际生成提示词：`assets/backgrounds/authoring/source/shrine_board/floating_cliff.png`、`floating_cliff_prompt.json`。
- 模块导出器：`tools/backgrounds/floating_island_builder.py`，由统一 `build_shrine_board.py` 调用；重建不需再次生成图片。
- 岛面裁切与边缘拓扑：`scripts/battle_art/board_art_island.gd`。

## 光影与动态

编辑器顶部新增「清晨 / 暮色 / 月夜」光照预设、「光影」「动态」开关，以及光度、风、雾三个 0～1 参数。默认使用暮色，光度 0.85、风 0.55、雾 0.22；这些配置参与撤销、重做与 JSON 保存。

- 地面根据石板倒角和纹理估计表面法线，河岸附近增加湿润暗部；桥、岸石和外围景物使用相同方向光与局部灯光。
- 外围自动布置石灯笼；手动放置石灯笼也会发光。暖光有轻微闪烁，水面带连续流动、波纹、近岸泡沫与灯光反射。
- 树冠、灌木、芦苇与手动战旗带底部固定的风动，云影、边缘薄雾与微粒共享同一个时间轴。
- 关闭「动态」后保留当前光照并冻结时间。游戏的减少动态设置也会暂停这些效果；关闭「光影」回退到普通贴图绘制，逻辑格视图始终绕过 shader。
- 光照仅作用于背景层，单位、血条、部署提示和编辑器界面保持独立。改变光照不重建地形，缩放拖动沿用地图坐标。

Shader 资源和各层职责见 [战斗背景 Shader](../../assets/shaders/battle/README.md)。这是 2D 贴图上的立体光照表现；没有新增 3D 几何或物理流体。

## 地图格式与游戏接入

继续使用 `point-circle-battle-v1`，在 `map` 中增加可选 `visual` 对象。旧地图可原样加载；当前核心规范化器保留美术元数据，模拟器不读取它。应用层验证主题、种子、覆盖位置、变体、桥跨度和重叠关系；非法数据不会覆盖已保存文件，加载失败保留草稿。

```json
{
  "version": 1,
  "theme": "shrine",
  "seed": 20261101,
  "perimeter": true,
  "edge_style": "floating",
  "effects": {
    "enabled": true, "motion": true, "profile": "dusk",
    "strength": 0.85, "wind": 0.55, "fog": 0.22
  },
  "cells": {
    "2,3": {"material": "slate", "variant": 1, "locked": true}
  },
  "rim_overrides": {"north:3": "maple"},
  "bridges": [
    {"cell": [4,3], "direction": "horizontal", "style": "stone", "span": 1}
  ]
}
```

上例是 `map.visual` 的内容，坐标从 0 开始。桥覆盖格在 `terrain` 中必须是 `.`；桥下水域由桥的美术元数据恢复显示。渲染器不会修改地形或新增可通行格；现会在既有水段之间最多两格的可通行缺口绘制桥下连续水面与低矮石桥，属于显示层推导，手动桥规则仍按上文执行。原有对角缝校验仍然生效；并不要求每张地图双方都能步行互通，关卡可有意保留远程对战地形。

正式远征 `scripts/views/expedition_battle.gd` 已改用相同渲染器，因此原有两类关卡会自动显示新美术并保持方格。单位、弹道、命中特效、血条共用棋盘原点和等比尺寸。首领血条在小格子下仍比杂兵更高、更宽，波次文字适配暗色背景。

编辑器“应用”的目标是独立测试台，**不会直接覆盖正式远征的关卡定义**。正式远征仍从 `scripts/models/expedition.gd` 取关卡数据；当前提供这些定义的只读副本用于编辑和导出，尚未增加玩家自定义关卡管理入口。

## 生成原理与素材

- `scripts/battle_art/board_art_config.gd`：美术配置、严格验证、桥逻辑覆盖范围与尺寸裁剪。
- `board_art_layout.gd`：正方形布局、稳定种子、地面分布、精确水域和河岸连接规划。地图/种子相同则结果一致。
- `board_art_renderer.gd`：编辑器、测试台与正式战斗共享的只读绘制器。缓存地形规划，水面帧切换不会重建地形。
- `board_art_effects.gd`：独立多层材质、地图空间灯光、地形遮罩、时间与动态开关。
- `tools/battle_lab/ui/map_art_editor.gd`：扩展已有编辑器，复用草稿隔离、拖画、保存与地形校验。

外围由直边、转角和独立松树、枫树、墙、门、苔石、灌木、战旗、石阶按边长分布；不使用固定尺寸围框拉伸，装饰放在逻辑棋盘外。仍可在很狭长的地图上缩放查看。

素材沿用 `assets/backgrounds/frames/shrine_board/`、`atlases/shrine_board/` 与 `metadata/shrine_board/manifest.json`。新增外围图位于 `frames/shrine_board/perimeter/`；[原始透明母版](../../assets/backgrounds/authoring/source/shrine_board/adaptive_props.png) 和 [实际生成提示词](../../assets/backgrounds/authoring/source/shrine_board/adaptive_props_prompt.json) 已保存，由内置 imagegen 生成。重建仍使用 `tools/backgrounds/build_shrine_board.py`。

这是基于方格规则的自然边缘表现，未模拟连续流体。植被动态由静态透明 PNG 配合 shader 产生；主题当前为同一套素材的两种植被分布。新增主题可扩展素材清单与规则。手动放在棋盘内的装饰不新增碰撞，尚无按角色脚底动态切换的前景遮挡系统。

## 验证

```sh
python3 tools/check_asset_layout.py
uv run --with pillow python tools/backgrounds/build_shrine_board.py --check
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import --quit
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/battle_art/test_board_art.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/battle_art/test_board_effects.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/battle_art/test_board_island.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . --script tools/backgrounds/capture_adaptive_boards.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . --script tools/backgrounds/capture_board_shaders.gd
```

专项检查覆盖尺寸、点击坐标、缩放拖动、断续水域、实际远征地图、锁定变体、撤销重做、桥通行、裁剪、JSON 往返、非法加载与写入保护、缓存，以及相同地形附加美术配置前后的战斗结果一致性。另运行原地图编辑器、编辑器集成、开战守卫、测试台和全量回归。

原生截图在 `.local/artifacts/adaptive-board/`，包括编辑器、六种尺寸/地形以及正式远征视图；日志使用 `.local/artifacts/adaptive-*.log`。全局 UI 冒烟此前已存在失败项，实际本轮结果记录在 [素材验收记录](../../assets/backgrounds/metadata/shrine_board/VALIDATION.md)。

Shader 实际渲染截图在 `.local/artifacts/board-shaders/`：`editor.png`、三种光照 PNG、`flat.png` 和 36 帧动态截图；本次另整理 `lighting_profiles.png` 与 `shader_motion.gif` 供审阅。固定画幅参考场景 `scenes/dev/previews/shrine_board.tscn` 保留原始素材预览，查看新动态请运行地图美术编辑器。

空岛原生截图：`.local/artifacts/floating-island/`，可用 `tools/backgrounds/capture_floating_island.gd` 重现。

2026-11-02 轻量边缘调整：显示时只采样原岩壁顶部 32%，去除尖牙与根须；背景表面 Shader 以保留标记区分岛缘，使用低对比灰青石面与少量原始纹理，景物材质不变。轮廓起伏和横向收束减小，岛底留高由 2.7 格改为 0.9 格。原始 PNG、透明度与图集身份保持不变。图片生成服务两次连接失败，本版没有新增 AI 母版。

2026-11-05 外围构图修订：默认按场景组摆放，后方为门庭与枫松两侧树组，前方为岩石灌木和孤松两个近景组，侧边留白。默认不再逐格随机混排树、断墙、战旗和石阶，也不随边长持续增添灯笼；手动外围覆盖仍优先。悬浮模式移除逻辑棋盘边缘的连续碎石围栏，保留自然河岸。岛壁增加顶部窄亮面、向下渐暗与侧向明暗，背景层新增独立 atmosphere Shader，显示缓慢远雾和低对比远景轮廓。所有效果继续使用同一地图坐标与可冻结时钟。本轮复用既有 PNG，没有新增图片素材。

新增「2.5D 场景预览」按钮，可在独立窗口查看新规格的木地板、白砂、溪流、断崖古根空岛方向。当前是完整插画与轻微水纹/云雾 Shader，不改变草稿或正式战斗投影；严格 8×8 逻辑格尚未从插画接缝校准。详见 [新场景说明](../../assets/backgrounds/metadata/samurai_island/README.md)。

## 历史：神社板岩与古根渲染修订

程序地图自动铺地改为约 80% 深青板岩、其余杉木分区，中心不自动使用泥裂/破损石板。原有手动材质与固定变体继续生效，新增 `cedar` 材质；旧 `stone` ID 的 16 个索引仍保留，换用干净板岩表面。PNG 使用柔和 1px 接缝，编辑网格降低透明度，少量枫叶和剑痕由稳定种子生成。

空岛使用完整竖裂花岗岩纹理，取消之前的顶部 32% 裁切和灰色平涂混合。南缘 `roots` 为独立规划项，按种子变化尺寸并向岛底延伸；雾层覆盖根须末端，材质 alpha 在岩壁下部渐隐。自动适配为放大鸟居和悬垂岛底预留空间。

河岸绘制低矮苔色过渡带与圆润石块，替换原高反差锯齿岸石；水面以 `#1A4B5C` 为深水基色，向岸边变浅，北岸向水面投软阴影，并带少量漂浮叶片。河流占格、桥下水域与通行规则不变。

默认鸟居由 1.5×1.5 格调整为 3×3 格的绘制范围，自动石灯缩小约三分之一；每个手动/自动树、灯、岩石和门庭底部都绘制柔边椭圆接触阴影，中心叠加约 60% 不透明度。地形阴影遮罩与动态灯光继续存在，关闭 Shader 时也保留静态接触阴影。

新增母版及实际提示词在 `assets/backgrounds/authoring/source/shrine_board/`：`temple_floor.png`、`ancient_roots.png`、`flat_pebble.png`、`majestic_torii.png` 与 `overhaul_*_prompt.json`，均由内置 imagegen 生成。统一生成器调用 `tools/backgrounds/temple_material_builder.py`，导出至既有 frames/atlases 分类并更新清单和哈希，无需再次生成图片即可重建。本轮改造现有程序地图的材质、2.5D 高度、光影与装饰规则，逻辑格仍沿用当前投影。

## 当前默认：浮世绘卷与和纸墨彩

运行 `scenes/dev/battle/map_art_editor.tscn`，默认真实隘口副本立即使用新渲染。暖和纸替代黑色画布，上方为淡墨富士和古松，外围为卷云纹与缓慢云气；背景随视口适配，不参与地图碰撞。

- 配色见 `manifest.json` 的 `palette`：TORINOKO、SUMI、AOTAKE_SEIJI、HINOKI、SHINSHU、YAMABUKI、KARESANSUI 等使用用户指定的十六进制色值。前景共有 Shader 做连续墨彩调色，避免硬阈值把砂纹压成黑斑；水体独立保持青磁色。
- 自动铺地跟随真实部署元数据：我方 `1` 为桧木，敌方 `2` 为焦木/暖石，中立为枯山水。手绘锁定材质仍优先。正常地图绘制 12～18 个枫叶簇，向边角与接缝集中；小地图按实际陆地数量裁剪。
- 岛缘使用共享端点的参差断裂轮廓，北/侧边生成木桩、垂弧注连绳和纸垂；外围保留三块悬空碎石。南壁完整花岗岩与独立古根末端淡入暖白云气，不改逻辑格边界。
- 鸟居在上一版 3×3 绘制范围基础上放大至 6.6×6.6（2.2 倍），适应窗口预留上方空间。石灯 scale=.55，光源位置同步，物件柔边接触阴影中心 alpha≈.55。灯光以 #FFA400 加色叠加，地面照明使用 1.5 格半径内的二次衰减。
- 灵泉色为 #7E9FA5，浅岸/反射使用青磁浅色，苔岸 #5C6B4E；北岸软投影保持约 8 个屏幕像素宽度。水面 2～3 片独立枫叶共享可暂停时钟，不影响河形。

新增内置 imagegen 母版为 `washi_floor.png`、`fuji_wash.png`，原图与实际提示词保存在 `assets/backgrounds/authoring/source/shrine_board/`。导出器 `tools/backgrounds/washi_material_builder.py` 由统一构建入口调用，将枯山水、桧木、焦木和背景写入现有 frames/atlases 体系；源图哈希与色表一起更新。不是将一张完整场景插画铺到战斗地图上，地形、部署、桥、种子和尺寸仍由原有程序管线控制。

实际程序预览在 `.local/artifacts/washi-board/`，验证日志使用 `.local/artifacts/washi-*.log`。较早章节中的冷色石庭描述作为历史保留，以本节为当前默认美术。

## 晨光、连续溪流与前景层修订

默认光照为清晨，木色提升至 #6B523E / #5A4535，砂地为 #E0D5BE；铜缝不参与高亮砂地的颜色识别，避免木地板出现过亮网格。额外色值同时写入 manifest.palette 与生成器色表。

规划器分开保存 `wet`（原有水域）和 `visual_wet`（包含桥下水面的显示区域）。只在两端已有河流之间、最多两格长、原本为普通可通行陆地的间隔推导 `auto_crossings`。真实隘口的两处通道因此显示为石桥，河道视觉连续；不改变地图、导航、部署或战斗数值，不跨越长段陆地或固定输出位。手动桥与自动显示桥不重复生成。轻微河道横向起伏和卵石位置共用同一轮廓函数。

木砂交界由地面规划派生 `transitions`，绘制半透明砂纹溢出与少量卵石。自动枫叶按桥岸、树下分成三四片的小簇，使用有裂叶轮廓和叶柄的单叶绘制，替换红色碎点与叠加叶堆。

前景 Shader 在岛体前方绘制左右两片暖白卷云，部分遮住前缘岩壁，保持原本后方和纸富士背景。前景具有独立慢速漂移，并对画布平移增加约 15% 的相对位移；背景远景固定、岛体位于中层。关闭动态时三层共享时钟停止，物理地形仍不变。

本轮没有新增图片母版，复用既有地砖和卵石，桥面、叶片与过渡采用程序绘制。实际画面 `.local/artifacts/morning-stream/arena.png`，编辑器 `.local/artifacts/morning-stream/editor.png`，日志 `morning-stream-*.log` 与 `morning-test_board_*.log`。

## 当前细节修订：整体斧劈石体、祥云托底与枯山水景石

默认岛底改用 `mass` 独立绘制层：相连的大块面共用端点，底部向内收束，颜色为 #43484C～#2B2E33；不再采样带尖牙的岩壁纹理，也不再生成垂根或外侧浮石。石体下半部 alpha 渐隐，由前景浮世绘卷云遮住下缘。旧岩壁、根须素材保留在库中，当前默认绘制不使用它们。

`island_mass.gdshader` 只处理整体石体的层次与下缘透明度，不把青墨石重新染成棕色。`air.gdshader` 叠加两层带独立漂移的透明祥云图案，象牙底色 #F0E8D5，浅金勾线。原图与内置 imagegen 实际提示词为 `authoring/source/shrine_board/ukiyoe_clouds.png` 和 `ukiyoe_clouds_prompt.json`；由统一生成器导出 `frames/shrine_board/environment/ukiyoe_clouds.png` 及同名 atlas。

网格同时修改了图片和规则：导出器将木面 1px 接缝改为 #3E2D22 / 25% 暗槽，砂面为 #C4B9A3 / 约17%，邻接柔高光仅约6%且不用纯白。布阵覆盖只画微小十字，不再绘制连续白线；纯美术和战斗模式不画布阵微标。砂色为 #DDD5C2。

中立砂地沿河绘制低对比同心弧形沙纹；开放的砂格中布置至多两组景石，每组两三块石头与苔地，避开桥头近旁。桥头每侧延伸三块小汀步，所有装饰都不改变河流碰撞、通行或部署。默认场景可直接 F6 运行查看。

本轮输出 `.local/artifacts/zen-refine/arena.png` 和 `editor.png`，日志 `zen-refine-*.log`、`zen-test_board_*.log`。本节取代早期尖牙/根须/浮石和铜色亮接缝的默认表现。

## 当前建筑、阵营边界与动态表现

程序外围新增三组独立透明素材：北侧五重石塔 `shrine_precinct`、左侧白黑家纹阵幕/枪架 `jinmaku_camp`、右侧石垣瞭望橹/拒马 `yagura_gate`。鸟居居中，石塔独立排列在鸟居与右侧瞭望橹之间，建筑轮廓留有间距；窄地图将建筑与附属旗帜整体同比缩放，左右阵营建筑留在战斗格外；原前景枫松保留。默认使用有限的建筑组，不随边长逐格堆放。外围由矮石垣与木护栏交替，替换旧细绳围框。三组也已加入外围画笔和 JSON 校验。

普通美术、布阵与战斗画面不再绘制红蓝区域矩形轮廓；纯逻辑调试视图仍能显示部署数据。独立实验室可按住已放置单位并拖动，只有移动超过 5px 后才显示当前格的朱色 L 角标；释放使用原 `move_unit` 校验，敌方区域、占用格或不合法固定台不移动。进入战斗会取消拖放。木砂边界使用连续世界坐标的缓慢曲线、稀疏错落木端和卵石簇，避免逐格重复的拉链轮廓。

动态由 `board_art_effects.gd` 与新 `board_art_life.gd` 管理：

- 河流保留连续 UV 流动、折射、波纹与桥下水面。
- 枫松与独立战旗使用根部固定的顶点风动；采用共享显式时钟而非不可控 TIME，暂停与减少动态会同时冻结。
- `FallingMomiji` 是真实 GPUParticles2D，amount=6，向右下缓漂并旋转。叶形 ImageTexture 在内存生成，不新增图片文件。
- 每个灯源创建真实 PointLight2D，暖金加色、1.5 格范围、低能量双频闪动；只有 ground 层使用灯光 mask=2，角色、血条和界面不受该灯光影响。旧接触阴影继续保留。
- 云海按共享时钟以 0.7 屏幕像素/秒连续平移，重复云片在视野外回绕，保留前景视差。

新建筑原图及内置 imagegen 实际提示词保存在 `assets/backgrounds/authoring/source/shrine_board/`，由 `tools/backgrounds/precinct_builder.py` 随统一构建入口导出，帧图位于 `frames/shrine_board/perimeter/`，图集为 `atlases/shrine_board/shrine_precinct.png`。粒子/灯光不修改地图地形、部署权限或模拟。

实际动态输出 `.local/artifacts/architecture/motion.gif`，静态 `arena.png`、拖放 `placement.png`。`tools/backgrounds/capture_arena_motion.gd` 录制 24 帧，验证静止时像素不变、启用时画面变化、PointLight 能量变化，并单独渲染粒子确认红色叶片实际可见。控制接口参考 [GPUParticles2D](https://docs.godotengine.org/en/stable/classes/class_gpuparticles2d.html)、[ParticleProcessMaterial](https://docs.godotengine.org/en/stable/classes/class_particleprocessmaterial.html)、[PointLight2D](https://docs.godotengine.org/en/stable/classes/class_pointlight2d.html)。

正式远征可使用滚轮缩放、中键拖动，关卡/波次 HUD 不随地图移动，右下镜头菜单已移除。F 恢复视角。美术编辑器保留自己的编辑镜头；两者的场景、输入和验收入口见 [战斗表现说明](COMBAT_PRESENTATION.md)。
