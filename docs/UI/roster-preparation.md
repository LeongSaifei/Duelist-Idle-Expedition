<!-- doc-meta: kind=spec status=active -->
# 居所界面设计、排版规范与接口契约

[文档首页](../README.md) · [界面总览](README.md) · [设计理念与排版规范](design-principles.md) · [术语词典](../GLOSSARY.md) · [场景编辑](scene-editing.md)

**居所**（页面键 `"roster"`，入口 `pages.roster`）是旅团休整、观赏成员与单角色培养的专属沉浸式空间。它与 **远征** 严格解耦：居所不承担上下阵或编队拖拽，只负责让已招募同伴以真比例立于町家多层木构室内，并在点选成员时由右侧轻盈滑出一卷 **396 px 单层胡桃木和纸卷宗**，完成修习、洗练天赋与装备强化。

---

## 一、设计哲学与空间架构

1. **全景舞台优先**：进入居所默认处于无抽屉全景态，玩家先看到完整的町家室内空间、昼夜四季外景、站立成员与 1F 檐廊来访邻里，而不是静态表单或列表网格。
2. **和纸与木构表达层次**：用材质纹理（手抄和纸、深胡桃木、榻榻米织纹）、明度梯度、柔和接触影与方向高光区分层级；严禁给面板、卡片、按钮、木牌和输入框加显性外描边、双线框或四角装饰铆钉（键盘焦点环除外）。
3. **绝对像素工艺**：室内像素底图（`560 × 350`）、角色序列帧与 96×56 武器锻造立绘均采用 `TEXTURE_FILTER_NEAREST`（近邻采样），按整数倍或真比例像素标尺渲染，禁止模糊双线性滤波。
4. **严格 MVC 与单源契约**：视图只消费只读快照副本并发出意图信号；所有布局常量、16 组拟音标识、动效参数与昼夜生活态枚举统一收口于 `scripts/contracts/residence_contract.gd`（`ResidenceContract`），页面音频与动效生命周期统一接入 `PageRegistry`。

```mermaid
flowchart LR
    Model["GameModel（roster / bag / neighbors 快照）"] --> View["GameView & PageRegistry"]
    View -->|"present_snapshot / apply_environment_context"| Page["ResidencePage（pages.roster）"]
    Page --> Presenter["RosterPagePresenter（只读数据投影）"]
    Page --> Stage["ResidenceHallStage（多层大厅 / 2.5D 光影 / 活态节律）"]
    Page --> Neighbors["VenueNeighbors（1F 檐廊来访邻里）"]
    Page --> Drawer["RosterPage（396px 右侧卷宗 / 档案与装备双签）"]
    Stage --> Interior["ResidenceInteriorArt（560×350 四季昼夜月相室内合成）"]
    Drawer --> ForgeArt["WeaponForgeArt（96×56 武器展台）"]
    Page -->|"sound_requested（DOMAIN_RESIDENCE）"| Bus["AppEventBus → AudioService → UiAudio"]
    Page -->|"action_requested（upgrade / forge / bag_use）"| Ctrl["GameController → ActionRegistry"]
```

---

## 二、画布几何与布局规范

### 2.1 固定画布与视口预算

管理界面锁定单一逻辑画布 **`1120 × 700`**（小屏由窗口系统等比缩放，严禁增加窄屏重排分支或全局顶栏）：

| 区域 | 尺寸与位置 | 说明 |
| --- | --- | --- |
| 室内像素母版 | `560 × 350`（精确 2× 铺满 `1120 × 700`） | 保持 `1.6 : 1` 像素纵横比，卷宗展开时微推镜头 `zoom = 1.0 + 0.045 * t` 并平滑平移聚焦选中角色 |
| 1F/2F/3F 榻榻米有效区 | 母版 `x = 32..428`，`y = 190..315` | 居中于左中厅面，右侧保留箱楼梯（`room_stair_up.png`）或顶层箪笥柜（`room_top_right.png`） |
| 后墙楼层木匾 | 悬挂于母版中梁 `y ≈ 20..50`，左右自动避让抽屉 | 显示大写中文楼层名（如“壹楼 大堂”“贰楼 雅阁”），悬停时底缘显现微弱楼层点阵，无顶栏胶囊冗余 |
| 右侧卷宗抽屉 | 宽 `396 px`（`ResidenceContract.DRAWER_WIDTH_PX`），右缘留白 `12 px`，垂向自适应内容高度 | 全景态完全隐藏；展开时由 `drawer_progress_changed` 同步推开 `HallStage` 相机与 1F 来访邻里右界 |
| 1F 檐廊来访邻里带 | `y ≈ 0.980..0.985`（母版底部木走廊），三段横行区间 `x ∈ [0.10..0.60]` | 严格位于前排角色脚底铭牌下方，且 `offset_right = -hall_stage.drawer_width`，绝不遮挡铭牌或侵入卷宗 |
| 2F/3F 楼梯热区 | 上楼箱梯位于右侧 `x = 432..552`；下楼梯口位于左侧 `x = 4..54` | 悬停亮起暖金灯笼光带与方向木签（“▲ 上2楼” / “▼ 下1楼”），与角色点击热区严格互斥不交叠 |

### 2.2 每层 6 席站位与真比例标尺

- **楼层解锁**：每层固定 `SLOTS_PER_FLOOR = 6` 席（为 50 名同伴预留多层纵深）。1F 初始开放；2F 及以上由本阵等级阶梯解锁（首层门槛本阵 `Lv 15`，由 `GameData.residence_unlocked_floors(camp)` 驱动），未解锁楼层不显示上楼箱梯。
- **双排纵深契约**（定义于 `ResidenceContract`）：
  - `1..3` 人单排：`ny = SINGLE_ROW_NY = 0.775`，`depth_scale = 1.02`；
  - `4..6` 人双排：后排 `1..2` 人立于障子门前 `ny = BACK_ROW_NY = 0.680`（`depth_scale = 0.86`），前排 `3..4` 人立于中景榻榻米 `ny = FRONT_ROW_NY = 0.818`（`depth_scale = 1.02`）；
  - 后排节点先绘制、前排后绘制，实现自然 Z 序遮挡；同一排全部角色共用唯一归一化像素标尺 `UNIFORM_HERO_ZOOM = 1.25`（禁止按单角色外框强行拉高矮个子或压缩巨型角色），点击播放动作时锁定待机比例且关闭 `clip_contents`，确保宽挥砍武器不被裁切。
- **铭牌防重叠排布**：`compute_nameplate_layouts()` 按前后排分别执行水平推挤与左右画布收敛（`x >= 4 px`，`end.x <= active_hall_width - 4 px`），满 6 席且抽屉展开时仍保持零重叠、零左裁切。

### 2.3 右侧 396 px 卷宗内部结构

| 分区 | 材质样式 | 构成与职责 |
| --- | --- | --- |
| 顶部身份头（`Portrait`） | 嵌于深胡桃木底板（`StyleBoxEmpty` 零多余套壳） | 左侧主标题（正式名）+ 副标题（六职业名）；右侧圆角暗木等级牌（`LevelBadge` + `/上限`）与关闭按钮 `×` |
| 折耳木签双标签（`DossierTabs`） | `wood_tab`（和风 45° 折耳木签，选中态无缝衔接米色和纸页并配朱砂顶冠与衔接桥 `_draw_ledger_tab_bridge`） | `档案`（`member` 14px） / `装备`（`forge` 14px）；未招募预览角色自动禁用装备签并轻响 `locked_thud` |
| 中段和纸内页（`LedgerSheet`） | `washi_inlay`（`#f3ebd7` 暖米和纸内嵌阴影） | **档案页**：2×2 浅米竹简属性格（生命 / 攻击 / 护甲 / 间隔，含悬停实时增量预览）→ 天赋区（朱砂标题 + 水平饰线 + 持有洗髓符时显露的 `洗练天赋（余 N 枚）` 静默按钮 + 体质/力量/敏捷三栏平衡刻度条）→ 战技浅米条（`SkillStrip`：左“战技”说明 + 右战技名）<br>**装备页**：`WeaponForgeArt` 武器展台（114 px 深杉木壁龛 + 10 阶淬炼刻度灯 + 底部木铭）→ 刀铭状态条 → 2×2 装备属性格（含悬停强化前后增量） |
| 底部操作漆台（`ActionLedge`） | 嵌于深胡桃木底板（`StyleBoxEmpty`） | 资材费用行（`ResourceText`，支持短缺单色标红与悬停差额提示）+ 营火上限分流条（达本阵等级上限时展示“营火 Lv N 修习上限”与“前往扩建 →”）+ 全宽朱漆木印主按钮（`wood_seal_ledge`，支持按住连点加速与进度金线） |

---

## 三、材质、色彩、对比度与 2.5D 光影规范

### 3.1 核心材质与文字色板

| 用途 | 背景色 | 前景文字色 | 对比度要求与说明 |
| --- | --- | --- | --- |
| 卷宗深胡桃木底板（`wood_drawer`） | `#3b291cf7`（带垂直木纹与左侧软投射影） | 主标题 `#fbf1dc` / 副标题 `#d4bfa0` / 费用正文 `#f4e8d0` | `≥ 7:1`（主文字）、`≥ 4.5:1`（辅助说明） |
| 卷宗和纸内页（`washi_inlay`） | `#f3ebd7` | 正文与数值 `#2c2117` / 字段标签 `#665644` / 增量 `#3d6b38`（`UI.GREEN`） | `≥ 10:1`（主数值）、`≥ 5.5:1`（次级标签） |
| 属性格 / 天赋底卡 / 战技条 | `#ece2cd`（`UI.flat_box`，3 px 圆角，零外框） | 数值 `#2c2117` / 标签 `#665644` | 靠明度微差形成内凹手账槽，严禁加描边 |
| 折耳木签（`wood_tab`） | 选中 `#f3ebd7` / 未选 `#4b3524` / 悬停 `#614530` / 禁用 `#332318c8` | 选中 `UI.INK` / 未选 `#d8c5a5` / 悬停 `#fae9c6` / 禁用 `#a6947c` | 选中与未选明度反差鲜明，禁用态保持可读 |
| 朱漆木印主按钮（`wood_seal_ledge`） | 常态 `#663024` / 悬停 `#7b3a2b` / 按压 `#52231a` / 禁用 `#312217` | 常态 `#faf0da` / 悬停 `#fce9b8` / 禁用 `#b29f87` | 禁用态文字在深木底上维持 `~5.0:1` 可读对比度，同时清晰区分不可点状态 |
| 资材不足高亮（`COST_SHORTAGE_COLOR`） | 深胡桃木漆台 `#3b291c` | `#e8846b`（暖朱红） | 仅将短缺单项标红，悬停费用行显示精确差额 |
| 场景角色脚底铭牌 | 常态 `#342317ee` / 悬停 `#452e1df5` / 选中 `#4f3421fa` + 底缘朱砂条 | `#f8eed6` / 选中 `#fff8e6` + `0.5 px` 暗影 | 深木实色木牌，确保在晴日浅色榻榻米与夜间冷蓝光影下均清晰锐利 |
| 空层和纸提示卡（`_draw_empty_floor_whisper`） | 白昼 `#f6edd8f4` → 夜间灯映 `#e8dac0f0`（零外描边、双层接触影） | 标题 `#2b2016`（配 5 px 朱砂印方点） / 正文 `#52402e` | 严禁向深灰褐线性插值导致黄昏对比度崩塌；全昼夜维持 `≥ 6.5:1` 清晰度 |

### 3.2 2.5D 光影管线与室外四季画窗

居所室内由 **三套专用着色器** 与 **实时室内合成器** 构成：

1. **`ResidenceInteriorArt`（`scripts/views/residence/residence_interior_art.gd`）**：将离线像素底图（`room_floor1/2/3.png`、`room_stair_up.png`、`room_top_right.png`）叠加到程序化四季昼夜室外画窗之上：
   - **1F 庭院廊门**：三层远山、白墙瓦塀、四季庭树（春樱/夏松/秋枫/冬雪松）、雪见灯笼，夜间点亮灯笼火光并绘制星点与月相；
   - **2F 圆窗（丸窓）**：浮世绘弧线富士山雪顶、松林远坡、左上斜伸四季花枝，夜间绘制星点与准确月相；
   - **3F 阁楼天窗**：多瓣暖/冷体积云、远寺屋脊剪影与飞雁，夜间转为深蓝星月夜空；
   - 缓存上限 96 张并注册至 `CacheRegistry`（`clear_cache()`）。
2. **`residence_interior.gdshader`**：施加昼夜冷暖色温、太阳/月光斜射窗影光束、提灯暖光池、1F 火钵余烬呼吸与雨雪窗外粒子氛围。
3. **`residence_actor_lit.gdshader` 与 `residence_actor_shadow.gdshader`**：为场上每个角色同步方向受光、提灯/火钵暖侧光与地面斜投真实轮廓影（阴影倾角随昼夜与月相平滑变化，与背景光束同向）。

---

## 四、排版、字号、文案与词典规范

### 4.1 字体双轨与字号红线

遵循 [设计理念与排版规范](design-principles.md) 与 [字体规范](typography.md)：

| 层级 | 字体组合 | 居所使用场景与字号 |
| --- | --- | --- |
| 实景木匾书法 | 字酷堂匡山楷书 | 后墙楼层木匾（`18 px`） |
| 标题与展示 | Crimson Pro + 方正FW筑紫A老明朝简D | 角色正式名、空层卡片主标题（`15 px`）、升级/强化庆贺横幅（`18 px`）、楼梯方向木签（`13 px`） |
| 正文与数值 | IBM Plex Sans + 霞鹜文楷 | 属性数值、标签页文字、按钮文字、战技名、费用行与空层说明（`12–14 px`） |
| 紧凑脚标与铭牌 | `CaptionLabel` + `UI.Typography.level_font()` | 天赋刻度（`11–12 px`）、属性增量（`11 px`）、武器展台铭文（`11–12 px`）、角色脚底铭牌（首选 `12 px`，极端长名保底 **`10 px`**，由 `ResidenceContract.NAMEPLATE_MIN_FONT_PX` 强制约束，**严禁低于 10 px**） |

- 多行富文本说明统一配置 `line_spacing >= 4`（`roster_page.gd` 为全部 `Preview / Reason` 设置 `line_spacing = 4`）。
- 所有 `Label` / `Button` 文本写入必须经由 `UI.set_copy()`；所有自绘与测宽必须经由 `UI.Typography.draw_text()`、`UI.Typography.text_width()`、`UI.Typography.draw_level()`、`UI.Typography.level_width()`。

### 4.2 等级、间距、标点与词典规则

- **等级唯一格式 `Lv N`**：
  - 脚底铭牌使用 `UI.Typography.draw_level()`；
  - 卷宗头部等级牌使用共享控件 `LevelBadge`；
  - 武器展台右上限读数使用 `UI.Typography.draw_level()` + `/cap`；
  - 按钮、庆贺飘字与文案模板统一使用 `CopyFormat.level(n)` 或 `[[level:%d]]`（例如“修习至 Lv 2”“强化至 Lv 1”“装备强化 Lv 5”），严禁出现 `Lv.5`、`5 级` 或 `+5` 等旧写法。
- **间距与分隔**：并列字段统一走 `CopyFormat.meta()` / `CopyFormat.join_meta()`（使用四分之一空格 `U+2004` ` `，例如“壹楼 大堂”“已编队 甲队”），玩家可见文字**严禁使用中圆点 `·`** 或手拼固定多空格。
- **中文标点与文案长度**：引用统一用中文双引号 `“”`（内层 `‘’`），动态引用走 `CopyFormat.quote()`；按钮写动作、提示写原因与下一步，单条普通提示不超过 75 字。
- **文案外置单源**：居所玩家可见文案集中维护于 [residence_ui.json](../../data/copy/residence_ui.json) 与 [labels/residence_ui.json](../../data/copy/labels/residence_ui.json)，由 `GameText.residence_ui()` 与 `GameText.residence_ui_list()` 读取；公共术语使用 `[[term:类别/ID]]` 经 `Glossary` 解析（如 `[[term:PAGE_NAMES/camp]]`、`[[term:DOCTRINES/tempering]]`、`[[term:VERBS/reroll]]`），严禁在脚本内硬编码业务中文或判断本地化文本字面量。
- **情谊零数字红线**：1F 檐廊来访邻里在居所内的对话、浮签与反馈一律隐藏情谊点数、单次增减、升阶门槛与倍率。

---

## 五、像素图标注册与表面适配规范

遵循 [素材规范](../ASSET_ORGANIZATION.md) 与 [资源图标](resource-icons.md)，居所内所有图标均从统一注册索引取用（7 档逻辑尺寸 `12 / 14 / 16 / 18 / 20 / 22 / 24 px`，`TEXTURE_FILTER_NEAREST`），并严格匹配底层明暗表面：

| 控件位置 | 图标 ID | 尺寸 | 所在底面 | 表面参数（`IconSurface`） | 调用方式 |
| --- | --- | --- | --- | --- | --- |
| 卷宗标签 `档案` / `装备`（选中） | `member` / `forge` | `14 px` | 浅米和纸 `#f3ebd7` | `&"light"` | `UIIcons.texture_at(id, 14, &"light")` |
| 卷宗标签 `档案` / `装备`（未选） | `member` / `forge` | `14 px` | 深胡桃木 `#4b3524` | `&"dark_color"` | `UIIcons.texture_at(id, 14, &"dark_color")` |
| 装备页标题图标 | `armor` | `18 px` | 浅米和纸 `#f3ebd7` | `&"light"` | `UI.icon_rect("armor", 18)` |
| 属性格四维图标（生命/攻击/护甲/间隔） | `hp` / `atk` / `def` / `interval` | `16 px`（装备页） / `18 px`（档案页场景） | 浅米槽 `#ece2cd` | `&"light"` | `UI.icon_rect(id, 16)` / 场景注册资源 |
| 底部操作漆台费用行（金币、专属材料） | `[[icon:gold]]`、`[[icon:<material>]]` | 随字号自动择优 | 深胡桃木 `#3b291c` | `&"dark_color"` | `ResourceText.set_icon_surface(&"dark_color")` |

### 武器锻造立绘（`WeaponForgeArt`）

`scripts/views/forge/weapon_forge_art.gd` 使用 `assets/forge/interior/weapons_atlas.png`（8 系 × 4 阶，`96 × 56` 单帧，2× 近邻缩放）覆盖全部 50 名人类同伴：

| 武器系 | 覆盖职业与角色示例 | 阶梯前缀（`forge_ui.json`） |
| --- | --- | --- |
| `bulwark` | `Bulwark`（重卫）、`Guardian`（禁卫）、`Cavalry`（重骑） | `Lv 0` 素锻 / `Lv 1..3` 精钢 / `Lv 4..7` 秘淬 / `Lv 8..10` 名匠 |
| `paladin` | `Paladin`（誓卫）、`Crusader`（十字军）、`Inquisitor`（异端审判） | 同上 |
| `commander` | `Commander`（统帅）、`Banneret`（执旗官） | 同上 |
| `musketeer` | `Cannoneer`（火炮重手）、`Bapper`（投弹工匠）、`Pyromaniac`（纵火先锋） | 同上 |
| `archer` | 其余全部 `Ranger/*`（弓侍、狙击手、风行者、重弩士、训鹰猎侠、荒原陷捕、标枪使） | 同上 |
| `assassin` | `Assassin`（暗忍）、`Shinobi`、`Rogue`、`ShadowBlade`、`Nightstalker`、`PhantomThief`、`Poisoner` | 同上 |
| `sorcerer` | 全部 `Warlock/*` 与其余 `Alchemist/*`（术师、执政官、鸟嘴医者、狂人药剂、萃毒师等） | 同上 |
| `samurai` | 全部 `Samurai/*`、全部 `Monk/*` 与 `Duelist`（决斗家） | 同上 |

切换不同角色时立即清空 `_forge_flash` 锻造闪光；仅在同一角色单步强化（`gear_level == prev_lvl + 1`）时触发闪光与粒子反馈。

---

## 六、悬停提示白名单与状态边界规范

遵循 [悬停提示规范](design-principles.md#tooltip-悬停提示)（默认禁用悬停提示，受 `tools/check_tooltip_policy.py` 门禁守护）：

- **允许项**：
  1. 底部费用行资材不足提示：由 `ResourceText.set_costs()` 经 `ResourceTooltip.set_shortages()` 生成；短缺项在正文标红，悬停显示缺口，底部 `Reason` 行同步隐藏不重复说明；
  2. 1F 檐廊来访邻里手绘姓名、状态与行动浮签：由 `VenueNeighbors` 复用 `HoverPlacement` 自动防裁切定位。
- **禁止项**：角色卡片、属性格、天赋项、楼层按钮、武器展台与主操作按钮均不设原生 `tooltip_text`。
- **边界态收敛**：
  - **已解锁空楼层**（如本阵达 `Lv 15` 但同伴不足 7 人）：2F 榻榻米正中绘制无边框和纸提示卡（“雅阁 暂无成员” / “去招贤馆招募，成员入团后会自动入住。”）；按 `A/D` 轻响 `locked_thud`；
  - **营火上限受阻**：隐藏费用行，启用 `CampCapBar` 显示当前营火等级上限与“前往扩建 →”直达本阵；
  - **装备已满级**：隐藏费用行并同时抑制重复的 `forge_reason` 行（主按钮“装备已满级”已完整表达状态），抽屉底边距紧贴按钮底部；
  - **未招募观礼预览**：禁用装备标签页、隐藏费用行与战技条，保持单行副标题与清晰对比度。

---

## 七、交互、动效、昼夜活态与拟音规范

### 7.1 键鼠快捷微流

| 输入 | 行为与反馈 |
| --- | --- |
| 左键点击角色 | 打开卷宗并聚焦该角色；再点同一角色关闭卷宗返回全景；同时唤醒打盹角色并播放一次性非循环动作 |
| 左键点击地板空白 / 右键 / `Esc` | 优先收起 1F 邻里菜单，再关闭卷宗抽屉返回全景，最外层关闭窗口回营地 |
| 点击箱楼梯 / 滚轮 / `W` `S` `↑` `↓` | 切换楼层（滚轮 `185 ms` 防抖），手动切层自动收起旧楼层抽屉；达顶/底层轻响 `locked_thud` |
| `A` `D` `←` `→` | 沿当前楼层顺序巡检站立角色并展开卷宗；空层或单人重按轻响 `locked_thud` |
| `Q` `E` / `Tab` | 卷宗展开时在“档案”与“装备”标签间瞬切并播纸张轻拂音效 |
| `Space` / `Enter` | 触发当前标签主操作（修习或强化）；受阻时轻响 `locked_thud` 并柔光提示缺口/上限条 |
| 长按修习 / 强化按钮 | 按 `Contract.MOTION.hold_*` 节律（初始等待 `0.30 s`，起始步进 `0.15 s`，按 `0.84×` 加速至 `0.085 s`）连点并绘制底缘金色进度线；窗口隐藏、切签或受阻立即中止 |
| 点击室内器物 | 提灯摇曳（`lantern_sway`）、1F 火钵拨炭（`hearth_crackle`）、刀架轻振（`blade_ring`）、2F 博山炉香篆（`incense_chime`） |

### 7.2 昼夜与天气原地生活态

- 纯视图层驱动，零存档字段、零自动环境音效（绝不打扰桌面挂机）。
- 状态枚举（`ResidenceContract.VALID_LIFE_STATES`）：`idle`（常规待机）、`drill`（白昼偶发原地演武）、`tea`（黄昏品茶微韵）、`doze`（夜间打盹，播放速率降至 `0.48×` 并飘出像素 `zzz`）、`gaze`（雨雪天望窗，1F 靠火钵者生暖烬 `ember`，余者飘 `rain`/`snow`）。
- 6 种无框 2×2 像素微表情（`spark / tea / zzz / ember / rain / snow`），同屏上限 `life_max_emotes = 2`，点选成员或展开抽屉时经 `wake_visual()` 立即苏醒。
- 开启“减少动态效果”或管理窗口隐藏时，立即冻结角色光影、武器闪光、长按连点、活态节拍并重置全部微表情。

### 7.3 16 组程序化拟音矩阵（`AudioService.DOMAIN_RESIDENCE`）

全部 16 组音效定义于 `ResidenceContract.AUDIO_SPECS`，经 `ResidencePage.sound_requested` → `PageRegistry` → `AppEventBus` → `AudioService(DOMAIN_RESIDENCE)` → `UiAudio.play_residence(kind)` 统一路由（当前为程序化拟音）：

| 类别 | 音效键 | 基准音量 | 冷却 | 音高策略 |
| --- | --- | --- | --- | --- |
| 悬停与巡检 | `hall_hover` / `focus_tick` | `-26.0` / `-22.0 dB` | `75` / `28 ms` | `hover_glide` |
| 纸木交互 | `paper` / `wood` / `drawer_open` / `drawer_close` | `-17.5` / `-16.5` / `-16.5` / `-17.5 dB` | `32` / `24` / `80` / `80 ms` | `subtle_jitter` |
| 楼层步梯 | `stair_up` / `stair_down` | `-16.0` / `-16.0 dB` | `90 ms` | `fixed` |
| 养成庆贺 | `level_up` / `forge_anvil` / `recruit_seal` | `-13.5` / `-13.0` / `-12.5 dB` | `55` / `55` / `120 ms` | `growth_climb` / `fixed` |
| 受阻反馈 | `locked_thud` | `-17.5 dB` | `110 ms` | `subtle_jitter` |
| 器物互动 | `lantern_sway` / `hearth_crackle` / `blade_ring` / `incense_chime` | `-18.0` / `-16.5` / `-17.5` / `-19.0 dB` | `85–100 ms` | `subtle_jitter` / `fixed` |

---

## 八、统一模块接口表

| 模块 | 路径 | 公开接口与信号 |
| --- | --- | --- |
| `ResidenceContract` | `scripts/contracts/residence_contract.gd` | 常量：`SLOTS_PER_FLOOR`、`UNIFORM_HERO_ZOOM`、`DRAWER_WIDTH_PX`、`BACK_ROW_NY`、`FRONT_ROW_NY`、`SINGLE_ROW_NY`、`NAMEPLATE_MIN_FONT_PX`、`VALID_SOUNDS`（16 项）、`AUDIO_SPECS`、`MOTION`、`VALID_LIFE_STATES`、`VALID_EMOTES`；方法：`is_valid_sound`、`is_valid_life_state`、`is_valid_emote`、`sound_volume_db`、`sound_cooldown_ms`、`make_hall_entry`、`validate_hall_entry`、`validate_stage_state` |
| `ResidencePage` | `scripts/views/residence/residence_page.gd` | 信号：`action_requested(action, id)`、`visual_shortcut_requested(id)`、`sound_requested(kind)`（接入 `PageRegistry` `DOMAIN_RESIDENCE`）、`floor_audio_requested(kind)`（兼容转发）、`npc_interact_requested`、`npc_codex_requested`、`npc_veranda_requested`；方法：`snapshot_domains()`（`["common", "roster", "bag", "neighbors"]`）、`present_snapshot(snap, ctx)`、`apply_environment_context(env)`、`bind_presentation(...)`、`present_hall(...)`、`present_npcs(...)`、`set_environment(...)`、`set_npc_motion_enabled(enabled)`、`apply_npc_feedback(res)`、`handle_escape()`、`handle_shortcut(event, viewport)`、`finish_session_reset(snap)` |
| `ResidenceHallStage` | `scripts/views/residence/residence_hall_stage.gd` | 信号：`character_clicked(visual_id)`、`empty_clicked()`、`floor_changed(index, total)`、`prop_interacted(kind)`、`feedback_audio_requested(kind)`；方法：`present_roster(...)`、`go_to_floor(idx, animate, manual)`、`focus_visual(vid, animate)`、`set_drawer_transition(t, width, open)`、`set_drawer_inset(open, width, animate)`、`set_environment(...)`、`set_motion_enabled(enabled)`、`play_reaction(vid)`、`play_level_up_effect(...)`、`play_forge_effect(...)`、`play_recruit_effect(...)`、`choose_reaction_action(vid)`、`ordered_floor_visuals()`、`actor_nameplate_rects()`、`wall_plaque_rect()`、`get_stage_state()`、`trigger_life_beat(vid)`、`wake_visual(vid, bounce)`、`get_actor_life_state(vid)`、`active_life_emote_count()` |
| `RosterPage` | `scripts/views/residence/roster_page.gd` | 信号：`drawer_closed()`、`drawer_progress_changed(avail_w)`、`camp_expand_requested()`、`tab_audio_requested(kind)`；方法：`bind_hall_stage(stage, top_bar)`、`set_drawer_open(open, animate)`、`is_drawer_open()`、`set_growth_tab_silent(index)`、`present_growth(data, gold, camp_max)`、`set_motion_enabled(enabled)`、`pulse_action_button(tab)`、`nudge_blocked_action(tab)`、`adapt_layout()` |
| `RosterPagePresenter` | `scripts/views/residence/roster_page_presenter.gd` | 静态无状态投影：`refresh_roster(view)`、`keep_selection_visible(view)`、`refresh_details(view)`、`refresh_equipment(view)`、`bind_availability(btn, reason, offer)`、`team_label_of(pres, id)` |
| `ResidenceInteriorArt` | `scripts/views/residence/residence_interior_art.gd` | 静态合成：`get_room_texture(floor_idx, tier, day_bucket, season, has_up_stairs, moon_phase)`、`clear_cache()`（已注册 `CacheRegistry`） |
| `WeaponForgeArt` | `scripts/views/forge/weapon_forge_art.gd` | `present(visual_id, job_name, level, cap, mat_name)`、`set_motion_enabled(enabled)`、`_classify(visual_id, job_name)` |

---

## 九、交付验收清单

改动居所布局、文案、图标、动效或接口后，须在隔离存档下依次完成：

1. **术语、图标与悬停门禁**：
   ```sh
   python3 tools/check_glossary.py --docs
   python3 tools/check_asset_layout.py
   python3 tools/check_tooltip_policy.py
   python3 tools/check_engineering_standards.py
   ```
2. **自动化回归**：
   - `tests/ui/shared/test_ui_polish.gd`（卷宗布局、短缺悬停、满级去重、50 角色武器分类、契约同步、`Lv N` 庆贺、1F 邻里避让、统一音频域路由）；
   - `tests/ui/shared/test_ui_refinement.gd`（多楼层箱梯与空 2F、键鼠微流、16 组拟音契约、昼夜与雨雪活态、减少动态与后台静默）；
   - `tests/ui/expedition/test_roster_drag.gd`（真比例标尺、6 席热区与铭牌零重叠、与远征编队解耦）。
3. **1120 × 700 实机视觉核查**：覆盖 1F 全景 / 6 人满席、档案签（含洗髓符按钮与战技条）、装备签（常规 / 资材短缺 / 满级）、本阵等级上限分流、空 2F 昼夜提示卡、2F 满员夜间活态与强化庆贺横幅。
