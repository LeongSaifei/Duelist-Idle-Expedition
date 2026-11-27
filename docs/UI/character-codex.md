# 角色图鉴 · 图录数据与旧居所怪物页说明

[界面文档](README.md) · [异闻图鉴](codex-system-design.md) · [旅团整备](roster-preparation.md) · [美术资料](../animation/README.md)

> 现行游戏已将图鉴独立为第 8 页 **异闻图鉴**（营地顶栏「图鉴」标签 / 快捷键 `8`，详见 [异闻图鉴系统设计](codex-system-design.md)）；居所（`residence_page.gd`）已隐藏旧版左上角「人物 / 怪物」切签，专注旅团整备，并在人物档案中提供「查看异闻传记」直达图鉴。本页保留角色名称表、展示文案、图录资源与共用组件（`monster_page.tscn` / `enemy_gallery.tscn`）的维护说明。

## 怪物档案

- 左栏直接陈列 50 种怪物的独立插画封面。已登场条目按首次遭遇顺序排列，其余按图录顺序排列。
- 中栏沿用程序水墨山水背景（`codex_stage.gd` / `character_portrait.gd`）与待机姿态；人物页本身现已升级为多楼层和风町家室内大厅（见 [旅团整备](roster-preparation.md)）。右栏优先展示生命、攻击、攻击间隔与射程，下方保留代表招式的说明。
- 已登场条目使用该怪物首次出现的关卡和波次，按队伍平均 1 级调用远征战斗公式。尚未登场的条目在 `data/character_almanac.json` 中登记 `reference_class`，界面注明其职业参考值。

## 数据与资源

角色正式名、一级阵营和二级系谱以 `docs/animation/sprite/sprite_list.xlsx` 为唯一来源。修改表格后执行 `python3 tools/sprite_cleanup/sync_character_names.py`，生成 `scripts/models/character_names.gd`；`--check` 校验名称同步和完整图录覆盖。招贤馆、居所、远征、战斗与异闻图鉴统一按 `visual_id` 显示此表中的唯一正式名（历史存档随机 `nickname` 仅保留结构兼容，不再用于显示）；职业、系谱、立绘与 18 位可招募角色完整对照见 [术语词典与文案规范](../GLOSSARY.md)。

`data/character_almanac.json` 保存按完整 ID 区分的展示文案：`summary`、`role`、`skill_name`、`skill`、`advice`、`story`，可选 `action` 指定代表动作。定位、招式和故事属于图鉴设定文案，不写入战斗模型，也不从图像推断生命、伤害、价格或概率。居所使用远征配置计算首次遭遇值。

完整图鉴运行时读取 `assets/animations/characters/gallery_catalog.json`，角色 PNG 位于 `assets/sprites/`，动画定义与独立场景位于 `assets/animations/characters/`。显示时按 `pixel_density` 保持体型比例。当前资源统计与颜色来源见 [美术资料](../animation/README.md)，具体动作、FPS 和循环以图录及 SpriteFrames 为准。

新增资源先遵循 [素材整理规范](../ASSET_ORGANIZATION.md) 和 [角色处理工具](../../tools/sprite_cleanup/README.md) 中的发布流程。当前 HD 正式素材保留滤镜前原色，不应为了更新图鉴批量执行旧调色流程。发布后更新展示文案、重新导入并运行图录与界面检查。

## 在编辑器中修改

- `scenes/ui/pages/monster_page.tscn` 与 `scripts/views/monster_page.gd` 定义居所怪物页的排版和数值展示。
- 人物与怪物共用 `CharacterBrowser` 的索引、舞台和资料面板，并通过 `character_portrait.gd` 使用同一程序山水背景。
- 怪物封面和逐张提示词见 [卡片目录](../../assets/ui/cards/README.md)。运行时按角色完整 ID 加载封面。
- 独立的 `enemy_gallery.tscn` 供美术预览与动作检查使用。
