# 远征舆图与战斗界面设计与排版规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [远征整备](expedition-preparation.md) · [字体规范](typography.md) · [术语词典](../GLOSSARY.md)

本规范定义《远征旅团》远征舆图操作区、战前布阵、实时战斗、暂歇态与凯旋战报的统一视觉语言、原生 1× 拟物器物谱系、排版度量标准、交互隐藏策略及对外接口契约。全界面遵循无顶栏 `1120 × 700` 固定逻辑画布与零外描边原则。

---

## 一、空间分层与五态视觉总纲

战斗与远征界面坚持 **「战场画卷为主角、器物退居边缘、文字极简克制」**，在 `1120 × 700` 逻辑画布内划分为四层空间：

| 空间区域 | 承载职责 | 视觉材质与边界 |
| --- | --- | --- |
| **顶部中央（无边框柔雾题眉）** | 队旗、关卡名、波次/休整倒计时、战势拉锯或首领血条 | 零矩形盒，边缘完全羽化的昼夜自适应径向柔雾托底；布阵期下缀古金渐隐细丝，开战后现 5px 鎏金竹节战势丝线 |
| **左上 / 右上角（边缘微器物）** | 返回舆图、双队切换、战局操控抽屉 | 实时静默态仅保留 2 枚低透明边缘器物（左上「卷角舆图」+ 右上「漆木军配团扇」），无操作 1.5 秒柔淡至 `0.46` |
| **底部中央 / 左下（深木压阵区）** | 布阵点将漆案 / 实时我方将棋命札 | 布阵期为深胡桃木漆案与微凹暖光嵌槽；战时为陈年切角桧木将棋命札，静默 1.5 秒柔淡至 `0.55`，受击瞬醒 |
| **右下角（主行动与详情区）** | 舆图案台器物 / 布阵短刀 / 单位信息卡 | 舆图散落四件案台器物；布阵置深胡桃木架漆鞘短刀（单位卡展开时自动上避不遮挡）；战斗定格右下和纸单位信息卡 |

### 五态无缝过渡

1. **远征舆图**：十章浮世绘长卷通铺全屏；右下拆除机械底盒，直接摆置四件独立案台器物（甲/乙风动军旗座、雕刻虎符、釉彩陶瓷药瓶、木柄朱泥方印），统一落地基线 `y = 52`；右上 `WarLetter` 素笺密函支持点击空白处折叠收纳。
2. **战前布阵**：顶部仅展示无边框柔雾题眉（隐藏波次数字，关卡名绝对居中）与两端渐隐古金细丝；底部为深胡桃木点将漆案（左端内嵌归位木旋钮与编队费用读数，候补角色立于微凹暖光槽）；右下放置漆鞘短刀木架，悬停微拔半寸泛寒银钢光，点击拔刃掠弧光开战。
3. **实时战斗**：顶部柔雾下浮现 5px 鎏金竹节战势丝线（首领现身时自动切换为 8px 鎏金首领血条）；顶部双角仅留「卷角舆图」与「军配团扇」，悬停或轻点团扇向左滑出归位钮（仅镜头偏移时显示）、铜漏、拍子木与鸣金小锣；双队并行时悬停左上舆图展开甲/乙迷你军旗。
4. **战局暂歇**：仅铺 10% 极淡暖墨压色层且不拦截指针（仍可缩放、拖镜与悬停单位）；右上军配抽屉自动保持展开，显示「将棋调阵木驹（调阵）」与「拍子木（继续）」，不设底部大条暂停框。
5. **凯旋战报**：手抄和纸战报笺居中展卷，朱印落章配飞墨微粒与墨晕扩散环；底栏左侧收纳静默小器物（新图鉴小册 / 卷角舆图 / 调阵木驹），右侧仅置唯一木柄主方印（「进 / 再 / 整」）。

---

## 二、原生 1× 器物库与程序化拟音规范

所有非矩形拟物器物统一由 `scripts/views/expedition/expedition_artifacts.gd` 按 **1× 原生像素密度** 程序化绘制，严格采用 `TEXTURE_FILTER_NEAREST` 近邻采样与柔和漆褐/深靛描边（禁用死黑粗框），绘制纹理按 `kind|variant` 缓存并注册至 `CacheRegistry`。

### 1. 全量器物谱系（14 种）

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

### 2. 图标注册与单源纪律

- **标准图标**：凡展示通用图标或团队旗帜图标处（如顶栏 `team_flag`、单位信息卡属性图标、战报奖励图标、舆图章签与药油浮笺），一律通过 `UIIcons.texture_at()`、`UIIcons.text_texture()`、`UIIcons.item_at()`、`UIIcons.team_banner()` 或 `UI.button_icon()` 获取，严禁绕过注册表直接拼路径加载散图。
- **程序化器物**：上述 14 件非矩形交互器物归属于远征专题程序化绘制资产，不与 `assets/icons/` 的标准 24×24 通用图标混放；对外交互控件仍通过 `UI.set_copy(btn, ...)` 与 `btn.icon` 保留完整无障碍文本与图标语义契约。

---

## 三、排版、字体度量与光学居中规范

### 1. 字体角色与字号底线

严格遵循 [字体规范](typography.md) 与 [设计理念与视觉规范](design-principles.md#5-中文排版可读性底线与行距纪律)：

| 元素 | 字体角色 | 字号（逻辑 px） | 对齐与对比度处理 |
| --- | --- | :---: | --- |
| 顶栏关卡名（`stage_label`） | `Heading`（Crimson Pro + 方正FW筑紫A老明朝简D） | `14` | `CenterContainer` 绝对水平与垂直居中；2px 柔和纸/墨字晕 + `1px` 柔影 |
| 顶栏波次 / 倒计时（`wave_label`） | `Heading` | `12` | 右翼右对齐，等宽数字 `tnum=1` 防倒计时抖动；同享柔晕确保复杂地形可读 |
| 顶栏超时警示（`wave_timeout_warning`） | `Body` | `11` | 右翼紧随波次右侧独立呈现，朱砂 / 浅珊瑚色 |
| 新波次宣告（`wave_title`） | `Heading` | `18` | 居中覆盖顶栏状态面，下铺干刷朱金墨痕 |
| 方印单字刻文（`seal_glyph`） | `Heading` | `13` | 由 `ExpeditionArtifactBtn.draw_centered_copy()` 按字形度量光学居中 |
| 器物浮签短名（`whisper_text`） | `Caption`（IBM Plex Sans + 霞鹜文楷） | `11` | `HoverPlacement.place()` 定位，光学居中 |
| 深木漆案候补名与费用读数 | `Caption` | `11` | 暖象牙 `#f4e8cf` / `#ecdab6` 配深木柔影，严守中文 `>= 11px` |
| 左下将棋命札角色名 / 血量 | `Caption` | 姓名 `11` / 数字 `10` / 阵亡 `11` | 自绘调用 `UI.Typography.text_size` + `ascent / descent` 居中，零 `9px` 糊字 |
| 右下单位信息卡角色名 / 职业 / 血量 | `Heading` (`13`) / `Caption` (`11`) | `13 / 11` | `LevelBadge` 统一 `Lv N` 排版，字段间距走 `UI.Typography.field_gap()` / `inline_gap()` |

### 2. 光学居中公式（`draw_centered_copy`）

所有自绘印章字、浮签短语与命札读数均禁止手拍近似偏移，必须按字体真实度量居中：

```gdscript
var sz := Typography.text_size(font, value, font_size)
var asc := font.get_ascent(font_size)
var desc := font.get_descent(font_size)
var baseline := Vector2(roundf(center.x - sz.x * 0.5), roundf(center.y + (asc - desc) * 0.5))
Typography.draw_text(canvas, font, baseline, value, font_size, col)
```

### 3. 顶栏绝对中轴对称结构

顶栏 `caption_frame` 禁止用流式 `HBoxContainer` 直接横排（否则左翼队旗与右翼 `1/4 波` 宽度不等会把关卡名挤偏）：

- **左翼**：`team_flag` 锚定 `PRESET_CENTER_LEFT`（尺寸跟随 `STATUS_COPY_SIZE = 14`）。
- **正中**：`StageTitleCenter`（`CenterContainer`，`PRESET_FULL_RECT`）包裹 `stage_label`，保证无论布阵（无波次）还是战斗（有 `1/4 波` / `下波 0.8 秒` + 超时秒数），`stage_label` 中心点与顶栏中心点水平误差均 `<= 1.5px`。
- **右翼**：`WaveRightWing`（`HBoxContainer`，`PRESET_CENTER_RIGHT`、`GROW_DIRECTION_BEGIN`）承载 `wave_label` 与 `wave_timeout_warning`。

### 4. 文案数据单源与术语约定

- 严禁在远征/战斗视图脚本中硬编码玩家可见中文。器物浮签与单字印文统一维护于 `data/copy/battle_ui.json` 的 `expedition_artifacts.*` 键组（`gunbai_open / gunbai_close / blade_deploy / gong_confirm / codex / seal_march / seal_battle / seal_locked / seal_next / seal_retry / seal_redeploy`），脚本经 `GameText.battle_ui()` 读取。
- 涉及页面与实体正式名（如 `expedition_artifacts.codex`）在 JSON 中写 `[[term:PAGE_NAMES/codex]]`，由 `Glossary` 统一解析并接受 `python3 tools/check_glossary.py --docs` 校验。
- 等级统一经 `LevelBadge` / `CopyFormat.level()`，并列信息字段间距统一经 `UI.Typography.field_gap()` 与 `inline_gap()`，禁用中圆点拼接。

---

## 四、交互退隐、悬停定位与无障碍约束

### 1. 分轨静默降透与受击即醒

- 实时战斗进入静默观战 `1.50s` 后，通过两条独立补间轨（`&"ally_dim_tween"` 与 `&"corner_dim_tween"`）分别将左下 `ally_strip` + `inspect_dock` 降至 `0.55`、左上/右上双角器物降至 `0.46`。
- 任意队员掉血触发 `AllyToken.damaged` 时，仅停止 `&"ally_dim_tween"` 将左下命札瞬醒至 `1.0`，**不打断**顶角器物的静默退隐。
- 指针在战场中段移动仅唤醒左下命札与信息卡；仅当指针接近顶部操控带（`y <= 120`）、展开抽屉、按键或点击时才唤醒顶角器物。

### 2. 器物短签定位与 Tooltip 边界

- 所有 `ExpeditionArtifactBtn` 控件严禁设置原生 `tooltip_text` 或富文本 `[hint]`。
- 无字拟物器物在悬停或持久状态（鸣金待确认 `确认`、暂歇 `继续 / 调阵`）下显示的 2 字墨签，统一经 `HoverPlacement.place()` 计算落点（遵守 `HoverPlacement.MARGIN = 12px`、底部器物默认向上、顶部器物向下翻、边缘自动收进画布）。若需扩展至通用文字按钮，须严格遵守 [Tooltip 悬停提示白名单](design-principles.md#tooltip-悬停提示)。

### 3. 键盘与「减少动态效果」契约

| 阶段 | 快捷键 | 行为与守卫 |
| --- | --- | --- |
| 战前布阵 | `Enter` / `Esc` | `Enter` 拔刃开战（若键盘焦点正落在左/右角或点将栏内其他按钮上，则放行给该按钮不误开战）；`Esc` 取消布阵返回舆图 |
| 实时战斗 | `Space` / `X` / `F` / `Esc` | 暂停切换 / `1×⇄2×` 倍速 / 自动居中镜头 / 取消定格单位卡 |
| 凯旋战报 | `Enter` / `R` / `M` / 任意左键 | 展卷期间点按跳过动画；就绪后 `Enter` 触发右端主方印、`R` 再战、`M` 返回舆图 |

开启「减少动态效果」时：`ExpeditionBattleLayer.set_motion_enabled(false)` 同步关闭 `battle_view`、`tug_of_war_bar`、`settle_sparks`、`settle_seal`、全部 `ArtifactBtn` 以及所有活跃 `AllyToken` 的受击震颤与血影补间；抽屉与提示直接无动画切换，窗口隐藏或失焦立即停更并收拢未钉住的悬停抽屉。

---

## 五、统一模块接口清单

| 脚本 | 职责 | 公共接口 / 信号 / 缓存契约 |
| --- | --- | --- |
| `scripts/views/expedition/expedition_artifacts.gd` | 14 种 1× 原生器物纹理生成器 | `get_texture(kind, variant)`、`has_kind(kind)`、`list_kinds()`、`clear_cache()`（已接入 `CacheRegistry`） |
| `scripts/views/expedition/expedition_artifact_btn.gd` | 非矩形拟物交互按钮基类 | `configure(...)`、`set_variant()`、`set_ambient()`、`set_pips()`、`set_armed()`、`set_fighting()`、`set_motion_enabled()`、`trigger_impact()`、`trigger_flip()`、`draw_centered_copy()`；信号 `hover_entered_audio(kind)` |
| `scripts/views/expedition/expedition_battle_layer.gd` | 战场根容器与输入/抽屉/退隐协调 | `set_snapshot(dict)`、`clear()`、`set_motion_enabled(bool)`、`is_deploying()`、`toggle_command_drawer()`、`disarm_retreat_if_armed()`、`handle_keyboard_back()`、`present_team_navigation()`、`focus_settlement()`；节点 `deploy_action_dock` / `gunbai_button` / `command_drawer_row` / `team_drawer_row` |
| `scripts/views/expedition/expedition_battle_hud.gd` | 无边框柔雾顶栏、深木漆案与角落器物拼装 | `_build_hud()`、`_update_hud()`、`present_team_navigation()`、`settlement_cue()`、`clear_cache()`（已接入 `CacheRegistry`） |
| `scripts/views/expedition/expedition_hud_widgets.gd` | `TugOfWarBar`、`AllyToken`、`UnitInspectCard` | `TugOfWarBar.set_momentum / set_boss_health / set_motion_enabled`；`AllyToken.update_unit / set_following / set_motion_enabled` 及信号 `damaged(unit_id)` / `focus_requested(unit_id)` |
| `scripts/views/expedition/expedition_report_presenter.gd` | 凯旋战报展卷、落章与器物底栏 | `_build_settlement()`、`_show_settlement()`、`_finish_ending()`、`_reset_ending()` |

---

## 六、自动化回归与实机验收清单

```sh
# 1. 隔离存档无头专项回归
Godot --headless --path . --script res://tests/battle_art/test_battle_camera.gd
Godot --headless --path . --script res://tests/gameplay/test_expedition_dual_roster.gd

# 2. 全仓静态规范与棘轮门禁
python3 tools/check_glossary.py --docs
python3 tools/check_engineering_standards.py
python3 tools/check_tooltip_policy.py
python3 tools/check_asset_layout.py
git diff --check
```

`1120 × 700` 实机目检须覆盖 9 态：舆图昼景（甲/乙旗与四案台器物）、舆图夜景折笺、布阵静置（柔雾顶栏 + 深胡桃木漆案 + 漆鞘短刀）、布阵短刀悬停（寒银钢锋 + 出阵签）、实战静默（仅双角器物 + 命札降透）、实战军配展开 + 单位卡、鸣金待确认（无位移）、暂歇态（拍子木 + 调阵木驹）、凯旋战报（落章居中 + 主方印）。
