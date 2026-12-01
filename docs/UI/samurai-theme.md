<!-- doc-meta: kind=spec status=active -->
# 默认主题与共享样式

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [动效规范](motion.md)

`project.godot` 将 `assets/ui/game_theme.tres` 注册为游戏的默认主题。它提供双轨字体、五级按钮、输入框、菜单、木栓开关、滑块、滚动条和深漆浮注。子界面在各自组件或场景内配置外观，并在对应专题记录样式入口和验收状态。

- **运行时共享入口**由 `scripts/views/shared/widgets/ui_theme.gd` 提供。设置、居所和锻造坊等直接引用 `INK`、`MUTED`、`SEAL`，本阵木牌调用 `UI.padded_ornament()` 并传入自己的色值。图鉴卡片使用 `PAPER_BASE`。
- **默认配色**由 `tools/ui/generators/build_codex_theme.gd` 写入主题。生成脚本引用 `INK`、`MUTED`、`FAINT`、`IVORY` 等常量，同时直接定义普通按钮的和纸底色、悬停底色和木色。调整默认外观前，先确认取值入口。
- **共享素材**见 `assets/ui/controls/`，包括木栓和木珠滑块；共享纸纹在 `assets/ui/textures/`，室内图由各场景维护。部分组件复用 `assets/ui/journal/{index,paper,stage}.tres` 与 `assets/ui/controls/chevron.svg`。旧主题与样式见 `archive/ui/legacy_styles_20261127/`。
- **美术参考**可用和纸色阶 `#faf4e6`、`#f2ead7`、`#ebe2cc`、`#e2d7be`、`#d5c7aa` 和木构色阶 `#8b6b49`、`#5e4530`、`#3b2b1e`。专题文档记录子界面的实际配色和使用位置。

修改生成脚本使用的默认样式后，从仓库根目录重建主题（保留现有 UID）：

```sh
Godot --headless --path . --script tools/ui/generators/build_codex_theme.gd
```

重新截图（使用独立测试存档，不读取玩家存档）：

```sh
Godot --path . --script tools/ui/previews/preview_samurai_theme.gd -- --smoke-test
```

## 无描边材质与光影层次

窗口、抽屉、纸面、按钮和输入框共用 `scripts/views/shared/rendering/samurai_style_box.gd`。它是可缩放的原生 StyleBox 绘制资源，不新增覆盖控件，也不拦截鼠标。

- **零外描边纪律**：所有抬起面与内凹槽统一 `border_width = 0`，不再绘制 1px/2px 外轮廓框、双线内框、四角铆钉或卡片顶粗条（仅保留键盘导航时的无障碍焦点环）。
- **抬起材质（窗口 / 抽屉 / 卡片 / 按钮）**：通过多层柔和环境光遮蔽（AO）投影、自上而下方向漫射渐变、和纸/木纹肌理、1px 顶部受光高光与底边厚度暗部呈现物理厚度；按钮按下时物理沉降 `1.5px` 并呈现顶部内凹压暗阴影。
- **内凹托槽（输入框 / 库房格 / 规模格 / 进度槽 / 滚动轨）**：通过明度沉降、顶部 2 阶内凹暗影与底边微弱反光自然区隔；`LineEdit` 聚焦态在底边绘制 `2px` 朱墨书写线。
- **卡片与设施**：名录与绘马卡片由各自表现组件与 Shader 控制物理悬浮/轻摆；`FacilityButton` 始终透明。

操作动效、和风微音效、减少动态效果、帧率策略见 [动效规范](motion.md)。

## 当前材质与历史截图

公共纸面由 `ui_surface_effects.gd` 与 `paper_surface.gdshader` 叠加材质，并实时读取营地 `camp_daylight` 与 `camp_precipitation` 全局参数穿透色温；角色卡使用独立的 `floating_card_stock.gdshader` 与 `floating_card_shadow.gdshader`；各室内场景另有 `residence_interior`、`storehouse_interior`、`recruit_teahouse`、`settings_desk`、`almanac_book` 专属着色器。营地与界面材质入口见 [界面导航](README.md)。

早期切角细线与铆钉阶段的预览图（`samurai-theme-preview.png` 与 `samurai-ornament-detail.png`）已归档至 `archive/ui/legacy_doc_previews_20261127/`；当前规范以 [设计理念与视觉规范](design-principles.md) 和实机运行画面为准。
