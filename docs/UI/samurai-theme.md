# 日本武士风统一主题

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [动效规范](motion.md)

正式游戏的远征、居所、本阵、对战沙盘、设置、功绩阁、营地历书、确认弹窗与悬浮窗都使用 `assets/ui/game_theme.tres`。当前主题遵循 [界面设计理念与视觉规范](design-principles.md)，以暖米和纸明度阶梯、胡桃/杉木质感、深墨褐文字、朱泥漆印主操作和无描边材质光影为基础。页面切换不再替换窗口主题。

- 全局控件、双字族、五级按钮、内凹输入框、下拉菜单、木栓开关、无描边滑块与滚动条：`assets/ui/game_theme.tres`（由 `tools/ui/build_codex_theme.gd` 重建并保留既有 UID）。
- 公共纸面、进度槽、无描边木栓开关（`switch_on/off.svg`）、木珠滑块（`slider_grabber*.svg`）、无缝材质贴图（`textures/`）及室内像素图集（`camp/`、`residence/`）：`assets/ui/samurai/`。
- 运行时色彩与材质 Token：`scripts/views/ui_theme.gd`（唯一真相源，包含五阶和纸、三阶木构、墨色与矿彩语义色）。
- 历史 `assets/ui/dark/`、`assets/ui/skin/`、旧图鉴样式 `assets/ui/codex/{frame,theme}.tres` 及旧武士样式 `assets/ui/samurai/{paper_18,utility_*}.tres` 已归档至 `archive/ui/legacy_styles_20261127/`；正式页面共享全局主题，个别共用组件复用 `assets/ui/codex/{index,paper,stage}.tres` 与 `chevron.svg`。
- 营地建筑入口使用 `FacilityButton`（`StyleBoxEmpty`），所有交互状态的底板与边框均透明，背景场景完整透出；建筑与自绘牌匾保持显示。
- 按钮按五级语义选用：`PrimaryButton`（朱泥漆印）、`Button`（和纸札）、`QuietButton` / `UtilityButton`（常态透明无底墨钮）、`TabButton`（暖纸轻抬 + 2.5px 朱砂激活边线）与 `DangerButton`（柔朱警示札），禁止在业务页面私造内联样式覆盖。

重新截图（使用独立测试存档，不读取玩家存档）：

```sh
Godot --path . --script tools/ui/preview_samurai_theme.gd -- --smoke-test
```

## 无描边材质与光影层次

窗口、抽屉、纸面、按钮和输入框共用 `scripts/views/samurai_style_box.gd`。它是可缩放的原生 StyleBox 绘制资源，不新增覆盖控件，也不拦截鼠标。

- **零外描边纪律**：所有抬起面与内凹槽统一 `border_width = 0`，不再绘制 1px/2px 外轮廓框、双线内框、四角铆钉或卡片顶粗条（仅保留键盘导航时的无障碍焦点环）。
- **抬起材质（窗口 / 抽屉 / 卡片 / 按钮）**：通过多层柔和环境光遮蔽（AO）投影、自上而下方向漫射渐变、和纸/木纹肌理、1px 顶部受光高光与底边厚度暗部呈现物理厚度；按钮按下时物理沉降 `1.5px` 并呈现顶部内凹压暗阴影。
- **内凹托槽（输入框 / 库房格 / 规模格 / 进度槽 / 滚动轨）**：通过明度沉降、顶部 2 阶内凹暗影与底边微弱反光自然区隔；`LineEdit` 聚焦态在底边绘制 `2px` 朱墨书写线。
- **卡片与设施**：名录与绘马卡片由各自表现组件与 Shader 控制物理悬浮/轻摆；`FacilityButton` 始终透明。

操作动效、和风微音效、减少动态效果、帧率策略见 [动效规范](motion.md)。

## 当前材质与历史截图

公共纸面由 `ui_surface_effects.gd` 与 `paper_surface.gdshader` 叠加材质，并实时读取营地 `camp_daylight` 与 `camp_precipitation` 全局参数穿透色温；角色卡使用独立的 `floating_card_stock.gdshader` 与 `floating_card_shadow.gdshader`；各室内场景另有 `residence_interior`、`storehouse_interior`、`recruit_teahouse`、`settings_desk`、`almanac_book` 专属着色器。营地与界面材质入口见 [界面导航](README.md)。

早期切角细线与铆钉阶段的预览图（`samurai-theme-preview.png` 与 `samurai-ornament-detail.png`）已归档至 `archive/ui/legacy_doc_previews_20261127/`；当前规范以 [设计理念与视觉规范](design-principles.md) 和实机运行画面为准。
