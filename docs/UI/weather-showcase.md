<!-- doc-meta: kind=spec status=active -->
# 天象告知窗与观天界面排版设计规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [历书设计与接口](almanac.md) · [字体规范](typography.md) · [接口清单](../INTERFACES.md#历书与天象契约)

本规范定义《远征旅团》中**独立居中浮世绘天象告知窗**（`SeasonalShowcaseWindow` + `SeasonalSlipToast`）以及**历书与观天风物界面**的视觉装帧、排版字号、色彩对比、图标注册、动效节能与统一接口准则，确保所有与天气、节庆、节气和奇观相关的界面保持一致的和纸与木构质感。

---

## 一、设计定位与核心约束

1. **绝不遮挡桌面营地条，也不抢占桌面焦点**
   - 当节庆、八大节气首日、多日锋面首日或罕见天象（赤月、彩虹、太阳雨、新月流星、初雪、夏夜流萤）自然到达时，不再在桌面营地条上方叠压细长通知条。
   - 改由独立无边框透明窗口 `SeasonalShowcaseWindow` 在当前屏幕视觉中心偏上（垂直偏移 `-3%`）轻柔展开**和纸浮世绘活态立绘告知卡**，属性严格锁定 `borderless = true`、`transparent = true`、`transparent_bg = true`、`always_on_top = true`、`unresizable = true`、`unfocusable = true`。
   - 透明阴影外围经 `GameWindowShell.sync_window_shape()` 设置精确的 `mouse_passthrough_polygon`，仅卡体矩形承接点击与悬停，外围完全穿透至桌面或其他应用。
2. **零显性外描边，靠材质、明度与三层 AO 投影立层**
   - 严禁绘制 `1px/2px` 外轮廓线框、双线框、粗色顶条或现代网页胶囊按钮。
   - 告知卡通过 **3 层柔和落地 AO 投影** + **手工和纸底色（随昼夜平滑过渡）** + **14px 间距微弱水平纸纹** + **1px 顶部受光高光 + 2px 底部纸厚暗缘** 建立实体画片厚度。
   - 内嵌画窗采用 **1px 内凹和纸裱边**（顶/左右柔和暗影、底边暖光反光）与 **4 隅 6px 泥金裱角线**，呈现版画装裱感。
3. **信息克制，一屏不重复**
   - 历书左页仅展示当日天气、温度区间、月相、增益与产出，不再重复年季；右页月历大格仅留日号、居中天气图标、右下标记与左下单一产出金点。
   - 历书天气预报右页严格列**未来 7 天（明日至第 7 日）**，与左页今日实时曲线零重复。
   - 天象告知卡每张仅展示 1 枚类别眉标、1 幅活态画窗、1 枚像素印章、1 行主标题、1 句短说明、可选 1 行天时增益与右下静默操作提示。

---

## 二、窗口几何与版面网格

| 元素 | 逻辑尺寸 / 位置 | 说明 |
| --- | --- | --- |
| 告知卡本体（`WindowLayout.SHOWCASE_SIZE`） | `388 × 302 px` | 固定逻辑尺寸，经 `CONTENT_SCALE_MODE_CANVAS_ITEMS` 按屏幕比例适配 |
| 投影留白（`WindowLayout.SHOWCASE_SHADOW`） | 左 `24` / 上 `16` / 右 `24` / 下 `28` | 承载 3 层柔和落地阴影，不参与点击命中 |
| 告知窗总画布（`showcase_canvas_size()`） | `436 × 346 px` | `WindowLayout.plan()` 计算居中坐标，仅经 `WindowMode.sync_showcase()` 定位，绝不重置玩家拖拽过的管理窗或营地条 |
| 活态浮世绘画窗（`AlmanacVistaWindow`） | `340 × 180 px`（左右留白 `24px`，顶距 `28px`） | 严格匹配画窗原生 `170` 逻辑宽度的 **2× 整数近邻缩放**，零像素锯齿与拉伸 |
| 印章凹槽 + 像素印章 | 槽 `34 × 34 px` / 印 `26 × 26 px` | 置于画窗下方 `plate_top + 4px`，左对齐画窗边距，右侧留 `12px` 进入文字区 |
| 底部停留进度细线 | 宽 `340 px` × 高 `1.5 px`，距底 `4.5 px` | 矿彩主题色细线随 5.5 秒停留时长平滑收敛，悬停时暂停 |

---

## 三、色彩、材质与氛围穿透

| 角色 | 色值 | 用途与对比约定 |
| --- | --- | --- |
| 昼间和纸（`PAPER_DAY`） | `#f6efe0` | 白昼默认纸面底色 |
| 夜间和纸（`PAPER_NIGHT`） | `#ede4d0` | 随 `daylight.x * 0.42` 平滑插值，夜景不刺眼 |
| 主标题墨色（`INK_DARK`） | `#2d261f` | 标题、主要数值与节气正名 |
| 正文墨褐（`INK_BODY`） | `#594e40` | 说明正文，保持舒适阅读对比度 |
| 次级墨褐（`INK_MUTED`） | `#6e6251` | 右下提示常态取 `0.78` 不透明度，悬停转朱砂 `#9c3e2e` |
| 天时增益琥珀（`INK_BLESSING`） | `#8a551f` | 配合 `2 × 11 px` 泥金竖标（`#c2974d`）标识纯正向增益 |
| 主题矿彩（`accent`） | 朱砂 `#9c3e2e` / 樱绯 `#9e4d5e` / 苔松 `#43684a` / 霜蓝 `#3d6278` | 按节庆、四季、锋面与奇观类别自动配色，用于顶眉细线、右上时令标与底缘停留线 |

- **7 套前景氛围微粒（`_draw_art_fx`）**：在 2× 活态 `AlmanacVistaWindow` 上方叠加极克制的像素前景层次——`meteors`（星芒与划空流星）、`blood_moon`（赤霞脉冲与浮烬）、`fireflies`（流萤呼吸微光）、`rainbow`（晴雨斜丝）、`snow`（冬雪飘絮）、`blossom`（春樱落瓣）、`default`（暖灯浮尘），并在入场时伴随一次 `0.78s` 矿彩斜光扫过。

---

## 四、排版规范、字号阶梯与文案纪律

### 1. 字号与字体角色表

全界面严格沿用 [字体规范](typography.md) 双轨体系（`Display / Heading / Section`：Crimson Pro 580 + 方正FW筑紫A老明朝简D；`Body / Caption`：IBM Plex Sans 480 + 霞鹜文楷 Regular；所有自绘文本一律走 `UI.Typography.draw_text()` / `draw_bounded_text()`，所有控件文本一律走 `UI.set_copy()`）：

| 层级 | 字体角色 | 字号 | 规范要求 |
| --- | --- | --- | --- |
| 告知卡主标题 | `Typography.DISPLAY` | `18 px` | 单行限宽截断，为右上角时令标预留宽度 |
| 历书右页标题 / 气温大字 | `DisplayLabel` | `22 / 30 px` | `lnum=1` + `tnum=1` 等宽齐线数字，刷新零抖动 |
| 告知卡说明正文 | `Typography.BODY` | `12 px` | 暖褐 `#594e40`，单句凝练不超过 75 字 |
| 类别眉标 / 时令标 / 天时增益 / 交互提示 / 曲线提示 | `Typography.CAPTION` | `11 px` | **全中文可读文案严守 `>= 11 px` 下限**，禁止 `8–10 px` 糊字中文 |
| 极窄单字或数字微章 | `Typography.CAPTION` | `>= 10 px` | 仅允许极窄单字/拉丁印章，不得用于多字中文提示 |

### 2. 文案、术语与标点铁律

- **单源数据维护**：所有玩家可见字符串写入 `data/copy/`（如 `data/copy/interface.json`、`data/copy/camp_ui.json`、`data/copy/shop_bag_ui.json`、`data/copy/forge_ui.json`）或实体配置（`data/bag_shop.json`），脚本内禁止硬编码中文，统一经 `GameText`、`CopyCatalog` 与 `Glossary` 解析。
- **并列字段间距**：玩家可见文字**禁用中圆点 `·`** 与私定双空格；字段内中英数字与图标由 `UI.set_copy()` / `Typography` 按字号自动补小间距，独立并列字段统一走 `CopyFormat.meta()` 或 `CopyFormat.join_meta()`（如 `金币 +10% 木材 +10%`）。
- **等级与资材排版**：具体等级一律由 `CopyFormat.level()` 或 `[[level:N]]` 生成 `Lv N`，禁止出现 `N级` 或 `Lv.N`；费用与产出统一使用 `[[icon:资源ID]]` 与 `ResourceText`。
- **情谊保密规则**：所有界面、反馈、礼盒与珍玩说明一律隐藏情谊点数、单次增减、升阶门槛与倍率，仅用邻里反应与雅称表达变化（如「雨天赠伞，格外贴心」「更易增进情谊」）。
- **悬停提示白名单**：告知卡、历书按钮与行囊珍玩卡片默认不弹原生 `tooltip_text`，交互提示直接落于卡片右下角或详情正文。

---

## 五、图标注册与像素采样纪律

1. **单源注册与多尺寸索引**：
   - 物品图标统一登记于 `assets/icons/items/item_icons_atlas.png`（`256 × 224`，`32 × 32` 网格共 **54 枚**，含第 6 行新增的 8 枚「观天风物」图标）与 [pack.json](../../assets/icons/items/pack.json)，变更后运行 `python3 tools/icons/build_icon_index.py --rebuild-sizes` 生成全套多尺寸图集与索引。
   - 历书与告知卡印章统一经 `UIIcons.texture_at()` 代理：`14 × 14` 日历/预报小徽（`AlmanacArt.calendar_icon_texture`）、`26 × 26` 告知卡印章（`SeasonalSlipToast.stamp_size()`）、`10 / 12 / 13 px` 月相、`12 / 14 px` 晴天娃娃（`UIIcons.moon_phase` / `UIIcons.teru_bozu`）以及 `almanac/weather_0` 至 `almanac/weather_32` 共 **33 种** 天气像素图标（含 28 种常驻四季天气与 5 种多年跨度稀世奇观天气：日食、流星雨、钻石尘、花吹雪、赤霞雷暴）。
2. **近邻采样与按钮图文间距**：
   - 全站像素图标、画窗与印章严格启用 `TEXTURE_FILTER_NEAREST` 并按整数倍或已登记精确尺寸绘制。
   - 按钮内图标宽度 `<= 16 px` 时水平图文间距统一为 **`6 px`**（如天气预报顶栏 `晴天娃娃` 按钮）；`>= 18 px` 时为 `8 px`。

---

## 六、交互、动效与节能生命周期

| 状态 / 操作 | 表现与约定 |
| --- | --- |
| 自动停留 | 默认 `5.5s` 柔和淡出；鼠标悬停时暂停倒计时并轻浮 `-1.5px`，移出继续 |
| 左键点击 | 发出 `almanac_requested` 打开历书，并淡出收起告知卡 |
| 右键点击 | 立即淡出收起告知卡，不切页 |
| 减少动态效果 | 取消入场缩放/位移动画与矿彩扫光，静止 `AlmanacVistaWindow` 与前景微粒，保留静态高质版画构图 |
| 隐藏与托盘节能 | 告知卡收起、节点不可见或窗口隐入托盘时立即停止自身及 `_vista` 的 `_process()`，且 `WindowMode._apply_conceal(true)` 同步隐藏 `SeasonalShowcaseWindow` |

---

## 七、统一接口与数据流

```mermaid
flowchart LR
    Cal["CampCalendarModel<br/>context_of / vista_atmosphere<br/>expedition_weather_bonus / daily_conditions_light"]
    Model["GameModel<br/>camp_calendar_context<br/>sync_weather_prayer"]
    Notif["NotificationService<br/>post_slip(..., context)"]
    WinMode["WindowMode<br/>sync_showcase / _apply_conceal"]
    View["GameView<br/>_present_seasonal_slip"]
    Card["SeasonalSlipToast<br/>present_slip / dismiss"]
    Vista["AlmanacVistaWindow<br/>2x NEAREST 活态画窗"]

    Cal --> Model
    Cal --> View
    Cal --> Card
    View --> Notif
    Notif --> View
    View --> WinMode
    View --> Card
    Card --> Vista
```

- **`CampCalendarModel` 玩法气候单源入口**（`scripts/models/camp/camp_calendar_model.gd`）：
  - `context_of(model)`：统一安全读取 `model.camp_calendar_context`，消除跨模块重复判断。
  - `weather_category_for(weather_idx)` / `is_quench_weather(ctx)` / `weather_resonance_matched(ctx, resonance)`：统一祈材线香、锻造淬火与 8 件观天风物的天气判定（覆盖 28 种天气，含雾凇/酷暑/冻雨/暴风雪/烟雨/霰雪/雷雪/暑闷淬火与寒夜极光共鸣）。
  - `expedition_weather_bonus(ctx)`：统一远征「天时战利」纯正向金币/木材倍率（覆盖雨雪风霜、雾凇、晴风、酷暑、冻雨、浮尘、暴风雪、烟雨、霰雪、晴岚、雷雪、暑闷、夜战、锋面、祈福、满月、赤月与极光，常规晴昼日保持基础结算）。
  - `vista_atmosphere(weather_idx, intraday)`：统一派生 `{rain, snow, hail, mist, frost, heat_haze, dust_haze, rime_glaze, wind_floor}`，供历书预报、告知卡与场景构建共用。
  - `season_progress_at(day_num, minute)` 与 `phenomena_at(...)`：驱动全局着色器 `camp_phenomena_ext`（`火烧云 / 日月晕 / 双虹 / 寒夜极光`）与 `camp_microclimate`（`季内物候进度 / 酷暑入道云热浪 / 浮尘沙霾 / 雾凇冻雨冰挂`）。其中极罕见「寒夜极光」接入居中浮世绘告知窗，其余三项天象静默入画。
  - `daily_conditions_light(day_num)`：零分配静态单日气候查询，供商铺特惠摊按当候加权。
- **草木物候与微环境同步**（`camp_pixel_trees.gd`、`camp_falling_leaves.gd`、`camp_building_fx.gd`、`interior_window.gdshaderinc`）：
  - 四棵地标树按 `season_progress` 连续演变（初春含苞→仲春满樱→暮春叶樱；早秋渐染→仲秋丹枫金杏→晚秋疏叶→隆冬枯枝覆雪挂凇），并接入雨湿变暗、枝头滴水、寒霜雾凇、闪电与赤月受光；
  - 落花落叶响应晴风/暴雨/冰雹打落，锻造坊炊烟随风倾倒并在低温呈现白雾，各室内窗角在严寒结霜、雨天滑落细水珠。
- **多端视图与岁时图鉴闭环**（`floating_diorama_art.gd`、`codex_almanac_catalog.gd`、`codex_almanac_spread.gd`、`assets/icons/almanac/stamps.png`）：
  - 案头微景小悬浮窗按 `Calendar.vista_atmosphere()` 与 `WEATHERS[0..27]` 精准绘制全部 28 种天气（晴岚金桃霞雾、暑闷低压热闪、暴风雪斜雪、雷雪冷闪、浮尘、雾凇等）及火烧云、双虹、寒夜极光与赤月。
  - 岁时卷扩展至 **60 枚印录**（16 天象奇观 · 8 多日锋面 · 24 节气 · 12 节庆），已收录条目支持在图鉴右页点击「赏景」一键唤起居中浮世绘立绘重温。
- **全感官程序化声景与自适应编曲**（`camp_ambient_audio.gd`、`camp_thunder.gd`、`camp_music.gd`）：
  - 新增暴风雪/狂风穿檐风啸（`howl`）、冰雹/冻雨/霰雪叩瓦脆响（`ice_patter`）与三态雷声（清脆夏雷 / 冬雪闷雷 / 暑闷远雷），室内自动空间衰减；BGM 依天候自动调节织体密度与天象泛音。
- **日内天气演变、微生态与顺天时互动**（`camp_calendar_model.gd`、`almanac_forecast_view.gd`、`camp_living_fx.gd`、`expedition_page.gd`）：
  - `intraday_weather_arc()` 为典型变天日提供确定性三段式日内天气演变（22s 平滑过渡，历书温度曲线标注转折节点并支持拖动实时预览变景），七日预报页脚同步提示未来 7 日罕见天象窗口；
  - `CampLivingFx` 新增低飞雨燕/彩蝶/红蜻蜓微生态与敲檐落雪、点水涟漪、拂风生花桌面微互动；邻里 `weather_moments` 与远征出征天时浮签完整覆盖全部 28 种天气与新增天象。
- **`WindowMode.sync_showcase()`**（`scripts/views/shared/shell/window_mode.gd`）：独立更新告知窗位置与缩放，绝不打断玩家手动拖拽的管理窗或营地条位置。

---

## 八、验收清单与回归命令

每次修改告知窗、历书或观天风物界面后，在隔离存档下核对：
1. **静态与资产门禁**：`python3 tools/check_glossary.py --docs`、`python3 tools/check_asset_layout.py`、`git diff --check`。
2. **全量质检**：`python3 tools/run_qa.py`（须全部通过，工程棘轮不上升）。
3. **1120 × 700 与告知窗实机截图目视核对**：
   - 告知卡中文均 `>= 11 px` 且无裁切、无显性外框、2× 画窗边缘锐利、悬停提示清晰、不遮挡营地条；
   - 历书月历/七日预报零重复文字与按钮，24h 曲线与顶栏祈天按钮对齐；
   - 行囊「补给」与「珍玩」床之间正确显示 8 枚观天风物像素图标、当令 `令` 徽标与实时翻倍加成。
