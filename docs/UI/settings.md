<!-- doc-meta: kind=spec status=active -->
# 设置页面设计规范与接口契约

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [接口清单](../INTERFACES.md)

本文档是「设置」（`settings_page`）的唯一规范正文，统一约束视觉克制原则、五卷信息架构、控件规格、交互契约与持久化接口。快捷键说明集中在设置的「操作指南」分卷。

---

## 一、设计规范与克制准则

### 1. 空间隐喻与固定画布

- **全画幅像素书斋手记**：无顶栏管理窗口固定锁定 **`1120 × 700`** 单一标准画布（禁止新增窄屏/最小窗重排分支，`page.compact` 恒为 `false`）。
- **严格 2× 整数像素网格**：底层案台与精装和纸手记由 `SettingsDeskArt` 以 `560 × 350` 整数像素绘制并 2× 呈现；中缝锁于 `SPINE_X = 182`（左页 `364 px` / 右页 `756 px`），叠加随营地昼夜与雨雪响应的像素光影着色器（`assets/settings/shaders/settings_desk.gdshader`）。
- **左页器物直落和纸**：左页实时图鉴 `SettingsFolioArt`（`112 × 76` 整数像素 2× 绘制）直接落于和纸，**零外框色盒、零重复右页文案**。
- **首屏零滚动**：默认首卷「显示偏好」在 `1120 × 700` 下必须一屏完整呈现，禁止出现纵向或横向滚动条。

### 2. 朱砂焦点预算与色彩 Token

为保持长时间阅读的低视觉疲劳与「渋い（克制精致）」质感，全页严格执行 **朱砂焦点预算**——不在日常控件上滥用红色：

| 语义角色 | Token / 色值 | 使用约束 |
| --- | --- | --- |
| 主纸面 / 压凹托盘 | `#faf4e6`（手记和纸） / `#f4ecda`（历候签、档案签、大福账）、`#f3ead7`（校准台） | 压凹面仅比主和纸深一阶，靠顶部 `1.5px` 柔和内阴影与底沿反光区分，**零外描边** |
| 正文墨 / 辅注墨 | `UI.INK`（`#342b22`） / `NOTE_INK`（`#7d6f5c`） | 标题、激活态分段牌与 16 枚操作键帽统一使用深墨 `UI.INK`；副说明与非激活态使用 `NOTE_INK` |
| 常规分节与栏线 | `QUIET_DOT`（`rgba(143,112,77,0.62)`） / `INK_RULE`（`rgba(89,66,43,0.11)`） | 常规分节标 `4 × 4px` 铜褐微点 + `1px` 淡墨栏线；配置行底线（`0.065` 淡墨）**仅绘制在相邻行之间**，每节末行无尾线 |
| 轻操作链接 | `LINK_INK`（`#735b42`）→ 悬停 `UI.SEAL` | `恢复默认偏好`、`完整历书`、`导出 · 导入 · 目录`、`全部恢复自动` 常态保持温润褐墨，悬停转朱 |
| 日常开关开启态 | **苔松漆木栓**（槽身 `#58745c` + 古铜刻槽 `#e0c47e` + 象牙杉木推栓） | 替代高饱和砖红，用于 `营地`/`管理窗`、`减少动态效果`、`微音效`/`环境声`、`雷声与闪电` |
| 朱砂核心焦点（限量） | `UI.SEAL`（`#9e4232`） / 危险洗底 `rgba(173,71,56,0.042)` | 全页仅限 **当前激活目签左边线**、**`立即保存` 唯一主印章钮**、**`重新启程` 柔和危险区**、**静音态铃铛斜杠** 及 **右下低饱和「旅」朱印落款** |

### 3. 控件规格、双字族与无障碍纪律

- **统一按钮高度**：五卷所有主/次实体按钮统一锁定 `36 px` 高度；禁用多层卡片套盒与显性外描边（仅保留键盘焦点无障碍环）。
- **纵轴贯通与对称网格**：
  - 「显示偏好」5 行配置左侧图标列（含 2× 像素古铜铃与 2× 像素声波图标）与标题左轴完全对齐。
  - 画面区的帧率选项与营地尺寸使用同款刻纹木牌。置顶与声音木栓在默认、悬停和按下时使用一致的文字边距。
  - 「操作指南」采用上 `4 × 2`（键帽 `38 × 28`）+ 下 `4 × 2` 双栏（键帽统一 `54 × 28`，轻量 `1.5px` 倒角 + `0.09` 柔和底影）。
- **像素采样与字体**：沿用 [字体规范](typography.md)（标题/分节由 Crimson Pro 承接数字与拉丁并回退 方正FW筑紫A老明朝简D，正文/说明/动作为 IBM Plex Sans 回退 霞鹜文楷）；全站图标、推栓、游标、案台与器物图鉴严格使用 `TEXTURE_FILTER_NEAREST`。
- **动效与声音克制**：切卷配 `6px` 方向落纸滑入微动；所有交互接入专属程序化「书斋手记」拟物微音效（`UIAudio.play_settings(kind)`，当前为程序化拟音，严格响应 `ui_sfx_enabled` 与无头静默，并标记 `ui_custom_audio` 防重复发声）：
  - `book_open`（开页展册）、`volume_turn`（目签或 `Q / E` 翻卷）、`ema_hover`（未选目签/下拉轻拂）
  - `bolt_on` / `bolt_off`（苔松杉木推栓启/闭升降区分）、`brass_latch`（开发者模式切换 / 经济模拟）
  - `vernier_tick`（古铜游标滑块拖动刻格微嗒，按量化步距节流）、`ink_brush`（顶部轻印章链接）
  - `wood`（常规木牌按钮、帧率木牌与下拉选定）、`seal`（`立即保存` 主印章 / 合法日期盖章）、`chime`（古铜铃复音 / 滑块松手试音 / 恢复默认）、`locked_thud`（无效日期拦截）
- **减少动态静默**：开启「减少动态效果」时自动静默着色器飘尘、左页动效与翻卷动画。

---

## 二、五卷信息架构与交互规范

| 卷号 | 分类（`SECTIONS`） | 左页 2× 器物图鉴 | 右页核心内容 |
| --- | --- | --- | --- |
| 卷一 | `display` · **显示偏好** | `案头视窗`（实时联动缩放比例、双置顶朱针与飘叶的微缩视窗） | 画面（营地尺寸 `100%/85%/70%/50%`、帧率 `60 \| 30 节能` 木牌、双苔松木栓 `营地`/`管理窗`、减少动态效果、桌面陪伴双木栓 `邻里气泡`/`启动为小窗`）；声音（可一键静音的 2× 古铜铃 + 主音量滑块、可一键静音的 2× 古铜音符 + 背景音乐滑块、`战斗声`/`微音效`/`环境声` 木栓）；窗口（恢复窗口布局 / 收为小悬浮窗 / 后台静默隐藏 + `恢复默认偏好`）。 |
| 卷二 | `almanac` · **天象气候** | `观象仪盘`（实时日晷天弧、随风向倾斜的细雨/飘雪/霜线与风旗） | 今日历候（一体压凹和纸历候签：撕页日历、去重后的节气/节庆/天气与风况读数、像素气象图标与实时昼夜节律徽章，右上 `完整历书` 直达第 7 页）+ 一行 `当令天时` 玩法加成 + 直落和纸的 `气候表现` 五项配置（`昼夜节律` 四档下拉：`20 分/日` / `跟随现实` / `常昼` / `常夜`，以及 `雷声与闪电`、`雨雪与积雪`、`落叶与飘瓣`、`岁时节庆装饰` 四开关）；开启「开发者模式」后折叠附加气候配置并展开柔和压凹 `天象校准` 台（日期、季节/天气/风向、8 大节假日与 4 类特殊事件即时试看、`全部恢复自动` 及 5 组 2× 古铜游标光谱轨，底缘避让右下「卷二」朱印）。 |
| 卷三 | `progress` · **旅团档案** | `封缄卷宗`（二重菱纹朱印卷轴，实时反映保存异常/测试暂停/旧档存在） | 当前进度（右上 `导出 · 导入 · 目录` 轻链接工具链 + 左右分栏一体压凹 `ArchiveStrip` 状态签 + 仅留 `立即保存` 与 `保存并退出`）；下方齐平双栏 `旧档回溯`（展示本地时间戳）与克制洗底的 `重新启程`（二次确认并自动留存 `.before-reset` 备份）。 |
| 卷四 | `controls` · **操作指南** | `案头捷径`（象牙鼠标与微缩窗口收起示意） | 对称 `3 × 4` 界面与快捷（`1–9 / 0 / B / M`：远征 / 居所 / 本阵 / 道场 / 设置 / 功绩阁 / 历书 / 图鉴 / 锻造坊 / 商铺 / 行囊 / 一键静音，键帽实时读取 `InputActions` 当前绑定）与下方对称 `5 × 2` 双栏：**页内与镜头**（`Q / E`、`WASD`、`滚轮`、`F`、`Space` 暂停战斗）与 **鼠标与窗口**（`Esc` 返回或收起/支持右键、`中键` 拖移、拖动桌面窗口、切换小悬浮窗、后台静默隐藏），底部附一行轻量「营地微互动」说明。 |
| 卷五 | `developer` · **开发工具**（仅开发者模式显现） | `大福算盘`（和式木算盘，随经济模拟状态拨珠） | 经济模拟（开启态转为古铜金漆高亮）、打开账单目录、清理测试补给，以及落于压凹红栏大福账纸面上的 `账目流水`。 |

**小悬浮窗（「案头微景漆木匣」，`360 × 176`）**：
- **材质与微景**：深杉漆木外框与四角古铜钉点缀；顶部 `50 px` 像素微景窗实时映射昼夜天色、四季粒子（樱瓣 / 萤火 / 红叶 / 飘雪 / 雨丝）、摇曳营火火星与随等级演进的本阵剪影，左上角提供半透明烟漆 `Lv N` 与「季 / 候 / 节气」直达入口，右上角悬停浮现烟漆三钮（后台静默隐藏 / 展开营地 / 退出）。
- **和纸账面与竹筒水漏**：中段压凹手抄和纸承载甲乙双队战况（可点击直达对应队伍，战斗中附与字号等大饼形进度）、可点击待办行、剩余秒数与本轮收益、像素**竹筒水漏**（滴水动态 + 竹节刻度 + 满轮金光微闪）以及底行金币/木材 + 秘银 `n/cap`（满额琥珀微光，均可直达库房）。两队闲置时显示「营地休整」。
- **底沿黑檀木屉全入口**：底部嵌入 10 枚纯像素图标徽章（远征 / 居所 / 本阵 / 锻造坊 / 行囊 / 商铺 / 功绩阁 / 图鉴 / 道场 / 设置），静置低调收光并保留 `3 × 3` 像素待办微光点，悬停整匣或底沿时点亮木屉并在待办行就地回显规范页名（零原生气泡提示），实现小窗一键直达所有主要面板。
- **静默音频与 macOS 后台隐藏**：仅保留小悬浮窗时自动静音配乐、环境音与战斗音效，仅保留轻柔的拟物交互微音效（遵循「界面音效」与「减少动态效果」设置）；点击小眼进入后台静默时主总线彻底静音并降频至 `15 FPS`。macOS 下不再切回原生白顶栏窗口，而是保持无边框透明 `2 × 2` 穿透停驻视口并隐藏所有子节点，零残影、零标题栏，可通过顶部菜单栏常驻图标或点击 Dock 图标一键唤回隐藏前形态（小窗或完整营地）。

**快捷交互**：
- 在设置页内按 `Q` / `E`（或 `[` / `]`）顺滑翻阅当前可见分卷（普通模式 4 卷循环，开发者模式 5 卷循环），由 `GameView._handle_page_shortcuts` 委托至 `SettingsPage.step_section(delta)`。
- 所有状态变更严格遵循 MVC 边界：设置页仅发射信号或转发 `game_action`，不直接修改 `GameModel` 或直接读写磁盘文件；所有偏好变更立即通过 `GameView._save_settings()` 写入独立 `PreferencesStore`，不触碰旅团进度存档。

---

## 小悬浮窗待办

待办在抬头和产出倒计时之间垂直居中，固定一行，按优先顺序显示放得下的完整条目。第一个放不下的条目与其后的条目省略。空态显示「放松一下吧」。处理后，原先因空间不足而省略的待办可以依次补入。

新增待办统一在 `scripts/contracts/floating_reminders.gd` 的 `FloatingReminders.collect()` 登记。为每类待办选定稳定 ID、业务快照字段和优先位置，同类事件汇总成一项。文案维护于 `data/copy/interface.json` 的 `floating_status.reminders.*`，带计数的条目需用正常最大数值检查宽度。业务域负责判断何时产生、何时清除，汇总只读。新增时同步[接口表](../INTERFACES.md#小悬浮窗待办接口)中的优先顺序、状态来源和维护方，并验证状态出现、处理后清除、与其他事项同时出现时的单行显示。

## 三、公共接口与数据契约

### 1. `SettingsPage`（`scripts/views/settings/settings_page.gd`）

**信号（View → `GameView`）**：

| 信号 | 参数 | 触发时机与约定 |
| --- | --- | --- |
| `developer_changed` | `enabled: bool` | 连续三次左键点击左页插画切换开发者模式。三次点击须在 1.2 秒内完成。关闭时 `GameView` 清空天象校准覆写并保存偏好 |
| `atmosphere_chosen` | `channel: String, amount: Variant` | 开发者模式下调整 `direction` / `wind` / `rain` / `snow` / `temperature`；传 `null` 表示恢复自动 |
| `temperature_previewed` | `degrees: int` | 拖动气温游标时的实时预览信号（不落盘，松手后通过 `atmosphere_chosen` 提交） |
| `date_chosen` | `date: Dictionary` | 开发者模式下提交合法 `年-季-日` 日期（`{year, season, day}`） |
| `climate_chosen` | `season: int, weather: int` | 开发者模式下选择季节/天气覆写（`-1` 表示自动） |
| `occasion_chosen` | `festival_id: String, event_id: String` | 开发者模式下选择 8 大节假日或 4 类特殊事件即时试看（均传 `""` 表示自动） |
| `climate_reset_requested` | 无 | 点击「全部恢复自动」时触发 |
| `defaults_reset_requested` | 无 | 点击「恢复默认偏好」时触发（仅重置显示/帧率/置顶/声响/布局偏好，不影响存档） |
| `fps_chosen` | `fps: int` | 点击 `60 \| 30 节能` 木牌时触发（`60` 或 `30`） |

**公共方法（`GameView` / 控制器 / 测试 → View）**：

| 方法 | 参数与职责 |
| --- | --- |
| `bind_feedback(audio: Node, motion: Node)` | 注入程序化微音效（`ui_audio`）与动效反馈节点 |
| `play_book_open()` | 切入「设置」时播放精装和纸手记展册音效（`book_open`） |
| `set_motion_enabled(enabled: bool)` | 同步启停案台着色器飘尘、左页器物动效与切卷微动 |
| `set_developer_mode(enabled: bool)` | 无信号切换开发者模式（显隐「天象校准」与卷五「开发工具」）；关闭时若正处于卷五自动切回卷一 |
| `select_section(index: int, silent := false)` | 切换到指定分卷（`0..4`）；`silent = true` 抑制翻纸声与滑入动效 |
| `step_section(delta: int) -> bool` | 在当前可见分卷间步进翻页（`Q`/`E` 入口），自动环绕 |
| `reveal_control(control: Control)` | 定位并切至包含目标控件的分卷（必要时自动开启开发者模式）并滚入视野 |
| `sync_switches()` | 程序化修改各 `CheckButton.button_pressed` 后统一刷新开关文案与配色 |
| `sync_display_preview(scale_val, pinned, reduced, dock_pinned := true)` | 同步左页微缩视窗的缩放、双置顶针与动效状态 |
| `show_volume(percent: int)` | 刷新主音量数字/「静音」文案与古铜铃静音图标 |
| `show_bgm_volume(percent: int)` | 刷新背景音乐数字/「静音」文案与古铜音符静音图标 |
| `show_fps(fps: int)` | 无信号同步 `60 \| 30 节能` 木牌选中态 |
| `show_daylight_mode(mode: String)` | 无信号同步 `昼夜节律` 下拉与顶部历候签节律徽章 |
| `show_conditions(state: Dictionary, season: int, weather: int)` | 刷新撕页日历、去重节气/节庆/天气、`当令天时` 加成与下拉选中项 |
| `show_occasion(fest_override: String, ev_override: String)` | 同步开发者校准台「节庆与事件」试看下拉选中项 |
| `show_atmosphere(overrides: Dictionary, wind: float, rates: Vector2, temperature: float)` | 刷新风况读数、校准台滑块/自动钮与左页雨雪微景 |
| `show_time(clock: String, temperature: float)` | 刷新时刻/气温读数与左页日晷太阳位置 |
| `show_archive_meta(text: String)` | 刷新「旅团档案」一体状态签左侧建营摘要 |
| `show_save_status(status: String, alert := false)` | 刷新「旅团档案」一体状态签右侧保存状态文案与配色（异常/测试态为提醒色，常态为 `NOTE_INK`） |
| `sync_archive_preview(failed: bool, testing: bool, has_backup: bool)` | 同步左页「封缄卷宗」朱印状态与旧档副卷 |
| `sync_economy_preview(active: bool, polluted: bool)` | 同步左页「大福算盘」拨珠状态 |

### 2. 渲染辅助组件（`SettingsDeskArt` / `SettingsFolioArt`）

- **`SettingsDeskArt`**（`scripts/views/settings/settings_desk_art.gd`）：静态缓存 `get_texture() -> ImageTexture`（`560 × 350`），公开几何常量 `W`、`H`、`BOOK_L`、`BOOK_R`、`BOOK_T`、`BOOK_B`、`SPINE_X`，供布局与卷号坐标对齐。
- **`SettingsFolioArt`**（`scripts/views/settings/settings_folio_art.gd`）：`set_section(idx)`、`sync_display(...)`、`sync_climate(...)`、`sync_archive(...)`、`sync_economy(...)`；绘制与鼠标命中共用插画区域，完成手势后发出 `triple_clicked`，由 `SettingsPage` 切换模式。

### 3. 场景元数据契约（`scenes/ui/pages/settings_page.tscn`）

`GameView` 通过以下稳定节点元数据绑定引用与动作，重构布局时禁止随意更名或移除：

- 页面标识：`metadata/game_page = "settings"`。
- 引用键 `metadata/game_ref`：
  - 显示与声响：`ui_scale`、`fps_60`、`fps_30`、`dock_pinned`、`pinned`、`motion`、`villager_bubbles`、`start_compact`、`volume_mute`、`master_volume`、`master_volume_label`、`bgm_mute`、`bgm_volume`、`bgm_volume_label`、`ui_sfx`、`ambient_audio`、`battle_audio`、`reset_defaults`、`reset_windows`、`hide_to_tray`。
  - 天象与气候：`climate_blessing`、`daylight_mode`、`thunder`、`precipitation`、`seasonal_particles`、`festival_decor`、`reset_climate_auto`、`camp_time`、`camp_time_label`。
  - 档案与开发：`export_save`、`import_save`、`open_save_dir`、`archive_meta`、`settings_save`、`restore_hint`、`restore_progress`、`reset_progress`、`economy_toggle`、`economy_log`、`economy_repair`、`economy_summary`。
- 动作键 `metadata/game_action`：`_set_compact([true])`、`_set_concealed([true])`、`_navigate(["almanac"])`、`_prompt_export_save`、`_prompt_import_save`、`_open_economy_log`、`_emit_save`、`_request_quit`、`_confirm_restore`、`_confirm_new_game`、`_toggle_economy_test`、`_repair_economy`。

### 4. 偏好与存档持久化契约

- **`PreferencesStore`**（`scripts/services/preferences_store.gd`，文件 `user://interface_settings.cfg`，节 `[display]`）：
  - `read() -> Dictionary` / `write(values: Dictionary) -> Error` 共同严格遵循 `DISPLAY_KEYS` 白名单，`defaults() -> Dictionary` 返回标量默认值副本。
  - 白名单字段与默认值：
    - `pinned` (`false`)、`dock_pinned` (`true`)、`start_compact` (`false`)、`villager_bubbles_enabled` (`true`)、`reduce_motion` (`false`)
    - `dock_scale` (`0.0`，对应 `100%`)、`fps_cap` (`60`，仅允许 `60` / `30`)、`dock`（窗口几何字典）
    - `master_volume` (`100`，`0..100`)、`ui_sfx_enabled` (`true`)、`ambient_audio_enabled` (`true`)、`daylight_mode` (`"cycle"`)、`thunder_enabled` (`true`)、`precipitation_enabled` (`true`)、`seasonal_particles_enabled` (`true`)、`festival_decor_enabled` (`true`)
    - `camp_clock_offset` (`0.0`)、`climate_chronicle`（已见天象/节气字典）、`camp_environment`（`calendar_version`、`origin`、`developer`、`season`、`weather`、`overrides`、`leaf_piles`、`transition`）
- **存档导入导出与回溯**（`SaveStore` + `GameController`）：
  - `SaveStore.export_to_file(state, dest_path) -> Error`：校验后原子写入独立 JSON（不改动主存档）。
  - `SaveStore.import_from_file(src_path, current_state) -> Dictionary`：拒绝未来版本与损坏数据，通过校验并兼容旧版迁移后，先将当前进度存为 `.before-reset-<unix>-<usec>.json` 再覆写。
  - `SaveStore.restore_latest() -> Dictionary` / `SaveStore.latest_reset_backup_info() -> Dictionary`：恢复最近备份并返回 `{path, name, unix}` 元信息。
  - `GameController.export_save_to_path(dest_path) -> bool` / `import_save_from_path(src_path) -> bool`：经济测试期间阻止导出。导入会先校验文件、备份正式进度并写入主档。成功后退出经济测试并切回远征页，失败时保留当前页面、进度和测试模式。

---

## 四、文件映射与验证命令

| 文件 | 职责 |
| --- | --- |
| `scripts/views/settings/settings_desk_art.gd` | `560 × 350` 像素胡桃木案台、文房边景、精装手记、隅金具、叠页、书签带与篆文朱印绘制 |
| `assets/settings/shaders/settings_desk.gdshader` | 像素网格量化窗光、角落行灯暖晕、飘尘与昼夜/雨雪色温响应 |
| `scripts/views/settings/settings_folio_art.gd` | 左页五卷 2× 像素实时器物预览（视窗比例、观象仪、封缄卷宗、案头捷径、大福算盘） |
| `scenes/ui/pages/settings_page.tscn` | 五卷控件树、统一文案与对称键帽、`game_ref` / `game_action` 契约绑定 |
| `scripts/views/settings/settings_page.gd` | 双页排版、织锦目签、苔松漆木推栓、黄铜启封扣、雕木下拉、光谱游标、大福账样式与公共接口 |
| `scripts/views/shared/shell/game_view.gd` | 全幅案台窗口适配、偏好/存档/经济联动、`Q / E` 翻卷与微音效/动效绑定 |
| `scripts/services/preferences_store.gd` | `user://interface_settings.cfg` 白名单读写与默认值定义 |
| `scripts/services/save_store.gd` / `scripts/controllers/game_controller.gd` | 存档导出、校验导入、自动留档备份与回溯恢复 |
| `scripts/services/save_schema.gd` | 导入或读档时调度旧档迁移和各域校验，设置页呈现控制器返回的结果 |

验证命令（改动后按需执行）：

```sh
python3 tools/check_asset_layout.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/ui/shared/test_settings_redesign.gd
/Applications/Godot.app/Contents/MacOS/Godot --path . --script tests/ui/shared/test_settings_redesign.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/ui/shared/test_ui_refinement.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tests/test_runner.gd
```

### 配乐与混音

按 `8` 进入图鉴，打开已解锁角色并点击动作签，即可单独试听招式。图鉴试听随「微音效」开关，实战随「战斗声」开关。调低背景音乐可更清楚地比较两招。[角色辨声示例与分轨说明](../development/audio.md)

背景音乐滑块控制 BGM 总线。桌面营地、本阵庭院、室内五厅、居所、道场、设置、功绩阁、历书、图鉴、锻造坊、行囊、十个远征地域、战斗以及 5 首岁时节庆乐章（祭典 `festival_festive`、赏花丰宴 `festival_blossom`、星河赏月 `festival_starlight`、百鬼夜行 `festival_spooky`、圣夜雪铃 `festival_winter`）各有独立乐谱，共 31 首。商铺的快捷入口与本阵内的商铺共用同一首曲子；节日与岁时事件期间，桌面营地自动交叉淡入对应节庆乐章，本阵庭院保持沉静并在乐句落拍轻缀神乐铃余韵。

每首曲子以十六小节循环。前八小节先呈示旋律，再引入应答。第九小节起由副旋律领奏，最后四小节让主旋律与和声合流。本阵庭院里，筝的分解和弦托住管乐长句，笙在句间应答。历书用钟音和竖琴划出三拍子，以弓弦衔接余响。交战时切换为琵琶、低鼓与切分节奏，结算后回到所在地域。弦乐、应答声部和打击乐各有声像与双层早期反射，全部由程序合成。

两个窗口共享同一套配乐系统，每首曲目分别记住本次会话的拍位。场景或节日换曲时，新旧配乐交叠淡入淡出，无后续曲目时渐弱收尾。隐藏所有窗口或将音乐调至零会立即静音。夜间放轻非战斗曲并减少装饰，桌面日常营地进一步降低旋律音区并留白，而节庆夜曲保留轻柔神乐铃与灯火韵律。开启「减少动态效果」会收起密集拨弦、装饰鼓点与环境檐滴。

库房按货架材质分别播放钱币散落、铁锭碰击、皮革折动、粉末滑动与琥珀轻碰声。全部 12 项节日与岁时事件均具备独立环境音景（远方祭典太鼓、除夜梵钟、祈福铃、圣诞雪铃、万圣秋夜鸮鸣、天灯升空微拂、商队铜铃、星夜铜仪与层次烟花爆裂）及对应「节庆祈福」仪式音效与 4.5 秒营地庆典演出；桌面营地与本阵庭院共享岁时天幕色罩与庆典演出，支持案头微互动（左键轻抚街猫柴犬就地冒爱心并轻响祈福铃、不弹茶亭窗，右键仍开茶亭；轻点路灯或铁炉拨旺火星；节庆/特殊事件期间点击天空空域可就地放烟花、放天灯或洒花雪星辰），黄昏时 5 盏路灯自西向东依次点燃并随营地等级与成就解锁在桌面营地与本阵庭院同步演化 4 档景致（石灯、朱红锦幡与檐下鎏金饰）。轻掠营地风铃亦可响起清脆风铃声。库车滚动、石灯、远征上阵与涂油也有独立反馈。重击依次表现兵器接触与低频冲击，火球在爆破后带出余烬，倒地时可听到衣料、落地与护具轻碰。这些器物接触、重击、火球爆炸与普通倒地声分别轮换三个合成变体。

远征战斗在角色实际出手时播放本招的专属声音，随后才有命中反馈。近战打中重装单位会响起甲片碰撞。远程首领蓄力时有两下低鼓提醒，近战首领的低鼓落在实际出手时，我方倒地用下行铜音，首领倒地用沉击和余响。出手声在密集交锋时优先让位给命中和战况提示；开启减少动态效果仍可听到重击与倒地。

角色与魔物的出手音按造型和当前攻击动画选取。连续招式保留同一角色的材质与音程，改变落点、节奏与重音。图鉴动作演示可单独试听同一招。战斗仍按模拟的出手与命中结算；图鉴中的防御和恢复动作只在实际演示时使用对应声音。

战斗声开关控制 SFX 总线，包括胜负提示。微音效控制 UI 总线，包括培养与领奖。环境声控制天气、雷鸣和远征地域声景，雷暴开关单独控制雷电。玩家可调低配乐，使石钵取水、翻页与檐滴在营地里更清楚。

`interface_settings.cfg` 沿用 `bgm_volume`，新增 `battle_audio_enabled`。旧偏好首次载入时，战斗声继承原微音效开关。旧档已关闭微音效和环境声，且此前没有单独调低配乐音量时，配乐初始化为静音；新安装默认开启。总音量为零时，所有通道持续静音。
