# 游戏内容注册指南

新增内容时，先确定玩家要在哪里遇见它。同一件「松木捆」在商铺可以购买，在物品卷可以查阅，两处按同一个物品 ID 读取玩法定义。第十一关也有三个独立入口，分别决定敌人、棋盘和画面。下表可用于定位首次改动。

| 要新增的内容 | 首先编辑 | 关联键 |
| --- | --- | --- |
| 功绩阁成就 | [game_balance.json](../../data/game_balance.json) 的 `achievements` | 成就 `id` |
| 图鉴条目 | 对应分卷的收录来源和详情表，见下文 | 外观 ID、NPC ID 或物品卷条目 ID |
| 行囊／商铺物品 | [bag_shop.json](../../data/bag_shop.json) 的 `items` | 物品 `id`，使用行为另用 `use_kind` |
| 可招募角色 | [角色工作簿](../animation/sprite/sprite_list.xlsx)、[game_balance.json](../../data/game_balance.json) | 外观 `visual_id`，职业原型 `heroes[].id` |
| 远征魔物 | [campaign.json](../../data/expedition/campaign.json) 的区域阵容和波次 | 战斗 `class_id` → 区域外观 ID |
| 正式远征关卡 | [campaign.json](../../data/expedition/campaign.json)、[layouts.json](../../data/expedition/layouts.json) | 全局关卡 `stage_NNN`、布局 ID |
| 战场美术／远征舆图地标 | [逐关美术分配](../../data/map_art/assignments.json)／[地标编译器](../../tools/icons/build_expedition_landmarks.py) | 关卡 ID → 主题 ID／地标键 |
| 营地邻里、信物、锻件 | [camp_npcs.json](../../data/camp_npcs.json)、[forge_workshop.json](../../data/forge_workshop.json) | NPC ID、信物 ID、锻件种类 ID |

## 1. 成就 · 初结旅团

在 `achievements` 搜索 `first_party`。该行的 `name` 和 `desc` 供功绩阁显示，`stage: 1` 指向成就分组，`kind: "roster"`、`goal: 4` 表示招募到四名成员，`reward: {"wood": 40}` 定义可领取的奖励。

1. 加一行独立的成就 ID，填名称、说明、已有分组、条件和奖励。沿用已有计数指标即可由面板自动列出。新增分组还涉及 `achievement_stages` 和[成就分组契约](../../scripts/contracts/achievement_contract.gd)。
2. 若增加全新的计数指标，在 `_progress()` 实现对应 `kind`。布尔条件用条目的 `test` 指向 `_condition()`。两条路径都经 `_entry_progress()` 供解锁判定与面板共用。[判定实现](../../scripts/models/achievements.gd)
3. **另行登记徽章**。专属徽章在 `DESIGNS`、`ARTWORK` 中以同一成就 ID 绑定设计和图片。未配置专属图时会使用默认徽章。已发布 ID 还用于解锁与领取记录，改名时只改显示名。[徽章绑定](../../scripts/views/codex/achievement_badge.gd)

## 2. 图鉴 · 憎恶巨怪

在魔物卷查看「憎恶巨怪」时，三个来源通过 `Monsters/Undead/Abomination` 对上：雪岭区域把 `tank` 映射到这个外观，[角色详录](../../data/character_almanac.json)记录它的定位、招式和故事，[图鉴短文](../../data/character_codex.json)保存它的短介绍。魔物卷遍历实际波次，整理首遇关卡和出没区域。新增同类条目时，先配可遭遇来源，再补需要展示的详情，最后在图鉴核对未发现与发现后的显示。[出没目录与发现状态](../../scripts/models/codex.gd)

| 分卷 | 条目从哪里来 | 新增时还要登记什么 |
| --- | --- | --- |
| 人物卷 | 职业默认外观和招募外观池合并去重 | 按同一 `Humans/…` 键补角色资料。仅加入动画目录不会进入这份玩法名册。[人物来源](../../scripts/models/game_data.gd) |
| 魔物卷 | 各关波次实际解析到的魔物外观 | 按 `Monsters/…` 键补详情。出没关卡由战役推导，无需逐张卡登记。[出没解析](../../scripts/models/codex.gd) |
| 邻里卷 | 营地邻里目录 | 用 NPC ID 配置邻里资料及关联信物。卷内状态由营地数据生成。[邻里目录](../../scripts/models/camp_npcs.gd) |
| 物品卷 | `CodexItemCatalog.CATALOG` 合并商品、资材和锻件 | 普通物品自动收录；来源、短说明、跳转与展示顺序在商品表维护。锻件另有卷内 ID。[物品卷目录](../../scripts/models/codex_item_catalog.gd) |
| 历书卷 | 历书目录按时令、节日等数据构造条目 | 改对应时历来源或目录定义，并核对 `resolve_entries()` 如何读取历书记录、生成发现状态。[历书卷目录](../../scripts/models/codex_almanac_catalog.gd) |

图鉴自己的收集里程碑登记在 [Codex.MILESTONES](../../scripts/models/codex.gd)，与功绩阁成就各自维护 ID、目标和奖励。

## 3. 行囊与商铺物品 · 松木捆

以 `timber_bundle` 搜索下列文件，可以从购买一直追到使用和图鉴。

| 改动位置 | 示例与新增步骤 |
| --- | --- |
| [商品／物品定义](../../data/bag_shop.json) | 在 `items` 登记 ID、分类、稀有度、营火门槛、上架方式、买卖基价、按钮文字和 `use_kind`。本例为常备补给，买卖基价分别为 56 和 22。 |
| [术语词典](../../scripts/contracts/glossary.gd)、[物品说明](../../data/copy/item_descs.json) | [item_names.json](../../data/copy/item_names.json) 和说明 JSON 使用同一个键，`Glossary.ITEMS` 读取正式名。加载时自动把正式名和长说明绑定到商品。[绑定逻辑](../../scripts/models/gameplay_catalog.gd) |
| [物品使用](../../scripts/models/bag_item_use.gd) | `open_wood` 处理拆封、木材入账和反馈。复用已有行为可直接填对应键，新行为需要接入执行逻辑。 |
| [物品卷目录](../../scripts/models/codex_item_catalog.gd) | 自动收录商品表，沿用分类、稀有度、价格、门槛和图标。商品行的 `codex_source`、`codex_short`、`codex_jump`、`codex_order` 分别控制卷内来源、短说明、跳转和顺序。 |
| [物品图标映射](../../scripts/views/shared/item_icons.gd) | 本例用 `timber_bundle` 映射图集坐标。新增独立图标时还要准备相应素材。 |

[术语检查](../../tools/check_glossary.py)核对物品 ID、唯一的正式名和玩法表。可以直接使用本地编辑器完成上述登记。

### 使用本地内容编辑器

在工程根目录双击 [Start-Content-Editor.command](../../Start-Content-Editor.command)（macOS）或 [Start-Content-Editor.cmd](../../Start-Content-Editor.cmd)（Windows）。使用 Python 3.9 或更新版本。也可以在根目录运行 `python3 tools/content_editor/server.py`。浏览器会自动打开 `http://127.0.0.1:8765/`，关闭启动终端即可停止服务。可用 `--no-browser` 禁用自动打开，或用 `--port` 指定端口。

左栏选择内容模块，中栏按名称、ID 或文字搜索，可再按分组过滤。右侧编辑条目，底部可查看差异、写入和验证，文件与引用可按需展开。页面顶栏显示正在编辑的工作树路径。保存写入该工作树，已打开的游戏重启后读取新内容。

工作台用随仓库分发的 Bootstrap 5.3 样式，各模块按需加载，列表按页渲染。修改工作树中的源文件后，可点「重新载入」更新当前内容。

- **远征关卡**页按地域筛选，支持用 `stage_011` 搜索。选中一波并点击或拖动敌人可调整出生格，也可增删波次、敌人，编辑职业、生命和伤害倍率。默认仅为当前关卡保存专属波次。若选“修改所有继承此模板的关卡”，页面会列出受影响的关卡 ID。切换到“恢复继承共享模板”会在写入时移除本关覆盖。
- 同页可选择现有棋盘和美术主题，覆盖光照、天气与雾量。选择默认棋盘或跟随主题可恢复对应字段的继承。“生成战场实景”用 Godot 渲染当前草稿，图下方的舆图地标供核对。查看差异和保存时，Godot 都会检查波次、首领数量和实际部署格。美术实景需本机可用的图形环境。源码入口见[远征编辑模块](../../tools/content_editor/stages.py)。
- **人物**页按系谱查找外观，可改人物详录、图鉴故事与招募职业池。六位职业默认外观还可编辑职业基础属性、成长和技能说明；这些字段影响使用该职业的所有成员。人物与魔物的正式名可直接修改，保存会更新角色工作簿并重新生成游戏名表。职业默认人物改名还会同步术语中的职业名。动画预览直接读取该外观的 Godot 帧资源，可切换动作或暂停。
- **魔物**页列出魔物实际出现的关卡，可直接打开关卡编辑器。替换一个地域的职业席位或首领时，所有使用该席位的波次一起更新；独立波次也按实际使用的席位计算。可在写入前核对地域、旧魔物和新魔物。
- **营地邻里**页可改入住门槛、分时段作息、资料与个人对白。先选文案用途，再选情境，能编辑问候、赠礼、托付、同乐和场所互动等已有文本。按人物配对的闲谈可改双方共用的话题及当前人物的回应。可在“共用对白”页按节庆、天气、营地消息、叫醒、互动模板等用途筛选。带参数的模板可试填预览，保存会校验原有参数。对白只表达关系变化，情谊点数和增减量留给玩家探索。
- 三类条目均支持“运行验证”，通过游戏实际的读取接口核对当前人物的职业与收录、当前魔物的出场关卡，或当前邻里的赠礼回应与入住门槛。实现见[人物、魔物和邻里模块](../../tools/content_editor/people.py)。
- **功绩阁**页编辑现有条目的名称、说明、目标、分组和已有奖励数额，也可改各分组说明。条件类型由游戏逻辑提供；改目标或分组前可先查看差异。
- **图鉴**页按卷搜索。物品卷可改来源、短说明和详情；历书卷可改天象、季候、节气及节庆文案；收集里程碑可改名称和说明。人物、魔物和邻里条目可打开对应编辑页。节气名用于存档的发现记录，因此图鉴编辑页保留原名作为索引。
- **术语**页编辑职业、资材、页面名、地域、信物、邻里名字与称号等。同一地域的战役名称、职业与默认外观名会随相关词条一起写入。物品正式名在“物品术语”页。
- 功绩阁、图鉴、术语和共用对白均可在保存后点“运行验证”。Godot 会核对功绩目录、图鉴收录以及游戏实际读取的术语与对白。角色改名另会核对工作簿生成结果与游戏名表。
- **物品**页能编辑现有商品的主要属性；“新建物品”创建补给，可复用木材、材料和营地产出三种效果，以及已有图集图标。新增独立效果或原画仍走上面的开发流程。
- **文案**页可搜索和编辑 `data/copy/` 中的中文文案和模板，试填参数并查看预览。可从「插入术语或资材图标」按名称或 ID 选词，在光标位置插入 `[[term:RESOURCES/gold]]` 这样的引用，也可插入 `[[icon:gold]]` 预览现有资材图标。操作指南、物品说明和已接入的费用、库存与奖励正文支持图文混排。普通标签会显示资材名。词条详情的「查找直接引用」会列出引用该 ID 的文案。**物品术语**页编辑正式名并可跳回对应物品。专属剧情和其他玩法表暂沿用各自来源。
- **模型任务书**可跨页面收集已保存条目或正在编辑的草稿，再导出一份 Markdown。选中补充图标、制作演示视频或完善内容，必要时填写构图、分镜或玩法要求。导出包含条目 ID、字段快照、源文件和可复用的项目脚本。草稿会在任务书上标明，导出动作只生成下载文件。把 Markdown 交给能访问项目的模型，由模型核对源文件、制作素材并执行验收。
- 先点“查看变更”审核逐文件差异，再点“写入工作树”。若其他工具已修改相关文件，请重新载入后再编辑。文件引用可从详情页查找。
- 已保存的物品可点“运行验证”。它启动独立 Godot 进程，检查图鉴与图标、常备商品购买、临时存档往返及支持的补给使用效果。可用 `GODOT_BIN` 指定 Godot 可执行文件。在新检出的工作树先按[检查与验收](testing.md)完成 Godot 导入。

## 4. 可招募角色 · 重卫

`knight` 是职业原型，`Humans/Knight/Bulwark` 是重卫外观。前者关联成长、编队费用和专精，后者关联正式名、动画和人物资料。同一职业可从外观池中招到不同形象。

1. **接入新外观**。按[素材规范](../ASSET_ORGANIZATION.md)准备 `Humans/<系谱>/<角色>` 对应的动画资源。可对照[重卫动画](../../assets/animations/characters/Humans/Knight/Bulwark/sprite_frames.tres)。正式名在[角色工作簿](../animation/sprite/sprite_list.xlsx)维护，运行 [sync_character_names.py](../../tools/sprite_cleanup/sync_character_names.py) 同步运行时名表。完整图集目录由 [generate_gallery_catalog.gd](../../tools/sprite_cleanup/generate_gallery_catalog.gd) 从现有动画生成。默认动画目录和完整展示目录的选择见 [CharacterLibrary](../../scripts/views/shared/character_library.gd)。
2. **加入招募**。把外观 ID 加入 [game_balance.json](../../data/game_balance.json) 的 `visual_pools.knight`。若还要改变职业默认形象，再改 `heroes[id=knight].visual_id`。沿用既有职业时无须复制其成长数值。用同一外观 ID 补角色详录，人物卷名单由默认外观与外观池推导。
3. **新增职业时**，另查 `heroes`、`specs`、`hero_cost`、`visual_pools` 及有前置条件时的 `unlocks`，同步词典职业、材料关系与战斗职业映射。由 [hero_class_id()](../../scripts/models/expedition.gd) 可追到战斗映射器。验收时分开确认能招到该形象，以及出战后使用了预期职业。

## 5. 远征魔物 · 潜伏者

潜伏者的外观 ID 是 `Monsters/Swamp/Infiltrator`。在[战役配置](../../data/expedition/campaign.json)中，第一区域的 `region_enemy_visuals[0].warrior` 指向它。第一关模板的波次使用 `class_id: "warrior"` 并给出出生格、生命和伤害倍率。二者在开战时关联。

- **加一款魔物形象**：按角色素材流程接入 `Monsters/<系谱>/<魔物>` 的动画和正式名，再在目标区域的 `region_enemy_visuals` 绑定已有战斗职业。全局默认映射在 `enemy_visuals`。改变区域映射会影响该区域使用此职业的普通敌人。[外观选择](../../scripts/models/expedition.gd)
- **加敌人或换首领**：改变出场数量、位置或强度，编辑 `stage_templates[].waves[].enemies[]`。首领需由波次标记 `boss`，并由对应区域的 `boss_visuals` 选择形象。若确需新增战斗职业，还要扩展战斗内核支持的 `class_id` 和行为。[波次与出场校验](../../scripts/models/expedition_catalog.gd)
- **补图鉴**：按外观 ID 编辑角色详录和需要的短文。魔物卷从波次推导名单与出没地点。素材库能预览、实际战斗能遇到、图鉴显示资料是三个独立的检查点。

## 6. 正式远征关卡 · 第十一关

`stage_011` 是第三区域的第一个关位。当前 10 个区域共用 5 个关位模板，第五个为区域决斗。第十一关套用第一个模板，并在布局表里覆盖为 `layout_moated_islet`。[关卡组合与编号](../../scripts/models/expedition.gd) · [布局分配](../../data/expedition/layouts.json)

| 想改什么 | 文件和影响范围 |
| --- | --- |
| 只换第十一关棋盘 | 在 `layouts.json` 的 `by_stage.stage_011` 指向 `maps` 中的布局 ID。新布局先加入 `maps`。直接修改共享布局还会影响其他使用它的关卡，例如 `stage_026`。 |
| 改本关波次 | 在 `campaign.json` 的 `stage_overrides.stage_011` 保存完整模板。缺少专属条目时按关位读取 `stage_templates[0]`。删除专属条目即可恢复继承。预备布阵、实际出战、魔物出没记录及启动校验共用这条解析路径。 |
| 扩充一个区域 | 在 `regions` 追加区域数值与名称，并按同一顺序补 `region_enemy_visuals` 和 `boss_visuals`。运行时据此生成五个连续关号。核对词典地域、逐关美术和舆图覆盖，以及固定 10 区／50 关的美术验收。 |
| 改每区关数 | 当前编号、模板数、默认布局槽和决斗关位都依赖每区五关。变更前评估已发布 `stage_NNN` 与存档首通记录的映射，再调整生成器、契约和测试。[布局与关位校验](../../scripts/models/expedition_catalog.gd) |

## 7. 关卡美术 · 第十一关的战场和舆图

同一个 `stage_011` 打通三个视图。只换其中一层时，另外两层的定义可直接复用。

| 玩家看到什么 | 第十一关的实际关联 | 新增或修改入口 |
| --- | --- | --- |
| 战斗中可通行的棋盘 | `stage_011 → layout_moated_islet` | [layouts.json](../../data/expedition/layouts.json) 的 `by_stage` 选择布局，`maps` 定义几何、驻守区等。缺少逐关覆盖时按 `default_by_slot` 取默认布局。 |
| 战斗中的地表、背景和光照 | `levels.stage_011.theme = art_shrine`，本关另设 `effects.profile = dusk` | 复用主题只改 [assignments.json](../../data/map_art/assignments.json)。新增主题先在 [themes.json](../../data/map_art/themes.json) 定义配方，再分配给关卡。若引入新布景，按 `dressing` 核对 [scene_expansion.json](../../data/map_art/scene_expansion.json) 及相应图集资源。新增专属棋盘图集时还要接入[战场素材构建](../../tools/backgrounds/build_battle_biomes.py)。加载与逐关覆盖见 [BoardArtLibrary](../../scripts/battle_art/board_art_library.gd)。 |
| 远征舆图上的可选地标 | `stage_011 → expedition_ruins_outpost`，属于第三组地貌，`art_index = 10` | 地标原图由[图标清单](../../assets/ui/icons/source/catalog.json)定位。[编译器](../../tools/icons/build_expedition_landmarks.py)按地域与关位打包，写入[地标索引](../../assets/ui/icons/frames/expedition/landmarks.json)及图集。编译器从[地域制作表](../../archive/sources/backgrounds/authoring/source/expedition/biomes/regions.art.json)读取地域前缀及顺序。扩充地域需同步舆图地貌层与[地域范围](../../assets/backgrounds/metadata/expedition/regions.json)，流程见[舆图美术规范](../UI/expedition-art-catalog.md)。 |

**需要分别登记的是关卡与布局、关卡与战场主题，以及舆图地标素材。** 地标索引、图集坐标和哈希随编译生成。核对战场时用[关卡美术编辑器](../battle/MAP_ART_EDITOR.md)，核对舆图时用[舆图美术预览场景](../../scenes/dev/previews/expedition_art_gallery.tscn)。

## 8. 营地邻里与信物 · 阿铃的算盘

用 `innkeeper_osuzu` 定位 [camp_npcs.json](../../data/camp_npcs.json) 中的邻里，再查 `keepsakes` 的 `ks_innkeeper_osuzu`。信物通过显式字段 `npc_id: "innkeeper_osuzu"` 绑定赠予者，自身 ID 用于查正式名「木算盘」。

- 新邻里在 `base` 或 `extra` 登记资料。在 [Glossary](../../scripts/contracts/glossary.gd) 的 `NPC_NAMES`、`NPC_TITLES` 以相同 NPC ID 登记正式名和头衔。按角色需要补作息、对话、互动配置。邻里卷从此目录自动收录。
- 新信物在 `keepsakes` 定义来源、效果和展示，在 `Glossary.KEEPSAKES` 以信物 ID 登记正式名。加载器核对两边 ID，现有数量检查也要随扩容更新。[目录绑定](../../scripts/models/gameplay_catalog.gd) · [邻里与信物说明](../gameplay/CAMP_NPCS.md)
- 面向玩家的对白、物品说明和提示遵守[情谊保密规则](../GLOSSARY.md)。用反应、关系称号表达变化，具体点数、增减量和倍率只供内部逻辑使用。

## 9. 锻件 · 铁壁铭

在 [forge_workshop.json](../../data/forge_workshop.json) 的 `inscriptions` 查 `ironwall`。该 ID 连接材料和各阶效果、`Glossary.INSCRIPTIONS` 中的「铁壁铭」以及[铭刻说明](../../data/copy/inscription_descs.json)。新增铭刻先登记这三处，再检查效果是否能由现有锻造坊逻辑处理。

**物品卷另有条目 ID**。铁壁铭用 `ins_ironwall` 作卷内 ID 和图标 ID，用 `forge_kind: "ironwall"` 指回锻造坊种类。新增时按这个关系补[物品卷目录](../../scripts/models/codex_item_catalog.gd)和[图标映射](../../scripts/views/shared/item_icons.gd)。锻件沿用自身的锻造坊定义。

## 核对与验收

- 对照本文示例，可用 `rg -n 'timber_bundle' data scripts tests` 找出定义、引用、图鉴副本和测试。关卡按 `stage_011`、`layout_moated_islet`、`art_shrine` 三个键分别查找，才能看到共享范围。
- 数据与文案改动运行 `python3 tools/check_glossary.py --docs` 和项目对应回归。新增正式名后运行 `python3 tools/sprite_cleanup/sync_character_names.py --check` 核对工作簿同步结果。素材及路径改动按[素材规范](../ASSET_ORGANIZATION.md)依次做布局检查、Godot 导入与全量回归。舆图另有 [check_expedition_art.py](../../tools/check_expedition_art.py) 检查地标数量、索引与图集。
- 用隔离存档实际走一次目标流程，例如购买 → 拆封 → 查看物品卷，或舆图选关 → 开战遇敌 → 查看魔物出没记录。命令与存档隔离方式见[检查与验收](testing.md)。
