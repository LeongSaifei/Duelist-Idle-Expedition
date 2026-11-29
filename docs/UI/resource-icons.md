# 资源图标与数量显示

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [图标目录指南](../../assets/ui/icons/README.md)

游戏使用统一暖纸、墨线、旧金与朱红和风像素图标体系，全部采用 `TEXTURE_FILTER_NEAREST` 近邻采样：

- **通用 UI 图标（61 枚运行态）**：通用 SVG 图标包包含 62 套源图与 16 帧像素动画图集，`ui_theme.gd` 在运行界面注册其中 61 枚（`familiar` 随灵宠归档不再挂入运行主题）；`resource_symbol()` 将金币映射到 `coin`、秘银映射到 `metal`，木材、铁锭、兽皮、星尘、灵灰与琥珀各有独立图像，严禁用通用锻造图标替代。
- **物品像素图集（46 枚 `32 × 32`）**：`assets/ui/samurai/items/item_icons_atlas.png` 经 `scripts/views/shared/item_icons.gd`（`ItemIcons.texture(id)`）缓存裁剪，覆盖 8 种资材、28 款行囊/商铺物品、6 款实体刀铭与 4 款战备药油；**36 枚满级挚友信物**（`32 × 32`）由 `scripts/views/camp/camp_npc_keepsake_icons.gd` 通过 `ItemIcons.texture("ks_*")` 统一代理。

## 尺寸与清晰度

- 通用 SVG 使用 24px 逻辑网格，导入密度 2 倍；动画帧对应 48px，图集为 192×192。首尾像素、16 帧顺序、动作速度和逻辑显示面积保持一致。
- 正文资源图标通常为 18px，物资卡和营地栏为 20px，结算为 22px，均按逻辑像素计。静态与动画图标统一使用 `TEXTURE_FILTER_NEAREST` 近邻像素采样，与全站像素美术保持一致的锐利边缘（规范见 [设计理念与视觉规范](design-principles.md)）。
- 搜索框使用 `icon_expand_mode=FIT_TO_TEXT`；不能直接用 48px 图片的天然尺寸撑高输入框。
- 成就图标从未改动的生成原图重编译为 96px / 80px 主体；成就卡片使用完整 48px 槽位并采用近邻像素采样，取消向下取整。成就原图、色板和身份保留。

## 接入组件

`scripts/views/shared/resource_text.gd` 是资源专用 RichTextLabel。调用 `set_amounts({"gold":35,"iron":105},"费用 ")` 或 `set_value("还差金币 20 / 铁锭 5")`，组件将资源名称映射为真实纹理，数量仍使用共享中文字体。不能用 emoji、Unicode 钱币符号代替素材，也不重新计算游戏费用。

费用和奖励模板使用 `[[icon:gold]]` 等资材 ID，动态资材通过 `CopyFormat.resource_icon()` 填入。进入 `ResourceText.set_description()` 前保留图标标记，例如通过 `GameText.forge_ui(key, true)` 读取锻造坊模板。数字继续使用原来的占位符。

`source_text` 保留原文，资材图标不弹出名称提示。实际缺口遵循[悬停提示规范](design-principles.md#tooltip-悬停提示)。正文说明继续调用 `set_description()`，避免把帮助段落里的每个资源名称都变成图片。组件转义传入 BBCode，仅插入受信任的本地图标路径。

覆盖位置：营地四格资源栏、小时产出和扩建费用、全部材料库存、来访者招募与刷新价码、居所余额与修习 / 招募 / 强化费用、远征赏格、战斗结算、成就卡奖励、离线结算、悬浮状态。按钮保留动作名称；独立费用行承担图标与数量，不在按钮上重复资源名称。日志、规则说明、悬浮说明和资源仓库名称仍保留文字，保证新图标可学习与可辨认。

离线结算使用 `scenes/ui/components/offline_receipt.tscn`（`scripts/views/camp/offline_receipt.gd`），顶部内嵌全幅 16-bit 活态江户篝火明信片「归营围炉」（`scripts/views/camp/offline_camp_vignette.gd`）：实时映射营地季节、昼夜/积雪、5 档本阵剪影、出阵队员围炉待机、收获货车/热茶壶与浮世绘「题签」，支持点击拨火飞星、点击队员触发致意动作与拖动窗口；画布按收获项数自适应尺寸，金币、木材与各类材料各自占一张内凹亚麻和纸资源卡，金额使用千位分隔，离营时长与入账印签独立显示。无收益时显示空状态；查看或关闭记录绝不触发发奖。保留键盘确认、`Esc` 与焦点恢复；打开普通确认框时恢复自适应信笺尺寸。

弹窗外壳由 `scripts/views/shared/confirmation_dialog.gd`（「手抄和纸信笺」）统一绘制：采用无外描边的暖米和纸肌理、多层柔和 AO 投影、顶沿 `2.5px` 语义色眉（入账苔绿 / 危险朱红 / 恢复金褐 / 默认杉木）与长文底部柔和淡出，外缘透明。

## 维护与验证

先执行 `tools/icons/generate_samurai_icons.py` 和 `tools/icons/build_samurai_icon_animations.py`，再用 Godot 执行 `tools/icons/compile_pixel_icons.gd`（输出 24×24 像素 SVG 与 48×48 近邻像素 16 帧图集）。物品图集生成脚本为 `tools/ui/generate_item_and_shop_art.py`。素材均使用现有目录，不更换图片导入身份；清单、动画资源与构建脚本同时更新。

`tests/ui/test_resource_visuals.gd` 纳入全量测试：检查全部资源图像独立、高清尺寸、真实金额、页面覆盖、重复快照、未发现秘闻、BBCode 转义和只读结算。动画测试继续验证全部首尾帧、透明度、时长与独立播放。居所原生交互：`Godot --path . --script tests/ui/test_ui_polish.gd`。

图标图片按制作阶段和用途分类，登记路径见 `assets/ui/icons/source/catalog.json`。完整目录索引和新增步骤见 [图标目录与扩展指南](../../assets/ui/icons/README.md)。
