<!-- doc-meta: kind=spec status=active -->
# 远征整备与行军绘卷

[界面文档](README.md) · [远征与战斗界面规范](expedition-battle-ui.md) · [远征 50 关美术库](expedition-art-catalog.md) · [远征布局与美术手册](../battle/MAP_THEMES.md)

远征在 `1120 × 700` 无顶栏管理窗口中全幅展开：上方为可横向拖动的兵法沙盘行军绘卷，下方为单条关卡简报、活态角色编队与启程操作栏。

正式关卡、敌阵、波次和奖励来自 [campaign.json](../../data/expedition/campaign.json)，地形与关卡分配来自 [layouts.json](../../data/expedition/layouts.json)。编辑器美术预览和实验室可独立查看地图，正式推进使用这两份关卡配置。

两队共用关卡目录。首次读取路线时，目录为各关准备地标、地形、波次、魔物图鉴条目及两档奖励。选关只刷新本队的焦点与操作状态；队伍占用、区域进度或首通记录变化时，两队同步更新可进入的关卡和奖励。

## 当前呈现

- **10 区域 50 关连续路线**：每 5 关对应一组路线地貌（4 场常规战 + 1 场区域决斗），章节交界在两侧各 180 逻辑像素内平滑过渡天空、远景、岩土与物件调色。全部 50 枚地标现为浮世绘和风微缩像素建筑（`outpost / pass / supply / camp / duel` 五类独立剪影，192×192，脚底 `(96,176)`），10 组路线地貌为兵法沙盘等高像素画风；完整美术规格与重建见 [远征 50 关美术库](expedition-art-catalog.md)。
- **统一光照与悬浮文字**：地表逐列构建像素岩土网格并与地标脚底衔接；太阳方向 `(-.55,-.36,1)`、云影与最多 8 盏局部暖光（选中关卡与营火）由 `expedition_lighting.gdshaderinc` 共享计算。关卡编号「第一关」至「第五十关」共用 `Expedition.stage_name_at()`，文字直接悬浮于场景中，无实色底板或矩形焦点框。
- **区域解锁**：每区决斗胜利后沿用营地规则同步更新 `state.unlocked` 并开放下一区；营火等级上限随区域解锁最高达 37，成员等级上限为 40。「前三章全制霸」秘闻仍对应前三个区域的 15 关。各地域的搭配见[舆图地域与战场美术](../battle/MAP_THEMES.md#舆图地域与战场美术)，各关布局与美术方案见 [逐关配置](../../data/expedition/stages/)。
- **双队并行与关卡占用**：地图在作战地标上方显示对应队旗，甲队朱红、乙队靛蓝，关名使用同一旗色。队旗缓慢闪烁，开启「减少动态效果」后常亮。点选作战关卡，右下战令显示队旗与「正在作战」。当前队伍作战时，即使预览其他关卡，战令也显示该队正在作战。布阵和自动出发倒计时分别显示「正在布阵」和「等待出发」。底部队旗下使用共用队伍状态显示「闲置」「第 N 关」或「战败」。悬停、选中或点开预览的地标沿建筑剪影显示白边。底部队旗可进入已有战场；战场内可返回舆图。详见 [双队并行远征](../gameplay/parallel-teams.md)。
- **底部简报与活态编队**：左侧两行常驻关名、波次、地形、奖励与内联「出没」魔物缩略头像（未遭遇呈剪影问号，首领配金印；点击任意魔物直达 [图鉴](codex-system-design.md) 详情并支持一键返回远征；耗时与首通/再战说明收于提示）。右侧编队栏（`scripts/views/expedition/formation/expedition_formation.gd`）采用胡桃木纹纸卡承载活态 `PixelActor` 待机角色；点击「编队」横向展开已招募成员，支持拖放上阵、替换、交换顺位或先选后放，调整后仍需显式确认启程。开战后整备收起，战场占满视口。

## 交互与输入规则

- 地图标记与出发按钮重叠时，出发按钮优先接收点击。新生成和复用的标记都遵循此顺序。
- 战报从结算面板底部的「舆图」返回地图。双队并行时，左上队签可切换战场。
- **区域章签**：地图左上显示地域、章印与进度珠。点击整枚章签或按 `C` 打开十章舆图，悬停时整块材质提亮。
- **地图底栏**：甲队、乙队、编队与药油共用 56 × 46 px 的固定按钮、24 px 图标和 10 px 标签。队况随地域主题换色，标签内容变化时按钮保持原宽。队旗共用 `expedition/team_a`、`expedition/team_b` 两枚像素图标，旗面以高对比「甲」「乙」区分，队旗按组件选取 16、20、22、24、26、32 像素稿。已涂抹药油通过 `UIIcons.item()` 适配深色底。右侧战令按钮与左侧整块浮托同高，包含「未解锁」状态。
- **队伍行装**：持有功能物品或已有预备时，队伍工具条显示独立「行装」按钮。菜单可预备或撤下测风羽、救伤药包与节庆期间的花见食盒；已备测风羽追加只读波次、魔物数量和出生格。锁队、出征中或无有效关卡时不可操作。预备不扣物品，消耗点与存档字段见[功能物品规则](../gameplay/EXPEDITION_DROPS.md#8-三种功能物品现行规则)。
- **药油浮笺**：右上角「锻造坊」直达药油工位。入口默认只显示文字，悬停时显示浅米色圆角底。上行左侧为 12 px 宋体药名，右侧为同字号的黑体状态，显示绿色「余 N 场」或红色「替换」。下行左侧为增益，右侧为灰字「持 N」，两者同为 11 px。右侧状态与库存共用右边线。甲乙两队独立，每队同时只生效一种。
- **布阵备战席**：可上阵角色悬停时保留柔和背光，并沿角色剪影显示一圈白色像素描边。角色没有合法上阵位置时，立绘和姓名统一置灰，备战席操作不弹拦截提示。满员时仍可拖到符合费用与地形要求的队友位置换人。
- **布阵菜单**：顶部固定显示战斗共用的按钮行。「重置」恢复初始站位，倍速可提前选择，「暂停」置灰。「开战」占用战斗时的「撤退」位置，至少有一名成员上阵时才可点击。底部保留备战席和地形提示。
- **单位信息卡**：布阵与战斗都锚定右下角，与底部队伍命牌和备战席共用底边。卡片以像素图标和数值展示攻击、射程与攻击间隔。备战席较宽时为信息卡留位，超出宽度的成员可横向滚动查看。
- **战斗菜单配色**：布阵与战斗的共用顶部菜单读取关卡实际使用的战场美术方案与光照。每套美术使用自己的主色，光照微调颜色，月夜和洞窟使用深底及亮版图标。同一地域内切换不同战场方案时，和纸底、文字及按键悬停反馈随之切换。「当前」「开战」和「确认撤退」保留醒目的红色，禁用项使用低强调色。
- **营地远征入口**：作战时「远征」两字依次轻跳，开启「减少动态效果」后静止。有队伍因战败停下时，入口右上角显示红点。悬停复用金币、木材栏的第二行展开效果。队伍状态与资材读数共用 11 px 字号，右侧队伍的状态文字与入口文字右对齐。每队显示队旗和共用状态，关名右侧附当前关卡的模拟进度饼图。
- **战斗关卡框**：战斗中顶部和纸框固定尺寸。状态行依次显示当前队伍的旗帜、关名与「1/4 波」样式的进度，下方显示血量条。悬停时原位淡入操作按钮。下一波开始时，同一框内优先淡入「第 N 波」。提示结束时，鼠标仍在框内就恢复按钮，否则恢复关卡状态。波次提示采用 18 px 的 Heading 组合，汉字使用 Noto Serif SC，数字使用 Crimson Pro。波间休整时，进度位置随战斗快照实时显示「下波 0.8 秒」样式的倒计时。本波即将超时时，右侧显示朱红秒数。开启「减少动态效果」后直接切换内容。
- **未解锁关卡预览**：关札仅显示关名、波次、魔物和奖励。按 `Esc` 退出预览，也可直接选其他关卡。
- **编队面板**：队旗旁显示共用队伍状态的「第 N 关」或「战败」，闲置时只显示队旗。人数、费用与战力分组靠右，空备战席的「已全员编入」在内容区居中。点击面板外或按 `Esc` 收起。
- **编队换位**：拖动时整张成员卡抬起并跟随指针，松手后落到实际排定的席位。放置失败时卡片回到原位。开启「减少动态效果」后，卡片仍跟手，松手立即落位。
- **编队落区提示**：可加入的队区只用浅色底提示，备战席用浅色底和上沿提示。放置受限时显示原因。
- **稳定点击与拖动**：地图刷新按稳定关卡 ID 复用可见段及缓冲按钮（已验证至 5000 关控件数量仅取决于视口宽度）；透明边角不拦截相邻地标，背景与前景雾输入穿透。
- **手势与键盘**：左键（空白区或地标上）与中键横向位移超过 7 逻辑像素即判为拖动，小幅抖动仍算点击；支持横向触控板、Shift＋滚轮、`Home`/`End` 与方向键导航。
- **减少动态**：开启后地图时钟冻结在当前帧（云影、溪流、落叶、火光与悬浮文字全部静止），仍可正常拖动浏览与选关；离开或隐藏页面自动暂停时钟。

## 启程与异步资源准备

点击出征后，游戏沿用地图界面并屏蔽重复提交。已缓存的资源直接复用，缺少的场景图集和双方角色动画一次性提交给 `ResourceLoader` 在后台加载。资源就绪后立即发出一次 `start_requested` 进入布阵，由玩家确认后开战。

按 `Esc`、切换队伍或关卡、变更编队或离开页面都会取消待出发请求。远征角色造型按成员 `archetype` 绑定，确保准备栏与战场人物一致。

## 数据契约与脚本入口

`map_presentation().locations` 基础字段为 `id / label / available / cleared / reason`，可选扩展字段包括 `region_name / region_index / waves / description / terrain_name / reward / enemy_visuals`，长路线支持可选 `route_index`（排序）、`route_focus`（初始聚焦章节）与 `landmark_kind`（`outpost / pass / supply / camp / duel`）；无 `position` 时自动排布为可横移长路线，旧归一化坐标地图仍兼容。

| 模块 | 文件 |
| --- | --- |
| 整备场景与流程 | `scenes/ui/components/expedition_preparation.tscn`、`scripts/views/expedition/expedition_page.gd`、`expedition_team_tabs.gd`、`expedition_formation.gd` |
| 长路线与地标按钮 | `scripts/views/expedition/world/expedition_map.gd`、`expedition_route_marker.gd` |
| 分层世界与光照 | `scripts/views/expedition/world/expedition_world.gd`、`expedition_biomes.gd`、`expedition_terrain.gd`、`expedition_horizon.gd`、`expedition_light_rig.gd`、`expedition_ground_aprons.gd`、`expedition_leaves.gd`、`expedition_scenery.gd` |
| 绘卷 Shader | `assets/expedition/shaders/expedition_{landscape,mist,landmark,shadow,camp_ground,panorama}.gdshader`、`expedition_lighting.gdshaderinc` |
| 玩法与绑定 | `scripts/models/expedition/expedition_provider.gd`、`expedition.gd`、`game_model.gd`、`scripts/views/shared/shell/game_view.gd` |

## 素材重建与验证

```sh
# 按需重建将棋地标与沙盘像素地貌（依赖 Pillow）
uv run --with pillow python tools/icons/generate_shogi_landmarks.py
uv run --with pillow python tools/icons/build_expedition_landmarks.py
uv run --with pillow python tools/backgrounds/generate_pixel_expedition_biomes.py
uv run --with pillow python tools/backgrounds/build_expedition_biomes.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit

# 隔离内存回归与录制（不读写玩家存档，截图写入 .local/artifacts/）
Godot --headless --path . --script tests/ui/expedition/test_expedition_redesign.gd
Godot --headless --path . --script tests/ui/expedition/test_expedition_landmarks.gd
Godot --headless --path . --script tests/ui/expedition/test_expedition_scroll.gd
Godot --path . --script tools/ui/capture/capture_expedition_redesign.gd
```

历史 15 关光影与地标迭代前的源图归档保存在 `archive/ui/expedition_landmarks_*` 与 `archive/icons/expedition_landmarks_before_shogi_20261127/`（旧版暗岩地貌归档包已于 2026-11-28 随全分辨率 `768×384` 地貌精修清理）。
