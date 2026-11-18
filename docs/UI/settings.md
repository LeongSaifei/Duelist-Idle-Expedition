# 设置页面

设置使用与居所一致的紧凑窗口标题、暖纸底色、墨色文字、少量朱红选中和主操作。标题栏只保留标题与关闭入口，不重复显示营地等级或帮助按钮；关闭按钮使用 32×32 点击区域和 16px 图标。所有选项由正式场景编排，不新增图片或字体，不提供未接入的声音、画质或账户占位功能。

## 分类与操作

- 显示与体验：营地尺寸、管理窗口置顶、减少动态效果、恢复窗口布局及收为小悬浮窗。更改立即应用，偏好继续由现有 PreferencesStore 独立保存。
- 旅团档案：实际保存状态、立即保存、保存并退出、备份可用性与恢复，以及开始新旅团。原来的新旅团与开发测试重置按钮合并为一个入口，仍经过既有确认、独立备份和控制器命令。经济测试开启时明确显示暂停保存，避免误报自动保存。
- 操作指南：1～6 导航、战斗滚轮缩放、中键拖动、F 聚焦及通用窗口操作。不虚构未接入的快捷键。
- 高级选项（默认折叠）→ 开发工具：经济测试、账单目录、残留补给清理及实际收支摘要。默认隐藏开发工具目录，展开高级选项后可进入；深链接会自动展开。此页保留原有数据与命令绑定。

宽窗口显示左侧目录，内容独立滚动；可用宽度小于 820 逻辑像素时目录改为顶部横排。高度不足 300 时隐藏重复分区标题和辅助说明，保留实际选项与操作，避免放大标题挤占窗口。每个分区保持自己的滚动位置，切换和快照更新不重建控件。

## 文件与绑定

| 文件 | 职责 |
| --- | --- |
| `scenes/ui/pages/settings_page.tscn` | 四组正式控件、默认文案、图标、game_ref / game_action 绑定 |
| `scripts/views/settings_page.gd` | 分类切换、选中样式、宽窄布局及 reveal_control 深链接 |
| `scripts/views/game_view.gd` | 偏好应用、保存反馈、备份可用性、经济状态与既有命令连接 |
| `scripts/services/preferences_store.gd` | 保持原有显示偏好存储，独立于旅团存档 |

场景已有 UiScale、Pinned、Motion、ResetWindows、SetCompactButton、EmitSaveButton、ConfirmNewGameButton、RequestQuitButton 等控件身份保留。开发和进度动作不再由 GameView 运行时另造一套控件；新场景中每个命令只连接一次。

## 验证

```sh
Godot --path . --script tests/ui/test_settings_redesign.gd
Godot --headless --path . --script tests/ui/test_settings_redesign.gd
Godot --headless --path . --script tests/test_runner.gd
Godot --path . -- --smoke-test --keyboard-smoke
```

专项测试使用隔离内存模型，不读取或修改玩家存档。原生模式检查实际按钮点击、导航、窗口适配与菜单打开；下拉选项使用既有 OptionButton 选择信号验证分发，不声称覆盖系统弹出菜单的物理点击。无窗口模式使用键盘事件检查控件绑定与几何。保存、退出、重置、恢复、经济操作只记录意图，避免测试本身改动玩家进度。

设置开关在图形旁同时显示「已开启 / 已关闭」，开启文字用灰绿强调；分隔线降低对比。窄窗口仍保留高级选项展开入口。
