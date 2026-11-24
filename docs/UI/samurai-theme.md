# 日本武士风统一主题

正式游戏的远征、旅团、营地、对战入口、设置、图鉴、确认弹窗与悬浮窗都使用 `assets/ui/game_theme.tres`。新版以纸色底面、墨色正文、朱红主操作、旧金边框和武士图标为基础。页面切换不再替换窗口主题。

- 全局控件、字体、按钮交互、输入框、下拉菜单、滚动条和提示框：`assets/ui/game_theme.tres`。
- 公共边框、纸面、进度条与紧凑按钮：`assets/ui/samurai/`。设置开关的状态图同样在此目录。
- 运行时文本与提示的语义颜色：`scripts/views/ui_theme.gd`。动态面板使用相同的纸色与文字颜色。
- 角色图鉴、旅团继续沿用纸色卡片与程序生成的山水舞台。历史 `assets/ui/dark/` 和 `assets/ui/codex/theme.tres` 仍保留；正式页面共享全局主题，个别共用组件仍复用 `assets/ui/codex/` 中的纸面/舞台 StyleBox。
- 营地建筑入口使用 `FacilityButton`，所有交互状态的底板与边框均透明，背景场景可完整透出；建筑与自绘牌匾保持显示。
- 新按钮使用 `PrimaryButton`、`QuietButton` 或 `UtilityButton` 等语义样式，避免在场景中重新覆盖旧暗色背景。

全界面预览：`docs/UI/samurai-theme-preview.png`。

重新截图（使用独立测试存档，不读取玩家存档）：

```sh
Godot --path . --script tools/ui/preview_samurai_theme.gd -- --smoke-test
```

界面冒烟检查覆盖页面切换、图鉴返回、弹窗与悬浮窗的共享主题，以及窗口缩放后的按钮可达性。

## 边框与镶饰

窗口、纸面、按钮和输入框共用 `scripts/views/samurai_style_box.gd`。它是可缩放的原生 StyleBox 绘制资源，不新增覆盖控件，也不拦截鼠标。

- 窗口：3px 微切角、单层低对比 1px 细线，与离线收益保持一致。
- 内容纸面：低对比细线与柔和顶部受光，不重复叠加角钉或装订装饰。
- 普通与主按钮：小切角、浅浮雕边线及角钉；朱红主按钮用旧金收边。
- 输入框和小按钮：简化装饰，避免压住文字、光标与图标；聚焦状态显示朱红轮廓。
- 角色卡单独使用浮纸 Shader、柔和阴影与视觉抬升；不用公共按钮边框表达选中，见 [旅团整备](roster-preparation.md)。
- `FacilityButton` 仍使用 `StyleBoxEmpty`，营地建筑正常、悬停、按下、聚焦及禁用状态均透明。

各资源保留现有内容边距，适配窗口尺寸与 DPI。动态面板通过 `UI.ornament()` 使用同一套绘制规则；主题重建工具也会保留这套镶饰。

实际界面细节见 `docs/UI/samurai-ornament-detail.png`；全界面缩略图仍由 `tools/ui/preview_samurai_theme.gd` 生成。

操作动效、减少动态效果、帧率策略与录屏见 [动效规范](motion.md)。

## 当前材质与截图

公共纸面由 `ui_surface_effects.gd` 与 `paper_surface.gdshader` 叠加材质；角色卡使用独立的 `floating_card_stock.gdshader` 与 `floating_card_shadow.gdshader`。营地的材质入口见 [界面导航](README.md)。

本文列出的镶饰预览记录主题设计过程，早期截图中的控件边框与卡片选中效果不代表当前旅团页。当前布局及重新预览方式见 [旅团整备](roster-preparation.md)。
