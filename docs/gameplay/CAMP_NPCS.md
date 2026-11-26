# 营地邻里与活态小人系统

[玩法导航](README.md) · [营地天气与四季](CAMP_WEATHER.md) · [成就系统](ACHIEVEMENTS.md) · [接口清单](../INTERFACES.md) · [设计理念与视觉规范](../UI/design-principles.md)

营地 NPC 系统由相互衔接的**两层架构**组成：

1. **桌面活态小人表现层（`scripts/views/camp_villagers.gd`）**：在桌面营地条（`CampDock`）上实时运行多人群像素城镇生态——区分男女老少、和风多服饰换装、随本阵等级扩张的人口规模（Lv.1 约 22 人 → Lv.39 约 50 人）、四季/天气/风力/气温/昼夜/节庆/天象行为响应，以及无遮挡悬停微反应与点击寻人。
2. **具名邻里与情谊玩法层（`scripts/models/camp_npcs.gd` 及配套 MVC 模块）**：围绕 10 位有名有姓的营地邻里与村落灵伴，提供结识、情谊等级（Lv.0–Lv.5）、动态情境对白、寒暄/赠礼/趣闻三项克制互动、本阵第四厅 **「邻里茶话」**、4 项成就与像素徽章、异闻图鉴第三卷 **「邻里卷」**，以及存档 v10 持久化与防篡改校验。

---

## 系统架构与数据流

```mermaid
flowchart LR
    Dock["CampDock 桌面营地条<br/>(左键/右键点击小人)"] -->|"npc_clicked(npc_id)"| GV["GameView 视图根"]
    Villagers["CampVillagers 活态小人<br/>(pick_npc_at / 气泡 / 环境上下文)"] -.-> Dock
    GV -->|"open_neighbor(npc_id)"| Panel["CampNpcPanel 邻里茶话<br/>(本阵第 4 厅)"]
    Panel -->|"npc_interact_requested"| GV
    GV -->|"action_requested('npc_interact', id@verb)"| Ctrl["GameController 控制器"]
    Ctrl -->|"execute('npc_interact', ...)"| Model["GameModel 玩法模型"]
    Model --> Npcs["CampNpcs 纯数据模型<br/>(名录/情谊/情境对白)"]
    Model --> Codex["Codex 异闻图鉴<br/>(neighbors 分卷)"]
    Model --> Ach["Achievements 成就判定<br/>(4 项邻里成就)"]
    Ctrl -->|"write(state)"| Save["SaveStore v10 存档"]
    Ctrl -->|"refresh + show_npc_interaction_result"| GV
    GV -->|"气泡反馈 + 展台反应"| Villagers
    Panel <-->|"邻里图鉴 → / 去拜访 →"| CodexPage["CodexPage 邻里卷"]
```

核心设计约束：

- **严格 MVC 边界**：视图层只读 `GameModel.snapshot()` 副本并发出信号，不直接改资源、不写存档；所有结识、扣费、回礼、情谊成长与成就/图鉴收录均经 `GameModel.execute("npc_interact", "<npc_id>@<verb>")` 重新校验后落盘。
- **零遮挡交互（`MOUSE_FILTER_IGNORE`）**：`CampVillagers` 永远保持 `mouse_filter = Control.MOUSE_FILTER_IGNORE`，绝不拦截五座设施建筑入口点击；桌面寻人由 `CampDock._gui_input()` 在道路空白处（左键）或人物附近（右键）显式探测。
- **克制、无外描边视觉**：所有邻里界面（本阵「邻里茶话」、桌面和纸对白气泡、图鉴「邻里卷」贴裱标本片）均遵循 `1120 × 700` 固定画布、零外描边和纸/胡桃木材质与 `TEXTURE_FILTER_NEAREST` 整数倍像素渲染。

---

## 模块与文件清单

| 层级 | 文件路径 | 职责 |
| --- | --- | --- |
| 模型 | `scripts/models/camp_npcs.gd` | 10 位具名 NPC 与灵伴静态目录、情谊阈值/称号、情境对白路由、桌面角色映射（`role_to_npc_id`）及快照构造 |
| 模型 | `scripts/models/game_model.gd` | `availability("npc_interact", ...)` 与 `_interact_npc()` 执行扣费、回礼、记账、图鉴收录与成就重算；在 `snapshot()` 输出 `camp_npcs` |
| 模型 | `scripts/models/codex.gd` | 注册 `neighbors`（邻里卷）分卷、`codex_n_4` / `codex_n_10` 里程碑及 `record_neighbor_met` / `sync_from_progress` |
| 模型 | `scripts/models/game_data.gd`、`scripts/models/achievements.gd` | 登记 4 项邻里成就及 `npc_met`、`npc_max_bond`、`npc_pet_whisperer` 判定口径 |
| 存档 | `scripts/services/save_store.gd` | `CURRENT_VERSION = 10`；v9 → v10 平滑迁移、`npc_bonds` 与 `codex.neighbors` 白名单防篡改校验 |
| 控制器 | `scripts/controllers/game_controller.gd` | 执行 `npc_interact` 后保存并调用 `view.show_npc_interaction_result(result)` 驱动桌面气泡与面板反馈 |
| 视图（桌面） | `scripts/views/camp_villagers.gd` | 活态小人人口阶梯、人群/服饰/季节/天气/节庆/天象仿真、悬停微反应、`pick_npc_at` 与和纸对白气泡 |
| 视图（桌面） | `scripts/views/camp_dock.gd` | 发出 `npc_clicked(npc_id)` 信号并将天气/节庆/天象状态同步至 `CampVillagers` |
| 视图（交互） | `scripts/views/camp_npc_panel.gd` | `1120 × 700` 无描边「邻里茶话」专厅：群体筛选、双列名录、5× 像素展台、情谊进度、情境对白牌、三键互动与知交手记 |
| 视图（立绘） | `scripts/views/camp_npc_portrait.gd` | 复用于「邻里茶话」与图鉴「邻里卷」的 NEAREST 整数倍像素角色/猫犬绘制器（含暗墨剪影模式与爱心/星点互动动效） |
| 视图（集成） | `scripts/views/camp_management.gd`、`scripts/views/game_view.gd` | 挂载本阵第 4 厅 `neighbors`（檐廊条按钮 + 室内右上木札切换器 + `Q/E` 切厅）并串通桌面条 ↔ 邻里茶话 ↔ 异闻图鉴 |
| 视图（图鉴） | `scripts/views/codex_card.gd`、`scripts/views/codex_page.gd` | 贴裱生态标本片（四隅宣纸裱角 + 汉字版号）、剪影/折角封缄、偏好/作息/知交手记考据托盘与「去拜访 →」 |
| 美术 | `assets/ui/icons/source/achievements/npc_*.png` 及 `originals/`、`manifest.json` | 4 枚 96×96 色板合规像素成就徽章及 `achievement_badge.gd` 注册 |
| 测试 | `tests/ui/test_camp_npcs.gd`、`tests/ui/test_camp_dock.gd`、`tests/ui/test_codex.gd`、`tests/ui/test_achievement_art.gd` | 模型、存档迁移、防篡改、桌面点击、邻里茶话、图鉴双向跳转、活态小人天气/人群行为与徽章像素验收 |

---

## 十位具名邻里与灵伴名录

数据唯一真相源为 `scripts/models/camp_npcs.gd::NPCS`。其中前 8 位在 **本阵 Lv.1** 即常驻可结识，**萤** 与 **玄海** 随本阵扩建解锁：

| 序号 | ID | 姓名 · 头衔 | 分组 | 常驻设施 | 桌面 `villager_role` | 解锁等级 | 偏好赠礼（花费） | 寒暄回礼（每日限 3 次） | 趣闻回礼（第 1/3 次） |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 零壹 | `innkeeper_osuzu` | 阿铃 · 旅店女将 | 町民 | 居所町家 | `innkeeper` | Lv.1 | 松木柴薪（木材 ×15） | 金币 ×15 | 木材 ×8 |
| 零贰 | `blacksmith_genzo` | 源藏 · 炉火铁匠 | 匠师 | 兵装炉坊 | `blacksmith` | Lv.1 | 粗炼铁锭（铁锭 ×3） | 金币 ×15 | 金币 ×12 |
| 零叁 | `storyteller_soan` | 宗安翁 · 庭院说书长者 | 长者 | 本阵庭院 | `storyteller_elder` | Lv.1 | 清茶一盏（金币 ×25） | 木材 ×10 | 金币 ×15 |
| 零肆 | `shrine_kaede` | 枫 · 守阁巫女 | 町民 | 功绩绘马阁 | `shrine_keeper` | Lv.1 | 净坛星尘（星尘 ×2） | 金币 ×15 | 金币 ×14 |
| 零伍 | `child_komame` | 小豆 · 风车童子 | 町民 | 居所空地 | `play_child_a` | Lv.1 | 三色团子（金币 ×15） | 木材 ×10 | 金币 ×10 |
| 零陆 | `watchman_tetsuzo` | 铁造 · 巡夜更夫 | 匠师 | 营地长街 | `watchman` | Lv.1 | 防风松明（木材 ×12） | 金币 ×15 | 木材 ×10 |
| 零柒 | `pet_mikan` | 蜜柑 · 檐下橘猫 | 灵伴 | 居所暖檐 | `pet_cat` | Lv.1 | 晒干小鱼（金币 ×15） | 金币 ×12 | 金币 ×15 |
| 零捌 | `pet_kohaku` | 琥珀 · 庭院柴犬 | 灵伴 | 町街草径 | `pet_dog` | Lv.1 | 耐咬皮绳（兽皮 ×2） | 木材 ×10 | 木材 ×12 |
| 零玖 | `tea_maiden_hotaru` | 萤 · 茶屋花娘 | 町民 | 本阵茶亭 | `tea_maiden` | Lv.6 | 花蜜琥珀（琥珀 ×2） | 金币 ×18 | 金币 ×18 |
| 拾 | `monk_genkai` | 玄海 · 云游行脚僧 | 长者 | 功绩阁长廊 | `chronicler` / `traveling_monk` | Lv.12 | 沉香灵灰（灵灰 ×2） | 金币 ×20 | 木材 ×14 |

---

## 情谊成长、互动动作与情境对白

### 情谊等级（`BOND_THRESHOLDS`）

单角色情谊值上限记为 `9999`，按累计情谊值划分为 6 档（Lv.0–Lv.5）：

| 情谊等级 | 所需累计情谊 | 称号 | 玩法解锁 |
| --- | --- | --- | --- |
| Lv.0 | 0 | 萍水相逢 | 首次互动即标记为「已结识」并收录进图鉴「邻里卷」 |
| Lv.1 | 20 | 初识 | 解锁第 3 项互动 **听闻趣事（`story`）** |
| Lv.2 | 50 | 熟络 | — |
| Lv.3 | 100 | 知交 | 解锁该角色深层 **知交手记**（邻里茶话与图鉴同步展示）；双灵伴达 Lv.3 解锁秘闻「猫狗双全」 |
| Lv.4 | 180 | 莫逆 | — |
| Lv.5 | 300 | 营地挚友 | 任意一位达到即解锁成就 **莫逆之交** |

### 三项克制互动（`GameModel._interact_npc`）

所有互动统一通过 `GameModel.execute("npc_interact", "<npc_id>@<verb>")` 触发：

| 动作 `verb` | 情谊增量 | 前置条件与消耗 | 经济回礼约束（防破坏挂机经济平衡） |
| --- | --- | --- | --- |
| `talk`（寒暄/摸头） | +12 | 本阵达到该角色 `unlock_camp`；无消耗 | 全营地每日（按 `journey_day()` 刷新）前 **3 次**（`DAILY_TOKEN_CAP = 3`）附带小额回礼并记入账本；超出后仍可免费寒暄增进情谊 |
| `gift`（赠偏好物） | +35 | 本阵已解锁且金币/木材/对应材料充足 | 立即扣除 `gift_cost`（金币/木材记入账本），播放专属谢礼对白与爱心/星点反馈 |
| `story`（听闻趣事） | +18 | 本阵已解锁且该角色情谊 ≥ **Lv.1 初识** | 轮播该角色 3 段风物趣闻；仅每名角色的 **第 1 次与第 3 次**（`story_index in [0, 2]`）发放一次性趣闻回礼，杜绝无限刷资源 |

执行成功后的返回字典供控制器转发给 `GameView.show_npc_interaction_result(result)`：

```gdscript
{
	"ok": true,
	"npc_id": String,
	"verb": "talk" | "gift" | "story",
	"newly_met": bool,
	"bond_delta": int,
	"bond": int,
	"bond_level": int,
	"bond_title": String,
	"leveled_up": bool,
	"story_index": int,
	"reward_text": String,
}
```

### 情境对白优先级（`CampNpcs.contextual_line`）

寒暄与桌面点击气泡根据实时环境上下文 `env = {weather_mode, phase, phenomenon, summer_sun}` 按严格优先级择句：

1. 若 `verb == "gift"` → 返回该角色 `gift_reply`；
2. 若 `verb == "story"` → 按 `story_index % stories.size()` 轮播 `stories`；
3. 否则在 `greetings` 字典中依次匹配：
   `active_phenomenon`（`rainbow` / `blood_moon` / `fireflies` / `meteors` / `full_moon`）
   → `late_night`（深夜）
   → 天气态 `rain`（涵盖 `rain / moderate_rain / severe / lightning`）/ `snow`（`light_snow`）/ `fog`
   → `summer_sun`（晴暖夏日撑伞时段）
   → `evening`（傍晚）
   → `clear`（默认晴日）。

---

## 桌面活态小人行为引擎（`camp_villagers.gd`）

桌面营地条上的像素小人既是营地氛围载体，也是具名邻里在桌面上的直接化身。

### 1. 人口阶梯与建筑驻留

营地按本阵等级分为 5 档（`_camp_tier()`：`Lv.1–5` → Tier 0、`Lv.6–11` → Tier 1、`Lv.12–20` → Tier 2、`Lv.21–29` → Tier 3、`Lv.30+` → Tier 4）：

- **驻点居民（`residents`）**：围绕 5 座建筑锚点生成（居所 5→9 人、兵装 2→3 人、本阵 4→8 人另加冬/秋季节专属角色、功绩阁 1→5 人、竞技场 2→5 人）。
  - Lv.1 即保证 5 处设施皆有鲜活日常：居所门前女将清扫、打水工、闲聊女子与嬉戏孩童；兵装炉坊铁匠打铁与搬运矿石学徒；本阵管事、长椅茶客与 **庭院说书长者 + 听书孩童**；功绩阁守阁巫女；竞技场对练武者。
- **跨建筑通勤行人（`commuters`）**：数量由 `clampi(8 + int(camp_level / 3), 8, 20)` 决定，从 Lv.1 的 8 名平滑增至 Lv.39 的 20 名；叠加常驻居民后，白日晴天总户外人数从 **Lv.1 约 22 人** 成长至 **Lv.39 约 50 人**。
- **陪伴组合场景**：
  - **牵手漫步母子（`mother_child`）**：晴朗/轻雾白日结伴慢行，夏日晴暖时共遮一柄和纸太阳伞；大风/严寒/浓雾或临夜时分开避归。
  - **雨中共伞同行（`shared_umbrella`）**：小雨白日/黄昏出现一对共撑朱红油纸伞缓步穿行的同伴。
- **村落灵伴（`pets`）与巡夜更夫（`watchman`）**：
  - 橘猫 **蜜柑** 常驻居所暖檐打盹/巡步（低温 `< 4 °C`、雨雪或深夜入室；傍晚 ≥ `6 °C` 且 `20:10` 前可留户外）。
  - 柴犬 **琥珀** 常驻居所草径陪孩童奔跑，且在 **温和白日小雪（`weather_id == 4`）** 时会留在雪地扑雪玩耍；雨天、浓雾、大风、严寒、傍晚及深夜入室。
  - 巡夜更夫 **铁造** 于深夜 `late_night` 独挑油灯敲击木柝巡遍长街（仅极端恶劣天气回屋）。

### 2. 四类人群、16 种服饰与四季/节庆换装

- **人群细分（`archetype`）**：`man`（男人）、`woman`（女生）、`elder`（老人，银发胡须/发髻与慢速步态）、`child`（小孩，矮身形、高步频与风车/捕虫网/三色团子道具）。
- **基础服饰与动态换装（`_effective_garment` / `_seasonal_tunic`）**：
  - 覆盖 `happi`（法被）、`haori`（羽织）、`apron`（工匠围裙）、`hakama`（武士宽袴）、`ronin_cloak`（旅人披风）、`mino`（雨雪草编蓑衣）、`kosode`（小纹和服）、`furisode`（长振袖）、`kappogi`（割烹着）、`miko`（巫女服）、`shawl`（秋冬披肩）、`hanten`（棉半缠）、`haori_elder`（长者羽织）、`monk_robe`（素袍）、`jinbei`（夏日甚平）、`festival_vest`（花襟小褂）、`winter_coat`（冬日棉袄）。
  - **雨雪自适应**：未打伞的户外男性在雨/中雨/小雪中自动换穿草编蓑衣 `mino`。
  - **温季自适应**：冬季或 `temperature <= 4 °C` 时孩童换冬袄、长者换棉半缠，非巫女/蓑衣角色自动佩戴冬日围巾（老少在 `<= 7 °C` 即提前围巾保暖）；夏季或 `>= 26 °C` 时孩童换甚平、衣色整体微调清爽，秋季则偏向暖枫色调。
- **节庆、事件与节气微装扮（`set_occasion`）**：响应营地 8 大节庆、4 类特殊事件与节气微饰——圣诞帽/礼盒（`christmas`）、女巫帽/狐面/南瓜提桶（`halloween`）、狐面/红钵卷/金扇（`summer_matsuri`）、樱花冠（`hanami`）、兔耳灯笼（`mid_autumn`）、祈愿短册（`tanabata`）、商队行囊（`caravan_market`）、篝火杯盏（`bonfire_feast`）以及春风放纸鸢线轴（`term_decor == "kite"`）。

### 3. 天气、温度、风力、昼夜与特殊天象响应矩阵

| 环境条件 | 判定阈值（源码口径） | 活态小人与灵伴行为 |
| --- | --- | --- |
| 晴暖夏日（太阳伞） | `is_summer_sun()`：`clear`、白日 `07:30–17:30`、`|wind| < 0.55`、`cloud_cover < 0.72`、夏季或 `>= 26 °C` | 女生与 `>= 27.5 °C` 的长者撑起 5 色和纸 **太阳伞**（母子共遮一伞），男丁摇扇，孩童执风车/捕虫网/团子 |
| 大风 / 严寒 / 酷暑 | `|wind| >= 0.55` / `<= -6 °C` / `>= 32 °C` 白日 | 优先护送老人、孩童与猫犬入室避险；长椅茶客除外仍留阴处歇脚 |
| 浓雾 | `weather_id == 13` | 孩童与柴犬入室，成年居民与行人继续在雾中慢行 |
| 小雨 / 中雨 | `rain` / `moderate_rain` | 常驻居民、老人、孩童与猫犬全部入室；仅保留 2–6 名成年通勤行人撑迎风倾斜的 **4 色油纸伞**（含一对共伞同行者） |
| 小雪 | `light_snow` | 老人与橘猫入室；成年行人撑油纸伞或穿草编蓑衣戴积雪斗笠；冬袄玩雪孩童与柴犬在白日温和雪中嬉戏；冬雪积深 `> 0.10` 时出现铲雪工与堆雪人孩童 |
| 干雷暴 | `lightning` | 老少与猫犬入室，仅留极少数成年守卫与急行行人 |
| 极端恶劣天气 | `Calendar.is_severe_weather(...)`（含风暴/暴雪/风力 ≥ 75%） | **全员（含巡夜更夫与猫犬）撤回室内，户外 0 人** |
| 傍晚（`evening`） | 黄昏转夜 | 非夜间岗位与老少回屋，保留夜间值守与晚归行人且全员提灯；夏夜流萤/满月/节庆夜允许对应观赏人群留驻至 `20:30` / `22:00` |
| 深夜（`late_night`） | 宵禁后至破晓前 | 全街静谧，仅余巡夜更夫 **铁造** 提灯击柝巡行 |
| 雨后彩虹 | `phenomena.x >= 0.18` 且白日 | 仰望天空、孩童跳跃欢呼、彩光星点飘浮 |
| 夏夜流萤 | `phenomena.w >= 0.20` 且夜幕降临 | 孩童追逐流萤、女生驻足观赏 |
| 新月流星 / 满月 | `phenomena.y >= 0.20` / `moon_illumination >= 0.90` | 驻足仰望观星或赏月（长者、巫女、茶娘等 `moon_viewer`） |
| 望夜赤月 | `phenomena.z >= 0.20` | 老人、孩童与猫犬立即避归室内；留守成人显露敬畏戒备姿态，更夫加密击柝 |

### 4. 悬停微回应与桌面点击寻人

- **悬停微回应（`trigger_hover_probe`）**：鼠标在营地条上方划过时，半径 `22 px` 内的户外居民、行人或猫犬会以独立冷却触发轻挥手、点头、猫犬轻跳与细微光点；开启「减少动态效果」时自动关闭。
- **点击直达邻里（`pick_npc_at`）**：在 `CampDock._gui_input()` 中，道路区域鼠标悬停具名角色时自动切换手型光标；左键（半径 `20 px`）或右键（半径 `24 px`）点击命中后发出 `npc_clicked(npc_id)`，在角色头顶浮现 3.2 秒无描边和纸对白气泡（`show_speech_bubble`），同时打开 **本阵 → 邻里** 并聚焦该角色。

---

## 交互界面、成就与图鉴联动

### 1. 本阵第四厅「邻里茶话」（`camp_npc_panel.gd`）

- **入口**：本阵庭院底部檐廊条「邻里」、室内右上胡桃木札切换器「邻里」、室内键盘 `Q/E` 切厅、桌面营地条直接点击小人/猫犬、或异闻图鉴「邻里卷」详情里的「去拜访 →」。
- **布局（`1120 × 700` 无描边和纸/胡桃木）**：
  - 左侧名录：展示结识进度（`已结识 X / 10`）、今日寒暄回礼余量（`今日寒暄回礼余 N 次`）、5 枚群体筛选签（`全部 / 町民 / 匠师 / 长者 / 灵伴`）与双列角色卡（含整数倍像素头像、情谊称号、未解锁 Lv.6/Lv.12 灰墨剪影）。
  - 右侧展台与详情：顶部 `5×` NEAREST 像素角色展台（内嵌 `邻里图鉴 →` 入口与互动爱心/星点反馈）、情谊进度条、动态天气/天象情境对白牌、三键互动栏、小传、作息与天时说明及 Lv.3 知交手记。

### 2. 四项邻里成就与 96×96 像素徽章

在 `game_data.gd::ACHIEVEMENTS` 与 `achievements.gd` 新增 4 项邻里成就（详情同步于 [成就系统](ACHIEVEMENTS.md)）：

| 成就 ID | 名称 | 分卷 | 判定口径 | 目标 | 奖励 |
| --- | --- | --- | --- | --- | --- |
| `npc_first_greet` | 初闻烟火 | 扎下营盘（Stage 1） | `kind: "npc_met"` | 结识 1 位营地邻里或灵伴 | 金币 ×60 |
| `npc_meet_all` | 满城故交 | 磨砺自身（Stage 2） | `kind: "npc_met"` | 结识并收录全部 10 位邻里与灵伴 | 木材 ×180 |
| `npc_best_friend` | 莫逆之交 | 远行千里（Stage 3） | `kind: "npc_max_bond"` | 任意邻里情谊达到 Lv.5 营地挚友 | 金币 ×400 |
| `npc_pet_whisperer` | 猫狗双全 | 秘闻（Stage 4 隐藏） | `test: "npc_pet_whisperer"` | 橘猫蜜柑与柴犬琥珀情谊均达 Lv.3 知交 | 金币 ×260 |

4 枚像素徽章位于 `assets/ui/icons/source/achievements/npc_{first_greet,meet_all,best_friend,pet_whisperer}.png`（附 `originals/` 512×512 原图、`.import` 与 `manifest.json` SHA-256 校验），严格遵守 96×96 二值 Alpha、11 色专属色板与 `80 px` 视觉居中约束（由 `tests/ui/test_achievement_art.gd` 自动验收）。

### 3. 异闻图鉴 3.0「邻里卷」（`codex.gd` / `codex_card.gd` / `codex_page.gd`）

- 登记于 `Codex.VOLUMES` 第三位（`monsters` → `humans` → `neighbors` → `almanac`），在胡桃木匣顶沿呈现露耳书签「邻里卷」及未读朱红圆点。
- **贴裱生态标本片**：复用图鉴 3.0 的四隅宣纸裱角与汉字版号（`零壹`–`拾`）；已结识角色以彩色 NEAREST 像素立绘展示并带情谊角标（如 `Lv.3`），未结识与未解锁（`Lv.6` / `Lv.12`）角色均以暗墨剪影 + 折角封缄 + `？？？` 呈现，检索时绝不泄露未结识姓名。
- **右侧考据托盘**：展示角色分组与版号、5× 像素展台、情谊称号、**偏好** / **作息与天时** / **知交手记**，并提供 **「去拜访 →」** 按钮一键跳转回「邻里茶话」；从「邻里茶话」跳入时顶部显示 **「返回邻里」** 按钮并支持 `Esc` 逐层返回。
- **图鉴里程碑**：`codex.gd::MILESTONES` 同步注册 `codex_n_4`（初闻烟火，结识 4 人，金币 ×80）与 `codex_n_10`（十里芳邻，结识全部 10 人，金币 ×240 + 木材 ×160）。

---

## 存档 v10 结构、迁移与防篡改校验

`scripts/services/save_store.gd` 现行格式为 `CURRENT_VERSION = 10`（`user://expedition_v1.json`），新增两处持久化块：

```json
{
  "version": 10,
  "npc_bonds": {
    "daily_tokens_day": 1,
    "daily_tokens_used": 0,
    "entries": {
      "innkeeper_osuzu": { "met": true, "bond": 117, "talks": 1, "gifts": 3, "stories": 0 }
    }
  },
  "codex": {
    "monsters": {},
    "humans": {},
    "neighbors": {
      "innkeeper_osuzu": { "met": true, "unread": false }
    },
    "claimed_milestones": []
  }
}
```

- **旧档迁移（v9 → v10）**：缺省 `npc_bonds` 自动补齐为 `CampNpcs.default_state()`，缺省 `codex.neighbors` 补齐为空字典，并运行 `Codex.sync_from_progress(migrated, false)` 对齐。
- **白名单校验（`_npc_bonds_block` / `_codex_block`）**：拒绝未知 NPC ID、非法字段类型、越界数值（`bond` 范围 `0..9999`，互动计数 `0..99999`，`daily_tokens_used` 范围 `0..DAILY_TOKEN_CAP`），任何篡改判定为存档损坏并安全回退 `.bak` 备份。

---

## 扩展指南：如何新增一名具名邻里

如需扩展新邻里角色，按以下 6 步同步即可保持全链路一致：

1. **模型定义**：在 `scripts/models/camp_npcs.gd::NPCS` 追加条目（唯一 `id`、`villager_role`、`unlock_camp`、`gift_cost`、`greetings`、`stories`、`bio`/`habit`/`bond_note`）。
2. **桌面化身**：在 `scripts/views/camp_villagers.gd::_build_resident_specs()` 对应建筑与档位添加同 `role` 居民，并在 `role_to_npc_id()` 确认可映射。
3. **像素立绘**：若使用了新帽饰/衣型/灵伴形态，在 `scripts/views/camp_npc_portrait.gd` 补齐对应绘制分支。
4. **成就与图鉴目标**：若总数变化，同步核对 `game_data.gd` 中的 `npc_meet_all` 目标数、`codex.gd` 中的 `codex_n_10` 目标数与 `tests/ui/test_camp_npcs.gd` 断言。
5. **成就徽章（如新增成就）**：在 `assets/ui/icons/source/achievements/` 生成 96×96 合规图与原图、登记 `manifest.json` 及 `achievement_badge.gd`，运行 Godot 无头导入。
6. **回归验证**：运行下方专项验证脚本与素材布局检查。

---

## 验证与验收命令

测试均使用隔离临时存档，不读写玩家真实进度：

```sh
# 1. 素材目录结构校验
python3 tools/check_asset_layout.py

# 2. 完整回归（含 test_camp_npcs / test_codex / test_camp_dock / test_achievement_art）
Godot --headless --path . --script tests/test_runner.gd

# 3. 单跑邻里专项（可按需与 test_codex / test_achievement_art / test_camp_dock 组合）
# 入口脚本：tests/ui/test_camp_npcs.gd（由 test_runner.gd 自动调用）
```
