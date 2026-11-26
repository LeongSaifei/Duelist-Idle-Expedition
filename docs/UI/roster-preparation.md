# 旅团整备与居所大厅

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [角色图鉴](character-codex.md) · [场景编辑](scene-editing.md)

角色正式名与类别统一取自 `docs/animation/sprite/sprite_list.xlsx`，通过 `scripts/models/character_names.gd` 与图鉴、玩法模板共用（旧存档随机人名仅保留在昵称字段）。修改名称表后运行 `python3 tools/sprite_cleanup/sync_character_names.py`；CI 通过 `--check` 防止名称漂移。

## 居所室内大厅与整备

居所运行于 `1120 × 700` 无顶栏固定画布，由 `scenes/ui/pages/residence_page.tscn` 承载多楼层町家大厅与旅团整备（旧版居所内「人物 / 怪物」切签已隐藏，魔物与人物图鉴统一归口独立 [异闻图鉴](codex-system-design.md)）：

- **多楼层町家室内舞台（`scripts/views/residence_hall_stage.gd`）**：基于 `560 × 350`（2× 近邻像素）三层和风町家室内图集（`壹楼·大堂` / `贰楼·雅阁` / `叁楼·阁楼` / `肆楼·望星轩`）与 `residence_interior.gdshader`，随营地昼夜、晴雨实时呈现窗光、灯晕与空气层次。
- **站立交互与楼层切换**：每层以 5×2 错列排布最多 10 名活态像素角色，已招募成员优先居于下层并立于丝锦坐垫（`zabuton_owned.png`），其余图录角色立于草编坐垫（`zabuton_guest.png`）。点击角色触发原地反应动作并展开档案抽屉；点击右侧箱阶梯（`room_stair_up.png`）平滑切换楼层；升级或兵装强化时在站立角色原地播放 `LV UP!` / 锻造特效与 `ui_audio.gd` 微音效。
- **编队与养成档案**：编队最多 5 席（营火 Lv.1/4/8/12 分别开放 2/3/4/5 席），拖放调整即时校验并保存，无二次确认、不触发战斗。右侧档案分「概览 / 成长 / 兵装」页签：概览展示完整战技、属性与带符号百分比天赋，并提供「查看异闻传记」直达 [异闻图鉴](codex-system-design.md) 对应人物卷条目；成长与兵装以表格对比当前值与正式取整后的下一级属性增量，兵装页接入 8 职业 × 4 档像素锻造图集（`weapon_forge_art.gd`、`weapons_atlas.png`）；费用与缺口紧邻收益表，主操作固定于底部，缺料提供跳转营地产出的入口。未实装角色仅可查看，不虚构属性或养成按钮。
- **营地入口边界**：成员管理、编队、养成与兵装强化统一从「居所」进入；营地条上的「兵装」建筑与牌匾保留但暂未开放。

## 封面材质与动画比例

- **插画封面**：`assets/ui/cards/humans/` 覆盖全部 50 位 Humans 本体角色（已依据正式精灵完成身份校正，来源与提示词见 [卡片素材说明](../../assets/ui/cards/README.md)）。浮纸卡片输入矩形固定，视觉纸面由 `floating_card_stock.gdshader` / `floating_card_shadow.gdshader` 呈现纸纤维、微倾与柔和投影。
- **共用像素比例尺**：角色展示按 `pixel_density` 归一化并保留角色间的原始体型与脚底基线，纹理保持近邻采样；居所舞台仅播放待机与交互反应动作，完整动作演示在独立预览场景或图鉴提供。开启「减少动态效果」时暂停装饰过渡与背景动态，保留静态层次。

## 编辑入口与素材生成

| 文件 | 职责 |
| --- | --- |
| `scenes/ui/pages/residence_page.tscn`、`scripts/views/residence_page.gd` | 居所多楼层町家大厅壳层（已隐藏旧版怪物切签） |
| `scenes/ui/pages/roster_page.tscn`、`scripts/views/roster_page.gd` | 整备页数据绑定、室内舞台联动与成长/兵装面板 |
| `scripts/views/residence_hall_stage.gd`、`residence_interior_art.gd`、`weapon_forge_art.gd` | 多楼层町家大厅、箱阶梯、坐垫站位、原地升级特效与兵装锻造图集 |
| `assets/ui/samurai/residence/`、`assets/ui/samurai/textures/`、`tools/ui/generate_residence_art.py` | 室内楼层、坐垫、兵装图集、无缝材质贴图与离线像素生成器 |
| `scenes/ui/components/character_index.tscn`、`party_lineup.tscn`、`scripts/views/character_card*.gd`、`party_drag_slot.gd` | 名录检索、浮纸卡片与拖放编队槽 |
| `scripts/views/pixel_actor.gd`、`character_library.gd`、`codex_stage.gd` | 像素密度、共用镜头与山水舞台 |

注意：部分养成操作节点在 `_ready()` 运行时移入 `Journal/Body/Actions` 以复用原有 `game_ref` 绑定，编辑时请结合脚本检查最终节点层级。

## 验证

```sh
Godot --headless --path . --script tests/ui/test_roster_drag.gd
Godot --headless --path . --script tests/ui/test_ui_polish.gd
Godot --path . --script tools/ui/preview_roster_redesign.gd -- --smoke-test --drag-smoke
Godot --path . --script tools/ui/preview_floating_cards.gd -- --smoke-test
```

均使用隔离存档，截图写入 `.local/artifacts/`；完整验收流程见 [检查与验收](../development/testing.md)。
