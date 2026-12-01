<!-- doc-meta: kind=spec status=active -->
# 功绩阁界面与美术规范

[界面文档](README.md) · [成就玩法规则](../gameplay/ACHIEVEMENTS.md) · [接口契约](../INTERFACES.md#功绩阁与成就契约) · [设计理念与视觉规范](design-principles.md)

功绩阁是承载旅团 62 项成就（42 条公开成就 + 20 条隐藏秘闻）的独立管理页面，遵循无顶栏 `1120 × 700` 固定画布与“无显性外描边、材质光影立层”的整体视觉准则。

---

功绩阁的绘马、分类签和进度条不弹出悬停浮注。
场景中的邻里互动菜单沿用和纸浮签。悬停在行动上可查看说明、消耗和可获得的资材。

## 功绩命名

名称用单行 1～7 字。可用口语、反讽和网络用语，笑点应呼应实际达成条件。达成门槛由说明和进度表达。名称维护在 `data/game_balance.json` 的 `achievements[].name`，存档与徽章按 ID 关联。

## 入口与窗口定位

- **营地入口**：桌面营地条 `CampDock` 中的「功绩阁」建筑复用金阁与绘马架像素贴图；有待领取奖励时建筑下方牌匾右上角亮起黄点。
- **快捷操作**：全局数字快捷键 `6` 直达功绩阁，`Esc` 返回营地。
- **打开定位**：打开功绩阁时调用 `focus_default_card(true)`——若有待领奖励自动定位至首张待领绘马牌并平滑居中滚动与轻摆；若无待领则静默落焦首张可见绘马牌（未按键盘前不显焦点环），键盘与鼠标皆可直接上手。领完最后一项后营地黄点熄灭。
- **固定画布**：仅适配唯一标准逻辑画布 `1120 × 700`（小屏按比例整体缩放），不再新增 `760 × 300` 窄窗重排分支。

---

## 空间构图与暖杉木绘马挂架

页面由 `scripts/views/codex/achievement_page.gd` 构建，分为顶部信息条与下方滚动绘马架两层：

### 1. 顶部 `AchievementHeader`

- **左侧雕刻「功绩录」木牌（`PublicProgress`）**：
  - 暖檀木无描边圆角木牌（复用单一 `_tray_style`，有待领时悬停微亮抬升），左侧绘制像素级五边形迷你绘马纹章（有待领时微亮暖灯晕），中间为内凹木槽漆色总进度条（朱红 → 柿红 → 琥珀金渐变，附 5 等分刻度线），右侧展示已完成数／总数（公开成就与秘闻合计，含未领取奖励的条目）。
  - **全部达成**：进度槽转为通体鎏金，木牌右侧盖上朱泥金边「满」印章。
  - **一键定位待领**：存在任意待领奖励（含秘银已满的受阻条目）时木牌呈手型光标，重复点击按顺序在待领绘马牌间平滑居中循环跳转并唤醒轻摆；仅受阻条目待领时保持安静不闪烁，在对应绘马的领取按钮上标明「秘银已满」。
- **中部阶段副注（`StageCaption`）**：切换单阶段时轻淡入显示阶段名。「秘闻」分类的副注只显示「秘闻」。
- **右侧六枚木札分类签（`CategoryTabs`）**：
  - 6 枚 `40 × 40` 和风木札（内刻挂孔与轻木纹），按顺序对应 `全部`、`扎下营盘`、`磨砺自身`、`远行千里`、`岁时风物`、`秘闻`，图标采用 `26px` 近邻采样专属像素图。
  - 选中态为深朱漆木札（`#8d3626`）配底部厚木压影，未选中态为暖桧木（`#e5d8bc`）；未选中分类存在待领奖励时右上角点亮脉动红点。

### 2. 主体神社绘马挂架与檐廊地台（`RackStage` = `EmaRack` + `ShrineVerandaFloor`）

- **结构分层**：`AchievementPage` 仅包含 `AchievementHeader` 与 `RackStage` 两个纵向子节点；`RackStage` 内以 `RackColumn` 串联可滚动的 `EmaRack`（`ScrollContainer`）与底部独立 `88px` 杉木檐廊地台（`ShrineVerandaFloor`），`ClaimVfxOverlay` 与 `ShrineNeighbors` 以非布局叠加层挂载在 `RackStage` 内，互不抢占 `VBoxContainer` 行高。
- **建筑构造**：暖杉木竖拼背板、顶部笠木 + 贯木双层檐梁、左右立柱与底部下框，按卡片行坐标动态绘制每行圆木横挂木（空余底部至多保留 1 条半透明预留横木）与居中黄铜挂钉，使每张卡片的顶沿挂绳严丝合缝挂在横木挂钉上。下方 `ShrineVerandaFloor` 延续左右立柱并设横梁下槛与缘侧板间，来访营地邻里严格漫步于地台区域，绝不遮挡任何绘马牌或拦截 `领取` 按钮点击（极矮测试视口 `< 520px` 自动收起檐廊与邻里层）。
- **昼夜色温穿透**：`set_environment(daylight: Vector3)` 同步营地实时夜色与暮色至绘马架、檐廊地台与来访邻里，白昼呈通透暖杉木，黄昏转向柿红暮光，入夜沉入温润核桃木色并在上方柔和点亮双盏社殿暖灯晕。
- **等宽网格对称**：`GridContainer` 最多 5 列（`1120 × 700` 下稳态 4 列），行距 `16px`、列距 `10px`。当某阶段卡片少于当前列数时，末尾自动挂载不可见 `GridSpacer` 占位，确保所有分类下卡片宽度与列对齐完全一致。
- **滚动边缘暗角与领奖浮窗边界**：`ClaimVfxOverlay` 在可滚动上下边缘绘制动态柔杉木渐隐暗角（滚到顶/底端自动淡出）；仅对当前分类可见且位于滚动画布视口内的领奖卡片生成浮窗与粒子，并将奖励胶囊安全夹限在滚动区内、绝不越界裁切或落入檐廊。

---

## 五态桧木绘马牌（`AchievementCard`）

每张卡片由 `scripts/views/codex/achievement_card.gd` 绘制为无外描边的五边形屋顶桧木绘马牌（`EmaPlaqueStyleBox`，屋檐斜坡 `5.5px`，底部倒角 `2.5px`；复用单一 `_plaque_style` 避免每次渲染重复分配），搭配 `floating_card_stock.gdshader`（纸木纤维 + 指针方向光）与 `floating_card_shadow.gdshader`（暖核桃木柔和落地 AO 阴影）。

五种生命周期状态严格对应 `AchievementContract.PlaqueState`：

| 状态 | 桧木底色 | 挂绳 / 装饰 | 徽章与主体排版 | 交互行为 |
| --- | --- | --- | --- | --- |
| `IN_PROGRESS` | 自然桧木 `#efe5cf` | 浅茶挂绳 `#987a58` | 图标轻压暗 + 右下角锁标记；下方展示奖励、右对齐进度计数与 3px 细进度条 | 点击轻摆 + `ema_tap` |
| `PENDING` | 暖阳浅金 `#fcf3da`（秘闻 `#fdf0ce`） | 朱红挂绳（秘闻鎏金）+ 屋檐暖灯脉动光晕 | 图标全彩 + 雕刻圆木托盘；省略冗余满进度条，突出奖励与朱泥「领取」钮 | 整卡手型光标，点击或按 `Enter` 领奖 |
| `BLOCKED` | 沉静和纸 `#f4ead4`（秘闻 `#f6ebd0`） | 朱红/鎏金挂绳，无脉动光晕 | 按钮禁用（透传点击）并弱化奖励强调，悬浮说明显示阻断原因（如秘银已满） | 点击触发水平轻晃 + `locked_thud` |
| `CLAIMED` | 沉静桧木 `#f4ead4`（秘闻鎏金和纸 `#f6ebd0`） | 右上角朱泥方印「成」（秘闻为金边朱印「秘」） | 标题与说明垂直居中留白，进度与奖励收纳于悬浮说明；刚领取时静默悬浮提示 1.2s | 点击轻摆 + `ema_tap` |
| `MASKED` | 沉降暗杉 `#d8ccb4` | 灰褐挂绳 `#786955` + 居中两侧水平木雕凹槽 | 仅显示暗环宋体 `?` 盲印，隐藏标题、描述、奖励与图标图案 | 点击轻摆 + 空心暗木声 `ema_blind_tap` |

- **未领取绘马排版**：标题、条件说明、奖励与进度区按相等的段间距排列，整组在牌面内容区垂直居中。可领取与领取受阻时，领奖按钮与奖励同属底部信息区。
- **文字与像素保真**：悬停抬升（`-4px`）与指针轻摆仅对背板施加极微透视（≤0.5%），文字与 50px 像素徽章严禁缩放或模糊。
- **天然木板肌理**：每张桧木绘马牌按挂架槽位序号附带极细微的天然杉木色温偏差（±2%）与错落木纹线条（与秘闻身份完全无关，零剧透），使满墙盲牌呈现手工原木呼吸感而非机械复制。
- **双轨字体**：标题与方印使用 `section` 槽位（Crimson Pro / 方正FW筑紫A老明朝简D），条件说明与计数使用 `caption` 槽位（IBM Plex Sans / 霞鹜文楷），标题与条件按卡片宽度自动换行，牌面随内容增高，保留奖励与进度区。

---

## 徽章、微动效与程序化音频

### 徽章组件（`AchievementBadge`）

正式绘马牌使用离线编译的 50 像素稿，徽章组件另登记 64 像素稿，分类按钮使用 24 像素稿。领取动画由徽章抬升、光环和射线表达，徽章的绘制尺寸与纹理一致。

- 槽位尺寸 `50 × 50`，强制 `TEXTURE_FILTER_NEAREST` 近邻像素采样。
- 已解锁公开成就衬浅木雕刻浅碟托盘；已解锁秘闻衬暖金圆环托盘；未发现秘闻（`MASKED`）仅绘制双圈暗环与宋体 `?`。
- **静置零开销**：未悬停且无领取绽放时彻底关闭 `_process(false)`。

### 动效与节能纪律

- **悬停与按压**：指针进入时采用非对称紧致曲线（95ms `TRANS_EXPO` 快抬、130ms `TRANS_QUAD` 柔落），按进入侧施加轻柔挂绳摆动冲量，指针阻尼与徽章轻浮均按高响应速度贴合移动；鼠标按下（含直接按「领取」钮）或键盘 `Enter / Space` 均触发 42ms 干脆下沉（`2.2px`）与 `TRANS_BACK` 利落回弹，同时压缩背板投影强化触木实感。
- **领奖仪式**：领取瞬间并行播放右上角方印 160ms `TRANS_BACK` 落印 + 瞬间反作用压沉回弹 + 扩散光环、牌面暖光横扫、挂绳阻尼摆动、徽章 `celebrate()` 8 向金朱射线，以及 `ClaimVfxOverlay` 上快速弹出的带资源图标飘字胶囊与暖金/朱砂像素火星粒子；切换分类木札时自动清空在途飘字与粒子，避免跨分类错位残留。
- **减少动态与隐藏静默**：开启「减少动态效果」时立即清空活跃粒子/飘字、取消全部 Tween（含冲量、按压与滚动）并定格进度条、禁用指针倾斜与脉动，保留静态明暗对比；管理窗口隐藏或页面不可见时立即停止全部处理循环。

### 功绩阁程序化微音效（`scripts/views/shared/audio/ui_audio.gd`）

当前由 `UiAudio.play_achievement(kind)` 程序化合成并 经 `ACHIEVEMENT_VOLUME_DB` 集中定音（每声均合成短促 1.5–4ms 带通木击瞬态以保证干脆起音），并在无头模式下静默：

| 事件常量（`AchievementContract`） | 音效键 | 默认音量 | 触发时机 |
| --- | --- | --- | --- |
| `SOUND_HOVER` | `ema_hover` | `-22.5 dB` | 指针掠过绘马牌（24ms 轻拂，42ms 冷却，连续滑过 220ms 内走微幅音高阶梯 `HOVER_GLIDE_PITCHES`） |
| `SOUND_FOCUS` | `focus_tick` | `-20.5 dB` | 方向键在网格中移动焦点（22ms 脆木点，28ms 冷却，同走连续滑音阶梯） |
| `SOUND_BLIND_TAP` | `ema_blind_tap` | `-17.0 dB` | 点击未发现秘闻盲牌（40ms 空心暗木叩） |
| `SOUND_TAP` | `ema_tap` | `-16.0 dB` | 切换木札分类、点击常规已领/未解锁牌或定位待领（36ms 干脆桧木响） |
| `SOUND_BLOCKED` | `locked_thud` | `-16.0 dB` | 点击受阻待领牌（44ms 低沉阻滞叩，如秘银库存已满） |
| `SOUND_CLAIM` | `claim_celebrate` | `-12.5 dB` | 领取普通成就奖励（0ms 木印击发 + 10ms/56ms 双清铃；2.4s 内连领走五音阶递进 `CLAIM_PITCHES`） |
| `SOUND_CLAIM_SECRET` | `claim_secret` | `-12.5 dB` | 领取秘闻或含秘银奖励的成就（0ms 厚印 + 12ms/68ms 温润和声铃；同走连领音阶） |
| `SOUND_MILESTONE` | `milestone_chime` | `-12.5 dB` | 领完全公开成就最后一项待领时鸣响 |

---

## 键盘导航与无障碍焦点

- **2D 网格移动**：聚焦任意绘马牌后，支持 `↑ / ↓ / ← / →` 按列宽逐行/逐列导航，`Home / End` 直达首尾卡片，滚动条自动跟随。
- **操作与切页**：`Enter / Space` 触发当前聚焦牌点击或领奖；`Q / E`（或 `[ / ]`）循环切换 6 个分类木札并聚焦首卡；`Esc` 退回营地。
- **智能焦点环**：仅在键盘导航激活后绘制金褐五边形无障碍轮廓环（`#d49a48`），鼠标点击任意位置立即隐藏焦点环，避免残留鼠标点击框。
- **连领焦点续接**：领完一张待领牌后，若页面仍有其他待领牌，自动将焦点接力到下一张待领牌。

---

## 像素美术资产管线

### 1. 62 枚成就像素徽章

- **目录布局**（遵守 [素材整理规范](../ASSET_ORGANIZATION.md)）：
  - 原图：`assets/icons/achievements/originals/<id>.png`
  - 正式运行图：`assets/icons/achievements/<id>.png`（62 张，覆盖全部 42 公开 + 20 秘闻）
  - 清单与提示词：`manifest.json`、`prompts.json`、`README.md`
  - 历史归档：早期复杂勋章保存在 `archive/achievement_art/ornate/`
- **编译标准**：统一 `96 × 96` RGBA 画布，主体最长边归一化至 `80px`，光学居中留白 ≥ `8px`，共享 11 色矿彩像素色板与清晰二值透明边缘（零半透明脏边）。
- **重建与拼图预览**（不读写玩家存档）：

```sh
Godot --headless --path . --editor --import --quit
Godot --path . --script tools/icons/preview_achievement_icons.gd
```

拼图预览输出至 `.local/artifacts/achievement-icons-simple.png`。

### 2. 6 枚专属分类图标

- 原图：`assets/icons/achievements/categories/originals/achievement_{all,camp,training,journey,almanac,secret}.png`（附 `prompts.json`）
- 运行图：`assets/icons/achievements/categories/achievement_{all,camp,training,journey,almanac,secret}.png`（96×96 RGBA，按 48px 网格归一化，附 `manifest.json`）

```sh
uv run --with pillow python tools/icons/build_achievement_categories.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
```

---

## 预览与专项验证

所有预览与测试均使用隔离内存模型或临时存档，严禁触碰玩家真实存档：

```sh
# 1. 素材目录与 Godot 导入校验
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit

# 2. 原生实机页面预览（输出至 .local/artifacts/achievements-redesign/）
Godot --path . --script tools/ui/previews/preview_achievement_page.gd -- --smoke-test

# 3. 成就交互专项冒烟（输出至 .local/artifacts/ui-achievements.png 与 ui-achievement-unlock.png）
Godot --path . -- --smoke-test --keyboard-smoke --achievements-only
```

自动化测试覆盖位置：
- `tests/ui/shop_codex/test_achievement_art.gd`：全部 62 枚徽章画布、边距、居中、11 色色板、二值透明边与 `ARTWORK` 映射一致性。
- `tests/ui/shop_codex/test_achievement_layout.gd`：同屏列数与等宽对齐、岁时风物专类筛选、五态视觉与按钮透传、盲牌天然木纹差异与 StyleBox 复用、切分类清理飘字/粒子、静默落焦与居中滚动、秘闻零泄露、2D 键盘导航与 `Q/E` 切签、减少动态清场。
- `tests/test_runner.gd`（`_test_achievements`、`_test_economy_balance`）：契约快照全量校验（`AchievementContract.validate_snapshot()`）、全量解锁/防回退/秘银上限阻断、经济补贴护栏、`CampCalendarModel` 分层边界与天气计数确定性缓存。
