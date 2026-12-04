<!-- doc-meta: kind=spec status=active -->
# 锻造坊设计、排版、规范与接口指南

[界面文档](README.md) · [设计理念与排版规范](design-principles.md) · [资源图标规范](resource-icons.md) · [接口总表](../INTERFACES.md) · [旧旅团养成与共用经济](../gameplay/GROWTH_RULES.md)

锻造坊页面（`scenes/ui/pages/forge_page.tscn`）由桌面营地条的 **「锻造坊」建筑入口** 或快捷键 **`9`** 打开，采用 `1120 × 700` 无顶栏固定画布，与「居所」各司其职、互通跳转：

- **职责分工**：「居所」保留个人基础 `+0 → +10` 装备强化与武器图集展示；「锻造坊」专注四大工坊玩法（**材料熔炉 / 刀铭 / 工坊技艺 / 战备药油**）与 **铁匠源藏** 互动。

---


熔炉可输入批次数，右侧单位为 1、1k、1m。原料、手续费和成品存放空间按完整批次重新报价。余额、原料或空余容量不足以完成整单时不扣款、不扣料。

## 一、设计哲学与器物空间隐喻

锻造坊严格遵守 [设计理念与排版规范](design-principles.md)，全面摒弃「灰条 + 表单抽屉 + 纯文字员工表格」的办公软件模板，将所有操作嵌入可触碰的江户匠造器物：

| 层次 | 空间隐喻 | 核心器物与交互 |
| --- | --- | --- |
| **全景工坊** | `560×350×2×` 室内铁匠铺舞台 | 屋顶天窗昼夜/四季天幕、炉火/油灯/铁砧/铜釜四座可点击实景工位、实时挥锤的像素铁匠 **源藏**、底部六系材料杉木檐廊条 |
| **材料熔炉（`SmeltTable`）** | 踏鞴红砖火炉与铸铁锭模台 | 左 6 竹编料篓 ⇄ 中央踏鞴火炉与黄铜交换环 ⇄ 右 6 铸铁锭模 + 可拉动红漆木风箱 + 底部 6 档黄铜滑尺 + 右下淬火水盆暗石板汇率牌 |
| **刀铭铁砧（`ForgeAnvilTable` + `ForgeRosterWall`）** | 黑漆悬绳刃架 + 钢砧锻台 + **兵阁悬札名牌墙** | 顶沿悬绳刀铭架（最高 50 枚，超 8 枚自动显左右黄铜翻页扣）+ 中央钢砧二段蓄力挥锤 + 左红砖熔毁炭口 + 右淬火水槽（淬火天时/淬火砂）+ 底部 6 卡像素武士木札槽 / 铭刻三阶成长牌 + 可展开 **4 列炭木铜角「兵阁悬札名牌墙」**（内置真实 16-bit 角色立绘） |
| **工坊技艺（`ScrollTable` + `ForgeScrollBlueprint`）** | **双折百炼秘传器谱** + 案头笔砚印台 | 蓝金织锦宣纸卷轴以江户折本「中缝鱼尾」分左右双折：左折 4 枚木版工艺签（朱红丝签指向右折），右折 4 套**随等级动态进化的手绘水墨器图** + 可直接点按落章的 **五重朱印阶梯（`壹 贰 叁 肆 极`）** + 铸铜镇纸耗材 + 右下 **3D 黄杨木雕方印** |
| **战备药油（`CauldronTable`）** | 厚杉木药架 + 沸腾红铜大釜 + 双队布旗 | 四格杉木陈列 4 款 `32×48` 釉陶药瓶 + 中央随选中药油实时变色沸腾的红铜大釜 + 下方红炭炉门添火熬制 + 底部红/蓝军旗拖瓶 42° 倾倒涂油（丝油流光扫过） |

---

## 二、画布几何、材质光影与排版规范

### 1. 画布、采样与抗震屏出血
- **固定画布**：`1120 × 700` 无顶栏全幅展开，根容器开启 `clip_contents = true`。
- **2× 像素管线**：全景与四座近景底图均由 `tools/ui/generators/generate_forge_art.py` 与 `tools/ui/generators/generate_forge_closeups.py` 离线生成 `560 × 350` 像素稿，以 `TEXTURE_FILTER_NEAREST` 2× 整数贴合。
- **抗震屏出血**：`ForgeCloseupBase` 底图固定设置 `BACKDROP_OVERSCAN = 6.0`（四边外扩 `6 px`），确保落锤/盖印/拉风箱微震期间边缘零黑缝。
- **GPU 量化光影**：`forge_interior.gdshader` 与 `forge_closeup.gdshader` 在 `560 × 350` 网格内渲染炉火脉动、热浪抖动、光标金属漫反光、熔毁危红与暖暗角，并严格响应 `motion_enabled = false`。

### 2. 顶沿导航与关键器物坐标预算
- **顶沿三区共轴（水平中轴 `y = 24 px`）**：
  - 左上（`x = 20, y = 8..40`）：返程牌（全景 `‹ 庭院` / 近景 `‹ 工坊`）+ 单行杉木铭牌。
  - 顶中（`y = 6..42`）：4 枚退隐式纯图标工位木牌（`alpha = 0.72`，悬停/当前 `1.0`）。
  - 右上（`y = 8..40`）：极静源藏折扣（`源藏 −N%`）与金币余额。
- **核心台面布局红线**：
  - **熔炉**：左料篓与左下暗木料签左右齐平；右水盆内「基准汇率」暗石板铭牌（`y = 602..626`）避开水面高光线；底部黄铜滑尺大写渲染 `1 / 10 / 100 / 1K / 1M / MAX` 避免时长正则拆分 `"1m"`。
  - **技艺卷轴**：左折 `x = 142..472`（4 枚 `330 × 86` 工艺签）、中缝鱼尾 `x = 492`、右折 `x = 506..968`（`462 × 384` 动态器图 + 五重朱印 + 现阶→次阶对照栏）；铸铜镇纸 `x = 464..720, y = 622..658` 居中嵌显耗材，缺料提示 `y = 662` 位于镇纸下方；右下 3D 黄杨木方印 `x = 892..1044, y = 596..680` 严丝合缝坐入胡桃木印台。
  - **兵阁悬札名牌墙**：`988 × 596`（`pos = 66, 68`）黑漆炭木墙框 + 四角锤纹黄铜包角；4 列 `226 × 98` 悬绳木札（左 `56 × 68` 暗漆立绘龛 + 右三行信息与 `22 px` 雕刻刀铭槽），同屏直览 16 名武士、平滑滚动覆盖 50+ 角色。

### 3. 零外描边与对比度红线
- **严禁外部轮廓框**：面板、搜索框、空铭槽、未来印位与料签一律禁用 `border_width > 0` 与外描边 `draw_rect(..., false)`，改用落地 AO 投影 + 顶边 `1–2 px` 高光/内凹暗影立层次（唯一例外：键盘无障碍 `focus` 环，以及已盖朱印内部雕刻印边与可点击「待落印」引导虚线框）。
- **字号阶梯**：主标题 `15–17 px`、角色名/动作 `13–14 px`、正文/费用 `12 px`、全部中文副注/状态/铭槽标签 **`>= 11 px`**；仅单字微章（`装`）允许下限 `10 px`。
- **文字截断与防溢出**：长角色名、技艺副题与佩戴刀铭统一走 `ForgeCloseupBase.clamp_text_width()` 安全省略；并列字段一律用 `CopyFormat.join_meta()`（U+2004 三分空，禁手写中点 `·` 与双空格）；等级一律用 `Typography.draw_level()` / `CopyFormat.level()`。

---

## 三、全像素图标注册与 1:1 渲染规范

锻造坊全部图标严格遵守 [资源图标规范](resource-icons.md) 与 `assets/icons/_generated/sizes.gd`（`GENERAL_SIZES = [12, 14, 16, 18, 20, 22, 24]`，`ITEM_SIZES = [18, 20, 22, 24, 26, 28, 32, 36, 38, 48, 50, 56, 68, 96]`），**杜绝跨尺寸拉伸模糊与未登记 ID**：

| 展示位置 | 取图入口 | 登记档位 & 绘制尺寸（严格 1:1 / 整数倍） |
| --- | --- | --- |
| 熔炉料篓 / 锭模 / 拖拽材料 | `UIIcons.item_at(mat_id, 38)` | `38 × 38`（炉心悬浮图标 `24 × 24`） |
| 刀铭刃架悬牌 / 拖拽铭牌 | `UIIcons.item_at("ins_" + kind, 48)` | `48 × 48` |
| 铁砧胚件核心 | `UIIcons.item_at("ins_" + kind, 50)` | `50 × 50` |
| 淬火砂囊 | `UIIcons.item_at("temper_sand", 36)` | `36 × 36` |
| 兵阁名牌墙匾额徽章 / 刀铭槽微章 | `UIIcons.item_at("ins_" + kind, 26 / 18)` | `26 × 26` / `18 × 18` |
| 军旗挂签 / 药油底部双队战旗 | `UIIcons.texture_at("expedition/team_banner_0/1", 16 / 32)` | `16 × 16` / `32 × 32` |
| 技艺左折徽章 / 器谱材料与铭纹 | `UIIcons.texture_at(..., 24)` / `UIIcons.item_at(..., 24 / 28)` | `24 × 24` / `28 × 28` |
| 锻刃器谱刀架 / 药油釉陶瓶 | `WeaponForgeArt.WEAPONS_ATLAS` / `InteriorArt.oil_bottle_texture(i)` | `96×56 → 192×112`（2×） / `32×48 → 32×48`（1×）或 `64×96`（2×） |
| 兵阁名牌墙与底部木槽角色立绘 | `ForgeRosterWall.hero_portrait(visual_id, job_id)` | `CharacterLibrary` `idle` 紧裁帧，`0.25×` 步进量化 + `TEXTURE_FILTER_NEAREST` |

- **数据同源**：器谱中的六材、刀铭与药油图元一律读取 `ForgeWorkshop.SMELT_MATERIALS`、`data/forge_workshop.json` 正式 ID 与 `InteriorArt.oil_bottle_texture()`，禁止手写虚构素材键。

---

## 四、文字、词典与 Tooltip 规范

- **文案单源（SSOT）**：所有玩家可见的锻造坊中文标签、标题、状态与提示模板统一维护在 [data/copy/forge_ui.json](../../data/copy/forge_ui.json)（配合 [data/copy/labels/forge_ui.json](../../data/copy/labels/forge_ui.json) 工位元数据），通过 `[[term:...]]` 与 `[[level:%d]]` 引用 [术语词典](../GLOSSARY.md)，运行时由 `GameText.forge_ui()` 解析并经 `UI.set_copy()` 或 `Typography.draw_text()` 输出，确保本地内容编辑器（`tools/content_editor/`）可集中检索与校对。
- **Tooltip 严格白名单**：
  - 仅在 **资材不足的费用项** 上通过 `ResourceTooltip.set_shortages()` 悬停提示确切差额；
  - 仅在 **全景舞台（`ForgeWorkshopStage`）** 保留手绘杉木工位/源藏名札；
  - 四座近景台面与名牌墙的所有普通按钮、木札、印章与筛选签均不挂原生 `tooltip_text`，状态与动作说明直接内嵌于器物铭文或底部状态槽。

---

## 五、统一接口、契约与多层次声景

### 1. 唯一契约真相源（`scripts/contracts/forge_contract.gd`）
- 集中声明 `VALID_STATIONS`（4 工位）、`VALID_ACTIONS`（10 项 `forge_*` 动作）、`VALID_SOUNDS`（20 类工坊与器物 Foley 音效）、`SNAPSHOT_KEYS`、`UNLOCK_KEYS`、`GENZO_KEYS`、`SMELT_RATIO_KEYS`、`DOCTRINE_KEYS`、`EQUIP_TARGET_KEYS`、`TABLE_INTERFACE_METHODS` 及完整不变量校验器 `validate_snapshot(snap)`。

### 2. 近景台面统一接口（`ForgeCloseupBase`）
四座台面（`SmeltTable`、`ForgeAnvilTable`、`ScrollTable`、`CauldronTable`）统一继承 `ForgeCloseupBase`，严禁跨类访问 `_private` 字段，均完整实现 `ForgeContract.TABLE_INTERFACE_METHODS` 10 项公开契约：

| 方法 | 职责 |
| --- | --- |
| `present_state(data: Dictionary)` | 接收 `ForgePage` 投影后的只读台面状态并刷新器物绘制 |
| `get_primary_control() -> Button` | 暴露当前台面主器物动作钮（风箱 / 铁砧 / 木雕朱印 / 火门） |
| `get_cost_row() -> HBoxContainer` | 暴露当前台面耗材行（供 `ResourceTooltip` 与测试检查） |
| `get_output_label() -> ResourceText` | 暴露产出料签（熔炉特写实现，其余默认 `null`） |
| `get_salvage_control() -> Button` | 暴露二段熔毁炭口钮（铁砧特写实现，其余默认 `null`） |
| `set_daylight(dl: Vector3)` | 同步营地昼夜光环境至近景 Shader |
| `set_motion_enabled(enabled: bool)` | 立即启停粒子、震屏、摆倾、阻尼悬停与 Shader 热浪 |
| `has_blocking_overlay() -> bool` | 声明是否存在阻塞快捷键/滚轮的子浮层（如兵阁名牌墙） |
| `handle_escape() -> bool` | 按层级消费 `Esc`（如先关闭兵阁名牌墙再退回铁砧） |
| `reset_transient_state()` | 切工位或关闭近景时彻底清空拖拽、按压与悬停瞬态 |

### 3. 视图渲染辅助模块与键鼠操控
- **`ForgeScrollBlueprint`**（`scripts/views/forge/forge_scroll_blueprint.gd`）：无状态渲染双折器谱、四幅动态器图、五重朱印阶梯（含 `next_seal_rect()` 点击命中）与 3D 黄杨木方印。
- **`ForgeRosterWall`**（`scripts/views/forge/forge_roster_wall.gd`）：管理 `CharacterLibrary` 16-bit 角色立绘缓存（已接入 `CacheRegistry` 统一清缓），渲染炭木兵阁墙框、刀铭匾额、军旗/职业挂签、4 列悬绳木札与底部 6 卡快捷立绘槽。
- **`ForgePage`**（`scripts/views/forge/forge_page.gd`）：统一通过 `_has_blocking_overlay()` 协调 `step_station()`、`handle_shortcut()` 与 `_on_folio_gui_input()` 滚轮事件；`Esc` 严格按「源藏茶托 → 台面子浮层（兵阁名牌墙）→ 熔毁二段确认 → 铭刻图谱退回刃架 → 退回全景工坊」逐层收回。

### 4. 20 类程序化 Foley 与分工位环境声景
- `ForgePage.station_changed` 驱动 `CampAmbientAudio.set_forge_station()`：在全景/熔炉/铁砧突出炉火与铁砧环境层，在「工坊技艺」与「战备药油」台面自动抑制风箱点缀音以保持案头静谧与铜釜沸煮层次。
- 切入各工位播放专属材质签名音（`smelt → hearth_crackle`、`inscriptions → anvil_tink`、`doctrines → paper`、`oils → cork_pop`）；全部 20 类 WAV 样本经 `_smooth_edges()` 做首尾包络消爆音，全部按钮声明 `ui_custom_audio = true` 防双响。

---

## 六、隔离预览与提交流水线门禁

所有涉及锻造坊美术、排版、图标、文案或契约的改动，提交前必须依次通过：

```sh
python3 tools/ui/generators/generate_forge_art.py
git diff --check
python3 tools/check_engineering_standards.py
python3 tools/check_asset_layout.py
python3 tools/check_glossary.py --docs
python3 tools/check_tooltip_policy.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/architecture/test_core_services.gd
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/ui/previews/preview_forge_workshop.gd -- --smoke-test
```

隔离预览不读写玩家存档，10 张 Retina 实机截图输出至 `.local/artifacts/forge-workshop/`（涵盖昼/夜全景、刃架态、铭刻图谱三阶预览、熔炉、双折技艺器谱、战备药油、源藏茶托、远征药油胶囊与 50 人兵阁悬札名牌墙）。
