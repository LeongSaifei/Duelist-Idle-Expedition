# 日式暗黑管理界面

管理窗口采用墨黑、旧金与朱红的配色。层级由留白、字级、细分隔线和选中状态建立；删除原有浅色多层框、悬浮侧栏和重复筛选。

## 结构与操作

- 顶部横向标签：武者名录、我的旅团、已编队、待招募、锻造。每个标签直接进入对应状态。
- 左侧名录：三列轻量角色条目、搜索和数量；窄窗口切为两列。
- 中间展示：名称、流派、角色、鸟居背景，以及招式选择、重播和兵装入口。
- 右侧档案：属性、战技与成长信息；底部集中编队、招募或强化操作。
- 筛选会选中第一个符合条件的角色，避免名单和详情不一致。没有结果时显示空状态，并提供恢复全部名录的按钮。
- 招式选择只播放该角色已存在的 SpriteFrames 动画，不启动战斗、不修改游戏数据。
- 尚未绑定玩法数据的角色明确显示招募或强化尚未开放，不虚构属性、装备或招募结果。

## 素材与场景

背景使用项目已有的 `assets/backgrounds/godot/far/shrine_island.tres`，由 `scenes/ui/portrait_stage.tscn` 统一处理暗色渐层与透明度，无需额外生图。

核心可编辑场景：

- `scenes/ui/management_panel.tscn`：标题、标签和页面组合。
- `scenes/ui/pages/roster_page.tscn`：名录、角色、档案、空状态。
- `scenes/ui/pages/forge_page.tscn`：武者选择与兵装整备。
- `scenes/ui/portrait_stage.tscn`：共用的鸟居展示背景。

字体采用方正像素系列的六个原生字号版本，默认正文是 `assets/fonts/profiles/body.tres`；各层级与字重说明见 [字体规范](typography.md)。右侧角色展示继续使用统一像素倍率和脚底基线，保留角色体型差异。

## 主题

公共主题：`assets/ui/game_theme.tres`。可编辑样式位于 `assets/ui/dark/`：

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
