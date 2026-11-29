# 全游戏统一术语词典与文案规范

[文档导航](README.md) · [接口清单](INTERFACES.md) · [界面设计理念与视觉规范](UI/design-principles.md) · [字体规范](UI/typography.md)

本规范确立《远征旅团》全游戏唯一权威术语词典与文案接口约定，覆盖代码模型、界面视图、场景文案、数据图录与项目文档。

- **运行时术语唯一真相源**：[glossary.gd](../scripts/contracts/glossary.gd)（纯静态契约，零视图依赖、零磁盘 I/O）
- **运行时文案格式唯一真相源**：[copy_format.gd](../scripts/contracts/copy_format.gd)（等级、数量、符号、资材包与按钮长度契约）
- **运行时文案**按用途维护在 [data/copy](../data/copy/)。共用说明沿用 `CopyCatalog` 接口。
- **100 位角色/魔物正式名唯一真相源**：[sprite_list.xlsx](animation/sprite/sprite_list.xlsx)（经 `python3 tools/sprite_cleanup/sync_character_names.py` 生成 [character_names.gd](../scripts/models/character_names.gd)）
- **自动化防漂移门禁**：`python3 tools/check_glossary.py --docs` 与 `tests/test_runner.gd::_test_glossary_and_copy()`

---

## 一、四大命名与文案核心原则

1. **和风雅称**：统一江户/和风手账与匠造质感，禁用西幻或现代网游漂移词（如 `竞技场`、`背包`、`圣职`）。
2. **易懂优先**：不堆砌生僻字，玩家无需查阅说明即可一眼理解含义（如 `星尘 / 灵灰 / 琥珀`、`重卫 / 弓侍 / 祈师 / 术师 / 暗忍 / 统帅`、`甲队 / 乙队`）。
3. **字数精简**：资材、职业、双队与情谊统一以 **2 字** 为主；页面与建筑共用一个名称；按钮坚持单动词或「动词 + 简宾语 ≤ 4 字」（契约上限 6 字）。
4. **接口单源**：模型、视图与测试必须通过 `Glossary` 与 `CopyFormat` 读取术语与拼装格式，禁止在业务脚本中私造重复常量表或散落硬编码资材名。

---

操作提示沿用按钮上的动词。例如，确认「熔毁」时说明刀铭会消失及返料比例，完成后用「已熔毁」反馈结果。

## 二、权威术语词典

### 1. 八大资材（`Glossary.RESOURCES` / `RESOURCE_ORDER`）

按固定展示顺序排列，全部严格 2 字：

<!-- glossary:resources:begin -->

| 内部 ID | 正式名 | 图标键 | 用途 | 淘汰词 |
| --- | --- | --- | --- | --- |
| `gold` | **金币** | `coin` | 招募、修习与营火扩建 | — |
| `wood` | **木材** | `wood` | 营地通用建材 营火扩建与弓侍强化 | — |
| `iron` | **铁锭** | `iron` | 重卫甲料 装备强化与营火扩建 | — |
| `hide` | **兽皮** | `hide` | 暗忍轻甲料 装备强化 | — |
| `dust` | **星尘** | `dust` | 术师法术料 装备强化 | ~~晶尘~~ |
| `ash` | **灵灰** | `ash` | 祈师祝祷料 装备强化 | ~~圣灰~~ |
| `amber` | **琥珀** | `amber` | 统帅甲胄料 装备强化 | ~~琥珀脂~~ |
| `metals` | **秘银** | `metal` | 突破与觉醒 星台每 12 小时凝 1 枚 | — |

<!-- glossary:resources:end -->

> **内联图标防误伤约定**：`ResourceText` 统一读取 `Glossary.RESOURCES` 与 `Glossary.resource_regex_pattern()`，自动排除珍玩「琥珀挂坠」等含资材字的复合专名（庭院柴犬正式名亦已避撞定为「小珀」），避免误转为资材图标。

### 2. 职业、系谱、立绘与角色正式名规范（`Glossary.JOBS` / `Data.VISUAL_POOLS` / `sprite_list.xlsx`）

为防止开发与文档中混淆「槽位」「职业」「系谱」「立绘」「角色名」，全项目统一遵守以下四层语义边界：

| 概念 | 代码字段 / 来源 | 负责什么 | 数量 / 范围 |
| --- | --- | --- | --- |
| **槽位（Slot）** | `Data.SLOTS`、`member.id` | 旅团编制位置与存档主键（可重复职业，绝不重复立绘） | 12 槽（`knight`～`warden` + `s7`～`s12`） |
| **职业（Job / Archetype）** | `Glossary.JOBS`、`member.archetype`、`Data.HEROES` | **战斗与养成数值模板**：基础属性、成长曲线、技能、专精路线与专属材料产出线 | 6 大可玩职业 |
| **系谱（Group / Lineage）** | `character_names.gd::GROUPS`、`visual_id` 第二段 | **美术与图鉴大类分类**：决定图鉴筛选签与像素栖境底景 | 人类 7 系谱（武士 / 骑士 / 术士 / 射手 / 刺客 / 武僧 / 炼金）<br>魔物 6 系谱（沼泽 / 亡灵 / 虚空 / 机巧 / 深海 / 炼狱） |
| **立绘与角色正式名（Visual & Formal Name）** | `visual_id`、`character_names.gd::NAMES`（由 `sprite_list.xlsx` 生成） | **具体角色的外观、像素动画与唯一正式名**（格式 `阵营/系谱/角色`） | 现役 100 位（50 人类 + 50 魔物），50 位人类均接入可招募立绘池 |

#### 关系图与核心规则

```mermaid
flowchart LR
    G["美术系谱 (GROUPS)\n人类 7 类 / 魔物 6 类"] -->|"一对多（文件夹与图鉴栖境）"| V["具体立绘 (visual_id)\n50 人类角色各带唯一正式名"]
    S["旅团槽位 (12 槽)\nknight..warden, s7..s12"] -->|"1 槽绑定 1 职业（可重复）"| J["可玩职业 (6 模板)\n属性 / 技能 / 专精 / 专属材料"]
    S -->|"1 槽绑定 1 立绘（全局唯一）"| V
    J -.->|"六个职业立绘池 (VISUAL_POOLS, 共 50 张)"| V
```

- **唯一显示名铁律（禁止重名、禁止显示 `nickname`）**：招贤馆、居所、远征、战斗、战报与招募账本统一经 `Data.slot_hero()` / `Data.visual_name()` 展示该槽位 `visual_id` 在 `character_names.gd::NAMES` 中的**唯一正式名**。因 12 槽位立绘全局互不重复且可招募立绘正式名两两唯一，招贤馆与旅团绝不会出现重名角色。旧版 `slots[id].name`（`nickname` / `HIRE_NAMES`）**仅为历史存档结构兼容字段，严禁在任何界面、战斗或日志中作为角色显示名**。
- **系谱与职业并非一对一**：
  - 一个系谱可分属多个职业（如 `Knight` 骑士系谱同时支撑 **重卫、祈师、统帅** 3 个职业）；
  - 一个职业也可跨系谱借用立绘（如 **统帅** `warden` 池中第 3 张立绘为 `Samurai` 武士系谱的 **战将** `Humans/Samurai/Warlord`）；
  - 居所卷宗副标题按成员职业 ID 使用 `Glossary.job_name()`，图鉴人物卷筛选按 `visual_id` 第二段的美术系谱归类。
- **单真相源协作纪律**：修改角色正式名必须只改 [sprite_list.xlsx](animation/sprite/sprite_list.xlsx) 并运行 `python3 tools/sprite_cleanup/sync_character_names.py` 重新生成 `character_names.gd`；并行分支同步 `.xlsx` 时须基于主分支最新表增量更新，禁止用旧分支 `.xlsx` 整表覆盖把 6 大职业名冲回淘汰词。

#### 六大可玩职业与立绘池示例

与 100 位角色表保持零重名（`术士` 留给 `Humans/Warlock/Warlock`，`影忍` 留给 `Humans/Assassin/Shinobi`，`影刃` 留给 `Humans/Assassin/ShadowBlade`）：

<!-- glossary:jobs:begin -->

| 职业 ID | 正式名 | 专属材料 | 模板系谱 | 立绘池前三项 | 淘汰词 |
| --- | --- | --- | --- | --- | --- |
| `knight` | **重卫** | 铁锭（`iron`） | 骑士 | **重卫**（`Humans/Knight/Bulwark`）、**禁卫**（`Humans/Knight/Guardian`）、**十字军**（`Humans/Knight/Crusader`） | ~~铁卫~~ |
| `ranger` | **弓侍** | 木材（`wood`） | 射手 | **弓侍**（`Humans/Ranger/Marksman`）、**狙击手**（`Humans/Ranger/Sharpshooter`）、**风行者**（`Humans/Ranger/Windrunner`） | ~~神射手~~ |
| `cleric` | **祈师** | 灵灰（`ash`） | 骑士 | **祈师**（`Humans/Knight/Paladin`）、**异端审判**（`Humans/Knight/Inquisitor`）、**执旗官**（`Humans/Knight/Banneret`） | ~~圣骑~~、~~圣职~~ |
| `mage` | **术师** | 星尘（`dust`） | 术士 | **术师**（`Humans/Warlock/Sorcerer`）、**火炎术士**（`Humans/Warlock/Pyromancer`）、**术士**（`Humans/Warlock/Warlock`） | — |
| `rogue` | **暗忍** | 兽皮（`hide`） | 刺客 | **暗忍**（`Humans/Assassin/Assassin`）、**决斗家**（`Humans/Assassin/Duelist`）、**影忍**（`Humans/Assassin/Shinobi`） | — |
| `warden` | **统帅** | 琥珀（`amber`） | 骑士 | **统帅**（`Humans/Knight/Commander`）、**战将**（`Humans/Samurai/Warlord`）、**破军**（`Humans/Samurai/Kensei`） | ~~统领~~、~~守望~~ |

<!-- glossary:jobs:end -->

### 3. 管理页面、营地建筑与室内子厅（`Glossary.PAGE_NAMES` / `CAMP_HALLS`）

导航、页面、牌匾、提示和正文统一使用下表名称。脚本用 `Glossary.page_name(id)`，JSON 用 `[[term:PAGE_NAMES/id]]`。本阵各厅用 `CAMP_HALLS`，其中商铺直接复用页面名。

<!-- glossary:pages:begin -->

| 键名 | 统一名称 | 默认快捷键 | 淘汰词 |
| --- | --- | --- | --- |
| `expedition` | **远征** | `1` | — |
| `roster` | **居所** | `2` | — |
| `camp` | **本阵** | `3` | — |
| `pvp` | **道场** | `4` | ~~竞技场~~、~~演武道场~~、~~演武~~ |
| `settings` | **设置** | `5` | ~~案头书斋~~、~~旅途设置~~ |
| `achievements` | **功绩阁** | `6` | ~~功绩~~、~~成就册~~、~~功绩绘马阁~~ |
| `almanac` | **历书** | `7` | ~~营地历书~~ |
| `codex` | **图鉴** | `8` | ~~异闻博物帖~~、~~异闻博物贴~~、~~异闻图鉴~~ |
| `forge` | **锻造坊** | `9` | ~~兵装锻造坊~~、~~兵装锻坊~~、~~锻坊~~、~~兵装~~、~~兵装炉坊~~、~~兵装工坊~~、~~兵装二炉~~ |
| `bag` | **行囊** | `B` | ~~随身行囊~~、~~背包~~ |
| `shop` | **商铺** | `0` | ~~万屋商铺~~、~~万物商铺~~、~~万屋~~、~~杂货铺~~、~~万屋货摊~~ |

<!-- glossary:pages:end -->

- **同词辨义**：锻造坊是场所，角色穿戴的物品称装备，JSON 用 `[[term:EQUIPMENT_NAME]]`。功绩和演武仍可用于描述事迹和习武，也可出现在既有专名中。阿铃的正式称号保留「万屋女将」。
- **语义区分**：聚落整体称 **营地**，核心建筑与室内总览称 **本阵**，等级扩建核心称 **营火**；成员集合称 **旅团**，名册称 **花名册**。
- **迎新帖常驻地址**由 `Glossary.camp_venue_name()` 按作息场所 ID 引用本表中的正式页面或厅名。
- **本阵通俗表达约定**：扩建预览称 **蓝图 / 当前**（~~普请蓝图~~、~~现貌~~）、上限状态称 **当前上限已满**（~~本境已筑成~~）、招贤按钮称 **招募**（~~聘~~）、成员产出称 **产出**（~~入帐产出~~）、无人可招称 **暂无可招募成员**（~~群贤皆已归帐~~）、节日交互称 **节庆祈福**（~~岁时礼仪~~）、每日互动次数在悬停提示写作 **今日互动次数（茶兴） 余 N/M**；NPC 互动按钮统一走 `CampNpcs.action_plain_ui()` 白话短称（**打招呼 / 再聊聊 / 玩一局 / 逗逗它 / 送礼 / 心愿送礼 / 送礼盒 / 帮个忙 / 请喝一杯 / 请教 / 打听消息 / 领御守 / 领信物 / 看档案 / 叫醒 / 围炉煮茶**），严禁只放生僻四字文言且缺少悬停说明。
#### 本阵室内五厅

商铺沿用页面名。

<!-- glossary:halls:begin -->

| 厅堂 ID | 统一名称 | 淘汰词 |
| --- | --- | --- |
| `expansion` | **主殿** | — |
| `store` | **库房** | ~~土藏库房~~、~~土蔵库房~~ |
| `visitors` | **招贤馆** | ~~招贤茶寮~~ |
| `neighbors` | **茶亭** | ~~町街茶亭~~、~~邻里茶话~~、~~暖廊~~ |
| `shop` | **商铺** | ~~万屋商铺~~、~~万物商铺~~、~~万屋~~、~~杂货铺~~、~~万屋货摊~~ |

<!-- glossary:halls:end -->

### 4. 双队并行编制（`Glossary.TEAM_NAMES`）

<!-- glossary:teams:begin -->

| 队伍下标 | 存档字段 | 正式名 | 淘汰词 |
| --- | --- | --- | --- |
| `0` | `party` | **甲队** | ~~一队~~ |
| `1` | `party_b` | **乙队** | ~~二队~~ |
| `-1`（未编入） | — | **备战** / **备战席** | — |

<!-- glossary:teams:end -->

### 5. 邻里情谊六阶（`Glossary.BOND_TITLES`）

提示、说明和对白模板可写 `[[term:RESOURCES/gold]]`、`[[term:VERBS/train]]` 等术语引用。游戏先解析术语，再填入 `%d`、`{neighbor}` 等运行时参数。正式名修改后，使用对应引用的句子会随游戏重启更新。新增或迁移时用词典里的类别和 ID，避免给剧情原句批量替换同形字。

嵌入资材图标时写 `[[icon:gold]]`、`[[icon:wood]]` 等资源 ID，例如 `获得 %d [[icon:gold]]`。原有数量占位符照常保留。正文、结账签和奖励预览用 `ResourceText`，实际资材缺口用 `ResourceTooltip.set_shortages()`，遵守[悬停提示规范](UI/design-principles.md#tooltip-悬停提示)。图标来自现有资材素材，普通标签和账本会回退为资材正式名。需要同时显示名称时，可搭配 `[[term:RESOURCES/gold]]`。折扣比例、未知材料类别和专名按各自的含义保留。

**情谊数值对玩家保密。** 对白、悬停提示、按钮、飘字、图鉴、物品说明和账本均不得显示当前情谊点数、单次增减、升阶所需点数或倍率。玩家通过邻里的反应和关系称号探索变化。界面可显示已达到的情谊阶位，开发文档中的点数仅供实现与测试。

关系维度统一称 **情谊**（淘汰 ~~好感~~），六阶统一 2 字：

<!-- glossary:bonds:begin -->

| 等级 | 门槛 | 称号 | 淘汰词 |
| --- | --- | --- | --- |
| Lv.0 | 0 | **初见** | ~~萍水相逢~~ |
| Lv.1 | 20 | **初识** | — |
| Lv.2 | 50 | **熟络** | — |
| Lv.3 | 100 | **知交** | — |
| Lv.4 | 180 | **莫逆** | — |
| Lv.5 | 300 | **挚友** | ~~营地挚友~~、~~契友~~ |

<!-- glossary:bonds:end -->

初见会收录到图鉴邻里卷。知交解锁手记并提高营地产出，挚友解锁专属信物。

### 6. 天赋五档、属性名与统一操作动词

角色升级用「修习」，提高装备等级用「强化」，学习工坊技艺用「研习」。下表也包含锻造坊与商铺的工位。

<!-- glossary:labels:begin -->

| 术语 ID | 正式名 |
| --- | --- |
| `TALENT_TIERS/weak` | 偏弱 |
| `TALENT_TIERS/plain` | 普通 |
| `TALENT_TIERS/good` | 良好 |
| `TALENT_TIERS/great` | 出众 |
| `TALENT_TIERS/peerless` | 绝世 |
| `STATS/hp` | 生命 |
| `STATS/atk` | 攻击 |
| `STATS/def` | 护甲 |
| `STATS/spd` | 攻速 |
| `STATS/range` | 射程 |
| `STATS/cost` | 费用 |
| `VERBS/train` | 修习 |
| `VERBS/enhance` | 强化 |
| `VERBS/breakthrough` | 突破 |
| `VERBS/spec` | 专精 |
| `VERBS/awaken` | 觉醒 |
| `VERBS/reroll` | 洗练 |
| `VERBS/recruit` | 招募 |
| `VERBS/deploy` | 出征 |
| `VERBS/retry` | 再战 |
| `VERBS/retreat` | 撤退 |
| `VERBS/claim` | 领取 |
| `VERBS/smelt` | 转料 |
| `VERBS/inscribe` | 铭刻 |
| `VERBS/refine` | 精锻 |
| `VERBS/salvage` | 熔毁 |
| `VERBS/research` | 研习 |
| `VERBS/brew` | 熬制 |
| `VERBS/apply_oil` | 涂抹 |
| `VERBS/buy` | 购入 |
| `VERBS/sell` | 寄售 |
| `VERBS/use` | 使用 |
| `FORGE_STATIONS/smelt` | 熔炉 |
| `FORGE_STATIONS/inscriptions` | 刀铭 |
| `FORGE_STATIONS/doctrines` | 技艺 |
| `FORGE_STATIONS/oils` | 药油 |
| `SHOP_STATIONS/daily` | 特惠 |
| `SHOP_STATIONS/staples` | 百货 |
| `SHOP_STATIONS/sell` | 寄售 |
| `SHOP_STATIONS/caravan` | 行商 |

<!-- glossary:labels:end -->

### 7. 行囊与商铺物品、锻件与挚友信物

物品名优先写清用途或器物本身。补给按效果命名，礼物、珍玩和信物用常见的材料或器物名，长度随内容调整。物品正式名来自 [item_names.json](../data/copy/item_names.json)，由 `Glossary.ITEMS` 读取。信物效果与获取条件见 [营地邻里与挚友信物](gameplay/CAMP_NPCS.md#3-36-位具名邻里与挚友信物全录)。

<!-- glossary:items:begin -->

| 术语 ID | 正式名 |
| --- | --- |
| `ITEMS/timber_bundle` | 松木捆 |
| `ITEMS/sandglass` | 加速沙漏 |
| `ITEMS/fortune_omamori` | 招财符 |
| `ITEMS/artisan_crate` | 材料箱 |
| `ITEMS/reroll_talisman` | 天赋洗练符 |
| `ITEMS/swift_edict` | 寻宝符 |
| `ITEMS/temper_sand` | 刀铭省料砂 |
| `ITEMS/weather_incense` | 祈材线香 |
| `ITEMS/recruit_invite` | 招贤帖 |
| `ITEMS/war_drum_order` | 护油战鼓 |
| `ITEMS/osmanthus_sake` | 桂花酒 |
| `ITEMS/yuzu_brazier_pack` | 柚香炭包 |
| `ITEMS/uji_tea_box` | 茶叶礼盒 |
| `ITEMS/wagashi_box` | 点心礼盒 |
| `ITEMS/whetstone_gift` | 磨刀石 |
| `ITEMS/carved_inu` | 木雕小狗 |
| `ITEMS/sakura_mochi` | 樱花年糕 |
| `ITEMS/furin_chime` | 玻璃风铃 |
| `ITEMS/celadon_censer` | 青瓷香炉 |
| `ITEMS/makie_inro` | 描金药匣 |
| `ITEMS/brocade_tea_jar` | 锦纹茶罐 |
| `ITEMS/amber_netsuke` | 琥珀挂坠 |
| `ITEMS/ancient_mirror` | 古铜镜碎片 |
| `ITEMS/gold_leaf_fan` | 金箔折扇 |
| `ITEMS/sakura_branch_fan` | 樱花团扇 |
| `ITEMS/firefly_lantern` | 萤火虫竹笼 |
| `ITEMS/maple_comb` | 红叶木梳 |
| `ITEMS/snow_crystal_jade` | 雪纹玉坠 |
| `INSCRIPTIONS/ironwall` | 铁壁铭 |
| `INSCRIPTIONS/gale` | 疾风铭 |
| `INSCRIPTIONS/farshot` | 穿云铭 |
| `INSCRIPTIONS/ember` | 炎纹铭 |
| `INSCRIPTIONS/poise` | 迅斩铭 |
| `INSCRIPTIONS/vow` | 护心铭 |
| `OILS/whetstone` | 磨刀油 |
| `OILS/ironwax` | 护甲蜡 |
| `OILS/windbalm` | 疾行膏 |
| `OILS/vermilion` | 破阵油 |
| `DOCTRINES/tempering` | 装备强化 |
| `DOCTRINES/smelting` | 熔炉提纯 |
| `DOCTRINES/engraving` | 刀铭工艺 |
| `DOCTRINES/provisions` | 药油调制 |
| `KEEPSAKES/ks_innkeeper_osuzu` | 木算盘 |
| `KEEPSAKES/ks_blacksmith_genzo` | 铁匠印章 |
| `KEEPSAKES/ks_storyteller_soan` | 说书折扇 |
| `KEEPSAKES/ks_shrine_kaede` | 祈福铃 |
| `KEEPSAKES/ks_child_komame` | 彩纸风车 |
| `KEEPSAKES/ks_watchman_tetsuzo` | 巡夜铜灯 |
| `KEEPSAKES/ks_pet_mikan` | 小猫铃铛 |
| `KEEPSAKES/ks_pet_kohaku` | 小狗项圈 |
| `KEEPSAKES/ks_tea_maiden_hotaru` | 樱花发簪 |
| `KEEPSAKES/ks_monk_genkai` | 檀木念珠 |
| `KEEPSAKES/ks_herbalist_chizuru` | 草药香包 |
| `KEEPSAKES/ks_drummer_raizo` | 道场战鼓 |
| `KEEPSAKES/ks_carpenter_tatsukichi` | 木工墨斗 |
| `KEEPSAKES/ks_child_koume` | 金箔纸鹤 |
| `KEEPSAKES/ks_steward_kurobe` | 库房钥匙 |
| `KEEPSAKES/ks_well_goro` | 竹水瓢 |
| `KEEPSAKES/ks_neighbor_oharu` | 蓝布手巾 |
| `KEEPSAKES/ks_tea_elder_moku` | 陶茶碗 |
| `KEEPSAKES/ks_story_child_kanta` | 小木剑 |
| `KEEPSAKES/ks_forge_hand_shinta` | 铜矿石 |
| `KEEPSAKES/ks_sparrer_kenji` | 白布护腕 |
| `KEEPSAKES/ks_snow_worker_yohei` | 夹炭钳 |
| `KEEPSAKES/ks_snow_child_yuki` | 玻璃雪兔 |
| `KEEPSAKES/ks_leaf_woman_akine` | 红枫书签 |
| `KEEPSAKES/ks_taiko_master_jin` | 木鼓槌 |
| `KEEPSAKES/ks_herb_grandma_sae` | 银杏药罐 |
| `KEEPSAKES/ks_bellows_boy_toru` | 火折子 |
| `KEEPSAKES/ks_arena_kid_ryota` | 道场小旗 |
| `KEEPSAKES/ks_market_woman_kayo` | 秤砣 |
| `KEEPSAKES/ks_guard_toranosuke` | 城门通行牌 |
| `KEEPSAKES/ks_lantern_ayane` | 红漆灯坠 |
| `KEEPSAKES/ks_arena_master_gan` | 石印章 |
| `KEEPSAKES/ks_wandering_monk_ku` | 星纹手杖 |
| `KEEPSAKES/ks_banner_man_kage` | 金线旗穗 |
| `KEEPSAKES/ks_noble_lady_fuji` | 紫藤香盒 |
| `KEEPSAKES/ks_festival_child_maru` | 金鱼面具 |

<!-- glossary:items:end -->

### 8. 营地邻里与远征地域

NPC 的日程与互动见 [营地邻里](gameplay/CAMP_NPCS.md)。

<!-- glossary:neighbors:begin -->

| 邻里 ID | 姓名 | 头衔 |
| --- | --- | --- |
| `innkeeper_osuzu` | 阿铃 | 万屋女将 |
| `blacksmith_genzo` | 源藏 | 炉火铁匠 |
| `storyteller_soan` | 宗安翁 | 说书长者 |
| `shrine_kaede` | 枫 | 守阁巫女 |
| `child_komame` | 小豆 | 风车童子 |
| `watchman_tetsuzo` | 铁造 | 巡夜更夫 |
| `pet_mikan` | 蜜柑 | 檐下橘猫 |
| `pet_kohaku` | 小珀 | 庭院柴犬 |
| `tea_maiden_hotaru` | 萤 | 茶屋花娘 |
| `monk_genkai` | 玄海 | 云游行僧 |
| `herbalist_chizuru` | 千鹤 | 町街药师 |
| `drummer_raizo` | 雷藏 | 演武鼓手 |
| `carpenter_tatsukichi` | 辰吉 | 本阵栋梁 |
| `child_koume` | 小梅 | 捕萤童女 |
| `steward_kurobe` | 九郎兵卫 | 本阵管事 |
| `well_goro` | 五郎 | 汲水伙计 |
| `neighbor_oharu` | 阿春 | 织布邻妇 |
| `tea_elder_moku` | 茂久翁 | 长椅茶客 |
| `story_child_kanta` | 勘太 | 听书小童 |
| `forge_hand_shinta` | 新太 | 运矿学徒 |
| `sparrer_kenji` | 健司 | 演武剑手 |
| `snow_worker_yohei` | 与平 | 铲雪壮工 |
| `snow_child_yuki` | 阿雪 | 堆雪童子 |
| `leaf_woman_akine` | 秋音 | 扫叶清妇 |
| `taiko_master_jin` | 仁助 | 擂鼓师兄 |
| `herb_grandma_sae` | 佐江婆 | 晒药采娘 |
| `bellows_boy_toru` | 彻 | 司炉学童 |
| `arena_kid_ryota` | 良太 | 演武学童 |
| `market_woman_kayo` | 加代 | 市集货娘 |
| `guard_toranosuke` | 虎之助 | 本阵门卫 |
| `lantern_ayane` | 绫音 | 提灯巫女 |
| `arena_master_gan` | 岩翁 | 道场宗师 |
| `wandering_monk_ku` | 空海师 | 苦行禅师 |
| `banner_man_kage` | 景胜 | 掌旗武士 |
| `noble_lady_fuji` | 藤夫人 | 雅席贵妇 |
| `festival_child_maru` | 小丸 | 祭典欢童 |

<!-- glossary:neighbors:end -->

<!-- glossary:regions:begin -->

| 术语 ID | 正式名 |
| --- | --- |
| `REGIONS/0` | 风林 |
| `REGIONS/1` | 秋原 |
| `REGIONS/2` | 古迹 |
| `REGIONS/3` | 苇泽 |
| `REGIONS/4` | 菌窟 |
| `REGIONS/5` | 晶洞 |
| `REGIONS/6` | 霜林 |
| `REGIONS/7` | 雪岭 |
| `REGIONS/8` | 岩谷 |
| `REGIONS/9` | 古垒 |

<!-- glossary:regions:end -->


### 9. 品质四档、珍玩展台、图鉴六卷、功绩分类与岁时气候术语

| 系统域 | 权威正式术语 | 说明 / 淘汰词 |
| --- | --- | --- |
| **物品品质四档**（`BagShop.RARITY_LABELS`） | **凡品**（`common`）、**雅物**（`uncommon`）、**名品**（`rare`）、**秘珍**（`epic`） | 淘汰西幻网游分级（~~普通 / 精良 / 史诗 / 传说~~） |
| **珍玩展台与套组**（`BagShop.CURIO_SETS`） | 展台称 **床之间**（上限 3 件）；防误售称 **珍藏锁**；四套共鸣：**茶席清赏 / 金漆博物 / 星琥寻幽 / 四时风雅** | 展台自动锁住最后 1 件防误售 |
| **图鉴六卷**（`CodexContract`） | **魔物卷 / 人物卷 / 邻里卷 / 器物卷 / 地志卷 / 岁时卷** | 收集三阶态：魔物/人物/邻里称 **未遇见 / 已遇见 / 已收录**；器物卷称 **未拥有 / 曾拥有 / 已拥有**；地志卷称 **未探索 / 探索中 / 已通关** |
| **功绩阁六目分类**（`AchievementContract`） | **全部 / 初立营盘 / 锻兵修习 / 远行千里 / 岁时风物 / 秘闻** | 未解锁秘闻统一遮蔽为 `？？？` / `做到之后才会显现` |
| **历书与岁时气候** | 时间制称 **营历**（现实 20 分钟 = 营历 1 日）；祈天称 **晴天娃娃**（祈晴 / 祈雨）；多日气候称 **季候锋面**（樱吹雪 / 梅雨 / 台风 / 寒潮 / 大雪封山）；天象提示称 **岁时风物笺**；离线结算称 **归营围炉** | — |
| **NPC 对话框与互动**（`CampNpcs.action_plain_ui()`） | 随身小茶托左顶栏只显 **纯净姓名 + 5 枚情谊点 + `Lv.N`**（不拼冗长 `姓名 · 职业`）；互动体力称 **茶兴**（悬停必注 `今日互动次数（茶兴）`） | 悬停任何互动器物必由 `Artifacts.draw_action_slip()` 展示白话说明 + 像素消耗 |

---

## 三、通俗说明文案规范与集中管理（`CopyCatalog`）

**专业术语求「雅而短」，说明文案求「白而明」**：

- **共用说明**写入 [data/copy](../data/copy/) 下对应的用途文件，如 `help.json`、`feedback.json`、`action_errors.json`。各页面通过 `CopyCatalog` 或 `GameText` 选取文案。
- **NPC 对白**的角色专属台词见 [camp_npcs.json](../data/camp_npcs.json)，共用对白和动态风声见 [npc_dialogue.json](../data/copy/npc_dialogue.json)。保留模板中的参数名，如 `{neighbor}`、`{gift}`。按钮和互动说明见 [npc_interactions.json](../data/copy/npc_interactions.json)，浮签复用互动说明。
- **场景默认文案**见 [scenes](../data/copy/scenes/)，按场景、节点路径、属性名查找。场景以 `@copy` 标记待填属性，实例化时读取对应 JSON。移动节点或修改属性时同步更新键。页面动态文字见对应的 `*_ui.json`，成组的显示标签见 [labels](../data/copy/labels/)。修改模板时保留换行、资源图标和格式参数。
- **通俗易懂**：直白讲清「是什么、怎么用、为什么不能点、接下来去哪」，避免在解释性句子里使用生僻文言或装饰性废话。
- **克制不啰嗦**：单条说明/提示尽量一句话讲完，契约自检强制单条非指南文案不超过 75 字且零淘汰词。

## 四、文案格式、标点与接口规范（`CopyFormat`）

| 场景 | 规范格式 | 接口调用 | 正例 / 反例 |
| --- | --- | --- | --- |
| 角色/营火等级 | 统一 `Lv.N`（场景木匾牌除外） | `CopyFormat.level(5)` | `Lv.5`（禁 `LV.5`、`Lv 5`） |
| 装备强化等级 | 居所卷宗用 `Lv.N`，其他使用通用 `+N` 格式的界面沿用原格式 | `CopyFormat.level(3)` / `CopyFormat.gear_level(3)` | `Lv.3` / `+3` |
| 实体刀铭名称 | 基础名后直接接 `I`、`II` 或 `III` | `CopyFormat.inscription_name("疾风铭", 1)` | `疾风铭I` |
| 中文句中计数 | 阿拉伯数字与前后汉字各留一个半角空格 | 文案模板 | `欢迎 4 位新邻里` |
| 数量 / 次数 | 乘号 `×`（U+00D7） | `CopyFormat.count(4)` | `×4`（禁 `x4`、`*4`） |
| 折扣 / 负增量 | 数学减号 `−`（U+2212） | `CopyFormat.percent_delta(-15)` | `−15%`（禁连字符 `-15%`） |
| 演进 / 前后对比 | 箭头 ` → ` | `CopyFormat.arrow_step("Ⅰ", "Ⅱ")` | `Ⅰ → Ⅱ` |
| 并列信息 | 单个三分之一字宽空格 `U+2004`，8–12 px 字号下至少 3 个画布像素 | `CopyFormat.meta(a, b)` 或 `CopyFormat.join_meta([a, b, c])` | `锻造坊 熔炉` |
| 精确大数 | 三位逗号分隔 | `CopyFormat.amount_exact(123456)` | `123,456` |
| 紧凑大数 | `K / M / B / T` | `CopyFormat.amount_compact(12500)` | `12.5K`（悬停展示精确值） |
| 资材集合 | 严守 `Glossary.RESOURCE_ORDER` | `CopyFormat.resource_bundle(dict)` | `金币 100 星尘 3 琥珀 2` |
| 成员状态签 | 等级 + 队伍名 | `CopyFormat.member_status(8, 0)` | `Lv.8 甲队` |
| 按钮文案 | 单动作 ≤ 4 字（上限 6 字） | `CopyFormat.is_concise_button(s)` | `再战`、`出征`、`铭刻`（理由放副注或提示） |

玩家可见文案禁用中圆点（`U+00B7`）。JSON 固定模板在并列内容间直接使用一个 `U+2004`，保留格式占位符、图标和换行。脚本拼接两项时用 `CopyFormat.meta(a, b)`，多项用 `CopyFormat.join_meta(parts)`。接口会去除字段首尾空白并跳过空项。读取旧版并列文本时，旧中圆点和旧窄空格（`U+2009`）连同两边的横向空白统一成当前分隔符。游戏窗口标题走词典与文案目录，项目配置里的历史应用名用于定位原有存档目录。

---

## 五、给后续开发者与 AI Agent 的术语治理铁律

> **强制规则**：无论你在新增功能、重构界面、扩展物品/角色/NPC/气候，还是撰写或修改任意文档，只要引入了**新术语**或**调整了既有名称/说明**，都必须按以下「三同步」流程更新词典与代码，**严禁只在某个页面、模型或文档里私自造词**。

### 1. 何时必须更新本词典与运行时契约

满足以下任意一条，即视为触发词典更新义务：

1. **新增或改名系统名词**：资材、职业、页面/建筑/室内子厅/工位、队伍编制、品质档位、图鉴分卷、功绩分类、气候/节庆/系统专名；
2. **新增或改名实体条目**：行囊/商铺物品、刀铭、战备药油、工坊技艺、珍玩套组、挚友信物、营地邻里及其头衔、远征地域、角色/魔物正式名；
3. **新增或改写跨处复用的说明/引导/反馈文案**：操作指南、空态提示、拦截原因、弹窗文案、物品/材料/锻件描述、NPC 互动短称与悬停说明；
4. **淘汰旧词**：任何被替换的旧叫法都应登记进 `Glossary.RETIRED_TERMS`，由门禁防止后续提交或合并把旧词带回仓库。

### 2. 「三同步」强制落地步骤

1. **先改运行时唯一真相源（代码侧）**：
   - 系统与实体术语 → 更新 [glossary.gd](../scripts/contracts/glossary.gd)（同步 `RETIRED_TERMS` 与 `validate_self()`）；
   - 数字、符号与按钮格式 → 复用或扩展 [copy_format.gd](../scripts/contracts/copy_format.gd)；
   - 通俗说明、引导与反馈写入 [data/copy](../data/copy/) 对应的 JSON，保持短句，单条非指南文案 ≤ 75 字；
   - 角色/魔物正式名与系谱 → 只修改 [sprite_list.xlsx](animation/sprite/sprite_list.xlsx) 后运行 `python3 tools/sprite_cleanup/sync_character_names.py`（并行工作树同步 `.xlsx` 时须基于主分支最新表增量合并，严禁旧表整文件覆盖）。
2. **再同步权威文档与业务文档（文档侧）**：
   - 运行 `python3 tools/check_glossary.py --write-docs`，由源码重新生成本页带标记的表格。说明段落按需更新；
   - 同步更新相关玩法文档、界面文档、[版本说明](RELEASE_NOTES.md) 与 [工程目录](development/project-structure.md)，确保文档中的名称、数量与存档版本号与源码 100% 一致。
3. **最后过自动化防漂移门禁（验收侧）**：

CI 在每次 push 和 PR 上检查生成表以及现行 Markdown。词典中登记过的旧称和错称会报出文件、行号和建议写法。普通文档里需要绑定到具体页面、物品或术语 ID 的名称，可在加粗或中文引号后加隐藏标记。CI 会检查标记前的文字是否与 ID 的正式名一致，包括词典尚未登记的错字。

~~~markdown
**道场**<!-- term:PAGE_NAMES/pvp -->
「锻造坊」<!-- term:PAGE_NAMES/forge -->
~~~

本页的术语表由命令生成。新增已知错称或更换术语时，同步更新 `Glossary.RETIRED_TERMS`。

```sh
python3 tools/check_glossary.py --docs
python3 tools/sprite_cleanup/sync_character_names.py --check
python3 tools/check_asset_layout.py
Godot --headless --path . --script tests/test_runner.gd
```

### 3. 严禁触碰的红线

- **禁止重复造表**：视图或模型不得另写硬编码资材名、物品名、NPC 头衔或重复说明句，必须引用 `Glossary` / `CopyFormat` / `CopyCatalog` / `character_names.gd`。
- **禁止回退淘汰词或过时 `nickname`**：界面、战斗、战报与日志统一使用 `visual_id` 对应的唯一角色正式名；禁止把历史存档 `nickname` 暴露给玩家。
- **禁止文言堆砌导致看不懂**：专业术语求「雅而短」，交互按钮与解释说明求「白而明」；凡是玩家点下去会消耗资源或触发机制的互动，必须有清晰的白话说明。
