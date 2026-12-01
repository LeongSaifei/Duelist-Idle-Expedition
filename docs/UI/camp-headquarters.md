<!-- doc-meta: kind=spec status=active -->
# 本阵（Camp）设计规范、架构文档与接口说明

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [接口清单](../INTERFACES.md) · [营地天气与四季](../gameplay/CAMP_WEATHER.md) · [营地邻里与活态小人](../gameplay/CAMP_NPCS.md)

本阵页面（`scenes/ui/pages/camp_page.tscn`，挂载于 `GameView.pages.camp`）承载**全屏活态本阵庭院总览与五间直达子厅（库房、主殿、招贤馆、茶亭、商铺）**，统筹跨系统中枢契约（`CampContract` + `CampHub`），严格运行于 `1120 × 700` 无顶栏固定画布（管理窗口 `unresizable = true`，小屏按比例整体缩放而非重排）。

桌面营地条的远征、资材、系统二级菜单共用 `SkyHoverRibbon`。三组菜单在同一高度展开，统一使用 11 px 说明字、24 px 按钮高、7 px 横向内边距和 3 px 分隔间距。点击队伍状态按钮查看对应战场或战报。闲置时进入远征舆图并选中该队。

---

## 1. 视觉、排版与器物设计规范

本阵遵循 [界面设计理念与视觉规范](design-principles.md) 的**零外描边、材质层次、克制减负与单一器物语义**准则：

### 1.1 画布、庭院与五厅壳层（「去套娃」原则）

- **全屏活态庭院（默认态 `active_drawer == ""`）**：
  - 通铺 营地共享天气着色器绘制的昼夜天幕、远山松林、四季庭木、白壁瓦塀与节庆天象/院墙装饰（`camp_estate_backdrop.gd`），地平线严格锁定建筑基座 `art.floor_y()`，严禁建筑悬空。
  - 庭院中景呈现实景三建筑：**库房**、**主殿**（按 Lv 1–39 生成建筑、窗光与屋面天气遮罩）、**招贤馆**（含等比站立来访者）；前景左右分列 **商铺**（行商日自动点亮庆典旗彩）与 **茶亭**，配雪见石灯笼、石水钵、节庆 **节庆祈福** 道具、1–2 名闲暇串门队员（`CampCourtyardHeroes`，按天气/节庆/凯旋战利品切换问话，双击直达居所详情）与避开摊位的庭院巡游邻里（`CampCourtyardNeighbors`，已结缘伴侣优先现身迎候，悬停标星并伴暖朱地光）。
  - 左上角仅保留单行静谧名牌（`本阵 Lv 1`），天幕零多余浮钮；底部为通栏广缘实木檐廊（`VerandaDock`，`62px` 高），左侧暗杉木浅槽展示金币和木材的小时产出，数量不加正号，数量、图标和单位沿同一水平中线对齐；中段木牌静默汇总今日节庆 / 行商倒计时 / 伴侣名号（点击直达历书或行商工位）；右侧嵌入实体竹筒水漏（鹿威し）与倒计时，隐藏旧版冗余底栏按钮。
- **五厅统一顶栏导航（`RoomTopBar`）**：
  - 进入任意子厅后隐藏檐廊与窗口关闭钮，显示左右两组室内顶栏木牌。左侧由庭院和当前厅的操作组成，右侧访问库房、主殿、招贤馆、茶亭与商铺。再次点击当前厅可返回庭院。
  - 五处建筑牌匾只显示名称。节庆祈福器物仅在悬停时显示与邻里同款的姓名签。
- **单层物理壳层（「去套娃」原则）**：
  - **主殿「2× 实景议事堂 · 营造案台 + 出头木轴和纸扩建卷轴」（`CampMainHallStage` + `396px` 卷轴）**：560×350 离线 2× 像素实景（格栅书院窗穿透实时昼夜气候、`行灯` 暖光、杉木营造案台托起 5 档本阵缩尺建筑模型与靛青扩建蓝图，案台下嵌下阶营造里程碑木签，动态预告下次邻里入住与居所楼层解锁）；案台与床间内置 5 处可交互器物（左侧木制「炉火施策」令牌与 3 签内嵌架、`行灯` 点击火光微涨、案底蓝图卷筒点击翻蓝图、右侧朱肉印盒点击印圈微闪、床间青瓷瓶随四季呈现樱/竹/枫/梅插花并可点击落瓣，床间左上挂轴随本阵 5 档形态递进升级）；右侧卷轴直接绘制上下出头胡桃木圆轴、黄铜轴先与暖米和纸面（`#f4ecd9`），页眉以 `23px` 显示等级与扩建前后变化。规模格的图标、名称和数值共用纵向中轴，深墨色显示当前上限，暖金色显示本次扩建提高的前后上限。满境态点击 `前往远征` 自动滚动定位至推进上限所需的前沿关卡。页眉与印章直接落纸面，高度随内容自适应紧贴并垂直居中，严禁底部大片空纸。
  - **招贤「漆木折帖」（`332px` 宽） / 库房「库房账簿」（`328px` 宽）**：外层单幅深胡桃木裱板（`wood_drawer`），页眉与底栏按钮直接落木面，中段嵌单张暖米和纸页（`washi_inlay`），**禁止**在深木壳内再嵌套第二层深木盒。库房各扩建所需缺口货位右上角自动浮现克制的朱漆木印「扩建缺」，点击秘银货位提供直达锻造坊刻铭工位的 `去锻造坊 ›` 木签。
  - **茶亭「三进实景障子茶亭 + 底部素面漆木茶案」（`CampNeighborsStage` + `CampNeighborDossier`）**：取消顶梁切换按钮，改为左右实景障子拉门（凹刻青铜引手、悬停微开与 0.25s 合拉转场）与底部升起素面胡桃木漆案，顶栏在存在待办邻里时显示「寻访」木札可跨三进一键巡访；名刺底栏支持对已领 Lv 5 信物直接切换「佩带信物 / 已佩带」；约会折帖内嵌 3× `NEAREST` 实时立绘，成婚祝言呈现伴侣 3× 立绘、红金水引结纹与飘樱金箔粒子（严格遵循减少动态），详见 [营地邻里、活态小人与挚友信物](../gameplay/CAMP_NPCS.md)。
  - **商铺「第 5 实景商铺子厅」（`ShopPage`，`set_embedded_in_camp(true)`）**：复用本阵统一 `RoomTopBar`、障子转场与 `Esc`/`Q`/`E` 契约，顶沿双麻绳垂挂精简二字木额（`特惠 · 百货 · 寄售 · 行商`），算盘柜台后立 3× 整数倍 `NEAREST` 掌柜铃子并复用 `CampNpcQuickMenu` 漆木小茶托（顶栏嵌 `购−X% 售+X%` 角标、互动台词走头顶和纸气泡），详见 [行囊与商铺](bag-immersion.md)。

#### 主殿扩建卷轴

| 同类元素 | 页面规则 | 渲染入口 |
| --- | --- | --- |
| 小时产出 | 金币和木材依次排列，各组显示数值、资源图标和 `/时`，沿同一条水平中线对齐。扩建会改变产出时显示 `120 → 240`，其余情况只显示当前数值。 | [`_add_hall_income_rate()`](../../scripts/views/camp/camp_management_interiors.gd) |
| 资材 | 以资源图标和所需数量展示。数量不足时标红，悬停使用默认深漆浮注显示“还差 90 木材”这类差额提示。 | [`_present_costs()`](../../scripts/views/camp/camp_management_presenter.gd) |
| 规模 | 修习、席位、名额和职业均显示上限。未变化显示深墨色当前上限，有提升显示暖金色的前后上限，以箭头连接。每格的图标、名称和数值沿同一条水平中线对齐。 | [`_present_capacity()`](../../scripts/views/camp/camp_management_presenter.gd) |

验收时对照资材充足和不足两种状态，悬停缺材项检查差额与浮注样式。用同一张图对照上限有变化和无变化的格子，检查对齐并确认资材数量与规模数字的底部完整可见。

招贤折帖标题沿用角色正式名，副标题结合 `Glossary.job_name()` / 作战定位、角色绝技名（来自 `data/characters.json`）与旅团同职业已招人数展示（不再与标题重复，例如 `中距游斗  魔力倾泻  旅团未收录`）。顶栏提供循环「偏好」木札（`不限 / 缺材 / 六职业`），换批时由模型按当前偏好倾向抽取未解锁空槽；折帖高度随当前内容调整，换人或换批时原位更新三行天赋；招募成功后在招贤馆顶部短暂浮现静谧直达条 `去居所整备 ›`。

桌面营地条与离线「归营围炉」收成牌同步本阵状态：桌面营地条的活态小人同步接收伴侣与邻里待办状态（伴侣带暖朱桃心与悬停星标），并在存在集市或未领岁时祈福时轻亮营地微提示；离线收成牌的篝火庭院在主殿门前呈现迎候的伴侣立绘，底栏一行汇聚生效加成来源（伴侣守营、佩带信物、岁时节庆与当前炉火施策）。

### 1.2 字体、字号角色矩阵、字典与等级排版规范

本阵遵循 [字体规范](typography.md) 与 [术语表](../GLOSSARY.md) 的双轨字族与零硬编码规则，全页最小玩家可见字号锁定 **`≥ 11px`**（杜绝 `9px/10px` 模糊小字）：

| 场景 | 字体体系 | 字号范围 | 规范与约束 |
| --- | --- | --- | --- |
| 庭院营舍名、卷轴主标题、按钮印文、读数 | `DisplayLabel` / `HeadingLabel` / `SectionLabel`（Crimson Pro 580 + 方正FW筑紫A老明朝简D，`lnum=1`、`tnum=1`） | `14px–24px` | 数字等宽对齐；按钮文字由共享主题与 `CampCraftButtons` 内边距确保垂直光学居中。 |
| 区块小标、资材提示、货位产出率、顶栏木札、名刺注记 | `CaptionLabel` / `BodyLabel`（IBM Plex Sans 480 + 霞鹜文楷 Regular，`tnum=1`） | `11px–13px` | 全员 `≥ 11px`；库房账簿「营地加成」汇总值采用 `12px` 确保多项叠加仍严守 `328px` 宽度不撑爆。 |
| 玩家可见文案单源与字段间隔 | `data/copy/{camp_ui,npc_interactions,battle_ui,shop_bag_ui}.json` + `GameText.*` + `CopyFormat.meta/join_meta()` | — | `.gd` 脚本严禁硬编码玩家可见中文与私定空格（如 `"    ".join`）或中圆点 `·`；正式页名与资源名一律用 `[[term:...]]` 引用。 |

- **等级排版**：
  - **庭院题铭**：如 `本阵 Lv 6`。等级通过 `LevelBadge.apply_heading_style()` 沿用题名的字号、字色与阴影，Lv 前缀和数字同字号。题名使用术语词典中的正式页名「本阵」。题铭仅作展示，鼠标移入、移出或点击均无反馈，也无浮注。通过庭院实体主殿或快捷键 `W` 进入主殿。
  - **卷轴标题与里程碑木签**：主殿卷轴页眉用 `LevelBadge.set_transition()` 显示 `Lv 3 → 4`，前后等级数字共用 `23px` 字体和卷轴字色；达到等级上限时用 `set_level()` 显示单个等级；主殿案台下里程碑木签与茶亭名刺均通过 `CopyFormat.level()` + `UI.Typography.draw_text()` / `UI.set_copy()` 统一排版。
- **情谊数值隐藏红线**：本阵所有界面、浮签、账簿、茶亭名刺与伴侣结缘状态一律隐藏裸情谊/心动点数与门槛数值，改以诗意阶位（`微澜 / 倾心 / 眷恋 / 意定`）与实际生效加成表达。
- **图标注册与表面语义规范**：
  - 所有通用图标与子厅粉笔图标必须在 `assets/icons/` 对应目录登记并经 `python3 tools/icons/build_icon_index.py --rebuild-sizes` 生成七档（`12 / 14 / 16 / 18 / 20 / 22 / 24px`）索引，运行时只走 `UI.icon_rect()`、`UI.button_icon()` 或 `UIIcons.texture_at()`，并开启 `TEXTURE_FILTER_NEAREST`。
  - 浅和纸面（卷轴资材、账簿行、折帖产材）使用默认浅底表面；深胡桃木/墨漆底面（檐廊产出槽、库房货位木牌、招贤费用、主殿军令签、顶栏挂札）显式声明 `&"dark_color"` 或 `&"light"` 白色粉笔面，确保对比清晰。
- **室内顶栏**：左侧的庭院、账簿、名额、换批和邀约与右侧五厅入口共用悬挂木牌。上方是 `20 × 20` 白色粉笔图标（`camp/room_*`），下方是名称、动作或名额读数（`12px`），图标与文字之间留 `4px`。库房账簿浮窗与账簿挂签左对齐，在挂签下方留 `8px` 间距，浮窗高度随账簿内容自适应。
- **顶栏状态**：选中和悬停的高亮只留在木牌本体，挂绳和横梁保持原样。室内顶栏不显示消息点，庭院建筑牌同样只展示名称。
- **换批与邀约**平时只显示动作名。鼠标悬停时，下方一行文字在原位快速淡换。换批显示“免费”或金额和金币图标，邀约显示剩余数量。移开后恢复动作名，开启减少动态效果时立即切换。
- **下阶蓝图**：画板左上显示「下阶蓝图」，右上显示「1:100」，展开时与主殿 2× 实景营造案台严格居中叠合且不遮挡底部里程碑木签。

### 1.3 核心色板与像素边距基准

| 维度 | 规范值 | 说明 |
| --- | --- | --- |
| 暖米和纸 / 凹刻竹槽 / 深胡桃木 | `#f4ecd9` / `#ebe0ca` / `#3b291c` | 暖底深墨（`#34291f`）、次墨（`#5e4e3d`）、暖金（`#8d5424`）、朱印警戒（`#b03f2c`） |
| 主殿卷轴内边距与分组节奏 | 左/右和纸内留白 **`14px`**（`content_margin_left/right = 28`），上表装下 **`12px`**（`top = 31`），组内标题→内容 **`5px`**，组间（资材/满境→规模）**`12px`** | 保证视觉分组明确、左右严格居中 |
| 主殿底部印章对齐与尺幅 | 印章上方 **`18px`**、可视底边至下表装带 **`18px`**（误差 `≤ 2px`）；`扩建` **`152 × 40`**，`前往远征` **`168 × 40`**；禁用态与可用态共用纵向基线（零 `1px` 抖动） | 常态、缺材首开、满境态与蓝图态均严格等距且无底部空纸 |
| 招贤折帖底部水引印 | 顶距和纸底边 **`13px`**、底距胡桃木底边 **`13px`**（`ActionLedge` `top=5, bottom=1`），尺幅 **`188 × 40`** | 费用放在印面上方并与印面左缘对齐，按钮只居中显示 `招募`。金币足够时用常态墨色，不足时数字标红，悬停显示确切差额。满员时只显示 `去扩建 ›` |
| 主殿资材项 | 资源图标和所需数量在至少 `22px` 高的行内垂直居中。库存不足时数量标红，悬停显示缺口 | 点击直达库房并聚焦对应货架 |
| 秘银满仓与招贤新产微标 | 秘银 `已凝满` 用静谧星冰蓝（`#9fd8f5`）；招贤未投产材料在产出条右端浮出无框朱墨小字 **`新产`**（`#9e4232`） | 已有产出时不加任何冗余缀字 |

### 1.4 专属像素器物按钮谱系（`CampCraftButtons`）

本阵所有专属按钮与印章统一由 `scripts/views/camp/halls/camp_craft_buttons.gd` 以 `2px` 阶梯像素轮廓、顶沿方向高光、底部投落 AO 与无外描边材质绘制，每个控件仅保留**一种器物语义**（不叠画多余图标）：

| 样式名（`camp_button_kind`） | 静态入口 | 器物意象与用途 |
| --- | --- | --- |
| `hanko_seal` | `style_hanko_seal(btn)` | 主殿手雕朱文落款印（`扩建`）；缺材态自动转为「未蘸印泥」干压凹印 |
| `expedition_edict` | `style_expedition_edict(btn)` | 主殿满境/封顶态墨印军令签（`前往远征` / `查看远征`） |
| `teahouse_seal` | `style_teahouse_seal(btn)` | 招贤折帖居中朱印与极细红金水引丝线 |
| `wood_redirect` | `style_wood_redirect(btn)` | 招贤满编态右削杉木引流牌（`去扩建 ›`） |
| `room_charm` | `style_room_charm(btn, active)` | 左右室内顶栏共用。木牌最小 `54 × 51`，上方放 `20 × 20` 白色粉笔图标，下方放居中文字，文字较长时木牌加宽。共用 `draw_eave_rail()` 横梁。 |
| `eave_tag` | `style_eave_tag(btn, active)` | 商铺 / 锻造坊顶沿双麻绳悬木工位札（`特惠 / 百货 / 寄售 / 行商` 等） |



| `blueprint_scroll` | `style_blueprint_tag(btn, active)` | 主殿石阶下迷你靛青蓝图卷轴（`蓝图` ↔ 暖灯 `当前`） |
| `tea_poke_tag` / `gift_furoshiki` / `moment_ema` / `codex_booklet` / `play_bamboo` / `favor_slip` / `tea_gather_tag` | 对应 `style_*` 入口 | 茶亭邻里茶札专属器物（寒暄木签、风吕敷礼帖、五角绘马、线装图鉴小册、竹制小游、托付便签、茶会集札） |
| Quiet Close | `style_quiet_close(btn)` | 无底框静谧关闭钮 `×`（用于账簿、折帖、茶札） |

---

## 2. 空间演化、交互契约与性能守则

### 2.1 五档建筑演化与环境联动

- **5 档联动建筑**：`ProceduralBuildings.stage_tier(level)` 将本阵 Lv 1–39 映射至 5 档形态（草创营舍 → 瓦舍本阵 → 旅团居馆 → 山城本阵 → 天守本阵），庭院三建筑、库房梁柱与招贤馆内饰同步升级；最高档自动隐藏主殿 `蓝图` 切换钮。
- **室内窗景**。招贤馆、库房、茶亭各进、商铺、锻造坊与居所各层通过同一组营地天空和空气绘制函数呈现窗外天气。季节决定树冠和远景植被，窗框、格栅和陈设遮挡室外降水。云量、雾、风暴及日月位置同时改变室内采光。图鉴人物舞台的纸窗透出柔化的天光，设置桌面的窗光也跟随日月方向和天气明暗。
- **昼夜 / 四季 / 天气 / 节庆穿透**：庭院天空、空气和地面复用营地的对应着色器，读取同一组全局天气参数。`set_environment(...)` 与 `set_occasion(fest, ev, term_decor)` 将实时光照、风速、雨雪雷暴、月相与节日装饰（花火、天灯、纸鸢、圣诞松等）同步下发至庭院天幕、建筑窗光与屋面遮罩、库房、招贤馆与茶亭；深夜宵禁时库房先于主殿熄灯。

### 2.2 完整交互、跨厅静默直达与快捷键契约

| 所在视图 | 入口 / 按键 | 预期行为 |
| --- | --- | --- |
| **全局（本阵内）** | `Esc` / 鼠标右键 | 上下文逐层退回：中断转场 → 庭院内收起迎新帖/邻里小茶托/串门队员气泡 → 室内收起账簿/折帖/茶案/铃子小茶托/商铺工位 → 返回庭院 → 交回 `GameView` 关闭管理窗口；窗口隐藏时严格拦截全部键盘快捷键 |
| **庭院（`""`）** | `Q` / `W` / `Enter` / `E` | 空间直达：`Q` → 左库房，`W` / `Enter` → 中主殿，`E` → 右招贤 |
| **庭院（`""`）** | 左上题铭（如 `本阵 Lv 6`） | 展示本阵名与等级 |
| **庭院（`""`）** | 檐廊左侧产出槽 / 右侧竹筒水漏 | 产出槽点击直达库房；水漏点击触发溅水光波与木击微音效 |
| **庭院（`""`）** | 五处建筑木牌 / 节庆祈福 / 闲暇队员 / 石灯笼 / 石水钵 | 建筑用木牌引导，点击入厅；节庆祈福首次点击领奖并满院庆典；点击串门队员显示邻里同款问话气泡，姓名签只显示姓名；石灯笼与石水钵支持静默点击彩蛋 |
| **五厅室内** | `Q` / `E` | 顺次在 **`库房 ↔ 主殿 ↔ 招贤 ↔ 茶亭 ↔ 商铺`** 五厅间循环滑切（障子门方向与空间方位一致） |
| **五厅室内** | 右上当前激活木雕挂札 | 再次点击当前已激活的厅图标挂札，顺滑返回庭院 |
| **主殿（`expansion`）** | `Tab` / 点击主殿建筑或蓝图画板 | 在实景与下阶靛青扩建蓝图间切换（`Enter` 扩建成功后若处于蓝图态自动切回实景观赏庆祝） |
| **主殿（`expansion`）** | `Enter` / 点击 `扩建` | 执行一次扩建，更新卷轴等级并播放屋顶星芒与卷轴「扩建」朱印 |
| **主殿（`expansion`）** | 点击资材项（金币/木材/铁锭） | 直达库房并聚焦、晃动对应货架 |
| **主殿（`expansion`）** | 点击 `名额` 宫格 | 当存在空位且招贤馆有待招人选时，悬停暖亮并点击直达招贤馆 |
| **主殿（`expansion`）** | 点击空白天空/地面 | 平滑退回庭院 |
| **库房（`store`）** | `Tab` / 点击 `账簿` | 开关「库房账簿」浮窗（显示离线时长与入库数量，无离线收益时显示当前入库效率（不加正号）与营地加成摘要；底栏提供 `行囊 ›`、`去熔炉 ›` 及行商日 `商队特供 ›` 直达） |
| **库房（`store`）** | 悬停 / 点击有存货货位或底部木牌 | 货龛与木牌同步暖亮一度；点击播对应材质音效、轻晃货架，并在木牌下浮出紧凑直达木签（材料：`去熔炉 ›` / `去寄售 ›`；金币：`去商铺 ›`），`Esc` 优先收起木签 |
| **库房（`store`）** | 悬停 / 点击未投产空货位 | 底部木牌 `—` 转为暖金 `去招贤 ›`；点击直达招贤馆 |
| **库房（`store`）** | 点击运货推车 / 左侧库房门洞 | 推车触发轻晃木音；点击门洞返回庭院 |
| **招贤（`visitors`）** | 点击站立来客 / 再次点击已选人 / 空白 | 单击播原地互动动作并滑出「漆木折帖」；二次点同人或点空白收起折帖 |
| **招贤（`visitors`）** | `←`/`→`、`A`/`D` 或折帖上滚动滚轮 | 顺畅轮切待招来客（滚轮不触发页面滚动） |
| **招贤（`visitors`）** | `R` / `Enter` | `R` 触发换批（播暖帘轻摆与天赋变动暖金闪光；无人时自动隐藏 `换批`）；`Enter` 在可招态执行招募 |
| **招贤（`visitors`）** | 点击折帖 `产出 · XX` 条 | 悬停查看实时库存与时产；点击直达库房并聚焦该材料货架 |
| **招贤（`visitors`）** | 满编时点击顶部 `4/4 ›` 或底栏 `去扩建 ›` | 直达主殿准备扩建 |
| **招贤（`visitors`）** | 点击左侧蓝染暖帘门洞 | 直接退回庭院 |
| **茶亭（`neighbors`）** | 点击左右可推障子门 / 空白处滚轮 / `A`/`D`、`←`/`→` | 触发 **0.25s 实景木格障子合拉转场**，在线性三进茶亭（`前廊茶席 ↔ 花庭别苑 ↔ 坊肆檐廊`）间切换；点击邻里角色升起底部素面漆木茶案，二次点同人或 `Esc` 先收茶案、再回庭院 |
| **茶亭（`neighbors`）** | 茶案物理器物（寒暄/雅玩/赠礼/托付/小酌/技艺/风声/御守/礼匣/绘马/`邻里卷`）与左下炭炉铁瓶 | 悬停付费器物仅浮出极简代价签，点击分别触发 `npc_interact_requested` 或 `npc_codex_requested` |
| **商铺（`shop`）** | 点击工位 / `←`/`→`、`A`/`D` / 点击掌柜铃子 | 展开/轮切 `特惠 · 百货 · 寄售 · 行商` 宽幅拟物工位；点击柜台后 3× 清晰铃子弹出复用 `CampNpcQuickMenu`（带 `购−X% 售+X%` 角标、商铺专属 `对账品茗` 与头顶气泡） |

### 2.3 减少动态与节能静默规则

- **减少动态（`set_motion_enabled(false)`）**：跳过障子门转场、镜头缩放与抽屉滑入补间，停止天幕飘云、炊烟、水漏动画、库房推车巡游与站立角色待机循环，保留全部状态反馈与静态光影层次。
- **隐藏窗口与离页静默**：`CampPage._input()` 首行校验 `is_visible_in_tree()` 与 `get_window().visible`；全幅室内打开时自动隐藏并暂停庭院 `backdrop`；窗口不可见时自动收敛正在进行的转场补间，不产生后台空转。

---

## 3. 模块架构与对外接口清单

### 3.1 MVC 职责与数据流

```mermaid
flowchart LR
    Model["GameModel\nsnapshot() / execute() / progress()"] -->|不可变快照副本| GV["GameView\n_refresh_camp / _refresh_lobby / _refresh_materials"]
    GV -->|present / present_materials / set_environment| CP["CampPage\n(camp_management.gd)"]
    CP --> CB["CampCraftButtons\n(18类器物按钮/印章)"]
    CP --> OA["CampOverviewArt + CampEstateBackdrop\n(庭院三建筑 / 蓝图 / 商铺 / 节庆祈福 / 天幕)"]
    CP --> CH["CampCourtyardHeroes\n(1-2名闲暇串门队员 + 问话气泡)"]
    CP --> SS["CampStorehouseStage + BayContainer\n(库房 8 货格 / 战利品推车 / 账簿)"]
    CP --> TS["RecruitTeahouseStage + CampRecruitDossier\n(全景招贤馆 / 漆木折帖)"]
    CP --> NP["CampNpcPanel + CampNeighborDossier\n(三进茶亭 / 漆木茶札)"]
    CP --> SP["ShopPage (商铺第5子厅)\n(特惠 / 百货 / 寄售 / 行商)"]
    CP -->|recruit / npc / ritual / almanac / forge_smelt / sound| GV
    SP -->|shop_action / bag / npc / sound| GV
    GV -->|action_requested: camp / lobby / recruit / npc_interact / camp_caravan_buy / camp_festival_ritual| GC["GameController\nperform() + 写盘"]
    GC --> Model
```

- **视图只读边界**：本阵全部视图脚本均不持有 `GameModel` 引用、不直接扣费或读写存档；所有经济、招募、换批与邻里互动经 `GameController.perform()` 重新校验并执行，页面收到新快照后刷新，控制器合并待写进度。启动、读档、切厅、翻蓝图与查阅折帖绝不自动触发战斗。

### 3.2 统一契约 `CampContract` 与 `CampPage`（`scripts/contracts/camp_contract.gd`、`scripts/views/camp/camp_management.gd`）

- **`CampContract` 单源常量与辅助**：
  - `VALID_ROOMS` 与 `ROOM_ORDER` 定义五厅空间序（`store(0) ↔ expansion(1) ↔ visitors(2) ↔ neighbors(3) ↔ shop(4)`），由 `CampPage`、`CampManagementPresenter` 与 `CampRoomTransitions` 唯一引用；`room_index(room)` 与 `step_room(current, dir)` 统一方向判别与循环切厅。
  - `INTERIOR_STAGE_METHODS := ["set_environment", "set_motion_enabled", "clear_hover_state", "reset_session"]` 规定所有本阵全幅子舞台的统一生命周期协议。
  - `VALID_SOUNDS` 登记全部本阵程序化拟音键（含 `"water"` 与 12 项器物接触音）。

| 类型 | 签名 | 说明 |
| --- | --- | --- |
| 常量 | `ROOM_ORDER := CampContract.ROOM_ORDER`、`MAIN_HALL_DRAWER_W := 396.0`、`RECRUIT_DRAWER_W := 332.0` | 五厅空间序与主殿卷轴/招贤折帖标准宽度 |
| 信号 | `recruit_requested(hero_id: String)` | 招贤折帖点击招募主印发出 |
| 信号 | `inspect_requested(hero_id: String)` | 庭院双击串门队员或招贤成功后点击 `去居所整备 ›` 跳转居所详情 |
| 信号 | `npc_interact_requested(npc_id: String, verb: String)` | 邻里茶亭/全建筑互动请求（`greet / play / gift / favor / toast / lesson / rumor / charm / keepsake / wake / date_open / marry / spouse_gift / divorce / bag_gift:* / moment:* / venue:* / birthday / story_open / all@tea_party / all@dilemma:*`） |
| 信号 | `npc_codex_requested(npc_id: String)`、`keepsake_toggle_requested(keepsake_id: String)` | 邻里茶札点击「邻里卷 ›」跳转图鉴，或点击名刺底栏直接佩卸已领 Lv 5 信物（`bag_equip_keepsake`） |
| 信号 | `festival_ritual_requested(occasion_id: String)`、`camp_decree_requested(decree_id: String)` | 庭院节庆祈福道具首次点击发出（领奖 + 满院粒子庆典）；主殿「炉火施策」三签架免费切换营地方针（`harvest / martial / talent`） |
| 信号 | `forge_smelt_requested(mat_id)`、`frontier_expedition_requested(region_index: int)`、`bag_requested`、`almanac_requested` | 库房聚焦条/货格浮签/账簿直达锻造坊熔炉与行囊、主殿满境定位并跳转远征前沿地域、檐廊中段木牌直达历书 |
| 信号 | `sound_requested(kind: String)` | 请求 `UiAudio.play_camp()` 播放程序化微音效（严格遵守 `CampContract.VALID_SOUNDS`） |
| 绑定 | `set_character_library(source: RefCounted)`、`bind_backdrop(node: Control)`、`bind_window_chrome(close_btn: Control)`、`bind_shop_panel(panel: Control)` | 注入角色动画库、院落天幕、窗口关闭钮与商铺子厅实例 |
| 呈现 | `present(snapshot: Dictionary)`、`present_materials(snapshot: Dictionary)`、`present_courtyard_visitors(rows: Array)`、`update_progress(progress: Dictionary)`、`set_offline_reward(reward: Dictionary)` | 驱动庭院（含檐廊中枢轻签 `VerandaHubChips` 与门前灯火微光）、主殿实景与卷轴（含五阶演化刻度尺 `HallTierBar` 与炉火施策架）、库房 8 货格（含顶梁聚焦熔炉条 `StoreFocusBar`、货格浮签与统一时产账簿）、招贤馆（含榻榻米朱墨「新」印、偏好轻签与顶梁三态轻筛选 `TeahouseFilterBar`）、茶亭（含顶梁暗木三进签条、寻访直达与常驻青瓷茶兴珠）、水漏进度、离线账簿与商铺 |
| 环境 | `set_environment(daylight, season, mist, wind, minute, weather_id, rain, snow, snow_depth, wetness, storm, moon_phase, phenomena, celestial, frost)`、`set_npc_env_context(daylight, env, season)`、`set_occasion(fest, ev, term_decor)`、`set_motion_enabled(enabled: bool)` | 同步全局昼夜四季气候、天气/节庆 NPC 上下文（`set_occasion` 合并写入不抹除天气键，含嵌入商铺）、节日装饰与动态效果开关 |
| 导航与公开状态 | `open_drawer(tab: String, instant := false)`、`toggle_drawer(tab: String)`、`open_neighbor(npc_id: String, instant := true)`、`open_date_for(npc_id: String)`、`open_shop_station(station := "", instant := false)`、`active_room() -> String`、`has_main_hall_interior() -> bool`、`handle_escape() -> bool`、`is_drawer_open() -> bool`、`is_full_interior_open() -> bool` | 庭院与五厅间切换（支持障子门转场队列与瞬切）、逐层返回与只读状态查询 |
| 子厅操作与重置 | `open_main_hall_blueprint(active: bool)`、`is_main_hall_blueprint_active() -> bool`、`set_ledger_open(open: bool)`、`close_store_bay_slip()`、`is_store_bay_slip_open() -> bool`、`select_candidate(hero_id: String, animate := true)`、`set_recruit_drawer_open(open: bool, animate := true)`、`step_teahouse_candidate(dir: int) -> bool`、`apply_npc_feedback(result: Dictionary)`、`reset_session()` | 统一子厅控制 API、键盘轮切来客、邻里互动反馈播报与跨存档全子舞台会话清理 |

### 3.3 庭院舞台与天幕子模块

| 模块 | 对外方法 / 属性 | 说明 |
| --- | --- | --- |
| `CampOverviewArt`（`camp_overview_art.gd`） | `set_level(lvl)`、`set_preview_level(lvl)`、`set_environment(...)`、`set_hub_state(hub)`、`set_ambient_lantern_hints(hints)`、`set_hovered_prop(prop)`、`set_motion_enabled(enabled)`、`trigger_upgrade_celebration()`、`trigger_ritual_celebration(oc_id)`、`stage_name() -> String`、`floor_y() -> float`、`center_x() -> float`、`house_rect() / depot_rect() / recruit_rect() / neighbors_rect() / shop_stall_rect() / ritual_prop_rect() / blueprint_mat_rect() / stone_lantern_rects() / tsukubai_rect()`、`hit_courtyard_prop(pos)`、`trigger_courtyard_prop(prop)` | 庭院实景三建筑 + 茶亭 + 商铺（行商日自动挂庆典旗彩）+ 门前提灯待办暖光 + 按需节庆祈福（右前景）+ 靛青蓝图画板渲染、建筑基座基准与环境彩蛋命中 |
| `CampCourtyardHeroes`（`camp_courtyard_heroes.gd`） | `set_character_library(source)`、`set_motion_enabled(enabled)`、`set_floor_y(fy)`、`present(entries)`、`handle_motion(pos)`、`handle_click(pos)`、`handle_escape()`、`dismiss_bubble()` | 展示 1–2 名闲暇已招募队员在庭院砾石通道串门，点击弹出邻里同款问话气泡 |
| `CampEstateBackdrop`（`camp_estate_backdrop.gd`） | `set_environment(...)`、`set_occasion(fest, ev, term_decor)`、`set_horizon(y: float)`、`set_motion_enabled(enabled)` | 通铺像素天幕、四季松林围墙与节庆装饰，地平线与 `art.floor_y()` 严丝合缝 |

### 3.4 五间全幅室内子模块（均实现 `CampContract.INTERIOR_STAGE_METHODS`）

| 模块 | 信号 | 对外方法 |
| --- | --- | --- |
| `CampMainHallStage`（`camp_main_hall_stage.gd`） | `blueprint_roll_clicked`、`decree_requested(decree_id)`、`sound_requested(kind)` | `present(snapshot)`、`set_environment(daylight, season, lvl)`、`set_blueprint_active(active)`、`is_blueprint_active() -> bool`、`trigger_upgrade_flash()`、`handle_hover(pos)`、`handle_click(pos)`、`handle_escape() -> bool`、`prop_rect(id)`、`decree_slip_rect(idx)`、`is_decree_rack_open()`、`active_decree_id()`、`set_motion_enabled(enabled)`、`clear_hover_state()`、`reset_session()`、`milestone_text() -> String` |
| `CampStorehouseStage`（`camp_storehouse_stage.gd`） | `shelf_selected(res_id)`、`empty_clicked`、`bay_hovered(res_id)`、`cart_interacted`、`doorway_exit_requested` | `present(snapshot)`、`update_progress(frac)`、`set_environment(daylight, season, lvl)`、`set_motion_enabled(enabled)`、`set_focused_resource(res_id)`、`trigger_delivery_popup(res_id, amount)`、`trigger_expedition_spoils(spoils)`、`jostle_bay(res_id)`、`jostle_cart()`、`clear_hover_state()`、`reset_session()`、`bay_rect(res_id) / plaque_rect(res_id) / doorway_rect() / handcart_rect() / is_bay_inactive(res_id) / is_bay_shortage(res_id)` |
| `ShopPage`（`shop_page.gd`，嵌入为商铺第 5 子厅） | `shop_action_requested(act, payload)`、`bag_requested`、`npc_interact_requested(npc_id, verb)`、`npc_codex_requested(npc_id)`、`sound_requested(kind)` | `set_embedded_in_camp(embedded)`、`present(snapshot)`、`open_station(key)`（`daily / staples / sell / caravan`）、`close_drawer()`、`step_station(dir)`、`handle_escape()`、`has_caravan_station()`、`set_environment(...)`、`set_npc_environment(dl, env, season)`、`set_motion_enabled(enabled)`、`reset_session()`、`apply_npc_feedback(result)` |
| `RecruitTeahouseStage`（`recruit_teahouse_stage.gd`） | `candidate_clicked(hero_id)`、`empty_clicked`、`prop_interacted(kind)`、`doorway_exit_requested` | `set_character_library(source)`、`present_candidates(snapshot, selected)`、`set_filter_mode(mode)`、`filtered_candidates()`、`filter_counts()`、`set_selected_candidate(hero_id, trigger_reaction)`、`set_drawer_transition(t, width, is_open)`、`set_environment(daylight, season, lvl)`、`set_motion_enabled(enabled)`、`play_recruit_celebration(hero_id, name)`、`play_refresh_sway()`、`clear_hover_state()`、`reset_session()`、`candidate_hit_rect(hero_id) / candidate_count() / doorway_rect() / has_active_celebration()` |
| `CampRecruitDossier`（`camp_recruit_dossier.gd`） | `recruit_requested(hero_id)`、`expansion_requested`、`material_requested(res_id)`、`cycle_requested(dir)`、`close_requested` | `set_character_library(source)`、`set_motion_enabled(enabled)`、`present_candidate(snapshot, hero_id)`、`is_full_redirect() -> bool` |
| `CampNpcPanel`（`camp_npc_panel.gd`） | `interact_requested(npc_id, verb)`、`keepsake_toggle_requested(ks_id)`、`codex_jump_requested(npc_id)`、`sound_requested(kind)` | `present(snapshot)`、`set_environment(daylight, env, season)`、`set_motion_enabled(enabled)`、`select_npc(npc_id, animate)`、`set_dossier_open(open, animate)`、`step_neighbor(dir) -> bool`、`attention_neighbor_ids() -> Array[String]`、`jump_next_attention() -> bool`、`handle_escape() -> bool`、`clear_hover_state()`、`reset_session()`、`apply_interaction_feedback(result)` |
| `CampNeighborDossier`（`camp_neighbor_dossier.gd`） | `interact_requested(npc_id, verb)`、`keepsake_toggle_requested(ks_id)`、`codex_jump_requested(npc_id)`、`cycle_requested(dir)`、`close_requested` | `present_neighbor(snapshot, npc_id, env)` |

### 3.5 本阵消费的只读快照结构

- **`snapshot.camp`**：`{level, period, gold_per_tick, wood_per_tick, next_gold_per_tick, next_wood_per_tick, next_level_cap, upgrade: {gold, wood, iron}, action: {ok, reason, cost}}`，配合顶层 `camp_cap`、`camp_at_cap`、`camp_at_maximum`、`camp_frontier`。
- **`snapshot.material_rows` / `metals` / `metal_cap` / `metal_remaining`**：驱动库房 7 个材料/秘银货位（外加金币匣构成 8 货格）与招贤「新产」微标判定。
- **`snapshot.lobby` & `snapshot.members[id]`**：驱动庭院来访者、茶寮站位（最多 10 槽，双排无重叠）与漆木折帖（含 `stats`、`talent`、`material`、`material_name`、`actions.recruit`）。
- **`snapshot.camp_npcs`**：驱动 `CampNpcPanel` 邻里情谊、五印结缘、风吕敷每日心愿与天时绘马。
- **`snapshot.camp_hub`**：驱动本阵跨系统中枢（`CampContract.validate_hub_snapshot()` 校验）：`caravan_active / caravan_next_days / caravan_offers / caravan_bought`、`ritual_active / ritual_claimed / ritual_id / ritual_title / ritual_verb / ritual_flavor / ritual_reward_text / ritual_action`、`occasion_name / blessing_title / blessing_short`、`idle_heroes` 与 `last_spoils_seq / last_spoils`。
- **`progress()`**：`{fraction: float, remaining: float}`，同步庭院竹筒水漏水位与库房推车入库节拍。

---

## 4. 素材、隔离预览与回归验收

- **像素素材与着色器**：
  - 室内资产：`assets/camp/main_hall/main_hall_interior.png`、`assets/camp/storehouse/` 与 `assets/camp/teahouse/`（`storehouse_interior.png`、`storehouse_goods_atlas.png`、`storehouse_handcart.png`、`teahouse_interior.png` 等），生成器位于 `tools/ui/generators/generate_camp_main_hall_art.py` 与 `tools/ui/generators/generate_camp_interior_art.py`。
  - 着色器：`assets/camp/shaders/{camp_backdrop,camp_overview}.gdshader`、`assets/camp/main_hall/main_hall_interior.gdshader`、`assets/camp/storehouse/storehouse_interior.gdshader` 与 `assets/camp/teahouse/{recruit_teahouse,teahouse_actor_light}.gdshader`。
- **隔离预览（不读写玩家存档，输出至 `.local/artifacts/camp-management/`）**：

```sh
Godot --path . --script tools/ui/previews/preview_camp_management.gd -- --smoke-test
```

- **本阵专项自动化回归、规范门禁与素材布局校验**：

```sh
python3 tools/check_glossary.py --docs
python3 tools/check_tooltip_policy.py
python3 tools/check_asset_layout.py
git diff --check
Godot --headless --path . --script tests/ui/camp/test_camp_management_ui.gd
```

- **实机全状态验收清单（隔离存档，`1120 × 700`）**：
  1. 庭院：檐廊产出槽无正号对齐、中段节庆/行商/伴侣木牌可点击直达历书或商铺、伴侣优先现身且小茶托 4–6 器物不溢出、串门队员双击直达居所。
  2. 主殿：2× 像素议事堂窗景与行灯暖光通透、实景与 `蓝图` 态均不遮挡底部动态里程碑木签、常态/缺材/满境三态卷轴印章严格居中、满境点 `前往远征` 聚焦前沿关卡。
  3. 库房：邻里巡游通道完全高于前景手推车轨、点击有存货货架浮出 `去熔炉 › / 去寄售 ›` 木签（点击空地或首按 `Esc` 收起）、账簿无正号时产且「营地加成」行在 `328px` 内不撑宽。
  4. 招贤馆：双排来客清离茶釜火塘与左右矮茶几、3 名巡游邻里自然落座茶几旁与前廊、折帖副标题展示作战定位与同职业已招人数、招募后短暂浮现 `去居所整备 ›`。
  5. 茶亭与历书：茶亭着色器光影与新年祈福绳无错位、伴侣名刺所有文字 `≥ 11px` 且隐藏裸心动数值、仅伴侣显示二次确认 `解缘`；历书今日行商/节庆日显示直达本阵入口。
