<!-- doc-meta: kind=spec status=active -->
# 武士风界面动效与程序化音效规范

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [接口清单](../INTERFACES.md) · [统一主题](samurai-theme.md)

动效与音效以**克制的物理材质反馈**为核心：不延迟操作、不改变按钮命中区域或文字缩放、杜绝双重发声，严格遵循 [设计理念与视觉规范](design-principles.md)。

---

## 一、界面微动效与过渡时序

| 触发 | 表现 | 时长 / 约束 |
| --- | --- | --- |
| 鼠标进入 / 键盘聚焦 | 顶沿 `2px` 克制受光高光 / 无障碍焦点环（弃用科技扫光与外描边） | 约 85–130 ms |
| 按下有效按钮 | 顶部内凹压暗阴影 + `1.5px` 垂直物理沉降（朱泥主按钮附加 `0.15s` 印边压实感，禁止白闪/波纹） | 约 120–150 ms |
| 页面 / 角色切换 / 抽屉开关 | 障子门淡入、和纸折页微淡入（`0.11s`）或单层胡桃木抽屉平滑滑入（`0.14–0.22s`） | 110–220 ms |
| 绘马悬停 / 历书翻页 / 锻造坊悬停 | 绘马绕顶部挂绳孔轻摆 / 历书阻尼丝带与双页淡入 / 锻造坊杉木名札渐显与分工位锻打粒子 | 连续微摆 / 110–140 ms |
| 弹窗 / 拜访浮卡打开 | 内部和纸卡片或源藏浮卡轻抬淡入（`0.14s`），外层底色保持稳定 | 120–140 ms |
| 资源更新 / 库房入库 / 养成庆祝 | 数字与图标微亮；库房货格弹跳与 `+N` 浮字；居所角色跃起 + 书法浮字 + 金箔粒子 | 220–950 ms |

### 减少动态与节能静默纪律

1. **减少动态效果（`set_motion_enabled(false)`）**：所有页面与舞台（`UiMotion`、`ResidenceHallStage`、`RosterPage`、`ForgePage`、`ForgeWorkshopStage`、`CampManagement`、`AlmanacPage`、`CodexPage`、`AchievementPage`、`SettingsPage`、`CharacterCard`、`UiSurfaceEffects`）必须立即终止并释放所有活动 `Tween`、清空瞬态粒子、将 `modulate` / 位置 / 展开态瞬间落至目标终态、将 Shader `motion_enabled` 置 `0.0`，不得在异步定时结束后覆盖已恢复的静态属性。
2. **离页与隐藏窗口静默**：舞台 `_process()` 须检查 `is_visible_in_tree()` 与 `get_window().visible`，切页或收起管理窗至桌面营地条时零重绘、零着色器推进；无头环境（`DisplayServer.get_name() == "headless"`）不合成 PCM 缓冲也不发声，但保留 `UiAudio.last_requested_kind` 与 `recent_requested_kinds` 供自动化断言核验。

---

## 二、程序化和风微音效与路由规范

现有 UI 与环境拟音由代码按需合成 PCM 缓冲（后续也可按需引入 `assets/audio/` 下的音乐资产），统一受 **设置 → 显示偏好** 的 **主音量（`0%–100%`，点击古铜铃一键静音/恢复，松手轻鸣试音）** 与 **微音效 / 环境声** 独立开关控制。

### 1. 分页专用音频路由器（`scripts/views/shared/audio/ui_audio.gd`）

禁止业务页面绕过 `UiAudio` 自行创建 `AudioStreamPlayer` 或硬编码散落音量；所有页面通过各自信号接入 `GameView` 并调用专用路由器：

| 页面 / 模块 | 信号 / 契约来源 | `UiAudio` 入口与音量表 | 代表性拟音 |
| --- | --- | --- | --- |
| 功绩阁 | `AchievementPage.sound_requested`（`AchievementContract.VALID_SOUNDS`） | `play_achievement()` / `ACHIEVEMENT_VOLUME_DB` | `ema_hover`、`ema_tap`、`ema_blind_tap`、`claim_celebrate`、`claim_secret`、`milestone_chime` |
| 居所 | `ResidencePage.floor_audio_requested`、`RosterPage.tab_audio_requested` | `play_residence()` / `RESIDENCE_VOLUME_DB` | `hall_hover`、`stair_up/down`、`level_up`、`forge_anvil`、`recruit_seal`、`lantern_sway`、`hearth_crackle`、`blade_ring` |
| 锻造坊 | `ForgePage.sound_requested`（`ForgeContract.VALID_SOUNDS`） | `play_forge()` / `FORGE_VOLUME_DB` | `furnace_bellows`（风箱炭火）、`oil_brew`（陶瓶熬油）、`anvil_tink`（铁砧轻叩）、`forge_anvil`、`blade_ring`、`hearth_crackle`、`hall_hover`、`locked_thud` |
| 本阵五厅 | `CampPage.sound_requested`（`CampContract.VALID_SOUNDS`） | `play_camp()` / `CAMP_VOLUME_DB` | `ema_hover`、`hall_hover`、`wood`、`paper`、`seal`、`chime`、`recruit_seal`、`level_up`、`claim_celebrate` |
| 图鉴 | `CodexPage.sound_requested`（`CodexContract.VALID_SOUNDS`） | `play_codex()` / `CODEX_VOLUME_DB` | `book_open`、`volume_turn`、`page_flip`、`ink_brush`、`seal`、`blade_hit`、`arrow_hit`、`heavy_hit`、`fireball_boom` |
| 历书 | `AlmanacPage.page_turned`（`AlmanacContract.VALID_SOUNDS`） | `play_almanac()` / `ALMANAC_VOLUME_DB` | `book_open`、`month → volume_turn`、`day → page_flip`、`curve_tick → vernier_tick`、`boundary → locked_thud` |
| 设置案台 | `SettingsPage` 直接持有 `ui_audio` 引用 | `play_settings()` / `SETTINGS_VOLUME_DB` | `bolt_on/off`（木栓推拉）、`brass_latch`（铜扣）、`vernier_tick`（游标刻度）、`volume_turn` |
| 远征与战斗 | `ExpeditionPage.sound_requested` / `ExpeditionBattleLayer.sound_requested` | `play(kind, vol)` | `blade_hit`、`heavy_hit`、`arrow_hit`、`fireball_boom`、`unit_down`、`wave_drum`、`victory_stamp`、`defeat_drum`、`oil_brew` |

### 2. 防双重发声纪律（`ui_custom_audio = true`）

- `UiMotion._press()` 会为未声明 `ui_custom_audio` 的普通 `BaseButton` 自动播放默认 `wood` / `seal`。
- **强制规范**：凡在 `pressed` 回调或按钮样式工厂中自行触发 `sound_requested` / `tab_audio_requested` / `page_turned` / `ui_audio.play_*` 的按钮（如 `ForgeCraftButtons._apply()`、`CampCraftButtons`、`RosterPage` 页眉与页签钮、`ExpeditionPage` 切章微钮、`AchievementPage` / `AlmanacPage` / `SettingsPage` 器物控件），**必须**显式调用 `btn.set_meta("ui_custom_audio", true)`，严禁叠加触发双响。

### 3. 防抖冷却与连续递升音高

- **独立冷却（`KIND_COOLDOWN_MS`）**：高频悬停与拨盘受独立冷却节流（`ema_hover` 42ms、`hall_hover` 75ms、`focus_tick` 28ms、`vernier_tick` 48ms、`anvil_tink` 38ms、`furnace_bellows` / `oil_brew` 110ms），避免快速划过或连点产生刺耳叠加。
- **动态递升音阶**：
  - 成就连领（`CLAIM_PITCHES`，5 阶，`2.4s` 连击窗）：`claim_celebrate`、`claim_secret`
  - 养成 / 锻造连点（`GROWTH_PITCHES`，7 阶，`1.4s` 连击窗）：`level_up`、`forge_anvil`、`furnace_bellows`、`oil_brew`
  - 连续滑过微触（`HOVER_GLIDE_PITCHES`，5 阶，`220ms` 连击窗）：`ema_hover`、`hall_hover`、`focus_tick`
- **自然白噪音环境音（`scripts/views/camp/atmosphere/camp_ambient_audio.gd`）**：11.025kHz 无缝循环合成檐下雨声、竹松微风/寒风与平静夏夜虫鸣，按营地实时降水、风力、季节与昼夜平滑混音。

---

## 三、帧率策略与图标动画

- **帧率控制**：可在设置页通过分段木牌切换 `60 FPS` 或 `30 FPS 节能`；默认交互、管理窗口或弹窗打开时使用 60 FPS，返回仅显示营地条且 `400ms` 无交互后自动降至 30 FPS 节能。
- **62 枚图标专属动画**：每枚 16 帧（共 992 帧），由 `icon_animation_player.gd` 按按钮独立时钟播放，采用 `TEXTURE_FILTER_NEAREST` 近邻像素采样，不移动文字与点击区；编译与资产说明见 [图标动画资源](../../assets/icons/_generated/README.md)。
- **浮纸卡片与远征绘卷**：浮纸卡片由 `character_card.gd` 通过 `ui_custom_feedback` 独立处理微倾与软阴影；远征绘卷的显式时钟与冻结机制见 [远征整备](expedition-preparation.md)。

---

## 四、实现入口与验证

核心脚本：`scripts/views/shared/rendering/ui_motion.gd`、`ui_button_feedback.gd`、`ui_audio.gd`、`camp_ambient_audio.gd`、`scripts/contracts/{achievement,almanac,codex,forge}_contract.gd`。

```sh
Godot --headless --path . --script tests/test_runner.gd
Godot --headless --path . --script tests/ui/shared/test_ui_polish.gd
Godot --headless --path . --script tests/ui/camp/test_camp_management_ui.gd
Godot --path . --script tools/ui/previews/probe_ui_responsiveness.gd -- --smoke-test
```

注：`tests/ui/shared/test_ui_motion.gd`、`test_icon_animations.gd` 与 `test_forge_workshop_ui.gd` 为 `RefCounted` 测试模块，随 `tests/test_runner.gd` 统一调度执行。早期原生动效参考录屏已归档至 `archive/ui/legacy_doc_previews_20261127/docs/UI/ui-motion-preview.gif`。
