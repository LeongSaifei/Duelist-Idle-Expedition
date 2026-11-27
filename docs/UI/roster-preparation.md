# 居所（Residence）设计规范、架构文档与接口说明

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [接口清单](../INTERFACES.md) · [角色图鉴](character-codex.md) · [异闻图鉴](codex-system-design.md)

居所承载旅团成员的**多楼层活态町家大厅浏览、等级修习、天赋查阅、兵装淬炼与图鉴传记跳转**，严格运行于 `1120 × 700` 无顶栏固定画布（管理窗口 `unresizable = true`，小屏按比例整体缩放而非重排）。旧版居所内「人物 / 怪物」切签、顶部检索栏及出征编队槽已退场：魔物与人物传记归口 [异闻图鉴](codex-system-design.md)，出征编队归口 [远征整备](expedition-preparation.md)。

角色正式名与类别唯一真相源为 `docs/animation/sprite/sprite_list.xlsx`，经 `scripts/models/character_names.gd` 与图鉴、玩法模板共享；修改名称表后运行 `python3 tools/sprite_cleanup/sync_character_names.py`。

---

## 1. 视觉与排版设计规范

居所遵循 [界面设计理念与视觉规范](design-principles.md) 的**零外描边、材质层次、克制减负**原则：

### 1.1 画布与壳层（「去套娃」原则）
- **全景默认态**：进入居所时右侧抽屉默认闭合，全幅 `1120 × 700` 呈现多楼层和风町家室内大厅，不出现顶部搜索条、筛选条、楼层浮窗或全局吐司横幅。
- **单层胡桃木抽屉（`396px` 宽）**：选中角色后从右侧平滑滑出，仅保留**两层物理材质**：
  1. 外壳：单层深胡桃木裱板（`wood_drawer`），页眉（角色身份、`LV` 印牌、书卷印章、`×`）与底栏（费用、封顶引流条、朱漆操作印）直接落木面（`StyleBoxEmpty`），**禁止**再套内嵌深木盒子。
  2. 卷面：单张暖米和纸内嵌页（`washi_inlay`），随内容自适应收紧高度，不留底部空洞。

### 1.2 字体与统一 `LV` 语言
| 场景 | 字体资源 | 规范 |
| --- | --- | --- |
| 横梁楼层木匾（`壹楼·大堂` 等）与晋升/淬炼浮字 | `assets/fonts/profiles/plaque.tres`（马善政毛笔楷书 SIL OFL，回退 `noto_serif_sc.res`） | 仅用于场景实体木匾与瞬间书法浮字（木匾 `21px`，晋升/淬炼 `22px`），带 `1px` 阴刻投影与 `spacing_glyph = 2`，不介入六大 UI 正文 profile |
| 角色名、属性数值、等级数字 | `SectionLabel` / `HeadingLabel`（Crimson Pro 580 + Noto Serif SC 550，`lnum=1`、`tnum=1`） | 数值严格等宽防抖动 |
| 标签、天赋、技能说明、费用、按钮 | `CaptionLabel` / `BodyLabel` / `Action`（IBM Plex Sans 480 + Noto Sans SC 450，`tnum=1`） | 清晰低疲劳 |

- **全居所统一大写无点 `LV` 规范**：
  - 抽屉页眉：**`LV 4/6`**（收拢于一枚凹刻深木小印牌 `LevelPill`，古铜金 `10px` `LV` + 暖金 `15px` Crimson Pro 当前级 + 浅灰褐 `/上限`，触达上限时数字转温润琥珀金；禁止使用刺眼红块与底栏朱漆主印抢焦点）。
  - 大堂脚下木札：**`重卫  LV 4`**（高对比实底深胡桃木 `22px` 高、94% 不透明压住榻榻米底纹，`12px` 亮暖白名 + `7px` 留白区隔 + `10px` 暖金 `LV` + `13px` 亮金 Crimson Pro 数字，无竖线、无中圆点、无角钉）。
  - 本阵封顶条：**`本阵 LV 1 上限`**（左）+ **`前往扩建 →`**（右）。
  - 中文动宾操作与庆祝浮字维持自然汉语：`升至 5 级`、`晋升 · 6 级`、`强化至 +3`、`淬炼 · +3`。

### 1.3 右侧卷宗组件细节规范
- **页眉操作区**：右侧依次排列 `[ LV X/Y ]` 凹木印牌、`26 × 26` 雕木书卷印章钮（`OpenHumanCodex`，无文字纯像素书图标，依据 `codex_page.volume_order["humans"]` 判定可见性，点击直达异闻图鉴人物卷）与 `26 × 26` 雕木关闭钮 `×`。
- **「档案 / 兵装」和风折耳木札卷签（`wood_tab`）**：
  - 45° 折角木牌造型，配 `14 × 14` 近邻像素图标（`档案` 配 `member`，`兵装` 配 `forge`）。
  - 选中态为暖和纸面无缝衔接下方 `LedgerSheet`（`_draw_ledger_tab_bridge`），顶部镶 `3px` 朱漆眉线与细金线；未选态沉入木纹折缝并带顶部居中黄铜穿孔钉。
- **2×2 轻底属性格与悬停预视**：
  - 无描边、无厚重阴影的柔和米纸浅底（`#ece2cd`，`3px` 圆角），属性同行右侧直接展示下一级/下一阶增量（`+31`、`+1`、`快0.03`）。
  - 悬停或聚焦可用的底栏主印时，**仅**对本次将变动的属性格施加柔和暖色高亮（档案 `#fff3d4` / 兵装 `#eef7df`）；切页签、收抽屉或连升至不可用时立即归位 `Color.WHITE`。
- **天赋「三连印刻资质条」**：
  - 单行三列等宽横排（`体质` / `力量` / `敏捷`），标签与数值紧凑居中配对，不拉伸留空洞；隐藏重复的 `"固定"` 文字而保留完整 Tooltip。
  - 每列下方绘制 `2.5px` 细墨刻度平衡条（居中零点刻度：卓越金 / 偏强绿向右伸展、偏弱赭红向左伸展、标准居中石点），零增视觉负担即可一眼辨识资质。
- **战技合行**：区块标题与技名合并为 `战技 · 盾击`，下方直接展示精炼战技说明（保留完整换行高度，无内层滚动条）。
- **兵装展台（`WeaponForgeArt`）**：展示 8 职业 × 4 档（素锻 / 精钢 / 秘淬 / 名匠）2× 近邻像素兵装图集与 10 枚锻铜进度铆钉；隐藏冗余 `"消耗铁锭 · 绑定成员"` 文本（保留完整 Tooltip）；缺料时显示 `查看XX产出 →` 直达本阵库房。
- **底栏朱漆主印与营火封顶引流**：
  - `升至 N 级` / `强化至 +N` 采用纯居中朱漆木印（`wood_seal_ledge`，无左置孤悬图标），已招募角色的升级与强化按钮启用 **`ACTION_MODE_BUTTON_PRESS` 按下即落印**（零松手延迟）+ **长按加速连发**（首延 `0.30s`，渐速 `0.15s → 0.085s`，松手即停绝不多扣 1 次，按住时底沿显示暖金蓄力光带）；未招募角色的 `招募` 按钮保留松手确认模式（`ACTION_MODE_BUTTON_RELEASE`）防误触。
  - 点击或按 `Space`/`Enter` 触发禁用态按钮（金币/材料不足或营火封顶）时，触发柔和闷木叩 `locked_thud` 并轻闪费用/说明提示。
  - 触达本阵等级上限且本阵未满级时，保持主印安全禁用（`需扩建本阵`），在其上方以单行左右对齐呈现 `本阵 LV N 上限` 与 `前往扩建 →`（替代三行重复文案），一键直达本阵主殿扩建抽屉。
- **2F+ 未实装 / 未解锁来客预览态**：
  - 仅大堂站立角色施加 `LOCKED_TINT` 灰化，抽屉页眉保持正常暖白对比度不发灰；副标题为单行 `类别 · 外观预览`；隐藏与底栏禁用钮重复的 `未实装` / `未解锁` 页眉标与空白费用行；未拥有角色保留禁用态 `兵装` 折耳木签。

---

## 2. 多楼层町家舞台与性能静默规范

### 2.1 空间与分层规则
- **基础画布**：`560 × 350` 离线像素底图（`room_floor1/2/3.png` + `room_stair_up.png` / `room_top_right.png`）叠加程序化四季昼夜窗景与月相（`residence_interior_art.gd`），以 `2× TEXTURE_FILTER_NEAREST` 铺满 `1120 × 700`。
- **楼层编排与营火等级门控（`SLOTS_PER_FLOOR = 6`，预留 50 人 / 9 层接口）**：
  - **默认只展示已招募成员**（`show_unrecruited_guests = false`），未招募角色与全量角色图录归口「本阵 · 招贤茶亭」与 [异闻图鉴](codex-system-design.md)。
  - **楼层解锁受营火等级与招募名额驱动**：`Data.residence_unlocked_floors(camp) = max(1, ceil(roster_cap(camp) / 6))`，每层固定 **6 席（前排 4 席 + 后排左右素障子 2 席）**，正中庭院门洞、左侧刀架、右侧火钵与箱阶梯 100% 留白不遮挡。
    - 现行编制（`ROSTER_LIMIT = 12`，`roster_cap(camp) = min(12, 4 + floor(camp / 5))`，营火最高 Lv.37/38 最多可招 **11 人**、结构上限 **12 人**）：营火 **Lv.1–14** 仅开放 **1 楼**（右侧呈木柜实墙，不出现无效上楼阶梯）；营火 **Lv.15+**（名额跨过 6 人）解锁 **2 楼**（箱阶梯实景出现，最高解锁至 **2 层**，12 槽位恰好 2 层装满）。
    - **未来 50 人扩编预留**：随着后续版本将 `ROSTER_LIMIT` 与 `roster_cap(camp)` 扩至 50 人，居所自动按 6 人/层平滑解锁至 **9 层**（`壹楼·大堂` → `玖楼·别馆`），无需改动界面层逻辑。
  - **紧凑立体排阵与真实 2.5D 角色光影**：双排站位自动采用「矮前高后」合照排序（同层体型最高的 2 人排入后排错位空档，其余排入前排，排内保持原序），整体聚拢于榻榻米中前区（后排 `ny = 0.680` / 前排 `ny = 0.818`，单排 1–4 人居中 `0.775`），既紧凑有凝聚力、又将后排头顶完全落在素障子格、庭院门洞与 2F 富士圆窗/松屏之下，同时为底部木质回廊留足空间供一楼来访邻人（`ResidenceNeighbors`，`y = 0.980..0.985`，`x = 0.10..0.60`）巡游而绝不遮挡前排英雄铭牌或右侧展开抽屉；
    - **实时角色剪影投地影（`assets/ui/shaders/residence_actor_shadow.gdshader`）**：`_shadows_layer` 位于坐垫与角色之间，随角色每一帧待机/演武动画与跳跃同步绘制「外半影 + 内本影」双层实景剪影投影，沿门窗日光倾角向榻榻米右前方自然铺展并随昼夜切换暖褐/冷靛影色；
    - **角色 2.5D 室内受光着色器（`assets/ui/shaders/residence_actor_lit.gdshader`）**：逐角色提供受光面 1px 逆光轮廓高光（随 `camp_daylight` 切换暖阳/暮琥珀/银月色）、左上受光→右下背光的体积明暗过渡、脚底贴地 AO 与后排暖室内景深压暗（悬停或选中即时回亮），配合位于前后排角色之间的 `_back_plates_layer` 中层木札与 `0.88×` 后排透视坐垫，在保持纯正近邻像素质感下呈现清晰立体感。
  - 已招募成员踏丝锦坐垫（`zabuton_owned.png`），脚下常显高对比 `姓名  LV N` 木札；所有站立角色严格遵循 `PixelActor` 共用尺规（`preserve_relative_size = true`、`keep_idle_scale = true`、全员统一 `UNIFORM_HERO_ZOOM = 1.25`，前排恰好 `2.00×` 整数近邻倍率对齐 `2×` 室内场景像素），同排角色保持完全一致的归一化像素密度，**禁止**对较矮角色做逐人拉伸拉齐身高；若在测试或特殊视图中显式开启 `show_unrecruited_guests = true`，上层名录区仍兼容草编圆座（`zabuton_guest.png`）与静息藏牌。
- **昼夜光影着色器（`assets/ui/shaders/residence_interior.gdshader`）**：
  - 绑定全局 `camp_daylight`、`camp_precipitation`、`camp_celestial`、`camp_frost`；随太阳/月亮方位角实时偏转榻榻米光束与障子格影，联动灯笼暖晕、火钵余温（`hibachi_flare`）与选中柔光聚拢（`focus_uv`、`selection_strength`）。
- **静默节能与减少动态**：
  - `ResidenceHallStage._process()`（`_is_stage_active()`）与 `WeaponForgeArt._process()` 同时检查 `is_visible_in_tree()` 与 `get_window().visible`，切离居所或收起管理窗口到桌面营地条后 **0 帧重绘、0 着色器更新**；重新可见时在 `visibility_changed` 同步一次环境光并重绘首帧。
  - 切换楼层时同步清空上一层残留的庆祝粒子、火钵余温、刀光、灯笼摆动与 `_last_mouse_pos` 悬停态，避免跨层漏影。
  - 关闭动态效果（`set_motion_enabled(false)`）时停止 `_process`、跳过镜头/抽屉/切层补间并清空装饰粒子，所有数据与点击反馈保持即时准确。

### 2.2 场景交互、音效与快捷键契约

| 交互入口 | 触发方式 | 预期行为与音效（统一经 `UIAudio.play_residence()` 收口，严格服从静音与无头静默） |
| --- | --- | --- |
| 站立角色 / 脚下木札名牌 | 悬停 / 左键单击 | 悬停给 `-26dB` 桧木轻拂声 `hall_hover`（`75ms` 冷却 + 滑音阶）并驱动 `hover_spring_rate = 11.5/s` 柔光与坐垫金晕过渡；左键点身体或脚下木札均命中该角色，**轮换播放**非循环动作（`play_reaction`）并轻弹木札，以 `0.19s` 滑开右侧抽屉（开屉杉木障子轨滑声 `drawer_open` / 换人 `focus_tick` + 和纸 `0.12s` 微翻页）；**再次点击当前已选中角色**以 `0.15s` 收起抽屉（`drawer_close`） |
| 空白地面 / 非木匾右键 | 左键点空白 / 右键 | `0.15s` 收起右侧抽屉（`drawer_close`），不触发战斗、不改存档 |
| 顶部横梁木匾（`wall_plaque_rect`） | 悬停 / 左键 / 右键 | 静息态无多余控件；多楼层悬停浮现暖金檐光与底沿楼层点位（`hall_hover`）；**左键**顺切下一层（循环），**右键**退回上一层 |
| 箱阶梯 / 下楼门洞 | 悬停 / 左键 | 悬停亮起踏步金光与无铆钉方向木牌（`▲ 上N楼` / `▼ 下N楼`，`hall_hover`）；左键 `0.23s` 柔和淡滑切层并播两步空腔木阶脚步（上楼 `stair_up` / 下楼 `stair_down`），自动收起旧楼层抽屉 |
| 滚轮 / 触控板 | 上滚 / 下滚 | `185ms` 防抖（`_wheel_ready()`）逐层上下楼；顶/底层继续滚动给一次轻柔 `locked_thud` 边界提示 |
| 室内器物彩蛋 | 悬停 / 左键 | 1F 提灯轻摆（`lantern_sway`）、火钵三粒炭火噼啪与水壶蒸气（`hearth_crackle`）、刀架鞘拂寒光清鸣（`blade_ring`）；2F 香炉飘青烟并响起铜磬余韵（`incense_chime`）；每种器物单层贴合高光、零浮字 |
| 晋升 / 淬炼 / 招募 | 按下主印 / 长按 / `Space` | 严格由当前抽屉开启态单步模型快照确认成功后再发声（读档/跨档静默不误触）：升级播木印 + 三音五声神乐 `level_up`、淬炼播铁砧淬火油嗤 `forge_anvil`（连升/连锻 7 阶渐升音高）、招募播礼成三音 `recruit_seal`，全部按钮带 `ui_custom_audio = true` 杜绝双响 |
| 键盘导航 | `W/S` 或 `↑/↓` | 切换上/下楼层并自动收起旧楼层抽屉；顶/底层撞界播 `locked_thud` |
| 键盘选人 | `A/D` 或 `←/→` | 抽屉关闭时：`D/→` 打开本层首位（0 号位，不跳过），`A/←` 打开末位（`drawer_open`）；抽屉打开时：多人楼层循环切人（`focus_tick` + 演武动作），单人楼层保持开启并轻叩 `locked_thud`；空楼层轻叩 `locked_thud` |
| 键盘切页签 / 禁态点击 | `Q/E` 或 `Tab` / 点禁用兵装 | 在 `档案` ↔ `兵装` 间以 `0.13s` 淡入切换（`paper`，按钮持焦时 `Tab` 自动释焦）；未招募角色切/点禁用 `兵装` 给 `locked_thud` |
| 键盘执行 / 返回 | `Space` / `Enter` / `Esc` | `Space/Enter` 触发当前页签可用主操作并同步按钮光泽脉冲（禁用态给 `locked_thud` + 提示轻闪）；`Esc` 逐层先收起抽屉（`drawer_close`），再关闭管理窗口 |
| 桌面营地条「铁匠铺 / 兵装」直达 | 点击营地条兵装图标 | 自动校验当前选中是否为已招募成员（若上次停在 2F 未招募来客则切回首位已招募成员），先 `focus_visual` 对齐 1F 再展开抽屉并静默落至 `兵装` 页签 |

### 2.3 居所程序化微音效谱系（`UIAudio.play_residence` × `ResidenceContract.AUDIO_SPECS`）

所有居所音效均由 `scripts/views/ui_audio.gd` 在首次启动时以 22.05kHz 16-bit PCM 纯代码预合成（零外部音频文件），两端统一经 `_smooth_edges()` 做 `2ms` 去爆音斜坡，并严格遵守全局音效静音与 `--headless` 静默契约：

| Cue ID（`ResidenceContract.SOUND_*`） | 音量（dB） | 冷却（ms） | 音高策略 | 声学构成与触发场景 |
| --- | ---: | ---: | --- | --- |
| `hall_hover` | `-26.0` | `75` | `hover_glide`（5 阶微升） | 30ms 轻柔桧木泛音 + 极轻木纹擦声；悬停角色/楼梯/横梁木匾/器物（滑层中静默） |
| `focus_tick` | `-22.0` | `28` | `hover_glide` | 22ms 清脆桧木步进敲击；抽屉已开时切换角色 |
| `drawer_open` | `-16.5` | `80` | `subtle_jitter`（±3%） | 115ms 杉木障子轨道滑声 + 78ms 轻柔木栓落锁；展开右侧卷宗抽屉 |
| `drawer_close` | `-17.5` | `80` | `subtle_jitter` | 92ms 较低音调反向障子滑合 + 62ms 轻合；点击同人/空白/`×`/`Esc` 收起抽屉 |
| `paper` | `-17.5` | `32` | `subtle_jitter` | 68ms 手抄和纸轻翻；`档案` ↔ `兵装` 页签切换 |
| `wood` | `-16.5` | `24` | `subtle_jitter` | 48ms 温润空腔桧木轻叩；通用木构回退音 |
| `stair_up` / `stair_down` | `-16.0` | `90` | `fixed` | 148ms 两步空腔箱阶梯木踏声（含鞋底轻擦瞬态；上楼 `275→375Hz`，下楼 `365→250Hz`） |
| `level_up` | `-13.5` | `55` | `growth_climb`（7 阶递升） | 310ms 落印木击 + D5→A5→D6 三音五声神乐铃；确认升级成功 |
| `forge_anvil` | `-13.0` | `55` | `growth_climb`（7 阶递升） | 240ms 锻锤重击 + 三重钢砧共鸣 + 36–165ms 温热淬油嘶声；确认兵装淬炼成功 |
| `recruit_seal` | `-12.5` | `120` | `fixed` | 350ms 朱印落章 + E 大调五声三和弦神乐；新同伴入团礼成 |
| `locked_thud` | `-17.5` | `110` | `subtle_jitter` | 44ms 低沉木格闷叩；楼层撞界、空层选人、禁态按钮或未解锁页签 |
| `lantern_sway` | `-18.0` | `85` | `subtle_jitter` | 102ms 提灯木环轻碰双音；点击 1F/2F/3F 悬灯 |
| `hearth_crackle` | `-16.5` | `95` | `subtle_jitter` | 155ms 三粒炭火噼啪 + 铁壶蒸气微叹；点击 1F 火钵 |
| `blade_ring` | `-17.5` | `90` | `subtle_jitter` | 255ms 丝鞘轻拂 + 2180/3270/4360Hz 冷钢刀鸣；点击 1F 刀架 |
| `incense_chime` | `-19.0` | `100` | `fixed` | 260ms 轻烟拂气 + 784/1568Hz 远磬清韵；点击 2F 香炉 |

### 2.4 居所动画时序与降级规范（`ResidenceContract.MOTION`）

| 动效项 | 常量键与参数 | 曲线 / 物理模型 | 减少动态（`motion_enabled = false`）回退 |
| --- | --- | --- | --- |
| 右侧卷宗展开 / 收起 | `drawer_open_sec = 0.19` / `drawer_close_sec = 0.15` | `TRANS_QUINT`（开）/ `TRANS_QUART`（关）`EASE_OUT`，同步平移镜头与 `focus_uv` 聚光 | 瞬切目标宽度与不透明度，清空补间 |
| 跨楼层滑层过渡 | `floor_slide_sec = 0.23` | `TRANS_QUINT EASE_OUT` 垂直滑入 + 角色层 `0.58→1.0` / 阴影层 `0.35→1.0` 柔和淡入 | 瞬切至目标楼层并首帧落定坐标 |
| 角色镜头柔焦与坐垫脉冲 | `focus_pan_sec = 0.21` / `seal_pulse_sec = 0.24` | `TRANS_QUINT EASE_OUT` 柔焦坐标 + 朱红印条伸缩 | 立即对齐 `_focus_nx/_focus_ny` 与 `_seal_pulse = 1.0` |
| 悬停暖光与坐垫金晕弹簧 | `hover_spring_rate = 11.5 / s` | `_actor_hover_t[vid]` 线性趋近，同时驱动着色器 `hover_lift`、`depth_dim` 与坐垫角标渐显 | 立即跳变至 `1.0` 或 `0.0` |
| 晋升 / 淬炼弹性起跳与庆祝 | `celebration_sec = 1.05`，预备下蹲 `0.04s (+2px)` → 腾空 `0.36s (-16px)` → 缓冲落定 `0.46s (+1.5px)` | `_celebration_hop_y()` 三段正弦弧，实时联动投地影缩放与书法浮字/金箔粒子 | 原地零跳跃，仅保留静态书法提示 |
| 卷宗切人微翻页 / 切页签淡入 | `page_flip_sec = 0.12` / `tab_switch_sec = 0.13` | `TRANS_QUAD EASE_OUT` `0.86→1.0` / `0.78→1.0` 柔淡入；切人时立即终止旧 `feedback_tween` 防串色 | 不透明直切，无补间 |
| 兵装展台淬炼刀光与新铆钉闪耀 | `forge_flash_decay_rate = 1.75 / s` | 双层刀光斜扫 + 最新点亮锻铜铆钉暖金外晕；仅同角色单步 `+1` 淬炼触发，切人即清零 | 立即刷新档位外观与铜钉数量，零闪光 |
| 长按连发升级 / 淬炼 | 首次延迟 `0.30s`，连发间隔 `0.15s × 0.84^n`（下限 `0.085s`） | 按钮底沿进度金条；离屉、切人、禁用或隐藏管理窗立即中止 | 保持同节奏确认扣费，仅跳过按钮回弹动效 |
| 昼夜与天气原地活态作息 | `life_tick_min/max = 7.0–14.0s`、`life_max_emotes = 2`、`life_doze_speed_scale = 0.48`、`life_wake_bounce_px = 5.0` | 纯原地锚定坐垫（零位移、零自动音效）：白昼演武刃光（`spark`）、黄昏茶歇（`tea`）、深夜慢呼吸与青白眠云（`zzz`，点击轻拍唤醒 `0.28s` 微弹 + 星点）、雨雪望窗/火钵暖焰（`rain` / `snow` / `ember`）；展开抽屉时当前选中角色自动回正待命 | 立即清空全部悬浮像素意象并恢复 `1.0×` 待机与正立朝向，停止作息计时 |

---

## 3. 模块架构与对外接口清单

### 3.1 唯一契约真相源（`scripts/contracts/residence_contract.gd`）

居所的布局常量、16 项音效 Cue ID 与参数表、动画时序常量及纯函数校验器统一收口于 `ResidenceContract`（`scripts/contracts/residence_contract.gd`）：

| 符号 | 定义 / 签名 | 用途 |
| --- | --- | --- |
| 布局常量 | `SLOTS_PER_FLOOR := 6`、`UNIFORM_HERO_ZOOM := 1.25`、`DRAWER_WIDTH_PX := 396.0`、`BACK_ROW_NY`、`FRONT_ROW_NY`、`SINGLE_ROW_NY` | 舞台、抽屉与测试共享的布局与比例尺基准 |
| 音效常量 | `SOUND_*`（16 项）、`VALID_SOUNDS: Array[String]`、`AUDIO_SPECS: Dictionary` | 居所全部交互音效的规范名称、音量、冷却与音高策略 |
| 动效常量 | `MOTION: Dictionary` | 抽屉、滑层、柔焦、悬停弹簧、庆祝跳跃、翻页、兵装刀光、长按连发与活态作息节律时序 |
| 活态作息常量 | `LIFE_STATE_*`（`idle / drill / tea / doze / gaze`）、`EMOTE_*`（`spark / tea / zzz / ember / rain / snow`）、`VALID_LIFE_STATES`、`VALID_EMOTES` | 昼夜与天气原地活态状态与无框像素微意象枚举 |
| 辅助与校验 | `is_valid_sound(kind)`、`is_valid_life_state(state)`、`is_valid_emote(kind)`、`sound_volume_db(kind)`、`sound_cooldown_ms(kind)`、`make_hall_entry(...)`、`validate_hall_entry(entry)`、`validate_stage_state(state)` | 构造规范站位条目并供自动化回归校验舞台状态、音效与作息契约 |

### 3.2 MVC 职责与数据流

```mermaid
flowchart LR
    Model["GameModel\nsnapshot() / execute()"] -->|不可变快照副本| GV["GameView\n_refresh_roster / _refresh_details / _refresh_equipment"]
    GV -->|present_hall / set_environment| RP["ResidencePage\n(residence_page.gd)"]
    RP --> HS["ResidenceHallStage\n(residence_hall_stage.gd)"]
    HS --> IA["ResidenceInteriorArt\n(560x350 离线+窗景合成)"]
    HS --> RC["ResidenceContract\n(residence_contract.gd)"]
    GV -->|present_growth / set_drawer_open| RB["RosterPage\n(roster_page.gd)"]
    RB --> WF["WeaponForgeArt\n(8职业x4档兵装)"]
    RB --> LB["LevelBadge\n(LV 印牌)"]
    HS -->|character_clicked / floor_changed / prop_interacted| GV
    RB -->|camp_expand_requested / material_source_requested / drawer_closed| GV
    GV -->|play_residence| UA["UIAudio\n(22.05kHz PCM Foley)"]
    GV -->|action_requested: upgrade / forge / recruit| GC["GameController\nperform() + 写盘"]
    GC --> Model
```

- **视图只读边界**：`ResidencePage`、`ResidenceHallStage`、`RosterPage` 与 `WeaponForgeArt` 均不持有 `GameModel` 引用，不直接读写存档；所有养成操作由 `GameView` 发出 `action_requested`，经 `GameController.perform(action, id)` 重新校验并落盘后，通过新快照回刷。启动、读档、切页、切层与选人绝不自动触发战斗。

### 3.3 `ResidencePage`（`scripts/views/residence_page.gd`，挂载于 `pages.roster`）

| 类型 | 签名 | 说明 |
| --- | --- | --- |
| 节点属性 | `hall_stage: Control`、`roster: Control` | 室内舞台实例与右侧抽屉容器（`refs.roster_browser` 指向 `roster`） |
| 信号 | `floor_audio_requested(kind: String)` | 方向性木阶脚步（`"stair_up"` / `"stair_down"`）、悬停轻触（`"hall_hover"`）、边界闷叩（`"locked_thud"`）与器物交互（`"lantern_sway"` / `"hearth_crackle"` / `"blade_ring"` / `"incense_chime"`）微音效请求 |
| 方法 | `present_hall(library: RefCounted, owned_entries: Array, other_entries: Array = [], selected_id := "", unlocked_floor_count := -1, next_unlock_camp := -1) -> void` | 刷新营火门控的多楼层站位（默认仅展示已招募成员，按 `unlocked_floor_count` 开放楼层） |
| 方法 | `set_environment(daylight: Vector3, season := 0, camp_level := 1, moon_phase := -1.0, rain_rate := -1.0, snow_rate := -1.0, wind := 0.0) -> void` | 同步营地昼夜、季节、建筑档位（1–39 映射 0–4 档）、月相与窗外雨雪风势 |
| 方法 | `show_monsters(_enabled: bool, _focus_tab := false) -> void` | 兼容旧入口，固定保持大厅视图并隐藏已退场的旧怪物页签 |

### 3.4 `ResidenceHallStage`（`scripts/views/residence_hall_stage.gd`）

| 类型 | 签名 | 说明 |
| --- | --- | --- |
| 常量 | `Contract`、`PLAQUE_FONT: Font`、`SLOTS_PER_FLOOR := 6`、`UNIFORM_HERO_ZOOM := 1.25` | 契约引用、匾额/晋升书法字体（`res://assets/fonts/profiles/plaque.tres`）、单层 6 席上限与全员统一缩放尺规 |
| 信号 | `character_clicked(visual_id: String)` | 点击站立角色或脚下木札触发（点击前已自动播原地动作与轻弹） |
| 信号 | `empty_clicked` | 点击空白地面或非木匾区域右键触发 |
| 信号 | `floor_changed(floor_index: int, floor_count: int)` | 楼层切换或钳制完成后通知（仅手动切层时自动收起旧楼层抽屉） |
| 信号 | `prop_interacted(kind: String)` / `feedback_audio_requested(kind: String)` | 室内器物彩蛋音效（`"lantern_sway"/"hearth_crackle"/"blade_ring"/"incense_chime"`）与悬停/边界反馈音效（`"hall_hover"/"locked_thud"`） |
| 方法 | `present_roster(source_library: RefCounted, owned_entries: Array, other_entries: Array = [], selected_id := "", unlocked_floor_count := -1, next_unlock_camp := -1) -> void` | 默认仅展示已招募成员，并按 `unlocked_floor_count`（`Data.residence_unlocked_floors(camp)`）与每层 6 席构建已解锁楼层；楼层钳制时自动发 `floor_changed`；预留 `show_unrecruited_guests` 可选开关 |
| 方法 | `set_environment(new_daylight: Vector3, new_season := 0, level := 1, new_moon_phase := -1.0, new_rain := -1.0, new_snow := -1.0, new_wind := 0.0) -> void` | 更新昼夜、四季、档位、月相与雨雪风势，即时刷新室内纹理与角色 2.5D 光影并驱动昼夜天气作息（天亮自动唤醒微眠角色） |
| 方法 | `set_motion_enabled(enabled: bool) -> void` | 响应「减少动态效果」，切换 `_process`、弹簧瞬切、清零活态意象与静态层次 |
| 方法 | `begin_drawer_transition(is_open: bool, target_width: float)` / `set_drawer_transition(t: float, target_width: float, is_open: bool)` / `set_drawer_inset(is_open: bool, target_width: float, animate := true)` | 与右侧 `396px` 抽屉同步平移/聚光镜头、展开时唤醒当前选中角色回正待命、屏蔽抽屉背后命中区与重算楼梯热区 |
| 方法 | `go_to_floor(target_index: int, animate := true, user_initiated := true) -> void` | 切换楼层、记录方向（`last_floor_direction`）与是否手动切层（`last_floor_change_manual`）、清空旧层悬停/弹簧/粒子/活态意象与道具动效，并在带动画切层时立即同步 `_layout_floor_actors()` 消除 1 帧旧层残影后播放 `0.23s` 淡滑过渡 |
| 方法 | `focus_visual(visual_id: String, animate := true) -> void` | 自动以 `user_initiated = false` 切至目标角色所在楼层（保留右侧已展开抽屉）、唤醒回正并触发坐垫金圈脉冲、木札轻弹与 `0.21s` 镜头柔焦 |
| 方法 | `trigger_life_beat(target_vid := "") -> String` / `wake_visual(visual_id: String, playful := true) -> bool` | 驱动一次零音效的昼夜/天气原地作息微动（白昼演武/黄昏茶歇/深夜慢呼吸 `zzz`/雨雪望窗烤火）；点击或聚焦打盹角色时轻拍唤醒回正 |
| 方法 | `play_reaction(visual_id: String, cycle := true)` / `choose_reaction_actions(visual_id: String) -> Array[String]` / `choose_reaction_action(visual_id: String) -> String` | 为角色轮换挑选并播放非循环演武动作，立即同步受光 UV 与实时地影，播毕自动回待机 |
| 方法 | `play_level_up_effect(visual_id: String, new_level: int, stat_summary := "")` / `play_forge_effect(visual_id: String, new_gear: int, stat_summary := "")` / `play_recruit_effect(visual_id: String, hero_name := "")` | 原地播放三段弹性跳跃、光柱、金箔粒子与马善政书法浮字（自动横向防裁切与滞后帧强制落回） |
| 查询 | `get_stage_state() -> Dictionary`、`get_actor_life_state(visual_id: String) -> String`、`active_life_emote_count() -> int`、`floor_count() -> int`、`floor_info(index: int) -> Dictionary`、`floor_plaque_text(index := -1) -> String`、`floor_of_visual(visual_id: String) -> int`、`ordered_floor_visuals() -> Array[String]`、`wall_plaque_rect() -> Rect2`、`compute_nameplate_layouts() -> Array[Dictionary]`、`actor_nameplate_rects() -> Dictionary`、`has_active_celebration() -> bool` | 舞台状态快照（符合 `ResidenceContract.validate_stage_state()`）、角色作息态、楼层、匾额命中区、从左到右键盘顺序与木札布局查询 |

### 3.5 `RosterPage`（`scripts/views/roster_page.gd`，挂载于 `refs.roster_browser`）

| 类型 | 签名 | 说明 |
| --- | --- | --- |
| 信号 | `camp_expand_requested` | 点击本阵封顶单行条 `前往扩建 →` 发出，`GameView` 导航至 `camp` 并打开 `expansion` |
| 信号 | `material_source_requested` | 点击兵装缺料 `查看XX产出 →` 发出，`GameView` 导航至 `camp` 并打开 `store` |
| 信号 | `forge_workshop_requested(member_id: String)` / `forge_smelt_requested(mat_id: String)` | 点击兵装页签「锻坊铭刻 →」或「熔炉转料 →」发出，`GameView` 直达兵装锻坊对应工位并预选成员/目标料 |
| 信号 | `drawer_closed` / `drawer_toggled(open: bool)` / `drawer_progress_changed(avail_width: float)` | 抽屉开合状态与实时可用宽同步 |
| 信号 | `tab_audio_requested(kind: String)` | 卷宗交互与确认成长音效（`"paper"` / `"level_up"` / `"forge_anvil"` / `"recruit_seal"` / `"locked_thud"`），统一经 `UIAudio.play_residence()` 播报 |
| 方法 | `bind_hall_stage(stage_node: Control, top_bar_node: HBoxContainer) -> void` | 绑定室内舞台以驱动同步镜头过渡 |
| 方法 | `mount_header_lore_button(btn: Button) -> void` | 将 `GameView` 的 `OpenHumanCodex` 按钮以 `26 × 26` 雕木书卷印章样式挂载至页眉 `×` 左侧 |
| 方法 | `is_drawer_open() -> bool` / `set_drawer_open(open: bool, animate := true) -> void` / `set_growth_tab_silent(index: int) -> void` | 读写抽屉展开状态（关闭或隐藏窗时终止长按连发并清空悬停预视）及静默切页签 |
| 方法 | `pulse_action_button(tab_index: int) -> void` / `nudge_blocked_action(tab_index: int) -> void` | 键盘 `Space`/`Enter` 同步按钮光泽按压或禁用原因轻闪反馈 |
| 方法 | `present_growth(data: Dictionary, gold: int, camp_at_max := false) -> void` | 渲染等级上限 `LV X/Y`、2×2 行内属性增量、兵装展台、费用缺口、本阵封顶直达条与单步成长反馈（读档与满阶兵装严格防误触） |
| 方法 | `adapt_layout() -> void` / `set_has_results(value: bool)` / `set_motion_enabled(enabled: bool)` | 同步单层胡桃木壳、折耳木签边距、页眉状态标过滤与动态开关 |

### 3.6 `WeaponForgeArt`（`scripts/views/weapon_forge_art.gd`）与 `ResidenceInteriorArt`（`scripts/views/residence_interior_art.gd`）

| 模块 | 方法签名 | 说明 |
| --- | --- | --- |
| `WeaponForgeArt` | `present(visual_id: String, job_name: String, level: int, cap: int, mat_name: String) -> void` | 根据角色归类至 8 种职业原型（`bulwark / paladin / commander / archer / assassin / musketeer / sorcerer / samurai`），渲染 4 档外观、10 枚锻铜铆钉、双层淬炼刀光与新点亮铆钉暖晕（按 `visual_id` 精确防切人误闪） |
| `WeaponForgeArt` | `set_motion_enabled(enabled: bool) -> void` | 控制炉火脉冲与淬炼高光动效 |
| `ResidenceInteriorArt` | `static get_room_texture(floor_idx: int, tier: int, day_bucket: int, season: int, has_up_stairs: bool, moon_phase := 0.5) -> ImageTexture` | 按楼层（0–2）、档位（0–4）、昼夜（0–2）、四季（0–3）、是否有上楼阶梯与 16 阶月相缓存合成 `560 × 350` 纹理（LRU 上限 96 张） |

### 3.7 居所消费的快照与条目数据结构

1. **大厅站位条目 `hall_owned` / `hall_other`（`GameView._refresh_roster()` 组装）**：
   ```gdscript
   {
       "visual_id": String,   # 如 "Humans/Knight/Knight"
       "name": String,        # 正式显示名（取自 CharacterLibrary / hero.name）
       "owned": bool,         # true 排入下层丝锦坐垫，false 排入上层草编圆座
       "level": int,          # 已招募等级，未拥有为 1
       "state": String,       # "" 正常 | "locked" 职业未解锁 | "unimplemented" 仅外观预览
       "status": String,      # 卡片状态摘要
       "sort_rank": int,      # 0 已招募 < 1 可招募 < 2 未解锁 < 3 未实装
   }
   ```
2. **成长与兵装数据 `presentation.members[selected_hero]`（传递给 `present_growth(data, gold, camp_at_max)`）**：
   - `owned: bool`、`unlocked: bool`、`unlock_text: String`、`unlock_hint: String`
   - `hero: {id, name, job, role, skill, detail}`
   - `member: {id, level, gear}`、`display_member: {id, level, gear}`
   - `stats: {hp, atk, def, interval}`、`level_growth`、`gear_growth`
   - `talent: {hp, atk, spd}`（倍率，如 `1.0`、`0.97`、`1.14`）、`talent_tiers: {hp, atk, spd}`
   - `level_cap: int`、`level_at_limit: bool`、`gear_cap: int`、`gear_at_limit: bool`
   - `material: String`、`material_name: String`、`material_have: int`
   - `actions: {upgrade, recruit, forge}`（每项含 `ok / available / cost / gold_cost / reason`）

---

## 4. 素材、着色器与字体资产

| 路径 | 用途与维护工具 |
| --- | --- |
| `assets/ui/samurai/residence/` | 离线像素素材：`room_floor1/2/3.png`、`room_stair_up.png`、`room_top_right.png`、`zabuton_owned.png`、`zabuton_guest.png`、`weapons_atlas.png`；由 `tools/ui/generate_residence_art.py` 生成 |
| `assets/ui/samurai/textures/` | `walnut_grain.png`、`washi_paper.png` 等无缝材质贴图 |
| `assets/ui/shaders/residence_interior.gdshader` | 居所室内实时太阳/月光束、障子格影、灯晕与选中柔光着色器 |
| `assets/ui/shaders/residence_actor_lit.gdshader` | 居所角色 2.5D 室内受光着色器（1px 门窗逆光轮廓高光、方向体积明暗、脚底 AO 与前后排景深压暗） |
| `assets/ui/shaders/residence_actor_shadow.gdshader` | 居所角色实时帧同步剪影地影着色器（双层本影/半影与昼夜冷暖影色） |
| `assets/fonts/plaque/`、`assets/fonts/runtime/plaque_calligraphy.res`、`assets/fonts/profiles/plaque.tres` | 马善政毛笔楷书（SIL OFL 1.1，`source.json` 固定 SHA-256）；由 `Godot --headless --path . --script tools/fonts/build_plaque_font.gd` 重建 |
| `assets/ui/cards/humans/` | 全部 50 位 Humans 插画封面（保留隐藏 `index_view` 比例与拖拽兼容） |

---

## 5. 验证与回归清单

所有测试与截图脚本均使用隔离存档，严禁读写玩家真实存档；改动居所后按序执行：

```sh
git diff --check
python3 tools/check_asset_layout.py
Godot --headless --path . --script tests/ui/test_ui_polish.gd
Godot --headless --path . --script tests/ui/test_ui_refinement.gd
Godot --headless --path . --script tests/test_runner.gd
```

关键自动化回归契约覆盖：
- `test_ui_polish.gd`（40 项）：两页签档案/兵装结构、行内增量、升级/淬炼单次扣费、缺料/封顶、未实装防误扣费、`1120 × 700` 完整可见、奥术法师兵装分类、动画切层即时布局、程序化跨层保留抽屉、以及一楼来访邻人与前排铭牌/抽屉零重叠。
- `test_ui_refinement.gd`（居所 28 项专项断言）：旧检索/筛选栏退场、楼梯与横梁木匾左/右键切层、书法字形覆盖、2F+ 十人静息藏牌、396px 单层胡桃木抽屉、三列天赋刻度条、合行战技、折耳图标卷签、统一 `LV` 印牌（含刷新锁色）与大厅木札（含点击木札选人）、悬停预视高亮与复位、二次点人收抽屉、营火封顶直达本阵、离页与隐藏管理窗双静默节能、闭屉 `D` 开 0 号位、单人层 `A/D` 不误收抽屉与禁态 `Space` 轻叩、按钮持焦 `Tab` 切页、2F 来客干净预览态、按下即落印长按防多扣、确认成长专属和风器物音效（`level_up`/`forge_anvil`/`stair_up`/`stair_down`/`blade_ring`/`hearth_crackle`/`lantern_sway`）与静音合规、以及营地条兵装直达自动切回已招募成员并对齐楼层。
- `test_roster_drag.gd`（由 `tests/test_runner.gd` 驱动）：10 名现役角色木札零重叠零左裁切、无顶栏无吐司、单层胡桃木壳样式变体校验。

更多全仓验收命令见 [检查与验收](../development/testing.md)。
