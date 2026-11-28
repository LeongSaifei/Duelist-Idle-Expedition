# 随身行囊、万屋商铺与全套物品图标

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [兵装锻坊](forge-workshop.md) · [现行养成与经济规则](../gameplay/GROWTH_RULES.md) · [素材整理规范](../ASSET_ORGANIZATION.md)

随身行囊（`scenes/ui/pages/bag_page.tscn`）与万屋商铺（`scenes/ui/pages/shop_page.tscn`）分别通过桌面营地顶栏 **「行囊」（快捷键 `B`）** 与营地街景 **「万屋」入口（快捷键 `0`）** 打开，严格运行于 `1120 × 700` 无顶栏全幅固定画布，存档演进至 `SaveStore.CURRENT_VERSION = 15`（v12 → v13 补齐 `camp_hub`，v13 → v14 补齐 `inventory` 与 `shop`，v14 → v15 补齐床之间陈设 `displayed_curios`、珍藏锁 `locked_items`、新获提示 `unseen` 及 `drum_wins` / `temper_ready` 增益计数，旧档无损迁移）。

商品、珍玩陈设和货架数值来自 [bag_shop.json](../../data/bag_shop.json)。启动会检查商品 ID、折扣候选和库存范围，交易由 `ShopTransactions` 校验与结算。

## 1. 全套和风像素物品图标体系

- **通用 24×24 导航图标**：在 `assets/ui/icons/source/catalog.json`（`camp` 分类）包含 `bag`（行囊）与 `shop`（万屋）两枚 24×24 分层 SVG 原图及 16 帧 48×48 像素悬停动画（`tools/icons/generate_samurai_icons.py` + `build_samurai_icon_animations.py` + `compile_pixel_icons.gd`），接入 `UI.icon("bag")` / `UI.icon("shop")` 与深浅面自动适配。
- **46 枚 `32 × 32` 物品像素图标图集**：由 `tools/ui/generate_item_and_shop_art.py` 离线生成 `assets/ui/samurai/items/item_icons_atlas.png`（`256 × 192`，`TEXTURE_FILTER_NEAREST`），经 `scripts/views/shared/item_icons.gd`（`ItemIcons.texture(id)`）缓存裁剪，完整覆盖：
  - **8 种资材**：金币、木材、铁锭、兽皮、星尘、灵灰、琥珀、秘银；
  - **10 款常备消耗补给**：干松木捆、时之沙漏、招财御守、百工材箱、洗练木符、寻珍军令、**淬锋玉砂**（刀铭铸造/精锻专属材料减半，最多叠 3 次）、**祈候线香**（依实时营地天时祈得对应金木与专属材料，支持批量燃香且不改动真实天时）、**雅客茶帖**（免费换新招贤馆且不占每日免费额，必出一名含「出众」天赋的旅人）、**军阵鼓令**（3 场远征胜局保护出征队战备药油不扣次，败退不耗）；
  - **4 款常备邻里风物礼盒**：宇治茶匣、京果礼盒、名匠砥石（11 位匠师额外 +48 情谊）、桧木福犬；
  - **10 款风雅珍玩**（6 款远征古器 + 4 款四时珍玩）：青瓷香炉、莳绘印笼、唐锦茶入、琥珀根付、古镜残片、金箔折扇、樱雪团扇、流萤竹笼、红叶漆梳、霜雪勾玉（远征胜利与决斗关确定性掉落，支持 **「床之间」最多 3 件陈设 + 4 组雅赏套组共鸣 + 当令翻倍** 与高价寄售）；
  - **10 款兵装与药油**：锻坊 6 款实体刀铭徽记与 4 款釉陶战备药油瓶；
  - **4 款四时风物补给/礼盒**：樱饼木盒、硝子风铃、桂花秋酿、柚香炭包；
  - **36 枚挚友信物像素图标**：由 `scripts/views/camp/camp_npc_keepsake_icons.gd`（`ItemIcons.texture("ks_*")` 透明代理）覆盖 18 种和风器物剪影 × 36 位满级邻里专属色板（详见 [营地邻里、活态小人与挚友信物](../gameplay/CAMP_NPCS.md)）。

## 2. 随身行囊（`BagPage` · 和风桐木榫卯百宝匣）

- **空间结构**（[bag_page.gd](../../scripts/views/shop_bag/bag_page.gd)、[shop_craft_chrome.gd](../../scripts/views/shop_bag/shop_craft_chrome.gd)）：顶部匣槽竹木索引札（`全部 · 资材 · 补给 · 礼盒 · 珍玩 · 信物 · 兵装`，支持 `Q / E` 步进切换与未阅小点提示）+ 右上当前生效增益/金币与「图鉴 ›」「万屋 ›」直达；左侧为 6 列凹刻桐木多宝格（`PaulowniaCubbyCell`，带内凹木榫阴影、品级锦缎袱纱座垫、`48 × 48` 整数近邻像素图标、左上黄铜珍藏锁与新获朱金点、右上木刻角牌 / 朱砂圆印 `佩` / 鎏金圆印 `陈`）。
- **「床之间」珍玩陈设与套组共鸣**：切入 **「珍玩」** 分类时，多宝格上方自然展开 3 格 **「床之间（X/3 · 已识 Y/10）」** 暗胡桃木陈设条（点击即取下）与实时生效的套组共鸣/总加成摘要。10 件珍玩各有单件常驻增益（4 件四时珍玩于当令季节陈设效果翻倍），同脉组合可触发 4 组共鸣（**茶席清赏**、**金漆博物**、**星琥寻幽**、**四时风雅**），并自动锁住最后 1 件不可在万屋误售（多余珍玩仍可照常寄售或一键清仓）。
- **珍藏锁、未阅点与批量使用**：实体物品详情顶栏提供静默「锁定 / 已锁」开关（`bag_toggle_lock`），上锁后行囊快捷寄售、万屋寄售与批量清仓均自动跳过；新入袋物品自动带新获小点（`unseen`），点击即销（`bag_mark_seen`）；干松木捆、百工材箱与祈候线香均支持 `×1 / ×5` 批量启用。
- **全游静默就地联动（无常驻冗余控件，仅持有或生效时显现）**：
  1. **远征舆图与结算**（`expedition_page.gd` / `expedition_battle_layer.gd`）：底部队伍托盘药油旁按需浮现 **「符令」** 菜单，一键佩带招财御守 / 寻珍军令 / 军阵鼓令；凯旋战报内拾得珍玩以可点像素签呈现（「新收录」标记，点击经 `select_item_by_id` 直达行囊对应珍玩），并标示招财/寻珍/鼓令护油触发状态。
  2. **居所成员天赋**（`game_view.gd`）：持有洗练木符时，成员档案天赋栏按需浮现「木符洗练（余 N）」按钮直接施符。
  3. **全场景营地邻里**（`camp_npc_quick_menu.gd`）：持有礼盒时，全 9 处互动场地（庭院、库房、招贤馆、居所、演武道场、功绩阁、茶亭、兵装锻坊、万屋）的邻里漆木小茶托按需浮现「行囊赠盒」一键直赠（自动标注匠师 `+48★` 与当令 `+52` 加成）。
  4. **兵装锻坊刀铭台**（`forge_page.gd`）：持有淬锋玉砂或已撒炉时，刀铭刃架与新铸图谱按需浮现玉砂省半料状态条与「撒淬锋玉砂」按钮。
  5. **本阵招贤馆**（`camp_management.gd`）：持有雅客茶帖时，招贤馆顶栏换批钮旁按需浮现「递雅客茶帖 · 余N」。

## 3. 万屋商铺（`ShopPage` · 嵌入本阵第 5 子厅 + 560×350 室内舞台与差异化拟物工位）

- **与本阵五厅交互统一**：`ShopPage` 经 `CampPage.bind_shop_panel()` 嵌入为本阵第 5 子厅（`active_drawer == "shop"`），共用本阵 `RoomTopBar`（左上 `庭院` 通行札、右上五枚木雕挂札）、障子门转场、`Q/E` 五厅轮切、`←/→` 或 `A/D` 工位步进与 `Esc`/右键逐层退回；快捷键 `0` 或点击桌面营地条/本阵庭院「万屋」均统一进入本阵万屋子厅。
- **离线像素画卷 + GPU 光影 + 3× 清晰掌柜**：`tools/ui/generate_item_and_shop_art.py` 离线绘制 `assets/ui/samurai/shop/yorozuya_{base,tier_mid,tier_high}.png`（透明高窗木格随昼夜/四季/月相动态合天幕与明月，随营火 Lv.5 / Lv.8 解锁双提灯、达摩、金屏风与招财猫），配 `assets/ui/shaders/shop_interior.gdshader` 量化暖灯与窗光斜柱；**3× 整数倍 `NEAREST`（`84×108`）活态掌柜阿铃（`innkeeper_osuzu`）** 自然立于杉木算盘柜台后（含眨眼/呼吸/互动表情），点击弹出统一复用的 `CampNpcQuickMenu` 漆木小茶托（顶栏嵌 `购−X% 售+X%` 角标、万屋专属 `对账品茗` 动作、头顶和纸气泡与 `+N 情谊` 浮字），每级情谊提供 **购价 −3% 与寄售 +3%**，情谊来源各最多 15 个百分点。叠加信物及珍玩陈设后，常规购价折扣封顶 24%，寄售加成封顶 28%。特惠货架折扣独立乘算。展开 696px 宽幅工位时镜头流畅左推框出阿铃，顶沿切为双麻绳垂挂的精简二字悬檐木额（`特惠 · 百货 · 寄售`，行商日自动追加 `行商`）。
- **四大差异化拟物交易工位**（[shop_page.gd](../../scripts/views/shop_bag/shop_page.gd)、[shop_craft_chrome.gd](../../scripts/views/shop_bag/shop_craft_chrome.gd)）：
  1. **今日特惠摊（`daily` · 暖帘绯毡长案）**：顶部竹竿 + 5 幅微风轻摆绀青暖帘（`万·屋·今·日·恵`），下方绯红毛毡金边长案并列 4 座黑漆陈列台，红绳垂挂杉木折价木札与铜钉和纸价牌，售罄盖「完売」朱砂方印，底栏配手摇黄铜招财福铃「招来新货」（每日限 5 次），严禁出现秘银。
  2. **常备百货架（`staples` · 多层厚杉木多宝格）**：带木托榫的实体杉木货架分陈「行军补给 · 5品」「营地秘器 · 5品」与「邻里风物 · 4品」，器物稳坐层板、层板前缘钉挂和纸价牌，下接数量选择（`×1 / ×5`）与购入按钮。若本次购入会超过库存上限，结算栏保留带图标的价格，并提示减少数量。库存已满时提示先腾出空间。
  3. **寄售柜台（`sell` · 绀布黄铜天平账房案）**：绀青账台布左置 3 列凹刻「鉴物木盘」（左上单价牌 + 右上持有数），右置实时随估价倾角的 **黄铜天平**（左盘托器物、右盘叠小判金）与盖「大福」水印的和纸大福帐单，支持「清冗余珍玩（每种保留 1 件收藏）」一键变现；全品类严格遵守零套利数学约束且严禁出售秘银。
  4. **行商特惠摊（`caravan` · 行商集市日按需出现）**：整合营地历书「行商集市」当日限量 3 笔特惠（`supply` 折价急料、`barter` 优率易货、`curio` 特酿药油或秘银匣），经 `camp_caravan_buy` 校验成交，非行商日完全隐匿。
- **摊位手绘浮签**。这是[悬停提示规范](design-principles.md#tooltip-悬停提示)中明确保留的舞台交互。今日特惠摊、常备百货架和寄售柜台共用 [`ShopStage._sync_hover_slip()`](../../scripts/views/shop_bag/shop_stage.gd)。名札与交互区相距 `8px`，上方空间不足时移到下方，靠边时向内收。悬停只显示名札，移出即收起。行商集市日可点击顶部「行商」吊签进入。
- **器物微音效与即时落印**：`scripts/views/shared/ui_audio.gd` 新增程序化算盘拨珠（`abacus_clack`）、招财福铃（`lucky_bell`）与桐箱铜扣（`chest_latch`），每次交易附朱砂方印反馈（严格响应「减少动态效果」）。

## 4. 验证与隔离预览

```sh
python3 tools/ui/generate_item_and_shop_art.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/ui/preview_bag_shop.gd -- --smoke-test
```

预览使用隔离存档，10 张实机截图输出至 `.local/artifacts/bag-shop/`。
