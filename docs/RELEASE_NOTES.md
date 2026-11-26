# 版本说明

本页列出近期交付与历史记录入口。运行方式见 [启动与导出](development/getting-started.md)，当前规则见 [玩法文档](gameplay/README.md)，目录导航见 [文档首页](README.md)。历史验收数字与截图只代表记录当时的版本。

## 2026-11-27（当前工作区集成）· 全场景和风拟物 UI、异闻图鉴、独立历书与存档 v9

状态：当前工作区待提交集成（基于 `6cdefa42`）。

- **视觉体系、双轨混排字体、手抄信笺弹窗与程序化音频**：确立无外描边材质光影、无顶栏 `1120 × 700` 单一固定画布、五级语义按钮（新增 `DangerButton`）、全站 `TEXTURE_FILTER_NEAREST` 近邻像素图标（`compile_pixel_icons.gd`）及「Crimson Pro / IBM Plex Sans 专用等宽数字与拉丁 + Noto Serif/Sans SC 中文双字族回退」字体规范；全局弹窗升级为无框「手抄和纸信笺」（`scripts/views/confirmation_dialog.gd`），离线结算页升级为全幅 16-bit 活态江户篝火明信片「归营围炉」（`scripts/views/offline_camp_vignette.gd`，含实机出阵队员围炉、动态货车/茶壶与可交互拨火）；引入程序化和风微音效（`scripts/views/ui_audio.gd`）与随天气变化的自然白噪音环境音（`scripts/views/camp_ambient_audio.gd`）。详见 [设计理念与视觉规范](UI/design-principles.md)、[字体规范](UI/typography.md) 与 [动效规范](UI/motion.md)。
- **全场景拟物室内与页面重构**：
  - 本阵升级为三建筑庭院 + 主殿抽屉 / 土藏库房 / 招贤茶寮全幅室内三厅，并引入专属和风器物像素按钮渲染器 `scripts/views/camp_craft_buttons.gd`（[本阵庭院](UI/camp-headquarters.md)）；
  - 居所升级为多楼层和风町家室内大厅与职业兵装锻造图鉴，移除居所内旧版怪物切签并接入人物传记直达异闻图鉴（[旅团整备](UI/roster-preparation.md)）；
  - 功绩阁升级为暖杉木神社绘马挂架与挂绳桧木绘马牌，成就系统扩充至 **40 项（24 条公开成就 + 16 条秘闻，涵盖营地天象与异闻图鉴）** 并补齐全部 40 枚专属像素图标（[成就系统](gameplay/ACHIEVEMENTS.md)）；
  - 设置页升级为像素书斋案台与五卷对开和纸手记，集成 `60 | 30 节能` 分段帧率木牌、双木栓窗口置顶与音效通道（微音效/环境声）、点击静音古铜铃主音量、恢复默认偏好、天象一键恢复自动，以及「导出 · 导入 · 目录」存档工具链（[设置页面](UI/settings.md)）；对战页升级为案头演武对阵沙盘（`scripts/views/pvp_page.gd`）。
- **异闻图鉴第 8 页、独立历书第 7 页与存档 v9**：
  - 新增独立 **异闻图鉴**（`scripts/models/codex.gd`、`codex_page.gd`、`codex_card.gd`、`codex_habitat.gd`，营地顶栏「营地 | 战斗 | 图鉴」三标签、快捷键 `8` 与 macOS `⌘3`），采用 2.0 胡桃木博物书案、系谱专属像素和风栖境标本墙与右侧滑出 `436px`「博物详录」和纸抽屉（零跳页查阅与无框动作短签直点演练），覆盖魔物卷（50 种）与人物卷（50 位）三级探索解锁、5 项收集里程碑及战时实时收录，并将存档升级至 `SaveStore.CURRENT_VERSION = 9`（支持 v1–v8 自动迁移）。详见 [异闻图鉴系统设计](UI/codex-system-design.md)。
  - 新增独立历书页（`scenes/ui/pages/almanac_page.tscn`，快捷键 `7`），营地天气扩充至 **17 种自然天气**（新增浓雾、寒霜、太阳雨、雨夹雪）、**24 节气**、**8 相月相**与 **12 种天象奇景**，支持月历、未来 7 日预测、气候纪事及按营历日记录的每日产出账本（v8 起引入）；桌面营地条新增随昼夜季节与天气动态作息的活态像素小人（`scripts/views/camp_villagers.gd`）。详见 [营地天气与四季](gameplay/CAMP_WEATHER.md)。
- **远征沙盘与战斗表现升级**：50 枚地标升级为浮世绘和风微缩像素建筑（五类独立关卡剪影 + 十章矿彩色板）、10 组路线地貌升级为兵法沙盘等高像素画风；正式战斗升级为纯净战势拉锯条、无缝干刷水墨波次带与五拍电影感双轴凯旋捷报绘卷结算，新增 `impact_silhouette.gd` 真实像素轮廓受击落点与跳字伤害/战斗微音效。详见 [远征 50 关美术库](UI/expedition-art-catalog.md) 与 [战斗表现](battle/COMBAT_PRESENTATION.md)。
- **历史素材归档整理**：将全仓 157 个零引用过时素材（旧暗色与烘培皮肤 `assets/ui/{dark,skin}`、停用像素字体 `ronin` / `fz_pixel`、早期背景 JPEG 参考图与远征草图、旧版 `docs/UI/` 预览截图）按路径与 SHA-256 清单统一归档至 `archive/`，详见 [素材归档](../archive/README.md)。

## 2026-11-24 · 营地天气、功绩领奖、50 关战场与居所怪物图鉴

提交：`6cdefa42`（标签：`desktop-20261125.6cdefa42.1`）。

- **营地四季与天气**：新增营地日历、13 种天气、独立风向风力、昼夜气温、屋顶积雪/滴水、地面湿润/结冰与落叶堆叠，以及设置页「营地历书」观测与开发者预览控件；同步引入屋顶与窗光图集及全局 Shader 参数，移除旧 `camp_residents` 场景与脚本。详见 [营地天气与四季](gameplay/CAMP_WEATHER.md) 与 [设置页面](UI/settings.md)。
- **功绩阁手动领奖**：成就达成改为记入 v6 存档 `pending_achievement_rewards`，在功绩阁点击领取入账，功绩阁牌匾新增待领红点提示，移除旧 `achievement_notice` 弹窗脚本。详见 [成就系统](gameplay/ACHIEVEMENTS.md)。
- **正式远征 50 关战斗布局与美术**：扩充至 13 张正式战斗布局（`data/expedition/layouts.json`）与 30 套战斗美术方案及四时段光照（`data/map_art/`），新增 `scripts/contracts/map_crossings.gd` 通路标注、连通水系流向、河口水幕、岛缘剖面与多套战斗 Shader（`fieldwork` / `marsh` / `river_material` / `river_water`）。详见 [远征布局与美术手册](battle/MAP_THEMES.md)。
- **居所人物 / 怪物切换与图鉴**：居所新增人物与怪物页签切换（`residence_page.tscn`、`monster_page.tscn`），为 50 种怪物补充独立插画封面（`assets/ui/cards/monsters/`）与战斗参考数值展示。详见 [角色图鉴](UI/character-codex.md)。
- **界面与交互打磨**：更新设置页分区与历书控件、悬浮窗与远征编队操作栏、自定义滚动条回归检查等。

## 2026-11-18 · 角色裁切导入优化与 CI 防护

提交：`1a6af9bc`（`3345386b`、`6aa8d955`）、`564bd5fa`。

- 新增编辑器插件 `addons/trimmed_pose/` 与 `tools/sprite_cleanup/configure_pose_imports.py`：在保留角色独立编号帧完整原图的前提下，导入时裁切透明留白并记录原画布、裁切偏移与可见边界，降低运行显存占用。详见 [素材整理规范](ASSET_ORGANIZATION.md)。
- CI 增加 `build-artifacts` 作业，拒绝提交 `.local/`、`.tools/`、`.godot/` 与打包产物；Windows 检出前启用 `core.longpaths`。

## 2026-11-18 · 角色简约像素重绘、十区域远征、战斗表现与界面精修

提交：`d15c9034`。

- **角色重绘与灵宠归档**：完成 31 位后期人类角色、37 号人类影刃及 41 只后期魔物（含附属特效）的简约像素重绘并接入游戏；停用并完整归档 28 位灵宠至 `archive/retired_familiars_20261111/`；`sprite_list.xlsx` 与 `sync_character_names.py` 成为全项目正式名唯一来源。详见 [美术资料](animation/README.md)。
- **远征 50 关与路线美术**：正式远征扩展为 10 区域 50 关、50 张独立地标与 10 组连续过渡的路线地貌。详见 [远征整备](UI/expedition-preparation.md) 与 [远征 50 关美术库](UI/expedition-art-catalog.md)。
- **战斗表现与地图美术编辑器**：引入正式远征镜头、体型标尺、细血条、受击反馈、波次地表痕迹与共享地形着色；新增 `combat_preview.tscn` 与 `map_art_editor.tscn`。详见 [战斗表现](battle/COMBAT_PRESENTATION.md) 与 [关卡美术编辑器](battle/MAP_ART_EDITOR.md)。
- **字体、本阵与界面复查**：UI 字体统一迁移至随包打包的 Noto Sans SC；新增 Lv.1–39 原创本阵建筑、资源图标组件、离线收益卡片、设置页重构与 50 张人物插画身份校正；macOS 启动脚本移至根目录 `Start-Game.command`。详见 [字体规范](UI/typography.md) 与 [UI 复查修正（已归档）](../archive/docs/ui/ui-refinement-20261108.md)。

## 2026-11-01 · 本阵总览重设计与营地共享光照

提交：`7abc34d7`。

- 重设计营地本阵管理总览，引入营地共享光照场（`camp_lighting.gdshaderinc`）与昼夜循环，并细化旅团整备展示。详见 [界面文档](UI/README.md)。

## 2026-10-31 · 旅团整备与插画卡片

提交：`d28886ae`。

- 为完整 Humans 名录新增 50 张独立绘制的角色封面；图片、提示词与来源清单见 [卡片素材说明](../assets/ui/cards/README.md)。原像素动画保持原样。
- 卡片使用纸纹、定向光照、柔和阴影和悬浮倾斜反馈，取消红色侧边与整圈选中高亮；支持减少动态效果。
- 中间上半区改为左侧角色信息、右侧动画；下方横排上阵卡片，悬浮显示名字。动作选择与暂停收进动画区右键菜单。
- 拖入上阵、拖回名录撤下，直接保存，无二次确认；仍执行容量与成员资格校验，不启动战斗。
- 旅团动画共用按像素密度归一化的比例尺与脚底基线，保留角色和动作之间的体型关系。

具体入口与编辑方式见 [旅团整备](UI/roster-preparation.md)。当次验证：自动检查 1200 项、0 失败；原生鼠标上下阵与右键菜单通过；键盘界面检查 538 项、12 项既有失败，无新增失败。详细结果属于本地 `.local/artifacts/roster-layout/`，不作为另一台机器可取得的交付文件。

## 2026-10-31 · 营地氛围与界面材质

提交：`47d5d973`。

营地与界面加入空气、天空、地面、植被和建筑材质效果，强化建筑悬浮反馈；公共纸面与窗口装饰继续使用统一主题。运行入口见 [场景导航](../scenes/README.md)，效果代码入口见 [界面文档](UI/README.md)。

## 历史交付

| 日期 | 内容 |
| --- | --- |
| [2026-10-28](releases/2026-10-28.md) | 秘闻、经济账单、成就奖励、战场体型、启动器、招募与关卡修正 |
| [2026-10-27](releases/2026-10-27.md) | 养成系统整合、数值规则、存档与当次验收 |

角色制作批次另见 [美术资料](animation/README.md)，战斗检查点与性能验收另见 [战斗文档](battle/README.md)。新增交付在本页记录摘要与可追溯提交，长篇过程说明放在对应日期文件，避免把历史状态当成当前规则。
