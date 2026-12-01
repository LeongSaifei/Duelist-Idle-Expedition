# 营地邻里、活态小人与挚友信物规范文档

[玩法导航](README.md) · [接口清单](../INTERFACES.md) · [本阵设计与接口](../UI/camp-headquarters.md) · [营地天气与四季](CAMP_WEATHER.md) · [成就系统](ACHIEVEMENTS.md) · [设计理念与视觉规范](../UI/design-principles.md)

营地 NPC 系统采用 **「桌面活态生态 × 全建筑漫游 × 36 位具名邻里情谊与信物」** 一体化架构，所有跨层常量、动作协议与快照校验统一收口于契约真相源 [`scripts/contracts/camp_npc_contract.gd`](../../scripts/contracts/camp_npc_contract.gd)：

1. **桌面活态小人表现层（`scripts/views/camp/camp_villagers.gd`）**：在桌面营地条（`CampDock`）运行像素城镇生态，覆盖男女老少四类人群、16 种服饰与四季/天气/风力/气温/昼夜/节庆/天象行为响应，与 36 位具名邻里 1:1 映射，并支持无遮挡悬停微回应与点击寻人。
2. **具名邻里、小物、情缘与节日玩法层（`scripts/models/camp_npcs.gd`、`camp_npc_roster_ext.gd`、`camp_npc_keepsakes.gd`、`camp_npc_trinkets.gd`、`camp_npc_romance.gd`、`camp_npc_festivals.gd`）**：围绕 **36 位**有名有姓的营地邻里与村落宠物（5 档营地阶梯解锁 `Lv.1 [20] → Lv.6 [+4] → Lv.12 [+4] → Lv.21 [+4] → Lv.30 [+4]`），提供情谊等级（Lv.0–Lv.5）、每日茶兴（默认 6 盏，可借信物升至 8 盏）、20 项互动动作（含全 36 人专属「结伴同游」与 12 大节庆 0 茶兴专属互动）、22 对活态社交与双人茶话评理（覆盖全 36 人）、四大派系 Lv.3 差异化常驻赋能、每日择一送行御守、**54 件闲趣小物与节庆限定物品**（36 签名 + 6 可陈设稀有珍品 + 12 节庆限定）、21 位适龄邻里情缘约会与和风祝言成婚、**36 件 Lv.5 满级亲赠挚友信物**（收录常驻光环 + 最多 3 件随身佩带特技）、全 9 处建筑场所（含锻造坊与商铺专属驻场交互）零分身漫游与三进实景障子茶亭、双段迎新入场演出及图鉴 **「邻里卷」**（36 条完整收录）。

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
| 契约 | `scripts/contracts/camp_npc_contract.gd` | 唯一契约真相源：动作 ID、20 动词（含 `stroll / festival / date / marry / divorce / spouse_gift`）、9 场所（含 `forge / shop`）、3 进茶亭、19 件实体器物枚举、payload 拼装器及 `validate_snapshot()` 校验器 |
| 模型 | `scripts/models/camp_npcs.gd`、`scripts/models/camp_npc_roster_ext.gd` | 36 位具名 NPC 与宠物静态目录（精炼和风短句对白与个性化按钮短称）、5 档阶梯解锁、四时辰作息与零跨场景分身调度、夜间安眠/叫醒、22 对社交关系与双人评理（覆盖全 36 人）、4 派系 Lv.3 赋能、4 系送行御守、12 节庆与 17 天气/5 天象绘马、统一行囊送礼排序（`owned_bag_gifts`）、逐档迎新队列追踪 |
| 模型 | `scripts/models/camp_npc_keepsakes.gd`、`camp_npc_trinkets.gd`、`camp_npc_romance.gd`、`camp_npc_festivals.gd` | 36 件 Lv.5 挚友信物双层加成；54 件闲趣小物与节庆限定物品掉落/转赠/铃子点评（接入 `CacheRegistry`）；21 位适龄邻里心动约会、成婚祝言与三派伴侣双人羁绊；12 大节庆 0 茶兴专属互动（名称实时读自 `Glossary.OCCASIONS`）与全 36 位邻里「结伴同游」库 |
| 模型 | `scripts/models/camp_npc_lines.gd` | 情谊三档问候 + 复聊轻逗（36 × 5 句）与营中大事派系贺词（4 × 4 句），全部 ≤16 字、零括号旁白 |
| 互动执行 | `scripts/models/actions/npc_actions.gd`、`scripts/models/neighbor_interaction.gd` | 动作层校验 `npc_interact`，通过后分别处理围炉煮茶（含节庆茶宴升级）、双人评理或单人互动（含同游、节庆、约会、成婚、解缘、伴侣手作）。单人互动在回写情谊、心动、小物与图鉴后通知界面刷新 |
| 模型 | `scripts/models/game_model.gd`、`scripts/models/bag_shop.gd`、`scripts/models/bag_item_use.gd`、`scripts/models/shop_transactions.gd` | 处理茶兴、资材、信物佩卸、小物转赠与一键留一寄售（`shop_sell_trinkets_all`），将派系、御守、信物、床之间共鸣与伴侣羁绊接入营产、强化、远征、沙漏与商铺 |
| 模型/存档 | `scripts/models/codex.gd`、`scripts/models/achievements.gd`、`scripts/services/save_validation/neighbors.gd` | 图鉴「邻里卷」36 条收录与 5 档里程碑；4 项邻里成就；`npc_bonds`（含 `keepsakes`、`equipped_keepsakes`、`dilemmas_done`、`seen_pairs`、`charm_npc_id`、`welcomed_tiers`、`spouse_id`、`married_day`、`divorce_day`、`festival_item_day` 及单人 `romance / date_day / spouse_gift_day / stroll_day / festival_day / festival_last / trinkets_given`）白名单防篡改校验与旧档平滑迁移 |
| 视图（像素画与器物） | `scripts/views/camp/camp_npc_sprites.gd`、`camp_npc_portrait.gd`、`camp_tea_artifacts.gd`、`camp_tea_artifact_btn.gd`、`assets/icons/keepsakes/keepsake_icons.gd`、`assets/icons/items/trinket_icons.gd` | 36 位 `28×36`（猫犬 `28×26`）四态立绘 + 12 节庆头饰；19 件非矩形物理器物（含动态着色 `festival_lantern`、`stroll_parasol`、`romance_fan`、`red_knot`、`spouse_box`）与代价签绘制；36 枚挚友信物 + 55 枚小物/节庆物品/同心结 `32×32` 像素图标（均经 `assets/icons/*/provider.json` 正式登记） |
| 视图（交互与演出） | `scripts/views/camp/camp_npc_quick_menu.gd`、`camp_npc_dilemma_tray.gd`、`camp_npc_date_tray.gd`、`camp_wedding_ceremony.gd`、`camp_welcome_ceremony.gd` | 全建筑就地悬浮小茶托（含节庆提灯与送礼小物）、双人茶话轻抉择托盘、三选一约会折帖、营地祝言成婚演出与本阵升级非阻塞迎新演出 |
| 视图（三进茶亭与全场景） | `scripts/views/camp/camp_neighbors_art.gd`、`camp_neighbors_stage.gd`、`camp_neighbor_dossier.gd`、`camp_npc_panel.gd`、`camp_courtyard_neighbors.gd`、`camp_venue_neighbors.gd`、`camp_villagers.gd` | 三进专属 `560×350` 茶亭画卷 + 线性实景障子拉门（凹刻青铜引手、悬停微开与 0.25s 合拉转场）、底部素面漆木茶案器物台、全 6 处建筑实时漫游邻里与桌面小人映射 |
| 视图（跨页联动） | `scripts/views/expedition/expedition_page.gd`、`codex_page.gd`、`bag_page.gd`（主工作区） | 远征页右上角随风微摆送行御守；图鉴邻里卷「邻里羁绊」与「挚友信物」状态；行囊「信物」专属分类与 3 格「随身佩带」暗胡桃木条 |
| 美术与测试 | `assets/icons/achievements/npc_*.png`、`tests/ui/test_camp_npcs.gd` | 4 枚 96×96 邻里成就徽章；全链路模型、契约、UI、信物与存档防篡改自动化回归 |

---

## 3. 36 位具名邻里与挚友信物全录

档案、互动与信物内容集中在 [camp_npcs.json](../../data/camp_npcs.json)，包含 36 位邻里、9 处场地与 36 件一一对应的信物。运行时模型读取通过 [启动校验](../../scripts/models/gameplay_catalog.gd) 的只读表，名称按术语词典绑定。按本阵等级 5 档解锁：**Lv.1（20 人）→ Lv.6（+4，共 24 人）→ Lv.12（+4，共 28 人）→ Lv.21（+4，共 32 人）→ Lv.30（+4，共 36 人）**。

| 序号 | NPC ID | 姓名 · 头衔 | 派系 | 解锁 | 常驻建筑 | Lv.5 亲赠挚友信物（收录常驻 / 随身佩带） |
| --- | --- | --- | --- | --- | --- | --- |
| 01 | `innkeeper_osuzu` | 铃子 · 万屋女将 | 居民 | Lv.1 | 居所町家 | **木算盘**<!-- term:KEEPSAKES/ks_innkeeper_osuzu -->（常驻：商铺寄售溢价 +1.5%；佩带：商铺采买折上折 −6%） |
| 02 | `blacksmith_genzo` | 源藏 · 炉火铁匠 | 工匠 | Lv.1 | 锻造坊 | **铁匠印章**<!-- term:KEEPSAKES/ks_blacksmith_genzo -->（常驻：装备强化省金 +1.5%；佩带：装备强化再省金 +8%） |
| 03 | `storyteller_soan` | 宗安 · 庭院说书长者 | 长者 | Lv.1 | 本阵庭院 | **说书折扇**<!-- term:KEEPSAKES/ks_storyteller_soan -->（常驻：营地金木产出 +1.5%；佩带：每日茶兴上限 +1） |
| 04 | `shrine_kaede` | 枫 · 守阁巫女 | 居民 | Lv.1 | 功绩阁 | **祈福铃**<!-- term:KEEPSAKES/ks_shrine_kaede -->（常驻：星台秘银提速 +2%；佩带：星台秘银产出提速 +15%） |
| 05 | `child_komame` | 豆太 · 风车童子 | 居民 | Lv.1 | 居所空地 | **彩纸风车**<!-- term:KEEPSAKES/ks_child_komame -->（常驻：远征结算金木 +1.5%；佩带：远征结算金木 +12%） |
| 06 | `watchman_tetsuzo` | 铁造 · 巡夜更夫 | 工匠 | Lv.1 | 营地长街 | **巡夜铜灯**<!-- term:KEEPSAKES/ks_watchman_tetsuzo -->（常驻：加速沙漏收益 +2%；佩带：加速沙漏收益 +18%） |
| 07 | `pet_mikan` | 蜜柑 · 檐下橘猫 | 宠物 | Lv.1 | 居所暖檐 | **小猫铃铛**<!-- term:KEEPSAKES/ks_pet_mikan -->（常驻：风雅珍玩掉率 +3%；佩带：远征风雅珍玩掉率 +25%） |
| 08 | `pet_kohaku` | 小麦 · 庭院柴犬 | 宠物 | Lv.1 | 町街草径 | **小狗项圈**<!-- term:KEEPSAKES/ks_pet_kohaku -->（常驻：远征凯旋额外特产概率 +2%；佩带：远征凯旋额外衔回特产 +20%） |
| 09 | `tea_maiden_hotaru` | 萤 · 茶屋花娘 | 居民 | Lv.6 | 本阵茶亭 | **樱花发簪**<!-- term:KEEPSAKES/ks_tea_maiden_hotaru -->（常驻：邻里情谊增速 +2%；佩带：全营邻里情谊获取 +15%） |
| 10 | `monk_genkai` | 玄海 · 云游行脚僧 | 长者 | Lv.12 | 功绩阁长廊 | **檀木念珠**<!-- term:KEEPSAKES/ks_monk_genkai -->（常驻：星台秘银提速 +2%；佩带：每日茶兴上限 +1） |
| 11 | `herbalist_chizuru` | 千鹤 · 町街药师 | 居民 | Lv.1 | 药草晾檐 | **草药香包**<!-- term:KEEPSAKES/ks_herbalist_chizuru -->（常驻：营地专属材料产出 +2%；佩带：营地五系特产材料 +12%） |
| 12 | `drummer_raizo` | 雷藏 · 演武鼓手 | 工匠 | Lv.1 | 道场 | **道场战鼓**<!-- term:KEEPSAKES/ks_drummer_raizo -->（常驻：远征结算金木 +1.5%；佩带：远征结算金木 +12%） |
| 13 | `carpenter_tatsukichi` | 辰吉 · 本阵栋梁 | 工匠 | Lv.6 | 本阵木作坊 | **木工墨斗**<!-- term:KEEPSAKES/ks_carpenter_tatsukichi -->（常驻：营地金木产出 +1.5%；佩带：营地金木产出 +10%） |
| 14 | `child_koume` | 小梅 · 捕萤童女 | 居民 | Lv.6 | 町街荷塘 | **金箔纸鹤**<!-- term:KEEPSAKES/ks_child_koume -->（常驻：风雅珍玩掉率 +3%；佩带：每日双人茶话评理 +1 次） |
| 15 | `steward_kurobe` | 九郎 · 本阵管事 | 长者 | Lv.1 | 主殿 | **库房钥匙**<!-- term:KEEPSAKES/ks_steward_kurobe -->（常驻：营地金木产出 +1.5%；佩带：营地金木产出 +10%） |
| 16 | `well_goro` | 五郎 · 汲水伙计 | 居民 | Lv.1 | 居所古井 | **竹水瓢**<!-- term:KEEPSAKES/ks_well_goro -->（常驻：营地金木产出 +1.5%；佩带：围炉煮茶省木 −4） |
| 17 | `neighbor_oharu` | 春奈 · 织布邻妇 | 居民 | Lv.1 | 居所长廊 | **蓝布手巾**<!-- term:KEEPSAKES/ks_neighbor_oharu -->（常驻：商铺寄售溢价 +1.5%；佩带：商铺寄售全品溢价 +10%） |
| 18 | `tea_elder_moku` | 茂吉 · 长椅茶客 | 长者 | Lv.1 | 本阵长椅 | **陶茶碗**<!-- term:KEEPSAKES/ks_tea_elder_moku -->（常驻：邻里情谊增速 +2%；佩带：全营邻里情谊获取 +15%） |
| 19 | `story_child_kanta` | 康太 · 听书小童 | 居民 | Lv.1 | 本阵前院 | **小木剑**<!-- term:KEEPSAKES/ks_story_child_kanta -->（常驻：邻里情谊增速 +2%；佩带：每日打听风声上限 +1） |
| 20 | `forge_hand_shinta` | 新太 · 运矿学徒 | 工匠 | Lv.1 | 锻造坊 | **铜矿石**<!-- term:KEEPSAKES/ks_forge_hand_shinta -->（常驻：营地专属材料产出 +2%；佩带：营地五系特产材料 +12%） |
| 21 | `sparrer_kenji` | 健司 · 演武对练手 | 工匠 | Lv.1 | 道场 | **白布护腕**<!-- term:KEEPSAKES/ks_sparrer_kenji -->（常驻：装备强化省金 +1.5%；佩带：装备强化再省金 +8%） |
| 22 | `snow_worker_yohei` | 与平 · 铲雪壮工 | 居民 | Lv.1 | 本阵冬廊 | **夹炭钳**<!-- term:KEEPSAKES/ks_snow_worker_yohei -->（常驻：加速沙漏收益 +2%；佩带：加速沙漏收益 +18%） |
| 23 | `snow_child_yuki` | 雪乃 · 堆雪童子 | 居民 | Lv.1 | 本阵雪庭 | **玻璃雪兔**<!-- term:KEEPSAKES/ks_snow_child_yuki -->（常驻：风雅珍玩掉率 +3%；佩带：远征风雅珍玩掉率 +25%） |
| 24 | `leaf_woman_akine` | 秋音 · 扫叶清妇 | 居民 | Lv.1 | 本阵枫径 | **红枫书签**<!-- term:KEEPSAKES/ks_leaf_woman_akine -->（常驻：邻里情谊增速 +2%；佩带：围炉煮茶省木 −4） |
| 25 | `taiko_master_jin` | 仁助 · 擂鼓师兄 | 工匠 | Lv.6 | 演武鼓台 | **木鼓槌**<!-- term:KEEPSAKES/ks_taiko_master_jin -->（常驻：远征结算金木 +1.5%；佩带：远征凯旋额外衔回特产 +20%） |
| 26 | `herb_grandma_sae` | 佐江 · 晒药采娘 | 工匠 | Lv.12 | 居所药棚 | **银杏药罐**<!-- term:KEEPSAKES/ks_herb_grandma_sae -->（常驻：营地专属材料产出 +2%；佩带：营地五系特产材料 +12%） |
| 27 | `bellows_boy_toru` | 彻 · 司炉风箱童 | 工匠 | Lv.12 | 锻造坊 | **火折子**<!-- term:KEEPSAKES/ks_bellows_boy_toru -->（常驻：装备强化省金 +1.5%；佩带：加速沙漏收益 +18%） |
| 28 | `arena_kid_ryota` | 良太 · 演武学童 | 居民 | Lv.12 | 演武看台 | **道场小旗**<!-- term:KEEPSAKES/ks_arena_kid_ryota -->（常驻：远征凯旋额外特产概率 +2%；佩带：远征结算金木 +12%） |
| 29 | `market_woman_kayo` | 加代 · 市集货娘 | 居民 | Lv.21 | 町街货摊 | **秤砣**<!-- term:KEEPSAKES/ks_market_woman_kayo -->（常驻：商铺招货省金 −3%；佩带：商铺手摇招货省金 −25%） |
| 30 | `guard_toranosuke` | 虎之助 · 本阵门卫 | 工匠 | Lv.21 | 本阵城门 | **城门通行牌**<!-- term:KEEPSAKES/ks_guard_toranosuke -->（常驻：营地金木产出 +1.5%；佩带：营地金木产出 +10%） |
| 31 | `lantern_ayane` | 绫音 · 提灯巫女 | 居民 | Lv.21 | 功绩灯廊 | **红漆灯坠**<!-- term:KEEPSAKES/ks_lantern_ayane -->（常驻：风雅珍玩掉率 +3%；佩带：远征风雅珍玩掉率 +25%） |
| 32 | `arena_master_gan` | 岩吉 · 道场老拳师 | 长者 | Lv.21 | 演武宗席 | **石印章**<!-- term:KEEPSAKES/ks_arena_master_gan -->（常驻：装备强化省金 +1.5%；佩带：装备强化再省金 +8%） |
| 33 | `wandering_monk_ku` | 空海 · 云游苦行僧 | 长者 | Lv.30 | 居所禅院 | **星纹手杖**<!-- term:KEEPSAKES/ks_wandering_monk_ku -->（常驻：星台秘银提速 +2%；佩带：星台秘银产出提速 +15%） |
| 34 | `banner_man_kage` | 景胜 · 掌旗武士 | 工匠 | Lv.30 | 本阵旗台 | **金线旗穗**<!-- term:KEEPSAKES/ks_banner_man_kage -->（常驻：远征凯旋额外特产概率 +2%；佩带：远征凯旋额外衔回特产 +20%） |
| 35 | `noble_lady_fuji` | 藤乃 · 雅席贵妇 | 居民 | Lv.30 | 功绩雅席 | **紫藤香盒**<!-- term:KEEPSAKES/ks_noble_lady_fuji -->（常驻：商铺采买折上折 −1%；佩带：商铺寄售全品溢价 +10%） |
| 36 | `festival_child_maru` | 小丸 · 祭典欢童 | 居民 | Lv.30 | 功绩祭坪 | **金鱼面具**<!-- term:KEEPSAKES/ks_festival_child_maru -->（常驻：邻里情谊增速 +2%；佩带：每日打听风声上限 +1） |

---

## 4. 情谊成长、每日茶兴与全部互动协议

邻里显示名在各自记录的 `name` 维护，称号单独放在 `title`，游戏存档按既有 NPC ID 关联。对白提到其他邻里时可用 `[[term:NPC_NAMES/ID]]`。

**情谊数值对玩家保密。** 对白、悬停提示、按钮、飘字、图鉴、物品说明和账本均不得显示当前情谊点数、单次增减、升阶所需点数或倍率。玩家通过邻里的反应和关系称号探索变化。界面可显示已达到的情谊阶位，开发文档中的点数仅供实现与测试。

### 4.1 情谊等级（`BOND_THRESHOLDS`）

单角色情谊值上限 `9999`，共分 6 档：

| 等级 | 累计情谊 | 称号 | 解锁内容 |
| --- | --- | --- | --- |
| Lv.0 | 0 | 初见 | 首次互动即结识并收录进图鉴「邻里卷」；问候为「生疏」语气 |
| Lv.1 | 20 | 初识 | 开放 **结伴同游（`stroll`）** 与 **对酌（`toast`）** |
| Lv.2 | 50 | 熟络 | 开放 **请教（`lesson`）**；问候切为「熟络」语气 |
| Lv.3 | 100 | 知交 | 解锁深层 **知交手记**；计入 **四大派系常驻赋能**；开放每日择一 **送行御守（`charm`）**；21 位适龄邻里开放 **相约小叙（`date`）** 与心动培养；双宠物达 Lv.3 解锁秘闻「猫狗双全」 |
| Lv.4 | 180 | 莫逆 | 耗茶兴的 **场所互动 / 雅玩 / 同游 / 对酌 / 请教 / 共赏及节庆回礼翻倍**（`GENEROUS_REWARD_MULT = 2`，不含心愿、托付与问候小礼）；适龄邻里心动满 100 且备妥「同心红线结」可 **结为伴侣（`marry`）**；问候切为「挚友」语气 |
| Lv.5 | 300 | 挚友 | 解锁成就 **铁瓷**；开放该邻里专属 **0 代价桐木礼匣亲赠信物（`keepsake`）** |

> 未达等级的同游 / 对酌 / 请教器物在茶案与小茶托上**静默隐藏**（`curated_extra_verbs(..., bond_level)`），模型层 `availability()` 同样拒绝。

### 4.2 全部 20 项互动动作与 19 件非矩形物理器物

所有互动统一经 `GameModel.execute("npc_interact", payload)` 校验执行（行囊直赠礼盒/转赠小物由视图层 `bag_gift:<item_id>` 转发至 `bag_use` `<item_id>@<npc_id>`），以**营历日（`journey_day()`，现实 20 分钟 = 1 日）**与 **每日茶兴（默认 `6` 盏，信物加成最高 `8` 盏）**控制节律：

| 动作 `verb` | 物理器物（`CampTeaArtifacts`） | 情谊变化 | 代价与营历日限制 | 玩法效果与反馈 |
| --- | --- | --- | --- | --- |
| `festival:<occasion_id>` | `festival_lantern`（12 节动态配色） | +24（伴侣 +34） | **0 茶兴**，仅 12 节庆日显现，每人每日 1 次 | 茶案与小茶托双端置顶常驻；每日首庆或伴侣共庆**必得当令节日专属物品**（其余 35% 概率），附伴侣/孩童/僧侣/雅席分人群节庆对白；显现时自动折叠重复的 `occasion:` 绘马 |
| `greet`（兼容旧 `talk`） | `seal_hanko` → `teacup_poke` | +10 / 复聊 +0 | 首次耗 **1 茶兴**（每人每日 1 次）；复聊 **0 代价** | 按人设展示专属短称；每日全营前 3 次附小额回礼；计满后切为青瓷茶碗随时 0 代价轻逗 |
| `play` | `omikuji_box` | +12 ~ +16 | 耗 **1 茶兴**，每人每日 1 次 | 角色专属茶亭雅玩小戏，确定性吉签/绝技评价与回礼 |
| `gift` | `furoshiki_bundle` | +20 / 心愿 +35 | **仅耗物资（0 茶兴）**，每人每日 1 次 | 每日随机 2 位高亮「今日心愿」（赤红锦缎 + 金熨斗折纸角），命中附心愿回礼 |
| `stroll` | `stroll_parasol` | +18（适龄 Lv.3+ 心动 +6） | 需 **Lv.1**；耗 **1 茶兴**、**0 物资**，每人每日 1 次 | 全 36 位邻里专属结伴同游短称与景致台词，偶得资源并显著提升小物掉落率 |
| `favor` | `favor_scroll` | +22 | **仅耗换物物资（0 茶兴）**，每日随机 2 位发布，每人每日 1 次 | 以富余金/木置换铁锭、星尘、兽皮、琥珀、灵灰等紧缺料 |
| `toast` | `sake_cup` | +16 ~ +24 | 需 **Lv.1**；耗 **1 茶兴 + 金币 ×12~18**，每人每日 1 次 | 按身份差异化（炙铁小酌 / 喂小鱼干 / 廊下花茶等）并附稀有回礼 |
| `lesson` | `craft_lesson` | +15 ~ +25 | 需 **Lv.2**；耗 **1 茶兴 + 轻物资**，每人每日 1 次 | 请教淬火/木艺/辨草/道场/驯宠/古策，有几率顿悟暴击返还锻造料 |
| `rumor` | `rumor_fan` | +8 | **仅耗金币 ×16（0 茶兴）**，全营每日上限 `3` 次（信物可至 `5` 次） | 揭示今日未完成心愿、小托付或下档扩建远客风声 |
| `charm` | `omamori_charm` | +6 | 耗 **1 茶兴**；需 Lv.3+「知交」，**全营每日择一 1 次** | 赐予对应派系送行御守，当日悬于「远征」页右上角实时生效，领毕全营隐去 |
| `keepsake` | `keepsake_box` | +0 | **0 代价**（无代价签）；需 Lv.5「挚友」，**每人限 1 次** | 亲赠该邻里专属 `32×32` 挚友信物收入行囊「信物」栏位，零弹窗静谧收匣 |
| `date:<0\|1\|2>` | `romance_fan` | +4 ~ +12（心动 +3 ~ +22） | 需适龄且 **Lv.3+**；耗 **1 茶兴**，每人每日 1 次 | 打开 `CampNpcDateTray` 三选一情境折帖，按默契程度提升心动值 |
| `marry` | `red_knot` | +30 | 需适龄 **Lv.4+**、心动 100、无现任伴侣、耗 **同心红线结 ×1** | 触发 `CampWeddingCeremony` 祝言成婚演出，激活三派伴侣双人羁绊 |
| `spouse_gift` | `spouse_box` | +10 | **0 茶兴**；仅当前伴侣每日 1 次 | 领取伴侣专属暖心手作金木与每日密语 |
| `divorce` | 茶案名刺/图鉴两步确认 | +0 | 仅当前伴侣可和平解除 | 重置伴侣槽并保留往日情谊，心动回落至 `45` |
| `birthday` | `birthday_mochi` | +30（适龄心动 +12） | **0 茶兴**；仅当营历日命中该邻里生辰日时显现，每人当日 1 次 | 祝生辰安康，必得生辰贺金与该邻里专属签名小物；生辰日常规/行囊赠礼同步享额外情谊暖意 |
| `story:<0\|1\|2>` | `story_scroll` | +24（终章 +36） | **0 茶兴**；12 位核心邻里分别于 Lv.2 / Lv.4 / Lv.5 解锁 3 幕 | 打开双折和纸案帖倾听往事三选一，永久载入《邻里卷》纪事并解锁终章称号 |
| `moment:<key>` | `ema_plaque` | +18 | 耗 **1 茶兴**；仅当实时节庆/天象/天气契合时显现，每人每日 1 次 | 触发 12 节庆 / 17 天气 / 5 天象专属手绘绘马与应景回礼 |
| `venue:<venue_id>` | `seal_hanko` → `teacup_poke` | +14（庭院 +12）/ 复聊 +0 | 首次耗 **1 茶兴**（每人每日 1 次），复聊 **0 代价** | 在全 6 处实时建筑触发场所专属动作、台词与物资回礼 |
| `wake` | `wake_bell` | **−5**（下限 0） | **0 茶兴**，仅深夜安眠时显现 | 叫醒安眠邻里并触发抱怨短句 |
| `all@tea_party` | `brazier_kettle` | 全员 +6（节庆日 1.5×） | 耗 **2 茶兴 + 木材 ×10**（信物最低 −6 降至 ×4），全营每日 1 次 | 全廊已解锁邻里同步雀跃干盏；节庆日自动升格为「新年茶宴 / 花见茶宴 / …」并额外必得 1 件当令节日物品 |
| `all@dilemma:<pair_id>:<a\|b>` | 桧木评理签（`CampNpcDilemmaTray`） | 支持方 +22 / 另方 −3 | 耗 **1 茶兴**；全营每日上限 `2` 次（信物可至 `3` 次） | 同场社交对之间浮现朱金「议」字木印；支持方赠厚礼并永久解锁图鉴「邻里羁绊」 |

> 第 21 件常驻 0 代价器物 `codex_book`（线装《邻里卷》小册）在 `CampNeighborDossier` 与 `CampNpcQuickMenu` 中一键直达图鉴；另当玩家行囊持有可赠礼盒/闲趣小物时，茶案与小茶托均复用 `CampNpcs.owned_bag_gifts()` 浮现「送礼小物」入口（按 `★佳节 > ★合拍 > ★生辰 > 节庆 > 常规` 排序并保护已锁/独件陈设品）。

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
	"festival_id": String,     # 仅节庆 tea_party：当令节庆 ID
	"festival_item_id": String,# 仅节庆 tea_party：获赠节日物品 ID
	"festival_item_name": String,
	"romance_delta": int,      # 本次心动增减（仅适龄邻里）
	"romance": int,            # 更新后心动值 0..100
	"trinket_id": String,      # 顺手获赠的小物或节日物品 ID（无则为空）
	"trinket_name": String,    # 获赠小物正式名
	"trinket_is_new": bool,    # 是否首次收录该小物
	"married_now": bool,       # 本次是否成婚（驱动 CampWeddingCeremony）
	"divorced_now": bool,      # 本次是否和平解缘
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

- **22 对具名关系（`CampNpcRosterExt.SOCIAL_PAIRS`，完整覆盖全 36 位邻里）**：涵盖师徒、爷孙、主宠、同袍、同门、玩伴、茶友、知音、账友、雪友等 22 组日常羁绊。每对至少有一个时辰清醒同处一室（回归测试逐对校验）；同建筑清醒同场时静默互抛对白气泡（零弹窗），并可点击两人间朱金 **「议」** 字木印进入 `CampNpcDilemmaTray` 轻抉择。托盘用一句日常问话交代情境，两张签只写可选的做法；悬停显示茶兴消耗与对应选项的资材回礼，选定后揭晓两人的反应。
- **个人天时共赏**：核心 14 人写在 `BASE_NPCS.moments`，扩建 22 人集中于 `CampNpcRosterExt.EXTRA_MOMENTS`（每人 2 条，按人设挑选彩虹 / 流萤 / 满月 / 赤月 / 流星 / 小雪 / 雨 / 雾 / 盛夏），统一经 `CampNpcs.personal_moments_of(id)` 读取。
- **每日心愿公平轮转（`daily_wish_ids`）**：步长取与已解锁人数互质的值，确保每位邻里都会轮到「今日心愿」（60 营历日内每人 3–4 次）。
- **四大派系 Lv.3「知交」常驻赋能（`CampNpcs.faction_blessings`）**：
  - **居民**：营地金木基础产出 `+2%/人`（上限 `+16%`）；
  - **工匠**：营地专属材料产出 `+3%/人`（上限 `+18%`）+ 装备强化省金 `+2%/人`（上限 `12%`）；
  - **长者**：星台秘银提速 `+4%/人`（上限 `+16%`）+ 远征结算金币 `+3%/人`（上限 `+12%`）；
  - **宠物**：远征凯旋额外衔回特产概率 `+20%/只`（上限 `40%`）。
- **每日择一送行御守（`CampNpcs.active_charm`）**：营火御守（居民：营产 `+10%` / 远征木 `+15%`）、锋刃御守（工匠：远征攻势 `+8%` / 强化省金 `+8%`）、慧眼御守（长者：远征金 `+18%` / 秘银速 `+12%`）、瑞兽御守（宠物：远征必衔额外特产料 `×1`），静悬于「远征」页右上角随风轻摆。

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
  - 行囊风物礼盒赠礼（`bag_use("gift_npc")`）通过 `BagShop.is_artisan_npc(npc_id)` 覆盖全部 11 位 `工匠`、自动叠加信物 `bond_gain` 增速、封顶 `9999` 情谊并实时触发成就校验与 Lv.5 信物可领提示；
  - 图鉴「邻里卷」详情同步显示常驻习性、专属小物、挚友信物、邻里关系与情缘状态。

### 6.2 闲趣小物（54 件）、12 大节庆联动与情缘伴侣（NPC 4.0 / 5.0）

- **54 件闲趣小物与节庆限定物品（`CampNpcTrinkets` + `assets/icons/items/trinket_icons.gd`）**：
  - 包含 **36 件邻里专属签名小物**（每位邻里首次互动保底赠送）、**6 件可陈设稀有珍品**（激活「炉边雅趣」「星野拾趣」床之间共鸣）及 **12 件节庆限定物品**（其中新年门松、玉兔月见灯、圣夜红绒袜、祈福天灯 4 件可陈设床之间，集齐 2 件激活第 7 套共鸣「四时佳节」）。
  - 所有 54 件小物及定情信物「同心红线结」均经 `assets/icons/items/provider.json` 正式登记入共享图标目录，支持行囊「小物」页签收纳、图鉴「物品卷」收录（标注 `节庆限定` / `转赠合拍` / `可陈设床之间`）、商铺寄售与 `shop_sell_trinkets_all` 一键寄售多余小物（每样自动留 1 件收藏并播铃子点评）。
  - 转赠小物经 `bag_use`（`trinket`）结算：当令节庆转赠对应节日物品触发 `festival_match` 彩蛋，合拍对象触发 `fav` 专属反馈，所有面向玩家的反馈严格遵守情谊保密规则。
- **12 大节庆联动（`CampNpcFestivals`）**：
  - 全部 12 个节庆/营地盛事（名称实时读自 `Glossary.OCCASIONS`）均配有专属 0 茶兴互动按钮 `festival:<occasion_id>` 与动态配色 `festival_lantern`，在茶案与庭院小茶托双端置顶常驻；节庆日 `all@tea_party` 同步升格为节庆茶宴。
- **21 位适龄邻里情缘与伴侣羁绊（`CampNpcRomance` + `CampNpcOverlays`）**：
  - 严格限定成年适龄邻里（自动排除孩童、宠物、长者与僧侣）。Lv.3「知交」解锁每日三选一双折和纸案帖（`CampNpcDateTray 2.0`，含实时 2.5× 像素立绘互动反馈）；Lv.4「莫逆」且心动满 100 时，于商铺购入「同心红线结」可触发 `CampWeddingCeremony 2.0` 朱红鸟居神前祝言演出（全 9 处营地场所统一由 `GameView` 顶层 `CampNpcOverlays` 承载）。
  - 成婚当日自动记入最高优先级营中大事 `news_kind = "wedding"`，全营 36 位邻里首次问候送上新婚贺词；支持在茶案名刺与图鉴《邻里卷》通过两步确认随时和平解缘（保留情谊）。

### 6.3 营历生辰日、12 位核心邻里三幕小传与活人记忆（NPC 6.0）

- **数据外置与模块拆分**：36 位邻里生辰日、12 位核心邻里三幕个人小传、活人记忆、21 套约会/祝言/伴侣密语、12 大节庆与 36 处同游文案统一外置至 `data/camp_npc_stories.json`（接入 `GameplayCatalog`、`gameplay_schema.json` 与 `check_glossary.py`）；按钮动作目录拆分至 `scripts/models/camp_npc_ui_catalog.gd`，生辰/小传/记忆引擎收口于 `scripts/models/camp_npc_stories.gd`。
- **36 位邻里营历生辰日（四季各 9 位，严避 8 大固定节假日）**：
  - 接入黄历页（`AlmanacPage` 日格樱瓣微标与选中日生辰摘录）、悬浮提醒（`FloatingReminders` 优先提示 `今日 <名> 生辰`）与全场所场景微标；当日享 0 茶兴 `birthday` 专属贺喜（必得专属签名小物与贺金）及赠礼额外暖意。
- **12 位核心邻里三幕个人羁绊小传**：
  - 源藏、铃子、春奈、枫、小萤、宗庵、千鹤、健二、玄海、辰吉、铁造、藤乃各拥 3 幕专属剧情（Lv.2 / Lv.4 / Lv.5 解锁，0 茶兴）；复用 `CampNpcDateTray 2.0` 双折和纸案帖展开三选一抉择，完成后永久载入图鉴《邻里卷》纪事并镌刻终章称号。
- **跨系统活人记忆与 6 项邻里功绩**：
  - 随身佩带某位邻里的 Lv.5 信物或于床之间陈设邻里小物时，日常首次问候会自然提及并互动点评。
  - 新增 6 项功绩/秘闻（`百物拾趣 / 佳节同欢 / 营地漫游 / 知交小传 / 茶亭公断` 与隐藏秘闻 `红线结缘`），配齐 6 枚 96×96 共享色板像素徽章。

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

- **成就（4 项，配 96×96 合规像素徽章）**：`npc_first_greet`（扩列成功，结识 1 人）、`npc_meet_all`（没有我不认识的，结识 10 人）、`npc_best_friend`（铁瓷，任一邻里达 Lv.5）、`npc_pet_whisperer`（猫狗双全，蜜柑与小麦均达 Lv.3，秘闻）。
- **图鉴「邻里卷」**：完整收录全部 **36 位**邻里（已识彩色立绘 + 未识/未解锁暗墨剪影与折角封缄，搜索不泄露姓名），含 `codex_n_4 / codex_n_10 / codex_n_14 / codex_n_24 / codex_n_36` 五档里程碑，支持与三进茶亭双向直达及「邻里羁绊」「挚友信物」状态展示。

---

## 8. 存档结构、旧档迁移与防篡改校验

[邻里存档域](../../scripts/services/save_validation/neighbors.gd) 通过 `validate_slice()` 校验和归整 `npc_bonds`（现行 `SaveStore v16` 与旧版 v10–v15 兼容迁移）：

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
    "trinkets_received": 4,
    "romance_dates": 2,
    "spouse_id": "",
    "married_day": 0,
    "divorce_day": 0,
    "festival_item_day": 1,
    "news_day": 5,
    "news_kind": "recruit",
    "entries": {
      "innkeeper_osuzu": {
        "met": true, "bond": 320, "talks": 6, "gifts": 4, "stories": 3,
        "greet_day": 5, "gift_day": 5, "moment_day": 0, "moment_tag": "",
        "play_day": 5, "favor_day": 0, "venue_day": 5, "venue_last": "residence",
        "wake_day": 0, "toast_day": 0, "lesson_day": 0, "rumor_day": 0,
        "romance": 60, "date_day": 5, "spouse_gift_day": 0, "trinkets_given": 2,
        "stroll_day": 5, "festival_day": 1, "festival_last": "new_year"
      }
    }
  }
}
```

- **向后兼容迁移**：缺省 `npc_bonds` 自动补齐为 `CampNpcs.default_state()`；缺省 `welcomed_tiers` 按当前本阵等级安全回填；缺省 `keepsakes` / `equipped_keepsakes` / `dilemmas_done` / `seen_pairs` 默认补齐空数组；缺省 `news_day` / `news_kind` / `spouse_id` / `festival_item_day` 及单人 `romance` / `stroll_day` / `festival_day` / `festival_last` 均平滑补默认零值。
- **白名单防篡改**：拒绝未知 NPC ID、未知社交对 `pair_id`、未知信物 `ks_*` ID、未拥有却出现在 `equipped_keepsakes` 的信物、超过 3 槽的佩带列表、不可结缘或未知的 `spouse_id`、越界 `romance`（`0..100`）、未知 `festival_last`、未知大事 `news_kind` 以及越界整型字段；校验不通过时判定损坏并自动回退 `.bak` 备份。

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
