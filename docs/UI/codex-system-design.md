<!-- doc-meta: kind=spec status=active -->
# 图鉴设计、排版与接口规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [成员对接接口清单](../INTERFACES.md) · [字体规范](typography.md) · [动效规范](motion.md) · [文档首页](../README.md)

本规范是《远征旅团》**《图鉴》界面**的唯一现行权威正文，涵盖像素网格几何、材质色板与光影、排版红线、六卷对开版式、隐藏式拟物交互、书房音效、统一分卷接口契约与角色图录数据维护。

---

## 一、设计定位与克制边界

1. **纯粹博物收录，不设重复领奖**：所有收集赏金归口「功绩阁」（`scripts/models/achievements.gd`）；图鉴各卷、卡片及营地入口均不设红点、未读角标或里程碑领奖条。
2. **书斋器物化，主面留白、考据按需展开**：严格锁定 `1120 × 700` 无顶栏逻辑画布与零 `border_width > 0` 显性外描边；右页默认只呈现「全幅像素画窗 + 正名 + 手刻方印（`HankoSeal`）+ 单行像素图标摘要（`IconSummaryBar`）+ 留白手记」，详表（`CodexFactTable`）与出没/栖息名录收纳于右缘仅露 `20px` 折耳的半透宣纸夹签（`CodexMarginSlip`）。
3. **严格 MVC 与零原生 Tooltip**：视图只消费 `GameModel.snapshot()` 只读副本并发出意图信号，严禁修改共享 `SpriteFrames` 或自动开战；全子树禁止原生 `tooltip_text`，无字器物与印章统一以 `CodexInteractiveLayer.show_whisper()` 提供 1–4 字淡墨悬停低语。

---

## 二、画布几何、材质光影与排版底线

### 1. 书册物理几何（`scripts/views/codex/codex_page_specs.gd` / `codex_desk_art.gd`）

| 参数 | `1120 × 700` 逻辑坐标 | 说明 |
| --- | --- | --- |
| 书册外框 `_book_rect()` | `(56, 28, 970, 632)` | `560 × 350` 2× `NEAREST` 像素案台平铺烘焙（深胡桃木 `#3a261a` + 靛青硬壳书衣 `#2d3b49` + 暖米和纸 `#f6eedc`） |
| 书脊中缝 `_spine_x()` | `x ≈ 527.4`（`SPINE_RATIO = 0.486`） | 左页内框 `(78, 46, 425.4, 596)`；右页内框 `(551.4, 46, 452.6, 596)`，手记正文另留 `margin_right = 24px` 避让夹签折耳 |
| 右缘六枚织锦露耳书签 | `y = 56` 起每枚高 `66px`、间距 `7px` | `monsters / humans / neighbors / items / regions / almanac`（`Q / E` 循环切换，激活态伸出连体并落 `2.5px` 朱砂竖线） |
| 案头可交互器物热区 | 行灯 `(4,26,44,92)` · 放大镜 `(4,566,46,114)` · 印盒 `(1042,594,68,86)` · 四季小物 `(1042,514,66,62)` | 1:1 对齐 `CodexDeskArt` 烘焙器物；底角翻页热区 `44×44` 位于 `(56,616)` 与 `(982,616)` |
| 叠加层避让精算坐标 | 折返印 `(sx-11, b.y+12)` · 满卷「满」章 `(b.x+116, b.y+20)` · 「赏」印 `(b.end.x-50, b.end.y-74)` · 「博物」章 `(b.end.x-50, b.end.y-44)` | 保证零遮挡；行囊反向查图鉴图标走已登记的 `UIIcons.texture_at("book", 16, &"dark")` |

### 2. 双模式书斋光影与前景 2.5D 分离

- **案台着色器**（`assets/codex/shaders/codex_book.gdshader`）：所有光池与 8 枚 `1px` 像素暖尘量化至 `560×350` 网格，并直接读取全局 `ui_motion_enabled` 与 `ui_shader_time`。点击左上行灯在 **暖夜烛光**（`lantern_level = 0.72`）与 **窗边日光**（`0.00`）间 `0.28s` 平滑切换；拖拽底角实时驱动 `curl_drag` 折页阴影。
- **前景三层立体分离**（`codex_habitat.gd` + `assets/codex/shaders/codex_figure_depth.gdshader`）：① 中景空气透视退让与中央暖光地池；② 贴合真实足宽的双层接地影；③ 左上暖光肩线 + 右下冷调收边与 `1-texel` 浮雕影（未录石拓态强制 `strength = 0.0`）。

### 3. 双轨排版与文案红线

统一经 `Typography.apply(node, role)` 与 `UI.set_copy(node, text)` 写入，文案外置至 `data/copy/codex_ui.json`（岁时卷正文归 `data/copy/labels/almanac_ui.json`），并列字段禁用中点 `·` 一律用 `CopyFormat.meta()`：

- **右页正名**：`&"display"` `22px`；**左页卷题**：`&"heading"` `15–16px`；**卡片名 / 夹签抬头**：`&"section"` `12px`；
- **手记正文**：`&"body"` `13px`（行距 `7px`，`Facts.style_story()`，只放角色原话/传记/背景故事，无红竖线，技能说明已停用）；
- **中文可读性底线 `≥ 11px`**：`IconSummaryBar`、情谊/关卡珠轨、`CodexFactTable`（每行最多 5 项，展开夹签宽 `414px` 保证 5 字招式不折行）与淡墨低语均用 `&"caption"` `11px`；`8–10px` 仅限单字朱印（「今」「通」「主」）或纯数字角标。

---

## 三、全六卷对开版式与三阶纸本工艺

六卷同构采用「左目右鉴」对开骨架，全部 `2× / 3×` 整数 `TEXTURE_FILTER_NEAREST` 采样：

| 分卷 | 左页目录布局与筛选 | 右页主画窗与专属组件 | 三阶纸本工艺（无未读红点） |
| --- | --- | --- | --- |
| **魔物卷** | 3 列归一化标本墙 + 7 枚 `16×16` 系谱印章 + 三态快筛 | `224×108` 16-bit 像素栖境 + `2.0×` 真实体型精灵 + 弹道演武（全动作锁缩放不抖动） + `12×12` 无字招式墨点 | `unseen` 石拓汉字版号 / `seen` 素宣淡彩 / `defeated` 全彩裱角（首领加泥金霞纹与「主」印） |
| **人物卷** | 3 列标本墙 + 7 枚 `16×16` 职业印章 + 三态快筛 | 同 `2.0×` 真实身高标尺与演武；夹签承载招式名与参考属性 | `locked` 石拓 / `unrecruited` 淡彩「可募」 / `recruited` 全彩「麾下」 |
| **邻里卷** | 3 列标本墙 + 町家设施像素印章 + 三态快筛 | 四类町家场景 + `camp_npc_sprites.gd` `28×36` 高精精灵 + 五阶朱丝情谊珠轨 + 伴侣「伴侣」朱金印（严守情谊数值保密） | `locked` 未至 / `unrecruited` 待结识 / `recruited` 已相识 |
| **器物卷** | 4 列贴画墙 + 7 枚品类印章 + 三态拥有印章（实时由 `bag`/`forge`/资材推导，零存档改动） | `224×98` 床之间漆木花台 + `96×96` 主图 + 夹签内「铃子点评」与邻里/节庆跨卷直跳芯片 | `unowned` 盲压墨拓 / `discovered` 淡彩「曾」印 / `owned` 全彩矿彩点 + `×N` |
| **地志卷** | 2×5 横幅名所贴画（一屏零滚动，实时由 `cleared_stages` 推导） | `224×112` 一域一景浮世绘像素风景 + 五关踏破珠轨 + 栖息魔物直跳 | `unvisited` 水墨舆图拓影（严守剧透克制） / `visited` 初稿 `X/5` / `cleared` 全彩泥金「通」印 |
| **岁时卷** | 4 枚像素印章切换四目（天象 / 季候天气 / 24 节气 4×6 圆形章 / 节庆与事件，全目零滚动） | `224×98` 时令景窗 + `72×72` 圆形朱印特写（共用 [24×24 岁时印章图集](../../assets/icons/almanac/README.md)）+ 节庆限定小物直跳 | 未遇盲压灰印（明示出现条件） / 已录朱彩 / 当令加「今」标与鎏金方印 |

> **角色图录数据与独立画廊维护**：人物与魔物正式名、归属、`profile.skill_name`、`profile.story`、`profile.reference_class` 统一维护于 `data/characters.json`；完整动画目录运行时读取 `assets/characters/gallery_catalog.json`（按 `pixel_density` 保持体型比例）。独立预览场景 `scenes/ui/components/enemy_gallery.tscn` 仍供美术动作核对使用；新增角色素材流程见 [素材整理规范](../ASSET_ORGANIZATION.md)。

---

## 四、隐式拟物交互、书房音效与动效纪律

### 1. 六大隐式交互与键鼠路由

- **画窗交互**：左键试招 / 邻里互动 / 器物折光 / 地志清风 / 岁时印章脉冲；右键水平翻转朝向（后台资源 Tick 刷新时静默保留朝向、演武与滚动位）；`Space` 暂停/恢复演示或触发脉冲。
- **案头器物**：左上行灯切烛光/日光；左下拾起 `104px` `4× NEAREST` 黄铜放大镜（扫未录拓片浮现金墨线索）；右下印盒蘸朱泥驱动方印微弹；底角拖拽 ≥ `34%` 翻页；下垂朱丝书签带轻拉直达藏书「赏」印或精选条目；按住未录拓片轻拭浮尘（`CodexRubbingOverlay`）；右缘拉出 `414px` 宣纸考据夹签。
- **快捷键与 `Esc` 三层栈**：`8` 打开图鉴、`Q / E` 切卷、`← / →` / `A / D` / 右页防抖滚轮（`220ms`）翻页；`Esc` 严格按 **放回放大镜 → 合上考据夹签 → 关闭图鉴** 顺序消费。

### 2. 书房微物理与程序化拟音

- 所有过渡控制在 `0.14s–0.24s`；朱丝书签带以阻尼弹簧在 `±3.5°` 内微摆并静止自动 `set_process(false)`；开启「减少动态效果」时立即停掉所有 Tween、`_process()` 轮询与着色器摇曳。
- 书斋音效当前由 `scripts/views/shared/audio/ui_audio.gd` 以 `22.05kHz` PCM 程序化合成并经 `CodexPage.sound_requested` → `UiAudio.play_codex(kind)` 送入 `UI` 总线（**鼠标悬停全程静音**）：覆盖 `book_open`、`volume_turn`、`page_flip`、`page_drag`、`ink_brush`、`seal`、`seal_dip`、`ema_blind_tap`、`chime`、`lantern_flick`、`loupe_pick` / `loupe_put`、`ribbon_pull`、`rubbing_dust`、`slip_slide`、`unit_down` 及复用战场的 `actor:<visual_id>:<action>`（接入详见 [游戏音频](../development/audio.md)）。

---

## 五、模块架构与统一接口契约

| 层级 | 核心脚本 | 职责与契约 |
| --- | --- | --- |
| 跨层契约 | `scripts/contracts/codex_contract.gd` | 锁定 `VALID_VOLUMES`、`VALID_STATES`、`VALID_SOUNDS`、`COLLECTION_FILTERS`、`VALID_JUMPS`、`validate_snapshot()` 与 **13 项专属分卷统一方法契约** `SPREAD_METHODS`（`validate_spread_interface()` 强检） |
| 数据与存档 | `scripts/models/codex/codex.gd`、`codex_item_catalog.gd`、`codex_almanac_catalog.gd`、`scripts/services/save_validation/codex.gd` | 三级解锁推导与只读快照；随 `SaveStore` 迁移自动回填，旧档未读标记加载时丢弃；岁时记录存于 `PreferencesStore`（`climate_chronicle`） |
| 主控与呈现 | `codex_page.gd`、`codex_volume_presenter.gd`、`codex_entry_presenter.gd`、`codex_page_canvas.gd`、`codex_page_specs.gd` | 六卷统一调度（`_active_spread()` / `_all_spreads()`，严禁逐卷 `if/elif`）、跨页直达（`open_codex_entry` / `open_codex_almanac`）与书册几何 |
| 专属分卷与共享组件 | `codex_items_spread.gd`、`codex_regions_spread.gd`、`codex_almanac_spread.gd`、`codex_card.gd`、`codex_habitat.gd`、`codex_desk_art.gd`、`codex_icons.gd`、`codex_fact_table.gd`、`codex_interactive_layer.gd`、`codex_margin_slip.gd` | 所有静态大纹理缓存均已接入 `CacheRegistry.register(clear_cache)`；自定义按钮统一使用 `UI.focus_ring()` 并标 `ui_custom_feedback` |

**13 项专属对开分卷统一方法（`CodexContract.SPREAD_METHODS`）**：`bind_whisper`、`layout_pages`、`set_daylight`、`set_motion_enabled`、`step_entry`、`pulse_active`、`focus_featured`、`tuck_margin_slip`、`play_hanko_stamp`、`loupe_inspect`、`get_right_page`、`current_entry_id`、`is_full_mastery`。

---

## 六、验收命令

```sh
# 1. 标准门禁（工程红线 / 术语 / 文档健康 / Tooltip / 素材布局）
python3 tools/run_qa.py

# 2. 全量无头回归与界面精细度（含 test_codex.gd 全部交互、统一接口、CacheRegistry 与零 Tooltip 断言）
python3 tools/run_qa.py --gate test_runner
Godot --headless --path . --script tests/ui/shared/test_ui_refinement.gd

# 3. 实机 Retina 2× 全卷截图目检（输出至 .local/artifacts/codex-preview/）
Godot --path . --script tools/ui/previews/preview_codex.gd
```
