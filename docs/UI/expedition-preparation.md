# 远征整备与行军绘卷

正式入口仍是营地的远征窗口。上方展示行军图，下方排列关卡简报、编队与启程操作，沿用旅团的和纸底色、墨色文字、朱红主操作和插画封面。

## 当前呈现

正式远征共 10 个区域、50 关，每 5 关对应一组路线地貌。各关使用独立地标，战场布局与美术方案分别在配置表中指定。参见[50 关美术库](expedition-art-catalog.md)。

- 地图是一条可左右拖动的连续路线，第一关至第五十关的地标按序排布。选中地标可查看当前关卡的波次、奖励或解锁条件。
- 十组路线地貌使用各自的远景、岩土材质和近岸装饰，章节交界连续过渡。50 张地标共用 192 × 192 的规格与 (96,176) 脚底锚点。
- 路线下方是一张连续地表网格，苔草、碎石与遗迹基座沿地形过渡；地标脚底与地表衔接，岩壁向下延伸。网格使用逐列三角形，避免凹多边形三角化将坡面贴图拉成竖条。地貌边界从关卡数据推导，两侧各180逻辑像素内混合地表、远景、天空与物件调色；所有层共用同一组世界坐标边界，溪流也有固定世界位置。太阳方向为 `(-.55,-.36,1)`，地面、建筑、树木和水面共用环境光、柔和云影和有距离衰减的局部光源。法线从像素明度估算，选中暖光同时照亮建筑与附近地表。
- 关卡从第一关到第五十关连续编号，地图、详情、出战与结算共用 `Expedition.stage_name_at()`。文字直接悬浮在场景上，用细暗边、短侧面和柔影增加字形深度；常态与选中均无实色底板。焦点通过字下小光点、字色与地标轮廓受光表达，不画矩形框。空白地图和已开放关卡不再弹出大块文字提示，锁定关卡保留解锁条件。
- 谷雾、云影和溪面微光随页面时钟变化。拖动时，远山在原画边界内缓慢横移，章节交界处平滑过渡色调。开启减少动态后，环境停在当前帧，仍可手动卷动。
- 地标共用左上侧光、顶部亮边和底部暗面，投影直接使用自身透明轮廓，脚底另有接触阴影。近景松树、中景碎石与草簇、远山和前景雾形成前后层次；营寨旁的篝火有局部暖光与缓慢升烟。悬停 / 聚焦在 160ms 内提亮，按下反馈在 240ms 内收束，建筑本身与点击区域保持固定。所有环境变化和行军引导光点共用同一暂停时钟。
- 关卡简报集中在地图下方，只常驻关卡名、真实波次、战场和资源数量。耗时、描述与首通 / 再战说明保存在提示中。地图直接从窗口标题栏下方开始，区域名称收在关名的悬停摘要中。
- 下方编队复用旅团 `character_card.gd` 的封面与纸面，显示紧凑头像。点击「编队」在按钮上方横向展开已招募角色的封面，封面与下方槽位同尺寸。姓名排在封面下方，等级标在左上角；悬停可查看职业与出战位置。拖入空位可上阵，拖到已有成员可替换，两名出征成员可交换顺序。也可先点选封面，再点目标槽位。队伍按出征顺序紧凑排列，编队后仍需确认启程。
- 地图下方共用一条操作栏。左侧第一行显示关名、波次和地形，第二行显示奖励。右侧的编队按钮、人数和头像槽相邻，最右侧确认出征或再战。短窗口收紧间距和头像，保留相同的排列顺序。战斗开始后整备收起，战场占据完整内容区域。

## 区域解锁与旧进度

每区四个挑战关后接一次区域决斗。决斗沿用区域进度和追随者条件，胜利后开放下一区。已首通第十五关的旧存档会直接开放第十六关；第五十关结算后可以重玩或返回地图。原有「走遍三境」成就仍对应前三个区域的十五关。

新增七个区域复用现有波次模板，区域系数和金币、木材基数在 `Data.REGIONS` 中登记。每开放一个新增区域，营火等级上限加一，最终为 37；成员等级上限为 40。各关的布局与美术方案见[正式关卡对照表](../battle/expedition_ids.xlsx)。

## 启程与资源准备

启程后暂时屏蔽重复操作，后台准备实际使用的场景图集、出战角色和该关敌人的 SpriteFrames。进度来自 ResourceLoader 的线程加载状态与已完成资源数；加载完成后只发送一次原有 `start_requested`，由原模块执行战斗校验与启动。缓存命中也会保留至少 200ms 的反馈显示，以便看到此次操作已受理。

「返回整备」、换目的地、编队发生变化或离开准备页面都会使待出发请求失效。取消不会开始战斗，也不会修改存档或发放奖励。已有其他 PvE 模块若未提供详细素材信息，继续保留原来的同步请求方式。

出战卡使用当前成员职业映射；远征角色造型也按成员 archetype 读取，避免随机槽位在准备卡片与战斗间换成另一张脸。此修订只改变造型绑定，不改变职业数值、攻击规则或奖励。

## 编辑与数据入口

| 文件 | 职责 |
| --- | --- |
| `scenes/ui/components/expedition_preparation.tscn` | 行军图、简报、角色卡区域与原有语义绑定 |
| `scripts/views/expedition_page.gd` | 卡片投影、响应式排列、资源准备、取消与战斗切换 |
| `scripts/views/expedition_map.gd` | 长路线布局、横向拖动、可见段按钮复用、相机位置与背景视差 |
| `scripts/views/expedition_route_marker.gd` | 地标图集、悬浮关卡文字、透明边角命中测试与按钮状态 |
| `scripts/views/expedition_world.gd` | 远山、云、中景、溪流、前景五个独立图片层及各自视差 |
| `scripts/views/expedition_biomes.gd` | 从关卡数据推导地貌边界，统一各层的过渡与配景 |
| `scripts/views/expedition_terrain.gd` | 与地标脚底连续衔接的像素岩土网格及固定世界纹理坐标 |
| `scripts/views/expedition_horizon.gd` | 后景连续山脊与空气透视，衔接透明远景轮廓 |
| `scripts/views/expedition_light_rig.gd` | 太阳方向、环境光、云影遮罩与最多8个局部光源；仅处理可见段 |
| `scripts/views/expedition_ground_aprons.gd` | 地表接缝和基础前遮挡 |
| `scripts/views/expedition_leaves.gd` | 八帧落叶翻转、风向和飘落轨迹 |
| `scripts/views/expedition_scenery.gd` | 只绘制可见段的地面配景、前景松树、营火暖光、烟与风中微粒 |
| `assets/ui/shaders/expedition_landscape.gdshader` | 像素山谷、冷暖受光、横向视差、选中处局部日光与云影 |
| `assets/ui/shaders/expedition_mist.gdshader` | 输入穿透的前景流雾 |
| `assets/ui/shaders/expedition_landmark.gdshader` | 原生像素网格上的侧光、亮边、云影、交互提亮与锁定淡化 |
| `assets/ui/shaders/expedition_shadow.gdshader` | 按原图透明轮廓投射到地面，投影不接收输入 |
| `assets/ui/shaders/expedition_lighting.gdshaderinc` | 世界坐标下共享的法线、太阳、云影和局部光照计算 |
| `assets/ui/shaders/expedition_camp_scenery.gdshader` | 营地原动画帧的色彩保留、空气透视与共享光照 |
| `assets/ui/shaders/expedition_camp_ground.gdshader` | 十组岩土图集、法线和连续地貌混合，每个像素只采样相邻两组 |
| `assets/ui/shaders/expedition_panorama.gdshader` | 十组远景图集的分区视差、地貌混合、植被风摆、溪瀑微光和空气变化 |
| `assets/ui/shaders/expedition_world_layer.gdshader` | 树冠和草梢风摆、云移、远山空气变化、溪流波纹法线与反光 |
| `scripts/models/expedition_provider.gd` | 原关卡规则与新增可选的展示信息 |
| `scripts/views/game_view.gd` | 将真实成员投影交给卡片，将卡片点击导向旅团 |
| `scripts/models/expedition.gd` | 沿用战斗模型；造型按实际成员职业绑定 |
| `scripts/models/game_model.gd` | 远征决斗胜利同步已有的下一章解锁规则 |

`map_presentation().locations` 提供模块登记的全部关卡。`id / label / available / cleared / reason` 继续作为基础字段，详情中的 `region_name / region_index / waves / description / terrain_name / reward / enemy_visuals` 保持兼容。

长路线使用以下可选字段；不再需要为每关手工绘制坐标：

| 字段 | 用途 |
| --- | --- |
| `route_index` | 可选的路线顺序；提供时按数值排序，增加记录即延长路线 |
| `route_focus` | 首次进入时定位保存进度所在章节；明确选中的关卡优先 |
| `landmark_kind` | `outpost / pass / supply / camp / duel`，美术类型独立于关卡编号 |

未提供位置坐标的条目会自动排列为长路线；提供 `route_index` 可以指定顺序。布局按固定间距自动起伏，不将长路线缩成一屏。页面只创建可见段及少量缓冲地标，离开的按钮进入小型复用池，点击信号读取按钮当前绑定 ID，避免复用后点到旧关卡。数据刷新和末尾追加保留浏览位置，程序选中远处关卡会自动定位。已验证 5000 关和追加至 5050 关时控件数量仍由视口宽度决定。

旧模块若只提供 `position: Vector2 in 0..1`，继续使用归一化位置布局；自带地图纹理仍保留图片比例。现有战斗内容总数仍由关卡库决定，视图不会为尚未登记的关卡伪造敌人、奖励或可进入状态。

## 点击修复

地图刷新按稳定关卡 ID 更新现有按钮，保留鼠标按下期间的捕获、焦点与命中范围。透明图像边角不遮住相邻地标，悬浮文字区域也是同一个按钮的可点击部分；背景、地标图片和前景雾都不拦截输入。选中状态仍同步到原生按钮，兼容键盘与旧控制器。

鼠标左键可以从空白区域或地标上开始拖动，中键也可以拖动；横向位移超过 7 个逻辑像素才判为拖动，小幅抖动仍算点击。拖动结束只移动绘卷，不发出选关请求；松手和窗口失焦都会清理按下状态。支持横向触控板手势、Shift＋滚轮、Home / End 以及方向键焦点导航。普通纵向滚轮留给外层整备页面，小窗口仍可滚动到角色卡。

「前往下一关」从已选章节或保存进度所在章节寻找开放目的地。决斗未开放时留在该章节；决斗完成后可以进入下一章。长图中尚未解锁的章节仍可浏览，地标会禁用；远征决斗胜利沿用营地 `_win()` 的规则同步更新 `state.unlocked`，避免新路线的下一章一直无法开启。不改战斗数值、奖励公式或已有存档 ID。

## 新素材、原图与重建

地标母版与山谷原图通过内置 **image_gen** 生成。当前地标是新的正面 2D 像素母版和 15 张分图，风格参考现有营地与角色。源图、提示词、色表和旧插画归档均保存在仓库。

| 用途 | 位置 |
| --- | --- |
| 像素母版与 15 张分图 | `assets/ui/icons/source/expedition/expedition_landmark_sheet.png` 及同目录逐关原图，路径见 catalog |
| 当前地标完整提示词 | [landmarks.camp-prompts.json](../../assets/ui/icons/source/expedition/landmarks.camp-prompts.json)，15张分别生成，参考营地原图 |
| 运行地标图集 | [expedition_landmarks.png](../../assets/ui/icons/frames/expedition/expedition_landmarks.png)，960×1920，5×10帧各192×192，共用脚底 (96,176)；前15张保持原像素 |
| 图集区域与原图 SHA-256 | [expedition_landmarks.json](../../assets/ui/icons/frames/expedition/landmarks.json) |
| 背景原图 / 完整提示词 | [sunlit_valley.png](../../assets/backgrounds/authoring/source/expedition/sunlit_valley.png) / [sunlit_valley.prompt.json](../../assets/backgrounds/authoring/source/expedition/sunlit_valley.prompt.json) |
| 运行背景 / 元数据 | [mountain_valley.png](../../assets/backgrounds/frames/expedition/mountain_valley.png) / [landscape.json](../../assets/backgrounds/metadata/expedition/landscape.json) |
| 六种像素配景原图 / 完整提示词 | [scenery.png](../../assets/backgrounds/authoring/source/expedition/scenery.png) / [scenery.prompt.json](../../assets/backgrounds/authoring/source/expedition/scenery.prompt.json)，通过内置 image_gen 生成 |
| 运行配景 / 元数据 | [scenery.png](../../assets/backgrounds/frames/expedition/scenery.png) / [scenery.json](../../assets/backgrounds/metadata/expedition/scenery.json)，192×128，3×2 帧各 64×64，二值透明、近邻采样 |
| 七组独立分层母版 / 提示词 | [分层素材清单](../../assets/backgrounds/authoring/source/expedition/layers/README.md) / [prompts.json](../../assets/backgrounds/authoring/source/expedition/layers/prompts.json) |
| 分层图片、法线、水面与云影遮罩 / 元数据 | `assets/backgrounds/frames/expedition/layers/` / [layers.json](../../assets/backgrounds/metadata/expedition/layers.json) |
| 新增路边细节 / 提示词与元数据 | [roadside/README.md](../../assets/backgrounds/authoring/source/expedition/roadside/README.md) / [prompts.json](../../assets/backgrounds/authoring/source/expedition/roadside/prompts.json) / [roadside.json](../../assets/backgrounds/metadata/expedition/roadside.json) |
| 当前十组远景、岩土与前景 / 提示词与元数据 | [biomes/README.md](../../assets/backgrounds/authoring/source/expedition/biomes/README.md) / [expansion.prompts.json](../../assets/backgrounds/authoring/source/expedition/biomes/expansion.prompts.json) / [biomes.json](../../assets/backgrounds/metadata/expedition/biomes.json) |

```sh
uv run --with pillow python tools/icons/build_expedition_landmarks.py
uv run --with pillow python tools/backgrounds/build_expedition_landscape.py
uv run --with pillow python tools/backgrounds/build_expedition_scenery.py
uv run --with pillow python tools/backgrounds/build_expedition_layers.py
uv run --with pillow python tools/backgrounds/build_expedition_roadside.py
python3 tools/check_asset_layout.py
```

地标编译保留整张透明剪影和分离的小组件，以近邻缩小并保留作者色彩；运行帧二值透明，原始分图保留在 source。普通重建不再使用最大连通块删去木箱、栏杆等细节，也不压缩为固定32色。图集仍登记为静态帧，与原有按钮 SpriteFrames分开。

分层生成器保留原图、现有建筑和配景帧序、像素密度及脚底，另输出材质法线。远山和中景保留透明上轮廓并修复内部孔洞；云影遮罩从云层透明形状生成柔和半影，避免将云影拉成垂直条纹。

加载 API 依据 [Godot ResourceLoader 官方文档](https://docs.godotengine.org/en/stable/classes/class_resourceloader.html)，仅在状态为 `THREAD_LOAD_LOADED` 时读取资源，不在主线程等待未完成的加载。

## 验证与实际画面

```sh
Godot --headless --path . --script tests/ui/test_expedition_redesign.gd
Godot --path . --script tests/ui/test_expedition_redesign.gd
Godot --path . --script tools/ui/capture_expedition_redesign.gd
Godot --headless --path . --script tests/ui/test_expedition_landmarks.gd
Godot --path . --script tests/ui/test_expedition_landmarks.gd
Godot --path . --script tools/ui/capture_expedition_landmarks.gd
Godot --headless --path . --script tests/ui/test_expedition_scroll.gd
Godot --path . --script tests/ui/test_expedition_scroll.gd
Godot --path . --script tools/ui/capture_expedition_scroll.gd
```

独立检查使用内存中的固定队伍与进度，不读写玩家存档。包含真实卡片身份、地图锁定与选择、奖励、减少动态、取消与重试、重复出发保护、完整战场、最小窗口及随机职业造型一致性。原生版本使用真实鼠标输入；headless 版本使用真实键盘焦点与 Space 触发按钮。

截图保存在 `.local/artifacts/expedition-redesign/`：`entry.png`、`preparation.png`、`loading.png`、`battle.png`、`minimum.png`。最小窗口截图记录纵向滚动界面和固定启程操作，不代表内容全部同时展开。

长路线专项覆盖完整真实关卡库、章节解锁、5000 关控件数量、远处定位、末尾追加、乱序 / 无坐标数据、调整窗口尺寸、相机边界、真实左键 / 中键拖动、地标上开始拖动、点击轻微抖动、复用后的 ID、移除按住的关卡、横向触控板和键盘首尾导航。28 项原生长路线检查、18 项 headless 长路线检查、26 项原生鼠标整备检查、25 项 headless 键盘整备检查、20 项出战 / 加载回归以及 1222 项全量检查通过。全 UI 键盘冒烟 538 项在最终运行中保留与改前相同的 12 项失败；一次运行额外出现营地窗口位置断言失败，带诊断重跑未复现。既有退出泄漏仍为 5 CanvasItem / 12 ObjectDB / 1 DummyTexture，未将其算作全 UI 通过。日志位于 `.local/artifacts/scroll-route-*.log`。

较早的地标渲染验收输出保存在 `.local/artifacts/expedition-landmarks/`，包含 `preparation.png`、`map.png`、`compact.png`、`minimum-route.png` 与 `motion/frame-*.png`。动画帧通过原生 Compatibility 渲染器按实际 Shader 时间采样，冻结检查直接比较地图像素；这些检查图片不作为运行资源。

当前低饱和长图预览在 `.local/artifacts/expedition-scroll/`：`preparation.png` 为完整整备界面，`route-start.png` / `route-end.png` 为路线两端，`motion/frame-*.png` 为 96 张原生横移与云雾动画帧，`route-scroll.gif` 为其缩小组合预览。这些截图使用内存中的真实 15 关，不读写玩家存档；5000 关只用于扩展性测试。

## 最小窗口复查

短窗口缩小地标并按脚底和悬浮文字高度计算路线边界，底部固定显示选中关卡、出战人数、调整编队和出征操作。主按钮按关卡进度显示「出征」或「再战」。地图仍可横向拖动，点击与拖动阈值保持不变。

普通窗口只常驻章节标题，拖动与选关说明通过章节标题提示提供，避免在场景内弹出重复文字。

## 光影与场景层次复查（2026-11-11）

本轮原生截图与 100 帧实际窗口录屏在 `.local/artifacts/expedition-depth/`。`region-0.png`、`region-1.png`、`region-2.png` 对应真实三章，`focused.png` 为聚焦反馈，`minimum.png` 为最小窗口，`map-motion.gif` 展示环境、按下反馈与横移视差。录屏使用内存进度；`frozen-a.png` 与 `frozen-b.png` 比较地图像素完全一致，验证减少动态在当前帧停住。

本轮资源目录检查、Godot 导入、1611 项全量检查、34 项原生鼠标地标检查、31 项键盘地标检查、23 项原生整备检查、21 项 headless 长路线检查和 539 项全 UI 键盘冒烟检查均通过。全量检查退出时仍报告资源未释放，导入仍提示 `outputs/sprite_cleanup/` 中旧角色资源与正式角色资源的重复 UID；这些日志分别保存在 `test_runner.log` 与 `import-final.log`，不作为场景 Shader 错误处理。

## 悬浮文字与像素山谷复查（2026-11-12）

本轮用 `sunlit_valley.png` 替换了黄灰色底景，运行纹理仍使用原路径和 UID。常态关卡文字直接悬浮，选中后通过暖色字面、字形投影、像素轮廓受光和地面局部日光强调；路线收细，移除了矩形焦点框与实色名称纸签。第一关至第十五关连续编号，准备、战斗、结算与解锁条件使用同一名称入口。

实际窗口截图、100 帧录屏和日志在 `.local/artifacts/expedition-light-revision/`：`region-0.png` 至 `region-2.png`、`focused.png`、`minimum.png` 和 `map-motion.gif`。`frozen-a.png` / `frozen-b.png` 像素完全一致。原生地标测试新增冻结场景下的焦点边缘像素对比，验证聚焦不画矩形；跨章节编号同时由键盘与鼠标版本覆盖。

资源目录检查、Godot 导入、1611 项全量检查、36 项原生鼠标地标检查、32 项键盘地标检查、23 项原生整备检查、21 项 headless 长路线检查及 539 项全 UI 键盘冒烟检查通过。地标 Shader 改为直接采样内建纹理，headless 回归不再触发 sampler 函数参数编译错误。全量检查退出的资源释放告警和制作输出目录的重复 UID 提示仍保存在 `full-tests.log` 与 `import-final.log`。

## 分层环境与共享光照复查（2026-11-12）

本轮独立生成七组像素素材，搭建五个远近景图片层，加上地表接缝、基础前遮挡、原有配景、八帧落叶与空气层。云移、树冠和草梢风摆、溪流波纹反光、远山空气变化、营火与落叶均由地图时钟驱动；旧地标和角色动画资源保持原样。

实际三章截图、100帧交互录屏与日志位于 `.local/artifacts/expedition-living/`。`map-motion.gif` 为实际窗口录屏，`lighting-response.png` 依次排列正常照明、关闭太阳光、再关闭局部光的固定时刻画面，原始图为 `light-on.png`、`sun-off.png`、`lamps-off.png`。两级光源开关均改变实际渲染像素，地图平均亮度依次为165.88、133.85、132.82。减少动态的 `frozen-a.png` / `frozen-b.png` 完全相同。

目录检查、Godot导入、1611项全量检查、39项原生鼠标地标检查、35项键盘地标检查、23项原生整备检查、21项headless长路线检查和539项全UI键盘冒烟检查通过。全量检查退出的资源释放告警和旧制作输出的重复UID提示仍保留在日志中。

```sh
Godot --path . --script tools/ui/record_expedition_environment.gd
```

## 对齐营地的素材重制（2026-11-12）

直接参考现有营地兵舍、本阵Lv.11和枫树，分别生成15张新地标、6张路边物件，另细化溪岸1张，共22张原图。图集和生成器保留原图材料色彩、细线轮廓及分离的小组件，普通窗口地标显示96逻辑像素；旧原图及哈希保存在 `archive/ui/expedition_landmarks_before_camp_20261112/`，原有图片路径和导入UID保留。

远山、树木复用营地9种原动画，前后景逐张保留宽高比。移除大块独立地表底片，改用连续草地、小径、苔石和花草衔接建筑；远景采用自然地貌，避免远处城楼与关卡屋顶形成相同轮廓。悬浮文字和连续关卡编号保持原样。营地主界面的素材与动画状态不改动。

当前原生截图、素材细节表、100帧动图和验证日志位于 `.local/artifacts/expedition-camp-craft/`。`region-0.png` 至 `region-2.png` 为真实三章，`landmark-detail.png` 为当前192像素地标图集，`map-motion.gif` 为实际窗口录屏。全画面冻结像素比较通过；定时切换太阳和局部光时平均亮度依次为171.55、155.49、154.89。重排只在帧真正改变时更新纹理，修复了中景树木临时跳回首帧的现象。
