# 锻造坊（和风匠造室内工坊与四大玩法）

[界面文档](README.md) · [设计理念与视觉规范](design-principles.md) · [现行养成与经济规则](../gameplay/GROWTH_RULES.md) · [文档首页](../README.md)

锻造坊页面（`scenes/ui/pages/forge_page.tscn`）由桌面营地条的 **「锻造坊」建筑入口** 或快捷键 **`9`** 打开，采用 `1120 × 700` 无顶栏固定画布，与「居所」各司其职、互通跳转：

- **职责分工**：「居所」保留个人基础 `+0 → +10` 装备强化与武器图集展示；「锻造坊」专注四大工坊玩法（**材料熔炉 / 刀铭 / 工坊技艺 / 战备药油**）与 **铁匠源藏** 互动。

## 空间、美术与材质管线

- **离线 `560 × 350` 像素画卷 + GPU 量化光影（`tools/ui/generate_forge_art.py` + `scripts/views/forge/forge_interior_art.gd` + `assets/forge/shaders/forge_interior.gdshader`）**
  - 由 `tools/ui/generate_forge_art.py` 离线生成 2× 近邻像素底图与营火进阶装饰叠加层（`assets/forge/smithy_base.png`、`smithy_tier_mid.png`、`smithy_tier_high.png`）及 4 款 `32 × 48` 釉陶药瓶图集（`oil_bottles_atlas.png`）。
  - 屋顶高窗木格保留透明镂空，由 `forge_interior_art.gd` 按实时昼夜、季节与月相动态合成窗外天幕与明月；`forge_interior.gdshader` 在 GPU 侧以 `560 × 350` 像素格渲染炉心跃动暖光、地面反光、铁砧余炽、灯笼光晕、窗光斜柱与飘浮火星，响应「减少动态效果」。
  - 舞台中央嵌入 `CampNpcSprites` 实机像素角色 **铁匠源藏**（`blacksmith_genzo`），随锻打节奏挥锤，舞台平移时左右无缝延展泥墙与石板地。
- **零重复克制交互与悬停微显名札（`scripts/views/forge/forge_workshop_stage.gd` + `forge_craft_buttons.gd` + `forge_craft_chrome.gd`）**
  - **全景态**：左上安静「‹ 庭院」返程牌 + 单行杉木铭牌「锻造坊」，底部杉木檐廊条陈列「金币 + 6 种材料」（点击任一材料直达材料熔炉并预选为产出目标）；工位取消常驻暗底浮牌，悬停实景器物才浮出单行杉木名札。名札是[悬停提示规范](design-principles.md#tooltip-悬停提示)中明确保留的舞台交互。点击砧台旁的 **铁匠源藏** 弹出拜访浮卡。
  - **工位展开态**：舞台平滑平移，左侧半幅恒定留给红砖火炉与打铁的源藏；底部槽让位，顶沿对齐工位台轻悬双麻绳 4 枚 **纯图标无描边工位木额**（`18×18` 像素工坊徽记），右侧滑出 **`504px` 中幅自适应高度差异化器物工位台**，单行眉题仅留工位名与源藏折扣，全站采用通俗直白的操作词（仅保留「锻造坊」「刀铭」「铁匠源藏」及少量物品名体现和风特色），底部木沿仅留纯净耗材数与一枚居中朱红主印（严守减动效开关）。

## 四大差异化工位台

熔炉配方、刀铭档位、工坊技艺与战备药油均在 [forge_workshop.json](../../data/forge_workshop.json) 维护。启动会校验资材引用、档位数量、配方和胜场额度，运行时由 `ForgeWorkshop` 提供报价，`ForgeOperations` 执行扣料和装配。

1. **中 · 刀铭（`inscriptions`）**：取消顶栏双页签。已有刀铭以 4 列黑漆铁钉托格（`InscriptionRackTile`）直接展示 `38×38` 像素铭印、铜钉阶标与已装备朱印（`装`），末格置 **「＋ 铭刻」** 原地展开 6 款刀铭（铁壁铭 / 疾风铭 / 穿云铭 / 炎纹铭 / 迅斩铭 / 护心铭）；下方仅列铭名、属性与「装备」成员名签一键穿卸。底部「精锻 · Ⅱ/Ⅲ」使用朱印，「熔毁」首次点击后变为同款朱印「确认熔毁？」。
   - 页眉的折扣、金币和关闭钮与「刀铭」标题共用水平中轴，金币余额紧邻关闭钮。打造图谱紧接页眉。刃架已有刀铭时，按 `Esc` 从图谱回到刃架。
   - 打造和精锻费用使用资材图标与需求数量。不足项仅数字使用同一缺料红（`#ff8a77`），悬停对应资材显示确切差额。
2. **左 · 材料熔炉（`smelt`）**：顶部为 **双坩埚炭火流道（`SmeltFlowBridge`）**（左消耗材料与前后存量 → 流动炭火槽与铸铁铜环交换按钮 → 右产出材料），下方左右直排「消耗 | 产出」一步直选（选同料自动交换），配竹节炉次刻度（`1 / 10 / 100 / 1k / 1m / max`，支持滚轮逐档切换）与单枚「转化」朱印。折帖标题、源藏折扣、金币余额与关闭按钮在同一行垂直居中。底部兑换摘要分行显示消耗与产出，每项数量在前、资材图标在后。材料或金币不足时只将对应数量标红，悬停显示差额。固定档显示该次数的完整报价，资源不足时转料按钮禁用。`max` 根据消耗资材、折扣后的金币总价及产出库存空间实时计算。界面和执行共同使用 `ForgeWorkshop` 报价。
3. **右后 · 工坊技艺（`doctrines`）**：上下以蓝染轴头杉木卷轴（`DoctrineScrollRoller`）装裱和纸图卷，4 项全队永久加成（**装备强化 / 熔炉提纯 / 刀铭工艺 / 药油调制**）各带像素工坊徽记与 5 颗黄铜铆钉，选中行 **行内直显 `→ ...` 下级数值**，底印「升级 · Lv N」。
4. **前右 · 战备药油（`oils`）**：厚杉木层板（`OilShelfBay`）衬铜釜暖光陈列 4 瓶药油（**磨刀油 / 护甲蜡 / 疾行膏 / 破阵油**）与精简存量签（`×N` / `—`）；下方双队军旗牌（`WarBannerOilTile`）自带胜场圆珠（`● ● ●`），**有库存点击「涂抹」、无库存且材料足够点击一键「制作并涂抹」（`forge_brew_and_apply_oil`）**，底印「制作 · +1」可囤入行囊。

## 键鼠流畅操控与跨页联动

- **快捷键与鼠控**：`Q / E` 顺逆切换四工位，`Enter` 敲下当前工位朱红主印，`Esc` / 右键 / 点舞台空处逐层收回折帖或源藏浮卡，滚轮快速切换当前焦点条目。
- **居所装备页**：点击刀铭行可直达锻造坊。居所、锻造坊、行囊和商铺的实体刀铭统一显示为「疾风铭I」「疾风铭II」「疾风铭III」这类带阶名称。
- **远征准备栏**：队伍切换栏旁展示当前队伍已涂抹药油与剩余胜场，支持一键快速涂抹或跳转锻造坊熬制。

## 契约、接口与音效动效规范

- **唯一契约真相源（`scripts/contracts/forge_contract.gd`）**：集中声明 `VALID_STATIONS`（`smelt / inscriptions / doctrines / oils`）、`VALID_ACTIONS`（10 项 `forge_*` 动作，含 `forge_brew_and_apply_oil`）、`VALID_SOUNDS`（15 类工坊音效键）、`SNAPSHOT_KEYS` 及 `validate_snapshot(snap)`，由单元测试强校验。
- **视图与舞台接口**：
  - `ForgePage`（`scripts/views/forge/forge_page.gd`）：信号 `forge_action_requested(action, payload)`、`npc_interact_requested(npc_id, verb)`、`npc_codex_requested(npc_id)`、`camp_expand_requested`、`camp_requested`、`sound_requested(kind)`；公共方法 `render` / `present`、`open_station(key, focus_member, target_mat)`、`open_smelt_for`、`open_inscriptions_for`、`close_drawer`、`step_station`、`handle_escape`、`is_drawer_open`、`set_motion_enabled`、`set_environment`、`show_npc_result`。
  - `ForgeWorkshopStage`（`scripts/views/forge/forge_workshop_stage.gd`）：信号 `station_clicked`、`genzo_clicked`、`empty_clicked`、`feedback_audio_requested(kind)`；支持悬停杉木名札渐显、分工位锻打/熔炉/图卷/药油/源藏粒子喷发与减动效即时静默。
- **专属工坊微音效与零双响纪律**：`ForgePage.sound_requested` 由 `GameView` 路由至 `UiAudio.play_forge(kind)`（`FORGE_VOLUME_DB`），涵盖风箱炭火（`furnace_bellows`）、陶瓶熬油（`oil_brew`）、铁砧轻叩（`anvil_tink`）、锻砧淬火（`forge_anvil`）、刀鸣（`blade_ring`）、炉火劈啪（`hearth_crackle`）、舞台轻触（`hall_hover`）与禁态闷叩（`locked_thud`）；全部工坊控件均经 `ForgeCraftButtons._apply()` 或创建点标记 `ui_custom_audio = true`，杜绝默认点击音双响。

## 隔离预览与验证

```sh
python3 tools/ui/generate_forge_art.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/ui/preview_forge_workshop.gd -- --smoke-test
```

预览使用隔离存档，9 张实机截图写入 `.local/artifacts/forge-workshop/`。
