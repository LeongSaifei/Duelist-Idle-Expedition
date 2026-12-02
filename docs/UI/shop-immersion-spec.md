<!-- doc-meta: kind=spec status=active -->
# 商铺界面设计、排版与接口规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [本阵设计与接口](camp-headquarters.md) · [字体规范](typography.md) · [动效规范](motion.md)

本规范定义《远征旅团》**商铺（`ShopPage`）**实景特写案台的视觉体系、排版字族、光影着色、弹簧微物理、双轨交互与跨模块统一接口，适用于后续所有商铺功能扩展、视觉微调与验收评审。

---


常备、特惠和寄售的数量框支持单件、千件、百万件。特惠货架的数量单位为货架展示的一份整包。报价实时计算，余额、库存、容量或营历日购入额度不足时拒绝整笔。部分常备补给在常备和特惠货架共用购入额度，摇铃补货不重置。松木捆报价随营地等级和满额清算价值上涨，加速沙漏与材料箱也有清算价格下界。招财符按已解锁区域定价。营历日额度为松木捆 12、加速沙漏 2、材料箱 4、祈材线香 4、招财符 6。存档保存已购数量，特惠购买也计入同一道具的额度。

## 一、空间架构与画布准则

1. **唯一固定逻辑画布与本阵五厅嵌入**
   - 严格运行于 **`1120 × 700`** 无顶栏固定逻辑画布，小屏等比缩放，严禁引入窄屏重排分支或独立全局顶栏。
   - 经 `CampPage.bind_shop_panel()` 嵌入为本阵第 5 子厅（`active_drawer == "shop"`），共用本阵 `RoomTopBar`（左上「庭院」通行札、右上五枚木雕挂札）与障子门转场；独立挂载时由自身 `TopLeftChrome` 提供返回与木匾。
2. **双态空间：全景室内 ⇄ 镜头推近「实景特写案台」**
   - **全景态**（`ShopStage`，`560 × 350 × 2×`）：展示左特惠暖帘摊、中掌柜铃子与黄铜天平、右三层杉木多宝格，以及集市日左下角行商推车。
   - **特写态**（`ShopCloseupStage` + `ShopCloseupDraw`）：点击任意实体摊位后，`ShopStage` 执行 `0.26s` 平滑缩放推镜（`1.0 → 1.30–1.36×`）与景深压暗，全画幅切入对应物理案台：
     - **上案区（`y = 66..482`）**：展示当前摊位实景器物（特惠绯毛毡长案 + 挂铃 / 三层满墙百货架 / 蓝染包袱布 + 大黄铜天平 / 行商彩旗货车）。
     - **前景杉木柜台（`y = 484..700`）**：自左向右依次排布案头蜂蜡小烛台、活态掌柜铃子（4× `NEAREST`）与老黄花梨木算盘、黑漆金粉莳绘鉴物托盘（寄售态隐藏）、巴掌大手抄和纸便签（`376 × 134`）、锻铁包边可掀盖老杉木钱箱。
     - **左右隐藏导航区（`x = 0..68` / `1052..1120`，`y = 146..436`）**：露出相邻实景器物一角，彻底替代旧版顶部文字切换条（`StationEaveBar`）。
3. **硬性禁区（Red Lines）**
   - 禁止恢复右侧表单抽屉（`MerchantFolio`）、三行大白价卡、`ScrollContainer` 滚动条、`OptionButton` 下拉框与顶部摊位文字标签条。
   - 禁止给面板、便签、价签、按钮、木牌绘制显性外框、双线框或粗横条（键盘焦点环与传统朱砂方印除外）。

---

## 二、排版、字族与文案规范

### 1. 双轨字族与字号角色矩阵

遵循全站 [字体规范](typography.md) 与 [设计理念与视觉规范](design-principles.md#一设计哲学材质与对比度)，商铺所有自绘与节点文字按用途锁定角色，禁止混用未登记字号或绕过 `Typography` 直接 `draw_string`：

| 元素 | 字体角色 | 字号 | 主墨色 / 纸面色 | 排版入口与规则 |
| --- | --- | --- | --- | --- |
| 暖帘五字题字 / 行商布旗 | `Typography.PLAQUE`（字酷堂匡山楷书） | `15px` / `14px` | `#f8eed4` / `#fff0cf` | 所有字形必须原生存在于 `plaque_calligraphy.res`，禁止使用会触发回退的异体字或日文新字体（例如必须用简体 `惠` 而非 `恵`）。 |
| 左上钱袋读数 / 天平右盘总价 / 便签商品名 | `Typography.HEADING`（Crimson Pro + 方正筑紫老明朝） | `14px` | `#fae098`（深木）/ `UI.INK`（和纸） | 图标与金额统一走 `Typography.draw_icon_text()` / `icon_text_width()`，间距随字号由 `CopySpacing.inline_gap()` 生成。 |
| 便签正文说明（含内嵌资源图标） | `ResourceText`（`&"body"`，IBM Plex Sans + 霞鹜文楷） | `12px` | `UI.MUTED` | 经 `CopyCatalog.item_desc_for_rich_text()` 渲染，图标随面色自动匹配 `&"light"` / `&"dark"`。 |
| 便签朱砂盖印钮文案 | `Button` + `UI.set_copy()`（`&"heading"`，`&"dark"` 图标面） | `13px` | 按钮主色 / 禁用态色 | 由共享 `LevelCopy` 原生混排 `[[icon:gold]]` 并自动匹配按钮悬停/禁用墨色与垂直视觉居中，按钮规格 `158 × 36` 靠右对齐，左置朱砂水印或受阻原因。 |
| 价签、折扣札、持有数、货架分类木牌、铃子气泡 | `Typography.CAPTION` | `10px–12px` | `UI.INK` / `#fae091` / `#a63020` | 折扣统一用 Unicode 减号 **`−%d%%`**；图标与数字走 `Typography.draw_icon_text()`；铃子气泡单句克制在 16 字内。 |
| 未解锁百货火漆等级印 | `Typography.draw_level()`（Crimson Pro 双级斜体 `Lv` + 粗数字） | `11px` | `#faebd0` | 必须使用 `Typography.draw_level()` 与 `Typography.level_width()`，严禁手拼 `"Lv"` 或 `"级"`。 |

### 2. 文案单源、术语与情谊规则

- **数据驱动单源**：全部玩家可见文案集中在 `data/copy/shop_bag_ui.json` 与 `data/copy/labels/shop_bag_ui.json`，通过 `GameText.shop_bag_ui()` 与 `Glossary` 解析；`.gd` 脚本中禁止硬编码中文判断或直接拼接中文句子。
- **暖帘与术语统一**：遵循 `data/terms.json`，暖帘五幅题字锁定为 `["商", "铺", "每", "日", "惠"]`，严禁出现已淘汰称呼（如旧称或异体字）。
- **受阻反馈按语义分流**：区分 `sold`（已售罄）、`locked`（未解锁）、`full`（库存已满）与 `shortage`（资材不足）四类状态，分别触发对应和纸便签提示与铃子短句，避免售罄误报缺金。
- **情谊隐藏原则**：所有对白、气泡、价签与便签均隐藏情谊点数、增减值与升阶门槛，仅在铃子小茶托顶栏展示已生效的折扣/加成结果。

---

## 三、材质、像素密度与无框层次规范

1. **统一 2× 整数像素密度（`TEXTURE_FILTER_NEAREST`）**
   - 室内全景为 `560 × 350` 放大 2 倍至 `1120 × 700`；特写案台 16 张离线贴图由 [generate_shop_closeup_art.py](../../tools/ui/generators/generate_shop_closeup_art.py) 按同等 2× 像素比例生成至 `assets/shop/closeup/`，运行时统一开启 `TEXTURE_FILTER_NEAREST`，杜绝亚像素模糊与混合清晰度割裂。
   - 物品图标全部调用 `UIIcons.texture_at()` 已登记规格（特惠 `56px`、百货/寄售 `50px`、行商 `68px`、行内资材 `12/14/16px`），零未登记尺寸报错。
2. **材质与色彩谱系**
   - **杉木与胡桃木**：前景老杉木柜台与三层多宝格以木纹年轮、企口板缝、层板顶沿暖光倒角与柜内顶部环境光遮蔽（AO）塑造深度。
   - **绯毛毡与蓝染刺子绣**：特惠长案用织锦麻叶暗纹绯毛毡配金线绣边；寄售左半用七宝暗纹蓝染包袱布配米白手工刺子绣针脚，超过 9 件时仅在右下布角折起可掀翻页折角。
   - **黑漆莳绘与古黄铜**：黑漆鉴物托盘内衬朱漆并点缀四角金粉莳绘；招财福铃与车旋天平采用金属球面/柱面分阶高光像素渐变；钱箱采用锻铁铆钉箍带与锤纹铜锁牌。
   - **巴掌大和纸便签**：复用 `UI.padded_ornament(..., "washi_inlay")` 柔投影与 `UI.draw_washi_grain()` 宣纸纤维肌理，右上角折页，左下角淡朱砂方印（「成」/「大」），仅在受阻时让位于受阻说明，保持全屏唯一高对比朱砂主印焦点。

---

## 四、光影着色与弹簧微物理规范

1. **纯加法特写着色器（`assets/shop/shaders/shop_closeup.gdshader`）**
   - 强制采用 **`render_mode blend_add`**，避免普通 alpha 叠色造成木纹与暗红织锦发灰。
   - 合成五层克制光效：顶悬提灯暖晕（随昼夜 `night_weight` / `dusk_weight` 呼吸）、左侧案头蜂蜡烛光、昼间斜射障子窗暖光束、2×2 屏幕像素金色微尘、随光标平滑游移的黄铜/黑漆微光扫光。
   - 置于特写画布之上、手抄和纸便签之下，既让实景器物沉浸受光，又保证便签正文与价格极清可读。
2. **弹簧微物理与「减少动态效果」硬约束**

| 物理部件 | 驱动模型 | 减少动态效果（`motion_enabled == false`） |
| --- | --- | --- |
| 拖拽实物 | 横向速度驱动阻尼倾角 `_drag_tilt` + 弹性抬升投影分离 | 倾角归零，直接落位展示 |
| 黑漆托盘 | 选物/成交触发二阶弹簧 `_tray_bounce`（squash & stretch） | 静止无回弹，即时显示选中物 |
| 锻铁钱箱 | 成交木盖物理掀开 `_coinbox_lid_open` 露金吸币；受阻横向轻震 | 盖合静止，不播放飞行金币与星尘 |
| 招财福铃 | 悬摆主阻尼 `_bell_angle` + 绯红流苏二阶滞后摆 `_tassel_angle` | 归零静止，点击照常换货 |
| 黄铜天平 | 按估价对数映射目标倾角 `_scale_target_angle` + 阻尼轻晃 | 瞬时定格于目标倾角，无晃动 |
| 着色器与铃子 | 烛火摇曳、2×2 微尘、铃子眨眼与微倾跟看 | `motion_enabled = 0.0` 冻结抖动与微尘，仅保留文字气泡淡出 |

---

## 五、双轨交互、悬停白名单与快捷键

1. **「实物拖拽 + 器物轻点」双轨交易**
   - **拖拽轨**：特惠/百货/行商货品直接拖入前景黑漆托盘（或钱箱/便签）松手即成交；寄售物品拖上天平左盘称重估价，拖至天平右盘金堆（或钱箱）直接成交。
   - **轻点轨**：轻点任意在架实物即落盘/上秤并更新和纸便签；再点朱砂主印、钱箱、天平右盘或按 `Enter` 完成交易。
   - **滚轮与隐藏器物交互**：鼠标滚轮在百货/寄售切 `×1 / ×5 / 全售` 份数（悬停蓝染布多页区时翻页）；特惠右侧悬垂 5 枚铜钱招财福铃轻点或下拉即换货；寄售存在多余珍玩时天平底座旁现出刺绣小钱袋，二段点击清冗余；屏幕左右边缘露出的相邻实景器物轻点直切摊位。
2. **悬停提示白名单与 `HoverPlacement`**
   - 全页零原生 `tooltip_text`。
   - 仅保留商铺舞台白名单内的手绘浮签：`ShopStage` 全景摊位名札、`ShopCloseupStage` 左右边缘相邻器物名札（经 `HoverPlacement.place()` 约束于 `1120 × 700` 画布安全边距内）。
3. **`Esc` 与右键逐层退出优先级**
   - 优先关闭铃子小茶托（`CampNpcQuickMenu`）→ 其次取消正在进行的实物拖拽 / 撤销小钱袋二段武装 → 再次退出特写案台回到商铺全景 → 最后由本阵返回庭院。

---

## 六、统一接口契约与模块边界

### 1. 模块职责划分（严格 MVC）

- **业务规则与只读快照**：`scripts/models/workshop/bag_shop.gd`、`scripts/models/workshop/shop_transactions.gd`（报价、库存与成交均在模型层完成，视图只消费只读快照并发信号）。
- **页面编排壳**：`scripts/views/shop_bag/shop_page.gd`（对接 `CampPage` 与 `GameView`，统筹全景舞台、特写案台与铃子小茶托）。
- **全景舞台**：`scripts/views/shop_bag/shop_stage.gd`（560×350 室内画卷、镜头推近插值、昼夜窗景与全景热点）。
- **特写交互物理层**：`scripts/views/shop_bag/shop_closeup_stage.gd`（输入路由、双轨拖拽、弹簧物理、便签状态与着色器参数同步）。
- **特写纯绘制层**：`scripts/views/shop_bag/shop_closeup_draw.gd`（无状态静态绘制，保持单脚本远低于 2000 行工程红线）。
- **程序化拟物音效**：`scripts/views/shared/audio/ui_audio.gd`（`shop_pick`、`shop_place`、`shop_scale_tip`、`shop_coin_cascade`、`shop_bell_brush`、`shop_wrap_cloth`、`shop_shortage_knock` 共 7 组多层物理共振合成器 + 防重复微音高抖动）。
- **交易定价与结算单源**：商品、珍玩与货架数值维护于 [bag_shop.json](../../data/bag_shop.json)，购入与招货共用 `BagShop.purchase_quote()` 报价规则并由 `ShopTransactions` 校验结算（查询零副作用，成交时按当下营历日核价写盘）；掌柜铃子情谊每级提供购价 `-3%` / 寄售 `+3%`（常规购价折扣封顶 `24%`、寄售加成封顶 `28%`，严禁套利且严禁出售秘银）。

### 2. 公开接口表（外部调用方与测试唯一依赖入口）

| 模块 | 公开信号 / 方法 | 契约说明 |
| --- | --- | --- |
| `ShopPage` | `shop_action_requested(action, payload)`、`camp_requested()`、`npc_interact_requested(npc_id, verb)`、`npc_codex_requested(npc_id)`、`sound_requested(kind)` | 向控制器/本阵上抛玩家意图，不直接写存档。 |
| `ShopPage` | `set_embedded_in_camp(embedded)`、`present(snapshot)` / `render(snapshot)` / `present_snapshot(snapshot, context)`、`snapshot_domains()` | 统一页面契约；行商休市时立即收起行商特写避免残留。 |
| `ShopPage` | `open_station(key)`、`close_station(instant := false)`（兼容 `close_drawer`）、`step_station(dir)`、`get_active_station()`、`is_station_open()`（兼容 `is_drawer_open`） | 摊位切换与状态查询；`key` 支持 `daily / staples / sell / caravan`。 |
| `ShopPage` | `set_environment(dl, s_idx, mp)`、`set_npc_environment(dl, env, s_idx)`、`get_npc_environment()`、`set_motion_enabled(enabled)`、`apply_npc_feedback(result)`、`handle_escape()`、`handle_shortcut(event, viewport)` | 环境、动效偏好、邻里反馈与全局键盘路由。 |
| `ShopCloseupStage` | `open_station(next_station, snapshot, caravan_active)`、`refresh(snapshot, caravan_active)`、`close_stage()`、`set_open_progress(t)`、`set_environment(dl)`、`set_motion_enabled(enabled)`、`set_embedded_in_camp(embedded)` | 由 `ShopPage` 驱动的生命周期与环境同步接口。 |
| `ShopCloseupStage` | `get_active_station()`、`get_selected_key()`、`select_daily_slot(i)`、`select_staple(id)`、`select_sell_key(key)`、`adjust_quantity(step)`、`execute_primary()`、`trigger_bell_restock()`、`cancel_drag()`、`show_osuzu_speech(line, is_heart)`、`play_deal_preview_fx(glyph, swing_bell)` | 统一交互操作与演出接口。 |
| `ShopCloseupStage` | `item_slot_rects()`、`tray_drop_rect()`、`scale_left_pan_rect()`、`scale_right_pan_rect()`、`curio_pouch_rect()`、`coinbox_rect()`、`bell_hit_rect()`、`peek_rects()`、`osuzu_anchor_pos()`、`has_scrollbar()`、`can_execute_primary()`、`is_dragging()`、`primary_seal_button()`、`primary_seal_source_text()`、`note_reason_label()`、`offer_description_label()` | 统一几何与只读状态查询接口，测试与调用方严禁访问 `_` 私有字段。 |

---

## 七、验收清单

```sh
python3 tools/ui/generators/generate_item_and_shop_art.py
python3 tools/ui/generators/generate_shop_closeup_art.py
python3 tools/run_qa.py
Godot --path . --script tools/ui/previews/preview_bag_shop.gd -- --smoke-test
git diff --check
```

实机复核必查项（隔离存档，`1120 × 700`）：
1. 暖帘五字（`商 铺 每 日 惠`）字形与笔触完全统一，无字体回退错位；
2. 昼夜两态切换下，纯加法着色器通透无发灰，2×2 微尘与烛火自然克制；
3. 常备百货 14 品一屏完整呈现且零滚动条，未解锁火漆 `Lv N` 与在售小价牌清晰对齐；
4. 寄售空态、多页翻布、天平称重与冗余珍玩小钱袋位置均不裁切；
5. 拖拽购入、拖拽寄售、挂铃换货、边缘直切、售罄/缺金/满仓受阻反馈与「减少动态效果」全部正常。
