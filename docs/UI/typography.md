# 游戏 UI 字体与视觉规范

游戏 UI 统一使用随项目打包的 Noto Sans SC。中文、英文、数字共用字形家族和行高，减少像素字体在小字号和系统缩放下的可读性问题。角色图像、图标仍保留像素美术；美术编辑器继续使用系统默认字体。

## 字体角色

字号为 Godot 逻辑像素；屏幕截图会随 DPI 放大。字重来自可变字体真实轴，不使用合成加粗。

| 角色 | 字号 | 字重 | 行间距 | 使用位置 |
| --- | ---: | ---: | ---: | --- |
| Caption | 12 | 450 | 3 | 辅助信息、卡片名称、资源余额、小窗口头部 |
| Body | 14 | 450 | 5 | 正文、输入框 |
| Action | 15 | 450 | 4 | 按钮、导航 |
| Section / Value | 16 | 550 | 3 | 小标题、属性数值 |
| Heading | 18 | 550 | 5 | 分区标题 |
| Display | 24 | 550 | 3 | 角色名、弹窗标题 |

`assets/fonts/profiles/` 保持六个原有资源路径与 UID；所有角色的主字体为 `runtime/noto_sans_sc.res`。六个 profile 不再引用方正像素字体回退；旧方正运行封装、Ronin 源文件与封装仅作为历史资源保留。原生字体行高由 Noto 字形度量决定，不再硬编码旧像素字体的 13～25px 行高。

## 统一视觉

保持低饱和暖纸、深墨正文和少量朱红强调。纸面 shader 的颗粒、纤维和边缘阴影收弱，普通面板边框降低对比；不增加新装饰、强光或高饱和背景。公共纸面和边框由 `paper_surface.gdshader` 与 `samurai_style_box.gd` 控制。

一个区域使用 2～3 个文字层级。用容器和间距对齐；避免全角空格、拉伸文字、字描边模拟字重。小窗口调整列数、滚动和说明密度，不缩放单独文字。按钮保留可用的点击区域。

## Godot 接入

公共主题 `assets/ui/game_theme.tres` 默认 Body 14。固定场景使用语义变体，动态文字使用 `scripts/views/typography.gd`，不直接依赖本机字体。

| 控件 | 变体 |
| --- | --- |
| Label | DisplayLabel / HeadingLabel / SectionLabel / ValueLabel / BodyLabel / CaptionLabel |
| Button | PrimaryButton / QuietButton / TabButton |
| 小型控件 | CaptionButton / CaptionQuietButton / CaptionOption |

```gdscript
const Typography = preload("res://scripts/views/typography.gd")
Typography.apply(title, &"heading")
Typography.apply(description, &"body")
Typography.apply(counter, &"caption")
```

原生 `draw_string()` 同时取语义角色的字体和字号。RichTextLabel 保持共享主题，不额外伪造粗体或斜体。

## 来源、重建与验证

官方源文件、SIL OFL 许可证与版本校验记录在 `assets/fonts/noto/`。完整字节封装为 `.res`，无导入缓存时也能加载公共主题。使用灰度抗锯齿与 Light hinting；字重以 TextServer 的整数 OpenType tag 写入，避免无效字符串键令渲染退回默认 Thin。

```sh
Godot --headless --path . --script tools/fonts/build_readable_ui.gd
Godot --headless --path . --script tools/ui/build_typography_theme.gd
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tests/ui/test_ui_polish.gd
```

字体测试递归验证所有实际依赖字体的源文件存在及源字节一致性，并验证中文和符号覆盖、等宽数字、主题继承、真实渲染 RID 的字重。原生 UI 检查覆盖小窗口、页签切换、固定费用区和升级 / 强化按键，不读写玩家存档。
