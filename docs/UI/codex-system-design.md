# 图鉴设计规范与接口

[界面文档](README.md) · [图鉴排版与设计规范](codex-layout-and-design-spec.md) · [成员对接接口清单](../INTERFACES.md) · [设计理念与视觉规范](design-principles.md) · [角色图录数据](character-codex.md) · [文档首页](../README.md)

---

图鉴各卷的卡片、场景和操作按钮均不弹出悬停浮注。

## 一、设计定位与克制边界

1. **纯粹的博物收录与实战考据**：所有收集类赏金与资源领取统一归口「功绩阁」（`scripts/models/achievements.gd`），**图鉴内严禁增设重复的里程碑领奖条、领奖抽屉或领奖按钮**。
2. **唯一固定画布与零显性外框**：严格锁定 `1120 × 700` 无顶栏全幅逻辑画布，零 `1px` 显性外描边与现代网页胶囊控件；以深胡桃木书案、布面硬壳书衣、宣纸切口叠厚、曲面书脊折影与多层落地 AO 投影建立书卷空间层次。
3. **严格 MVC 单向数据流**：视图只消费 `GameModel.snapshot()` 只读副本并发出意图信号，绝不直接改模型、写存档或修改 `Library` 共享的 `SpriteFrames` 资源；切页与读档绝不自动触发战斗。

---

## 二、拟物器物与视觉规范

### 1. 案上摊开的和装线装《图鉴》与全像素书斋案台（Codex 9.0「书斋博物志」）

- **2× 像素书斋案台与曲面宣纸光影**（`scripts/views/codex/codex_desk_art.gd`、`assets/codex/shaders/codex_book.gdshader`）：
  - 以 `560×350` 2× `TEXTURE_FILTER_NEAREST` 离线平铺烘焙胡桃木书案木纹、左上角**木格和纸行灯**、左下角**黄铜放大镜垫托**、右下角**青瓷朱泥印盒与黄杨木方印**，中央摊开厚实靛青布面硬壳线装古籍（黄铜包角 + 5 层落地 AO + 手工宣纸侧切叠厚 + 和纸纤维颗粒）。
  - `codex_book.gdshader` 将昼夜天光/雨雪色温穿透、障子斜射日光、左上行灯暖烛摇曳光池、8 枚像素级缓漂尘埃、中缝曲面纸拱折影与页角拖拽卷页阴影全部量化至 `560×350` 像素网格。
- **六大沉浸式隐式交互**（`scripts/views/codex/codex_interactive_layer.gd`、`scripts/views/codex/codex_icons.gd`、`scripts/views/codex/codex_margin_slip.gd`）：
  1. **直接点击画幅演武 + 极简无字墨点**：移除画窗下方冗长文字按钮条，左键点击画窗直接循环演武（触发弹道与角色拟音）、右键转身；画幅底沿仅留数枚无字 `12×12` 墨点（悬停以淡墨低语提示招式名）。
  2. **可拨动案头和式行灯**：点击左上角木格行灯切换 `暖夜烛光 ⇄ 窗边日光`，动态驱动像素烛火、着色器 `lantern_level` 暖光池与 `lantern_flick` 拟音。
  3. **可拾起黄铜放大镜（4× NEAREST 近赏）**：点击左下角黄铜放大镜将其拾起，跟随指针在 `104px` 圆形黄铜镜框内以 `4× NEAREST` 细赏当前六卷画窗中的像素标本（未录拓片在镜内浮现淡淡金墨线索）；右键、点击原垫托或首次按 `Esc` 轻放回案台（`loupe_pick` / `loupe_put`）。
  4. **可拖拽翻页折角 + 可轻拉朱丝书签带**：移除页眉机械 `‹ ›` 箭头；按住左右页底折角向内拖拽可实时卷曲书页并投射曲面阴影（`page_drag` + `page_flip`）；向下轻拉书脊底端垂坠的朱丝书签带松手回弹（`ribbon_pull`），直达当前卷的当令/首领/珍品推荐条目。
  5. **未录石碑拓片轻拭浮尘**（`CodexRubbingOverlay`）：对未录/未至/未得条目的画窗按住左键轻拭，散出像素墨粉微粒（`rubbing_dust`），短暂拨开拓片暗影并浮现淡淡手书线索，1.6 秒后复归沉静。
  6. **16×16 像素印章筛选 + 卷角 28×28 木印跳转 + 可拉出半透宣纸考据夹签（`CodexMarginSlip`）**：左页分类/系谱/拥有态筛选统一收束为 `16×16` 像素印章；右页默认阅读面彻底移除五列灰线数据表，仅留「大画幅 + 正名 + 手刻方印（`HankoSeal`）+ 单行像素图标摘要（`IconSummaryBar`）+ 留白诗意手记 + 卷角木印直达」，详细 `CodexFactTable` 与出没/栖息名录收纳于右缘仅露 `20px` 折耳的半透明宣纸夹签内（点击/拉出平滑滑出，翻页或 `Esc` 自动收合，配 `slip_slide` 拟音）。
- **零系统 Tooltip 的淡墨悬停低语**：严格禁止原生 `tooltip_text`；所有案头小物、像素印章、木印与墨点均在悬停时呈现物理微浮与 `0.14s` 淡入的 1–2 字淡墨提示（`CodexInteractiveLayer.show_whisper`），移开即消。
- **右缘织锦露耳书签**：`魔物 / 人物 / 邻里 / 器物 / 地志 / 岁时` 六卷探出书页右缘（支持 `Q / E` 循环切卷），激活卷以暖宣纸与右页连体伸出并落朱砂织边。
- **直达与 Esc 优先级**：图鉴各卷可从其他页面直接定位条目。按 `Esc` 时按优先级依次收起：**放回黄铜放大镜 → 合上已展开的考据夹签 → 交由管理窗口关闭**。

### 2. 常驻对开「左目右鉴」（魔物 / 人物 / 邻里三卷）

- **左页（3 列标本贴画目录）**：
  - 顶部保留卷名、收录计数（`X / Y`）和分类筛选。各卷、卡片和营地入口均无未读标记、红点或寻新入口。
  - 3 列标本墙恒定不跳变，**左页卡面统一归一化适配**（`preserve_relative_size = false`、`keep_idle_scale = true`）保证九宫格缩略齐整且悬停演示不跳缩放；魔物卷完整实装全部 50 种远征魔物（十境常规魔物 40 种 + 区域首领 10 位，覆盖沼泽 / 亡灵 / 虚空 / 机巧 / 深海 / 炼狱六系），人物卷完整实装全部 50 位可招募人类武者（跨六大职业立绘池在招贤馆轮番登场），邻里卷收录 36 位具名营地邻里与猫犬宠物（统一接入 `camp_npc_sprites.gd` 28×36 / 28×26 高精像素精灵，卡面与画窗统一 `2×` 整数近邻采样，详见 [营地邻里与活态小人](../gameplay/CAMP_NPCS.md)）；百名角色均已正式接入，不再留存折叠的未登场条目。
- **三阶纸本工艺**（`scripts/views/codex/codex_card.gd`）：
  - **未遇见（古籍石拓片）**：纯净色带古宣纸、淡墨远山拓影、微光晕与四隅古拓角印，去除满屏重复文案，仅以极浅汉字版号（`〇柒 / 〇捌`）落款；
  - **已遇见（炭笔淡彩草绘）**：低饱和素宣晕染配极轻「已见」墨签（人物未招募 / 未解锁标「可募」「未锁」）；
  - **已收录（浮世绘全彩贴画）**：手工宣纸对角裱角 + 16-bit 手工像素栖境底景；区域首领额外叠加画幅上隅泥金霞纹与左上朱金方印「主」。
- **纯手工 16-bit 浮世绘像素栖境引擎与前景立体分离**（`scripts/views/codex/codex_habitat.gd`、`assets/codex/shaders/codex_figure_depth.gdshader`）：
  - 彻底弃用旧版双线性拉伸的背景切片拼贴，改用原生整数网格渲染（左页卡面 `112 × 94`、右页生态画窗 `224 × 108` 严格 `2×` `TEXTURE_FILTER_NEAREST` 近邻放大），采用「浮世绘ぼかし」平滑色带天色（消除满屏棋盘格噪点）、日月云带、双层远山（骑士卷含富士山雪溪剪影）与分类专属左右翼手绘像素风物（沼泽幽竹/苔石/浮萍水洼、亡灵石碑/枯柳、虚空月蚀/符文方尖碑/紫晶、炼狱火山岩/焦黑鸟居/熔岩裂隙、骑士城郭漆喰白壁/曲干古松、射手红枫/瞭望塔、术士月夜朱鸟居/石灯笼、刺客竹影障子檐，以及邻里四类独立町家场景 `Town_Inn` 暖帘樱木、`Town_Craft` 暖炉木坊、`Town_Shrine` 神社鸟居、`Town_Pet` 中景留白竹篱与绯毛毡茶几），叠加 2px 整数对齐分类活态微粒与昼夜色温穿透。
  - **三层克制立体分离（零视觉负担）**：① 中景空气透视退让与中央暖光地池（仅柔化角色正后方山脊对比度，保留两翼景物清晰度）；② 贴合各角色真实足宽的动态双层接地投影（紧贴足底核心 AO 影 + 顺左上日光斜向轻投影，按体型自适应伸缩）；③ 角色前景 2.5D 受光材质 `codex_figure_depth.gdshader`（左上暖色日光肩线高光 + 右下冷调背光体积收边 + 仅落于背光侧的极淡 `1-texel` 立体浮雕影，绝不加四边描边或刺眼外发光；未识墨拓自动关闭 `strength = 0.0`）。
- **右页（真实世界比例考据舞台 + 页底平衡落款栏）**：
  - 顶栏仅留极简翻页箭头 `‹ ›`，支持右页防抖滚轮（`220ms`）顺手翻页；
  - `214px` 活态生态画窗（四隅宣纸裱角；**魔物、人物与邻里严格统一于同一 `2.0×` 世界像素比例**，`preserve_relative_size = true`、`keep_idle_scale = true`，泥底潜影、町家橘猫、武装重卫与巨型首领菌人呈现真实体型落差；且 `pixel_actor.gd` 在待机、攻击、施法、奔跑、倒地等全部动作期间 **100% 锁定缩放与锚点，杜绝播动画中途突然缩小**）；下方演武条按页宽换行，提供待机、代表动作与全部攻击动作；
  - **正名与资料**。标题只放条目正式名。状态、族群、击败次数、职业、等级、编队、招式名、获取或解锁条件等都放在标题下方的共享资料表。各卷复用 [CodexFactTable](../../scripts/views/codex/codex_fact_table.gd)，每行最多五项，长说明独占一行。结识邻里后，资料表显示其配置的性格。各行之间留出约 18–19 个画布像素，中央用一像素淡褐横线分隔。末行下方用同色通栏细线收尾，和后续正文留出间距。键名用浅墨褐，数值和说明用对比更清晰的暖墨褐。
  - **故事区**。只放角色原话、传记和背景故事。用黑体正文（`Typography` 的 `body` 角色）、柔和的暖褐字色与 7 像素行距，去掉红色竖线和装饰。无故事的条目只显示表格。技能效果说明在游戏界面、编辑器和运行数据中均已停用，招式名和动作演示继续使用现有资源。
  - **页底直达链接**。魔物的出没关显示地域与关名，无箭头，点击只定位远征关卡。普通说明与计数归入表格。
  - **静默增量刷新纪律**：后台营地资源 Tick 或状态刷新触发 `render()` 时，若当前条目与解锁态未变，严格保留右页角色朝向（`flip_h`）、进行中的演武动作与滚动位；岁时卷与地志卷均以内容签名防抖跳过无变更全量重建，切卷或隐藏页面时立即暂停后台栖境与画窗 `_process()`。

### 3. 器物卷专属装帧：全仓 108 件物品「百物器用图录」（`scripts/models/codex_item_catalog.gd`、`scripts/views/codex/codex_items_spread.gd`）

- **实时对接物品系统（零存档结构变更）**：完整收录全仓 **108 件物品**（7 种资材 + 15 款消耗补给 + 8 款邻里礼盒与定情信物 + 54 款闲趣小物与节庆限定物品 + 14 款风雅/四时/观天珍玩 + 6 款刀铭 + 4 款战备药油），共用 `UIIcons` / `ItemIcons`（`assets/icons/items/pack.json` 静态图集 + `assets/icons/items/provider.json` 程序绘制提供器）`32×32 NEAREST` 像素图标，实时读取 `presentation.bag`（含 `slots` 与 `discovered`）、`presentation.forge` 与基础资材字段自动推导三阶状态：
  - **已拥有（`owned`）**：当前行囊 / 仓库 / 刃架持有 `qty > 0`，全彩 `2×` 图标 + 品质矿彩点 + 数量标（`×N`）；
  - **曾拥有（`discovered`）**：曾获得但当前已使用或出售（`qty == 0` 且在 `inventory.discovered` 中），温润淡彩 + 右上「曾」字轻印；
  - **未拥有（`unowned`）**：尚未获得，古宣盲压四隅角痕 + 柔和棕褐墨拓剪影，保留清晰名称与来源线索方便定向收集。
- **双维筛选与床之间花台大展**：左页支持 `全部 / 资材 / 补给 / 礼盒 / 小物 / 珍玩 / 装备` 七品类筛签 + `全部 / 已拥有 / 未拥有` 三态拥有筛选；右页以原生 `224×98` @ `2× NEAREST` 和风床之间障子与黑胡桃木雕花台承托 `96×96`（`3× NEAREST`）器物主图，资料表包括类别、品阶、数量、估值、状态、效果与来源（小物条目附注 `节庆限定`、`转赠合拍` 与 `可陈设床之间` 信息）。
- **物品使用与跨卷互链入口**。器物卷根据持有状态与来源提供行囊（精确选中对应 `item_id`，行囊亦支持小书印反向直达器物卷）、商铺、锻造坊、远征或茶亭/邻里（含全部 55 件 `"camp"` 物品）的直达操作；考据夹签内呈现铃子点评及出自邻里 / 合拍收礼人 / 限定节庆的跨卷直跳芯片。

### 4. 地志卷专属装帧：十大远征地区「名所图会」（`scripts/views/codex/codex_regions_spread.gd`、`scripts/views/codex/codex_region_art.gd`）

- **左目右画一屏零滚动**：左页通铺 **2 列 × 5 行（共 10 枚）横幅名所贴画**（`120×52 NEAREST`），右页展示 **`224×112` @ `2× NEAREST` 一域一景原生 16-bit 浮世绘像素风景画窗**（叠加地区活态微粒与昼夜色温穿透，点击画窗吹拂微风）。
- **零存档升级的三阶自动推导**：完全由 `Codex.snapshot(state).cleared_stages`（`state.cleared`）实时推导十区状态，不改动存档结构：
  - **未解锁（`unvisited`）**：古籍水墨山河舆图拓影 + 汉字序号（`〇肆 / 〇伍`），严守剧透克制（显示「未探索地区」，隐藏地区名、关卡与出现魔物，仅提示「通关『上一地区』后解锁」）；
  - **探索中（`visited`）**：低饱和淡彩手绘初稿 + 赭石「探索中」方印与 `X/5` 进度；
  - **已通关（`cleared`，击败第 5 关区域首领）**：全彩 16-bit 名所版画 + 泥金霞纹 + 朱金「已通关」方印（左页贴画左上叠落微型「通」印）。
- **出没与关卡**。已探索地域保留五关进度珠轨和远征直达，状态与解锁条件进表格。页底仍可点选出现的魔物进入魔物卷。

### 5. 岁时卷专属装帧：纯净四目观天岁时「左目右鉴」（`scripts/models/codex_almanac_catalog.gd`、`scripts/views/codex/codex_almanac_art.gd`、`scripts/views/codex/codex_almanac_spread.gd`、`scripts/views/camp/almanac_stamp_textures.gd`）

- 左页索引与右页特写共用 [24×24 岁时印章 PNG 图集](../../assets/icons/almanac/README.md)。图集保存未遇、已收录和当令节气的印面，景窗与天气动效由岁时卷继续绘制。
- **职责彻底纯化（零跨卷重复、零非收集凑格）**：严格收录 **53 条纯气候与岁时条目**（12 罕见天象 + 5 多日季候天气 + 24 节气 + 12 岁时节庆与营地事件）；8 款四时风物物品专归「器物卷」，晴天娃娃祈天工具与七日预报/24h 曲线专归「历书」，职责 100% 清晰无重叠。
- **与其他五卷 100% 同构的「左目右鉴」与克制降噪（8.1）**：
  - **左页四目零滚动展陈**：顶行 4 枚朱笔墨签（`天象 / 季候天气 / 节气 / 节庆`；去掉页签冗余小红点，总计统一纯数字 `X / 53`，选中卡片统一采用与其他五卷一致的底部朱砂细线），四目均零滚动一屏见底：
    - **天象（12 枚）**：3×4 方形木版像素印；
    - **季候天气（5 枚）**：1×5 横排长牌，直接展示多日天气变化链（如 `花信初风 → 满蹊樱吹雪 → 晴光余芳`）与持续天数；
    - **节气（24 枚）**：按 **春（梅茜）/ 夏（竹青）/ 秋（柿赭）/ 冬（黛蓝）4 行 × 6 枚圆形物候像素章**（`24×24` @ `2× NEAREST`）整齐排布，24 节气一屏尽览；
    - **节庆（12 枚）**：上 4×2 展列八大传统节庆，细线分隔下 4×1 展列四大周期营地事件；
  - **右页时令景窗与资料**。景窗下显示正名，状态、出现条件与祝福归入表格。天象、季候天气、节气、节庆的正文在故事区显示，右页底部保留页码。正文按条目 ID 维护于 `data/copy/labels/almanac_ui.json`，与历书提示分开。
  - **明示出现条件 + 当前朱标**：未遇见条目以古宣盲压灰印展示，右页明确告知**名称、季节与清晰的出现条件**方便定向收集，**天时加成与风物介绍**待亲身经历后解锁；当前营地正在发生的条目在表格中标记“当前”，左卡保留“今”标。
- **历书直达**。从历书可定位本卷，本卷也可打开历书查看天气。

---

## 三、书房微物理动效与程序化音效规范

### 1. 书本微物理纪律

- **时长与克制**：所有书页过渡控制在 `0.14s–0.24s`，严禁 3D 透视畸变与刺眼闪光。
- **核心微物理**：
  - **垂落朱红丝带**：开卷 / 换卷 / 翻页时施加轻量角速度冲量，以阻尼弹簧在 `±3.5°`（`±0.062 rad`）内轻摆，静止阈值到达后自动 `set_process(false)` 零空闲开销。
  - **织锦书签抽拉**：切卷时以 `0.18s` `TRANS_CUBIC` 平滑抽拉书签宽度与伸出位置。
  - **方向性宣纸翻页扫影**：`← / →` 与目录点选按前后方向以 `0.22s` 柔和折影掠过右页；底角宣纸折角支持弹性悬停翘曲与点击轻弹。
  - **朱笔墨痕**：分类筛选与演武切换时朱笔底线由左向右 `0.14s` 挥毫（以 `WeakRef` 防止动态按钮释放产生悬空捕获）。
  - **演武单轮收势**：画窗试招触发脚下水墨/暖金涟漪，监听 `stage_actor.actor.animation_finished` 与 `animation_looped` 在完整演完一轮后优雅回落 `idle`（不修改共享 `SpriteFrames`）。
- **无障碍「减少动态效果」**：`set_motion_enabled(false)` 立即终止所有 Tween、归零丝带摆角与翻页进度并同步至全部子卡与舞台。

### 2. 书房程序化音效矩阵（零外部音频文件）

书房的翻页与笔锋声在启动时准备，角色招式在首次播放时按造型与动画合成并缓存。图鉴通过 `UiAudio.play_codex(kind)` 送入 `UI` 总线；**鼠标悬停全程静音**。

| 声音事件键 | 触发时机 | 音量 (`dB`) | 冷却 (`ms`) | 质感特征 |
| --- | --- | --- | --- | --- |
| `book_open` | 由他页切入图鉴（`play_book_open()`） | `-15.5` | `180` | 布面古籍轻落胡桃木案 + 宣纸展页（145ms） |
| `volume_turn` | 切换分卷书签或按 `Q / E` | `-16.5` | `95` | 厚叠书页连翻 + 丝签轻拂（128ms） |
| `page_flip` | 翻阅已录条目或 `← / →` 翻页 | `-18.0` | `45` | 先掀纸角，再落下纸面（190ms） |
| `ink_brush` | 切换分类筛选 / 切换非战斗演武动作 | `-19.5` | `40` | 兼毫笔锋拂过宣纸纤维（54ms） |
| `seal` | 点击已录岁时御朱印 | `-15.0` | `18` | 木印压实宣纸的温润落印声 |
| `ema_blind_tap` | 点击未识墨拓片 / 未遇邻里 / 未遇御朱印 | `-18.0` | `18` | 轻柔空叩盲压纸木声 |
| `chime` | 点击已录岁时御朱印伴音 | `-23.0` | `18` | 极克制远景铜铃余韵 |
| `blade_hit` / `heavy_hit` / `arrow_hit` / `fireball_boom` | 通用受击或缺少专属配方时的演武反馈 | `-22.5` | `55–130` | 柔化远景兵刃/术法回响 |
| `actor:<visual_id>:<action>` | 画窗试招或点击角色动作签 | `-17.0` | `110` | 与战场同招同声，由微音效开关控制 |
| `unit_down` | 演示倒地动作 | `-22.5` | `110` | 衣料、落地与护具余响 |

[角色招式试听与接入](../development/audio.md)

---

## 四、模块架构与接口契约

### 1. 文件职责一览

| 层级 | 文件 | 职责 |
| --- | --- | --- |
| 跨层契约 | `scripts/contracts/codex_contract.gd` | 唯一契约真相源：分卷 ID、条目状态、动作名、固定音效与动态招式键与 `validate_snapshot()` 校验器 |
| 纯数据模型 | `scripts/models/codex.gd` | 可遭遇图录推导、三级解锁状态更新、旧档补全与只读快照构造（严禁依赖视图脚本） |
| 玩法与存档 | `scripts/models/game_model.gd`、`scripts/services/save_validation/codex.gd` | 遭遇、击败与收录记录，图鉴存档域校验 |
| 视图主控 | `scripts/views/codex/codex_page.gd` | 六卷调度、左目右鉴考据、页底落款、滚轮/键盘路由与书本微物理状态机 |
| 书帧、器物、地志与岁时子模块 | `scripts/views/codex/codex_book_chrome.gd`、`scripts/models/codex_item_catalog.gd`、`scripts/views/codex/codex_items_spread.gd`、`scripts/views/codex/codex_regions_spread.gd`、`scripts/views/codex/codex_region_art.gd`、`scripts/models/codex_almanac_catalog.gd`、`scripts/views/codex/codex_almanac_art.gd`、`scripts/views/codex/codex_almanac_spread.gd`、`scripts/views/camp/almanac_stamp_textures.gd` | 和装书案/书衣/灯晕纸面/折角与翻页掠影绘制；器物卷 45 件物品三阶目录与床之间花台大展；地志卷十域一域一景名所版画与五关珠轨/栖息联动；岁时卷纯净四目 53 印目录、224×98 时令浮世绘景窗、5 枚锋面印章与 24 枚独立手绘圆形物候像素章 |
| 子视图组件 | `scripts/views/codex/codex_card.gd`、`scripts/views/codex/codex_habitat.gd` | 三阶纸本贴画标本片（接入 `camp_npc_sprites.gd` 高精邻里精灵）、实景像素栖境与分类微粒 |
| 壳层与音效 | `scripts/views/shared/game_view.gd`、`scripts/views/shared/ui_audio.gd` | 跨页直达调度、`play_book_open()` 衔接、`play_codex()` 统一音频路由 |
| 文案与图录 | `data/characters.json`、`assets/characters/gallery_catalog.json` | 100 角色设定文案、唯一正式名称表与像素动画目录 |

### 2. 跨层契约（`scripts/contracts/codex_contract.gd`）

| 符号 | 定义 | 说明 |
| --- | --- | --- |
| `VOLUME_*` / `VALID_VOLUMES` / `DATA_VOLUMES` | `"monsters" / "humans" / "neighbors" / "items" / "regions" / "almanac"` | 六卷导航顺序与持久数据卷集合（器物卷由 `bag`/`forge`/资材实时推导，地志卷由 `cleared_stages` 实时推导，岁时卷由 `climate_chronicle` 驱动） |
| `STATE_*` / `VALID_STATES` | `"unseen" / "seen" / "defeated" / "locked" / "unrecruited" / "recruited" / "upcoming" / "unvisited" / "visited" / "cleared" / "unowned" / "discovered" / "owned"` | 条目、器物与地域展示态枚举 |
| `SOUND_*` / `VALID_SOUNDS` | 固定图鉴音效键（见上节音效矩阵） | `CodexPage.sound_requested` 固定事件清单；动态招式键另由 `is_valid_sound()` 校验 |
| `validate_snapshot(snapshot)` | 静态纯函数 | 校验 `snapshot().codex` 顶层键、分卷行键、计数一致性，通过返回空数组 |
| `SPREAD_METHODS` / `validate_spread_interface(spread)` | 11 项统一分卷方法契约与静态校验器 | 约束器物/地志/岁时专属对开分卷的统一接口（`bind_whisper` / `layout_pages` / `set_daylight` / `set_motion_enabled` / `step_entry` / `pulse_active` / `focus_featured` / `tuck_margin_slip` / `play_hanko_stamp` / `loupe_inspect` / `get_right_page`），详见 [图鉴排版与设计规范](codex-layout-and-design-spec.md) |

### 3. 数据模型与存档契约（`Codex` / `GameModel` / `SaveStore`）

- **`Codex` 公开静态接口**（`scripts/models/codex.gd`）：
  - 目录查询：`encounter_catalog()`、`playable_monster_ids()`（50）、`boss_monster_ids()`（10）、`playable_human_ids()`（50）、`playable_neighbor_ids()`（36）、`stage_monster_entries(stage_index)`
  - 状态维护：`default_state()`、`ensure_state(state)`、`sync_from_progress(state)`
  - 收录记录：`record_monster_seen(state, visual_id)`、`record_monster_defeated(state, visual_id, count := 1)`、`record_human_recruited(state, visual_id)`、`record_neighbor_met(state, npc_id)`
  - 快照与统计：`snapshot(state)`、`seen_monster_count(state)`、`defeated_monster_count(state)`、`defeated_boss_count(state)`、`recruited_human_count(state)`、`met_neighbor_count(state)`
- **`GameModel` 图鉴接口**：
  - `record_codex_encounter(visual_ids)` / `record_codex_defeat(visual_ids)` / `codex_snapshot()`（自动纳入 `snapshot().codex`）。
- **`SaveStore` 持久化规范**：
  - 现行版本 `SaveStore.CURRENT_VERSION = 16`（图鉴字段于 v9 引入、邻里卷于 v10 引入），支持 `v1 → v16` 自动迁移并在迁移时调用 `Codex.sync_from_progress()` 按通关记录与名册回填。
  - `codex` 持久化结构：`{"monsters": {id: {seen, defeated, kills}}, "humans": {id: {recruited}}, "neighbors": {id: {met}}, "claimed_milestones": [...]}`，由存档校验保留。旧档中的未读标记会在加载时丢弃，图鉴收录和击败次数保留。
  - 岁时卷天象/节庆/节气记录独立存于 `user://interface_settings.cfg`（`PreferencesStore` 的 `climate_chronicle` 字段），不污染旅团存档。

### 4. 视图与协调层接口（`GameView` / `CodexPage` / `CodexCard` / `CodexHabitat`）

| 组件 | 信号 / 方法 | 方向与契约 |
| --- | --- | --- |
| `GameView` | `open_codex_entry(volume, visual_id)`、`open_codex_almanac(sub_filter := "")` | 跨页直达入口：切至图鉴页 |
| `CodexPage`（信号） | `roster_inspect_requested(member_id)`、`neighbor_visit_requested(npc_id)`、`expedition_stage_requested(stage_id)`、`sound_requested(kind)` | 视图 → `GameView`：跳居所、跳本阵邻里、跳远征选关（不开战）、书房微音效 |
| `CodexPage`（方法） | `render(presentation)`、`play_book_open()`、`set_environment(daylight)`、`set_climate_chronicle(chronicle)`、`set_current_solar_term(term_name)`、`set_motion_enabled(enabled)`、`open_entry(...)`、`open_almanac_chronicle(...)`、`close_detail()`、`is_detail_open()`、`handle_escape()`、`handle_shortcut(event, viewport)` | `GameView` → 视图：强契约调用；`Esc` 交给管理窗口收合 |
| `CodexCard` | `configure(library, id, volume, title_text, state, is_boss, tip, serial_num, tag_override)`、`set_selected(value)`、`set_motion_enabled(enabled)`、`format_cn_serial(index)` | 标本片配置、选中态切换、减少动态同步与汉字版号格式化 |
| `CodexHabitat` | `configure(group_key, human, is_masked, is_upcoming, tier, seed_val)`、`set_daylight(value)`、`set_motion_enabled(enabled)`、`pulse_signature()`、`card_texture(...)` | 实景像素栖境配置、昼夜穿透、试招水纹脉冲与卡片静态栖境缓存纹理 |

---

## 五、键鼠交互与跨页直达规范

| 操作 | 行为 |
| --- | --- |
| 快捷键 `8` / 营地顶栏「图鉴」 | 打开《图鉴》，触发 `play_book_open()` |
| `Q / E` / 点击右缘织锦书签 | 在 `魔物 → 人物 → 邻里 → 器物 → 地志 → 岁时` 六卷间循环切换 |
| `← / →`、`A / D` / 点击左右底角翻页折角 / 顶栏 `‹ ›` / 右页防抖滚轮 | 全五卷统一支持：翻阅上一条 / 下一条考据单页、切换地域或在岁时卷风物节庆与二十四节气间往返翻页 |
| 轻点右页生态画窗 / 重复点选当前左卡 / 点击演武动作签 | 触发试招（或邻里 `react` 互动、地志卷清风拂过）。攻击播完回落 `idle`。远程演示在出手帧生成对应飞行物，沿朝向打到画窗边缘，播放命中特效与音效 |
| 右键右页生态画窗 | 水平翻转角色朝向（`flip_h`）并伴极轻笔锋音效，便于观摩双侧剪影（后台 Tick 刷新不会重置朝向） |
| 悬停岁时 24 节气珠轨 / 地志 5 关珠轨 | 实时预览对应节气物候题跋或远征关名并亮起柔光环 |
| `Space` | 魔物/人物暂停或恢复画窗演示；已结识邻里触发互动动作；已抵/踏破地域触发清风拂过 |
| `Esc` | 由管理窗口收合图鉴。 |
| 跨页入口 | 远征战帖敌阵图标 → 魔物卷；战斗结算新收录横幅 → 对应魔物；居所「查看异闻传记 →」 → 人物卷；本阵「茶亭」 → 邻里卷；历书「岁时印录」 → 岁时卷 |

---

## 六、维护与验证命令

改动图鉴模型、契约、界面、音效或文案后，依次执行（全程使用隔离存档，不读写玩家真实进度）：

```sh
# 1. 素材布局与空白格式检查
python3 tools/check_asset_layout.py && git diff --check

# 2. 角色名称表同步校验（仅修改 data/characters.json 后）
python3 tools/check_characters.py

# 3. 无头全量回归（内含 tests/ui/test_codex.gd、test_camp_npcs.gd、test_growth_panels.gd、test_ui_motion.gd）
Godot --headless --path . --script tests/test_runner.gd

# 4. 界面细化与键盘快捷键回归（含图鉴无描边与 Q/E 切卷校验）
Godot --headless --path . --script tests/ui/test_ui_refinement.gd

# 5. 实机窗口 Retina 高分预览图导出（输出至 .local/artifacts/codex-preview/，须逐页目检）
Godot --path . --script tools/ui/preview_codex.gd
```
