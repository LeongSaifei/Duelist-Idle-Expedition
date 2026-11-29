# 角色图鉴 · 图录数据与旧居所怪物页说明

[界面文档](README.md) · [图鉴](codex-system-design.md) · [旅团整备](roster-preparation.md) · [美术资料](../animation/README.md)

> 现行游戏已将图鉴独立为第 8 页 **图鉴**（营地顶栏「图鉴」标签 / 快捷键 `8`，详见 [图鉴系统设计](codex-system-design.md)）；居所（`residence_page.gd`）已移除旧版怪物页（`monster_page`），专注旅团整备。本页保留角色名称表、展示文案、图录资源与独立画廊组件（`enemy_gallery.tscn`）的维护说明。

## 怪物档案

- 左栏陈列 50 种怪物的实时像素动画预览。已登场条目按首次遭遇顺序排列，其余按图录顺序排列。
- 中栏沿用程序水墨山水背景（`codex_stage.gd` / `character_portrait.gd`）与待机姿态；人物页本身现已升级为多楼层和风町家室内大厅（见 [旅团整备](roster-preparation.md)）。右栏优先展示生命、攻击、攻击间隔与射程，并在同一张表列出招式名。故事区只放角色原话或背景。
- 已登场条目使用该怪物首次出现的关卡和波次，按队伍平均 1 级调用远征战斗公式。尚未登场的条目在 `data/characters.json` 的 `profile.reference_class` 登记，界面注明其职业参考值。

## 数据与资源

人物卷按职业、魔物卷按族群筛选。两卷从 `data/characters.json` 取得正式名和归属。

`data/characters.json` 按完整 ID 维护图鉴资料。人物的 `profile` 保存招式名 `skill_name` 和图鉴故事 `story`，可选 `action` 指定代表动作。故事区直接展示叙事和角色原话。魔物也使用招式名和图鉴故事，角色表可保留补充短文 `lore`，首次遭遇数值取自远征配置。职业部署定位和战斗属性由职业及业务模型提供。

完整图鉴运行时读取 `assets/characters/gallery_catalog.json`，每个角色文件夹同时存放 PNG、动画定义与独立场景。显示时按 `pixel_density` 保持体型比例。当前资源统计与颜色来源见 [美术资料](../animation/README.md)，具体动作、FPS 和循环以图录及 SpriteFrames 为准。

新增资源先遵循 [素材整理规范](../ASSET_ORGANIZATION.md) 和 [角色处理工具](../../tools/sprite_cleanup/README.md) 中的发布流程。当前 HD 正式素材保留滤镜前原色，不应为了更新图鉴批量执行旧调色流程。发布后更新展示文案、重新导入并运行图录与界面检查。

## 在编辑器中修改

- 独立的 `enemy_gallery.tscn` 供美术预览与动作检查使用，通过 `character_portrait.gd` 共用程序山水背景（早期独立插画封面 `assets/ui/cards/` 与居所旧怪物页 `monster_page` 均已随全像素化与独立《图鉴》退役清理）。
