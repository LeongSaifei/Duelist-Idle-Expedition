# 图鉴界面排版与设计规范（Codex 9.0「书斋博物志」）

[界面文档](README.md) · [图鉴设计与接口](codex-system-design.md) · [设计理念与视觉规范](design-principles.md) · [字体规范](typography.md) · [动效规范](motion.md)

本规范定义《远征旅团》**《图鉴》界面（Codex 9.0「书斋博物志」）**的像素网格几何、材质色板、光影着色器、排版层级、六卷对开版式、隐藏式拟物交互、程序化书斋拟音以及统一分卷接口契约。后续凡改动图鉴视觉、排版、文案、动效或新增分卷，均以本规范为唯一设计准绳，并与 [设计理念与视觉规范](design-principles.md) 的全局红线保持一致。

---

## 一、设计定位与克制边界

1. **书斋器物化，拒绝工作面板感**
   - 画面核心是一册摊开于深胡桃木书案上的和装线装《图鉴》：案头陈设木格和纸行灯、黄铜放大镜、青瓷朱泥印盒与垂坠朱丝书签带；所有交互尽量藏于器物、纸角、折耳与画幅本体之中，避免堆砌现代工具栏、机械页码条与多列密集灰线表单。
2. **主阅读面留白，细节按需展开**
   - 右页默认仅呈现「全幅像素生态/器物/风景画窗 + 正名 + 手刻朱泥方印（`HankoSeal`）+ 单行像素图标摘要（`IconSummaryBar`）+ 柔和留白手记」，将五列考据数据表（`CodexFactTable`）与出没/栖息名录收纳于右缘仅露 `20px` 折耳的可拉出半透明宣纸夹签（`CodexMarginSlip`）。
3. **严格遵守全局 UI 工程红线**
   - 唯一固定 `1120 × 700` 无顶栏逻辑画布、零 `border_width > 0` 显性外描边、全站严格 `2× / 3×` 整数 `TEXTURE_FILTER_NEAREST` 像素采样、零原生 `tooltip_text`、所有文本经 `UI.set_copy()` 写入且文案外置至 `data/copy/codex_ui.json`。
4. **纯粹博物收录，不设重复领奖**
   - 所有收集奖励归口「功绩阁」（`scripts/models/achievements.gd`）；图鉴各卷、卡片及营地入口均不设红点、未读角标或里程碑领奖条。

---

## 二、画布与物理几何规范

### 1. 固定逻辑画布与书册几何

核心常量统一定义于 `scripts/views/codex/codex_page_specs.gd` 与 `scripts/views/codex/codex_desk_art.gd`：

| 参数 | 逻辑尺寸（`1120 × 700`） | 2× 像素网格（`560 × 350`） | 说明 |
| --- | --- | --- | --- |
| 窗口逻辑画布 | `1120 × 700` | `560 × 350` | 无顶栏固定画布，小屏等比缩放不重排 |
| 书册外框 `_book_rect()` | `x=56, y=28, w=970, h=632` | `x=28, y=14, w=485, h=316` | `BOOK_LEFT=56`, `BOOK_TOP=28`, `BOOK_RIGHT_MARGIN=94`, `BOOK_BOTTOM_MARGIN=40` |
| 书脊中缝 `_spine_x()` | `x = 56 + 970 × 0.486 ≈ 527.4` | `x ≈ 263.7` | `SPINE_RATIO = 0.486`，左页略窄便于视觉聚焦右页鉴赏画窗 |
| 左页内框 `_left_page_rect()` | `x=78, y=46, w=425.4, h=596` | — | 外边距 `PAGE_PAD_OUTER=22`，中缝距 `PAGE_PAD_GUTTER=24`，上下 `18` |
| 右页内框 `_right_page_rect()` | `x=551.4, y=46, w=452.6, h=596` | — | 距中缝 `24px`，距右切口 `22px`；故事正文另加 `margin_right=24px` 避让夹签折耳 |
| 左页卡墙间距（魔/人/邻） | `h_sep=10, v_sep=12` | — | 恒定 3 列卡片，单卡高度 `142px`，最小宽 `108px` |
| 底角翻页折角热区 | `44 × 44`（左右底角） | — | 左底角 `(56, 616)` 上翻，右底角 `(982, 616)` 下翻，支持点击与拖拽 |

### 2. 右缘六枚织锦露耳书签

六卷顺序由 `CodexContract.VALID_VOLUMES` 锁定，自 `y = book.y + 28 = 56` 起纵向排布，每枚高 `66px`、间距 `7px`：

| 序号 | 分卷 ID | 书签竖排字 | 卷名 | 织锦底色 | 未激活几何 | 激活态几何（伸出连体） |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `monsters` | 魔\n物 | 魔物卷 | `#654c39` | `x=book.end.x+6`, `w=46`, `z=0` | `x=book.end.x-6`, `w=60`, `z=2` |
| 2 | `humans` | 人\n物 | 人物卷 | `#4e5a63` | 同上 | 同上 |
| 3 | `neighbors` | 邻\n里 | 邻里卷 | `#5b614b` | 同上 | 同上 |
| 4 | `items` | 器\n物 | 器物卷 | `#7a5b3b` | 同上 | 同上 |
| 5 | `regions` | 地\n志 | 地志卷 | `#3f5e5c` | 同上 | 同上 |
| 6 | `almanac` | 岁\n时 | 岁时卷 | `#72493d` | 同上 | 同上 |

- 悬停未激活书签时仅向右轻探 `+4px`（`0.14s` `TRANS_CUBIC`），切卷时书签宽与位置以 `0.18s` 平滑伸缩；激活书签采用暖和纸连体面并落 `2.5px` 朱砂竖线。

### 3. 案头可交互器物热区（`1120 × 700` 逻辑坐标）

所有热区与 `CodexDeskArt` 烘焙的 `560 × 350` 像素器物严格 `1:1` 对齐：

| 器物 | 常量 / 位置 | 热区 `Rect2` | 交互行为 |
| --- | --- | --- | --- |
| 木格和纸行灯 | `DeskArt.LANTERN_RECT`（左上案角） | `(4, 26, 44, 92)` | 点击切换「暖夜烛光 ⇄ 窗边日光」，驱动像素烛火与着色器 `lantern_level` |
| 黄铜放大镜垫托 | `DeskArt.LOUPE_RECT`（左下案角） | `(4, 566, 46, 114)` | 点击拾起 `104px` 圆形 `4× NEAREST` 放大镜；右键 / 再点垫托 / `Esc` 轻放回 |
| 青瓷朱泥印盒 | `DeskArt.SEAL_BOX_RECT`（右下案角） | `(1042, 594, 68, 86)` | 点击蘸朱泥，底部「博物」朱印绽放光晕并触发当前右页方印落印弹动 |
| 书脊垂坠朱丝书签带 | 中缝底端动态定位 | `(spine_x - 16, book.end.y - 6, 32, 46)` | 向下轻拉并回弹，优先轮巡本卷盖有「赏」印的藏书收藏，无赏印时跳转本卷精选条目 |
| 四季案头风物微景 | `DeskArt.SEASON_TOKEN_RECT`（书签底与印盒间） | `(1042, 514, 66, 62)` | 随营地实时季节切换 2× `NEAREST` 像素案头小物（春樱笺 / 夏竹穗 / 秋红枫 / 冬雪松） |

---

## 三、材质、色板与光影规范

### 1. 核心材质色板

| 材质层 | 色值 | 用途与实现 |
| --- | --- | --- |
| 深胡桃木书案 | `#3a261a` → `#24160e` | `64×64` 像素木纹 tile C++ `blit_rect` 拼接，耗时 `< 15ms` |
| 靛青布面硬壳书衣 | `#2d3b49` / `#222d38` | `4px` 像素黄铜包角 + 5 层柔和落地 AO 投影 |
| 手工暖米和纸页 | `#f6eedc` / `#f2ead7` / `#ebe2cc` | 双层纤维颗粒微扰 + 书页侧切叠厚（逐像素明暗层纹） |
| 织锦书脊堵头布 | 朱砂 `#9e4232` / 暖金 `#d8b66c` 交织 | 中缝顶底 `codex_desk_art.gd` 像素级丝线编织 |
| 正文主墨 / 次墨 | `#2c231b` / `#3f3326` / `#7a6c59` | 高可读暖褐墨色，避免纯黑 `#000000` 带来的刺眼生硬感 |
| 语义点缀色 | 朱砂 `#9e4232`、泥金 `#c4923e`、苔松 `#4c6b53` | 仅用于方印、选中底线、达标珠点与当前当令标记，严禁大面积高饱和铺底 |

### 2. 双模式书斋着色器光影（`assets/codex/shaders/codex_book.gdshader`）

所有光照与微尘均量化到 `560 × 350` 像素网格，杜绝亚像素闪烁：

| 氛围模式 | `lantern_level` | 光源方向与色温 | 纸面表现 |
| --- | --- | --- | --- |
| **暖夜烛光**（默认） | `0.72` | 左上行灯放射暖琥珀光池（含极轻 `sin` 呼吸摇曳），四周案面自然压暗入影 | 暖和纸偏蜂蜜米黄，中缝曲面纸拱投下温润折影，8 枚 `1px` 像素暖尘缓漂 |
| **窗边日光**（熄灯） | `0.00` | 右上障子窗斜射柔和冷白日影格栅，透出实时营地 `page_daylight` 昼夜色温 | 纸面清透亮白，色彩还原精准，与烛光态形成鲜明但舒适的明暗对照 |

- **翻页折角动态阴影**：拖拽左右底角时实时更新 `curl_drag`（`-1.0 .. 1.0`），在对应页底投影柔和曲面折影。
- **前景 2.5D 立体分离三层结构**（魔物 / 人物 / 邻里右页生态画窗）：
  1. 中景空气透视退让与中央暖光地池（柔化角色正后方山脊对比，保持两翼景物锐利）；
  2. 贴合角色真实足宽的双层接地影（`codex_page_canvas._draw_stage_ground_shadow`：核心接触 AO 影 + 顺左上日光斜向投影）；
  3. 角色受光材质 `assets/codex/shaders/codex_figure_depth.gdshader`（左上暖色肩线受光 + 右下冷调背光收边 + 背光侧 `1-texel` 极淡立体影；未录墨拓态强制 `strength = 0.0`）。

### 3. 零显性外描边红线

- 严禁给卡片、按钮、考据夹签、画窗、方印底板设置 `border_width > 0` 的矩形描边线框。
- 层次完全依靠 **纸面明度差 + 顶沿 `1px` 受光高光 + 多层柔和落地阴影 + 选中态底部 `2.5px` 朱砂细线** 建立；唯一允许的描边为键盘导航 `:focus-visible` 焦点环（`UI.focus_ring()`）。

---

## 四、排版规范与可读性底线

### 1. 双轨字体与字号阶梯

统一经 `Typography.apply(node, role)` 设置，严禁手写 `load("res://assets/fonts/...")` 或 `font.get_string_size()`（测量一律使用 `Typography.text_width()`）：

| 视觉层级 | `Typography` 角色 | 基准字号 | 适用场景 |
| --- | --- | --- | --- |
| 右页条目正名 | `&"display"` | `22px` | 魔物/人物/邻里/器物/地志/岁时右页主标题 |
| 左页卷题 / 锋面长牌名 | `&"heading"` | `15–16px` | 左页顶栏卷名、季候天气长牌标题 |
| 卡片名 / 夹签小标题 / 节气季标 | `&"section"` | `12px` | 左页标本卡标题、考据夹签抬头、四季竖标 |
| 右页手记正文 | `&"body"` | `13px`（行距 `7px`） | `Facts.style_story()`，暖墨 `#3f3326`，无红竖线装饰 |
| 图标摘要 / 珠轨标签 / 事实键值 / 淡墨低语 | `&"caption"` | **`11px`** | `IconSummaryBar`、邻里五阶情谊珠轨、地志五关珠轨、`CodexFactTable`、淡墨低语 |
| 极微单字朱印 / 纯数字计数 | `&"caption"` | `8–10px`（仅限单字/纯数字） | 「今」「通」「主」方印单字、`×99` 角落小数字、节气卡副数字 |

> [!IMPORTANT]
> **中文可读性底线（`≥ 11px`）**：凡包含 2 字及以上的中文标签、状态、珠轨名称、放大镜线索、摘要数值，字号**严禁低于 `11px`**；`8–10px` 仅允许用于极小印章内的单个汉字或纯数字角标。

### 2. 右页主阅读面与宣纸考据夹签（`CodexMarginSlip`）排版

右页严格划分为「默认主阅读面」与「按需滑出考据面」两层，确保开卷呼吸感与信息完整度兼得：

1. **主阅读面结构（自上而下，间距 `8–10px`）**：
   - **全幅像素画窗**：魔/人/邻 `232px` 高、地志/岁时 `214px` 高、器物 `196px` 高，四隅手绘宣纸裱角，悬停顶沿轻浮 `1.5px` 暖白受光细线。
   - **极简无字墨点行**（仅魔/人已录条目）：画窗下方居中排布 `12×12` 无字朱砂/墨灰圆点，用于切换招式演示。
   - **题铭行**：`正名 (22px)` + `HankoSeal 手刻方印` + 弹性留白 + `28×28 卷角木印直达钮`（按场景显隐：居所/茶亭/行囊/商铺/锻造坊/远征）。
   - **单行摘要 / 珠轨**：
     - 魔物 / 人物 / 邻里 / 器物 / 岁时：`IconSummaryBar` 单行排布 `12×12` 像素图标 + 关键短值（如品类、击败/等级、持有数、估值、节气时长），悬停每项浮现 2 字淡墨低语；
     - 邻里已相识条目：额外展示 `30px` 高的**五阶朱丝情谊珠轨**（5 枚圆珠 + `11px` 情谊称号，第 5 阶鎏金）；
     - 地志已探索条目：展示 `34px` 高的**五关踏破珠轨**（5 枚可点圆珠 + `11px` 关序标签，第 5 关朱金）。
   - **留白诗意手记**：位于 `Facts.scroll_body()` 内，右侧强制预留 **`margin_right = 24px`** 安全缓冲区，确保任何长段中文手记绝不与右缘 `20px` 考据夹签折耳重叠。
2. **可拉出宣纸考据夹签（`CodexMarginSlip`）**：
   - 展开宽 **`SLIP_WIDTH = 414.0px`**，半透明暖宣底（`#f6eedb @ 96%`），左侧柔和多层投影；收合时仅在右缘垂直 `64%` 处露出一枚 `20×66px` 半透纸耳与极简竖排笔触纹（完美避开顶部题铭木印与中部正文主视线）。
   - 内部承载分卷考据抬头（`博物考据 / 器物考据 / 地志考据 / 岁时考据`）+ `CodexFactTable`（每行最多 5 项、`h_separation = 8px`、行间 `18px` 配中置 `1px` 淡褐细线、长说明独占一行；`414px` 宽度确保 5 字招式名如「抖落毒孢子」稳定单行不折行）+ 出没关卡 / 栖息魔物直跳名录。

### 3. 文案外置与标点格式规范

- **100% 文本外置**：严禁在 `scripts/views/codex/*.gd` 中硬编码任何中文 UI 展示文案，所有提示、方印、低语、夹签标题统一维护于 `data/copy/codex_ui.json`（Codex 9.0 新增词条均以 `codex_v9.*` 命名）并经 `GameText.codex_ui(...)` 读取。
- **并列分隔符禁用中点 `·`**：并列标签一律调用 `CopyFormat.meta(a, b)` 生成 `U+2004` 三分空格（如 `首领 已退治`），由 `tools/check_glossary.py` 强制门禁校验。
- **统一赋值入口**：凡给 `Label` / `Button` 赋值文字（含清空 `""`），一律使用 `UI.set_copy(node, text)`，由 `tools/check_engineering_standards.py` 强制门禁校验。

---

## 五、全六卷对开版式与三阶纸本工艺规范

六卷采用 **100% 同构的「左目右鉴」对开骨架**，仅按题材定制左页目录网格与右页画窗媒介：

| 分卷 | 总条目数 | 左页目录布局与筛选 | 右页主画窗（2× NEAREST） | 三阶纸本工艺状态 |
| --- | --- | --- | --- | --- |
| **魔物卷** | 50（40 常规 + 10 首领） | 3 列标本墙 + 7 枚 `16×16` 像素系谱印章 + 苔松三态收录快筛（全/已录/未录） | `224×108` 实景浮世绘像素栖境 + `2.0×` 真实比例活态精灵 + 弹道演武 | `unseen` 古宣石拓（汉字版号） / `seen` 素宣淡彩 / `defeated` 全彩裱角（首领加泥金霞纹与「主」印） |
| **人物卷** | 50（六职业） | 3 列标本墙 + 7 枚 `16×16` 像素职业印章 + 苔松三态收录快筛 | 同上（同 `2.0×` 世界身高标尺，全动作锁定缩放不抖动） | `locked` 未锁石拓 / `unrecruited` 淡彩「可募」 / `recruited` 全彩「麾下」 |
| **邻里卷** | 36（营地邻里与猫犬） | 3 列标本墙 + 町家设施分类像素印章 + 苔松三态收录快筛 | 町家四景 + `28×36` 高精立绘 + 伴侣朱金「伴侣」印与祝言 + 五阶情谊珠轨 + 夹签内 16×16 信物/签名小物与故交直跳芯片 | `locked` 未至 / `unrecruited` 待结识 / `recruited` 已相识（伴侣落朱金「伴侣」印） |
| **器物卷** | 100（7 资材 / 12 补给 / 7 礼盒 / 54 闲趣小物 / 10 珍玩 / 10 锻件） | 4 列贴画墙 + 7 枚品类印章（含专属 `trinkets` 风铃印）+ 苔松三态拥有印章 | `224×98` 床之间漆木花台 + `96×96` 器物主图 + 床之间微标 + 夹签内「铃子点评」与出自/合拍邻里、节庆直跳芯片（含 55 件 `"camp"` 物品茶亭直达与行囊精确选中） | `unowned` 盲压四隅墨拓 / `discovered` 淡彩「曾」印 / `owned` 全彩矿彩点 + `×N` |
| **地志卷** | 10 远征地域（50 关） | 2 列 × 5 行横幅浮世绘名所贴画（一屏零滚动） | `224×112` 一域一景手绘名所版画 + 活态微粒 + 五关踏破珠轨 | `unvisited` 水墨舆图拓影 / `visited` 淡彩初稿 + `X/5` / `cleared` 全彩泥金 + 左上「通」印 |
| **岁时卷** | 53（12 天象 / 5 季候 / 24 节气 / 12 节庆） | 4 枚像素印章切换四目，四目皆零滚动一屏见底（24 节气按春夏秋冬 4×6 排布） | `224×98` 时令浮世绘景窗 + `72×72` 圆形朱印特写 + 12 节庆夹签内 16×16 节庆限定小物直跳芯片 | 未遇古宣盲压灰印（明示出现条件） / 已录朱彩 / 当令加右上「今」标与鎏金方印 |

---

## 六、隐藏式拟物交互、淡墨低语与无障碍规范

### 1. 六大隐藏式拟物交互

1. **直接画窗交互**：左键点画窗触发演武 / 邻里互动 / 器物折光 / 地志清风 / 岁时印章脉冲；右键翻转角色朝向；魔/人卷画窗下以无字 `12×12` 墨点切换具体招式。
2. **案头和式行灯**：点击左上行灯切换「暖夜烛光 ⇄ 窗边日光」，`0.28s` 平滑插值 `lantern_level`。
3. **黄铜放大镜（4× NEAREST）**：点击左下放大镜拾起后，跟随指针在 `104px` 圆形黄铜镜框内以 `3.0×–4.0×` 近邻放大检视左右页任意标本、邻里、器物、地域与岁时印章；扫过未录拓片时镜面内浮现 `11px` 淡淡金墨线索。
4. **可拖拽翻页折角 + 可轻拉朱丝书签带**：按住底角向内拖出 ≥ `34%` 行程松手即翻页（伴 `page_drag` 纸摩声）；向下轻拉中缝垂坠朱丝书签带松手直达本卷精选条目。
5. **未录拓片轻拭浮尘（`CodexRubbingOverlay`）**：对未录条目画窗按住左键轻拭，散出像素墨粉微粒并短暂拨开暗影显露线索，`1.6s` 后复归沉静。
6. **右缘可拉出考据夹签（`CodexMarginSlip`）**：点击或拉动右缘 `20px` 折耳滑出 `414px` 宣纸详表，翻页或切换分卷自动静默收合。

### 2. 键鼠路由与 `Esc` 优先级栈

- `Q / E`：在六卷书签间循环切换（配 `volume_turn`）。
- `← / →`、`A / D`、右页防抖滚轮（`220ms`）：翻阅当前卷上一条 / 下一条条目。
- `Space`（非按钮获焦时）：触发当前卷画窗演示或脉冲（魔/人卷为暂停/继续）。
- **`Esc` 严格三层优先级栈**（`CodexPage.handle_escape()`）：
  1. 若黄铜放大镜处于拾起态 → 放回案台（`loupe_put`），消费 `Esc`；
  2. 否则若当前任意卷的考据夹签处于展开态 → 平滑合上夹签（`slip_slide`），消费 `Esc`；
  3. 否则返回 `false`，交由管理窗口正常收合图鉴。

### 3. 零系统 Tooltip、淡墨低语与无障碍纪律

- **严禁原生 `tooltip_text`**：`tests/ui/test_codex.gd` 递归遍历整个 `CodexPage` 节点树，断言全子树 `tooltip_text` 100% 为空。
- **淡墨悬停低语（`CodexInteractiveLayer.show_whisper`）**：所有无字器物热区、像素筛选印章、卷角木印、摘要图标与招式墨点，仅在悬停时以 `0.14s` 淡入无框半透和纸小墨字（严格克制为 1–4 字，移开即消），既保留无字拟物纯净度，又保证首次上手零盲猜。
- **键盘焦点与按钮反馈隔离**：
  - 所有自定义绘制按钮（像素筛选印章、卷角木印、折耳、行灯、放大镜、印盒、翻页折角、招式墨点）一律使用共享 `UI.focus_ring()`（严格门控于 `UI.is_keyboard_focus_visible()`，鼠标点击不露硬框），并显式标注 `set_meta("ui_custom_feedback", true)`，避免全局 `UiButtonFeedback` 叠加方框高光。
- **减少动态效果（`set_motion_enabled(false)`）**：立即终止所有 Tween，停止 `CodexPage`、`CodexInteractiveLayer`、全部子分卷及卡片的 `_process()` 轮询，归零丝带摆角、翻页进度与烛火摇曳，保持静帧可读。

---

## 七、书房程序化拟音规范

全部书斋音效均于 `scripts/views/shared/ui_audio.gd` 中以 `22.05kHz` PCM 程序化合成并按需缓存，零外部音频资源，经 `CodexPage.sound_requested` → `UiAudio.play_codex(kind)` 路由至 `UI` 总线。**硬性纪律：鼠标悬停全程静音。**

| 音效键（`CodexContract.SOUND_*`） | 触发场景 | 音量 (`dB`) | 冷却 (`ms`) | 质感设计 |
| --- | --- | --- | --- | --- |
| `book_open` | 切入《图鉴》打开书册 | `-15.5` | `180` | 布面精装书轻落胡桃木案 + 和纸展页 |
| `volume_turn` | 切换右缘六卷织锦书签 / `Q` `E` | `-16.5` | `95` | 厚叠书页连翻 + 丝签轻拂 |
| `page_flip` | 翻阅已录条目 / 拖拽松手翻页 | `-18.0` | `45` | 先掀宣纸页角，再柔和落纸 |
| `page_drag` | 拖拽底角翻页折角途中 | `-20.0` | `90` | 极轻宣纸纤维滑摩微响 |
| `ink_brush` | 切换像素印章筛选 / 非战斗互动 | `-19.5` | `40` | 兼毫笔锋拂过宣纸 |
| `seal` | 点击岁时御朱印落印 | `-15.0` | `18` | 温润黄杨木印压实宣纸 |
| `seal_dip` | 点击右下青瓷朱泥印盒 | `-16.0` | `110` | 轻叩瓷盒蘸泥 + 朱印微弹 |
| `ema_blind_tap` | 点击未录墨拓 / 未至地域 / 未遇条目 | `-18.0` | `18` | 轻柔空叩盲压纸木声 |
| `chime` | 珍品器物 / 岁时印章 / 高情谊邻里共鸣 | `-23.0` | `18` | 远景低频铜铃克制余韵 |
| `lantern_flick` | 拨动左上案头和式行灯 | `-16.5` | `120` | 轻拨灯芯木栓 + 暖火微燃 |
| `loupe_pick` / `loupe_put` | 拾起 / 放回左下黄铜放大镜 | `-17.0` / `-16.5` | `75` | 黄铜轻触垫托的清脆短音 |
| `ribbon_pull` | 向下拉动垂坠朱丝书签带 | `-17.5` | `110` | 丝带滑过书脊与回弹轻响 |
| `rubbing_dust` | 轻拭未录石碑拓片散落墨粉 | `-21.0` | `140` | 细腻炭粉拂纸沙沙声 |
| `slip_slide` | 拉出 / 收合右缘半透宣纸考据夹签 | `-18.5` | `80` | 轻薄宣纸顺书页滑出的柔和摩挲 |
| `actor:<visual_id>:<action>` / 通用受击 | 画窗演武试招与飞行物命中 | `-17.0` / `-22.5` | `55–130` | 复用战场同源招式拟音，退远景防噪 |

---

## 八、统一组件与分卷接口契约

### 1. 专属对开分卷统一契约（`CodexContract.SPREAD_METHODS`）

器物卷（`codex_items_spread.gd`）、地志卷（`codex_regions_spread.gd`）、岁时卷（`codex_almanac_spread.gd`）及未来任何新增专属对开分卷，**必须**实现 `CodexContract.SPREAD_METHODS` 定义的 **13 项统一方法**，由 `CodexContract.validate_spread_interface(spread)` 自动校验，`CodexPage` 通过 `_active_spread()` / `_all_spreads()` 与统一 `_on_spread_page_flipped(dir, spread)` 调度，严禁在主控页编写重复的逐卷 `if/elif` 分支。同时三态筛选（`CodexContract.COLLECTION_FILTERS`）、器物跳转目标（`CodexContract.VALID_JUMPS`）、器物快照字段（`CodexContract.ITEM_ROW_KEYS`）与邻里快照字段（`CodexContract.NEIGHBOR_ROW_KEYS`）均由 `CodexContract` 统一契约收口：

| 统一方法签名 | 职责 | 兼容别名（如有） |
| --- | --- | --- |
| `bind_whisper(show_fn: Callable, hide_fn: Callable) -> void` | 绑定淡墨低语回调并同步至内部 `MarginSlip` 与 `IconSummaryBar` | — |
| `layout_pages(lp: Rect2, rp: Rect2) -> void` | 对齐左页与右页（含 `right_host`）的物理版心矩形 | — |
| `set_daylight(value: Vector3) -> void` | 接收营地实时昼夜光色并同步画窗 | — |
| `set_motion_enabled(enabled: bool) -> void` | 同步减少动态开关至画窗、`MarginSlip` 与 `CodexRubbingOverlay` | — |
| `step_entry(delta: int) -> void` | 按当前筛选列表前后翻页（`←/→`、滚轮、底角翻页共用） | `step_item` / `step_region` |
| `pulse_active() -> void` | 触发当前条目的拟物主反馈（`Space` 与画窗点击共用） | `pulse_active_item` / `pulse_active_region` / `pulse_active_entry` |
| `focus_featured() -> void` | 响应拉动朱丝书签带，直达本卷精选条目 | `focus_featured_item` / `focus_featured_region` / `focus_featured_entry` |
| `tuck_margin_slip(emit_audio := false) -> bool` | 若考据夹签处于展开态则收合并返回 `true`（翻页静默、`Esc` 发声） | `close_margin_slip_if_open` |
| `play_hanko_stamp(animated := true) -> void` | 响应右下印盒蘸泥，触发当前页 `HankoSeal` 落印微弹 | — |
| `loupe_inspect(global_pos: Vector2) -> Dictionary` | 响应 `4× NEAREST` 黄铜放大镜查询，返回 `{texture, region, stage_rect, zoom, modulate, clue, bg_color}` | — |
| `get_right_page() -> Control` | 返回右页内容根节点，供 `CodexPage._on_spread_page_flipped()` 施加统一翻页淡入 | — |
| `current_entry_id() -> String` | 返回当前展示条目 ID，供跨卷单步回溯与「赏」藏书印键生成 | — |
| `is_full_mastery() -> bool` | 返回该分卷是否达成 100% 满收录，驱动右缘书签鎏金丝与左页「满」印 | — |

### 2. 共享拟物组件与缓存管理规范

| 模块 | 公开入口 | 缓存登记（`CacheRegistry`） |
| --- | --- | --- |
| `codex_desk_art.gd` | `get_base_texture()`、`get_loupe_texture()`、`get_season_token_texture(season_idx)`、`clear_cache()` | 已登记 `CacheRegistry.register(clear_cache)` |
| `codex_icons.gd` | `get_icon_16(id, col)`、`get_icon_12(id, col)`、`configure_seal_filter_button(...)`、`configure_wooden_stamp_button(...)`、`clear_cache()` | 已登记 `CacheRegistry.register(clear_cache)` |
| `codex_fact_table.gd` | `set_facts(facts, notes)`、`style_story(label)`、`scroll_body(page)`、`create_colophon_link(...)`、`create_colophon_badge(...)`（全卷考据夹签跨卷锚点与 18×18 像素图标唯一构建入口） | 无静态大纹理缓存 |
| `codex_interactive_layer.gd` | `layout_props(...)`、`set_season(idx)`、`show_whisper(...)`、`hide_whisper()`、`toggle_lantern(...)`、`set_loupe_active(...)`、`trigger_ribbon_pull(...)`、`trigger_seal_dip(...)`、`CodexRubbingOverlay` | 已登记 `CacheRegistry.register(clear_cache)` |
| `codex_margin_slip.gd` | `set_open(open, emit_audio)`、`get_content_box()`、`HankoSeal`（`set_seal` / `play_stamp_in`，按 `Typography.text_width` 光学定宽）、`IconSummaryBar`（`set_items`） | 无静态大纹理缓存 |
| `codex_items_spread.gd` | `_pedestal_texture(st, rarity)`、`clear_cache()` | 已登记 `CacheRegistry.register(clear_cache)` |

> **叠加层避让红线（Codex 10.0 精算坐标）**：跨卷折返印（`back_volume_btn`，`22×22`）固定落于中缝顶端空槽 `(sx - 11, b.y + 12)`，距左右页版心各有 `13px` 净空；满卷鎏金「满」章（`18×18`，`11px` CJK）落于左页卷名右侧 `(b.x + 116, b.y + 20)`，距右端计数 `>250px`；藏书「赏」朱砂印（`22×22`，`11px` CJK）落于 `(b.end.x - 50, b.end.y - 74)`，与右下「博物」章 `(b.end.x - 50, b.end.y - 44)` 形成垂直压角印列；行囊反向查图鉴图标严禁跨模块引用 `codex_icons.gd`，统一走已登记的 `UIIcons.texture_at("book", 16, &"dark")` 并落于右栏顶沿空木面 `(right - 34, -1)`。

### 3. 必过工程门禁与视觉验收清单

每次修改图鉴界面代码、样式、文案或资源后，须全部通过以下 5 项核验：

```sh
# 1. 工程红线、术语词典、Tooltip 策略、素材布局与空白检查（全部 0 问题）
python3 tools/check_engineering_standards.py \
  && python3 tools/check_glossary.py \
  && python3 tools/check_tooltip_policy.py \
  && python3 tools/check_asset_layout.py \
  && git diff --check

# 2. 全量无头回归测试（含 test_codex.gd 全部 Codex 9.0 交互、统一接口、CacheRegistry 与零 Tooltip 断言）
Godot --headless --path . --script tests/test_runner.gd

# 3. 界面精细度与快捷键回归
Godot --headless --path . --script tests/ui/test_ui_refinement.gd

# 4. 实机 Retina 2× 全卷截图巡检（目检暖夜烛光/障子日光、夹签单行不折行、11px 珠轨、零遮挡重叠）
Godot --path . --script tools/ui/preview_codex.gd
```
