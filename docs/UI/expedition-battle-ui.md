<!-- doc-meta: kind=spec status=active -->
# 远征舆图与战斗界面设计与排版规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [远征整备](expedition-preparation.md) · [字体规范](typography.md) · [术语词典](../GLOSSARY.md)

本规范定义《远征旅团》远征舆图操作区、双队整备、战前布阵、实时战斗、战局暂歇与凯旋/败北战报的统一视觉语言、和风拟物材质体系、原生 1× 器物谱系、排版度量底线、图标与词典纪律、交互隐藏策略及对外模块接口契约。全界面遵循无顶栏 `1120 × 700` 固定逻辑画布、和纸木构层次与零显性外框原则。

---

## 一、设计原则、材质体系与空间分层

### 1. 四条核心设计准绳

1. **画卷为主角，器物退居边缘**：十章浮世绘舆图与实时战场占据绝对主视野，UI 不得使用大面积平白矩形「工作面板」遮挡实景。
2. **同宗器物语言，拒绝样式割裂**：舆图、布阵、战斗与战报共用一套和风木构/手抄和纸/黑胡桃漆/鎏金古铜/朱泥方印材质体系（由 `expedition_hud_specs.gd` 统一提供绘制原语），杜绝同一画面出现割裂风格。
3. **文字极简克制，状态以器表达**：能用器物材质、光影、微动效和程序化拟音传递的状态（如药油窑釉色、在阵暖光圆印、聚焦古金亮眉、拔刃寒银锋芒、朱印落章），不堆砌解释性文字与机械按钮。
4. **单焦点秩序**：弹窗与浮笺严格只突出唯一主焦点（如药油浮笺仅高亮当前涂抹中条目；将棋命札仅点亮当前跟镜队员；战报底栏仅右侧置唯一主方印）。

### 2. 统一材质与色阶体系

| 材质载体 | 适用场景 | 基准色与纹理 | 层次表达（零外描边） |
| --- | --- | --- | --- |
| **深胡桃木漆** | 舆图左上章牌、布阵点将漆案、夜景兵符名札、战报战利品托盘、卷轴木杆 | `#302218` / `#2e2218` + `walnut_grain.png` | 切角 + 顶左暖金/琥珀受光（`#c99c58`）+ 底部 `3.5px` 深木厚边 + 四角古铜铆钉（`#d2a85f`） |
| **陈年桧木** | 战时左下将棋命札、昼景右下兵符名札、战报地台木板 | `#dfcaa3` + `bamboo_grain.png` | 切角 + 左上浅象牙受光 + 右下深木立面厚度（`#7a5b38`）+ 漆色顶眉 |
| **手抄和纸卷面** | 舆图右上军情卷轴、十章印谱、双轴捷报绘卷、双队编队与药油浮笺 | 昼 `#f3ead4` / 夜 `#231e21` + `washi_paper.png` | 卷轴投影 + 卷入木轴弧面阴影 + 细金丝/朱绫内衬（`#c69c52` / `#8b3629`），绝不加粗红边框 |
| **炭红敌漆** | 战斗中检视敌方单位或首领时的右下兵符名札 | `#2b2022` + `walnut_grain.png` | 敌方暗绯顶眉（`#9e3228`）/ 首领鎏金顶眉（`#d6a03b`）+ 暖象牙文字与 `&"dark"` 属性图标 |
| **羽化柔雾** | 战斗顶部题眉托底、战报暖灯地台背光 | 昼暖米雾 / 夜靛墨雾（`GradientTexture2D` 径向羽化） | 边缘完全融入地形，不现任何矩形盒边；暖灯晕光严格收束于木龛区域内 |

### 3. `1120 × 700` 四层空间与五态流转

| 空间区域 | 承载职责 | 视觉材质与边界 |
| --- | --- | --- |
| **顶部中央（无边框柔雾题眉）** | 大号队旗 + 关卡名合体居中、波次/休整倒计时、战势拉锯或首领血条 | 零矩形盒，边缘完全羽化的昼夜自适应径向柔雾托底；`24px` 风动甲/乙军旗紧贴关卡名左侧合体居中；布阵期下缀古金渐隐细丝，开战后现 5px 鎏金竹节战势丝线 |
| **左上 / 右上角（边缘微器物）** | 舆图章牌与军情卷轴 / 战斗返图、双队切换与军令抽屉 | 舆图左上置「垂穗漆木章牌」、右上置「竹轴火漆军情卷轴」（可收拢为右上小竹卷）；实战静默态仅留 2 枚低透明边缘器物（左上「卷角舆图」+ 右上「漆木军配团扇」），无操作 1.5 秒柔淡至 `0.46` |
| **底部中央 / 左下（深木压阵区）** | 当前队点将漆案 / 实时我方将棋命札 | 布阵期为深胡桃木点将漆案，严格只列当前队伍成员（在阵亮暖光与朱金圆印、暂撤现古铜虚线微槽且保留队籍）；战时为陈年切角桧木将棋命札，静默 1.5 秒柔淡至 `0.55`，受击瞬醒 |
| **右下角（主行动与详情区）** | 舆图案台器物 / 布阵短刀 / 漆木兵符名札 | 舆图散落四件案台器物；布阵置深胡桃木架漆鞘短刀（名札展开时自动上避不遮挡）；战斗定格右下切角「漆木兵符名札」（昼桧木 / 夜深胡桃 / 敌方炭红漆），与左下将棋同宗 |

#### 五态无缝过渡

1. **远征舆图**：十章浮世绘长卷通铺全屏；左上为带胡桃木挂杆、鎏金铜头、双朱绳结与朱红丝穗的**垂穗漆木章牌**（点击沿木轴垂展带双木轴的十章印谱，弹窗位于 `y = 82` 与垂穗保持呼吸间距）；右上为带竹木顶轴、鎏金轴头与火漆小印的**竹轴火漆军情卷轴**（点击空白处伴 `scroll_unfurl` 收拢为右上小竹卷 `WarLetterRolled`，再点即展卷）；右下四件独立案台器物统一落地基线 `y = 52`，未通关锁定关卡方印恒刻「锁」。双队编队弹窗（`expedition_dual_roster.gd`）升级为**双胡桃木卷轴点将绘卷**（复用 `draw_wood_roller_v` 与朱红丝穗、深木「甲 ⇄ 乙」木牌、陈年桧木点将牌与微凹空槽）；药油浮笺（`expedition_oil_popover.gd`）升级为**竹轴火漆药帖**（顶/底竹木卷轴、队色丝绳结与火漆小印，生效中药油以深胡桃漆药瓶木龛 + 青苔绿竖边突出唯一焦点，未持有条目自然退隐）。
2. **战前布阵**：顶部为无边框柔雾题眉，`24px` 大号风动甲/乙军旗与关卡名紧贴合体居中（隐藏波次数字）并轻缀古金渐隐细丝；底部深胡桃木点将漆案**严格只显示当前队伍角色**（绝不混入乙队或未编队角色），在阵队员亮起暖光与朱金圆印（点击伴 `plaque_tap` 高亮定位并唤出兵符名札、拖离棋盘即暂撤回案台但保留队籍），暂撤队员可随时拖回或双击上阵；左下地形布阵提示改用深胡桃漆轻笺；右下放置漆鞘短刀木架，悬停微拔半寸泛寒银钢光，点击拔刃掠弧光开战。
3. **实时战斗**：顶部柔雾下浮现 5px 鎏金竹节战势丝线（首领现身时自动切换为 8px 鎏金首领血条）；顶部双角仅留「卷角舆图」与「军配团扇」，悬停或轻点团扇向左滑出归位钮（仅镜头偏移时显示）、铜漏、拍子木与鸣金小锣；双队并行时悬停左上舆图展开甲/乙迷你军旗；左下将棋命札仅对当前聚焦队员点亮古金顶眉与暖金提灯底光，其余队员保持沉稳暗朱漆眉；右下 `UnitInspectCard` 为与左下将棋同宗的**切角漆木兵符名札**（内凹木雕肖像龛 + 四段微雕竹节刻度血槽，自动随昼夜与敌我切换材质）。
4. **战局暂歇**：仅铺 10% 极淡暖墨压色层且不拦截指针（仍可缩放、拖镜与悬停单位）；右上军配抽屉自动保持展开，显示「将棋调阵木驹（调阵）」与「拍子木（继续）」，不设底部大条暂停框。
5. **凯旋 / 败北战报**：**双实木卷轴横展「捷报绘卷」**——左右装配胡桃实木卷轴、鎏金铜轴头与右轴朱红丝穗，开场伴 `scroll_unfurl` 自中央横展手抄古纸与双金丝绫边，朱印落章配飞墨微粒与墨晕扩散环；中央小队功勋台升级为微缩暖灯木造地台（MVP 头顶朱金梅星徽，输出/承伤配 `11px` 铭文与朱金/墨青比例细条）；战利品承于深胡桃漆木浅托盘并伴 `loot_clink` 落盘声；底栏左侧收纳静默小器物（新图鉴小册 / 卷角舆图 / 调阵木驹），右侧置朱泥印盒与唯一木柄主方印（「进 / 再 / 整」）。

---

## 二、原生 1× 器物谱系、共享绘制原语与程序化拟音

### 1. 全量 1× 器物谱系（14 种）

所有非矩形拟物器物统一由 `scripts/views/expedition/art/expedition_artifacts.gd` 按 **1× 原生像素密度** 程序化绘制，严格采用 `TEXTURE_FILTER_NEAREST` 近邻采样与柔和漆褐/深靛描边（禁用死黑粗框），纹理按 `kind|variant` 缓存并注册至 `CacheRegistry`。

| 器物 ID | 原生尺寸 | 所属界面 | 材质、变体与微物理 | 程序化拟音 |
| --- | :---: | --- | --- | --- |
| `team_banner_stand` | `52 × 62` | 远征舆图 | 核桃木圆座 + 丝绸风动旗；朱红旗面白「甲」、靛蓝旗面白「乙」（对齐 `assets/icons/expedition/team_a` / `team_b`），作战现余烬星火与微风摇曳 | `banner_flutter` |
| `tiger_tally` | `52 × 62` | 远征舆图 | 雕刻青铜虎符立于案台，悬停微晃泛暗金光 | `wood` |
| `ceramic_oil_flask` | `52 × 62` | 远征舆图 | 素陶空瓶 / 涂油后现四色药油专属窑釉与余场结珠，悬停木塞微弹 `2px` | `flask_cork` |
| `war_hanko_seal` | `68 × 62` | 舆图 / 战报 | 胡桃木柄朱泥方印与印泥碟；随十章环境色变调，居中阳刻单字（`征 / 战 / 锁 / 进 / 再 / 整`），按下沉印 | `hanko_stamp` |
| `wakizashi_stand` | `96 × 64` | 战前布阵 | 深胡桃木双柱刀架 + 黑漆鞘 + 朱穗下绪；悬停刀柄右拔露出寒银锻钢锋与星芒，点击掠出冷银/暖金拔刃刀弧 | `blade_hover` / `blade_unsheathe` |
| `map_scroll_corner` | `46 × 42` | 战斗左上 | 朱带束卷和纸舆图与鎏金木轴 | `paper` |
| `mini_team_flag` | `38 × 42` | 战斗左上抽屉 | 精简风动双队旗，旗面高对比「甲」「乙」，区分当前 / 作战 / 闲置 | `banner_flutter` |
| `gunbai_fan` | `44 × 42` | 战斗右上 | 漆木鎏金军配团扇；2× 倍速泛暖金光泽，悬停轻扇并展开军令抽屉 | `paper` |
| `wooden_reset_peg` | `40 × 42` | 抽屉 / 漆案 | 杉木回旋木钮；布阵缩至 `0.60×` 嵌于深木漆案左端，战斗仅在镜头偏移时于抽屉显露 | `wood` |
| `bronze_hourglass` | `42 × 42` | 战斗右上抽屉 | 青铜细腰沙漏；1× ⇄ 2× 切换触发 180° 翻转与流沙声 | `hourglass_flip` |
| `hyoshigi_clappers` | `44 × 42` | 战斗右上抽屉 | 桧木朱绳拍子木；暂歇态高亮并常驻「继续」签 | `clapper_pause` |
| `bronze_gong` | `44 × 42` | 战斗右上抽屉 | 鸣金青铜小锣；一敲摇晃亮朱晕并钉住抽屉显「确认」，2.5 秒内再敲收兵 | `gong_warn` / `gong_retreat` |
| `shogi_redeploy` | `42 × 42` | 暂歇 / 战报 | 五角桧木将棋调阵木驹 | `wood` |
| `codex_scroll_seal` | `42 × 42` | 凯旋战报 | 靛蓝线装图鉴小册配朱红新收录角珠 | `paper` |

### 2. 共享拟物绘制原语（`expedition_hud_specs.gd`）

为防止材质与细部漂移，所有自定义面板/卷轴装饰必须调用 `ExpeditionHudSpecs` 中的 5 个共享绘制原语，严禁在各视图脚本中重复硬编码多边形与铆钉色值：

- `draw_chamfer_wood_panel(canvas, rect, fill_col, dark_wood, chamfer, rivets, bevel_col)`：切角木牌主体、胡桃/竹木纹、方向受光高光、立体底厚与四角古铜铆钉（用于左上章牌、右下兵符名札、战报深漆战利品盘）。
- `draw_wood_roller_v(canvas, x, y, h, width, shadow_side)`：竖向胡桃实木卷轴与鎏金铜轴头（用于双轴捷报绘卷与十章印谱）。
- `draw_wood_roller_h(canvas, x, y, w, height, cap_w, bamboo)`：横向胡桃/竹木卷轴杆与鎏金铜头（用于左上垂穗章牌与右上军情卷轴）。
- `draw_silk_tassel(canvas, anchor, cord_h, fringe_h)`：朱绳、金珠与红丝流苏挂饰。
- `draw_wax_seal(canvas, center, radius)`：朱红火漆小印（用于展开与收拢态军情卷轴）。

### 3. 全量程序化拟音清单（13 套）

均定义于 `scripts/views/shared/audio/procedural_foley.gd` 并在 `scripts/views/shared/audio/ui_audio.gd`（`KNOWN_KINDS` + `COOLDOWN_MS`）完成注册与防刷节流：
`taiko_war_drum`、`hanko_stamp`、`flask_cork`、`clapper_pause`、`gong_warn`、`gong_retreat`、`hourglass_flip`、`banner_flutter`、`blade_hover`、`blade_unsheathe`、`scroll_unfurl`（卷轴展收）、`loot_clink`（战利品落盘）、`plaque_tap`（木牌/点将轻叩）。

---

## 三、图标注册与单源纪律

1. **严守标准 7 档尺寸**：凡加载通用图标、物品图标或资源图标处（如药油瓶 `oil_*`、单位卡属性图标 `weapon / combat/range / speed`、战报奖励图标），一律使用 `12 / 14 / 16 / 18 / 20 / 22 / 24` 像素 7 档注册尺寸并通过 `UIIcons.texture_at()`、`UIIcons.item_at()`、`UIIcons.text_texture()`、`UIIcons.team_banner()` 或 `UI.button_icon()` 获取；禁止使用未注册的中间像素（如 `26px`）或直接 `load("res://assets/icons/...")`。
2. **特殊尺寸须来自专用注册接口**：十章地域像素纹章（`28 / 30`）统一经 `UIIcons.region_crest()`，舆图激战地标大旗（`32`）统一经 `UIIcons.team_banner()`。
3. **明暗载体同步切换**：深色章节 `WarLetter` 的 `reward_label` 与深木漆面的图标必须通过 `UIIcons.set_surface(ctrl, &"dark")` 或显式传 `surface = &"dark"` 同步切换暗底高亮图标。
4. **豁免正文同行缩图**：当 `HBoxContainer` 内需要展示**大于字号**的主标识图标（如顶栏 `24px` 队旗配 `15px` 关卡名）时，必须在容器上声明 `set_meta("ui_text_icon_row", false)`，避免 `UI.Typography.bind_icon_row()` 将其自动压回字号尺寸。

---

## 四、排版、字体度量与光学居中规范

### 1. 字体角色与字号底线

严格遵循 [字体规范](typography.md) 与 [设计理念与视觉规范](design-principles.md#三文字排版与可读性底线)：**所有中文玩家可见文字严守 `>= 11px`，纯数字/数值读数严守 `>= 10px`**。

| 元素 | 字体角色 | 字号（逻辑 px） | 对齐与对比度处理 |
| --- | --- | :---: | --- |
| 顶栏关卡名（`stage_label`） | `Heading`（Crimson Pro + 方正FW筑紫A老明朝简D） | `15` | 与 `24px` 队旗组成 `StageTitleCluster` 于 `CenterContainer` 整体水平与垂直居中；柔和纸/墨字晕 |
| 顶栏波次 / 倒计时（`wave_label`） | `Heading` | `12` | 右翼右对齐，等宽数字 `tnum=1` 防倒计时抖动 |
| 顶栏超时警示（`wave_timeout_warning`） | `Body` | `11` | 右翼紧随波次右侧独立呈现，朱砂 / 浅珊瑚色 |
| 新波次宣告（`wave_title`） | `Heading` | `18` | 居中覆盖顶栏状态面，下铺干刷朱金墨痕 |
| 方印单字刻文（`seal_glyph`） | `Heading` | `13` | 由 `ExpeditionArtifactBtn.draw_centered_copy()` 按字形度量光学居中 |
| 器物浮签短名 / 编队拖放提示 / 护符浮签 | `Caption`（IBM Plex Sans + 霞鹜文楷） | `11` | 全部中文短签统一 `>= 11px`；器物浮签经 `HoverPlacement.place()` 定位 |
| 深木漆案队员名与费用读数 | `Caption` | `11` | 暖象牙 `#f7ecd4` 配深木柔影；暂撤队员降柔为 `#bfa98b` |
| 左下将棋命札角色名 / 血量 | `Caption` | 姓名 `11` / 血量数字 `10` / 阵亡 `11` | 自绘调用 `UI.Typography.text_size` + `ascent / descent` 居中 |
| 右下兵符名札角色名 / 等级职业 / 血量与属性 | `Heading` (`13`) / `Caption` (`11`) | `13 / 11` | `LevelBadge` 统一 `Lv N` 排版，字段间距走 `UI.Typography.field_gap()` / `inline_gap()` |
| 捷报绘卷队员姓名 / 输出 / 承伤 | `Heading` (`12`) / `Caption` (`11`) | `12 / 11` | 输出与承伤统一 `11px` 并配纤细朱金/墨青功勋比例条 |
| 双队编队角色卡（`HeroTile`） | `Body` (`12`) / `Caption` (`11`) | 姓名 `12` / 职业与锁位 `11` / 费用数字 `10` | 顶眉收敛至 `1.5px` 低饱和细丝，消除多层红蓝叠条 |

### 2. 光学居中公式（`draw_centered_copy`）

所有自绘印章字、浮签短语、命札与拖放提示均禁止手拍近似偏移，必须按字体真实度量居中：

```gdscript
var sz := Typography.text_size(font, value, font_size)
var asc := font.get_ascent(font_size)
var desc := font.get_descent(font_size)
var baseline := Vector2(roundf(center.x - sz.x * 0.5), roundf(center.y + (asc - desc) * 0.5))
Typography.draw_text(canvas, font, baseline, value, font_size, col)
```

### 3. 文案单源、术语字典与标点规范

- **零脚本硬编码中文**：远征/战斗界面所有玩家可见文本均维护于 `data/copy/battle_ui.json`（含 `expedition_artifacts.*` 器物签与单字印文），脚本一律经 `GameText.battle_ui()` 读取并用 `UI.set_copy()` 赋值。
- **术语按 ID 引用**：涉及页面名、队伍名、营地设施名在 JSON 中写 `[[term:类别/ID]]`，由 `Glossary` 统一解析并经 `python3 tools/check_glossary.py --docs` 校验。
- **禁止中圆点与手写等级**：并列字段使用 `CopyFormat.meta()` / `join_meta()` 或 `UI.Typography.field_gap()`；具体等级统一走 `CopyFormat.level()` / `LevelBadge`（渲染为 `Lv N`），禁止手写 `"·"` 或 `"N级"`。

---

## 五、交互退隐、悬停定位与无障碍约束

### 1. 分轨静默降透与受击即醒

- 实时战斗进入静默观战 `1.50s` 后，通过两条独立补间轨（`&"ally_dim_tween"` 与 `&"corner_dim_tween"`）分别将左下 `ally_strip` + `inspect_dock` 降至 `0.55`、左上/右上双角器物降至 `0.46`。
- 任意队员掉血触发 `AllyToken.damaged` 时，仅停止 `&"ally_dim_tween"` 将左下命札瞬醒至 `1.0`，**不打断**顶角器物的静默退隐。
- 指针在战场中段移动仅唤醒左下命札与兵符名札；仅当指针接近顶部操控带（`y <= 120`）、展开抽屉、按键或点击时才唤醒顶角器物。

### 2. 器物短签定位与 Tooltip 边界

- 所有 `ExpeditionArtifactBtn` 及普通按钮严禁新增原生 `tooltip_text` 或富文本 `[hint]`。
- 无字拟物器物在悬停或持久状态（鸣金待确认 `确认`、暂歇 `继续 / 调阵`）下显示的 2 字墨签，统一经 `HoverPlacement.place()` 计算落点（遵守 `HoverPlacement.MARGIN = 12px`、底部器物默认向上、顶部器物向下翻、边缘自动收进画布）。扩展例外须严守 [Tooltip 悬停提示白名单](design-principles.md#tooltip-悬停提示)。

### 3. 键盘与「减少动态效果」契约

| 阶段 | 快捷键 | 行为与守卫 |
| --- | --- | --- |
| 远征舆图 | `H` / `Esc` | 定位前沿关卡 / 关闭编队弹窗、药油浮笺、十章印谱或锁定预览 |
| 战前布阵 | `Enter` / `Esc` | `Enter` 拔刃开战（若键盘焦点正落在左/右角或点将栏内其他按钮上，则放行给该按钮不误开战）；`Esc` 取消布阵返回舆图 |
| 实时战斗 | `Space` / `X` / `F` / `Esc` | 暂停切换 / `1×⇄2×` 倍速 / 自动居中镜头 / 取消定格兵符名札 |
| 凯旋战报 | `Enter` / `R` / `M` / 任意左键 | 展卷期间点按跳过动画；就绪后 `Enter` 触发右端主方印、`R` 再战、`M` 返回舆图 |

开启「减少动态效果」时：`ExpeditionBattleLayer.set_motion_enabled(false)` 同步关闭 `battle_view`、`tug_of_war_bar`、`settle_sparks`、`settle_seal`、全部 `ArtifactBtn` 以及所有活跃 `AllyToken` 的受击震颤与血影补间；卷轴、抽屉与提示无动画直切，窗口隐藏或失焦立即停更并收拢未钉住的悬停抽屉。

---

## 六、统一模块接口与缓存清理契约

| 脚本 | 职责 | 公共接口 / 信号 / 缓存契约 |
| --- | --- | --- |
| `scripts/models/expedition/expedition_provider.gd` | 远征队列与当前队布阵权威状态 | `_bench_members()`（仅返回当前队成员）、`deploy_bench_hero(hid, cell)`、`recall_deployed_hero(hid)`（暂撤保留队籍）、`quick_deploy_bench_hero(hid)`、`confirm_deployment()`、`reset_deployment()` |
| `scripts/views/expedition/battle/expedition_hud_specs.gd` | 战场配色与共享拟物绘制原语 | `battle_palette(map_data)`、`draw_chamfer_wood_panel(...)`、`draw_wood_roller_v(...)`、`draw_wood_roller_h(...)`、`draw_silk_tassel(...)`、`draw_wax_seal(...)` |
| `scripts/views/expedition/art/expedition_artifacts.gd` | 14 种 1× 原生器物纹理生成器 | `get_texture(kind, variant)`、`has_kind(kind)`、`list_kinds()`、`clear_cache()`（已接入 `CacheRegistry`） |
| `scripts/views/expedition/art/expedition_artifact_btn.gd` | 非矩形拟物交互按钮基类 | `configure(...)`、`set_variant()`、`set_ambient()`、`set_pips()`、`set_armed()`、`set_fighting()`、`set_motion_enabled()`、`trigger_impact()`、`trigger_flip()`、`draw_centered_copy()`；信号 `hover_entered_audio(kind)` |
| `scripts/views/expedition/expedition_page_canvas.gd` | 舆图章牌、印谱、军情卷轴与案台器物装配 | `_skin(host)`、`_build_chapter_plaque(host)`、`_apply_region_ui_theme(host, idx)`、`_refresh_start_button_theme(host)`、`_refresh_enemy_strip(host, entry)` |
| `scripts/views/expedition/formation/expedition_dual_roster.gd` | 双实木轴点将绘卷（甲/乙/备战拖拽编队） | `open(projection, selected_team)`、`present(projection, selected_team)`、`close()`、`set_motion_enabled(bool)`；信号 `assign_requested / swap_teams_requested / team_focus_requested / closed / sound_requested` |
| `scripts/views/expedition/formation/expedition_oil_popover.gd` | 竹轴火漆药帖（四款药油涂抹与锻造坊直达） | `open_above(anchor, forge_snap, selected_team)`、`present(forge_snap, selected_team)`、`close()`、`set_motion_enabled(bool)`；信号 `oil_apply_requested / forge_requested / closed / sound_requested` |
| `scripts/views/expedition/battle/expedition_battle_layer.gd` | 战场根容器与输入/抽屉/退隐协调 | `set_snapshot(dict)`、`clear()`、`set_motion_enabled(bool)`、`is_deploying()`、`toggle_command_drawer()`、`disarm_retreat_if_armed()`、`handle_keyboard_back()`、`present_team_navigation()`、`focus_settlement()` |
| `scripts/views/expedition/battle/expedition_battle_hud.gd` | 无边框柔雾题眉、当前队点将漆案与角落器物 | `_build_hud()`、`_update_hud()`、`present_team_navigation()`、`settlement_cue()`、`clear_cache()`（已接入 `CacheRegistry`） |
| `scripts/views/expedition/battle/expedition_hud_widgets.gd` | `TugOfWarBar`、`AllyToken`、`UnitInspectCard` | `TugOfWarBar.set_momentum / set_boss_health / set_motion_enabled`；`AllyToken.update_unit / set_following / set_motion_enabled`（信号 `damaged / focus_requested`）；`UnitInspectCard.set_palette / update_unit` |
| `scripts/views/expedition/formation/expedition_report_presenter.gd` | 双实木轴捷报绘卷展卷、落章与器物底栏 | `_build_settlement()`、`_show_settlement()`、`_finish_ending()`、`_reset_ending()`、`clear_cache()`（已接入 `CacheRegistry`） |

---

## 七、自动化回归与实机验收清单

```sh
# 1. 隔离存档无头专项回归
Godot --headless --path . --script res://tests/battle_art/test_battle_camera.gd
Godot --headless --path . --script res://tests/gameplay/test_expedition_dual_roster.gd
Godot --headless --path . --script res://tests/ui/shared/test_mixed_copy_layout.gd

# 2. 全仓静态规范与棘轮门禁
python3 tools/check_glossary.py --docs
python3 tools/check_tooltip_policy.py
python3 tools/check_asset_layout.py
python3 tools/check_engineering_standards.py
git diff --check
```

`1120 × 700` 实机目检须覆盖 **15 态**：
1. 舆图昼景（垂穗漆木章牌 + 竹轴火漆卷轴 + 四案台器物）
2. 舆图十章印谱展开（双木轴弹窗位于章牌垂穗下方无遮挡）
3. 舆图暗色夜景展开卷轴（暗纸与 `&"dark"` 奖励图标对比清晰）
4. 舆图夜景收拢态（右上紧凑小竹卷挂饰）
5. 双队编队弹窗（正版甲/乙旗与单核桃木顶眉）
6. 药油浮笺（仅当前涂抹中条目高亮、`24px` 标准注册药瓶）
7. 昼景与暗色章节战前布阵（`24px` 合体队旗 + 仅列当前队深木点将案台 + 漆鞘短刀）
8. 布阵暂撤态（在阵暖光圆印 vs 暂撤古铜虚线槽）
9. 布阵短刀悬停（微拔寒银钢锋 + 「出阵」签）
10. 实时战斗静默态（仅双角器物 + 命札降透）
11. 实时战斗军配展开 + 我方桧木兵符名札
12. 实时战斗敌方炭红漆名札 + 首领鎏金眉与超时警示不重叠
13. 鸣金待确认（无位移 + 2 字「确认」签）
14. 战局暂歇（拍子木 + 将棋调阵木驹）
15. 凯旋与败北双实木轴捷报绘卷（双木轴与朱穗 + 暖灯木造台 + `11px` 比例条 + 深漆战利品盘 + 印泥盒主方印）
