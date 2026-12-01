<!-- doc-meta: kind=spec status=active -->
# 历书设计与接口规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [天象告知窗与观天排版规范](weather-showcase.md) · [接口清单](../INTERFACES.md#历书与天象契约) · [营地天气与四季](../gameplay/CAMP_WEATHER.md)

本规范定义第 7 管理页 **历书**（`scenes/ui/pages/almanac_page.tscn`）的视觉装帧、双视图结构、键鼠交互与模块接口。

---

月相在月历日期格、天气预报和日详情分别使用 10、12、13 像素稿。晴天娃娃在月历日期格使用 12 像素稿，在天气预报用 14 像素稿。两者由历书图标提供器按目标网格生成，并经 UIIcons 共用取图。

## 一、核心视觉与双视图结构

整页固定锁定 **`1120 × 700`** 无顶栏画布，以平摊在胡桃木书案上的双开和纸线装书为唯一隐喻（`almanac_book.gdshader` 呈现纸纹、书脊折影与叠页厚度，配黄铜书角、麻线与可点击朱红丝带书签）。全页严守**零显性外描边**，靠和纸明度、柔和 AO 阴影与顶部方向高光立层；开启「减少动态效果」时同步静止雨雪、溅水、画窗与翻页动效。

### 1. 月历视图（默认）

- **左页**：上半幅为纯净 2× `NEAREST` 活态浮世绘风景画窗（零叠块遮挡画作，点击可直切天气预报）；中段为精简无框当日详情（顶部仅示节气/节日与状态小标，不再重复年季，下方含天气、温度区间、月相、增益与 `daily_logs` 产出）；底端只显示建营天数。日期格、日详情和季度汇总都按实际建营日读取产出。开发者调整日期时，画窗继续预览所选天气，月历中的日期和产出归属保持固定。
- **右页**：6×5 木版宣纸 30 日大历表。顶栏左侧为紧凑翻年器 `[‹] 第 N 年 [›]`，右侧为 `[回今日（偏离今日时显现）]` 与 `[天气预报]`；下方 4 枚四季纸签专司切换春夏秋冬，零重复按钮。底左展示本季产出汇总（点击跳至本季产出最高日），资材数量前显示对应图标。
- **极简四级标记**：每格仅保留日期数字、居中天气图标与必要标记（温度与产出详情统一收归左页，告别单格堆字）：
  1. **今日**：手雕朱砂框印；恰逢 8 大节假日时直接以朱红节名 + `14×14` 像素小徽取代日号。
  2. **非今日大节**：`6.5%` 淡矿物水彩铺底 + `14×14` 像素小徽 + 墨色节名（无实底贴纸）。
  3. **周期事件 / 24 节气首日**：每项使用独立的 `14×14` 像素小徽与墨色文字。
  4. **远期与有产出标记**：7 日之外以 `16×8` 霞云暗印留白；有产出日在左下角以一枚克制的琥珀金点示意。

月历日期格右下角统一由 `AlmanacChrome.draw_calendar_tag()` 绘制。节气、节日和周期事件共用 `11px` 方正FW筑紫A老明朝简D、深墨色和右下对齐基准。图标可见边缘与文字起点相距 `6px`。复核月历标签时，在同一张秋季月历截图中对照中秋、万圣、霜降、白露和集市的字号、图文间距、垂直对齐与右下边距。预报行的节气与节日标记遵循下文的预报视图规则。

月历和天气预报的增益统一按“项目 +百分比”逐项显示，并列字段走 `CopyFormat.join_meta()`（如“金币 +10% 木材 +10%”）。招募费用优惠按“招募费用 −百分比”显示。

月历小徽与预报节庆标记共用 [历书 PNG 素材包](../../assets/icons/almanac/README.md)。集市开市由商铺内的行商推车提示。节庆、八大节气首日、连日天气首日与罕见天象自然到达时，通过独立居中透明无边框窗口弹出**和纸浮世绘活态立绘告知卡**（零抢焦、绝不遮挡营地，详见 [天象告知窗与观天排版规范](weather-showcase.md)）。

### 2. 天气预报视图

- **左页「当日与预报时段预览」**：纯净浮世绘风景画窗（零叠块遮挡画作，预览或固定状态以静墨轻显于曲线标题行如 `夏15日 21:30 已固定`）、大号气温、体感与白昼时长、无框水墨 24 小时气温曲线（`AlmanacThermalCurve`）、**风力 / 湿度 / 月相**三栏读数。增益与节气归入右页对应日期行。
  - **天象窗口标记**：曲线底部以单轨极淡矿彩细线标出当日可观测窗口（清晨薄雾 / 午后阵雨 / 雨后彩虹 / 夏夜流萤 / 新月流星 / 赤月奇观），曲眉右侧仅报 1 条重点天象起始时刻，保持画面呼吸感。
  - **画窗与读数全联动 + 点击固定**：悬停划过 24 小时曲线即零副作用实时预览该时刻的天色、日月轨迹、天象奇观与温湿风读数；左键点击曲线可固定细看，再点同刻、右键或按 `Esc` 取消固定回到实时。
- **右页「未来七日」**：顶栏含标题、**晴天娃娃 / 祈晴中 / 祈雨中** 祈晴按钮（与桌面条本阵右檐双向同步）与 `← 月历`；开发者调整日期后，标题显示「天气预览」及所选日期。主体严格列出**未来 7 天（明日至第 7 日，共 7 行）**，彻底消除与左页今日实时天气的重复；前两行用「明日」「后日」标识，节气仅在首日显示，和节日共用 `14×14` 图标加主题色文字。列表配统一温标色带、连日天气左侧贯通色带（如 `梅雨 2/4`）、晴天娃娃小徽与右端单行高信号亮点；悬停或 `↑/↓` 聚焦任意行即在左页实时预览该日，**单击锁定该日到左页细看（再点同格回今日），双击（或 `Enter`）跳回月历该日**；底左显示可点击的下一节日倒计时。

### 3. 浅色书案拟物按钮（`AlmanacCraftButtonBox`）

弃用高饱和深色块，统一使用低饱和浅桧木/宣纸材质（悬停轻浮 `-1px`，按下微沉 `+1.5px`）：`天气预报`（淡青桧木牌）、`← 月历`（暖木宣纸牌）、`回今日`（浅绯朱文小印）、`‹ / ›` 与 `晴天娃娃`（浅桧木压花钮）。

---

## 二、键鼠交互与快捷键

| 操作 / 快捷键 | 月历视图（`calendar`） | 天气预报视图（`forecast`） |
| --- | --- | --- |
| `天气预报` / `← 返回月历` / `F` / 点画窗 | 翻入未来七日天气 | 翻回月历 |
| 单击 / 双击日期格或预报行 | 单击刷新左页当日详情；双击今日或 +1..+7 格直入预报并聚焦对应行 | 悬停临时预览该日；单击锁定该日到左页划曲线；双击跳回月历该日 |
| 划动 / 点击 24 小时气温曲线 | — | 划动实时联动上方画窗天色/日月/天象与左页读数；单击固定细看，再点取消 |
| 底左入口 / 底右 `图鉴` | 点 `共 N 天` 跳本季产出最高日 | 点节日倒计时跳该大节日期格；点 `图鉴` 进图鉴 |
| 朱红丝带书签 / `回今日` / `T` / `Home` | 回到当前季并选中今日 | 返回月历并回到今日 |
| 翻季（季签 / `‹ ›` / 滚轮 / `Q E` / `PgUp PgDn`） | 翻季并联动左页焦点日（`Shift` 跳整年） | — |
| 方向键 / `WASD` / `Enter` | 逐日/逐行选日（支持跨季） | `↑/↓` 切日预览并锁定，`Enter/Space` 跳该日月历，`←/Backspace` 返月历 |
| **右键 / `Esc`** | 收起内嵌印帖；右键离开今日时一键回今日，`Esc` 交窗口收合 | 逐层柔和回退：先取消曲线固定 → 再退回今日锁定 → 最后退回月历 |

---

## 三、模块分层与接口契约

```mermaid
flowchart LR
    Contract["almanac_contract.gd<br/>常量与校验契约"]
    Model["camp_calendar_model.gd<br/>纯确定性历法/天气/锋面"]
    Bridge["camp_calendar.gd<br/>视图侧薄导出"]
    Dock["camp_dock.gd<br/>实时气象/昼夜/晴偶"]
    View["almanac_page.gd + almanac_art.gd<br/>双开历书视图与像素器物"]
    Audio["ui_audio.gd / camp_ambient_audio.gd<br/>书房拟音与自然白噪音"]

    Contract --> View
    Contract --> Dock
    Model --> Bridge
    Bridge --> Dock
    Bridge --> View
    Dock --> View
    View --> Audio
```

1. **契约层**（`scripts/contracts/almanac_contract.gd`）
   - 常量：`VIEW_CALENDAR / VIEW_FORECAST`、`PRAYER_NONE / PRAYER_SUNNY / PRAYER_RAINY`、`SYNOPTIC_SPELLS_COUNT = 5`、`CHRONICLE_KEYS`（四桶：`phenomena / spells / terms / occasions`）、8 类拟音事件 `VALID_SOUNDS`、营历几何常量（`DAYS_PER_SEASON = 30`、`DAYS_PER_YEAR = 120`、`FORECAST_DAYS = 7`、`WEATHER_COUNT = 17`、`SOLAR_TERMS_COUNT = 24`、`FESTIVAL_COUNT = 8`、`SPECIAL_EVENT_COUNT = 4`）。
   - 校验：`is_valid_view_mode`、`is_valid_prayer_mode`、`is_valid_sound`、`is_valid_occasion_kind`、`normalize_chronicle`、`validate_chronicle`、`validate_blessing`（强守 `>= 1.0`）、`validate_conditions`。
2. **模型层**（`scripts/models/camp/camp_calendar_model.gd`，视图薄继承 `camp_calendar.gd`）
   - 零 `scripts/views/` 依赖，供成就与图鉴纯模型直接复用。
   - 核心方法：`date_dict`、`format_date`、`solar_term_at`、`moon_phase_at`、`celestial_at`、`phenomena_at`、`camp_festival_at`、`camp_special_event_at`、`real_world_festival_for_date`、`synoptic_spell_at`、`set_weather_prayer`、`clear_expired_prayer`、`weather_prayer_state`、`restore_weather_prayer`、`climate_blessing_at`、`conditions`、`daily_temperature_bounds`、`hourly_temperature_curve`、`shichen_at`、`feels_like_at`。
3. **视图层**（`scripts/views/camp/almanac/almanac_page.gd` + `almanac_art.gd`）
   - **信号**：`page_turned(kind)`、`codex_chronicle_requested(sub_filter)`、`weather_prayer_toggled(mode)`。
   - **公共方法**：`bind_window`、`present`、`play_book_open`、`show_today`、`select_day`、`set_view_mode`、`set_motion_enabled`、`set_chronicle_open`、`handle_shortcut`、`handle_escape`。
   - **音频与动效**：8 类零外部素材书房拟音经 `UiAudio.play_almanac(kind)` 统一路由（自定义按钮均标 `ui_custom_audio = true`，悬停全程静音）；微动效含双层卷页、左页淡入、书签阻尼轻拉，隐藏窗口或开启减少动态时立即清场。
   - **器物美术**（`AlmanacArt`）：`AlmanacVistaWindow`、`AlmanacThermalCurve`（含 `scrub_hour_changed` 信号）、`AlmanacCraftButtonBox`、`teru_bozu_icon_texture`、`calendar_icon_texture`、`spell_stamp_texture`、`solar_term_stamp_texture`、`phenomenon_stamp_texture`、`occasion_stamp_texture`、`moon_phase_icon_texture`、`distant_cloud_watermark_texture`、`hanko_today_texture`。
4. **存档与偏好边界**
   - 每日产出 `daily_logs`、`created_at`、`first_play_date`、`game_seconds` 存于旅团存档 `user://expedition_v1.json`。产出按实际建营日入账，保留最近 365 个有记录的建营日。
   - 岁时纪事 `climate_chronicle`（四桶归一化）、晴天娃娃祈天偏好（`camp_environment.weather_prayer`）、雷电/白噪音与开发者试历校准存于 `user://interface_settings.cfg`（`PreferencesStore`）。

---

## 四、回归验证命令

```sh
python3 tools/check_asset_layout.py
Godot --headless --path . --script tests/ui/shared/test_settings_redesign.gd
Godot --headless --path . --script tests/test_runner.gd
```
