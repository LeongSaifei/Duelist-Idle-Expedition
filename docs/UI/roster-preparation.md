# 旅团整备

更新：2026-11-01。[界面文档](README.md) · [场景编辑](scene-editing.md)

## 布局与操作

- 左侧是武者名录，包含搜索、筛选、数量和插画卡片。卡片显示等级、出阵状态与名字；尚未绑定玩法数据的角色仍可查看。
- 中间上半区左侧竖排名字、职业、等级与编队状态，右侧展示像素动画和场景舞台。
- 中间下半区是横排上阵卡片。编队最多 5 人，营火 Lv.1/4/8/12 分别开放 2/3/4/5 席；上限同时约束界面、模型、存档与远征出场。名录和上阵封面共用 3:4 图框，保留图片纵横比例并采用相同裁切方式；横排卡片不随容器拉宽。卡片不常驻显示名字，悬浮提示展示名字、职业和等级；点击已上阵卡片选中对应成员。
- 将已拥有角色从名录拖入空位上阵，拖回名录撤下。调整立即执行并保存，无二次确认；仍检查容量、成员资格和当前状态，不会开始远征。
- 动画区右键选择已有动作或暂停/继续。旅团隐藏常驻动作、重播、倍速和翻页按钮；图鉴保留自己的播放控制。
- 右侧按属性、天赋、固有战技、招募/修习、兵装强化组织资料。未实装角色不虚构玩法属性，未拥有成员不开放培养。

管理窗口顶部为紧凑的“行旅”栏，保留拖动、等级、帮助和关闭入口，收回大标题与分隔线占用的空间。

没有独立锻造页；工坊建筑仍指向同一旅团页并定位强化操作。窗口变小时压缩信息栏并调整名录列数，上阵栏保持在展示区下方。

## 插画与卡片材质

封面位于 `assets/ui/cards/humans/`，覆盖当前 50 个 Humans 本体角色。每张插画按稳定 ID 对应，名字、等级和边框由界面叠加，不烘焙到图中。原始 PNG 与 Godot `.import` 一并保留；来源、提示词和维护步骤见 [卡片素材说明](../../assets/ui/cards/README.md)。

卡片输入矩形固定，视觉纸面独立抬升、倾斜，避免移动命中区域。选中以悬浮高度和阴影表达，不绘制红色侧线或四周选中高亮。Shader 提供纸纤维、细颗粒、定向光照和柔和投影；减少动态效果关闭倾斜、过渡与随时间变化的光照，保留静态层次。

## 动画比例

旅团使用两组类别共用镜头：常态展示按全部本体的默认动作范围取近景，演示招式按完整动作外包范围取景。每组镜头内所有角色共用倍率，不逐角色放大填满，保持原始体型关系。倍率按像素密度归一化，以四分之一级步进利用展示空间，纹理继续最近邻采样；完整动作仍落在展示区内。

前景角色使用独立的轮廓受光材质与脚底接触阴影。背景鸟居降低对比，`portrait_stage_light.gdshader` 提供缓慢光束、局部光晕与微尘；它只作用于背景层，不覆盖角色或文字。减少动态效果停止背景时间变化，保留静态明暗。角色源帧、画布、密度与锚点保持不变。

## 编辑入口

| 文件 | 职责 |
| --- | --- |
| `scenes/ui/pages/roster_page.tscn` | 整备页继承场景、数据绑定与养成区 |
| `scripts/views/roster_page.gd` | 信息栏、舞台、上阵栏的运行时排列及右键菜单 |
| `scenes/ui/components/character_index.tscn`、`scripts/views/character_index.gd` | 名录、筛选与撤下拖放目标 |
| `scripts/views/character_card.gd` | 名录卡片、悬浮反馈与材质 |
| `scripts/views/character_card_cover.gd` | 插画裁切，保留头部构图 |
| `scenes/ui/components/party_lineup.tscn`、`scripts/views/party_lineup.gd` | 上阵栏、容量和成员条目 |
| `scripts/views/party_drag_slot.gd` | 无常驻名字的上阵卡片与拖放信号 |
| `scripts/views/pixel_actor.gd`、`scripts/views/character_library.gd` | 像素密度、动画边界与两组共用镜头 |
| `scripts/views/codex_stage.gd`、`assets/ui/shaders/portrait_*.gdshader` | 舞台背景光影与角色受光 |
| `scripts/views/game_view.gd`、`scripts/controllers/game_controller.gd` | 数据投影、命令校验、执行与保存 |

部分节点在 `_ready()` 中创建或重新挂接，编辑器 Local 树的排列不是最终运行布局。不要只改旧 ActionRow 或右侧底部按钮来恢复已经移除的操作。

## 验证

```sh
Godot --path . --script tools/ui/preview_roster_redesign.gd -- --smoke-test --drag-smoke
Godot --path . --script tools/ui/preview_floating_cards.gd -- --smoke-test
```

使用隔离存档，截图写入 `.local/artifacts/`。专项自动检查为 `tests/ui/test_roster_drag.gd`，已纳入主测试入口；覆盖拖放资格、即时命令、紧凑布局与各角色/动作的共同比例。完整流程见 [检查与验收](../development/testing.md)。
