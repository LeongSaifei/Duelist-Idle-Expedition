# 本阵庭院与三厅室内

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [文档首页](../README.md)

本阵页面（`scenes/ui/pages/camp_page.tscn`）在 `1120 × 700` 无顶栏画布上采用 **「三建筑活态庭院总览 + 三厅全幅拟物室内/抽屉」** 架构，遵循 [界面设计理念与视觉规范](design-principles.md) 的无边框材质光影与渐进披露准则。

## 空间与交互结构

- **庭院总览（默认态）**
  - 背景由 `scripts/views/camp_estate_backdrop.gd` 绘制：通铺 12 阶像素昼夜天幕（弯月/星点/旭日/飘云）、近景和风白壁瓦塀围墙（石基、灰泥墙、杉木立柱、黑瓦顶）、松林剪影与四季夹道庭木。
  - 前景由 `scripts/views/camp_overview_art.gd` 与 `scripts/views/camp_buildings_procedural.gd` 呈现三栋随营火等级 5 档联动演化的建筑：左侧土蔵库房、中央本阵主殿（配合 Lv.1–39 原创图集与窗光/屋面天气图集、像素炊烟与升级星芒）、右侧招贤茶寮，以及石灯笼和等比站立的活态 `PixelActor` 来访者。
  - 底部 **檐廊控制条（`VerandaDock`）**：左侧展示小时金币/木材产出与自动入库进度槽；右侧提供 `营建`、`招贤`、`库房` 三枚无边框像素木牌钮（可扩建时 `营建` 右上角显示金点提示）。本阵专属按钮、朱印与木牌由 `scripts/views/camp_craft_buttons.gd`（`CampCraftButtons`）以 2px 阶梯像素轮廓与无描边材质统一绘制（含 `hanko_seal`、`teahouse_seal`、`eave_tag`、`return_pass`、`ledger_tag`、`blueprint_scroll` 等器物样式）。
- **三厅子视图与统一导航**
  - 点击庭院建筑实体或底部檐廊按钮即可进入对应子视图；三个子视图共用左上角「庭院」返回木牌与右上角三厅木质切换器（「库房」·「主殿」·「招贤」），支持障子门转场动画与嵌套 `Esc` 返回（先收抽屉/子厅再关窗口）：
    - **【本阵主殿（`expansion`）】**：左侧庭院聚光主屋，右侧滑出深胡桃木「本阵主殿」抽屉（`396px`），承载等级跃迁、升级收益、所需资材与缺口、铺满宽度的 `扩建本阵` / `前往远征` 行动按钮，以及 2×2 营地规模内凹格（修习上限 / 出征席位 / 旅团名额 / 职业种类）。
    - **【土藏库房（`store`）】**：切换至全幅 `1120 × 700` 拟物土蔵库房室内舞台（`scripts/views/camp_storehouse_stage.gd`、`storehouse_interior_art.gd`、`storehouse_bay_container.gd`、`storehouse_interior.gdshader`），以 `560 × 350` 2× 近邻像素绘出 8 个实体货格（金库 + 6 种材料架 + 秘银星台，未投产零库存货格微暗），随实际库存分 3 档堆叠物资（`storehouse_goods_atlas.png`），并配动画运货推车（`storehouse_handcart.png`）、入库弹跳与木牌上方 `+N` 浮字，以及离线收益与「账簿」浮窗入口。
    - **【招贤茶寮（`visitors`）】**：切换至全幅 `1120 × 700` 全景茶寮室内舞台（`scripts/views/recruit_teahouse_stage.gd`、`recruit_teahouse_art.gd`、`recruit_teahouse.gdshader`），来访者以活态 `PixelActor` 站立于茶寮坐席间，点击候选人滑出右侧 `332px`「招贤帖」抽屉（`scripts/views/camp_recruit_dossier.gd`），展示拜帖、天赋、`入团后产出：XX` 与招募/刷新天赋操作。

## 素材、数据与预览

- 室内像素素材位于 `assets/ui/samurai/camp/`（`storehouse_interior.png`、`storehouse_goods_atlas.png`、`storehouse_handcart.png`、`teahouse_interior.png`），离线生成器为 `tools/ui/generate_camp_interior_art.py`（复用 `generate_residence_art.py` 的色板与抖动原语）。
- 招募、扩建、刷新天赋和离线记录继续走 `GameView / Controller` 原有通路，不改变经济、离线结算或招募规则；金币与木材小时产出、费用缺口与区域上限均直接取自模型快照。
- 管理窗口统一锁定 `1120 × 700` 单一固定画布尺寸（见 `scripts/views/window_layout.gd`），小屏显示器按比例整体缩放画布而不重排布局。
- 减少动态效果会暂停主屋窗光、炊烟、天幕飘云、运货推车与来访者待机动画，并跳过障子门转场。

隔离预览命令（不读写玩家存档，输出到 `.local/artifacts/camp-management/`）：

```sh
Godot --path . --script tools/ui/preview_camp_management.gd -- --smoke-test
```
