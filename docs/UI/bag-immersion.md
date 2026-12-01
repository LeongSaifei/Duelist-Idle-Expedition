# 行囊界面排版与设计规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [行囊与商铺](bag-and-shop.md) · [工程性能规范](../development/engineering-standards.md)

本规范定义「行囊」（`scenes/ui/pages/bag_page.tscn`）在 `1120 × 700` 固定无顶栏画布上的空间隐喻、网格与排版预算、材质光影层级、文字与字号红线、物理交互双轨，以及统一组件接口契约。凡维护或扩展行囊视图、拟物器物、案头舞台与拟音者，须同时满足本规范与全局[设计理念与视觉规范](design-principles.md)。

---

## 一、设计哲学与空间隐喻

1. **俯视旅人案几，彻底去工具栏与去表单化**
   - 行囊不是库存后台表格，而是旅人归营后摊开在实木案几上的**敞开桐木百宝箱**与**案头鉴物台**。
   - 移除传统顶部灰条、页面大标题栏、整排机械文字按钮与多行键值表单卡片；所有功能附着在具体器物上（箱缘木签、黄铜旅灯、微缩壁龛、织锦角带、展开袱纱、黄铜锁扣、竹筹、镇纸折笺、寿山石印、红绳木札、拴绳钱囊、商铺铜铃）。
2. **场景优先与渐进披露**
   - 日常浏览只呈现器物本身与 **2~3 行**最核心信息（一句器物记述 + 一行实时动态状态），避免右侧塞满估价、来源、套装等长清单。
   - 来源、商铺估价、雅赏套组明细与典藏进度收进手抄和纸折笺背面，通过右下翘起折角（`详注 / 正面`）或 `Esc` 自由翻阅。
   - 批量竹筹（`×1 / ×5`）、黄铜锁扣、外域通行木札与拴绳钱囊均按当前器物属性**按需现身**，零无效占位按钮。
3. **无外描边层次与低视觉疲劳**
   - 严禁给箱体、多宝格、袱纱、折笺、木牌与按钮绘制外轮廓线框（`border_width = 0`），唯一例外是键盘导航时的无障碍焦点环（`UI.focus_ring()`，鼠标点击态自动隐藏）。
   - 层次一律由**落地投影、内凹暗影、材质肌理（胡桃木纹 / 和纸纤维 / 织锦暗纹）、1~2px 受光高光与暖灯晕**共同建立。

---

## 二、1120 × 700 网格与排版预算

行囊严格运行于唯一固定逻辑画布 `1120 × 700`，禁止新增窄屏重排分支或全局顶栏。

### 1. 宏观画布与双栏比例

| 区域 | 尺寸与边距 | 职责 |
| --- | --- | --- |
| 外框留白（`outer`） | 左 `20px` · 右 `20px` · 上 `14px` · 下 `16px` | 露出四周受窗光与油灯照亮的实木案面边缘 |
| 双栏间距（`desk_split`） | `20px` | 形成左侧桐木箱与右侧案头器物区的自然木面呼吸带 |
| 左栏：敞开桐木百宝箱 | 自适应扩展（约 `618 × 670 px`） | 上缘 `30px` 嵌入式 7 枚隔层木签 + `6` 列凹刻多宝格（`96 × 102 px` / 格，格距 `8px`），空余区域以 `6 × 5` 暗刻桐木格子承托，避免暗色空洞 |
| 右栏：案头实景与鉴物区 | 固定宽 `442px` × 高 `670px`（段距 `8px`） | 四段纵向节奏：案头实景舞台 + 展开鉴物袱纱 + 镇纸翻角折笺 + 案角器物列 |

### 2. 右栏四段垂直预算（总可用高 `670px`）

| 段落 | 高度规格 | 说明 |
| --- | --- | --- |
| ① 案头实景舞台 + 黄铜旅灯 | 珍玩/信物页 **`192px`**；其余分类 **`82px`** | 左侧自适应宽（`380px`）承载三大微缩实景舞台；右侧 `54 × 54 px` 独立静置可点击把玩的黄铜旅灯（间距 `8px`） |
| ② 展开织锦袱纱鉴物垫 | 固定 **`144px`** | 顶边 `22px` 承载器物正式名与分类副标；下方为削角微折绸布袱纱（`64 × 64 px` 近邻像素主角）、右上角黄铜锁扣（`38 × 36 px`）、右下按需竹筹（`×1 / ×5`） |
| ③ 黄铜镇纸翻角折笺 | 弹性填充（最小 **`128px`**，约 `198~308px`） | 顶部 `22px` 内边距留给拉丝黄铜镇纸，底部 `26px` 内边距留给暗朱藏印与右下翘角翻页热区（`74 × 32 px`，置顶于滚动容器之上） |
| ④ 案角操作器物列 | 固定 **`54px`** | 左起：寿山石朱砂主印（`96 × 46 px`）+ 按需穿红绳削角木札（`82 × 36 px`）；右起：拴绳钱囊（`126 × 52 px`）+ 商铺黄铜小铃（`54 × 52 px`） |

### 3. 像素图标采样与尺寸阶梯

- 全页所有物品、信物与资源图标一律强制 `TEXTURE_FILTER_NEAREST`（近邻采样），禁止与双线性过滤混用。
- 尺寸分工：
  - 鉴物袱纱主角：`UIIcons.texture_at(ItemIcons.id_for(icon_id), 68)`，绘制于 `64 × 64 px`；
  - 百宝箱多宝格与三大微缩舞台实物摆件：`UIIcons.texture_at(ItemIcons.id_for(id), 48)`，绘制于 `48 × 48 px`；
  - 拖拽浮影：`52 × 52 px` 微微抬升（`scale = 1.12`）；
  - 内嵌金币/资材图标：遵循 `UI.button_icon()` 与 `ResourceText` 偶数字号阶梯，深色木面统一走 `&"dark"` 适配。

---

## 三、材质、色板与动态光影规范

### 1. 核心色板与明度层级

| 材质 | 主色 / 暗部 | 高光 / 点缀 | 用途 |
| --- | --- | --- | --- |
| 案面胡桃木 | `#1e140d` ～ `#2a1d14` | `#9d774b`、`#d6b272` | 全幅案面、百宝箱壁、舞台底座 |
| 多宝格选中态 | `#402c1c` 暖琥珀木底 + 顶光晕 | `#ecc570` 顶眉 + `#f2cf7c` 金丝嵌角 | 禁止使用高反差惨白方块，保持与桐木箱体浑然一体 |
| 床之间土壁与障子 | 土壁 `#cfc1a4`（随昼夜向 `#5d6172` 过渡） | 障子纸 `#efe5cc`、床柱 `#5a3821` | 和室微缩壁龛背景、四季水墨挂轴与违棚式黑漆几座（`#23140d`） |
| 织锦角带与丝绦 | 角带靛蓝 `#1f2d42`、亚麻壁布 `#2e221a` | 黄铜带留 `#9e7434 / #f2d07e`、三色组纽 `#b83e30 / #c99c46 / #4a738d` | 信物实景佩带台与水引梅结流苏 |
| 展开鉴物袱纱 | 靛蓝织布 `#242b38` 混入稀有度袱纱色 | 金线手缝边 `#e6c278`、四角红绳流苏 `#b84434` | 承托当前端详器物与接触影 |
| 手抄和纸折笺 | 正面 `#f5ecd8` / 背面茶纸 `#ede2c8` | 拉丝黄铜镇纸 `#a98038 / #f2d282`、淡朱竖线与藏印 | 承接说明、目标木牌与背面详注 |
| 朱砂主印与钱囊 | 朱砂 `#942e22` / 鎏金 `#865d24` / 杉木 `#4f3623`；钱囊靛蓝 `#36465c`（确认态转赤 `#6e2b24`） | `#f0ba78`、`#fae098`、`#dfc38b` | 主操作落印与防误卖二段确认 |

### 2. 三层实时光影与省电红线

1. **底层 GPU 案面着色器**（[bag_desk.gdshader](../../assets/bag/shaders/bag_desk.gdshader)）：接收实时 `dusk_weight`、`night_weight`、`rain_weight`、`snow_weight`、`season_idx` 与 `lamp_power`，渲染斜窗格晨光、暮色琥珀、深夜靛青、雨雪窗影及旅灯暖池。
2. **中层实景舞台受光**：三大微缩舞台通过统一接口 `apply_desk_env(env)` 同步四季挂轴/折枝花、土壁色温与旅灯暖晕。
3. **顶层非阻断光影薄纱**（`DeskLightVeil`，`mouse_filter = IGNORE`）：由 `MotionGuard.RedrawClock` 限频至 **15 FPS** 重绘，将斜射障子光束、微尘、雨丝与旅灯暖光轻柔洒在箱缘与纸边。
4. **隐藏即停与减动效红线**：
   - 所有含 `_process` 的器物与舞台必须绑定 `MotionGuard.bind(self, _sync_playback)`，页面隐藏或窗口收折时立即停更；
   - 过渡型按钮（`BrassLockClasp`、`DrawstringPouchProp`、`ShopBellProp`）在插值收敛后主动 `set_process(false)`，零待机空转；
   - 开启「减少动态效果」后，挂轴静止、信物单摆角度归零、旅灯停止闪烁、折笺翻面与抽屉切层瞬时切换、粒子层立即清空；
   - 补间动画一律通过 `UIMotion.restart_tween()` / `UIMotion.kill_tween()` 管理，严禁裸调 `create_tween()`。

---

## 四、字体、字号下限与文案纪律

1. **双轨字体分工**：
   - 标题、器物名、木签选中态与主印使用 `Typography.HEADING`（Crimson Pro + 方正FW筑紫A老明朝简D）；
   - 正文说明使用 `Typography.BODY`（IBM Plex Sans + 霞鹜文楷，`12px`）；
   - 副注、木牌、几座/丝绦器物名与底部加成摘要使用 `Typography.CAPTION`。
2. **可读性硬底线**：
   - 所有可读中文副注、属性键名、状态标签、几座名、挂件名与折角字统一 **`>= 11px`**，长正文统一 **`>= 12px`**；
   - **`10px` 仅限极窄单字微章**（如床之间当令单字「令」印、多宝格单字「陈 / 佩」圆印），全页严禁出现 `< 10px` 字号；
   - 凡启用 `AUTOWRAP_WORD_SMART` 的多行中文 `Label`，均须显式设置 `line_spacing >= 4`（折笺正文 `desc_l` 为 `5`）；
   - 禁止中圆点 `·` 拼接并列字段，统一使用 `CopyFormat.meta()` / `CopyFormat.join_meta()`、具体等级统一 `CopyFormat.level()`（`Lv N`），所有可见显示文本走 `UI.set_copy()` 并维护于 [shop_bag_ui.json](../../data/copy/shop_bag_ui.json)。
3. **悬停提示与不可逆操作红线**：
   - 行囊不在[悬停提示白名单](design-principles.md#tooltip-悬停提示)内，**严禁给任何行囊控件设置 `tooltip_text` 或绘制通用悬停浮窗**；
   - 寄售属不可逆行为，点击或拖入拴绳钱囊均严格执行**二段确认**（首按抽绳泛赤显示 `确认寄售 ×N` 并启动 3.2 秒超时，再按或再落入才成交，按 `Esc` 立即取消）。

---

## 五、交互双轨与统一组件接口契约

### 1. 物理拖拽 + 单击 / 键盘无障碍双轨

| 交互场景 | 物理直觉轨道 | 单击 / 键盘无障碍轨道 |
| --- | --- | --- |
| 切换分类 | 点击箱缘 7 枚实木隔层签 | `Q / E` 切层，带阻尼滑轨动效 |
| 陈设珍玩 / 佩带信物 | 从多宝格直接拖起并落入**床之间壁龛**或**织锦角带丝绦** | 选中后点空座/空铜环、点鉴物袱纱本体或按主印 / `Enter` |
| 端详与取下已摆/已佩器物 | **首点**壁龛珍玩或丝绦信物聚焦到下方袱纱并微光/轻摆；**再点**或直接**从舞台拖离出框**（带随鼠浮影与原位淡化）即可取下/解扣 | 聚焦后点击下方「取下 / 卸下」主印或按 `Enter` |
| 使用补给 / 赠礼 / 涂油 / 刻铭 | 拖放至鉴物袱纱直接启封，或直落折笺内的邻里/成员/队伍木牌 | 选好目标后点击袱纱本体、点主印或按 `Enter` |
| 快捷寄售 | 拖入案角拴绳钱囊触发抽绳确认，再次确认成交 | 两次点击拴绳钱囊 |
| 翻阅背面详注与逐层返回 | 点击折笺右下翘起折角（`FlipCornerButton` 置顶无遮挡） | `Tab` 聚焦折角后 `Enter` 翻转；`Esc` 按优先级依次取消拖拽 → 取消寄售确认 → 折笺翻回正面 → 退出页面 |
| 氛围小彩蛋 | 点击黄铜旅灯切换三档灯芯亮度；轻敲空桐木箱底听闷响；拨动商铺铜铃入铺；拂过床之间珍玩泛微光 | 所有彩蛋按钮均支持键盘焦点环与 `Enter` 触发 |

### 2. 模块边界与统一接口协议

| 模块 | 职责与统一公开接口 |
| --- | --- |
| `BagPage`（[bag_page.gd](../../scripts/views/shop_bag/bag_page.gd)） | 实现完整 `PageContract`：`snapshot_domains()`、`present_snapshot(snapshot, context)`、`apply_environment_context(env)`、`set_motion_enabled(enabled)`、`reset_session()`、`finish_session_reset(snapshot)`、`handle_shortcut(event, viewport)`、`handle_escape()`、`select_item_by_id(item_id, category)`。通过 `_desk_dioramas()` 与 `_motion_nodes()` 单点广播环境与动效状态，背景产出刷新时自动保持拖拽中的 `is_lifted` 与落点高亮。 |
| `BagSceneDioramas`（[bag_scene_dioramas.gd](../../scripts/views/shop_bag/bag_scene_dioramas.gd)） | 三大微缩舞台以组合方式统一实现同一协议：`apply_desk_env(env: Dictionary)`、`set_drop_highlight(active: bool)`、`set_lifted_id(item_id: String)` 与 `motion_enabled`（避免同文件嵌套类继承引发 Godot 4 退出期脚本循环引用）。`TokonomaAlcoveStage` / `KeepsakeObiStage` 额外提供 `slot_global_center(idx)`、两步把玩信号及 `*_drag_out_started` 拖离信号；`DeskStillLifeStage` 提供 `set_status_copy(text)`（内嵌省略截断 `Label` 防溢出）。 |
| `BagDeskChrome`（[bag_desk_chrome.gd](../../scripts/views/shop_bag/bag_desk_chrome.gd)） | 统一按钮无框焦点入口 `style_transparent_button(btn)` / `style_parchment_pass(btn)`（保留 `UI.focus_ring()`）；统一落点高亮协议 `set_drop_highlight(active)`（`AppraisalMatProp`、`DrawstringPouchProp`）；统一材质音效映射 `material_sound_for(slot)`。 |
| `UiAudio`（[ui_audio.gd](../../scripts/views/shared/ui_audio.gd)） | 6 项 22.05kHz 分材质程序化拟音：`porcelain_tap`（珍玩瓷玉）、`silk_rustle`（信物与礼盒锦缎）、`sand_pour`（沙漏与省料砂）、`incense_ignite`（祈材线香）、`pouch_cinch`（钱囊抽绳）、`lamp_wick`（挑灯拨芯），叠加既有 `wood / ingot_clink / blade_ring / oil_brew / brass_latch / coin_spill / drawer_open / page_flip / lucky_bell`，统一走 `AudioService` 的 `UI` 总线。 |

---

## 六、同屏验收矩阵与门禁

每次调整行囊布局、器物绘制或交互后，须用隔离存档完成以下验收：

1. **自动化门禁**：
   - `python3 tools/run_qa.py`（18/18 全过，重点关注 `glossary`、`tooltip_policy`、`engineering_standards`、`asset_layout`、`mixed_copy_layout`）；
   - 行囊玩法与 UI 回归（`tests/gameplay/test_bag_shop.gd` + `tests/ui/test_bag_shop_ui.gd` 0 失败、0 脚本/着色器报错）；
   - `git diff --check` 无空白或格式问题。
2. **实机 `1120 × 700` 六景视觉复核**：
   - **晨光补给**：障子斜光束、6×5 暗刻桐木空位、案头静物小景（温茶碗 / 折枝花 / 微缩符令）、展开流苏袱纱、竹筹、黄铜镇纸折笺；
   - **夜灯珍玩床之间**：挑亮黄铜旅灯暖晕、完整无遮挡四季挂轴、三座高低漆座与空中金韵丝弧、削角木札令牌；
   - **折笺翻背详注**：茶色和纸背面来源/估价/套组排版与 `Esc` 翻回；
   - **细雨黄昏信物角带**：织锦角带、黄铜带留、三股组纽水引梅结、物理微摆信物与黄铜空环、纸面拜访邻里小笺；
   - **拖拽双呼应**：多宝格淡化留空、浮影带落差影微倾、床之间空座织锦托垫与拴绳钱囊同步泛暖光；
   - **礼盒与钱囊二段确认**：邻里木牌直接承载点击/拖放赠礼，拴绳钱囊收口泛赤确认寄售。
