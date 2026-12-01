<!-- doc-meta: kind=spec status=active -->
# 游戏 UI 字体与视觉规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [项目字体](../../assets/fonts/README.md)

游戏 UI 采用「专用数字/拉丁双轨 + 中文双字族回退」搭配，均随项目打包：标题、角色名、牌匾与重要大数字（`Display` / `Heading` / `Section`）由 **Crimson Pro**（580 字重，开启 `lnum=1` + `tnum=1`）承接数字与拉丁单位、中文回退至 **方正FW筑紫A老明朝简D**；正文、按钮与高频小数字（`Body` / `Action` / `Caption`）由 **IBM Plex Sans**（480 字重，开启 `tnum=1`）承接数字与拉丁单位、中文回退至 **霞鹜文楷 Regular**。角色图像与全站 UI 图标保留像素美术。

## 字体角色

字号为 Godot 逻辑像素；屏幕截图会随 DPI 放大。拉丁字重来自可变字体真实轴，中文使用所选字库的原始字重；六个角色均开启严格等宽数字（`tnum=1`），倒计时、滚动收益与资源表零横向抖动。

| 角色 | 数字/拉丁主字（字重） | 中文主字体 | 字号 | 行间距 | 使用位置 |
| --- | --- | --- | ---: | ---: | --- |
| Caption | IBM Plex Sans (480) | 霞鹜文楷 Regular | 12 | 3 | 辅助信息、卡片名称、资源余额 |
| Body | IBM Plex Sans (480) | 霞鹜文楷 Regular | 14 | 5 | 正文、输入框 |
| Action | IBM Plex Sans (480) | 霞鹜文楷 Regular | 15 | 4 | 按钮、导航 |
| Section / Value | Crimson Pro (580) | 方正FW筑紫A老明朝简D | 16 | 3 | 小标题、属性数值 |
| Heading | Crimson Pro (580) | 方正FW筑紫A老明朝简D | 18 | 5 | 分区标题、营地等级、收获数字 |
| Display | Crimson Pro (580) | 方正FW筑紫A老明朝简D | 24 | 3 | 角色名、弹窗标题、卷首大数字 |

六个语义角色保持原有资源路径与 UID。标题组合用 `runtime/title_cjk.tres`，正文组用 `runtime/body_cjk.tres`。原有 Noto Serif SC 和 Noto Sans SC 继续补齐缺失字符。标题组中文回退（`title_cjk.tres` 与 `noto_serif_sc_550.tres`）统一设置 `spacing_bottom = -2`，抵消老明朝字库偏大的基线下方降部留白，保证按钮与页签内的中文垂直视觉居中；单行不换行（`AUTOWRAP_OFF`）的 `RichTextLabel` / `ResourceText` 由 `Typography.apply()` 自动将 `line_separation` 归零，避免末行附加行距造成内容上偏。带底沿投影的拟物印章按钮须将投影高度计入 `content_margin_bottom`，带内联图标的按钮统一使用 `UI.set_copy()` 而非额外叠放子节点。

横排图文使用有效字号作为统一像素尺寸。按钮与场景的注册图标从控件字号取值，自定义横排可调用 `UI.Typography.fit_label_icon(icon, label)`。段落由 `UI.set_copy()` 将图标、文字和等级数字排在同一行，优先读取对应字号的像素稿。缺档规则和文案格式见[图标尺寸与混排](resource-icons.md)。

- **场景书法（`plaque`）**使用字酷堂匡山楷书简，例如居所横梁的“壹楼 大堂”。`profiles/plaque.tres` 引用随包的 `runtime/plaque_calligraphy.res`，缺字走标题组中文链。
- **等级（`Lv 12`）**使用专用 Crimson Pro 变体。参见[字号阶梯、等级与行距纪律](design-principles.md#2-字号阶梯等级与行距纪律)。
- **带上限的等级（`Lv 10/10`）**使用 `CopyFormat.level_with_cap(10, 10)`。斜杠与前后数字共用等级数字的字体、字号和基线。

## 统一视觉

保持低饱和暖米和纸、深墨褐正文和克制朱红强调，遵循 [界面设计理念与视觉规范](design-principles.md)：禁止给面板、卡片、按钮或输入框加显性外描边边框，层级通过和纸/木纹肌理、明度沉降、柔和 AO 投影与顶部受光高光表达。公共纸面与材质样式由 `paper_surface.gdshader` 与 `samurai_style_box.gd` 控制。

一个区域使用 2～3 个文字层级。用容器和间距对齐；避免全角空格、拉伸文字、字描边模拟字重。管理窗口统一锁定 `1120 × 700` 标准画布并随小屏整体等比缩放，不单独缩放字号。按钮保留可用的点击区域。

### 横向间距

`UI.Typography.inline_gap(size)` 取字号的 25% 四舍五入，最少 3 个逻辑像素。字段内的中文、英文、数字和图标使用这一档。数值里的符号、小数点、千分位、百分号和紧凑数量后缀保持在同一个词内。等级前缀与数字也用这一档。

`UI.Typography.field_gap(size)` 取字号的 50% 四舍五入，至少比字段内多 2 个逻辑像素。用 `CopyFormat.meta()` 与 `join_meta()` 标记独立字段，JSON 模板沿用 `U+2004`。例如 12 px 文字的两档间距分别为 3 px 和 6 px，18 px 则为 5 px 和 9 px。独立图文控件使用相同的间距函数，普通控件通过 `UI.set_copy()` 排版。

### 信息分组

界面文案不用间隔号拼接独立字段。关卡名作为标题，波次和耗时各用独立文本控件，依靠对齐和留白分组，必要时自动换行。奖励数额集中放在奖励行。按钮只写一个动作，例如「再战本关」，奖励比例放在结果说明里。

等级、资源图标与金额、数字与时长单位优先整组换行。并列字段之间保留换行机会。当一组本身超过可用宽度时，按控件的自动换行或省略号设置处理。组内仍使用原有的小间距。

## Godot 接入

公共主题 `assets/ui/game_theme.tres` 默认 Body 14。固定场景使用语义变体，动态文字使用 `scripts/views/shared/widgets/typography.gd`，不直接依赖本机字体。

| 控件 | 变体 |
| --- | --- |
| Label | DisplayLabel / HeadingLabel / SectionLabel / ValueLabel / BodyLabel / CaptionLabel |
| Button | PrimaryButton / Button / QuietButton / TabButton / DangerButton |
| 小型控件 | CaptionButton / CaptionQuietButton / CaptionOption |

```gdscript
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
Typography.apply(title, &"heading")
Typography.apply(description, &"body")
Typography.apply(counter, &"caption")
```

场景自绘使用 `UI.Typography.draw_text()` 或 `draw_bounded_text()`，宽度通过 `text_width()` 测量。普通文字通过 `UI.set_copy()` 接入，富文本沿用同一排版。原生下拉菜单条目通过 `native_item_copy()` 使用四分之一字宽和半字宽空格。搜索框和日期输入框保留原始编辑文本。

共用排版按文本片段计算实际宽高、行数与基线。控件在文字、宽度或主题变化时更新占位，绘制使用已排好的结果。按钮和自绘可以使用与富文本相同的内联图标标记，按钮保留纯文本替代名称。混排回归见 `tests/ui/shared/test_mixed_copy_layout.gd`，原生运行同时校验默认、悬停和按下的完整文字区域。

## 来源、重建与验证

三款中文字体的原文件、来源和哈希见[字体资产](../../assets/fonts/README.md)。运行封装为 `.res`，导出时一并打包。霞鹜文楷使用原版 v1.530 Regular，导出包包含 OFL 文本。拉丁字重仍由真实 OpenType 轴提供。

```sh
Godot --headless --path . --script tools/fonts/build_readable_ui.gd
Godot --headless --path . --script tools/fonts/build_plaque_font.gd
Godot --headless --path . --script tools/ui/generators/build_typography_theme.gd
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tests/ui/shared/test_ui_polish.gd
```

字体测试递归验证所有实际依赖字体的源文件存在及源字节一致性，并验证中文和符号覆盖、等宽数字、主题继承、拉丁渲染 RID 的字重与混排行高。原生 UI 检查覆盖标准画布下的页签切换、固定费用区和升级 / 强化按键，不读写玩家存档。
