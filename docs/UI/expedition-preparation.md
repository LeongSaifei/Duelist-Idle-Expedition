# 远征整备与行军绘卷

[界面文档](README.md) · [远征 50 关美术库](expedition-art-catalog.md) · [远征布局与美术手册](../battle/MAP_THEMES.md)

远征在 `1120 × 700` 无顶栏管理窗口中全幅展开：上方为可横向拖动的兵法沙盘行军绘卷，下方为单条关卡简报、活态角色编队与启程操作栏。

正式关卡、敌阵、波次和奖励来自 [campaign.json](../../data/expedition/campaign.json)，地形与关卡分配来自 [layouts.json](../../data/expedition/layouts.json)。编辑器美术预览和实验室可独立查看地图，正式推进使用这两份关卡配置。

## 当前呈现

- **10 区域 50 关连续路线**：每 5 关对应一组路线地貌（4 场常规战 + 1 场区域决斗），章节交界在两侧各 180 逻辑像素内平滑过渡天空、远景、岩土与物件调色。全部 50 枚地标现为浮世绘和风微缩像素建筑（`outpost / pass / supply / camp / duel` 五类独立剪影，192×192，脚底 `(96,176)`），10 组路线地貌为兵法沙盘等高像素画风；完整美术规格与重建见 [远征 50 关美术库](expedition-art-catalog.md)。
- **统一光照与悬浮文字**：地表逐列构建像素岩土网格并与地标脚底衔接；太阳方向 `(-.55,-.36,1)`、云影与最多 8 盏局部暖光（选中关卡与营火）由 `expedition_lighting.gdshaderinc` 共享计算。关卡编号「第一关」至「第五十关」共用 `Expedition.stage_name_at()`，文字直接悬浮于场景中，无实色底板或矩形焦点框。
- **区域解锁**：每区决斗胜利后沿用营地规则同步更新 `state.unlocked` 并开放下一区；营火等级上限随区域解锁最高达 37，成员等级上限为 40。「走遍三境」秘闻仍对应前三个区域的 15 关。各关布局与美术方案见 [正式关卡对照表](../battle/expedition_ids.xlsx)。
- **双队并行切签与互斥占用**：支持甲队与乙队在不同关卡并行挂机远征——顶部标签行（`scripts/views/expedition/expedition_team_tabs.gd`）常驻「地图」及各队实时状态切签，底部编队区提供选队器，被另一队占用的关卡在地标上灰标并注明占用队名；出征后自动切入该队战场视图且保留「地图」标签以便随时派遣另一队。完整规则见 [双队并行远征](../gameplay/parallel-teams.md)。
- **底部简报与活态编队**：左侧两行常驻关名、波次、地形、奖励与内联「出没」魔物缩略头像（未遭遇呈剪影问号，首领配金印；点击任意魔物直达 [图鉴](codex-system-design.md) 详情并支持一键返回远征；耗时与首通/再战说明收于提示）。右侧编队栏（`scripts/views/expedition/expedition_formation.gd`）采用胡桃木纹纸卡承载活态 `PixelActor` 待机角色；点击「编队」横向展开已招募成员，支持拖放上阵、替换、交换顺位或先选后放，调整后仍需显式确认启程。开战后整备收起，战场占满视口。

## 交互与输入规则

- 地图标记与出发按钮重叠时，出发按钮优先接收点击。新生成和复用的标记都遵循此顺序。
- **区域章签**：地图左上显示地域、章印与进度珠。点击章签或按 `C` 打开十章舆图，悬停无浮注。
- **地图底栏**：队旗纹样使用「甲」「乙」，右侧战令按钮与左侧整块浮托同高，包含「未解锁」状态。
- **未解锁关卡预览**：关札仅显示关名、波次、魔物和奖励。按 `Esc` 退出预览，也可直接选其他关卡。
- **编队换位**：拖动时整张成员卡抬起并跟随指针，松手后落到实际排定的席位。放置失败时卡片回到原位。开启「减少动态效果」后，卡片仍跟手，松手立即落位。
- **编队落区提示**：可加入的队区只用浅色底提示，备战席用浅色底和上沿提示。放置受限时显示原因。
- **稳定点击与拖动**：地图刷新按稳定关卡 ID 复用可见段及缓冲按钮（已验证至 5000 关控件数量仅取决于视口宽度）；透明边角不拦截相邻地标，背景与前景雾输入穿透。
- **手势与键盘**：左键（空白区或地标上）与中键横向位移超过 7 逻辑像素即判为拖动，小幅抖动仍算点击；支持横向触控板、Shift＋滚轮、`Home`/`End` 与方向键导航。
- **减少动态**：开启后地图时钟冻结在当前帧（云影、溪流、落叶、火光与悬浮文字全部静止），仍可正常拖动浏览与选关；离开或隐藏页面自动暂停时钟。

## 启程与异步资源准备

点击出征/再战后，界面屏蔽重复操作并通过 `ResourceLoader` 后台线程预加载本关场景图集、出战成员与敌人的 `SpriteFrames`（仅在 `THREAD_LOAD_LOADED` 时读取，不在主线程阻塞；缓存命中亦保留至少 200ms 受理反馈）。加载完成后仅发出一次 `start_requested`，由远征模块校验并开战。

中途点击「返回整备」、切换关卡、变更编队或离开页面都会令待出发请求失效，绝不意外开战、改档或发奖。远征角色造型按成员 `archetype` 绑定，确保准备栏与战场人物一致。

## 数据契约与脚本入口

`map_presentation().locations` 基础字段为 `id / label / available / cleared / reason`，可选扩展字段包括 `region_name / region_index / waves / description / terrain_name / reward / enemy_visuals`，长路线支持可选 `route_index`（排序）、`route_focus`（初始聚焦章节）与 `landmark_kind`（`outpost / pass / supply / camp / duel`）；无 `position` 时自动排布为可横移长路线，旧归一化坐标地图仍兼容。

| 模块 | 文件 |
| --- | --- |
| 整备场景与流程 | `scenes/ui/components/expedition_preparation.tscn`、`scripts/views/expedition/expedition_page.gd`、`expedition_team_tabs.gd`、`expedition_formation.gd` |
| 长路线与地标按钮 | `scripts/views/expedition/expedition_map.gd`、`expedition_route_marker.gd` |
| 分层世界与光照 | `scripts/views/expedition/expedition_world.gd`、`expedition_biomes.gd`、`expedition_terrain.gd`、`expedition_horizon.gd`、`expedition_light_rig.gd`、`expedition_ground_aprons.gd`、`expedition_leaves.gd`、`expedition_scenery.gd` |
| 绘卷 Shader | `assets/ui/shaders/expedition_{landscape,mist,landmark,shadow,camp_scenery,camp_ground,panorama,world_layer}.gdshader`、`expedition_lighting.gdshaderinc` |
| 玩法与绑定 | `scripts/models/expedition_provider.gd`、`expedition.gd`、`game_model.gd`、`scripts/views/shared/game_view.gd` |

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
Godot --headless --path . --script tests/ui/test_expedition_redesign.gd
Godot --headless --path . --script tests/ui/test_expedition_landmarks.gd
Godot --headless --path . --script tests/ui/test_expedition_scroll.gd
Godot --path . --script tools/ui/capture_expedition_redesign.gd
```

历史 15 关光影与地标迭代前的源图归档保存在 `archive/ui/expedition_landmarks_*` 与 `archive/icons/expedition_landmarks_before_shogi_20261127/`（旧版暗岩地貌归档包已于 2026-11-28 随全分辨率 `768×384` 地貌精修清理）。
