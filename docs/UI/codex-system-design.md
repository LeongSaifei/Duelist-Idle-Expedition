# 异闻图鉴 8.1 · 设计规范与接口契约（「案上摊开的和装线装《异闻博物帖》」）

[界面文档](README.md) · [成员对接接口清单](../INTERFACES.md) · [设计理念与视觉规范](design-principles.md) · [角色图录数据](character-codex.md) · [文档首页](../README.md)

---

图鉴各卷的卡片、场景和操作按钮均不弹出悬停浮注。

## 一、设计定位与克制边界

1. **纯粹的博物收录与实战考据**：所有收集类赏金与资源领取统一归口「功绩阁」（`scripts/models/achievements.gd`），**图鉴内严禁增设重复的里程碑领奖条、领奖抽屉或领奖按钮**；顶栏红点仅代表存在尚未阅览的新遭遇 / 新收录条目（`attention_count == unread_count`）。
2. **唯一固定画布与零显性外框**：严格锁定 `1120 × 700` 无顶栏全幅逻辑画布，零 `1px` 显性外描边与现代网页胶囊控件；以深胡桃木书案、布面硬壳书衣、宣纸切口叠厚、曲面书脊折影与多层落地 AO 投影建立书卷空间层次。
3. **严格 MVC 单向数据流**：视图只消费 `GameModel.snapshot()` 只读副本并发出意图信号，绝不直接改模型、写存档或修改 `Library` 共享的 `SpriteFrames` 资源；切页与读档绝不自动触发战斗。

---

## 二、拟物器物与视觉规范

### 1. 案上摊开的和装线装《异闻博物帖》（`scripts/views/codex/codex_page.gd`）

- **书案与装帧**：全幅深胡桃木书案底面（叠加木纹与昼夜色温穿透），中央摊开厚实和装线装古籍，含 5 层落地 AO 阴影、布面硬壳书衣与古金压角、左右及底缘多层宣纸切口叠厚、中缝曲面折影与四道蚕丝装订线痕，以及自书脊下缘垂落的深朱燕尾丝带书签。
- **右缘织锦露耳书签**：`魔物 / 人物 / 邻里 / 器物 / 地志 / 岁时` 六卷移出顶栏，化作探出书页右缘的竖排织锦书签（支持 `Q / E` 循环切卷）。激活卷以暖宣纸与右页连体伸出并落朱砂织边，非激活卷沉降为雅致和风布色（茶褐 / 靛灰 / 苔褐 / 琥珀漆褐 / 松青 / 栗褐）。
- **智能回程折签**：由远征 / 居所 / 本阵邻里 / 行囊 / 万屋 / 锻坊 / 历书 / 地志卷跨页直达时，左页左上浮现一枚朱丝和纸回程折签（`返回远征` / `返回居所` / `返回邻里` / `返回行囊` / `返回万屋` / `返回锻坊` / `返回历书` / `返回地志`），按一次 `Esc` 直接原路返回。

### 2. 常驻对开「左目右鉴」（魔物 / 人物 / 邻里三卷）

- **左页（3 列标本贴画目录）**：
  - 顶部保留卷名、纯数字计数（`X / Y`）、存在未读时按需浮现的朱墨速跳签（`未读 N →`，一键直达下一条未读条目并自动跨卷），以及动态系谱墨字筛行（折叠未登场条目时自动剪去空系谱）；去除冗余搜索框与「未录」开关，保持书页清净。
  - 3 列标本墙恒定不跳变，**左页卡面统一归一化适配**（`preserve_relative_size = false`、`keep_idle_scale = true`）保证九宫格缩略齐整且悬停演示不跳缩放；魔物卷完整实装全部 50 种远征魔物（十境常规魔物 40 种 + 区域首领 10 位，覆盖沼泽 / 亡灵 / 虚空 / 机巧 / 深海 / 炼狱六系），人物卷完整实装全部 50 位可招募人类武者（跨六大职业立绘池在招贤馆轮番登场），邻里卷收录 36 位具名营地邻里与猫犬灵伴（统一接入 `camp_npc_sprites.gd` 28×36 / 28×26 高精像素精灵，卡面与画窗统一 `2×` 整数近邻采样，详见 [营地邻里与活态小人](../gameplay/CAMP_NPCS.md)）；百名角色均已正式接入，不再留存折叠的未登场条目。
- **三阶纸本工艺**（`scripts/views/codex/codex_card.gd`）：
  - **未遇见（古籍石拓片）**：纯净色带古宣纸、淡墨远山拓影、微光晕与四隅古拓角印，去除满屏重复文案，仅以极浅汉字版号（`〇柒 / 〇捌`）落款；
  - **已遇见（炭笔淡彩草绘）**：低饱和素宣晕染配极轻「已见」墨签（人物未招募 / 未解锁标「可募」「未锁」）；
  - **已收录（浮世绘全彩贴画）**：手工宣纸对角裱角 + 16-bit 手工像素栖境底景；区域首领额外叠加画幅上隅泥金霞纹与左上朱金方印「主」。
- **纯手工 16-bit 浮世绘像素栖境引擎与前景立体分离**（`scripts/views/codex/codex_habitat.gd`、`assets/ui/shaders/codex_figure_depth.gdshader`）：
  - 彻底弃用旧版双线性拉伸的背景切片拼贴，改用原生整数网格渲染（左页卡面 `112 × 94`、右页生态画窗 `224 × 108` 严格 `2×` `TEXTURE_FILTER_NEAREST` 近邻放大），采用「浮世绘ぼかし」平滑色带天色（消除满屏棋盘格噪点）、日月云带、双层远山（骑士卷含富士山雪溪剪影）与系谱专属左右翼手绘像素风物（沼泽幽竹/苔石/浮萍水洼、亡灵石碑/枯柳、虚空月蚀/符文方尖碑/紫晶、炼狱火山岩/焦黑鸟居/熔岩裂隙、骑士城郭漆喰白壁/曲干古松、射手红枫/瞭望塔、术士月夜朱鸟居/石灯笼、刺客竹影障子檐，以及邻里四类独立町家场景 `Town_Inn` 暖帘樱木、`Town_Craft` 暖炉木坊、`Town_Shrine` 神社鸟居、`Town_Pet` 中景留白竹篱与绯毛毡茶几），叠加 2px 整数对齐系谱活态微粒与昼夜色温穿透。
  - **三层克制立体分离（零视觉负担）**：① 中景空气透视退让与中央暖光地池（仅柔化角色正后方山脊对比度，保留两翼景物清晰度）；② 贴合各角色真实足宽的动态双层接地投影（紧贴足底核心 AO 影 + 顺左上日光斜向轻投影，按体型自适应伸缩）；③ 角色前景 2.5D 受光材质 `codex_figure_depth.gdshader`（左上暖色日光肩线高光 + 右下冷调背光体积收边 + 仅落于背光侧的极淡 `1-texel` 立体浮雕影，绝不加四边描边或刺眼外发光；未识墨拓自动关闭 `strength = 0.0`）。
- **右页（真实世界比例考据舞台 + 页底平衡落款栏）**：
  - 顶栏仅留极简翻页箭头 `‹ ›`，支持右页防抖滚轮（`220ms`）顺手翻页；
  - `214px` 活态生态画窗（四隅宣纸裱角；**魔物、人物与邻里严格统一于同一 `2.0×` 世界像素比例**，`preserve_relative_size = true`、`keep_idle_scale = true`，沼泽潜伏鼠、町家橘猫、武装重卫与巨型首领菌丝巨人呈现真实体型落差；且 `pixel_actor.gd` 在待机、攻击、施法、奔跑、倒地等全部动作期间 **100% 锁定缩放与锚点，杜绝播动画中途突然缩小**）；下方紧贴极轻手书演武条（最多 3 个核心动作）；
  - 双轨字体大号正名配手绘朱泥方印（2 字或 4 字印自动作古印排版）、单行副题与战绩、无框细线等宽 `tnum` 资料条（魔物/人物 4 列数值，邻里 3 列 `常驻 / 偏好 / 情谊`）、克制双段式考据文案与细朱线引语；
  - **页底考据落款栏**：锚定于右页底端（右侧留白避让淡朱「博物」小印），魔物卷呈现可点击的**出没关直达签**（`「风林」第五关 →`，点击定位远征舆图该关且绝不自动开战）；人物卷呈现**双队归属（甲队/乙队/备战席，直读 `presentation.teams`）、专精与突破/觉醒印记**；邻里卷呈现**五阶情谊脉络珠**（`初识 — 熟络 — 知交 — 莫逆 — 挚友`）。
  - **静默增量刷新纪律**：后台营地资源 Tick 或状态刷新触发 `render()` 时，若当前条目与解锁态未变，严格保留右页角色朝向（`flip_h`）、进行中的演武动作与滚动位；岁时卷与地志卷均以内容签名防抖跳过无变更全量重建，切卷或隐藏页面时立即暂停后台栖境与画窗 `_process()`。

### 3. 器物卷专属装帧：全仓 45 件物品「百物器用图录」（`scripts/models/codex_item_catalog.gd`、`scripts/views/codex/codex_items_spread.gd`）

- **实时对接物品系统（零存档结构变更）**：完整收录全仓 **45 件物品**（7 种资材 + 12 款消耗补给 + 6 款邻里礼盒 + 10 款风雅与四时珍玩 + 6 款刀铭 + 4 款战备药油），共用 `ItemIcons`（`assets/ui/samurai/items/item_icons_atlas.png`）`32×32 NEAREST` 像素图标，实时读取 `presentation.bag`（含 `slots` 与 `discovered`）、`presentation.forge` 与基础资材字段自动推导三阶状态：
  - **已拥有（`owned`）**：当前行囊 / 仓库 / 刃架持有 `qty > 0`，全彩 `2×` 图标 + 品质矿彩点 + 数量标（`×N`）；
  - **曾拥有（`discovered`）**：曾获得但当前已使用或出售（`qty == 0` 且在 `inventory.discovered` 中），温润淡彩 + 右上「曾」字轻印；
  - **未拥有（`unowned`）**：尚未获得，古宣盲压四隅角痕 + 柔和棕褐墨拓剪影，保留清晰名称与来源线索方便定向收集。
- **双维筛选与床之间花台大展**：左页支持 `全部 / 资材 / 补给 / 礼盒 / 珍玩 / 兵装` 六品类筛签 + `全部 / 已拥有 / 未拥有` 三态拥有筛选；右页以原生 `224×98` @ `2× NEAREST` 和风床之间障子与黑胡桃木雕花台承托 `96×96`（`3× NEAREST`）器物主图，配三栏事实（品质 / 数量 / 参考价；保留 `凡品 / 雅物 / 名品 / 秘珍` 特色品质名）、说明正文与页底来源落款。
- **与物品系统双向直达**：随身行囊顶栏新增「`图鉴 ›`」按钮直跳器物卷并定位当前选中物品（挂载「`返回行囊`」折签）；器物卷右页按拥有态与来源动态提供「`行囊 →` / `万屋 →` / `锻坊 →` / `远征 →`」直达入口。

### 4. 地志卷专属装帧：十大远征地区「名所图会」（`scripts/views/codex/codex_regions_spread.gd`、`scripts/views/codex/codex_region_art.gd`）

- **左目右画一屏零滚动**：左页通铺 **2 列 × 5 行（共 10 枚）横幅名所贴画**（`120×52 NEAREST`），右页展示 **`224×112` @ `2× NEAREST` 一域一景原生 16-bit 浮世绘像素风景画窗**（叠加地区活态微粒与昼夜色温穿透，点击画窗吹拂微风）。
- **零存档升级的三阶自动推导**：完全由 `Codex.snapshot(state).cleared_stages`（`state.cleared`）实时推导十区状态，不改动存档结构：
  - **未解锁（`unvisited`）**：古籍水墨山河舆图拓影 + 汉字序号（`〇肆 / 〇伍`），严守剧透克制（显示「未探索地区」，隐藏地区名、关卡与出现魔物，仅提示「通关『上一地区』后解锁」）；
  - **探索中（`visited`）**：低饱和淡彩手绘初稿 + 赭石「探索中」方印与 `X/5` 进度；
  - **已通关（`cleared`，击败第 5 关区域首领）**：全彩 16-bit 名所版画 + 泥金霞纹 + 朱金「已通关」方印（左页贴画左上叠落微型「通」印）。
- **远征与魔物卷双向闭环**：右页内嵌**可悬停/直跳的五关进度珠轨**（保留 `壹 — 贰 — 叁 — 肆 — 决斗` 特色刻字）与「`远征 →`」直达按钮（定位下一未通关关卡且绝不自动开战）；页底「`出现魔物`」落款列示该地区魔物与区域首领（未遭遇魔物自动脱敏为「未知魔物 / 未知首领」），点击直跳「魔物卷」并挂载「`返回地志`」朱丝折签（单按 `Esc` 原路返回地志卷）。

### 5. 岁时卷专属装帧：纯净四目观天岁时「左目右鉴」（`scripts/models/codex_almanac_catalog.gd`、`scripts/views/codex/codex_almanac_art.gd`、`scripts/views/codex/codex_almanac_spread.gd`、`scripts/views/camp/almanac_stamp_textures.gd`）

- 左页索引与右页特写共用 [24×24 岁时印章 PNG 图集](../../assets/ui/icons/source/almanac/README.md)。图集保存未遇、已收录和当令节气的印面，景窗与天气动效由岁时卷继续绘制。
- **职责彻底纯化（零跨卷重复、零非收集凑格）**：严格收录 **53 条纯气候与岁时条目**（12 罕见天象 + 5 多日季候天气 + 24 节气 + 12 岁时节庆与营地事件）；8 款四时风物物品专归「器物卷」，晴天娃娃祈天工具与七日预报/24h 曲线专归「营地历书」，职责 100% 清晰无重叠。
- **与其他五卷 100% 同构的「左目右鉴」与克制降噪（8.1）**：
  - **左页四目零滚动展陈**：顶行 4 枚朱笔墨签（`天象 / 季候天气 / 节气 / 节庆`；去掉页签冗余小红点，总计统一纯数字 `X / 53`，选中卡片统一采用与其他五卷一致的底部朱砂细线），四目均零滚动一屏见底：
    - **天象（12 枚）**：3×4 方形木版像素印；
    - **季候天气（5 枚）**：1×5 横排长牌，直接展示多日天气变化链（如 `花信初风 → 满蹊樱吹雪 → 晴光余芳`）与持续天数；
    - **节气（24 枚）**：按 **春（梅茜）/ 夏（竹青）/ 秋（柿赭）/ 冬（黛蓝）4 行 × 6 枚圆形物候像素章**（`24×24` @ `2× NEAREST`）整齐排布，24 节气一屏尽览；
    - **节庆（12 枚）**：上 4×2 展列八大传统节庆，细线分隔下 4×1 展列四大周期营地事件；
    - 左底端仅保留可点击「`当前节气 · <节气> ›`」速跳签（移除多余页脚装饰文案），一键定位当前节气。
  - **右页时令景窗与通俗说明**：顶部为原生 `224×98` @ `2× NEAREST` 时令浮世绘景窗（依所选条目天色/季节/昼夜/虹月雾雪渲染，叠加低负担时令粒子与居中 `72×72` `3× NEAREST` 像素印特写）；其下承接正名、状态印章（`当前` / `已收录` / `未遇见`）、三栏无框事实（`季节 / 出现时段 / 状态`、`季节 / 时间 / 持续`、`季节 / 时间 / 习俗`、`类型 / 时间 / 状态`）与通俗结构化说明；右底端仅留简洁页码 `01 / 12`（移除键盘教程文字）。
  - **明示出现条件 + 当前朱标**：未遇见条目以古宣盲压灰印展示，右页明确告知**名称、季节与清晰的出现条件**方便定向收集，**天时加成与风物介绍**待亲身经历后解锁；当前营地正在发生的条目自动点亮「当前」朱砂金印与左卡「今」标。
- **与「营地历书」双向直达**：历书底栏「`岁时图鉴 X/53 →`」直跳图鉴岁时卷并挂「`返回历书`」朱丝折签（单按 `Esc` 原路返回）；岁时卷右页标题栏提供「`营地历书 ›`」一键直达历书查看今日天气与未来七日预报；支持 `← / →`、底角折角、防抖滚轮切条与 `Space` 预览互动。

---

## 三、书房微物理动效与程序化音效规范

### 1. 书本微物理纪律

- **时长与克制**：所有书页过渡控制在 `0.14s–0.24s`，严禁 3D 透视畸变与刺眼闪光。
- **核心微物理**：
  - **垂落朱红丝带**：开卷 / 换卷 / 翻页时施加轻量角速度冲量，以阻尼弹簧在 `±3.5°`（`±0.062 rad`）内轻摆，静止阈值到达后自动 `set_process(false)` 零空闲开销。
  - **织锦书签抽拉**：切卷时以 `0.18s` `TRANS_CUBIC` 平滑抽拉书签宽度与伸出位置。
  - **方向性宣纸翻页扫影**：`← / →` 与目录点选按前后方向以 `0.22s` 柔和折影掠过右页；底角宣纸折角支持弹性悬停翘曲与点击轻弹。
  - **朱笔墨痕与朱泥落印**：系谱筛选与演武切换时朱笔底线由左向右 `0.14s` 挥毫（以 `WeakRef` 防止动态按钮释放产生悬空捕获）；首阅未读条目触发朱泥印章 `1.28 → 0.95 → 1.0` 压实回弹 + 外扩淡朱墨晕。
  - **演武单轮收势**：画窗试招触发脚下水墨/暖金涟漪，监听 `stage_actor.actor.animation_finished` 与 `animation_looped` 在完整演完一轮后优雅回落 `idle`（不修改共享 `SpriteFrames`）。
- **无障碍「减少动态效果」**：`set_motion_enabled(false)` 立即终止所有 Tween、归零丝带摆角与翻页进度并同步至全部子卡与舞台。

### 2. 书房程序化音效矩阵（零外部音频文件）

书房的翻页与笔锋声在启动时准备，角色招式在首次播放时按造型与动画合成并缓存。图鉴通过 `UiAudio.play_codex(kind)` 送入 `UI` 总线；**鼠标悬停全程静音**。

| 声音事件键 | 触发时机 | 音量 (`dB`) | 冷却 (`ms`) | 质感特征 |
| --- | --- | --- | --- | --- |
| `book_open` | 由他页切入图鉴（`play_book_open()`） | `-15.5` | `180` | 布面古籍轻落胡桃木案 + 宣纸展页（145ms） |
| `volume_turn` | 切换分卷书签或按 `Q / E` | `-16.5` | `95` | 厚叠书页连翻 + 丝签轻拂（128ms） |
| `page_flip` | 翻阅已录非未读条目或 `← / →` 翻页 | `-18.0` | `45` | 先掀纸角，再落下纸面（190ms） |
| `ink_brush` | 切换系谱筛选 / 切换非战斗演武动作 | `-19.5` | `40` | 兼毫笔锋拂过宣纸纤维（54ms） |
| `seal` | 首阅未读条目 / 点击已录岁时御朱印 | `-15.0` | `18` | 木印压实宣纸的温润落印声 |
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
| 玩法与存档 | `scripts/models/game_model.gd`、`scripts/services/save_validation/codex.gd` | `codex_read` 执行、遭遇与击败记录、图鉴存档域校验 |
| 视图主控 | `scripts/views/codex/codex_page.gd` | 六卷调度、左目右鉴考据、寻新速跳、页底落款、滚轮/键盘路由与书本微物理状态机 |
| 书帧、器物、地志与岁时子模块 | `scripts/views/codex/codex_book_chrome.gd`、`scripts/models/codex_item_catalog.gd`、`scripts/views/codex/codex_items_spread.gd`、`scripts/views/codex/codex_regions_spread.gd`、`scripts/views/codex/codex_region_art.gd`、`scripts/models/codex_almanac_catalog.gd`、`scripts/views/codex/codex_almanac_art.gd`、`scripts/views/codex/codex_almanac_spread.gd`、`scripts/views/camp/almanac_stamp_textures.gd` | 和装书案/书衣/灯晕纸面/折角与翻页掠影绘制；器物卷 45 件物品三阶目录与床之间花台大展；地志卷十域一域一景名所版画与五关珠轨/栖息联动；岁时卷纯净四目 53 印目录、224×98 时令浮世绘景窗、5 枚锋面印章与 24 枚独立手绘圆形物候像素章 |
| 子视图组件 | `scripts/views/codex/codex_card.gd`、`scripts/views/codex/codex_habitat.gd` | 三阶纸本贴画标本片（接入 `camp_npc_sprites.gd` 高精邻里精灵）、实景像素栖境与系谱微粒 |
| 壳层与音效 | `scripts/views/shared/game_view.gd`、`scripts/views/shared/ui_audio.gd` | 跨页直达调度、`play_book_open()` 衔接、`play_codex()` 统一音频路由 |
| 文案与图录 | `data/character_almanac.json`、`docs/animation/sprite/sprite_list.xlsx`、`assets/animations/characters/gallery_catalog.json` | 100 角色设定文案、唯一正式名称表与像素动画目录 |

### 2. 跨层契约（`scripts/contracts/codex_contract.gd`）

| 符号 | 定义 | 说明 |
| --- | --- | --- |
| `VOLUME_*` / `VALID_VOLUMES` / `DATA_VOLUMES` | `"monsters" / "humans" / "neighbors" / "items" / "regions" / "almanac"` | 六卷导航顺序与持久数据卷集合（器物卷由 `bag`/`forge`/资材实时推导，地志卷由 `cleared_stages` 实时推导，岁时卷由 `climate_chronicle` 驱动） |
| `STATE_*` / `VALID_STATES` | `"unseen" / "seen" / "defeated" / "locked" / "unrecruited" / "recruited" / "upcoming" / "unvisited" / "visited" / "cleared" / "unowned" / "discovered" / "owned"` | 条目、器物与地域展示态枚举 |
| `ACTION_READ` / `ACTION_CLAIM_MILESTONE` | `"codex_read"` / `"claim_codex_milestone"` | `GameModel.execute()` 动作标识（赏金领取已归口功绩阁，后项仅保留存档兼容） |
| `SOUND_*` / `VALID_SOUNDS` | 固定图鉴音效键（见上节音效矩阵） | `CodexPage.sound_requested` 固定事件清单；动态招式键另由 `is_valid_sound()` 校验 |
| `format_read_id(volume, visual_id)` | 静态纯函数 | 拼装 `codex_read` 参数 `"%s@%s"` |
| `validate_snapshot(snapshot)` | 静态纯函数 | 校验 `snapshot().codex` 顶层键、分卷行键、计数一致性与 `attention_count == unread_count`，通过返回空数组 |

### 3. 数据模型与存档契约（`Codex` / `GameModel` / `SaveStore`）

- **`Codex` 公开静态接口**（`scripts/models/codex.gd`）：
  - 目录查询：`encounter_catalog()`、`playable_monster_ids()`（50）、`boss_monster_ids()`（10）、`playable_human_ids()`（50）、`playable_neighbor_ids()`（36）、`stage_monster_entries(stage_index)`
  - 状态维护：`default_state()`、`ensure_state(state)`、`sync_from_progress(state, mark_unread := false)`
  - 记录与已读：`record_monster_seen(state, visual_id)`、`record_monster_defeated(state, visual_id, count := 1)`、`record_human_recruited(state, visual_id, mark_unread := true)`、`record_neighbor_met(state, npc_id, mark_unread := true)`、`mark_read(state, volume, visual_id)`
  - 快照与统计：`snapshot(state)`、`seen_monster_count(state)`、`defeated_monster_count(state)`、`defeated_boss_count(state)`、`recruited_human_count(state)`、`met_neighbor_count(state)`
- **`GameModel` 图鉴接口**：
  - `execute("codex_read", "%s@%s" % [volume, visual_id])`：清除条目未读印并触发 `changed`；
  - `record_codex_encounter(visual_ids)` / `record_codex_defeat(visual_ids)` / `mark_codex_read(volume, visual_id)` / `codex_snapshot()`（自动纳入 `snapshot().codex`）。
- **`SaveStore` 持久化规范**：
  - 现行版本 `SaveStore.CURRENT_VERSION = 15`（图鉴字段于 v9 引入、邻里卷于 v10 引入），支持 `v1 → v15` 自动迁移并在迁移时调用 `Codex.sync_from_progress()` 按通关记录与名册回填。
  - `codex` 持久化结构：`{"monsters": {id: {seen, defeated, kills, unread}}, "humans": {id: {recruited, unread}}, "neighbors": {id: {met, unread}}, "claimed_milestones": [...]}`，全部经 `_codex_block()` 白名单校验。
  - 岁时卷天象/节庆/节气记录独立存于 `user://interface_settings.cfg`（`PreferencesStore` 的 `climate_chronicle` 字段），不污染旅团存档。

### 4. 视图与协调层接口（`GameView` / `CodexPage` / `CodexCard` / `CodexHabitat`）

| 组件 | 信号 / 方法 | 方向与契约 |
| --- | --- | --- |
| `GameView` | `open_codex_entry(volume, visual_id, return_page := "")`、`open_codex_almanac(sub_filter := "", return_page := "")` | 跨页直达入口：切至图鉴页并挂载智能回程折签 |
| `CodexPage`（信号） | `entry_read_requested(volume, visual_id)`、`roster_inspect_requested(member_id)`、`neighbor_visit_requested(npc_id)`、`expedition_stage_requested(stage_id)`、`return_requested(page_key)`、`sound_requested(kind)` | 视图 → `GameView`：已读回写、跳居所、跳本阵邻里、跳远征选关（不开战）、原路返回、书房微音效 |
| `CodexPage`（方法） | `render(presentation)`、`play_book_open()`、`set_environment(daylight)`、`set_climate_chronicle(chronicle)`、`set_current_solar_term(term_name)`、`set_motion_enabled(enabled)`、`open_entry(...)`、`open_almanac_chronicle(...)`、`close_detail(clear_origin)`、`clear_return_origin()`、`is_detail_open()`、`handle_escape()`、`handle_shortcut(event, viewport)` | `GameView` → 视图：强契约调用；`handle_escape()` 优先触发智能回程，再折叠节气子页，最后交回窗口关闭 |
| `CodexCard` | `configure(library, id, volume, title_text, state, is_boss, unread, tip, serial_num, tag_override)`、`set_selected(value)`、`set_motion_enabled(enabled)`、`format_cn_serial(index)` | 标本片配置、选中态切换、减少动态同步与汉字版号格式化 |
| `CodexHabitat` | `configure(group_key, human, is_masked, is_upcoming, tier, seed_val)`、`set_daylight(value)`、`set_motion_enabled(enabled)`、`pulse_signature()`、`card_texture(...)` | 实景像素栖境配置、昼夜穿透、试招水纹脉冲与卡片静态栖境缓存纹理 |

---

## 五、键鼠交互与跨页直达规范

| 操作 | 行为 |
| --- | --- |
| 快捷键 `8` / 营地顶栏「图鉴」 | 打开《异闻博物帖》，触发 `play_book_open()` |
| `Q / E` / 点击右缘织锦书签 | 在 `魔物 → 人物 → 邻里 → 器物 → 地志 → 岁时` 六卷间循环切换 |
| `← / →`、`A / D` / 点击左右底角翻页折角 / 顶栏 `‹ ›` / 右页防抖滚轮 | 全五卷统一支持：翻阅上一条 / 下一条考据单页、切换地域或在岁时卷风物节庆与二十四节气间往返翻页 |
| 轻点右页生态画窗 / 重复点选当前左卡 / 点击演武动作签 | 触发试招（或邻里 `react` 互动、地志卷清风拂过）、涟漪与远景兵刃拟音，单轮演完自动回落 `idle` |
| 右键右页生态画窗 | 水平翻转角色朝向（`flip_h`）并伴极轻笔锋音效，便于观摩双侧剪影（后台 Tick 刷新不会重置朝向） |
| 悬停岁时 24 节气珠轨 / 邻里 5 阶情谊珠 / 地志 5 关珠轨 | 实时预览对应节气物候题跋、情谊阶位或远征关名并亮起柔光环 |
| `Space` | 魔物/人物暂停或恢复画窗演示；已结识邻里触发互动动作；已抵/踏破地域触发清风拂过 |
| `Esc` / 点击左上朱丝回程折签 | 有来源页时一键直返来源页；岁时卷节气子页下返回节庆御朱印；无来源页时交由窗口壳收合 |
| 跨页入口 | 远征战帖敌阵图标 → 魔物卷；战斗结算新收录横幅 → 对应魔物；居所「查看异闻传记 →」 → 人物卷；本阵「茶亭」 → 邻里卷；营地历书「岁时印录」 → 岁时卷 |

---

## 六、维护与验证命令

改动图鉴模型、契约、界面、音效或文案后，依次执行（全程使用隔离存档，不读写玩家真实进度）：

```sh
# 1. 素材布局与空白格式检查
python3 tools/check_asset_layout.py && git diff --check

# 2. 角色名称表同步校验（仅修改 sprite_list.xlsx 后）
python3 tools/sprite_cleanup/sync_character_names.py --check

# 3. 无头全量回归（内含 tests/ui/test_codex.gd、test_camp_npcs.gd、test_growth_panels.gd、test_ui_motion.gd）
Godot --headless --path . --script tests/test_runner.gd

# 4. 界面细化与键盘快捷键回归（含图鉴无描边与 Q/E 切卷校验）
Godot --headless --path . --script tests/ui/test_ui_refinement.gd

# 5. 实机窗口 Retina 高分预览图导出（输出至 .local/artifacts/codex-preview/，须逐页目检）
Godot --path . --script tools/ui/preview_codex.gd
```
