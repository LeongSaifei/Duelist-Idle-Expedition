# 游戏 UI 字体与视觉规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [项目字体](../../assets/fonts/README.md)

游戏 UI 采用「专用数字/拉丁双轨 + 中文双字族回退」搭配，均随项目打包：标题、角色名、牌匾与重要大数字（`Display` / `Heading` / `Section`）由 **Crimson Pro**（580 字重，开启 `lnum=1` + `tnum=1`）承接数字与拉丁单位、中文回退至 **Noto Serif SC**（550 字重）；正文、按钮与高频小数字（`Body` / `Action` / `Caption`）由 **IBM Plex Sans**（480 字重，开启 `tnum=1`）承接数字与拉丁单位、中文回退至 **Noto Sans SC**（450 字重）。角色图像与全站 UI 图标保留像素美术；关卡美术编辑器复用游戏主题。

## 字体角色

字号为 Godot 逻辑像素；屏幕截图会随 DPI 放大。字重来自可变字体真实轴，不使用合成加粗；六个角色均开启严格等宽数字（`tnum=1`），倒计时、滚动收益与资源表零横向抖动。

| 角色 | 数字/拉丁主字（字重） | 中文回退（字重） | 字号 | 行间距 | 使用位置 |
| --- | --- | --- | ---: | ---: | --- |
| Caption | IBM Plex Sans (480) | Noto Sans SC (450) | 12 | 3 | 辅助信息、卡片名称、资源余额 |
| Body | IBM Plex Sans (480) | Noto Sans SC (450) | 14 | 5 | 正文、输入框 |
| Action | IBM Plex Sans (480) | Noto Sans SC (450) | 15 | 4 | 按钮、导航 |
| Section / Value | Crimson Pro (580) | Noto Serif SC (550) | 16 | 3 | 小标题、属性数值 |
| Heading | Crimson Pro (580) | Noto Serif SC (550) | 18 | 5 | 分区标题、营地等级、收获数字 |
| Display | Crimson Pro (580) | Noto Serif SC (550) | 24 | 3 | 角色名、弹窗标题、卷首大数字 |

`assets/fonts/profiles/` 保持六个原有资源路径与 UID；标题组指向 `runtime/crimson_pro.res` 并回退至带 550 字重的 `runtime/noto_serif_sc_550.tres`，正文组指向 `runtime/ibm_plex_sans.res` 并回退至带 450 字重的 `runtime/noto_sans_sc_450.tres`。六个 profile 不再引用方正像素字体回退；旧方正运行封装、`ronin/` 源文件与封装已归档至 `archive/fonts/legacy_pixel_fonts_20261127/`。

- **场景实体木匾专用毛笔楷书（`plaque`）**：`assets/fonts/plaque/MaShanZheng-Regular.ttf`（SIL OFL 1.1）封装为 `runtime/plaque_calligraphy.res` 与 `profiles/plaque.tres`（回退 `noto_serif_sc.res` 承接中圆点等标点），**仅限场景内实体木匾使用**（如居所横梁「壹楼·大堂」），不介入六大 UI 文本 profile；重建命令为 `Godot --headless --path . --script tools/fonts/build_plaque_font.gd`。

## 统一视觉

保持低饱和暖米和纸、深墨褐正文和克制朱红强调，遵循 [界面设计理念与视觉规范](design-principles.md)：禁止给面板、卡片、按钮或输入框加显性外描边边框，层级通过和纸/木纹肌理、明度沉降、柔和 AO 投影与顶部受光高光表达。公共纸面与材质样式由 `paper_surface.gdshader` 与 `samurai_style_box.gd` 控制。

一个区域使用 2～3 个文字层级。用容器和间距对齐；避免全角空格、拉伸文字、字描边模拟字重。管理窗口统一锁定 `1120 × 700` 标准画布并随小屏整体等比缩放，不单独缩放字号。按钮保留可用的点击区域。

### 信息分组

界面文案不用间隔号拼接独立字段。关卡名作为标题，波次和耗时各用独立文本控件，依靠对齐和留白分组，必要时自动换行。奖励数额集中放在奖励行。按钮只写一个动作，例如「再战本关」，奖励比例放在结果说明里。

## Godot 接入

公共主题 `assets/ui/game_theme.tres` 默认 Body 14。固定场景使用语义变体，动态文字使用 `scripts/views/shared/typography.gd`，不直接依赖本机字体。

| 控件 | 变体 |
| --- | --- |
| Label | DisplayLabel / HeadingLabel / SectionLabel / ValueLabel / BodyLabel / CaptionLabel |
| Button | PrimaryButton / Button / QuietButton / TabButton / DangerButton |
| 小型控件 | CaptionButton / CaptionQuietButton / CaptionOption |

```gdscript
const Typography = preload("res://scripts/views/shared/typography.gd")
Typography.apply(title, &"heading")
Typography.apply(description, &"body")
Typography.apply(counter, &"caption")
```

原生 `draw_string()` 同时取语义角色的字体和字号。RichTextLabel 保持共享主题，不额外伪造粗体或斜体。

## 来源、重建与验证

官方源文件、SIL OFL 许可证与版本校验分别记录在 `assets/fonts/numerals/`（Crimson Pro / IBM Plex Sans）与 `assets/fonts/noto/`（Noto Serif SC / Noto Sans SC）。完整字节封装为 `.res`（中文回退字重变体封装为 `.tres`），无导入缓存时也能加载公共主题。使用灰度抗锯齿与 Light hinting；字重以 TextServer 的整数 OpenType tag 写入，避免无效字符串键令渲染退回默认 Thin。

```sh
Godot --headless --path . --script tools/fonts/build_readable_ui.gd
Godot --headless --path . --script tools/ui/build_typography_theme.gd
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tests/ui/test_ui_polish.gd
```

字体测试递归验证所有实际依赖字体的源文件存在及源字节一致性，并验证中文和符号覆盖、等宽数字、主题继承、真实渲染 RID 的字重。原生 UI 检查覆盖标准画布下的页签切换、固定费用区和升级 / 强化按键，不读写玩家存档。
