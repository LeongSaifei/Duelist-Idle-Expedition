# 整场景版验收 · 2026-11-01

## 2026-11-08 · 北侧建筑避让

鸟居缩至独立中间席位，五重石塔移至鸟居与瞭望橹之间；四组建筑与附属旗帜在窄地图上同比缩放，保持轮廓间距。使用实际纹理非透明包围盒检查 5×4、6×24、8×8、10×8、24×6、32×32 六种尺寸，两两建筑轮廓均无交叠。岛体/建筑 83 项、美术 97 项、动态 47 项通过；Godot Compatibility 实际画面见 `.local/artifacts/arena-spacing.png` 与 `arena-spacing-narrow.png`。本次未修改或重新生成素材。

## 当前修订 · 三方建筑群、自然阵营过渡与真实动态节点

新增内置 imagegen 原图 `shrine_precinct.png`（五重石塔）、`jinmaku_camp.png`（阵幕/枪架/家纹旗）、`yagura_gate.png`（石垣瞭望橹/拒马），实际提示词随原图保存。`precinct_builder.py` 由统一构建入口导出到既有外围帧与 atlas；当前 **434 PNG、21 图集、20 源图哈希**。

北侧石塔在鸟居后方，左后为我方阵幕枪架，右后为敌方瞭望橹；矮石垣与木护栏交替。三组已加入画笔与元数据校验。普通美术/战斗/布阵不再绘制红蓝区域框，仅显式逻辑调试可看部署数据；真实实验室拖动单位时显示局部朱色角标，释放调用既有 move_unit 校验。木砂边界改为连续世界坐标的柔缓曲线、稀疏错落木端与卵石簇，避开规则拉链式重复。

`board_art_life.gd` 新增真实 GPUParticles2D（6片）、PointLight2D（每灯源一盏），前者斜向飘动旋转，后者低能量双频闪动；灯光 mask=2 仅作用于 ground。河流 UV 流动、树与独立旗帜根部固定的风动继续共享显式时钟，云片以 0.7px/s 漂移并在视野外回绕。降低动态或固定时钟会同时冻结 Shader、粒子和灯光，不改变模拟。

验证：原美术 **97 项**、岛体/建筑分组 **77 项**、动态灯光 **47 项**、真实实验室拖放 **9 项**，全部 0 失败；全量 **1222 项**，0 失败。UI 538 项、12 项既有失败，逐项无新增；全量退出仍有既有 5 CanvasItem / 12 ObjectDB / 1 DummyTexture 泄漏提示。

Apple M3 / Godot 4.7.2 Compatibility 原生录制 **24 帧**：活跃画面确实变化，PointLight2D 能量变化，暂停后连续画面像素字节一致。独立隐藏环境层的粒子画面检测到红色叶片，验证实际 GPU 绘制；避免使用本机 GLES 粒子 AABB 回读。默认编辑器入口加载正常。素材/原图/图集、94 组旧河岸模块接缝、目录与差异空白检查均通过。

输出 `.local/artifacts/architecture/motion.gif`、`arena.png`、`placement.png`、`particle-proof.png` 和逐帧 PNG。日志 `architecture-*.log`。源 PNG 与正式素材均位于项目，动态纹理/灯光渐变仅在内存生成，无需外部服务即可重建与运行。

## 当前细节修订 · 青墨整体石体、祥云与枯山水景石

默认悬浮岛底改为相连的向内收束斧劈大石面（#43484C～#2B2E33），由独立 mass 层和 island_mass.gdshader 绘制，下半部透明渐隐。不再采样尖牙/泥裂岩壁，不生成垂根或外侧浮石；旧素材保留在库中，不参与当前默认绘制。

新增内置 imagegen 透明卷云母版 ukiyoe_clouds.png 与实际提示词。统一导出器生成 512×192 模块/独立 atlas，前景两层象牙金色卷云漂移遮住底缘；减弱旧程序灰雾条。当前 **431 PNG、20 图集、17 源图哈希**。

地砖导出器撤掉铜色亮框，木地改为 #3E2D22/25% 暗槽与约6%柔高光，砂地接缝 #C4B9A3/约17%。布阵覆盖只显示微小十字，无连续白线。砂色 #DDD5C2，沿河展开低对比弧形沙纹；至多两组苔地景石，每组两三石，桥头两侧各三块汀步。只改变装饰，不改变地形通行、部署或桥下连续水面。

验收：地图美术 **97 项**、岛体及新规则 **76 项**、光影 **42 项**，全量 **1222 项**，全部 0 失败。检查覆盖无根须/无浮石、整体石体收束、景石只在干砂格、汀步命令及图层隔离。UI 冒烟 538 项、12 项既有失败，逐项无新增；全量仍有既有退出资源泄漏提示。Godot 导入与 Compatibility 原生着色器编译通过；完整、编辑器、横长/竖长与 1×1 已导出检查。素材/源图/图集/94组旧河岸模块接缝与目录检查通过，差异空白检查通过。

实际程序画面 `.local/artifacts/zen-refine/arena.png`，编辑器 `.local/artifacts/zen-refine/editor.png`。日志 `zen-refine-*.log` 与 `zen-test_board_*.log`。本节为当前默认样式，下方尖牙、古根、浮石及明亮铜缝描述保留为历史。

## 当前修订 · 统一晨光、连续溪流、前景云与自然过渡

默认晨光与和纸天空一致：木色 #6B523E / #5A4535、砂色 #E0D5BE，色表已同步生成器与 manifest。中景前方的左右卷云部分遮住悬崖，独立慢速漂移，对平移有 15% 相对位移；背景富士与和纸独立适配视口。

`wet` 与 `visual_wet` 分离；仅在已有水段之间最多两格的普通可通行陆地上推导显示用桥面和桥下水面。真实隘口两处原通道显示石桥，不修改 terrain、部署、寻路或显式桥数据；长缺口和固定输出位不自动连接。水面和卵石采用同一轻微河道起伏轮廓。木砂边界带低对比砂纹溢出与卵石；枫叶使用清晰裂叶轮廓，按桥岸和树下分成三四片的小簇。

验证：岛体/新规则 **72 项**、原地图美术 **97 项**、光影 **40 项**、全量 **1222 项**均 0 失败。新增检查确认真实地图的两座显示桥、桥下连续水域、可通行格不变、长缺口不连通、叶片分簇与地面过渡命令。UI 冒烟 538 项、12 项既有失败，逐项无新增；全量退出资源泄漏提示仍为既有问题。Godot 导入与原生着色器编译通过，已导出检查完整、编辑器、横长、竖长、1×1。430 PNG、19 图集、16 源图及 94 组旧模块河岸接缝检查通过；本轮无新增图片母版。

最终画面 `.local/artifacts/morning-stream/arena.png`，默认编辑器 `.local/artifacts/morning-stream/editor.png`。日志 `morning-stream-*.log`、`morning-test_board_*.log`。本节取代旧版“断续河段只画原始水格”的显示规则，游戏数据规则保持不变。

## 当前默认 · 浮世绘卷和纸墨彩

程序管线已改为暖纸与传统墨彩。新增 `washi_floor.png`、`fuji_wash.png` 两张内置 imagegen 母版与实际提示词；统一生成器调用 `washi_material_builder.py` 导出并写入精确 Nippon 色表。当前总量 **430 PNG、19 图集、16 源图哈希**。

- 暖纸默认清屏与地图背景，淡墨富士古松、缓动卷云；背景采样随视口适配，摆脱冷黑虚空。
- 真实我方部署区用桧木，敌方用焦木/暖石，中立用枯山水；手绘材质优先，正常地图 12～18 个枫叶簇。
- 参差断裂边缘、北侧/侧边木桩注连绳与纸垂、三块浮石；完整岩柱和古根在下部暖雾渐隐。
- 鸟居较上版再放大 2.2 倍，适配上方留高；物件约 .55 中心透明度的柔边接触阴影。加色山吹金灯光，1.5 格半径内二次衰减。
- 青磁灵泉与浅色折射，北岸约 8px 软投影，最多三片漂浮叶片；不改变河流占格/桥通行。

验收：地图美术 **97 项**、岛体/配色/分区 **66 项**、光影 **40 项**、全量 **1222 项**，均 0 失败。UI 冒烟 538 项、12 项既有失败，逐项无新增；全量仍有既有退出资源泄漏信息。Godot 导入、Compatibility 原生 Shader 编译和实际画面检查通过。检查了完整地图、横长、竖长与 1×1；atlas/Pillow 检查通过 430 PNG 与 94 组兼容河岸接缝，目录检查与差异空白检查通过。

程序画面 `.local/artifacts/washi-board/arena.png`，默认编辑器 `.local/artifacts/washi-board/editor.png`；日志 `washi-board-*.log` 和 `washi-test_board_*.log`。不是用整张参考插画替代程序棋盘。未附带原请求中的 Image 2/3 文件，本轮按明确给出的精确色表、材质与构图条目实现。

## 程序地图 · 板岩杉木、花岗岩古根与河岸重构

本轮实际修改 `board_art_island.gd`、`board_art_renderer.gd`、布局/材质配置与对应 Shader，编辑器、测试台和正式远征共用；未以完整插画替代程序地图。

- 新增内置 imagegen 母版：板岩/杉木、古根、扁平苔石和独立鸟居，源图与实际提示词保存在 authoring/source/shrine_board；生成器新增 temple_material_builder.py，统一输出 frames、atlases、清单和哈希。
- 默认地面只有板岩/杉木，保留手绘材质与固定变体；细接缝、低密度落叶和剑痕。原 stone 16 个 ID 保留，换用清洁板岩。
- 恢复完整竖裂花岗岩纹理，取消 32% 顶部裁切与灰色平涂；南缘独立 roots 规划、岩壁下部渐隐和根部云雾。
- 低矮苔色岸线及扁平卵石取代黑色高岸石；深水 #1A4B5C、浅岸渐变、北岸投影与漂浮叶片。
- 鸟居绘制范围由 1.5×1.5 到 3×3 格，换用独立透明素材；自动石灯 scale 从 .65 降到 .43，灯源位置同步。所有物件新增柔边接触椭圆，中心累计 alpha 约 .6，关闭 Shader 时也显示。

验证：岛体及新材质专项 **60 checks**、地图美术 **97 checks**、光影 **40 checks**、全量 **1222 checks**均 0 failures。新增检查覆盖根须存在/显示范围、默认清洁地面、装饰密度和 cedar 固定变体验证。全局 UI 538 项、12 项既有失败，与上轮逐项一致，无新增；既有退出资源泄漏提示仍在。Godot 导入和原生 Shader 渲染通过，编辑器、正式地图副本以及横长/竖长/1×1 已导出检查。资源检查通过：425 PNG、18 图集、14 母版哈希、94 组兼容河岸接缝。目录检查与差异空白检查通过。

最终程序画面 `.local/artifacts/temple-overhaul/island.png`；日志 `.local/artifacts/temple-overhaul-*.log`。当前逻辑格投影保持原样，河流占格和通行规则不变；软岸线不自行连通断河。

## 2026-11-05 · 外围场景构图修订

默认外围改为有限的场景组：后方门庭与枫松树组、前方石灌与孤松组，侧边留白；取消逐格随机树木/断墙/旗栏/石阶及随边长扩增的自动灯笼，手工外围覆盖继续优先。悬浮模式移除逻辑格边上的碎石围栏，河岸保持原样。岛壁增加窄亮面和向下暗部，新 atmosphere Shader 在场景背后绘制低对比远景与慢雾，不新增 PNG。

空岛及构图专项 **47 项**、地图美术专项 **97 项**、光影专项 **40 项**、全量 **1222 项**均为 0 失败。UI 键盘冒烟 538 项、12 项既有失败，逐项无新增；全量退出仍有既有资源泄漏提示。Godot 原生着色器编译、完整与横长/竖长/1×1 画面导出完成。修复了侧壁四边形个别角度的三角化失败，改为显式两组三角形绘制，最终原生日志无该错误。

实际预览 `.local/artifacts/board-composition/island.png`；日志 `.local/artifacts/board-composition-*.log` 和 `composition-test_board_*.log`。资源目录与 `git diff --check` 通过。

## 2026-11-02 · 轻薄岛缘修订

岛缘厚度从约 2.45 格降低到 0.68 格，侧面明暗与轮廓起伏减弱，显示时只采样原岩壁顶部 32%，去掉尖牙、根须。共享表面 Shader 根据岛缘专用顶点标记降低碎纹对比，使用灰青石色与少量原纹理；斜接几何负责转角，避免旧悬垂转角遮罩带来裂缝。原始 PNG 与图集不变；生成服务两次连接失败，本轮未新增母版。

空岛专项 44 项、全量回归 1222 项通过；Godot 导入与原生编译通过，完整、横长、竖长及 1×1 画面已导出。全局 UI 冒烟 538 项、12 项既有失败，逐项与上轮基线一致。素材目录及差异空白检查通过。全量退出仍有既有资源泄漏提示。

截图仍在 `.local/artifacts/floating-island/`，本轮日志使用 `.local/artifacts/floating-island-light-*.log`。

## 可拼接悬浮空岛边缘

内置 imagegen 新生成 1 张真实透明岩壁母版 `floating_cliff.png`；原图、实际提示词与 alpha 保留在制作源目录。统一导出器新增 `floating_island_builder.py`，导出 6 种前侧直边、2 种侧边、4 个转角及 2 种后缘薄边，计 14 张模块 PNG / 1 张图集。当前总量为 **419 PNG、16 图集、10 张源图**。模块预览：`assets/backgrounds/previews/shrine_board/island_modules.png`。

编辑器与正式战斗共用 `board_art_island.gd` 生成自然外围裁切和闭合边缘环。模块以 64px 地砖单位对齐；前侧向下悬垂、侧壁分明暗、后缘薄边、四角斜接。邻接面共用上下端点，六种直边的左右 RGBA 接缝列完全一致。改变尺寸不会整图拉伸，适应窗口会为岛底额外预留空间。支持悬浮空岛 / 石庭地面切换、撤销、重做、JSON 保存；不改变河形、部署、碰撞和单位坐标。

| 检查 | 结果 |
| --- | --- |
| 空岛专项 | **44 checks，0 failures**；1×1、10×8、24×6、6×24、32×32 的闭合接点、地砖隔离、完整显示、种子稳定、切换、撤销与文件往返 |
| 地图美术专项 | **97 checks，0 failures** |
| 光影专项 | **38 checks，0 failures** |
| 全量回归 | **1222 checks，0 failures**；既有退出资源泄漏信息仍在 |
| 全局键盘 UI 冒烟 | **538 checks，12 failures**；逐项失败文本与上一轮基线一致，无新增失败 |
| 资源与接缝 | 419 PNG / 图集区域 / 源图哈希、94 组兼容河岸接缝及新增岩壁 RGBA 接缝检查通过 |
| Godot 导入 / 原生显示 | 通过；实际查看编辑器与完整空岛，并导出横长、竖长和 1×1 图 |

原生截图 `.local/artifacts/floating-island/`，日志 `.local/artifacts/floating-island-*.log`。重建素材用 `tools/backgrounds/build_shrine_board.py`，重现实际画面用 `tools/backgrounds/capture_floating_island.gd`。自然轮廓只作用于棋盘外，逻辑棋盘仍为矩形；未增加 3D 几何、角色前景遮挡或自动瀑布。

## 背景 Shader 光影与动态

编辑器、独立测试台与正式远征共用新的背景效果层。新增 6 个 CanvasItem Shader 与共享光照 include，位于 `assets/shaders/battle/`；原 PNG、图集及动画资源路径保持不变。详情见 [Shader 说明](../../../shaders/battle/README.md) 与 [编辑器操作](../../../../docs/battle/MAP_ART_EDITOR.md)。

| 检查 | 结果 |
| --- | --- |
| 光影专项 | **38 checks，0 failures**；独立材质、地图遮罩、32 灯源接口、动态冻结与恢复、缩放坐标、配置保存与非法值拒绝 |
| 地图美术专项 | **97 checks，0 failures** |
| 全量回归 | **1222 checks，0 failures**；既有退出资源泄漏信息仍在 |
| 全局键盘 UI 冒烟 | **538 checks，12 failures**；逐项失败文本与上一轮基线一致，无新增失败 |
| Godot 导入及原生 Shader 编译 | 通过；Compatibility 实际渲染无 Shader / 脚本错误 |
| 原生画面 | 编辑器、清晨/暮色/月夜、无光影对照、36 帧动画已导出并查看 |
| 动态冻结 | 固定时钟后隔 5 帧读取图像，像素字节完全相同 |
| 地形一致性 | 保留真实隘口河流断口；显示光影不改变部署、通行与模拟 |

实际截图在 `.local/artifacts/board-shaders/`，含 `editor.png`、`morning.png`、`dusk.png`、`night.png`、`flat.png`；审阅拼图为 `lighting_profiles.png`，动态为 `shader_motion.gif`。日志使用 `.local/artifacts/board-shaders-*.log`。素材目录检查与 `git diff --check` 均通过。

Apple M3 上 1200×800 单独棋盘 90 帧采样约 119.94 FPS，包含显示同步与本机环境影响，**不代表完整战斗或其他设备性能**。地图只缓存低分辨率地形/软阴影遮罩，灯光参数修改不重建几何。减少动态开关冻结整组背景效果；关闭光影可回退普通贴图。

## 可变尺寸地图编辑与战斗渲染

新增 `scenes/dev/battle/map_art_editor.tscn`，复用原编辑器的校验与草稿，使用共享正方形布局与美术渲染器。正式远征已采用该渲染器；默认地图为真实“碎石隘口”的副本，编辑与导出不覆盖正式关卡定义或玩家存档。详细说明见 [地图美术编辑器](../../../../docs/battle/MAP_ART_EDITOR.md)。

| 检查 | 当前结果 |
| --- | --- |
| 新专项 `tests/battle_art/test_board_art.gd` | **97 checks，0 failures** |
| 原地图编辑器 | 15/15 通过 |
| 编辑器集成 | 15 项，0 失败 |
| 地图保存/开战守卫 | 19 项，0 失败 |
| 独立战斗测试台 | 22/22 通过 |
| 全量回归 `tests/test_runner.gd` | **1222 checks，0 failures**；退出仍有既往资源泄漏信息 |
| 全局 UI 键盘冒烟 | 538 checks，12 failures；失败项与改动前基线一致 |
| 素材、图集与源图检查 | 405 张 PNG、15 张图集、9 张源图哈希，目录和清单检查通过 |
| 原生画面 | 编辑器、六种尺寸/河形、真实远征地图与角色，均已渲染并查看 |

专项检查包括未修改规则的艺术绘制、种子与具体变体锁定、外围物件手工定位与生成保留、撤销重做、桥上通行/桥下水面、缩图裁剪、JSON 精度和元数据往返、非法保存/加载保护、缩放拖动后的坐标命中、断续河流缺口保留和附加美术配置前后模拟结果一致性。

集成中发现小格子下首领与杂兵血条会同时落到最小高度，导致一项 UI 回归；已将首领最小高度分开，专项与 UI 复查均通过该项。部署提示分离为布阵提示层，战斗时淡出；纯美术视图关闭该层。

日志：`.local/artifacts/adaptive-specific.log`、`adaptive-board-full-tests.log`、`adaptive-board-ui-smoke.log`、`adaptive-board-editor-regression.log`、`adaptive-editor_integration.log`、`adaptive-gates.log`、`adaptive-lab.log`、`adaptive-board-capture.log`、`adaptive-board-import.log`。原生截图在 `.local/artifacts/adaptive-board/`。

编辑器尺寸上限沿用 1～32；大图可以缩放拖动。外围使用可重复边段和独立景物，不拉伸固定围框。玩家自定义关卡管理、连续流体和角色前景遮挡不是本轮已实现功能。

## 固定画幅版历史验收

目录归类修正：项目组合预览场景已迁到 `scenes/dev/previews/shrine_board.tscn`，图片和 SpriteFrames 继续保留在素材目录。迁移未修改场景正文、节点、资源 ID、布局或动画；原场景无显式 UID / 关联 `.uid` 文件。生成器重写前后场景 SHA-256 一致，旧位置不会被重新生成。预览工具、目录导航和使用文档已同步；新路径通过 Godot 导入和加载检查。迁移日志使用 `.local/artifacts/shrine-board-move-*.log`。

迁移回归：1222 checks，0 failures；全局 UI 冒烟 538 checks、12 failures，与迁移前数量一致。退出资源泄漏信息及 UI 失败范围同下方记录。

第三版已补齐多种铺地、跨格河岸、四方向桥梁素材、连续外围环境、悬崖出口和 Godot 组合场景。场景预览来自实际导出素材，额外使用原生渲染校验。

| 检查 | 结果 |
| --- | --- |
| 导出与清单完整性 | 通过：397 张独立 PNG、14 张图集、8 张 AI 母版哈希 |
| 尺寸、RGBA、图集区域、透明度、连续材质边缘 | 通过 |
| 小地图 47 种地形形状和兼容河岸边界 | 通过，94 组边界 |
| 示例地图桥梁连通性 | 通过：左右地块可以经桥到达 |
| `python3 tools/check_asset_layout.py` | 通过 |
| Godot 编辑器导入 | 通过，日志未发现解析或导入错误 |
| `preview_shrine_board.gd -- --smoke-test` | 通过：组合场景、6 张静态层、4 张场景水面帧、正方形格和部署范围；已真实渲染 1408×1152 截图 |
| 全量自动回归 | 1222 checks，0 failures；退出仍有下方记录的资源泄漏信息 |
| 全局键盘 UI 冒烟 | 538 checks，12 failures，与前两版数量一致；未宣称全局 UI 冒烟通过 |
| `git diff --check` | 通过 |

原生截图：`.local/artifacts/shrine-board-v3-native.png`。日志：`shrine-board-v3-import.log`、`shrine-board-v3-preview.log`、`shrine-board-v3-tests.log`、`shrine-board-v3-smoke.log`，均位于 `.local/artifacts/`。人工检查已查看原生全景、素材拼接全景和河岸桥梁近景，修正过桥梁切片带入相邻行图案、凹角方向和锚点。

外围为固定尺寸完整环境美术并提供四象限导出；不是任意棋盘尺寸的通用自动拼接器。部署范围 `[1,1,14,7]` 避开场景外缘装饰。实际战斗的角色遮挡、碰撞、寻路和 UI 接入不在此次素材交付范围内。瀑布、树林、旗帜为静态，河面为四帧循环。

## 第二版验收记录

第二版将石地替换为 16 张完整石板，重绘岸石、水、泥、苔藓母版；不再对石板镜像采样。`floor_study.png` 为实际 64px 地砖的 2 倍最近邻拼接展示，`assembled_0.png` 为当前真实素材棋盘。石板自带接缝，取消了预览额外网格线。

- 素材检查通过：352 张 PNG、9 张图集；RGBA、图集裁切、连续材质边缘、94 组兼容河岸边界与当前三个母版哈希一致。
- 目录检查、Godot 导入、47 个河流与 2 个环境动画加载通过。
- 自动回归：1222 checks，0 failures；退出仍有下方记载的资源泄漏信息。
- UI 冒烟：538 checks，12 failures，与首版数量一致。当前素材未接入该界面，没有据此宣称 UI 冒烟通过。
- `git diff --check` 通过。源图、生成器输出、清单、文档及预览已同步。

当前日志：`.local/artifacts/shrine-board-v2-import.log`、`shrine-board-v2-tests.log`、`shrine-board-v2-smoke.log`。首版旧材质及原始哈希保留在 `archive/backgrounds/shrine_board/first_pass/`；旧拼接对比图仅在 `.local/artifacts/shrine-board-first-pass/`，不作为正式资源。

## 首版验收记录

环境：macOS、Godot 4.7.2、Pillow 12.2.0（uv 临时依赖环境）。

| 检查 | 结果 |
| --- | --- |
| `uv run --with pillow python tools/backgrounds/build_shrine_board.py --check` | 通过：348 张独立图、尺寸、RGBA、图集区域、透明度、地面变体边缘、47 种连接形状、94 组兼容河岸接缝、源图哈希 |
| `python3 tools/check_asset_layout.py` | 通过 |
| Godot `--headless --path . --editor --import --quit` | 通过，未发现解析或导入错误 |
| Godot 加载两个 SpriteFrames，读取每个帧纹理 | 通过：47 个河流动画、2 个环境动画，196 帧；循环、河流帧率和尺寸正确 |
| Godot `--headless --path . --script tests/test_runner.gd` | 1222 checks，0 failures；退出时报告 CanvasItem / ObjectDB / DummyTexture 资源泄漏 |
| Godot `--path . -- --smoke-test --keyboard-smoke` | 完成，538 checks，12 failures，详见下文 |
| `git diff --check` | 通过 |
| 人工图片检查 | 已检查透明装饰图集与真实拼接棋盘的正方格、桥与河岸、留白和装饰裁切 |

UI 冒烟失败涉及：工坊快捷入口滚动、上阵成员筛选、图鉴关闭后的准备状态、macOS 隐藏窗口 / 托盘启动、多个尺寸下的营地建筑命中范围，以及高分辨率下升级按钮滚动。本次没有更改这些界面或引用本素材，未对失败来源作基线归因，也未修复工作区内其他任务的界面改动。

完整日志位于本地 `.local/artifacts/shrine-board-import.log`、`shrine-board-tests.log` 和 `shrine-board-smoke.log`，属于检查输出，不作为运行素材。

此验收覆盖素材导出和 Godot 资源可加载性，不代表已经完成战斗接入、障碍寻路、角色遮挡或战斗画面验收。
