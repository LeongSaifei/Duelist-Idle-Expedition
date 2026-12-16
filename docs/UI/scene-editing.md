<!-- doc-meta: kind=runbook status=active -->
# 在 Godot 编辑器中调整界面

[界面文档](README.md) · [场景导航](../../scenes/README.md) · [设计理念与视觉规范](design-principles.md)

打开 `scenes/main.tscn`，展开 `GameView`，或直接打开下列子场景。主要固定控件保存在场景文件中；角色卡片、整备信息栏、属性分组与部分装饰由脚本在运行时创建或重排。编辑器预览与最终运行布局可能不同，尤其需要结合 `roster_page.gd` 查看。

| 场景 | 用途 |
| --- | --- |
| `scenes/ui/game_view.tscn` | 组合营地、悬浮窗、管理窗口和确认窗口 |
| `scenes/camp/camp_dock.tscn` | 营地条、资源显示、建筑入口、侧边按钮 |
| `scenes/camp/camp_scenery.tscn` | 天空、远景、树木、地面和灯笼 |
| `scenes/camp/camp_foreground.tscn` | 前景花丛、草、落叶和石头 |
| `scenes/ui/windows/floating_status.tscn` | 悬浮窗 |
| `scenes/ui/windows/management_panel.tscn` | 无顶栏管理窗口壳（`1120 × 700`）、顶沿隐形拖带、角部悬停收合钮与页面实例 |
| `scenes/ui/pages/residence_page.tscn` | 居所多楼层町家大厅容器（旧版人物/怪物切签已隐藏，怪物与人物图鉴迁至独立 `CodexPage`） |
| `scenes/ui/pages/roster_page.tscn` | 居所人物整备：多楼层町家大厅、名录、编队、招募/修习与装备强化 |
| `scenes/ui/pages/camp_page.tscn` | 本阵庭院与五厅室内（主殿、库房、招贤馆、茶亭、商铺） |
| `scenes/ui/pages/pvp_page.tscn` | 案头演武对阵沙盘（左侧真实 5 席战阵预览，联机对战尚未开放） |
| `scenes/ui/pages/settings_page.tscn` | 像素书斋案台与五卷对开手记设置页 |
| `scenes/ui/pages/almanac_page.tscn` | 独立历书与月历/每日账本页面（第 7 页） |
| `scenes/ui/pages/expedition_page.tscn` | 远征沙盘绘卷与出征准备 |
| `scenes/ui/components/expedition_preparation.tscn` | 地图、关卡/队伍选择、出发按钮 |
| `scenes/ui/windows/confirmation_dialog.tscn` | 手抄和纸无框确认弹窗（`scripts/views/shared/widgets/confirmation_dialog.gd`） |
| `scenes/ui/components/offline_receipt.tscn` | 离线收益「归营围炉」活态明信片、资源卡、时长与入账状态 |

目录总览与预览 / 调试工具入口见 [场景导航](../../scenes/README.md)。

## 调整布局

营地设计画布固定为 **1280×160（8:1）**，定义在 `window_layout.gd::DOCK_CANVAS`。正常营地窗口按这个比例贴底显示，设置中的大小选项只做等比缩放。所有管理页面统一锁定为唯一固定画布尺寸 **`1120 × 700`**（`window_layout.gd::MANAGEMENT_SIZE` / `MAP_SIZE`，管理窗口 `unresizable = true`），小屏显示器整体等比缩放画布而不重排布局，不再新增 `760×300` 等窄窗口重排分支（见 [设计理念与视觉规范](design-principles.md)）。修改设计比例时同步更新 `project.godot` 的 viewport 宽高。

- 营地条每半秒核对实际窗口大小。若系统把它缩回启动尺寸，按屏幕工作区和玩家设置恢复。最小化、隐藏和小悬浮窗不触发此修正。
- 营地入口使用原生 anchors / offsets 定位，可以在 2D 编辑器拖动或在 Inspector 修改。每栋建筑贴图、影子和牌匾都是原生子节点；运行时按入口宽度和地面基线排列程序化建筑，刷新和缩放会保留运行中相对于计算位置的手工偏移。桌面营地条上的活态像素小人由 `scripts/views/camp/courtyard/camp_villagers.gd` 按昼夜与天气程序化生成并响应环境。
- 管理页面主要使用 Container 与全幅自绘舞台组合排版。调整子节点顺序、Custom Minimum Size、Size Flags，以及容器的 Separation / Margin；Container 的子节点位置由容器计算，不能通过拖动固定位置。
- 管理窗口采用无顶栏纯净壳，所有页面自顶边全幅通铺，依靠顶沿透明拖带拖动、桌面主条或快捷键 `1–9` / `0`（商铺）/ `B`（行囊）切页、`Esc` 或右上角悬停浮现的 `CloseWindow` 关闭。窗口尺寸和缩放逻辑集中在 `window_mode.gd` / `window_layout.gd`。
- 资源数值、成员名称、按钮可用状态等由数据刷新；静态布局和说明文字在场景中编辑。

## 替换素材

打开 `scenes/camp/camp_dock.tscn`，展开 Roster / Forge / Camp / Achievements / Pvp：

- 每张建筑贴图都是独立 `TextureRect`（如 `Roster/Inn`、`Achievements/GoldenPavilion`），初始运行位置和尺寸由 `camp_dock.gd` 的 `_arrange_headquarters()` 计算。
- 建筑组本身是透明 Button，负责点击入口。移动整个组会带着子节点移动；移动单张贴图只改变该素材，点击范围由外层 Button 决定，需要时一起调整外层范围。
- 程序化建筑随营火等级更新贴图，建筑生成入口为 `camp_dock.gd::set_headquarters_level()`。`Expand Mode = Ignore Size`，所以替换素材不会自动撑大建筑或覆盖手工位置。
- 影子是贴图下的 `SoftShadow` / `ContactShadow` 节点，随该贴图移动。牌匾是独立 `Plaque`，可拖动；文字修改 `Plaque/Content/Caption` 的 Text，图标修改 `Plaque/Content/Icon` 的 Texture。
- Scenery 和 ForegroundScenery 实例已开启 Editable Children。展开后可直接移动 `CherryTree01`、`MapleTree01`、`Flowers01` 等元素；也可以打开对应源场景修改所有实例的默认布局。
- 不要在 Remote 场景树里编辑永久布局；请在 Local 场景树修改并保存 `.tscn`。固定画布为 1280×160，运行窗口整体等比缩放。

前景节点通过 `decoration` 元数据指定类型。`camp_scenery.gd` 在场景加载时调用 `camp_decoration_art.gd` 生成像素动画，位置仍由场景节点决定。`camp_texture_motion.gd` 控制动画暂停和恢复。所有装饰节点的 Mouse Filter 都是 Ignore，不遮挡建筑入口。移动、重命名时保留 `camp_artwork`、`facility_ref`、`dock_nav` 等 Metadata，动画与交互就能继续定位。

字体角色与字重说明见 [字体规范](design-principles.md#字体)。公共主题是 `assets/ui/game_theme.tres`，公共边框与纸面样式在 `assets/ui/controls/`，图标图片在 `assets/icons/`；场景中的 Theme Overrides 可以覆盖公共主题。

## 脚本与动态内容

`scripts/main.gd` 组合控制器并更新已有 GameView。`game_view.gd` 绑定场景节点和跨页导航，各页通过 `present_snapshot()` 更新控件，居所负责成员卡片和天赋面板；`monster_page.gd` 动态填充怪物卡片和属性；`expedition_map.gd` 动态填充模块提供的关卡标记。

`scene_bindings.gd` 通过节点 Metadata 的 `game_ref`、`game_page`、`dock_ref`、`dock_nav`、`floating_ref`、`expedition_ref`、`gallery_ref` 建立语义引用。移动或重命名这些控件时保留对应 Metadata。`game_action` 保存少量固定按钮的回调方法和参数。当前主题见 [统一主题](design-principles.md#主题与控件)，整备页的布局和卡片说明见 [旅团整备](README.md#居所)。GameView 的组合根、原生窗口和 ExpeditionPreparation 等直接引用的组件节点名称应保留。

编辑组件本身时优先打开它的源场景；在父场景中修改实例需要启用 Editable Children，并注意这是该实例的覆盖。

## 验证

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/test_runner.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --smoke-test --keyboard-smoke
```

场景回归检查覆盖固定节点在进入场景树前存在、修改文字和重排节点后绑定仍有效、不会重复创建固定控件，以及调整窗口大小后保留建筑的编辑位置。完整流程使用隔离存档。键盘模式检查真实焦点和键盘输入，不代表原生鼠标命中验证；验收命令与失败报告的记录方式见 [检查与验收](../development/testing.md)，不把无窗口测试当成桌面行为通过证明。

## 武者名录与图鉴的共用组件

两页继承 `scenes/ui/components/character_browser.tscn`，脚本分别继承 `CharacterBrowser`（`scripts/views/shared/characters/character_browser.gd`）。布局、播放和响应式规则集中维护，不要在页面中另建同类控件。

| 共用场景 | 职责与扩展点 |
| --- | --- |
| `character_index.tscn` | 搜索、数量、卡片网格、滚动与空状态；Header / Filters 容器接收页面专属分类控件 |
| `character_portrait.tscn` | 标题、程序山水背景、等比像素预览、动作、重播、暂停、倍速与翻页；Extras 接收页面专属按钮 |
| `character_journal.tscn` | 可滚动资料与固定底部操作区；Content 接收属性/技能/本传，Actions 保留给页面专属操作；旅团不再放上下阵按钮 |

`monster_page.gd` 提供怪物封面、战斗数值和招式介绍；`roster_page.gd` 提供名录特化配置与出阵成员快捷选择，`residence_page.gd` 消费养成快照并刷新自身名册与详情，`GameController` 执行招募、升级、编队和装备命令。共用组件通过信号报告选择，不直接修改游戏模型。

在上述共用子场景中调整间距、舞台和播放器会同时作用于两页。页面专属内容在各自继承场景中编辑。名录的 `game_ref` 绑定保存在场景中，进入场景树前即可读取。两页继承统一主题 `assets/ui/game_theme.tres`，主操作采用朱印色；旅团卡片使用独立浮纸材质，未实装状态由数据与提示表达。

## 旅团整备的信息架构

整备页当前为：左侧插画名录，中间上半区信息栏与动画、下半区横排上阵卡片，右侧属性、战技和培养操作。上下阵通过拖放即时执行，没有右侧上下阵按钮和二次确认。窗口大小变化时保持上阵栏位于展示区下方。

完整行为、运行时节点重排、动画比例与文件职责统一维护在 [旅团整备](README.md#居所)。旅团与图鉴通过 `roles("Humans")` 读取正式图录的全部人类本体，排除附属效果；只有 `hero.visual_id` 已绑定的玩法成员开放招募和培养，不另建素材白名单。
