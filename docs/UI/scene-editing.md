# 在 Godot 编辑器中调整界面

打开 `scenes/main.tscn`，展开 `GameView`，或直接打开下列子场景。固定控件已经保存在场景文件中；运行时脚本不再重新创建这些控件。

| 场景 | 用途 |
| --- | --- |
| `scenes/ui/game_view.tscn` | 组合营地、悬浮窗、管理窗口和确认窗口 |
| `scenes/camp/camp_dock.tscn` | 营地条、资源显示、建筑入口、侧边按钮 |
| `scenes/camp/camp_scenery.tscn` | 天空、远景、树木、地面和灯笼 |
| `scenes/camp/camp_foreground.tscn` | 前景花丛、草、落叶和石头 |
| `scenes/ui/windows/floating_status.tscn` | 悬浮窗 |
| `scenes/ui/windows/management_panel.tscn` | 管理窗口边框、标题、横向标签、页面实例 |
| `scenes/ui/pages/roster_page.tscn` | 统一旅团整备：名录、出阵成员、属性、招募/升级与兵装强化 |
| `scenes/ui/pages/camp_page.tscn` | 营地产出和扩建 |
| `scenes/ui/pages/pvp_page.tscn` | 对战占位页面 |
| `scenes/ui/pages/settings_page.tscn` | 设置页面 |
| `scenes/ui/pages/expedition_page.tscn` | 远征地图与图鉴切换 |
| `scenes/ui/components/expedition_preparation.tscn` | 地图、关卡/队伍选择、出发按钮 |
| `scenes/ui/components/enemy_gallery.tscn` | 人类、怪物、灵宠图鉴布局 |
| `scenes/ui/windows/confirmation_dialog.tscn` | 通用确认弹窗 |

目录总览与预览 / 调试工具入口见 [场景导航](../../scenes/README.md)。

## 调整布局

营地设计画布固定为 **1280×160（8:1）**，定义在 `window_layout.gd::DOCK_CANVAS`。正常营地窗口按这个比例贴底显示，设置中的大小选项只做等比缩放。项目和运行时窗口使用 `keep` 保持宽高比；编辑器内嵌运行窗口比例不匹配时会留空边，不拉伸画面。修改设计比例时同步更新 `project.godot` 的 viewport 宽高。

- 营地入口使用原生 anchors / offsets 定位，可以在 2D 编辑器拖动或在 Inspector 修改。每栋建筑贴图、影子和牌匾都是原生子节点；运行时不计算地面基线，不覆盖任何素材节点的 Transform。
- 管理页面主要使用 Container 排版。调整子节点顺序、Custom Minimum Size、Size Flags，以及容器的 Separation / Margin；Container 的子节点位置由容器计算，不能通过拖动固定位置。
- 小窗口仍会切换详情区方向、卡片列数、列表宽度和导航标签高度。这些响应规则在 `character_browser.gd::adapt_layout()`、`game_view.gd::_adapt_layout()` 和 `expedition_page.gd::_arrange()`，窗口尺寸和缩放在 `window_mode.gd` / `window_layout.gd`。
- 资源数值、成员名称、按钮可用状态等由数据刷新；静态布局和说明文字在场景中编辑。

## 替换素材

打开 `scenes/camp/camp_dock.tscn`，展开 Roster / Forge / Camp / Achievements / Pvp：

- 每张建筑贴图都是独立 `TextureRect`（如 `Roster/Inn`、`Achievements/GoldenPavilion`），可在 2D 编辑器选中拖动，或在 Inspector 的 Layout / Transform 修改位置和尺寸。
- 建筑组本身是透明 Button，负责点击入口。移动整个组会带着子节点移动；移动单张贴图只改变该素材，点击范围由外层 Button 决定，需要时一起调整外层范围。
- 贴图的 Texture 指向现有透明背景动画资源，替换 Texture 即可换素材。`Expand Mode = Ignore Size`，所以替换素材不会自动撑大建筑或覆盖手工位置。
- 影子是贴图下的 `SoftShadow` / `ContactShadow` 节点，随该贴图移动。牌匾是独立 `Plaque`，可拖动；文字修改 `Plaque/Caption` 的 Text，图标修改 `Plaque/Icon` 的 Texture。
- Scenery 和 ForegroundScenery 实例已开启 Editable Children。展开后可直接移动 `CherryTree01`、`PlumTree01`、`Flowers01` 等元素；也可以打开对应源场景修改所有实例的默认布局。
- 不要在 Remote 场景树里编辑永久布局；请在 Local 场景树修改并保存 `.tscn`。固定画布为 1280×160，运行窗口整体等比缩放。

景物不再通过 `_draw()`、`pieces` 数组或坐标生成器绘制。`camp_facility.gd` 只负责牌匾交互状态，`camp_scenery.gd` 与 `camp_texture_motion.gd` 只处理动画暂停/恢复。所有装饰节点的 Mouse Filter 都是 Ignore，不遮挡建筑入口。移动、重命名时保留 `camp_artwork`、`facility_ref`、`dock_nav` 等 Metadata，动画与交互就能继续定位。

字体角色与字重说明见 [字体规范](typography.md)。公共主题是 `assets/ui/game_theme.tres`，像素边框和图标资源在 `assets/ui/skin/`；场景中的 Theme Overrides 可以覆盖公共主题。

## 脚本与动态内容

`scripts/main.gd` 组合控制器并更新已有 GameView。`game_view.gd` 绑定场景节点、连接交互、投影数据，动态填充成员卡片；`enemy_gallery.gd` 动态填充敌人卡片和属性；`expedition_map.gd` 动态填充模块提供的关卡标记。

`scene_bindings.gd` 通过节点 Metadata 的 `game_ref`、`game_page`、`dock_ref`、`dock_nav`、`floating_ref`、`expedition_ref`、`gallery_ref` 建立语义引用。移动或重命名这些控件时保留对应 Metadata。`game_action` 保存少量固定按钮的回调方法和参数。日式暗黑主题、交互与素材说明见 [dark-art-direction.md](dark-art-direction.md)。GameView 的组合根、原生窗口和 ExpeditionPreparation 等直接引用的组件节点名称应保留。

编辑组件本身时优先打开它的源场景；在父场景中修改实例需要启用 Editable Children，并注意这是该实例的覆盖。

## 验证

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/test_runner.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -- --smoke-test --keyboard-smoke
```

场景回归检查覆盖固定节点在进入场景树前存在、修改文字和重排节点后绑定仍有效、不会重复创建固定控件，以及调整窗口大小后保留建筑的编辑位置。完整流程使用隔离存档。键盘模式检查真实焦点和键盘输入，不代表原生鼠标命中验证；当前无窗口模式的鼠标测试在迁移前后均有相同的 57 项失败。

## 武者名录与图鉴的共用组件

两页继承 `scenes/ui/components/character_browser.tscn`，脚本分别继承 `CharacterBrowser`（`scripts/views/character_browser.gd`）。布局、播放和响应式规则集中维护，不要在页面中另建同类控件。

| 共用场景 | 职责与扩展点 |
| --- | --- |
| `character_index.tscn` | 搜索、数量、卡片网格、滚动与空状态；Header / Filters 容器接收页面专属分类控件 |
| `character_portrait.tscn` | 标题、纸纹鸟居舞台、等比像素预览、动作、重播、暂停、倍速与翻页；Extras 接收页面专属按钮 |
| `character_journal.tscn` | 可滚动资料与固定底部操作区；Content 接收属性/技能/本传，Actions 接收固定的上阵按钮 |

`enemy_gallery.gd` 提供图鉴分类、条目和技能演示；`roster_page.gd` 提供名录特化配置与出阵成员快捷选择，`GameView` 投影养成状态，`GameController` 执行招募、升级、编队和装备命令。共用组件通过信号报告选择，不直接修改游戏模型。

在上述共用子场景中调整间距、舞台和播放器会同时作用于两页。页面专属内容在各自继承场景中编辑。名录的 `game_ref` 绑定保存在场景中，进入场景树前即可读取。两页使用同一绘卷主题 `assets/ui/codex/theme.tres`，主操作采用朱印色，未解锁仅灰化立绘。

## 旅团整备的信息架构

![统一旅团整备：出阵、成长与兵装](roster-preparation.png)

不再维护独立锻造页，也不再用四个顶部标签展示相同名录。左侧只有一份武者列表，搜索框下的筛选提供“全部武者 / 已加入旅团 / 待招募”；出阵成员由 `party_lineup.tscn` 显示为快捷按钮，点击后选中对应已拥有武者。卡片同时显示等级与出阵标记。

右侧先显示属性和固有战技，随后是修习与兵装。两项培养操作复用 `growth_action.tscn`（标题、下级收益、不可用原因、操作按钮）。未拥有角色只显示招募，未实装素材不提供培养数值；兵装只对已拥有角色开放。上阵/撤下按钮固定在右侧底部，仍经过原有确认流程。

营地 `nav.forge` 保留为旧调用方的兼容入口，重定向到同一旅团页并定位强化按钮；不再生成第二套卡片、动画播放器或管理页面。强化成本来自模型快照，显示角色对应材料与金币，不按木材写死。快捷键为 1—6（远征、旅团、营地、竞技场、设置、成就）。

旅团名录与图鉴共用 `gallery_catalog.json` 的完整人类目录（当前 33 人），通过 `roles("Humans")` 自动排除投射物等独立特效。`hero.visual_id` 只绑定已设计的养成成员；新增素材可搜索、选中和播放动画，未绑定数据时显示“未实装”。以后新增武者只需更新完整目录，不再另维护旅团的素材白名单。
