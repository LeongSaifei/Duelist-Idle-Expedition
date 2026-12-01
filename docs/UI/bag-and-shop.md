# 行囊、商铺与全套物品图标

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [行囊排版与设计规范](bag-immersion.md) · [商铺设计、排版与接口规范](shop-immersion-spec.md) · [锻造坊](forge-workshop.md) · [现行养成与经济规则](../gameplay/GROWTH_RULES.md) · [素材整理规范](../ASSET_ORGANIZATION.md)

行囊（`scenes/ui/pages/bag_page.tscn`）与商铺（`scenes/ui/pages/shop_page.tscn`）分别通过桌面营地顶栏 **「行囊」（快捷键 `B`）** 与营地街景 **「商铺」入口（快捷键 `0`）** 打开，严格运行于 `1120 × 700` 无顶栏全幅固定画布，存档演进至 `SaveStore.CURRENT_VERSION = 16`（v12 → v13 补齐 `camp_hub`，v13 → v14 补齐 `inventory` 与 `shop`，v14 → v15 补齐床之间陈设 `displayed_curios`、珍藏锁 `locked_items`、新获提示 `unseen` 及 `drum_wins` / `temper_ready` 增益计数，旧档无损迁移）。

商品、珍玩陈设和货架数值来自 [bag_shop.json](../../data/bag_shop.json)。启动会检查商品 ID、折扣候选和库存范围，交易由 `ShopTransactions` 校验与结算。

商铺购入与招货共用 `BagShop.purchase_quote()` 的报价规则。页面按当前营历日显示库存余量、价格与拦截原因，查询保留存档原状。成交时再按当时状态核价并写入当天货架。

## 1. 全套和风像素物品图标体系

- 行囊和商铺通过正式 ID 取图，导航使用 `camp/bag`、`camp/shop`，物品通过 `items/<名字>` 引用独立图或图集切片。见[图标维护指南](../../assets/icons/README.md)。
  - **8 种资材**：金币、木材、铁锭、兽皮、星尘、灵灰、琥珀、秘银；
  - **10 款常备消耗补给**：松木捆、加速沙漏、招财符、材料箱、天赋洗练符、寻宝符、**刀铭省料砂**（刀铭铸造/精锻专属材料减半，最多叠 3 次）、**祈材线香**（依实时营地天时祈得对应金木与专属材料，支持批量燃香且不改动真实天时）、**招贤帖**（免费换新招贤馆且不占每日免费额，必出一名含「出众」天赋的旅人）、**护油战鼓**（3 场远征胜局保护出征队战备药油不扣次，败退不耗）；
  - **4 款常备邻里风物礼盒与定情信物**：茶叶礼盒、点心礼盒、磨刀石（赠予 11 位工匠尤佳）、木雕小狗，以及适龄邻里定情用 **同心红线结**（`red_string_knot`）；
  - **54 款闲趣小物与节庆限定物品**：36 件邻里专属签名小物、6 件可陈设稀有珍品与 12 件节庆限定物品（其中 4 件可陈设于床之间），由 `assets/icons/items/trinket_icons.gd` 经 `assets/icons/items/provider.json` 正式登记入共享图标目录；
  - **10 款风雅珍玩**（6 款远征古器 + 4 款四时珍玩）：青瓷香炉、描金药匣、锦纹茶罐、琥珀挂坠、古铜镜碎片、金箔折扇、樱花团扇、萤火虫竹笼、红叶木梳、雪纹玉坠（远征胜利与决斗关确定性掉落，与可陈设小物共同支持 **「床之间」最多 3 件陈设 + 7 组雅赏套组共鸣 + 当令翻倍** 与高价寄售）；
  - **10 款装备与药油**：锻造坊 6 款实体刀铭徽记与 4 款釉陶战备药油瓶；
  - **4 款四时风物补给/礼盒**：樱花年糕、玻璃风铃、桂花酒、柚香炭包；
  - **36 枚挚友信物像素图标**：由 `assets/icons/keepsakes/keepsake_icons.gd`（`assets/icons/keepsakes/provider.json` 登记）覆盖 18 种和风器物剪影 × 36 位满级邻里专属色板（详见 [营地邻里、活态小人与挚友信物](../gameplay/CAMP_NPCS.md)）。

## 2. 行囊（`BagPage` · 俯视旅人案几与敞开桐木百宝箱）

- **俯视桌案舞台与实时天时光影**（[bag_page.gd](../../scripts/views/shop_bag/bag_page.gd)、[bag_desk_chrome.gd](../../scripts/views/shop_bag/bag_desk_chrome.gd)、[bag_scene_dioramas.gd](../../scripts/views/shop_bag/bag_scene_dioramas.gd)、[bag_desk.gdshader](../../assets/bag/shaders/bag_desk.gdshader)）：取消顶部工具栏与右侧表单框，整幅 `1120 × 700` 铺开一张被窗光与油灯照亮的实木案几。着色器经 `apply_environment_context()` 实时联动营地昼夜（晨曦斜窗格光、暮色琥珀、深夜靛青与油灯暖池）、雨雪窗影及微光尘；右上角静置可点击把玩的 **黄铜旅灯**（点击循环微光 / 暖灯 / 明火三档并播 `lamp_wick`）。
- **三大案头微缩实景舞台**（[bag_scene_dioramas.gd](../../scripts/views/shop_bag/bag_scene_dioramas.gd)）：
  1. **和室微缩床之间壁龛（`TokonomaAlcoveStage` · 珍玩/小物陈设）**：土壁、左侧障子窗影、随营地四季变幻的水墨挂轴（春樱 / 夏竹 / 秋枫 / 冬梅）、右侧原木床柱与胡桃木床板，陈设三座高低错落的黑漆金边几座；10 件珍玩、6 件稀有小物与 4 件节庆重器可以 `48 × 48` 近邻像素立于几座之上，同脉成套触发 **7 组共鸣**（**茶席清赏**、**金漆博物**、**星琥寻幽**、**四时风雅**、**炉边雅趣**、**星野拾趣**、**四时佳节**）并在空中织出金韵丝弧，空座呈现织锦托垫。支持 **先点选中端详、再点或拖离取下** 与直接拖放落座。
  2. **旅人织锦角带与根付丝绦台（`KeepsakeObiStage` · 信物页）**：横向和风暗纹织锦角带配黄铜带留，垂挂朱红 / 鎏金 / 靛蓝三股真丝组纽与水引梅结；佩带信物以实体挂件垂悬绳端并带阻尼物理微摆（减动效开启时静置），空位垂悬黄铜空环等待系挂；同样支持 **先点选中微摆、再点或拖离解扣** 与拖放系结。
  3. **旅人案头静物小景（`DeskStillLifeStage` · 其余分类）**：案头摆放冒烟温茶碗、四季折枝花瓶（雨天加挂晴天娃娃）以及当前生效符令的实体微缩陈设。
- **左侧敞开桐木百宝箱与物理拖拽双轨交互**：箱体上缘嵌入 8 枚木刻/染布隔层抽屉签（`全部 / 资材 / 补给 / 礼盒 / 小物 / 珍玩 / 信物 / 锻件`，支持 `Q / E` 与点击，切层带阻尼滑轨动效与 `drawer_open` 声），箱内为 6 列凹刻锦缎多宝格（`PaulowniaCubbyCell`，选中格改用暖金锦缎衬底、顶部暖光晕、金丝嵌角与器物抬升浮雕，空位以暗刻桐木格子呈现；轻敲空木面可发空木回响）。支持 **物理拿起拖拽 + 单击/快捷键双轨**：拖起器物离匣带高落差投影与弹簧微倾，案头合法落点自动泛暖光——珍玩与可陈设小物拖放至床之间壁龛陈设、信物拖挂至丝绦铜环、可寄售物拖入案角 **拴绳钱囊**（挂出金币牌二次确认防误售，严守不可逆提示，资材一次最多 5 份、其余 1 件）、补给拖放或直接轻点袱纱器物本体触发专属小仪式、指向型物品可直接拖放到成员/邻里/双队木牌。
- **右侧展开袱纱、镇纸折笺与全材质拟音**：器物落座于带自然折角与四角流苏的 **展开织锦袱纱巾**（`AppraisalMatProp`），右上角嵌实体 **黄铜锁扣**（`bag_toggle_lock`，播 `brass_latch`），批量道具按需于右下露出实体竹筹（`×1 / ×5`）。下方 **黄铜镇纸翻角折笺**（`FlipWashiSlip`）正面严格收敛至 2~3 行并压置拉丝黄铜镇纸、暗朱藏印，来源、商铺估价、雅赏套组明细与典藏进度收进右下翘起折角，轻点翻面阅读（`page_flip`，按 `Esc` 翻回正面）。案角陈列削角雕纹 **寿山石朱砂印**、穿红绳削角 **木札通行令牌**（`WoodPassToken`）、**拴绳钱囊** 与轻摇响铃入铺的 **商铺小铜铃**（`GoShopButton`）。`BagRitualFx` 按器物类型播放沙漏 180° 翻转流砂、祈材线香像素青烟、木捆解绳木屑、省料砂星屑、战鼓涟漪与入囊弧线，并由 `UiAudio` 程序化合成 `porcelain_tap / silk_rustle / sand_pour / incense_ignite / pouch_cinch / lamp_wick` 六类材质拟音（严格响应「减少动态效果」与静音策略）。
- **全游静默就地联动（无常驻冗余控件，仅持有或生效时显现）**：
  1. **远征舆图与结算**（`expedition_page.gd` / `expedition_battle_layer.gd`）：底部队伍托盘药油旁按需浮现 **「符令」** 菜单，一键佩带招财符 / 寻宝符 / 护油战鼓；凯旋战报内拾得珍玩以可点像素签呈现（「新收录」标记，点击经 `select_item_by_id` 直达行囊对应珍玩），并标示招财、寻宝和护油状态。
  2. **居所成员天赋**（`game_view.gd`）：持有天赋洗练符时，成员档案天赋栏按需浮现「用符洗练」按钮直接施符。
  3. **全场景营地邻里与茶亭茶案**（`camp_npc_quick_menu.gd` / `camp_neighbor_dossier.gd`）：持有礼盒或闲趣小物时，茶案与全 9 处互动场地的小茶托统一经 `CampNpcs.owned_bag_gifts()` 按需浮现「送礼小物」一键直赠（弹窗按 `★佳节 > ★合拍 > 节庆 > 常规` 排序，并自动保护已锁及独件陈设藏品）。
  4. **锻造坊刀铭台**（`forge_page.gd`）：持有刀铭省料砂或已撒炉时，刀铭刃架与新铸图谱按需浮现省料剩余次数和使用按钮。
  5. **本阵招贤馆**（`camp_management.gd`）：持有招贤帖时，招贤馆顶栏换批钮旁按需浮现招贤帖的使用入口。

## 3. 商铺（`ShopPage` · 嵌入本阵第 5 子厅 + 镜头推近实景特写案台）

- **与本阵五厅交互统一**：`ShopPage` 经 `CampPage.bind_shop_panel()` 嵌入为本阵第 5 子厅（`active_drawer == "shop"`），共用本阵 `RoomTopBar`（左上 `庭院` 通行札、右上五枚木雕挂札）、障子门转场、`Q/E` 五厅轮切、`←/→` 或 `A/D` 摊位步进与 `Esc`/右键逐层退回；快捷键 `0` 或点击桌面营地条/本阵庭院「商铺」均统一进入本阵商铺子厅。
- **全景推进实景特写、2× 像素器物贴图与 GPU 烛火光影**：`tools/ui/generate_item_and_shop_art.py` 离线绘制 `assets/shop/yorozuya_{base,tier_mid,tier_high}.png`（透明高窗木格随昼夜/四季/月相动态合天幕与明月，随营火 Lv 5 / Lv 8 解锁双提灯、达摩、金屏风与招财猫），配 `assets/shop/shaders/shop_interior.gdshader` 量化暖灯与窗光斜柱；`tools/ui/generate_shop_closeup_art.py` 离线精绘 16 张与室内同密度的 2× 近邻像素器物贴图至 `assets/shop/closeup/`（老杉木柜台与案头蜡烛、织锦绯毛毡长案、三层厚杉木多宝格、蓝染刺子绣七宝纹包袱布、彩旗木货车、黑漆金粉莳绘托盘、可掀盖锻铁钱箱、浮雕黄铜招财福铃、车旋雕花黄铜天平柱、锦绣小钱袋、老黄花梨算盘与四组真实边缘相邻器物）。点击摊位时，[`ShopStage`](../../scripts/views/shop_bag/shop_stage.gd) 将镜头平滑推近并挂载 [`ShopCloseupStage`](../../scripts/views/shop_bag/shop_closeup_stage.gd) + [`ShopCloseupDraw`](../../scripts/views/shop_bag/shop_closeup_draw.gd) 及纯加法光影着色器 `assets/shop/shaders/shop_closeup.gdshader`（昼间斜射窗光束、夜间摇曳提灯与案头烛火、2×2 像素微尘、随光标微移的黄铜/黑漆柔光扫光），彻底废除右侧 696px 表单面板、三行大白卡、滚轮条与顶部文字切换标签条。**活态掌柜铃子（`innkeeper_osuzu`）** 在全景与特写柜台旁全程陪伴（含眨眼、微倾跟看、拨算盘、成交欢喜、不足摇头与偶尔浮现的手抄短句气泡），点击弹出统一复用的 `CampNpcQuickMenu` 漆木小茶托（顶栏嵌 `购−X% 售+X%` 角标与商铺专属 `对账品茗` 动作），每级情谊提供 **购价 −3% 与寄售 +3%**（情谊来源各最多 15 个百分点；叠加信物与珍玩后常规购价折扣封顶 24%，寄售加成封顶 28%；特惠货架折扣独立乘算）。
- **四大实景特写案台与双轨拟物交互**（[shop_page.gd](../../scripts/views/shop_bag/shop_page.gd)、[shop_closeup_stage.gd](../../scripts/views/shop_bag/shop_closeup_stage.gd)）：
  - **「实物拖拽 + 器物轻点」双轨成交**：所有在架实物均可直接拖入前景黑漆托盘（购买）或黄铜天平左盘（寄售）松手即成，亦可轻点物件落盘后点击巴掌大手抄和纸便签上的朱砂印或钱箱/天平右盘成交；滚轮随时切 `×1 / ×5 / 全部` 份数；屏幕左右边缘露出一角相邻实景器物，轻点即无字直切摊位。
  1. **今日特惠摊（`daily` · 暖帘绯毡长案与挂铃）**：顶部竹竿 + 5 幅微风轻摆绀青暖帘，绯红毛毡杉木托台并列 4 座漆座实物、红绳折价木札与微小手写价签（售罄盖「完」朱砂方印）；右侧梁下悬垂 **串着 5 枚方孔铜钱的物理黄铜招财福铃**（剩余铜钱即当日剩余换货次数），悬停微晃轻响、轻点或下拉即换新货（每日限 5 次，严禁出现秘银）。
  2. **常备百货架（`staples` · 满墙三层杉木多宝格，零滚动条）**：三层厚杉木层板将「补给 5 品」「秘器 5 品」「礼盒 4 品」共 14 件常备货一屏尽览；未解锁货品罩半透牛皮防尘纸并压暗红 `Lv N` 火漆印，已解锁货品下仅挂极小价牌。选货后在前景和纸便签切换 `×1 / ×5` 竹筹，超过库存上限时保留报价图标并提示减少数量。
  3. **寄售柜台（`sell` · 蓝染刺子绣包袱布与阻尼黄铜天平）**：左半展开蓝染刺子绣包袱布直接陈列 9 件可售物（超过 9 件在布角露可掀翻页折角，零滚动条）；右半置实时阻尼摇摆的大比例 **物理黄铜天平**（左盘托物、右盘随估价叠起小判金，拖入左盘或轻点右盘金堆即成交）；仅当存在多余珍玩时，天平底座旁按需现出系红绳刺绣小钱袋，支持二段确认清冗余。全品类严格遵守零套利数学约束且严禁出售秘银。
  4. **行商货车（`caravan` · 集市日按需出现）**：整合历书「集市」当日限量 3 笔特惠（`supply` 折价急料、`barter` 优率易货、`curio` 特酿药油或秘银匣），木货车车厢铺条纹靛青布陈列 3 件大比例实物与资源价牌，支持拖入托盘或便签盖印经 `camp_caravan_buy` 成交，非集市日完全隐匿。
- **摊位手绘浮签**：这是[悬停提示规范](design-principles.md#tooltip-悬停提示)中明确保留的舞台交互。全景态各摊位共用 [`ShopStage._sync_hover_slip()`](../../scripts/views/shop_bag/shop_stage.gd)，特写态仅在边缘露出的相邻器物与招财福铃处保留手绘悬停名札，其余物件零原生悬停提示。集市日商铺前景停着挂「行商」布旗的货车，点击推车人或货车即推入行商车厢特写，休市时一同离场。
- **多层物理共振音效与弹簧微物理**：`scripts/views/shared/ui_audio.gd` 在既有算盘拨珠（`abacus_clack`）、招财福铃（`lucky_bell`）与桐箱铜扣（`chest_latch`）之外，提供 7 组多层物理共振拟物音效并附防重复微音高抖动：`shop_pick`（陶木拿起轻响）、`shop_place`（漆盘丝绒落位与微回弹）、`shop_scale_tip`（黄铜天平支点与链环清鸣）、`shop_coin_cascade`（6 枚小判金错峰落入杉木钱箱叮当）、`shop_bell_brush`（风拂古铜福铃拍频余韵）、`shop_wrap_cloth`（蓝染棉布双段包扎沙响）与 `shop_shortage_knock`（杉木钱箱空敲双响）。特写演出涵盖拖拽速度惯性微倾、漆盘落物弹性回弹、成交掀盖吸金钱箱、福铃二阶滞后流苏、包袱布微光波纹、金色星尘与朱砂印晕染，所有动效与着色器微尘均严格响应「减少动态效果」。

## 4. 验证与隔离预览

```sh
python3 tools/ui/generate_item_and_shop_art.py
python3 tools/ui/generate_shop_closeup_art.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/ui/preview_bag_shop.gd -- --smoke-test
```

预览使用隔离存档，10 张实机截图输出至 `.local/artifacts/bag-shop/`。
