<!-- doc-meta: kind=changelog status=historical -->
# 版本说明

本页列出近期交付与历史记录入口。运行方式见 [启动与导出](../../docs/development/README.md#启动与导出)，当前规则见 [玩法文档](../../docs/gameplay/README.md)，目录导航见 [文档首页](../../docs/README.md)。历史验收数字与截图只代表记录当时的版本。

## 2026-11-29 开发交接

关卡验证与游戏加载共用解析器，共享波次保存增加依赖冲突检查。物品效果和进度指标成为可复用配置。角色及邻里资料、锻件名称与说明归入源记录，公共词条与淘汰词由 JSON 维护。最新开发流程以 [AGENTS.md](../../AGENTS.md) 与[内容注册指南](../../docs/development/content-registration.md)为准。

## 2026-11-28 主分支交接

### 本次交付

- **文案与术语**。管理界面、操作反馈、NPC 对白和交互模板按用途放进 `data/copy/` 等内容表，脚本负责选句、填参和显示。统一了修习、强化、研习等动作，精简了远征编队、行囊、商铺、锻造坊与离线结算的提示。并列信息统一用 `U+2004`，现有界面字体在 8–12 px 下至少留 3 个画布像素。[术语词典与文案规范](../../docs/development/glossary.md)
- **网页内容编辑器**。可查找、编辑和验证远征关卡及美术配置、人物、魔物、物品、功绩阁、图鉴、术语、NPC 和共用对白。运行 `python3 tools/content_editor/server.py`，先查看差异，再写入当前工作树。新增图标、演示视频或进一步的内容完善可导出 Markdown 模型任务书，内含条目 ID、源文件及可复用脚本的路径。[内容注册与编辑器指南](../../docs/development/content-registration.md)
- **界面与音频**。费用和奖励复用资材图标，提示优先放在正文、结算栏或操作反馈。行囊精简了顶栏，快捷寄售的金币图标跟在金额后。同步纳入居所天赋刻度与资材不足提示、刀铭费用和不足提示尺寸的修复，移除独立操作指南弹窗。营地配乐、地点主题和战斗反馈走程序化音频。[界面设计规范](../../docs/UI/design-principles.md) · [游戏音频](../../docs/development/audio.md)
- **集成基线**。主分支包含本阵、双队远征、行囊商铺、锻造坊、历书、功绩阁和六卷图鉴的现行实现，以及素材归档、存档 v15 和 macOS 启动前的 Godot 导入。[玩法文档](../../docs/gameplay/README.md) · [启动与导出](../../docs/development/README.md#启动与导出)

### 后续维护

- 固定术语用 `[[term:…]]` 引用词典，费用和奖励用 `[[icon:…]]` 接现有图标，保留数字和名称的占位符。动态并列文案用 `CopyFormat.meta()` 或 `join_meta()`。玩家只能看到情谊阶位和回应，具体点数、变化量与升阶所需点数留在内部。[术语词典与文案规范](../../docs/development/glossary.md)
- 悬停默认关闭。现有例外包括资材不足、邻里互动及商铺和锻造坊的舞台浮签。新内容通过稳定 ID 关联，当时的角色表流程已在后续迁移中更新，现行来源见内容注册指南。移动素材时同步检查清单、UID 和生成脚本。[悬停提示规范](../../docs/UI/design-principles.md#tooltip-悬停提示) · [内容注册指南](../../docs/development/content-registration.md) · [素材规范](../../docs/animation/assets.md)
- 接手时先从远程 `main` 快进本地基线，再开独立工作树。已有分支先比较提交和未提交差异，共同改过的文件做三路合并。提交前运行 `python3 tools/check_glossary.py --docs`、`git diff --check` 和日常 QA，合并或重大改动前运行 `python3 tools/run_qa.py --full`。界面改动用隔离存档复核 1120 × 700 实机画面。[协作约定](../../AGENTS.md) · [检查与验收](../../docs/development/testing.md)

## 2026-11-28 · 页面边界、配置加载、存档与诊断

- 各页声明快照分域依赖并负责刷新、环境应用和会话复位。`PageRegistry` 统一调度，`GameView` 继续协调窗口和跨页跳转。快照分域复用，隐藏页打开时按版本补刷。[工程规范](../../docs/development/engineering-standards.md)
- 邻里、商铺、营地与成长经济、锻造坊、远征内容表已接入 JSON 和启动校验。关卡 ID、候选顺序、配方和奖励随现行数据发布。[工程目录](../../docs/development/project-structure.md)
- 存档仍采用 v15。存储核负责原子读写及备份，域校验与历史迁移分开维护。普通进度合并写盘。运行时日志记录版本保护、备份回退、保存失败阶段与战果，开发者可通过现有接口导出诊断包。[存档接口](../../docs/development/api/integration.md#存档)
- 本次页面边界变更在 macOS 完成全量 QA（14/14，主回归 3,252 项零失败）。操作与存档对照覆盖招募、扩建、换装、导入和恢复备份。额外界面套件的 5 项失败在改动前后均可复现，主回归退出仍报告已有的 Godot 资源释放警告。[检查与验收](../../docs/development/testing.md)

## 2026-11-27～11-28（玩法与界面集成记录）· 行囊商铺、锻造坊、双队远征、36 位邻里、62 项功绩、图鉴 7.0 与存档 v15

这份集成记录涵盖行囊与商铺、锻造坊、双队并行远征、36 位营地邻里、62 项功绩、图鉴 7.0 六卷与全场景和风 UI 重构。

- **行囊（快捷键 `B`）与商铺（快捷键 `0`）正式上线**：
  - 新增统一物品与交易模型 `scripts/models/workshop/bag_shop.gd`、和风桐木百宝匣行囊（`bag_page.tscn` / `bag_page.gd`）与 `560×350` 和风商铺室内商铺（`shop_page.tscn` / `shop_page.gd` / `shop_stage.gd`），配套 46 枚 `32×32` 像素物品图集（`item_icons_atlas.png` / `item_icons.gd`）与新增通用导航图标；涵盖 8 种资材、28 款实体器物（12 款消耗补给、6 款邻里礼盒、10 款风雅与四时珍玩）、刀铭与战备药油，设今日特惠摊 / 常备百货架 / 寄售柜台 / 行商特惠摊四大拟物工位，由商铺掌柜的情谊提供最高购价 −15% / 售出 +15% 且严守零套利与禁售秘银边界。详见 [行囊与商铺](../../docs/UI/README.md#行囊) 与 [现行养成与经济规则](../../docs/gameplay/GROWTH_RULES.md)。
- **锻造坊正式开放（第 9 页 / 快捷键 `9`）**：
  - 正式打通营地「锻造坊」建筑入口（`scenes/ui/pages/forge_page.tscn`、`scripts/contracts/forge_contract.gd`、`scripts/models/workshop/forge_workshop.gd`、`scripts/views/forge/forge_{page,workshop_stage,interior_art,craft_buttons}.gd`），在 `560×350×2×` 和风铁匠锻造坊室内提供 **熔炉六系转料（`smelt`）、刀铭实体锻件铭刻与精锻（`inscriptions`，上限 36 枚）、工坊技艺（`doctrines`，4 条全团技艺 + 铁匠源藏情谊最高 −20% 金币折扣）、双队战备药油（`oils`，仅胜场扣次）** 四大工坊玩法，并与居所装备页及远征准备栏深度互通，同步纳入存档与 4 项锻造坊成就。详见 [锻造坊](../../docs/UI/README.md#锻造坊) 与 [现行养成与经济规则](../../docs/gameplay/GROWTH_RULES.md)。
- **双队并行远征、12 槽位旅团与战前阵型**：
  - 旅团上限扩至 **12 槽位**（`ROSTER_LIMIT = 12`、`roster_cap = min(12, 4 + floor(camp / 5))`，前 6 槽位覆盖六职业、`s7..s12` 允许重复职业且由 `VISUAL_POOLS` 分配全局不重复立绘），新增第二远征队（`party_b`）实现 **双队并行挂机远征**——两队各自持有独立 `ExpeditionProvider`、平等收益、互斥关卡与成员，新增顶部双队标签栏（`expedition_team_tabs.gd`）、底部选队器与战场队名/参战名单 HUD，并持久化战前阵型（`formations`）。详见 [双队并行远征](../../docs/gameplay/battle/integration.md#双队编队与派遣) 与 [现行养成与经济规则](../../docs/gameplay/GROWTH_RULES.md)。
- **36 位具名营地邻里、本阵跨系统中枢、邻里信物与全 9 处场景交互**：
  - 在活态桌面小人（`camp_villagers.gd`）基础上接入 **36 位具名营地邻里与猫犬宠物**（`camp_npcs.gd` 14 位 + `camp_npc_roster_ext.gd` 22 位，5 档本阵等级阶梯 1:1 映射桌面居民），配备 `28×36` 高精像素立绘（`camp_npc_sprites.gd`）、全建筑就地悬浮菜单（`camp_npc_quick_menu.gd`）、邻里信物与社交抉择托盘（`camp_npc_keepsakes.gd`、`camp_npc_dilemma_tray.gd`）、本阵跨系统中枢（`camp_contract.gd`、`camp_hub.gd`、`camp_courtyard_heroes.gd`）、夜间安眠与叫醒惩罚（`-5` 情谊）、12 节庆与 17 天气/5 天象手绘绘马、本阵升级迎新入场礼（`camp_welcome_ceremony.gd`）、全 9 处场景交互（含三进茶亭与低矮漆木茶案零矩形实体器物）及纯正向「知交暖意」产出加成（上限 +20%）。详见 [营地邻里与活态小人](../../docs/gameplay/CAMP_NPCS.md)。
- **视觉体系、双轨字体、匾额楷书、手抄信笺弹窗与程序化音频**：
  - 确立无外描边材质光影、无顶栏 `1120 × 700` 单一固定画布、五级语义按钮（新增 `DangerButton`）、全站 `TEXTURE_FILTER_NEAREST` 近邻像素图标（`compile_pixel_icons.gd`）及「Crimson Pro / IBM Plex Sans 等宽数字与拉丁 + Noto Serif/Sans SC 中文双字族回退」字体规范，并为场景实体木匾新增专用毛笔楷书字体（`assets/fonts/plaque/MaShanZheng-Regular.ttf` / `profiles/plaque.tres`）；全局弹窗升级为无框「手抄和纸信笺」（`confirmation_dialog.gd`），离线结算升级为全幅 16-bit 活态明信片「归营围炉」（`offline_camp_vignette.gd`）；引入程序化和风微音效（`ui_audio.gd`）与随天气变化的自然白噪音环境音（`camp_ambient_audio.gd`）。详见 [设计理念与视觉规范](../../docs/UI/design-principles.md)、[字体规范](../../docs/UI/design-principles.md#字体) 与 [动效规范](../../docs/UI/design-principles.md#动效与音效)。
- **全场景拟物室内与页面重构**：
  - 本阵升级为活态庭院 + 主殿抽屉 / 库房 / 招贤馆 / 三进茶亭 / 商铺全幅室内互动，引入专属和风器物像素按钮渲染器 `camp_craft_buttons.gd`（[本阵庭院](../../docs/UI/README.md#本阵)）；
  - 居所升级为多楼层和风町家室内大厅（按 `roster_cap` 渐进解锁楼层，配套 `residence_contract.gd`）与职业装备锻造图鉴，接入人物传记直达图鉴与锻造坊刀铭/熔炉联动（[旅团整备](../../docs/UI/README.md#居所)）；
  - 功绩阁升级为暖杉木神社绘马挂架、6 枚和木分类切签与五态挂绳桧木绘马牌，新增 `scripts/contracts/achievement_contract.gd` 契约层，成就扩充至 **62 项（42 条公开成就 + 20 条秘闻，含「四·岁时风物」含锋面与四时风物 13 项、4 项邻里成就与 4 项锻造坊成就）** 并补齐全部 62 枚专属 96×96 像素徽章（[成就系统](../../docs/gameplay/ACHIEVEMENTS.md)、[功绩阁界面与美术](../../docs/UI/README.md#功绩阁)）；
  - 设置页升级为像素书斋案台与五卷对开和纸手记，集成 `60 | 30 节能` 分段帧率木牌、双木栓窗口置顶与音效通道、点击静音古铜铃主音量、恢复默认偏好、天象一键恢复自动与「导出 · 导入 · 目录」存档工具链（[设置页面](../../docs/UI/README.md#设置)）；对战页升级为案头演武对阵沙盘（`pvp_page.gd`）。
- **图鉴 7.0 六卷、独立历书与存档 v15（含开发调参服务与修复手册）**：
  - 独立 **图鉴 7.0**（`scripts/contracts/codex_contract.gd`、`codex.gd`、`codex_item_catalog.gd`、`codex_{page,book_chrome,items_spread,regions_spread,region_art,almanac_spread,card,habitat}.gd`、`almanac_solar_stamps.gd`，快捷键 `8` / macOS `⌘3`）升级为案上摊开的和装线装《图鉴》，贯通 **魔物卷（50 种）/ 人物卷（50 位）/ 邻里卷（36 位）/ 器物卷（45 件）/ 地志卷（10 域）/ 岁时卷（风物节庆 + 二十四节气双折页）** 六卷，含原生 16-bit 像素栖境、前景 2.5D 受光（`codex_figure_depth.gdshader`）与书房程序化音效。详见 [图鉴设计与接口](../../docs/UI/README.md#图鉴)。
  - 独立历书页（`almanac_page.tscn`，快捷键 `7`）引入强契约层 `scripts/contracts/almanac_contract.gd` 与纯模型层确定性历法（`camp_calendar_model.gd`），营地天气扩充至 **17 种自然天气**、**5 大多日锋面季候**、**晴天娃娃祈天**、**24 节气**、**8 相月相**、**8 大节假日**、**4 类特殊事件**与 **12 种天象奇景**，支持双开线装月历⇄七日观天预报、24h 水墨温差曲线悬停读数、和纸提示笺（`seasonal_slip_toast.gd`）与每日产出账本。详见 [历书设计与接口](../../docs/UI/README.md#历书) 与 [营地天气与四季](../../docs/gameplay/CAMP_WEATHER.md)。
  - 存档演进至 `SaveStore.CURRENT_VERSION = 15`（v1–v14 自动平滑迁移，依次引入 v7 双队/12 槽、v8 每日账本、v9 图鉴、v10 邻里情谊、v11 6→12 槽合并、v12 战前阵型 `formations` + 锻造坊 `forge`、v13 本阵跨系统中枢 `camp_hub`、v14 行囊 `inventory` + 商铺 `shop` 与 v15 床之间珍玩陈设/珍藏锁/未阅提示及 4 款跨系统补给计数），并补充 [存档损坏修复手册](../../docs/development/README.md#存档恢复)。相关历史字段见[分段迁移](../../scripts/services/save_migrations/)；目前的启动入口未接入旧调参服务。
- **远征沙盘与战斗表现升级**：50 枚地标升级为浮世绘和风微缩像素建筑（五类独立关卡剪影 + 十章矿彩色板）、10 组路线地貌升级为兵法沙盘等高像素画风；正式战斗升级为纯净战势拉锯条、无缝干刷水墨波次带与五拍电影感双轴凯旋捷报绘卷结算，新增 `impact_silhouette.gd` 真实像素轮廓受击落点与跳字伤害/战斗微音效。详见 [远征 50 关美术库](../../docs/UI/README.md#关卡地标) 与 [战斗表现](../../docs/gameplay/battle/integration.md#战斗表现)。
- **历史素材归档整理**：将全仓 157 个零引用过时素材（旧暗色与烘培皮肤 `assets/ui/{dark,skin}`、停用像素字体 `ronin` / `fz_pixel`、早期背景 JPEG 参考图与远征草图、旧版 `docs/UI/` 预览截图）按路径与 SHA-256 清单统一归档至 `archive/`，详见 [素材归档](../README.md)。

## 2026-11-24 · 营地天气、功绩领奖、50 关战场与居所怪物图鉴

提交：`6cdefa42`（标签：`desktop-20261125.6cdefa42.1`）。

- **营地四季与天气**：新增营地日历、13 种天气、独立风向风力、昼夜气温、屋顶积雪/滴水、地面湿润/结冰与落叶堆叠，以及设置页「历书」观测与开发者预览控件；同步引入屋顶与窗光图集及全局 Shader 参数，移除旧 `camp_residents` 场景与脚本。详见 [营地天气与四季](../../docs/gameplay/CAMP_WEATHER.md) 与 [设置页面](../../docs/UI/README.md#设置)。
- **功绩阁手动领奖**：成就达成改为记入 v6 存档 `pending_achievement_rewards`，在功绩阁点击领取入账，功绩阁牌匾新增待领红点提示，移除旧 `achievement_notice` 弹窗脚本。详见 [成就系统](../../docs/gameplay/ACHIEVEMENTS.md)。
- **正式远征 50 关战斗布局与美术**：扩充至 13 张正式战斗布局（`data/expedition/layouts.json`）与 30 套战斗美术方案及四时段光照（`data/map_art/`），新增 `scripts/contracts/map_crossings.gd` 通路标注、连通水系流向、河口水幕、岛缘剖面与多套战斗 Shader（`fieldwork` / `marsh` / `river_material` / `river_water`）。详见 [远征布局与美术手册](../../docs/gameplay/battle/MAP_THEMES.md)。
- **居所人物 / 怪物切换与图鉴**：居所新增人物与怪物页签切换（`residence_page.tscn`、`monster_page.tscn`），为 50 种怪物补充独立插画封面（`assets/ui/cards/monsters/`）与战斗参考数值展示。详见 [角色图鉴](../../docs/UI/README.md#图鉴)。
- **界面与交互打磨**：更新设置页分区与历书控件、悬浮窗与远征编队操作栏、自定义滚动条回归检查等。

## 2026-11-18 · 角色裁切导入优化与 CI 防护

提交：`1a6af9bc`（`3345386b`、`6aa8d955`）、`564bd5fa`。

- 新增编辑器插件 `addons/trimmed_pose/` 与 `tools/sprite_cleanup/configure_pose_imports.py`：在保留角色独立编号帧完整原图的前提下，导入时裁切透明留白并记录原画布、裁切偏移与可见边界，降低运行显存占用。详见 [素材整理规范](../../docs/animation/assets.md)。
- CI 增加 `build-artifacts` 作业，拒绝提交 `.local/`、`.tools/`、`.godot/` 与打包产物；Windows 检出前启用 `core.longpaths`。

## 2026-11-18 · 角色简约像素重绘、十区域远征、战斗表现与界面精修

提交：`d15c9034`。

- **角色重绘与灵宠归档**：完成 31 位后期人类角色、37 号人类影刃及 41 只后期魔物（含附属特效）的简约像素重绘并接入游戏；停用并完整归档 28 位灵宠至 `archive/retired_familiars_20261111/`；`sprite_list.xlsx` 与 `sync_character_names.py` 成为全项目正式名唯一来源。详见 [美术资料](../../docs/animation/README.md)。
- **远征 50 关与路线美术**：正式远征扩展为 10 区域 50 关、50 张独立地标与 10 组连续过渡的路线地貌。详见 [远征整备](../../docs/UI/README.md#远征整备) 与 [远征 50 关美术库](../../docs/UI/README.md#关卡地标)。
- **战斗表现与地图美术编辑器**：引入正式远征镜头、体型标尺、细血条、受击反馈、波次地表痕迹与共享地形着色；新增 `combat_preview.tscn` 与 `map_art_editor.tscn`。详见 [战斗表现](../../docs/gameplay/battle/integration.md#战斗表现) 与 [已归档的关卡美术编辑器](../battle/game_only_assets_20261129/docs/battle/MAP_ART_EDITOR.md)。
- **字体、本阵与界面复查**：UI 字体统一迁移至随包打包的 Noto Sans SC；新增 Lv.1–39 原创本阵建筑、资源图标组件、离线收益卡片、设置页重构与 50 张人物插画身份校正；macOS 启动脚本移至根目录 `Start-Game.command`。详见 [字体规范](../../docs/UI/design-principles.md#字体) 与 [UI 复查修正（已归档）](ui/ui-refinement-20261108.md)。

## 2026-11-01 · 本阵总览重设计与营地共享光照

提交：`7abc34d7`。

- 重设计营地本阵管理总览，引入营地共享光照场（`camp_lighting.gdshaderinc`）与昼夜循环，并细化旅团整备展示。详见 [界面文档](../../docs/UI/README.md)。

## 2026-10-31 · 旅团整备与插画卡片

提交：`d28886ae`。

- 为完整 Humans 名录新增 50 张独立绘制的角色封面（原位于 `assets/ui/cards/`，后续随全像素化已移除）。原像素动画保持原样。
- 卡片使用纸纹、定向光照、柔和阴影和悬浮倾斜反馈，取消红色侧边与整圈选中高亮；支持减少动态效果。
- 中间上半区改为左侧角色信息、右侧动画；下方横排上阵卡片，悬浮显示名字。动作选择与暂停收进动画区右键菜单。
- 拖入上阵、拖回名录撤下，直接保存，无二次确认；仍执行容量与成员资格校验，不启动战斗。
- 旅团动画共用按像素密度归一化的比例尺与脚底基线，保留角色和动作之间的体型关系。

具体入口与编辑方式见 [旅团整备](../../docs/UI/README.md#居所)。当次验证：自动检查 1200 项、0 失败；原生鼠标上下阵与右键菜单通过；键盘界面检查 538 项、12 项既有失败，无新增失败。详细结果属于本地 `.local/artifacts/roster-layout/`，不作为另一台机器可取得的交付文件。

## 2026-10-31 · 营地氛围与界面材质

提交：`47d5d973`。

营地与界面加入空气、天空、地面、植被和建筑材质效果，强化建筑悬浮反馈；公共纸面与窗口装饰继续使用统一主题。运行入口见 [场景导航](../../scenes/README.md)，效果代码入口见 [界面文档](../../docs/UI/README.md)。

## 历史交付（已归档）

| 日期 | 内容 |
| --- | --- |
| [2026-10-28](legacy_docs_20261128/docs/releases/2026-10-28.md) | 秘闻、经济账单、成就奖励、战场体型、启动器、招募与关卡修正 |
| [2026-10-27](legacy_docs_20261128/docs/releases/2026-10-27.md) | 养成系统整合、数值规则、存档与当次验收 |

角色制作批次另见 [美术资料](../../docs/animation/README.md)，战斗检查点与性能验收另见 [战斗文档](../../docs/gameplay/battle/README.md)。新增交付在本页记录摘要与可追溯提交，长篇过程说明放在对应日期文件，避免把历史状态当成当前规则。
