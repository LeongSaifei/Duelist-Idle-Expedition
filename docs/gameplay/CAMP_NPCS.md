# 营地邻里、活态小人与挚友信物规范文档

[玩法导航](README.md) · [接口清单](../INTERFACES.md) · [本阵设计与接口](../UI/camp-headquarters.md) · [营地天气与四季](CAMP_WEATHER.md) · [成就系统](ACHIEVEMENTS.md) · [设计理念与视觉规范](../UI/design-principles.md)

营地 NPC 系统采用 **「桌面活态生态 × 全建筑漫游 × 36 位具名邻里情谊与信物」** 一体化架构，所有跨层常量、动作协议与快照校验统一收口于契约真相源 [`scripts/contracts/camp_npc_contract.gd`](../../scripts/contracts/camp_npc_contract.gd)：

1. **桌面活态小人表现层（`scripts/views/camp/camp_villagers.gd`）**：在桌面营地条（`CampDock`）运行像素城镇生态，覆盖男女老少四类人群、16 种服饰与四季/天气/风力/气温/昼夜/节庆/天象行为响应，与 36 位具名邻里 1:1 映射，并支持无遮挡悬停微回应与点击寻人。
2. **具名邻里与情谊玩法层（`scripts/models/camp_npcs.gd`、`camp_npc_roster_ext.gd`、`camp_npc_keepsakes.gd`）**：围绕 **36 位**有名有姓的营地邻里与村落灵伴（5 档营地阶梯解锁 `Lv.1 [20] → Lv.6 [+4] → Lv.12 [+4] → Lv.21 [+4] → Lv.30 [+4]`），提供情谊等级（Lv.0–Lv.5）、每日茶兴（默认 6 盏，可借信物升至 8 盏）、14 项互动动作、16 对活态社交与双人茶话评理、四大派系 Lv.3 差异化常驻赋能、每日择一送行御守、**36 件 Lv.5 满级亲赠挚友信物**（收录常驻光环 + 最多 3 件随身佩带特技）、全 9 处建筑场所（含锻造坊与商铺专属驻场交互）零分身漫游与三进实景障子茶亭、双段迎新入场演出及图鉴 **「邻里卷」**（36 条完整收录）。

---

## 1. 系统架构与 MVC 数据流

```mermaid
flowchart LR
    Dock["CampDock / CampVillagers<br/>(桌面小人 / 名签 / 迎新金环)"] -->|"npc_clicked / quick_greet"| GV["GameView 视图根"]
    Venues["6 处实时建筑漫游<br/>(CampVenueNeighbors / CourtyardNeighbors)"] -->|"CampNpcQuickMenu / DilemmaTray"| GV
    Veranda["三进实景障子茶亭<br/>(CampNeighborsStage / NeighborDossier)"] -->|"npc_interact_requested"| GV
    Bag["行囊「信物」页签<br/>(BagPage / BagShop / ItemIcons)"] -->|"bag_equip_keepsake"| GV
    GV -->|"action_requested"| Ctrl["GameController 控制器"]
    Ctrl -->|"perform() + 写盘"| Model["GameModel 玩法模型"]
    Model --> Npcs["CampNpcs + RosterExt<br/>(36人名录 / 作息 / 天时 / 社交)"]
    Model --> Ks["CampNpcKeepsakes<br/>(36信物 / 双层QoL加成)"]
    Model --> Contract["CampNpcContract<br/>(动作 / 动词 / 快照校验)"]
    Model --> Codex["Codex 邻里卷 (36条)"]
    Model --> Save["SaveStore 持久化校验"]
    Ctrl -->|"新快照 + 演出反馈"| GV
    GV -->|"气泡 / 礼匣 / 御守挂件 / 行囊刷新"| Exp["ExpeditionPage 送行御守"]
```

核心架构边界：
- **严格 MVC 单向流**：视图层只读 `GameModel.snapshot()` 副本并发出信号，不直接修改资源、情谊或读写存档；所有互动、迎新确认与信物佩卸统一经 `GameController.perform()` 调用 `GameModel.execute()` 重新校验并执行，成功后回刷快照并由控制器安排保存。
- **零遮挡与节能静默**：`CampVillagers` 保持 `mouse_filter = MOUSE_FILTER_IGNORE` 不拦截建筑入口；窗口隐藏、离页或开启「减少动态效果」时自动暂停非必要补间与动画循环。
- **克制「仅示代价」美学**：所有 NPC 界面遵循 `1120 × 700` 无顶栏固定画布、零外描边胡桃木/和纸材质、`TEXTURE_FILTER_NEAREST` 近邻像素渲染与无角标剧透准则——悬停互动选项时，和纸签依次显示动作说明、适用的回礼和实际消耗。资材统一使用图标，回礼标 `+N`，消耗标 `−N`。礼物名称用简体中文双引号，如“三色团子”。各栏用细竖线隔开，空栏省略，选择前隐藏情谊变化。同乐、对酌和请教的回礼有两种时，分行显示通常和上佳回礼。共赏使用当前天气或节庆的回礼，心愿与托付使用各自条目中的回礼。快捷菜单的悬停签优先显示在菜单上方，空间不足时移到下方。

---

## 2. 模块与文件清单

| 层级 | 文件路径 | 职责 |
| --- | --- | --- |
| 契约 | `scripts/contracts/camp_npc_contract.gd` | 唯一契约真相源：动作 ID、14 动词、9 场所（含 `forge / shop`）、3 进茶亭、14 件实体器物枚举、payload 拼装器及 `validate_snapshot()` 校验器 |
| 模型 | `scripts/models/camp_npcs.gd`、`scripts/models/camp_npc_roster_ext.gd` | 36 位具名 NPC 与灵伴静态目录（精炼和风短句对白）、5 档阶梯解锁、四时辰作息与零跨场景分身调度、夜间安眠/叫醒、16 对社交关系与双人评理（覆盖 28 人）、4 派系 Lv.3 赋能、4 系送行御守、12 节庆与 17 天气/5 天象绘马、逐档迎新队列追踪 |
| 模型 | `scripts/models/camp_npc_keepsakes.gd` | 36 件 Lv.5 挚友信物目录（ID / NPC 双索引 O(1) 查询）、领取/佩带查询、`total_bonuses(state)` 双层轻松挂机/生活品质加成汇总（带软上限）与 `active_bonus_summary(state)` 生效摘要格式化 |
| 模型 | `scripts/models/camp_npc_lines.gd` | 情谊三档问候 + 复聊轻逗（36 × 5 句）与营中大事派系贺词（4 × 4 句），全部 ≤16 字、零括号旁白 |
| 互动执行 | `scripts/models/actions/npc_actions.gd`、`scripts/models/neighbor_interaction.gd` | 动作层校验 `npc_interact`，通过后分别处理围炉煮茶、双人评理或单人互动。单人互动在回写情谊与图鉴后通知界面刷新。 |
| 模型 | `scripts/models/game_model.gd`、`scripts/models/bag_shop.gd` | 处理茶兴、资材和信物佩卸，将派系、御守与信物加成接入营产、强化、远征、沙漏与商铺 |
| 模型/存档 | `scripts/models/codex.gd`、`scripts/models/achievements.gd`、`scripts/services/save_validation/neighbors.gd` | 图鉴「邻里卷」36 条收录与 5 档里程碑；4 项邻里成就；`npc_bonds`（含 `keepsakes`、`equipped_keepsakes`、`dilemmas_done`、`seen_pairs`、`charm_npc_id`、`welcomed_tiers`）白名单防篡改校验与旧档平滑迁移 |
| 视图（像素画与器物） | `scripts/views/camp/camp_npc_sprites.gd`、`camp_npc_portrait.gd`、`camp_tea_artifacts.gd`、`camp_tea_artifact_btn.gd`、`camp_npc_keepsake_icons.gd` | 36 位 `28×36`（猫犬 `28×26`）四态立绘 + 12 节庆头饰；14 件非矩形物理器物与代价签绘制；36 枚 `32×32` 挚友信物像素图标（接入主工作区 `ItemIcons`） |
| 视图（交互与演出） | `scripts/views/camp/camp_npc_quick_menu.gd`、`camp_npc_dilemma_tray.gd`、`camp_welcome_ceremony.gd` | 全建筑就地悬浮小茶托、双人茶话轻抉择暗胡桃木托盘、本阵升级首次归庭非阻塞迎新入场动画与「新邻入营帖」 |
| 视图（三进茶亭与全场景） | `scripts/views/camp/camp_neighbors_art.gd`、`camp_neighbors_stage.gd`、`camp_neighbor_dossier.gd`、`camp_npc_panel.gd`、`camp_courtyard_neighbors.gd`、`camp_venue_neighbors.gd`、`camp_villagers.gd` | 三进专属 `560×350` 茶亭画卷 + 线性实景障子拉门（凹刻青铜引手、悬停微开与 0.25s 合拉转场）、底部素面漆木茶案器物台、全 6 处建筑实时漫游邻里与桌面小人映射 |
| 视图（跨页联动） | `scripts/views/expedition/expedition_page.gd`、`codex_page.gd`、`bag_page.gd`（主工作区） | 远征页右上角随风微摆送行御守；图鉴邻里卷「邻里羁绊」与「挚友信物」状态；行囊「信物」专属分类与 3 格「随身佩带」暗胡桃木条 |
| 美术与测试 | `assets/icons/achievements/npc_*.png`、`tests/ui/test_camp_npcs.gd` | 4 枚 96×96 邻里成就徽章；全链路模型、契约、UI、信物与存档防篡改自动化回归 |

---

## 3. 36 位具名邻里与挚友信物全录

档案、互动与信物内容集中在 [camp_npcs.json](../../data/camp_npcs.json)，包含 36 位邻里、9 处场地与 36 件一一对应的信物。运行时模型读取通过 [启动校验](../../scripts/models/gameplay_catalog.gd) 的只读表，名称按术语词典绑定。按本阵等级 5 档解锁：**Lv.1（20 人）→ Lv.6（+4，共 24 人）→ Lv.12（+4，共 28 人）→ Lv.21（+4，共 32 人）→ Lv.30（+4，共 36 人）**。

| 序号 | NPC ID | 姓名 · 头衔 | 派系 | 解锁 | 常驻建筑 | Lv.5 亲赠挚友信物（收录常驻 / 随身佩带） |
| --- | --- | --- | --- | --- | --- | --- |
| 01 | `innkeeper_osuzu` | 铃子 · 万屋女将 | 町民 | Lv.1 | 居所町家 | **木算盘**<!-- term:KEEPSAKES/ks_innkeeper_osuzu -->（常驻：商铺寄售溢价 +1.5%；佩带：商铺采买折上折 −6%） |
| 02 | `blacksmith_genzo` | 源藏 · 炉火铁匠 | 匠师 | Lv.1 | 锻造坊 | **铁匠印章**<!-- term:KEEPSAKES/ks_blacksmith_genzo -->（常驻：装备强化省金 +1.5%；佩带：装备强化再省金 +8%） |
| 03 | `storyteller_soan` | 宗安 · 庭院说书长者 | 长者 | Lv.1 | 本阵庭院 | **说书折扇**<!-- term:KEEPSAKES/ks_storyteller_soan -->（常驻：营地金木产出 +1.5%；佩带：每日茶兴上限 +1） |
| 04 | `shrine_kaede` | 枫 · 守阁巫女 | 町民 | Lv.1 | 功绩阁 | **祈福铃**<!-- term:KEEPSAKES/ks_shrine_kaede -->（常驻：星台秘银提速 +2%；佩带：星台秘银产出提速 +15%） |
| 05 | `child_komame` | 豆太 · 风车童子 | 町民 | Lv.1 | 居所空地 | **彩纸风车**<!-- term:KEEPSAKES/ks_child_komame -->（常驻：远征结算金木 +1.5%；佩带：远征结算金木 +12%） |
| 06 | `watchman_tetsuzo` | 铁造 · 巡夜更夫 | 匠师 | Lv.1 | 营地长街 | **巡夜铜灯**<!-- term:KEEPSAKES/ks_watchman_tetsuzo -->（常驻：加速沙漏收益 +2%；佩带：加速沙漏收益 +18%） |
| 07 | `pet_mikan` | 蜜柑 · 檐下橘猫 | 灵伴 | Lv.1 | 居所暖檐 | **小猫铃铛**<!-- term:KEEPSAKES/ks_pet_mikan -->（常驻：风雅珍玩掉率 +3%；佩带：远征风雅珍玩掉率 +25%） |
| 08 | `pet_kohaku` | 小麦 · 庭院柴犬 | 灵伴 | Lv.1 | 町街草径 | **小狗项圈**<!-- term:KEEPSAKES/ks_pet_kohaku -->（常驻：远征凯旋额外特产概率 +2%；佩带：远征凯旋额外衔回特产 +20%） |
| 09 | `tea_maiden_hotaru` | 萤 · 茶屋花娘 | 町民 | Lv.6 | 本阵茶亭 | **樱花发簪**<!-- term:KEEPSAKES/ks_tea_maiden_hotaru -->（常驻：邻里情谊增速 +2%；佩带：全营邻里情谊获取 +15%） |
| 10 | `monk_genkai` | 玄海 · 云游行脚僧 | 长者 | Lv.12 | 功绩阁长廊 | **檀木念珠**<!-- term:KEEPSAKES/ks_monk_genkai -->（常驻：星台秘银提速 +2%；佩带：每日茶兴上限 +1） |
| 11 | `herbalist_chizuru` | 千鹤 · 町街药师 | 町民 | Lv.1 | 药草晾檐 | **草药香包**<!-- term:KEEPSAKES/ks_herbalist_chizuru -->（常驻：营地专属材料产出 +2%；佩带：营地五系特产材料 +12%） |
| 12 | `drummer_raizo` | 雷藏 · 演武鼓手 | 匠师 | Lv.1 | 道场 | **道场战鼓**<!-- term:KEEPSAKES/ks_drummer_raizo -->（常驻：远征结算金木 +1.5%；佩带：远征结算金木 +12%） |
| 13 | `carpenter_tatsukichi` | 辰吉 · 本阵栋梁 | 匠师 | Lv.6 | 本阵木作坊 | **木工墨斗**<!-- term:KEEPSAKES/ks_carpenter_tatsukichi -->（常驻：营地金木产出 +1.5%；佩带：营地金木产出 +10%） |
| 14 | `child_koume` | 小梅 · 捕萤童女 | 町民 | Lv.6 | 町街荷塘 | **金箔纸鹤**<!-- term:KEEPSAKES/ks_child_koume -->（常驻：风雅珍玩掉率 +3%；佩带：每日双人茶话评理 +1 次） |
| 15 | `steward_kurobe` | 九郎 · 本阵管事 | 长者 | Lv.1 | 主殿 | **库房钥匙**<!-- term:KEEPSAKES/ks_steward_kurobe -->（常驻：营地金木产出 +1.5%；佩带：营地金木产出 +10%） |
| 16 | `well_goro` | 五郎 · 汲水伙计 | 町民 | Lv.1 | 居所古井 | **竹水瓢**<!-- term:KEEPSAKES/ks_well_goro -->（常驻：营地金木产出 +1.5%；佩带：围炉煮茶省木 −4） |
| 17 | `neighbor_oharu` | 春奈 · 织布邻妇 | 町民 | Lv.1 | 居所长廊 | **蓝布手巾**<!-- term:KEEPSAKES/ks_neighbor_oharu -->（常驻：商铺寄售溢价 +1.5%；佩带：商铺寄售全品溢价 +10%） |
| 18 | `tea_elder_moku` | 茂吉 · 长椅茶客 | 长者 | Lv.1 | 本阵长椅 | **陶茶碗**<!-- term:KEEPSAKES/ks_tea_elder_moku -->（常驻：邻里情谊增速 +2%；佩带：全营邻里情谊获取 +15%） |
| 19 | `story_child_kanta` | 康太 · 听书小童 | 町民 | Lv.1 | 本阵前院 | **小木剑**<!-- term:KEEPSAKES/ks_story_child_kanta -->（常驻：邻里情谊增速 +2%；佩带：每日打听风声上限 +1） |
| 20 | `forge_hand_shinta` | 新太 · 运矿学徒 | 匠师 | Lv.1 | 锻造坊 | **铜矿石**<!-- term:KEEPSAKES/ks_forge_hand_shinta -->（常驻：营地专属材料产出 +2%；佩带：营地五系特产材料 +12%） |
| 21 | `sparrer_kenji` | 健司 · 演武对练手 | 匠师 | Lv.1 | 道场 | **白布护腕**<!-- term:KEEPSAKES/ks_sparrer_kenji -->（常驻：装备强化省金 +1.5%；佩带：装备强化再省金 +8%） |
| 22 | `snow_worker_yohei` | 与平 · 铲雪壮工 | 町民 | Lv.1 | 本阵冬廊 | **夹炭钳**<!-- term:KEEPSAKES/ks_snow_worker_yohei -->（常驻：加速沙漏收益 +2%；佩带：加速沙漏收益 +18%） |
| 23 | `snow_child_yuki` | 雪乃 · 堆雪童子 | 町民 | Lv.1 | 本阵雪庭 | **玻璃雪兔**<!-- term:KEEPSAKES/ks_snow_child_yuki -->（常驻：风雅珍玩掉率 +3%；佩带：远征风雅珍玩掉率 +25%） |
| 24 | `leaf_woman_akine` | 秋音 · 扫叶清妇 | 町民 | Lv.1 | 本阵枫径 | **红枫书签**<!-- term:KEEPSAKES/ks_leaf_woman_akine -->（常驻：邻里情谊增速 +2%；佩带：围炉煮茶省木 −4） |
| 25 | `taiko_master_jin` | 仁助 · 擂鼓师兄 | 匠师 | Lv.6 | 演武鼓台 | **木鼓槌**<!-- term:KEEPSAKES/ks_taiko_master_jin -->（常驻：远征结算金木 +1.5%；佩带：远征凯旋额外衔回特产 +20%） |
| 26 | `herb_grandma_sae` | 佐江 · 晒药采娘 | 匠师 | Lv.12 | 居所药棚 | **银杏药罐**<!-- term:KEEPSAKES/ks_herb_grandma_sae -->（常驻：营地专属材料产出 +2%；佩带：营地五系特产材料 +12%） |
| 27 | `bellows_boy_toru` | 彻 · 司炉风箱童 | 匠师 | Lv.12 | 锻造坊 | **火折子**<!-- term:KEEPSAKES/ks_bellows_boy_toru -->（常驻：装备强化省金 +1.5%；佩带：加速沙漏收益 +18%） |
| 28 | `arena_kid_ryota` | 良太 · 演武学童 | 町民 | Lv.12 | 演武看台 | **道场小旗**<!-- term:KEEPSAKES/ks_arena_kid_ryota -->（常驻：远征凯旋额外特产概率 +2%；佩带：远征结算金木 +12%） |
| 29 | `market_woman_kayo` | 加代 · 市集货娘 | 町民 | Lv.21 | 町街货摊 | **秤砣**<!-- term:KEEPSAKES/ks_market_woman_kayo -->（常驻：商铺招货省金 −3%；佩带：商铺手摇招货省金 −25%） |
| 30 | `guard_toranosuke` | 虎之助 · 本阵门卫 | 匠师 | Lv.21 | 本阵城门 | **城门通行牌**<!-- term:KEEPSAKES/ks_guard_toranosuke -->（常驻：营地金木产出 +1.5%；佩带：营地金木产出 +10%） |
| 31 | `lantern_ayane` | 绫音 · 提灯巫女 | 町民 | Lv.21 | 功绩灯廊 | **红漆灯坠**<!-- term:KEEPSAKES/ks_lantern_ayane -->（常驻：风雅珍玩掉率 +3%；佩带：远征风雅珍玩掉率 +25%） |
| 32 | `arena_master_gan` | 岩吉 · 道场老拳师 | 长者 | Lv.21 | 演武宗席 | **石印章**<!-- term:KEEPSAKES/ks_arena_master_gan -->（常驻：装备强化省金 +1.5%；佩带：装备强化再省金 +8%） |
| 33 | `wandering_monk_ku` | 空海 · 云游苦行僧 | 长者 | Lv.30 | 居所禅院 | **星纹手杖**<!-- term:KEEPSAKES/ks_wandering_monk_ku -->（常驻：星台秘银提速 +2%；佩带：星台秘银产出提速 +15%） |
| 34 | `banner_man_kage` | 景胜 · 掌旗武士 | 匠师 | Lv.30 | 本阵旗台 | **金线旗穗**<!-- term:KEEPSAKES/ks_banner_man_kage -->（常驻：远征凯旋额外特产概率 +2%；佩带：远征凯旋额外衔回特产 +20%） |
| 35 | `noble_lady_fuji` | 藤乃 · 雅席贵妇 | 町民 | Lv.30 | 功绩雅席 | **紫藤香盒**<!-- term:KEEPSAKES/ks_noble_lady_fuji -->（常驻：商铺采买折上折 −1%；佩带：商铺寄售全品溢价 +10%） |
| 36 | `festival_child_maru` | 小丸 · 祭典欢童 | 町民 | Lv.30 | 功绩祭坪 | **金鱼面具**<!-- term:KEEPSAKES/ks_festival_child_maru -->（常驻：邻里情谊增速 +2%；佩带：每日打听风声上限 +1） |

---

## 4. 情谊成长、每日茶兴与全部互动协议

邻里显示名在各自记录的 `name` 维护，称号单独放在 `title`，游戏存档按既有 NPC ID 关联。对白提到其他邻里时可用 `[[term:NPC_NAMES/ID]]`。

**情谊数值对玩家保密。** 对白、悬停提示、按钮、飘字、图鉴、物品说明和账本均不得显示当前情谊点数、单次增减、升阶所需点数或倍率。玩家通过邻里的反应和关系称号探索变化。界面可显示已达到的情谊阶位，开发文档中的点数仅供实现与测试。

### 4.1 情谊等级（`BOND_THRESHOLDS`）

单角色情谊值上限 `9999`，共分 6 档：

| 等级 | 累计情谊 | 称号 | 解锁内容 |
| --- | --- | --- | --- |
| Lv.0 | 0 | 初见 | 首次互动即结识并收录进图鉴「邻里卷」；问候为「生疏」语气 |
| Lv.1 | 20 | 初识 | 开放 **对酌（`toast`）** |
| Lv.2 | 50 | 熟络 | 开放 **请教（`lesson`）**；问候切为「熟络」语气 |
| Lv.3 | 100 | 知交 | 解锁深层 **知交手记**；计入 **四大派系常驻赋能**；开放每日择一 **送行御守（`charm`）**；双灵伴达 Lv.3 解锁秘闻「猫狗双全」 |
| Lv.4 | 180 | 莫逆 | 耗茶兴的 **场所互动 / 雅玩 / 对酌 / 请教 / 共赏回礼翻倍**（`GENEROUS_REWARD_MULT = 2`，不含心愿、托付与问候小礼）；问候切为「挚友」语气 |
| Lv.5 | 300 | 挚友 | 解锁成就 **莫逆之交**；开放该邻里专属 **0 代价桐木礼匣亲赠信物（`keepsake`）** |

> 未达等级的对酌 / 请教器物在茶案与小茶托上**静默隐藏**（`curated_extra_verbs(..., bond_level)`），模型层 `availability()` 同样拒绝（`需「初识」后方可对酌` / `需「熟络」后方可请教`）。

### 4.2 全部 14 项互动动作与 14 件非矩形物理器物

所有互动统一经 `GameModel.execute("npc_interact", payload)` 校验执行，以**营历日（`journey_day()`，现实 20 分钟 = 1 日）**与 **每日茶兴（默认 `6` 盏，信物加成最高 `8` 盏）**控制节律：

| 动作 `verb` | 物理器物（`CampTeaArtifacts`） | 情谊变化 | 代价与营历日限制 | 玩法效果与反馈 |
| --- | --- | --- | --- | --- |
| `greet`（兼容旧 `talk`） | `seal_hanko` → `teacup_poke` | +10 / 复聊 +0 | 首次耗 **1 茶兴**（每人每日 1 次）；复聊 **0 代价** | 每日全营前 3 次附小额回礼；计满后切为青瓷茶碗随时 0 代价轻逗 |
| `play` | `omikuji_box` | +12 ~ +16 | 耗 **1 茶兴**，每人每日 1 次 | 角色专属茶亭雅玩小戏，确定性吉签/绝技评价与回礼 |
| `gift` | `furoshiki_bundle` | +20 / 心愿 +35 | **仅耗物资（0 茶兴）**，每人每日 1 次 | 每日随机 2 位高亮「今日心愿」（赤红锦缎 + 金熨斗折纸角），命中附心愿回礼 |
| `favor` | `favor_scroll` | +22 | **仅耗换物物资（0 茶兴）**，每日随机 2 位发布，每人每日 1 次 | 以富余金/木置换铁锭、星尘、兽皮、琥珀、灵灰等紧缺料 |
| `toast` | `sake_cup` | +16 ~ +24 | 需 **Lv.1**；耗 **1 茶兴 + 金币 ×12~18**，每人每日 1 次 | 按身份差异化（对酌小饮 / 烹茶夜话 / 共饮甜茶 / 赏小零嘴）并附稀有回礼 |
| `lesson` | `craft_lesson` | +15 ~ +25 | 需 **Lv.2**；耗 **1 茶兴 + 轻物资**，每人每日 1 次 | 请教淬火/木艺/辨草/道场/驯宠/古策，有几率顿悟暴击返还锻造料 |
| `rumor` | `rumor_fan` | +8 | **仅耗金币 ×16（0 茶兴）**，全营每日上限 `3` 次（信物可至 `5` 次） | 揭示今日未完成心愿、小托付或下档扩建远客风声 |
| `charm` | `omamori_charm` | +6 | 耗 **1 茶兴**；需 Lv.3+「知交」，**全营每日择一 1 次** | 赐予对应派系送行御守，当日悬于「远征」页右上角实时生效，领毕全营隐去 |
| `keepsake` | `keepsake_box` | +0 | **0 代价**（无代价签）；需 Lv.5「挚友」，**每人限 1 次** | 亲赠该邻里专属 `32×32` 挚友信物收入行囊「信物」栏位，零弹窗静谧收匣 |
| `moment:<key>` | `ema_plaque` | +18 | 耗 **1 茶兴**；仅当实时节庆/天象/天气契合时显现，每人每日 1 次 | 触发 12 节庆 / 17 天气 / 5 天象专属手绘绘马与应景回礼 |
| `venue:<venue_id>` | `seal_hanko` → `teacup_poke` | +14（庭院 +12）/ 复聊 +0 | 首次耗 **1 茶兴**（每人每日 1 次），复聊 **0 代价** | 在全 6 处实时建筑触发场所专属动作、台词与物资回礼 |
| `wake` | `wake_bell` | **−5**（下限 0） | **0 茶兴**，仅深夜安眠时显现 | 叫醒安眠邻里并触发抱怨短句 |
| `all@tea_party` | `brazier_kettle` | 全员 +6 | 耗 **2 茶兴 + 木材 ×10**（信物最低 −6 降至 ×4），全营每日 1 次 | 全廊所有已解锁邻里同步雀跃干盏，一次性群增情谊 |
| `all@dilemma:<pair_id>:<a\|b>` | 桧木评理签（`CampNpcDilemmaTray`） | 支持方 +22 / 另方 −3 | 耗 **1 茶兴**；全营每日上限 `2` 次（信物可至 `3` 次） | 同场社交对之间浮现朱金「议」字木印；支持方赠厚礼并永久解锁图鉴「邻里羁绊」 |

> 第 14 件常驻 0 代价器物 `codex_book`（线装《邻里卷》小册）在 `CampNeighborDossier` 与 `CampNpcQuickMenu` 中一键直达图鉴。

### 4.3 `execute("npc_interact", ...)` 返回协议

成功时统一返回只读反馈字典，经 `GameController` 转发至 `GameView.show_npc_interaction_result(result)` 驱动气泡、粒子与展台反应：

```gdscript
{
	"ok": true,
	"npc_id": String,          # 单个邻里 ID，或 tea_party 时的 "all"，或 dilemma 时的胜出方 ID
	"verb": String,            # 归一化展示动词（如 "wish_gift" / "repeat" / "keepsake" / "dilemma" / "tea_party"）
	"raw_verb": String,        # 原始调用动词（如 "venue:storehouse" / "moment:occasion:hanami"）
	"bond_delta": int,         # 实际情谊增减（已叠加信物 bond_gain 倍率）
	"bond": int,               # 更新后累计情谊（单人动作）
	"bond_level": int,         # 更新后等级 0..5（单人动作）
	"bond_title": String,      # 更新后称号
	"leveled_up": bool,
	"newly_met": bool,
	"already_counted": bool,
	"wish_hit": bool,
	"woken": bool,
	"play_great": bool,        # 暴击评价 / 领御守 / 领信物 / 评理时为 true
	"play_tag": String,        # 评价或器物短签（如 "神算无差" / 信物名）
	"custom_line": String,     # 专属情境对白 / 挚友亲赠寄语
	"reward_text": String,     # 格式化回礼文案
	"partner_id": String,      # 仅 dilemma：另一方 ID
	"partner_delta": int,      # 仅 dilemma：另一方情谊变化（-3..0）
	"partner_line": String,    # 仅 dilemma：另一方委屈短句
	"guests": Array[String],   # 仅 tea_party：全体受惠邻里 ID
	"line_day": int,           # 择句用营历日
	"line_index": int,         # 复聊轻逗轮换序号（累计 talks）
	"news_kind": String,       # 当日首次问候命中的营中大事（expedition / duel / recruit / camp），否则为空
}
```

### 4.4 情境对白优先级（`CampNpcs.contextual_line` / `feedback_line`）

视图统一调用 `CampNpcs.feedback_line(result, env)`：有 `custom_line` 直接使用，否则按回传的 `bond_level / line_day / line_index / news_kind` 择句：

1. `wish_gift` → `gift` → `favor` → `moment`；
2. `repeat`：在原有复聊句与 `CampNpcLines.BOND_LINES` 的 2 句轻逗间按 `line_index` 轮换；
3. 当日首次问候且有 **营中大事**（`news_kind`）→ 按派系贺词（`CampNpcLines.NEWS_LINES`，4 事件 × 4 派系）；
4. `phenomenon`（彩虹/赤月/流萤/流星/满月）→ `late_night` → 天气态（`rain` / `snow` / `fog`）→ `summer_sun`；
5. 平常天时：按营历日交替 **情谊三档专属问候**（生疏 Lv.0–1 / 熟络 Lv.2–3 / 挚友 Lv.4–5，挚友档 2/3 概率）与 `evening` / `clear` 应时问候。

旧版三参调用 `contextual_line(id, env, verb)`（`bond_level < 0`）保持原纯情境行为不变。

### 4.5 营中大事（`CampNpcs.record_news` / `news_today`）

`GameModel` 在 **远征凯旋**（`grant_expedition_reward`）、**决斗首胜**（同上，首次通关决斗关）、**新人入团**（`recruit`）与 **营地扩建**（`upgrade_camp`）时记入 `npc_bonds.news_day / news_kind`；同日多件按 `决斗 > 扩建 > 入团 > 凯旋` 保留更醒目者。每位邻里仅在当日 **首次问候** 时说出贺词，纯文案、零数值影响。

---

## 5. 活态社交网、派系赋能与送行御守（NPC 2.0）

- **16 对具名关系（`CampNpcRosterExt.SOCIAL_PAIRS`，覆盖 28 位邻里）**：源藏↔新太（师徒）、宗安↔康太（爷孙）、铃子↔蜜柑（主宠）、雷藏↔健司（同袍）、枫↔秋音（同门）、豆太↔康太（玩伴）、五郎↔春奈（同僚）、小麦↔铁造（巡夜）、萤↔铃子（茶友）、玄海↔枫（知音）、佐江↔千鹤（药师师徒）、彻↔新太（炉坊同门）、岩吉↔良太（拳缘）、与平↔雪乃（雪友）、虎之助↔景胜（同袍）、九郎↔加代（账友）。每对至少有一个时辰清醒同处一室（回归测试逐对校验）；同建筑清醒同场时静默互抛对白气泡（零弹窗），并可点击两人间朱金 **「议」** 字木印进入 `CampNpcDilemmaTray` 轻抉择。托盘用一句日常问话交代情境，两张签只写可选的做法；悬停显示茶兴消耗与对应选项的资材回礼，选定后揭晓两人的反应。
- **个人天时共赏**：核心 14 人写在 `BASE_NPCS.moments`，扩建 22 人集中于 `CampNpcRosterExt.EXTRA_MOMENTS`（每人 2 条，按人设挑选彩虹 / 流萤 / 满月 / 赤月 / 流星 / 小雪 / 雨 / 雾 / 盛夏），统一经 `CampNpcs.personal_moments_of(id)` 读取。
- **每日心愿公平轮转（`daily_wish_ids`）**：步长取与已解锁人数互质的值，确保每位邻里都会轮到「今日心愿」（60 营历日内每人 3–4 次）。
- **四大派系 Lv.3「知交」常驻赋能（`CampNpcs.faction_blessings`）**：
  - **町民**：营地金木基础产出 `+2%/人`（上限 `+16%`）；
  - **匠师**：营地专属材料产出 `+3%/人`（上限 `+18%`）+ 装备强化省金 `+2%/人`（上限 `12%`）；
  - **长者**：星台秘银提速 `+4%/人`（上限 `+16%`）+ 远征结算金币 `+3%/人`（上限 `+12%`）；
  - **灵伴**：远征凯旋额外衔回特产概率 `+20%/只`（上限 `40%`）。
- **每日择一送行御守（`CampNpcs.active_charm`）**：营火御守（町民：营产 `+10%` / 远征木 `+15%`）、锋刃御守（匠师：远征攻势 `+8%` / 强化省金 `+8%`）、慧眼御守（长者：远征金 `+18%` / 秘银速 `+12%`）、瑞兽御守（灵伴：远征必衔额外特产料 `×1`），静悬于「远征」页右上角随风轻摆。

---

## 6. 36 件满级挚友信物与行囊联动

- **领受仪式**：任意邻里达 **Lv.5（情谊 ≥ 300）** 且未领取时，`CampNeighborDossier` 与 `CampNpcQuickMenu` 显现 0 代价桐木红金水引礼匣 `keepsake_box`（`领信物`）；点击执行 `npc_interact` `<id>@keepsake` 收进行囊、播挚友亲赠短句与金光粒子，领毕礼匣静谧消失。
- **双层混合效果与软上限（`CampNpcKeepsakes.total_bonuses`）**：
  - **收录常驻光环**：全 36 件收入行囊即永久生效微幅轻松挂机与生活品质加成；
  - **随身佩带特技（最多 3 槽）**：通过 `GameModel.execute("bag_equip_keepsake", "<ks_id>")` 自由佩带/卸下，激活茶兴上限 `+1`（上限 `+2`）、风声/茶话上限、围炉省木、沙漏增产、锻造省金、商铺折价/溢价/招货省金、珍玩掉率等特技；
  - **零套利经济守卫**：主工作区 `BagShop` 将商铺总采买折扣硬上限锁定于 `22%`、总寄售溢价硬上限锁定于 `26%`，保证全品类（含今日特惠与铃子 Lv.5）严格满足 `买价 > 卖价`。
- **行囊「信物」专属分类（主工作区 `BagPage` / `BagShop` / `ItemIcons`）**：
  - 位于 `CATEGORY_ORDER` 的「珍玩」之后（`全部 · 资材 · 补给 · 礼盒 · 珍玩 · 信物 · 装备`），全信物 `sellable: false`，绝不进入商铺寄售柜；
  - 切入「信物」时，左侧百宝匣顶部展开 3 格 **「随身佩带（X/3 · 已收 Y/36）」** 暗胡桃木条（点击即卸），下方同步展示实时 **生效总加成摘要**（`CampNpcKeepsakes.active_bonus_summary`，悬停见全项清单）；格子内已佩信物显示朱红 **`佩`** 角标，右侧展台竖印 **`信物`** 并于和纸折笺呈现亲赠挚友、精炼赠言、收录常驻、随身佩带、**「拜访挚友 ›」**（`neighbor_visit_requested` 直达本阵三进茶亭）与底部朱砂佩卸印；
  - 行囊风物礼盒赠礼（`bag_use("gift_npc")`）通过 `BagShop.is_artisan_npc(npc_id)` 覆盖全部 11 位 `匠师`、自动叠加信物 `bond_gain` 增速、封顶 `9999` 情谊并实时触发成就校验与 Lv.5 信物可领提示；
  - 图鉴「邻里卷」详情同步显示 `挚友信物：已藏「XXX」` / `待领受` / `情谊满级亲赠`。

---

## 7. 跨建筑四时辰作息、三进障子茶亭与迎新演出

### 7.1 全 9 处建筑场所零跨场景分身与夜间安眠

- 全 36 位邻里均配置 **晨（05:30–10:30）/ 昼（10:30–16:30）/ 暮（16:30–21:00）/ 夜（21:00–05:30）** 四时辰动线，暴风雨/极端天气自动护送孩童入室；6 处实时漫游建筑（**本阵庭院 / 库房 / 招贤馆 / 居所町家 1F / 道场 / 功绩阁**）任一时辰均保持 `>= 2` 名邻里驻场且**绝不跨建筑分身**，另含 **锻造坊（`forge` · 源藏）**、**商铺（`shop` · 铃子）** 与 **茶亭（`veranda`）** 专属互动与内嵌加成角标。
- 深夜时段（`22:00–05:30`，孩童 `21:00–05:30`）非夜班邻里切换为闭眼 `sleep` 帧与像素 `Zzz`，菜单仅以小月牙示意并呈现青铜摇铃 `wake_bell`。

### 7.2 三进实景障子拉门与素面漆木茶案（`CampNeighborsStage` / `CampNeighborDossier`）

- **三进独立画卷（`CampNeighborsArt`）**：全 36 位邻里分席入座于 **壹进·前廊茶席（0–11）↔ 贰进·花庭别苑（12–23，锦鲤莲池/曲桥/紫藤/踏石道）↔ 叁进·坊肆檐廊（24–35，町家黑瓦/多宝柜/靛蓝茶凳）**。
- **线性实景障子拉门**：取消顶梁按钮，仅于顶梁中央留 3 颗 `3px` 哑光微石定位点；可推障子内缘嵌凹刻青铜「引手」，悬停顺滑微开透隔壁室暖光并浮出竖排和纸室名签，点击障子、`A/D`（`←/→`）或滚轮即触发 **0.25s 实景木格障子合拉转场**（壹进仅右可推、贰进双向可推、叁进仅左可推）。
- **素面漆木茶案器物台**：点击任意邻里升起暗胡桃木漆案，左置素净越前和纸名刺（**36 位各异一字朱印**、五瓣梅纹、单行去处）与线装《邻里卷》，右置 3–5 件非矩形物理器物与自适应 6–8 颗哑光青瓷茶兴微点；左下角立起泥烧炭炉 + 南部铁瓶（`brazier_kettle`）。

### 7.3 双段迎新入场演出与桌面小人气候响应

- **本阵升级迎新（Lv.6 / 12 / 21 / 30）**：桌面 `CampVillagers` 先以暖金光环登场致意；玩家首次归返本阵庭院（`pending_welcome_tier > 1`）时，`CampWelcomeCeremony` 按未迎新最低档位**逐档**播 4 位新邻列阵步入演出与底部「新邻入营帖」（连升多档亦不遗漏任何新邻），帖头显示“欢迎 4 位新邻里”，卡片的常驻地址使用术语词典中的正式场所名。点击“知道了”或按 `Esc` 经 `npc_welcome_ack` 落盘至 `welcomed_tiers`。
- **桌面小人气候矩阵（`CampVillagers`）**：覆盖晴暖夏日太阳伞（`is_summer_sun()`）、大风/严寒/酷暑护送老幼入室、浓雾、小雨/中雨 4 色油纸伞与共伞同行、小雪蓑衣斗笠与铲雪/堆雪孩童、干雷暴、极端天气全员归室（户外 0 人）、傍晚提灯、深夜铁造独巡及 5 大天象（彩虹/流萤/流星/满月/赤月）+ 12 节庆头饰装扮。

### 7.4 四项邻里成就与图鉴「邻里卷」

- **成就（4 项，配 96×96 合规像素徽章）**：`npc_first_greet`（初闻烟火，结识 1 人）、`npc_meet_all`（满城故交，结识 10 人）、`npc_best_friend`（莫逆之交，任一邻里达 Lv.5）、`npc_pet_whisperer`（猫狗双全，蜜柑与小麦均达 Lv.3，秘闻）。
- **图鉴「邻里卷」**：完整收录全部 **36 位**邻里（已识彩色立绘 + 未识/未解锁暗墨剪影与折角封缄，搜索不泄露姓名），含 `codex_n_4 / codex_n_10 / codex_n_14 / codex_n_24 / codex_n_36` 五档里程碑，支持与三进茶亭双向直达及「邻里羁绊」「挚友信物」状态展示。

---

## 8. 存档结构、旧档迁移与防篡改校验

[邻里存档域](../../scripts/services/save_validation/neighbors.gd) 通过 `validate_slice()` 校验和归整 `npc_bonds`（现行 `SaveStore v15` 与旧版 v10–v14 兼容迁移）：

```json
{
  "npc_bonds": {
    "daily_tokens_day": 1,
    "daily_tokens_used": 0,
    "tea_spirit_day": 1,
    "tea_spirit_used": 0,
    "rumor_day": 1,
    "rumor_used": 0,
    "dilemma_day": 1,
    "dilemmas_done": [],
    "seen_pairs": [],
    "charm_day": 0,
    "charm_npc_id": "",
    "tea_party_day": 0,
    "tea_parties": 0,
    "favors_done": 0,
    "venue_visits": 0,
    "welcomed_tiers": [1],
    "keepsakes": ["ks_innkeeper_osuzu"],
    "equipped_keepsakes": ["ks_innkeeper_osuzu"],
    "news_day": 5,
    "news_kind": "recruit",
    "entries": {
      "innkeeper_osuzu": {
        "met": true, "bond": 320, "talks": 6, "gifts": 4, "stories": 3,
        "greet_day": 5, "gift_day": 5, "moment_day": 0, "moment_tag": "",
        "play_day": 5, "favor_day": 0, "venue_day": 5, "venue_last": "residence",
        "wake_day": 0, "toast_day": 0, "lesson_day": 0, "rumor_day": 0
      }
    }
  }
}
```

- **向后兼容迁移**：缺省 `npc_bonds` 自动补齐为 `CampNpcs.default_state()`；缺省 `welcomed_tiers` 按当前本阵等级安全回填；缺省 `keepsakes` / `equipped_keepsakes` / `dilemmas_done` / `seen_pairs` 默认补齐空数组；缺省 `news_day` / `news_kind` 补为 `0` / `""`。
- **白名单防篡改**：拒绝未知 NPC ID、未知社交对 `pair_id`、未知信物 `ks_*` ID、未拥有却出现在 `equipped_keepsakes` 的信物、超过 3 槽的佩带列表、未知大事 `news_kind` 以及越界整型字段；校验不通过时判定损坏并自动回退 `.bak` 备份。

---

## 9. 扩展指南与验证验收命令

新增一位具名邻里时按以下 6 步同步：
1. **角色与作息**：在 [邻里配置](../../data/camp_npcs.json) 的 `neighbors` 登记档案、姓名、头衔、作息和个人对白。小游戏、托付、请教和信物按需配置。
2. **满级信物与图标**：在同一份 JSON 的 `keepsakes` 补充一人一件的信物 ID、双层加成和回礼文案，并确认 `camp_npc_keepsake_icons.gd` 的 `shape` 与配色可正常输出 `32×32` 像素图；
3. **桌面化身与立绘**：在 `camp_villagers.gd` 登记对应 `role` 与映射，如有新衣型/帽饰在 `camp_npc_sprites.gd` 补齐绘制；
4. **契约与席位**：同步更新 `camp_npc_contract.gd::TOTAL_NPCS` 与 `camp_neighbors_stage.gd` 茶亭席位；
5. **图鉴与测试**：更新 `codex.gd` 里程碑与 `tests/ui/test_camp_npcs.gd` 数量断言；
6. **双端回归验收**（全部测试使用隔离存档，绝不读写玩家真实进度）：

```sh
# 1. 素材布局与空白告警校验
python3 tools/check_asset_layout.py && git diff --check

# 2. 全量回归（含 test_camp_npcs / test_codex / test_camp_dock / test_achievement_art）
python3 tools/run_qa.py --full
```
