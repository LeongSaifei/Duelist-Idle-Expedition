# 成就系统

[玩法导航](README.md) · [设计理念与视觉规范](../UI/design-principles.md) · [历史调整](../releases/2026-10-28.md)

## 定位与领取流程

成就标记玩家在旅团成长与远征中的决策里程碑，本身不制造额外决策。成就首次达成后记为**待领取**，营地条「功绩阁」牌匾文字右侧亮起红点；进入功绩阁在对应绘马牌上点击「领取」后，金币、木材或秘银随即入账（秘银满仓时保留奖励，腾出空间后再领）。打开功绩阁自动定位至待领取条目，领完最后一项后红点消失。

成就定义与奖励以 `scripts/models/game_data.gd::ACHIEVEMENTS` 为唯一真相源；已解锁记录永久保留在存档中，资源花掉不回退，同一 ID 奖励只发一次。

## 判定口径

每次状态刷新全量重算，不做易漏接的事件订阅；展示进度截断至 `min(progress, goal)`。

| `kind` | 口径 | 代表成就 |
| --- | --- | --- |
| `roster` | 已招募人数 | 初结旅团（4 人）/ 群英荟萃（6 人） |
| `party` | 当前上阵人数 | 五骑齐发（5 人） |
| `cleared` | 首通远征关卡数 | 初踏征途（1 关） |
| `duels` | 首通区域决斗数 | 初克强敌（1 处）/ 五境扬名（5 处） |
| `any_level` | 所有成员最高等级 | 小有所成 / 独当一面 / 登峰造极（Lv.5 / 10 / 20） |
| `all_level` | 全部已招募成员最低等级（空队不算） | 齐头并进（全员 Lv.10） |
| `any_gear` | 所有成员最高强化等级 | 开炉淬火 / 初试锋芒 / 百炼成钢（+1 / +5 / +10） |
| `broken` | 已完成突破的成员数 | 初破桎梏（1 人） |
| `spec` | 已选定专精种类数 | 道有专攻（1 种）/ 博采众长（8 种） |
| `camp` | 营火等级 | 薪火渐旺 / 灯火可亲 / 灯火通明（Lv.5 / 10 / 20） |
| `gold` | 当前金币余额 | 小有积蓄（10,000） |
| `weather_types` | 截至当前营历日历经的自然天气种类数（1–17） | 观云识天（6 种）/ 风云变幻（12 种） |
| `seasons` | 截至当前营历日历经的季节数（1–4） | 四时更迭（春夏秋冬四季） |
| `solar_terms` | 截至当前营历日历经的二十四节气数（1–24） | 初识节候（6 节气）/ 二十四番（24 节气） |
| `camp_days` | 当前营地历日（第 N 天） | 岁华一轮（迈入第 2 年 / 第 121 日） |
| `festivals` | 截至当前营历日历经的营地大节假日数（1–8） | 佳节频逢（2 节）/ 岁时同欢（全部 8 节） |
| `special_events` | 截至当前营历日历经的营地特殊事件类数（0–4） | 四方雅集（全部 4 类事件） |
| `festival_battles` | 是否在节假日或特殊事件当日赢得过战斗 | 佳节挥锋（节庆或事件日获胜） |
| `codex_monsters` | 图鉴已击败收录或历史通关涵盖的独特远征敌兵种数（最多 14 种） | 初识百怪（7 种）/ 群魔尽录（14 种） |
| `npc_met` | 已结识的营地邻里与灵伴人数（最多 10 位，见 [营地邻里与活态小人](CAMP_NPCS.md)） | 初闻烟火（1 位）/ 满城故交（10 位） |
| `npc_max_bond` | 所有营地邻里中的最高情谊等级（Lv.0–Lv.5） | 莫逆之交（Lv.5 营地挚友） |

## 成就目录（35 条公开 + 19 条秘闻）

- **公开成就（35 条）**：分四类展示——**扎下营盘**（5 条，含初闻烟火）、**磨砺自身**（10 条，含满城故交）、**远行千里**（10 条，含莫逆之交）以及独立专类 **岁时风物（10 条）**：覆盖营地天气（观云识天 / 风云变幻）、二十四节气（初识节候 / 二十四番）、四季与历年（四时更迭 / 岁华一轮）、节假日与特殊事件（佳节频逢 / 岁时同欢 / 四方雅集 / 佳节挥锋）。阈值对齐现有系统成长、营历与邻里节点。
- **隐藏秘闻（19 条）**：由 `Achievements._condition()` 判定复合条件——`lone_wolf`（独行客）、`bare_hands`（赤手空拳）、`even_keel`（步调一致）、`carry`（一人成军）、`hoarder`（仓廪实）、`gambler`（手气不错）、`awakened`（破茧）、`mutual`（同归于尽）、`all_clear`（走遍三境）、`peerless`（天选之人）、`minimalist`（精兵简政）、`hearth_keeper`（安土重迁）、`storm_battle`（风雨无阻：恶劣天气日获胜）、`moonlit_battle`（月下试剑：每季十五望夜获胜）、`codex_boss_hunter`（四脉伏首）、`all_weathers`（阅尽晴雪：历经营地全部 17 种天气）、`christmas_battle`（雪夜赠礼：圣夜圣诞或除夜岁末获胜）、`solstice_battle`（二至论剑：夏至或冬至当日获胜）与 `npc_pet_whisperer`（猫狗双全：将橘猫蜜柑与柴犬琥珀情谊均提升至 Lv.3 知交）。
- **遮蔽口径**：未解锁秘闻在判定层即遮蔽名称、描述与奖励，卡片显示暗木 `?` 盲牌；公开总进度（`0/35`）不计入秘闻，秘闻分类仅展示已发现数，不泄露隐藏总数。

## 存档结构

- `achievements: [成就 ID]`：永久已解锁列表，旧档缺省按空数组处理。
- `pending_achievement_rewards: [成就 ID]`（v6 起引入，现行存档 `SaveStore.CURRENT_VERSION = 10`）：已解锁、尚待领取的列表，白名单校验要求每项属于已解锁列表且不重复；v5 及更早旧档迁移时按空数组初始化。

## 界面、像素图标与动效

- **入口与画布**：营地条「功绩阁」建筑或快捷键 `6` 打开（`Esc` 返回），运行于 `1120 × 700` 无顶栏固定画布（`scripts/views/achievement_page.gd`、`achievement_card.gd`、`achievement_badge.gd`）。
- **神社绘马挂架**：暖杉木绘马架（笠木贯木、立柱榫卯、横挂木与黄铜挂钉）承托最多 5 列挂绳桧木绘马牌，左上角雕刻「功绩录」木牌展示公开进度；六枚像素分类图标（全部 / 扎下营盘 / 磨砺自身 / 远行千里 / 岁时风物 / 秘闻）负责筛选。
- **54 枚像素图标**：`assets/ui/icons/source/achievements/` 保存全部 35 条公开成就与 19 条秘闻的 96×96 运行图及 `originals/` 原图，绘马牌按 `TEXTURE_FILTER_NEAREST` 近邻采样展示；分类图标位于 `assets/ui/icons/{source,frames}/achievement_categories/`。旧版复杂勋章归档于 `archive/achievement_art/ornate/`。
- **克制动效与音效**：静置沉静，悬停时绘马牌绕顶部挂绳孔轻摆并播放木碰音效，领奖时伴随短暂光芒与五音递进轻铃（`ui_audio.gd::CLAIM_PITCHES`）；「减少动态效果」与窗口隐藏会暂停动画。

## 重建与验证

```sh
# 重建成就图标 / 分类图标（不读写玩家存档）
Godot --headless --path . --script tools/icons/build_achievement_icons.gd
uv run --with pillow python tools/icons/build_achievement_categories.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit

# 回归测试与预览
Godot --headless --path . --script tests/test_runner.gd
Godot --headless --path . --script tests/ui/test_achievement_layout.gd
Godot --headless --path . --script tests/ui/test_achievement_art.gd
Godot --path . --script tools/ui/preview_achievement_page.gd -- --smoke-test
Godot --path . -- --smoke-test --keyboard-smoke --achievements-only
```

预览与测试截图均写入 `.local/artifacts/`，不读取或覆盖玩家存档。
