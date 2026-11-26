# 早期暗色管理界面（历史方案）

> 本文保留早期设计方案。暗色主题、红色选中侧线、常驻播放按钮和右侧上下阵按钮均已被替换；当前实现请读 [统一主题](samurai-theme.md) 与 [旅团整备](roster-preparation.md)。

旅团与图鉴采用纸色绘卷、墨色文字和朱红印章；其他管理页面沿用暗色主题。层级由留白、字级、细分隔线和选中状态建立。

## 结构与操作

- 旅团只有一个整备页；筛选合并为左侧“全部 / 已加入 / 待招募”下拉框，出阵成员是快捷选择，不再复制同一列表为多个页面。
- 左侧名录：三列轻量角色条目、搜索和数量；窄窗口切为两列。
- 中间展示：名称、流派、角色、鸟居背景，以及招式选择、重播、暂停、倍速和翻页。
- 右侧档案：属性、战技、招募或修习、兵装强化；上阵/撤下固定在底部，培养操作与收益放在对应段落。
- 筛选会选中第一个符合条件的角色，避免名单和详情不一致。没有结果时显示空状态，并提供恢复全部名录的按钮。
- 招式选择只播放该角色已存在的 SpriteFrames 动画，不启动战斗、不修改游戏数据。
- 尚未绑定玩法数据的角色明确显示招募或强化尚未开放，不虚构属性、装备或招募结果。

## 素材与场景

背景使用项目已有的 `assets/animations/backgrounds/static/far/shrine_island.tres`，由共用 `character_portrait.tscn` 的 `codex_stage.gd` 处理纸纹与淡墨透明度，无需额外生图。

核心可编辑场景：

- `scenes/ui/windows/management_panel.tscn`：标题和页面组合。
- `scenes/ui/pages/roster_page.tscn`：名录、角色、档案、空状态。
- `scenes/ui/components/growth_action.tscn`：修习与兵装强化共用操作组件。
- `scenes/ui/components/party_lineup.tscn`：出阵成员快捷选择。
- `scenes/ui/components/character_portrait.tscn`：名录与图鉴共用的鸟居预览及动画控制。

字体采用方正像素系列的六个原生字号版本，默认正文是 `assets/fonts/profiles/body.tres`；各层级与字重说明见 [字体规范](typography.md)。右侧角色展示继续使用统一像素倍率和脚底基线，保留角色体型差异。

## 主题

公共主题：`assets/ui/game_theme.tres`。当时对应的旧暗色样式已归档至 `archive/ui/legacy_styles_20261127/assets/ui/dark/`：

| 样式 | 用途 |
| --- | --- |
| frame | 窗口与弹窗的单层细边框 |
| plain | 无填充、无边框的内容分组 |
| portrait | 角色展示底色 |
| field | 搜索框 |
| tab / tab_selected | 导航及选中状态 |
| primary / primary_hover | 朱红主操作 |
| disabled | 暂不可用状态 |

`TabButton`、`QuietButton`、`PrimaryButton` 是原生 Godot Theme 类型变体。角色卡片由 `character_card.gd` 按数据创建，其选中与焦点状态分别使用朱红侧线和暗金轮廓。
