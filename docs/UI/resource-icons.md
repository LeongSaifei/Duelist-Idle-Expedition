<!-- doc-meta: kind=spec status=active -->
# 资源图标与数量显示

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [图标目录指南](../../assets/icons/README.md)

游戏使用统一暖纸、墨线、旧金与朱红和风像素图标体系，全部采用 `TEXTURE_FILTER_NEAREST` 近邻采样：

- 通用图标、物品图集和信物使用同一套用途 ID。费用栏用 `resources/gold`，行囊可指定 `inventory` 变体。
- 页面通过 `UIIcons.texture_at(id, size_px, surface, variant)` 或 `UIIcons.bind_button()` 取图，场景纹理属性使用 `RegisteredIcon` 的 `icon_id` 与 `size_px`。编辑器按同一目录显示物品图标。

## 尺寸与清晰度

- 通用图标每枚提供 12、14、16、18、20、22、24 像素七档。静态与悬停纹理都按所选档位绘制，动画首尾帧匹配相同尺寸的静态稿。
- 图标和文字同排时，图标的逻辑宽高等于实际字号。按钮、横向图文行、输入框右侧图标和段落内联图标共享 `UIIcons.text_texture(id, font_size, surface, variant)`。
- 取图优先使用同尺寸已登记稿。缺档时，图文接口从距离最近的已登记稿近邻生成并缓存。等距优先使用较大的稿。15 px 文字配 15×15 图标，源稿为 16 px。深浅配色和悬停帧遵循同一档位。尺寸用量表逐项收录固定档和实际用到的字号档，保留源稿尺寸。采集和汇总方法见[图标目录指南](../../assets/icons/README.md#显示尺寸)。
- 物品、天气、徽章与队旗按实际使用位置登记，图标保持其像素比例。功绩阁的卡片徽章使用专用 50 像素显示尺寸。特殊尺寸的登记和复核见[图标目录指南](../../assets/icons/README.md)。

## 接入组件

`scripts/views/shared/widgets/resource_text.gd` 是资源专用 RichTextLabel。调用 `set_amounts({"gold":35,"iron":105},"费用 ")` 或 `set_value("还差金币 20 / 铁锭 5")`，组件将资源名称映射为真实纹理，数量仍使用共享中文字体。不能用 emoji、Unicode 钱币符号代替素材，也不重新计算游戏费用。

费用和奖励模板使用 `[[icon:gold]]` 等资材 ID，动态资材通过 `CopyFormat.resource_icon()` 填入。通用图标用用途 ID 和替代文字，例如 `[[icon:controls/search|查找]]`，可由 `CopyFormat.inline_icon()` 拼装。正文通过 `UI.set_copy()` 传给 `RichTextLabel`，资材行也可调用 `ResourceText.set_description()`。读取模板时保留图标标记，例如 `GameText.forge_ui(key, true)`。

`source_text` 保留原文。正文的文字、图标、等级和换行走同一个排版入口。纯文本控件或找不到图稿时显示替代文字，资材标记的默认替代文字取正式名称。普通字符按文字添加，图标直接插入注册纹理。实际缺口遵循[悬停提示规范](design-principles.md#tooltip-悬停提示)。

覆盖位置：营地四格资源栏、小时产出和扩建费用、全部材料库存、来访者招募与刷新价码、居所余额与修习 / 招募 / 强化费用、远征赏格、战斗结算、成就卡奖励、离线结算、悬浮状态。按钮保留动作名称；独立费用行承担图标与数量，不在按钮上重复资源名称。日志、规则说明、悬浮说明和资源仓库名称仍保留文字，保证新图标可学习与可辨认。

离线结算使用 `scenes/ui/components/offline_receipt.tscn`（`scripts/views/camp/halls/offline_receipt.gd`），顶部内嵌全幅 16-bit 活态江户篝火明信片「归营围炉」（`scripts/views/camp/halls/offline_camp_vignette.gd`）：实时映射营地季节、昼夜/积雪、5 档本阵剪影、出阵队员围炉待机、收获货车/热茶壶与浮世绘「题签」，支持点击拨火飞星、点击队员触发致意动作与拖动窗口；画布按收获项数自适应尺寸，金币、木材与各类材料各自占一张内凹亚麻和纸资源卡，金额使用千位分隔，离营时长与入账印签独立显示。无收益时显示空状态；查看或关闭记录绝不触发发奖。保留键盘确认、`Esc` 与焦点恢复；打开普通确认框时恢复自适应信笺尺寸。

弹窗外壳由 `scripts/views/shared/widgets/confirmation_dialog.gd`（「手抄和纸信笺」）统一绘制：采用无外描边的暖米和纸肌理、多层柔和 AO 投影、顶沿 `2.5px` 语义色眉（入账苔绿 / 危险朱红 / 恢复金褐 / 默认杉木）与长文底部柔和淡出，外缘透明。

## 维护与验证

新增普通图标遵循[图标维护指南](../../assets/icons/README.md)。已有分层原画的重绘工具仅用于重建对应美术。

`tests/ui/shared/test_resource_visuals.gd` 纳入全量测试：检查全部资源图像独立、高清尺寸、真实金额、页面覆盖、重复快照、未发现秘闻、BBCode 转义和只读结算。动画测试继续验证全部首尾帧、透明度、时长与独立播放。居所原生交互：`Godot --path . --script tests/ui/shared/test_ui_polish.gd`。

图标按用途与 ID 组织，生成索引见 `assets/icons/_generated/source/catalog.json`。完整目录索引和新增步骤见 [图标目录与扩展指南](../../assets/icons/README.md)。
