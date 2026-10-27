# 字体规范 · Ronin UI 与方正像素系列

适用范围：营地条、悬浮窗、成员名录、工坊、远征、设置、图鉴、确认弹窗，以及脚本绘制的游戏文字。中文来源为项目 `assets/fonts/` 中的六个 `FZXIANGSU*.TTF` 文件；数字、英文与常用西文标点使用新绘制的 `assets/fonts/ronin/RoninUI-*.ttf`。

![数字与英文新旧对比](ronin-latin-specimen.png)

Ronin UI 是项目原创的比例英文字体，数字默认等宽；六个原生字号保持与现有中文相同的行高。绘制源、码位范围与重建命令见 [Ronin UI](../../assets/fonts/ronin/README.md)。

## 1. 字号版本与字重

已读取六个字体的内部元数据：`OS/2.usWeightClass` 全部为 **400**，Subfamily 全部为 **Regular**。文件中的 `12、14、15、16、18、24` 是不同字号的像素字形版本，不是 Thin / Medium / Bold 等不同字重。

本项目用「匹配的像素字形版本 + 原生字号 + 留白与强调色」建立层级。不得将 24 版缩到 14px 冒充粗体，不使用 `variation_embolden` 合成伪粗体。将来若有真正的 Medium / Bold 文件，应按其真实权重新增资源；当前规范统一标注 Regular / 400。

## 2. 字体角色表

下表字号均为 **Godot 逻辑像素**，不是 Retina 屏幕截图中的物理像素。多行步长由字体固有行高加 `line_spacing` 得到；单行控件仍按字形自身的行高测量。

| 角色 | 字体文件 | 字重 | 字号 | 固有行高 / 多行步长 | 使用位置 |
| --- | --- | --- | ---: | ---: | --- |
| Display | `FZXIANGSU24.TTF` | Regular 400 | 24 | 25 / 28 | 页面标题、角色名、确认弹窗标题、空状态标题 |
| Heading | `FZXIANGSU18.TTF` | Regular 400 | 18 | 19 / 24 | 分区标题、悬浮窗主状态、图鉴小节标题 |
| Section / Value | `FZXIANGSU16.TTF` | Regular 400 | 16 | 17 / 20 | 档案与战技小标题、详情属性数值 |
| Action | `FZXIANGSU15.TTF` | Regular 400 | 15 | 16 / 20 | 主按钮、普通按钮、横向导航标签 |
| Body | `FZXIANGSU14.TTF` | Regular 400 | 14 | 15 / 20 | 正文说明、搜索输入、常规菜单、复选框说明 |
| Caption | `FZXIANGSU12.TTF` | Regular 400 | 12 | 13 / 16 | 流派与副标题、卡片名称、数量、提示、营地资源、小型招式控件 |

页面中的简短角色状态和资源余额使用 Caption；详情面板内需要突出比较的属性数值使用 Value。一个局部区域优先使用 2～3 个层级，不为每项内容另创字号。

## 3. 排版与状态

- 中文、英文和数字使用同一角色资源：角色优先选择 Ronin UI 的数字、英文与西文标点，中文回退到对应字号的方正像素。不要在控件中临时切换系统字体。
- 不用全角空格、重复空格或拉伸文字来对齐。使用 Container、Margin、Separation 与对齐属性。标题中的 `·` 是语义分隔符。
- 常规文字跟随公共主题色；标题与正文保持高对比，辅助信息采用主题的 muted 色，重要分区采用旧金色。朱红用于选中和主要操作，不额外制造“红色粗体”。
- 描边不用于模拟字重。只有文字叠在角色图像上时允许 1px 暗色描边，例如卡片等级。
- 按钮和导航保留既有最小点击区域（通常 36～40px），不能按字形高度压缩按钮。文字水平垂直居中。
- 多行说明允许自然换行；角色名与短标签优先单行，空间不足时调整布局或省略。窄窗口通过列数与滚动适配，不随意缩小字体。

## 4. Godot 接入

全局默认字体：`assets/fonts/profiles/body.tres`。六个 `profiles/*.tres` 是 `FontVariation` 包装资源，以 `runtime/ronin_ui_*.res` 为主字体，以 `runtime/fz_pixel_*.res` 为中文回退。两类运行时资源分别封装对应 TTF 字节和渲染参数，不修改源文件，保持零合成加粗、零合成倾斜。全局主题会在 Godot 首次导入缓存建立前加载，不能直接依赖缓存中的 `.fontdata`；这些原生资源保证新机器首次打开项目时也可加载字体。

公共主题：`assets/ui/game_theme.tres`。在 Inspector 的 **Theme Type Variation** 中选择：

| 控件 | 变体 | 角色 |
| --- | --- | --- |
| Label | `DisplayLabel` | Display 24 |
| Label | `HeadingLabel` | Heading 18 |
| Label | `SectionLabel` / `ValueLabel` | Section 16 |
| Label | `BodyLabel` | Body 14 |
| Label | `CaptionLabel` | Caption 12 |
| Button | `PrimaryButton` / `QuietButton` / `TabButton` | Action 15，同时保留各自视觉样式 |
| Button | `CaptionButton` / `CaptionQuietButton` | Caption 12，用于紧凑操作 |
| OptionButton | `CaptionOption` | Caption 12，用于招式选择 |

固定场景使用主题变体，不再单独覆盖任意 `font_size`。动态控件通过 `scripts/views/typography.gd` 指定角色：

```gdscript
const Typography = preload("res://scripts/views/typography.gd")
Typography.apply(title, &"display")
Typography.apply(description, &"body")
Typography.apply(counter, &"caption")
```

原生 `draw_string()` 同时使用该角色的 `font` 和 `size`；不能只换字号而继续拿 Body 字体绘制所有层级。旧战斗视图的字号请求已经映射到这六个规范角色。

RichTextLabel 的普通、加粗、斜体槽位均使用 Body 14 Regular，不伪造不存在的字重或斜体。需要明显强调的信息应拆为 Section / Heading 控件，或使用主题强调色。

## 5. 像素渲染与维护

六个中文 TTF 的导入设置统一为：抗锯齿 None、子像素定位 Disabled、Hinting Normal（标准字形校正）、Oversampling 1.0、MSDF 关闭、Mipmap 关闭。Ronin UI 的自绘轮廓已经对齐整数像素，使用 Hinting None，其他像素渲染设置相同。控件使用项目现有的最近邻纹理过滤。字体资源保持原始字形，不额外加粗或做水平压缩。18 像素版在关闭 Hinting 且采用单色栅格化时会出现空白字形，因此不能将该设置改为 None。

在字体的原生字号或整数倍下检查字形最可靠；窗口按显示器缩放时，截图物理像素不一定等于表内字号。不得通过 `Control.scale` 对局部文字单独拉伸。

角色定义的唯一入口是 `scripts/views/typography.gd`。修改原始 TTF 或渲染设置后，依次重建运行时资源和主题：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script scripts/tools/build_runtime_fonts.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script scripts/tools/build_typography_theme.gd
```

第一条命令封装 Ronin UI 与原始中文字体；第二条只重新应用字体、字号和行距，保留主题的颜色、边框、按钮样式。旧 Ark Pixel 字体、原位图字体资源和旧转换工具已移除。

修改后检查：常用中文无需系统回退；主标题、正文、按钮和辅助信息确实来自不同的对应文件；222 项界面流程中的按钮仍可操作；小窗口中无横向溢出。`tests/test_typography.gd` 额外验证主题继承和常用中文覆盖。
