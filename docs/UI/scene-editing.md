# 在 Godot 编辑器中调整界面

打开 `scenes/main.tscn`，展开 `GameView`，或直接打开下列子场景。固定控件已经保存在场景文件中；运行时脚本不再重新创建这些控件。

| 场景 | 用途 |
| --- | --- |
| `scenes/ui/game_view.tscn` | 组合营地、悬浮窗、管理窗口和确认窗口 |
| `scenes/ui/camp_dock.tscn` | 营地条、资源显示、建筑入口、侧边按钮 |
| `scenes/ui/floating_status.tscn` | 悬浮窗 |
| `scenes/ui/management_panel.tscn` | 管理窗口边框、标题、横向标签、页面实例 |
| `scenes/ui/pages/roster_page.tscn` | 成员列表和详情布局 |
| `scenes/ui/pages/forge_page.tscn` | 装备列表和详情布局 |
| `scenes/ui/pages/camp_page.tscn` | 营地产出和扩建 |
| `scenes/ui/pages/pvp_page.tscn` | 对战占位页面 |
| `scenes/ui/pages/settings_page.tscn` | 设置页面 |
| `scenes/ui/pages/expedition_page.tscn` | 远征地图与图鉴切换 |
| `scenes/ui/expedition_preparation.tscn` | 地图、关卡/队伍选择、出发按钮 |
| `scenes/ui/enemy_gallery.tscn` | 人类、怪物、灵宠图鉴布局 |
| `scenes/ui/confirmation_dialog.tscn` | 通用确认弹窗 |

## 调整布局

营地设计画布固定为 **1280×160（8:1）**，定义在 `window_layout.gd::DOCK_CANVAS`。正常营地窗口按这个比例贴底显示，设置中的大小选项只做等比缩放。项目和运行时窗口使用 `keep` 保持宽高比；编辑器内嵌运行窗口比例不匹配时会留空边，不拉伸画面。修改设计比例时同步更新 `project.godot` 的 viewport 宽高。

- 营地入口使用原生 anchors / offsets 定位，可以在 2D 编辑器拖动或在 Inspector 修改。运行时只更新地面基线和装饰绘制，不重置建筑的位置。
- 管理页面主要使用 Container 排版。调整子节点顺序、Custom Minimum Size、Size Flags，以及容器的 Separation / Margin；Container 的子节点位置由容器计算，不能通过拖动固定位置。
- 小窗口仍会切换详情区方向、卡片列数、列表宽度和导航标签高度。这些响应规则在 `game_view.gd::_adapt_layout()` 和 `expedition_page.gd::_arrange()`，窗口尺寸和缩放在 `window_mode.gd` / `window_layout.gd`。
- 资源数值、成员名称、按钮可用状态等由数据刷新；静态布局和说明文字在场景中编辑。

## 替换素材

打开 `camp_dock.tscn`，选中 Roster / Forge / Camp / Pvp 建筑节点：

- `Artwork`：拖入一张 Texture2D，替换整个建筑组；清空后恢复 `Pieces` 组合。
- `Pieces`：每项依次为纹理、设计坐标中的地面锚点、最大绘制尺寸。
- `Caption`：入口名称。

Scenery / ForegroundScenery 使用 `scenes/camp_scenery.tscn`，纹理在 Inspector 导出属性中。建筑和景物脚本启用了 `@tool`，编辑器可以预览。普通按钮图标直接修改 Icon，TextureRect 修改 Texture。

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
