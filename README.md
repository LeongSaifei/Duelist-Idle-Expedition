# Duelist-Idle-Expedition · 远征旅团

> Windows / macOS 桌面和风放置游戏，基于 **Godot 4.7.2 / GDScript** 构建。
>
> 桌面活态营地挂机、双队 50 关远征自动战斗、12 槽位旅团养成、锻造坊、行囊与商铺、36 位营地邻里、62 项功绩与六卷《图鉴》均已接通；启动、读档、切页与调整编队均绝不自动开战。

---

## 快速启动

| 平台 | 启动方式 |
| --- | --- |
| **Windows** | 双击根目录 `Start-Game.cmd`（优先使用项目固定版引擎，缺失时自动准备，首次需联网） |
| **macOS** | 将 Godot 4.7.2 放入「应用程序」，双击或运行根目录 `Start-Game.command` |
| **Godot 编辑器** | 使用 Godot 4.7.2 标准版导入 `project.godot`，按 `F5` 运行 `scenes/main.tscn` |

引擎路径、命令行参数、Windows 导出与存档位置详见 [启动与导出](docs/development/getting-started.md)；存档异常恢复见 [存档损坏修复手册](docs/development/save-repair.md)。

---

## 网页内容编辑器

在工程根目录双击 [Start-Content-Editor.command](Start-Content-Editor.command)（macOS）或 [Start-Content-Editor.cmd](Start-Content-Editor.cmd)（Windows）。浏览器会自动打开编辑器，可查找和编辑关卡、人物、物品、文案与术语。使用 Python 3.9 或更新版本即可启动。

终端也可运行 `python3 tools/content_editor/server.py`。[使用指南](docs/development/content-registration.md#使用本地内容编辑器)

---

## 页面与快捷键总览

管理窗口锁定唯一固定画布 **`1120 × 700`**，采用无顶栏纯净壳层，可通过桌面营地条或快捷键直达全 11 个界面（`Esc` 逐层返回或收合）：

| 快捷键 | 页面 | 核心内容 |
| :---: | --- | --- |
| `1` | **远征**<!-- term:PAGE_NAMES/expedition --> | **双队并行远征**（甲队 / 乙队独立推进、互斥关卡与成员）、10 域 50 关浮世绘地标与沙盘地貌、战前布阵记忆、战备药油与符令联动、凯旋捷报绘卷与珍玩掉落 |
| `2` | **居所**<!-- term:PAGE_NAMES/roster --> | 多楼层和风町家大厅，专注 **12 槽位旅团** 整备：修习升级、个人装备 `+0 → +10` 强化、突破 / 专精 / 觉醒、洗练天赋与双队编队 |
| `3` | **本阵**<!-- term:PAGE_NAMES/camp --> | 全屏活态庭院 + 室内五厅（**主殿 / 库房 / 招贤馆 / 三进茶亭 / 商铺**）、营火扩建蓝图预览、节庆祈福与跨系统中枢 |
| `4` | **道场**<!-- term:PAGE_NAMES/pvp --> | 案头演武对阵沙盘（联机 PvP 尚未开放，当前为占位） |
| `5` | **设置**<!-- term:PAGE_NAMES/settings --> | 五卷对开和纸设置：主音量 / 程序化微音效 / 四季自然环境音、`60 / 30 FPS` 节能切换、窗口置顶、减少动态效果、天象观测与存档导入导出 / 旧档回溯 |
| `6` | **功绩阁**<!-- term:PAGE_NAMES/achievements --> | 暖杉木神社绘马挂架与 **62 枚像素徽章**（42 条公开成就 + 20 条隐藏秘闻），达成后手动在绘马牌上领奖 |
| `7` | **历书**<!-- term:PAGE_NAMES/almanac --> | 双开线装历书：月历 ⇄ 观天七日预报、24 小时水墨温差曲线悬停读数、晴天娃娃祈天与营历每日产出账本 |
| `8` | **图鉴**<!-- term:PAGE_NAMES/codex --> | 案上摊开的六卷和装图鉴：**魔物卷（50） / 人物卷（50） / 邻里卷（36） / 器物卷（45） / 地志卷（10 域） / 岁时卷（53 条天象、锋面、节气与节庆）** |
| `9` | **锻造坊**<!-- term:PAGE_NAMES/forge --> | 铁匠源藏坐镇四大工坊：**熔炉**（六系材料互转）、**刀铭**（6 款实体锻件铭刻与 Ⅰ–Ⅲ 阶精锻）、**工坊技艺**（4 条全团永久技艺）、**战备药油**（4 款药油双队涂抹，仅胜场扣次） |
| `0` | **商铺**<!-- term:PAGE_NAMES/shop --> | 嵌入本阵第 5 子厅，万屋女将阿铃打理 **特惠 / 百货 / 寄售 / 行商** 四工位（阿铃情谊可降低购价、提高寄售价，信物与珍玩也可叠加加成。秘银无法交易） |
| `B` | **行囊**<!-- term:PAGE_NAMES/bag --> | 桐木多宝匣统一收纳 8 种资材、28 款实体物品（12 补给 / 6 礼盒 / 10 珍玩）、36 件挚友信物、刀铭与药油；支持 **床之间** 珍玩陈设（最多 3 件 + 4 组套组共鸣）与珍藏锁 |

---

## 核心特色

- **活态桌面营地与四季岁时系统**：桌面营地条常驻活态像素建筑与随昼夜、季节、天气换装作息的邻里小人；内置 20 分钟昼夜循环、四季营历、**24 节气**、**17 种自然天气**、**5 大季候锋面**、**12 种天象奇景**、晴天娃娃祈天与「岁时风物笺」提示；后台自动产出，离线最长累计 8 小时，重开呈现全幅「归营围炉」活态明信片（查看不重复领奖）。
- **六大可玩职业与 50 位可招募角色**：旅团上限 12 槽位，涵盖 **重卫 / 弓侍 / 祈师 / 术师 / 暗忍 / 统帅** 6 大职业与对应专属材料线（铁锭 / 木材 / 灵灰 / 星尘 / 兽皮 / 琥珀），六个职业池覆盖 50 位人类立绘，槽位使用互不重复的立绘与正式名，确保招贤馆、居所、远征与图鉴零重名、100% 同名；角色资源覆盖人类（50 位）与魔物（50 种），灵宠已停用归档。
- **36 位具名营地邻里与白话互动**：36 位邻里与猫犬灵伴按日程在全 9 处营地建筑巡游，点击弹出无框漆木小茶托，支持聊天、每日小游戏、心愿送礼、行囊礼盒、换物委托、小聚、请教、打听消息、领护身符与 Lv.5 满级专属 **36 件挚友信物**；悬停即显越前和纸白话说明与消耗图标。
- **无描边和风手账视觉与零外部音频**：禁用显性外框与现代网页控件，以和纸肌理、木构明度、多层 AO 投影与昼夜色温建立层次；采用 **Crimson Pro / IBM Plex Sans 等宽数字 + Noto Serif / Sans SC** 双轨字体（木匾专配毛笔楷书）、全站 `NEAREST` 近邻像素图标（含 46 枚 `32×32` 物品图集）及纯程序化合成的和风微音效与四季白噪音环境音。

---

## 架构与工程规范

- **MVC 单向数据流**：管理操作经控制器与 `ActionRegistry` 校验执行，营地产出和远征结算由各自的业务模块推进。界面读取独立快照，各页面由注册表按依赖版本刷新。
- **纯静态契约与术语单真相源**：
  - 全游戏术语、符号格式与通俗说明文案集中收口于 `scripts/contracts/glossary.gd`、`copy_format.gd` 与 `copy_catalog.gd`（规范见 [术语词典与文案规范](docs/GLOSSARY.md)）；
  - 100 位角色/魔物正式名与系谱唯一来源为 `docs/animation/sprite/sprite_list.xlsx`（经 `tools/sprite_cleanup/sync_character_names.py` 同步生成 `scripts/models/character_names.gd`）；
  - 玩法、图鉴、功绩阁、历书、居所、锻造坊与本阵均通过 `scripts/contracts/*_contract.gd` 强契约校验。
- **内容配置**：邻里、商铺、成长经济、锻造坊和远征关卡配置从 `data/` 读取，启动时校验字段和跨表引用。开发入口见 [工程目录](docs/development/project-structure.md)。
- **存档与隔离**：游戏进度采用 **`SaveStore v15`**（`user://expedition_v1.json`，支持 v1–v14 自动迁移与 `.bak` 备份。普通操作合并写盘，手动保存与退出时立即尝试写入），界面与音频偏好独立存放在 `user://interface_settings.cfg`；所有测试、预览与截图工具均使用隔离存档，绝不触碰玩家真实存档。

---

## 文档导航

| 主题 | 文档入口 |
| --- | --- |
| 全部文档总览 | [文档导航](docs/README.md) |
| 术语词典、角色/职业/系谱边界与文案规范 | [术语词典与文案规范](docs/GLOSSARY.md) |
| 近期交付与历史版本记录 | [版本说明](docs/RELEASE_NOTES.md) |
| 代码、场景与资源目录 | [工程目录](docs/development/project-structure.md) · [场景导航](scenes/README.md) |
| 模块接口、快照与存档契约 | [接口清单](docs/INTERFACES.md) |
| 界面设计规范、各页面架构与字体/动效 | [界面文档](docs/UI/README.md) · [设计理念与视觉规范](docs/UI/design-principles.md) |
| 养成数值、锻造坊、行囊商铺、成就、邻里与天气 | [玩法文档](docs/gameplay/README.md) · [现行养成与经济规则](docs/gameplay/GROWTH_RULES.md) |
| 战斗内核、表现、地图主题与编辑器 | [战斗文档](docs/battle/README.md) |
| 角色表、像素制作与背景资料 | [美术资料](docs/animation/README.md) |
| 素材放置、命名与历史归档 | [素材整理规范](docs/ASSET_ORGANIZATION.md) · [素材归档总录](archive/README.md) |
| 自动化回归与实机预览验收 | [检查与验收](docs/development/testing.md) |

---

## 常用检查

```sh
python3 tools/check_glossary.py --docs
python3 tools/sprite_cleanup/sync_character_names.py --check
python3 tools/check_asset_layout.py
python3 tools/run_qa.py --static
```

运行游戏回归前先设置隔离存档路径。全量 QA、无头导入和实机验收命令见 [检查与验收](docs/development/testing.md)。

本地缓存、截图、日志与导出产物统一放在 `.godot/`、`.tools/` 与 `.local/`，严禁提交。项目开发守则见 [AGENTS.md](AGENTS.md)，许可证见 [LICENSE](LICENSE)。
