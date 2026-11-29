# 远征关卡 · 布局与美术方案

[战斗导航](README.md) · [关卡美术编辑器](MAP_ART_EDITOR.md) · [战斗表现](COMBAT_PRESENTATION.md)

50 个正式关卡共用 13 张布局，美术库提供 30 套可选方案。布局决定尺寸、通行和驻守位置，方案决定地表、岸线、地标、背景和光照。同一方案放到无河布局上，湿岸与桥面会随实际地形调整。

正式关卡按顺序编号，显示为第一关至第五十关。配置使用 `stage_NNN`、源布局 ID 和 `art_*` 方案 ID。运行时以 [逐关配置](../../data/expedition/stages/) 为准。[关卡与美术 Excel](expedition_ids.xlsx)保留作历史编排参考。

## 舆图地域与战场美术

配置正式关卡时，从所在地域的下列方案中挑选，让进场后的地貌和氛围延续舆图。每个方案后标注当前使用它的关卡。此表是美术维护约定，编辑器和游戏仍允许使用美术库中的任意合法方案。每关可按需要独立调整光照和种子。

| 舆图地域 | 对应的战场美术与当前关卡 |
| --- | --- |
| 风林（1–5） | 樱山薄雾 `art_spring_shrine`（1），林间山径 `art_summer_grove`（2、4），苔石旧径 `art_overgrown`（3、5） |
| 秋原（6–10） | 垄田远丘 `art_hay_meadow`（6、8），连绵草坡 `art_wind_steppe`（7、9），白垩采台 `art_fossil_quarry`（10） |
| 古迹（11–15） | 砂庭神社 `art_shrine`（11），苔石旧径 `art_overgrown`（12、14），秋岭古寺 `art_autumn_court`（13），月下石庭 `art_moonlit_shrine`（15） |
| 苇泽（16–20） | 溪谷残院 `art_river_sanctuary`（16），湖汊与莲洲 `art_lotus_backwater`（17、19），苇沼栈庭 `art_reed_marsh`（18、20） |
| 菌窟（21–25） | 幽菌石窟 `art_fungal_karst`（21–25） |
| 晶洞（26–30） | 苍晶回廊 `art_crystal_depths`（26–30） |
| 霜林（31–35） | 霜林哨庭 `art_frost_forest`（31、32、34、35），雪岭寒松 `art_winter_shrine`（33） |
| 雪岭（36–40） | 冰瀑与刃脊 `art_glacial_cirque`（36、39），雪岭关台 `art_snow_pass`（37、40），雪岭寒松 `art_winter_shrine`（38） |
| 岩谷（41–45） | 玄岩营垒 `art_basalt_rift`（41、43），玻岩断崖 `art_obsidian_flow`（42），破火山口 `art_cinder_caldera`（44、45） |
| 古垒（46–50） | 古垒残垣 `art_ashen_fortress`（46、48、50），窑烟与陶土坡 `art_kiln_yard`（47、49） |

## 桥、陆路与岸线

普通战场从已解析的通路读取格坐标、方向和跨度。每一格铺一段桥身或压实路面，多格跨度沿行进方向续接。桥脚和渐隐的入口只落在相邻普通陆格，绕开定点格、手绘覆盖格与其他通路。陆路仅在侧面贴水的位置出现湿岸。旧地图沿用原有的保守通路识别。编辑器明确指定木桥或石桥时，使用当前方案对应材质的桥身和桥脚。

第四关苇沼继续使用渡口绘制程序。其余 29 套的桥身结构、地面沉积物和基色登记在 `tools/backgrounds/battle_crossing_art.py` 的 `DESIGNS` 中。例如竹林使用纵向绑扎竹排，窑场使用带拱眼的砖桥，冰斗使用有分叉裂纹的连续冰面。桥身以每格 48 像素制作，两种方向分别计算左上方受光和右下方接触阴影。运行 `python3 tools/backgrounds/build_battle_biomes.py` 可重建方案图集与索引。战斗和地图编辑器共用该图集。

## 水面、流向与河口

布局没有标高或流向字段。美术层先把水格和桥下水格连成水域，陆路与定点格保持干燥。每片水域单独计算到出口的沿河距离，再从相邻格的距离差得到水纹的行进方向。封闭水塘只显示局部反光。多个方向都开口时，按南、东、西、北的顺序选择下游边；仅朝北或朝西的单一开口视为入水口。河道折回同一边且两处开口分离时，第一处作入口。这个约定仅供绘制使用。

河口延伸面裁到实际岛缘。只有下游延伸面与崖顶重合的边段生成落水，上缘收光与垂直水幕共用端点。水域和流向缓存在地图坐标中，缩放、平移和切换光照复用缓存。关闭动态时水面和水幕停在同一时刻。

每套方案的 `render.water` 内含 `motif`（水面画法）、`speed`（流动速率）、`scale`（纹理频率）和 `shore`（岸边效果的格宽）。例如 `bamboo` 组合竹影、浅滩卵石和分叉尾流，`ice_shelf` 按到干岸的距离生成固定冰沿，`prism` 把矿物切面的倒影打碎在暗水里。水面着色见 `river_water.gdshaderinc`，河口水幕见 `island_mass.gdshader`。配方随美术方案加载。

## 岛缘与岩壁

每套方案的 `escarpment` 图有 384 × 120 像素。上部 24 行从地表向外绘制岛缘，下部 96 行从同一条边向下绘制剖面。两面共用沿岛周长计算的横坐标，转角上的竹鞭、雪壳和晶脉能接到下方岩壁。河口来自布局的边界水格。干土外缘在河口收窄，岛体下方仍留出落水的断面。

绘制配方在 `tools/backgrounds/battle_escarpments.py`。苇沼由 `build_marsh_ferry.py` 登记，其余方案由 `build_battle_biomes.py` 登记到各自现有的素材清单。河岸继续读取独立的岸带和水边岩层素材。开启着色效果时，岩壁接收场景光色和底部雾衰减；静态渲染也使用同一张剖面图。

## 可选美术方案

每套方案直接指定飘落物（`weather`）、地表效果（`ground_cover`）和通用外围树种（`rim_tree`）。选定方案时一并载入。夜间萤火仅在月夜光照下出现；配置为「萤火」的方案在其他光照下也会发光。薄霜集中在岛缘，花瓣和落叶用于支持这些点缀的地面或水面。

浪沫从实际水格旁的岸线起落，无河地图没有浪沫或潮线藻屑。苇沼雨幕下的枯苇也只落在岸边。沙丘与盐坪的砂粒沿地面横移，草甸的飞穗有起伏，纸屑翻面时会变窄，窑火的余烬上升后熄灭。新增地表点缀跟随地图种子，避开桥、陆路、定点格和手绘覆盖格。暂停动态时，可保留当下的画面。

| 美术方案 ID | 地面风格 | 背景设定 | 时段 | 飘落物 | 地表效果 |
| --- | --- | --- | --- | --- | --- |
| `art_shrine` | 木与砂庭 | 富士和纸 | 清晨 | 枫叶 | 落叶点缀 |
| `art_overgrown` | 苔石山径 | 青山远岫 | 清晨 | 夜间萤火 | 无额外覆盖 |
| `art_spring_shrine` | 木与砂庭 | 樱山薄雾 | 清晨 | 落樱 | 花瓣点缀 |
| `art_summer_grove` | 苔石山径 | 青山远岫 | 白昼 | 夜间萤火 | 无额外覆盖 |
| `art_autumn_court` | 杉木演武台 | 秋岭古寺 | 黄昏 | 枫叶 | 落叶点缀 |
| `art_winter_shrine` | 青灰石庭 | 雪岭寒松 | 白昼 | 轻雪 | 岛缘薄霜 |
| `art_moonlit_shrine` | 青灰石庭 | 青山远岫 | 月夜 | 夜间萤火 | 无额外覆盖 |
| `art_mist_valley` | 木与砂庭 | 樱山薄雾 | 清晨 | 落樱 | 花瓣点缀 |
| `art_reed_marsh` | 苔痕旧栈 | 苇沼栈庭远景 | 清晨 | 细雨 | 岸边枯苇 |
| `art_fungal_karst` | 岩窟石地 | 幽菌石窟远景 | 清晨 | 浮游孢子 | 无额外覆盖 |
| `art_crystal_depths` | 青灰石庭 | 苍晶回廊远景 | 月夜 | 萤火 | 无额外覆盖 |
| `art_frost_forest` | 苔石山径 | 霜林哨庭远景 | 清晨 | 轻雪 | 岛缘薄霜 |
| `art_snow_pass` | 青灰石庭 | 雪岭关台远景 | 白昼 | 轻雪 | 岛缘薄霜 |
| `art_basalt_rift` | 玄岩裂台 | 玄岩营垒远景 | 黄昏 | 轻灰 | 落叶点缀 |
| `art_ashen_fortress` | 残院旧石 | 古垒残垣远景 | 清晨 | 轻灰 | 落叶点缀 |
| `art_river_sanctuary` | 残院旧石 | 溪谷残院远景 | 清晨 | 飞絮 | 无额外覆盖 |
| `art_crescent_dunes` | 风纹砂地 | 沙丘地平线 | 白昼 | 贴地飞砂 | 细砂波脊 |
| `art_tide_pools` | 青灰石庭 | 海蚀柱与潮线 | 清晨 | 浪沫 | 潮线藻屑 |
| `art_cinder_caldera` | 玄岩裂台 | 破火山口 | 黄昏 | 浮火星 | 熔渣碎屑 |
| `art_wind_steppe` | 草甸表土 | 连绵草坡 | 白昼 | 飞穗 | 散落秸秆 |
| `art_salt_pan` | 风纹砂地 | 盐湖台地 | 清晨 | 贴地飞砂 | 结晶盐花 |
| `art_shingle_inlet` | 青灰石庭 | 砾滩岬湾 | 白昼 | 浪沫 | 潮线藻屑 |
| `art_obsidian_flow` | 玄岩裂台 | 玻岩断崖 | 清晨 | 轻灰 | 熔渣碎屑 |
| `art_hay_meadow` | 草甸表土 | 垄田远丘 | 白昼 | 飞穗 | 散落秸秆 |
| `art_lotus_backwater` | 苔石山径 | 湖汊与莲洲 | 清晨 | 夜间萤火 | 无额外覆盖 |
| `art_fossil_quarry` | 青灰石庭 | 白垩采台 | 白昼 | 无飘落物 | 无额外覆盖 |
| `art_paper_yard` | 杉木演武台 | 桑林与晒纸坡 | 清晨 | 翻飞纸屑 | 桑皮纸纤 |
| `art_tea_terraces` | 草甸表土 | 云下茶垄 | 白昼 | 飞絮 | 碎茶叶 |
| `art_glacial_cirque` | 青灰石庭 | 冰瀑与刃脊 | 白昼 | 轻雪 | 岛缘薄霜 |
| `art_kiln_yard` | 残院旧石 | 窑烟与陶土坡 | 黄昏 | 浮火星 | 熔渣碎屑 |

![同一曲流地图上浪沫、飞砂、纸屑与火星的实机动态对照](images/battle-ambient-motion.webp)

### 四种光照的实机对照

30 套方案各有清晨、白昼、黄昏、月夜四档。上表的「时段」是进入关卡时的默认值。在美术工作区更改「光照」并保存到关卡时，关卡只记录 `effects.profile` 覆盖。每个方案的 `render.lighting` 保存四档各自的环境光色（`ambient`）、主光色（`key`）和主光强度（`strength`）。例如盐壳和积雪在白昼使用较低的直射强度，黑曜岩在月夜保留较强的棱面反光。洞窟远景按时段受光，天空中的日月仅出现在露天场景。

以下五张图覆盖全部 120 个组合。每行是一套方案，四列依次为清晨、白昼、黄昏和月夜。所有画面取自同一张曲流布局，固定战斗快照、镜头、种子和表现时钟。[对照图一](images/battle-lighting-1.jpg) · [对照图二](images/battle-lighting-2.jpg) · [对照图三](images/battle-lighting-3.jpg) · [对照图四](images/battle-lighting-4.jpg) · [对照图五](images/battle-lighting-5.jpg)

### 六套方案的材质识别点

| 关卡 | 方案 | 材质与场景识别点 |
| --- | --- | --- |
| 第十七、十九关 | `art_lotus_backwater` | 压有浅弧纹的湿泥、沿水际生长的莲叶；风中起伏的莲梗呼应远处浅洲 |
| 第十关 | `art_fossil_quarry` | 采石台的页层延伸至岛壁；倾斜岩板上露出有肋纹的螺旋化石 |
| 编辑器预览 | `art_paper_yard` | 竹帘编纹、晾纸架与抄纸框；纸张迎风掀动，桑林山坡间也有晒场 |
| 编辑器预览 | `art_tea_terraces` | 茶垄随山势弯曲，小径穿过茶园；岛缘有修剪过的茶树与采茶篓 |
| 第三十六关 | `art_glacial_cirque` | 蓝冰应力纹、断裂的冰唇和多面冰塔；刃脊在后景围成盆地 |
| 第四十七关 | `art_kiln_yard` | 熟料碎片和炭灰散落在夯土地面，窑口带有局部火光，旁边堆着陶罐 |

同一曲流布局、相同镜头，各用方案预设时段。正式关卡引用的布局见逐关配置的 `board` 字段。

![六套新增美术方案的全岛实机画面](images/battle-valleys.jpg)

### 同一张曲流图上的四套备选方案

下面四格使用 `layout_oxbow`、同一个种子、相同战斗时刻和全岛镜头。上游是木桥，下游是陆路，两边各有一处定点格。在正式远征中，第二十八关使用 `art_shingle_inlet`，第三十一关使用 `art_hay_meadow`，第四十三关使用 `art_salt_pan`，第四十四关使用 `art_obsidian_flow`。

![同一曲流布局上的盐坪、砾滩、黑曜岩和刈草场](images/battle-recipe-variants.jpg)

## 正式战斗布局

正式布局宽 10 至 12 格，高 8 至 9 格。50 关中有 23 关按区域槽位读取默认布局 `camp_road` 或 `pass`，另外 27 关通过 `by_stage` 指定布局。下表五张布局均为 10 × 8 格。

| 布局 ID | 通行方式与定点 | 正式关卡序号 |
| --- | --- | --- |
| `layout_wide_ford` | 两格宽的主河，上游用长桥连岸，下游有两格宽的陆路 | 17、28、38 |
| `layout_oxbow` | 河道在中段向东折，上游桥和下游陆路错开，两岸各设一处驻位 | 19、32、43 |
| `layout_braided_channels` | 双河夹一条洲地，两条横向通路各经过一段桥面和一段陆路，外岸各有一处驻位 | 22、34、44 |
| `layout_headwaters` | 两支短溪从南北边界进入，各有一桥，溪头之间留有天然陆路 | 23、36、47 |
| `layout_watch_lines` | 无河开阔地，两方部署区各有两个定点格，两侧驻位上下错开 | 16、31、46 |

下图固定 `art_shingle_inlet` 与镜头。右下角的 `pass` 是原有单河布局，可对照河宽、桥的位置以及两岸之间的干地。

![相同砾滩方案下五张新布局与原有单河布局的实机对照](images/battle-layout-variants.jpg)

下面六张岛屿布局各用于两关。选图时可以先看两军之间有几条路，再看桥的长度、方向和天然陆路的位置。

| 布局 ID | 尺寸 | 路线特点 | 正式关卡序号 |
| --- | --- | --- | --- |
| `layout_diagonal_reach` | 11 × 8 | 河从西岸折向东南，河弯处设南北向短桥，下游另有东西向陆路 | 12、39 |
| `layout_moated_islet` | 10 × 8 | 水壕围住中央小洲，西桥和东侧土径通入内洲，也可沿外围陆地绕行。西北、东南各有一个定点格 | 11、26 |
| `layout_delta_fan` | 11 × 9 | 一条主河向南分汊。上游一桥直达对岸，下游先经过西汊陆路，再经东汊木桥 | 18、42 |
| `layout_tidal_inlet` | 12 × 9 | 海湾从南端切入，横跨四格的长桥连通两岸，湾头以北有开阔陆路。西北岸设一个定点格 | 21、41 |
| `layout_twin_basins` | 11 × 9 | 南北两座封闭水潭之间留出一格宽的横堤，两潭外围也能步行，全图无桥 | 13、33 |
| `layout_staggered_isles` | 11 × 8 | 西桥落在狭长河洲上，沿洲向南转一次才能接东桥；南侧另有横贯两汊的陆路 | 24、48 |

六张实机图使用同一套砾滩美术 `art_shingle_inlet`。可以对照斜川的纵桥、潮湾的四格长桥和双潭之间的天然堤岸。

![六张岛屿布局在砾滩方案下的全岛实机对照](images/battle-island-crossings.jpg)

## 配置一关

1. 在关卡配置的 `board` 字段引用[棋盘库](../../data/expedition/layouts.json)中的布局 ID。
2. 在同一关卡的 `art` 字段选择美术主题，可设 `seed` 固定细节。 [第四关示例](../../data/expedition/stages/stage_004.json)
3. 在 Godot 打开 `scenes/dev/battle/combat_preview.tscn`，按 **F6**。顶部可选择地图布局、美术方案和光照。选择方案时先显示其默认光照；单独切换光照会保留当前战斗时刻与镜头。空格暂停，R 重播。

### 布局从文件到战场

正式远征按 `关卡 ID → by_stage 或默认槽位 → maps[布局 ID]` 取得源地图。布局库载入时调用内核的 `Config.normalize_map` 校验尺寸、每行长度、格子编码和通路标注，并把 JSON 中的整数数值转换为战斗内核使用的整数。`Expedition.map_of` 拷贝布局，按**关卡 ID**读取外观分配。这样即使两个关卡的 `map.id` 相同，仍可选择不同美术方案。 [正式远征入口](../../scripts/models/expedition.gd) · [内核地图读取](../../scripts/battle_core/point_circle/config.gd)

| 布局字段 | 读取方式 | 对战场的影响 |
| --- | --- | --- |
| `width`、`height` | 定义列、行数。原点在左上，x 向右，y 向下 | 镜头按尺寸适配，逻辑格始终为正方形 |
| `deployment[y][x]` | `1` 红方部署、`2` 蓝方部署、`0` 禁止部署 | 决定可部署位置，可通行的普通地面也可以禁止部署 |
| `terrain[y][x]` | `.` 普通地面、`#` 阻挡移动、`F` 固定远程位。省略时全图视为地面 | 当前美术把阻挡格画成水面；法师或射手部署在 `F` 上后驻守 |
| `crossings` | 记录桥面和陆路的起点、方向、跨度 | 从同一组可通行格分辨桥和土堤，供桥板、岸线与水面遮罩使用 |

正式远征的队伍槽位和敌方出生点另由战斗编排提供。接入新布局时应检查这些坐标是否在范围内、能否合法部署。宽河、弯河、双河和无河样例均有完整可读的地图数据。 [河型与通路样例](../../tests/fixtures/point_circle/crossing_maps.json)

## 供地图生成器使用的通路标注

战斗地图的 `terrain` 决定通行性和驻守位。生成器在 `map.crossings` 中记录已经生成的过河位置。下面的例子表示从格坐标 (4, 2) 向右的两格桥，以及从 (4, 8) 向右的两格陆路。坐标从零开始，纵向使用 `vertical`，沿 y 递增。跨度受地图实际尺寸约束。

```json
"crossings": [
  {"kind":"bridge","cell":[4,2],"direction":"horizontal","span":2},
  {"kind":"land","cell":[4,8],"direction":"horizontal","span":2}
]
```

该字段是整张地图的完整标注。标注格的原地形必须是 `.`，各段互不重叠。桥下绘水，陆路保留干地，`F` 始终按原坐标显示驻守台。空数组明确指定全图没有桥。编辑器导出的主题只保存外观。

缺少 `crossings` 的旧地图优先读取源文档里的 `visual.bridges`。没有旧桥记录时，仅对贯穿地图的单格宽直水道推断：唯一单格缺口两端都有干岸，两段水流各连续至少两格、直达相对边界，两侧也须全程为普通陆地。弯折、支流、多个缺口和水塘间的狭地保留为陆地；生成器可通过明确标注表达这些位置的桥。

![左上为布局，另外三格为湿地、峡谷和雪地。两座桥与南侧陆路均与源布局相符](images/biome-comparison.jpg)

读图时沿左侧河道向下看：上方横桥有桥板，南侧浅色土堤仍是陆路。右方桥沿纵向铺设。相同的区别在三套方案中均可辨认。

![固定 `art_summer_grove` 方案和镜头设置，在宽河、弯河、双河和无河四种布局下的战场](images/river-layouts.jpg)

这四张图固定使用 `art_summer_grove`。宽河生成六格长桥；弯河下游保留陆路；双河的桥错开；无河图只出现两个定点格。

## 从美术配方到实机像素

1. **解析配方。** 外观库按 `theme` 读取对应的 `art_*` 方案。`Art.settings` 先取通用默认值，再取方案的远景、地表、外围景组、飘落物与光照，最后应用本关明确填写的值。光效按子字段覆盖，例如只改 `effects.wind` 会沿用方案的晨光与雾量。应用方案时，仍保留源地图的旧桥数据。 [外观库](../../scripts/battle_art/board_art_library.gd) · [配方解析与校验](../../scripts/battle_art/board_art_config.gd)
2. **生成像素素材。** 大部分方案由 Pillow 和 NumPy 离线绘制地面、岩层、远景、主体地标和小型陪衬。生成器将图集区域、像素尺寸、脚底锚点和可用的灯光位置写入清单。 `art_reed_marsh` 使用专门的渔具与湿岸生成器。成品随游戏加载，运行时省去逐像素重画整套素材的开销。 [通用方案生成器](../../tools/backgrounds/build_battle_biomes.py) · [湿地生成器](../../tools/backgrounds/build_marsh_ferry.py)
3. **沿布局摆景。** `Layout.build` 逐格收集水域和定点格，再解析桥面与陆路。逻辑水格和视觉水面分开记录，桥下可以有水、桥面仍可行走。渲染器据此放置岸边细节、地面材料和驻守台。湿地另外计算贴合岸线的栈道和泊舟位置。美术种子让相同设置重现相同的纹理变化。 [布局绘制计划](../../scripts/battle_art/board_art_layout.gd) · [湿地摆景](../../scripts/battle_art/marsh_ferry.gd)
4. **分层合成。** 远景、岛体、地面、水、实体、植被、空气与辉光按序合成。Shader 读取布局生成的水岸和材质遮罩，为水纹、接触阴影、薄雾和局部灯光确定作用位置。风、水、落物和动态地标跟随表现时钟； `art_summer_grove` 的水车、 `art_moonlit_shrine` 的浑仪使用八帧动作。角色动画、血条与战斗反馈由独立表现层绘制。 [渲染器](../../scripts/battle_art/board_art_renderer.gd) · [分层与时钟](../../scripts/battle_art/board_art_effects.gd) · [战斗 Shader](../../assets/shaders/battle/)

## 打开与保存

在 Godot 打开 `scenes/dev/battle/map_art_editor.tscn` 后按 **F6**。选择第一关至第五十关中的一关，再选 `art_*` 美术方案。预览读取该关在正式远征中的布局与美术种子。远景、地表、地标、飘落物及地表点缀随方案载入。换到新方案时先预览其默认光照，也可以单独选择清晨、白昼、黄昏或月夜。

滚轮缩放，中键拖动，「全岛视角」按岛面、岩壁和外围景物的实际范围取景，适配宽岛和纵长岛。点「保存样式」后，游戏下次进入该关就会读取新外观。保存前点「还原」可恢复本关已保存的画面。带着修改切关或关闭窗口时，可以选择继续编辑。

关卡分配写入对应的 `data/expedition/stages/stage_###.json` 的 `art` 字段。只调光照会保留旧配置里的局部外观。更换并保存新方案会采用该方案的完整配置，沿用本关种子。地图河流、桥、陆路与定点格始终取自布局。地图制作与独立 JSON 调试可使用[战斗测试台](../../tools/battle_lab/README.md)。

## 后续扩展与验证

| 要增加什么 | 需要维护的内容 |
| --- | --- |
| 新关卡沿用现有地图和外观 | 接入关卡编排，选布局引用，在外观表填写 `theme`。不同关卡可复用同一方案。 |
| 新地图布局 | 在布局库 `maps` 中增加唯一 ID、尺寸、部署行、地形行和完整的通路标注，在 `by_stage` 引用。可在战斗测试台验证独立地图 JSON。 |
| 新美术方案 | 在 `themes.json` 的 `themes` 下添加方案 ID，填写 `weather`、`ground_cover` 和 `rim_tree`。设置 `render.landform`（生成器的地貌画法）、`render.water`（水面着色参数）和可选的 `render.cave_haze`（洞窟薄雾）。制作对应的地面、岩层、远景、地标与锚点；通用程序素材还需在生成器登记并重建图集。若有专用地表着色，补齐 `board_art_effects.gd` 的 `FIELD_FLOORS` 和相应 Shader 分支。编辑器与预览从目录读取方案列表。 |
| 微调某一关 | 在关卡美术窗口选择方案与光照，比较预览，保存到本关。 |

程序生成素材的正式清单位于 [fieldwork.json](../../assets/backgrounds/metadata/map_themes/fieldwork.json) 和 [marsh_ferry.json](../../assets/backgrounds/metadata/map_themes/marsh_ferry.json)。兼容旧场景的原始远景、石材和透明组件仍可从 [地图素材目录](../../assets/backgrounds/metadata/map_themes/README.md) 追溯。重建对应像素素材时，先阅读 [素材整理规范](../ASSET_ORGANIZATION.md)。

```sh
# 按需重建通用方案或 art_reed_marsh 的素材
python3 tools/backgrounds/build_battle_biomes.py
python3 tools/backgrounds/build_marsh_ferry.py
python3 tools/check_asset_layout.py

# Godot 替换为本机可执行文件；在仓库根目录执行
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/battle_art/test_map_themes.gd
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/backgrounds/smoke_map_themes.gd
Godot --path . --script tools/backgrounds/capture_map_crossings.gd
Godot --path . --script tools/backgrounds/capture_map_crossings.gd -- --catalog-layouts
Godot --path . --script tools/backgrounds/capture_map_crossings.gd -- --lighting
```

截图脚本使用战斗内核的真实快照、正式远征渲染器、固定镜头和表现时刻。输出位于 `.local/artifacts/crossings/`。同一复杂布局的全岛图保存在 `complex-<方案 ID>.png`，正常战斗镜头保存在 `combat-<方案 ID>.png`，其余四张按河型命名。主题专项测试检查方案引用、保存往返、正式关卡加载，以及同图换装后的桥面跨度、陆路、定点格和战斗模拟结果。
