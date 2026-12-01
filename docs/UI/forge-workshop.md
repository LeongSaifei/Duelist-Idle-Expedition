# 锻造坊（和风匠造室内工坊与四大玩法）

[界面文档](README.md) · [设计理念与排版规范](design-principles.md) · [现行养成与经济规则](../gameplay/GROWTH_RULES.md) · [文档首页](../README.md)

锻造坊页面（`scenes/ui/pages/forge_page.tscn`）由桌面营地条的 **「锻造坊」建筑入口** 或快捷键 **`9`** 打开，采用 `1120 × 700` 无顶栏固定画布，与「居所」各司其职、互通跳转：

- **职责分工**：「居所」保留个人基础 `+0 → +10` 装备强化与武器图集展示；「锻造坊」专注四大工坊玩法（**材料熔炉 / 刀铭 / 工坊技艺 / 战备药油**）与 **铁匠源藏** 互动。

## 空间、美术与材质管线

- **离线 `560 × 350` 全景与四座特写像素画卷 + 双 GPU 量化光影（`tools/ui/generate_forge_art.py` + `tools/ui/generate_forge_closeups.py` + `scripts/views/forge/forge_interior_art.gd` + `assets/forge/shaders/forge_interior.gdshader` + `assets/forge/shaders/forge_closeup.gdshader`）**
  - 由 `tools/ui/generate_forge_art.py`（联动 `generate_forge_closeups.py`）离线生成 2× 近邻像素全景底图与营火进阶装饰（`assets/forge/smithy_base.png`、`smithy_tier_mid.png`、`smithy_tier_high.png`）、4 款 `32 × 48` 釉陶药瓶图集（`oil_bottles_atlas.png`），以及 **4 张 `560 × 350` 专属工位近景台面画卷**（`closeup_smelt.png`、`closeup_inscriptions.png`、`closeup_doctrines.png`、`closeup_oils.png`）。
  - 全景屋顶高窗动态合成实时昼夜/季节/月相天幕；`forge_interior.gdshader` 与 `forge_closeup.gdshader` 在 GPU 侧以 `560 × 350` 像素格渲染炉心跃动暖光、熔液导流槽脉冲、铁砧余炽与熔毁危险炭红、青铜油灯摇曳、铜釜沸汤反光及飘浮暖尘，严格响应「减少动态效果」。
  - 舞台中央嵌入 `CampNpcSprites` 实机像素角色 **铁匠源藏**（`blacksmith_genzo`），随锻打节奏挥锤。
- **镜头推近特写与退隐式导航（`scripts/views/forge/forge_page.gd` + `forge_workshop_stage.gd` + `forge_closeup_tables.gd`）**
  - **全景态**：左上安静「‹ 庭院」返程牌 + 单行杉木铭牌「锻造坊」，底部杉木檐廊条陈列「金币 + 6 种材料」（点击直达熔炉特写）；悬停实景器物微显单行杉木名札，点击砧台旁的 **铁匠源藏** 弹出统一 `CampNpcQuickMenu` 漆木茶托。
  - **近景特写态**：点击任意工位时，全景镜头以该工位为锚点平滑推近并切入 **1120 × 700 全幅专属交互台面**（彻底移除旧版右侧表单抽屉）；左上切为「‹ 工坊」返程牌，顶沿暗梁退隐式藏入 4 枚 **纯图标无描边工位木牌**（默认半隐 `alpha = 0.72`，悬停/当前高亮），右上仅保留极静源藏折扣与金币余额，全部操作藏于器物本体并保留一键/滚轮/`Q/E`/`Enter`/`Esc` 零阻碍快路径。

## 四大沉浸器物互动台面

熔炉配方、刀铭档位、工坊技艺与战备药油均在 [forge_workshop.json](../../data/forge_workshop.json) 维护。运行时由 `ForgeWorkshop` 提供报价，`ForgeOperations` 执行扣料和装配，所有缺料项仅标红对应数量并通过 `ResourceTooltip.set_shortages()` 悬停提示确切差额。

1. **左 · 材料熔炉特写（`SmeltTable`）**：左侧 6 格竹编料篓（器物刻数）⇄ 中央红砖踏鞴火炉与黄铜交换环（`⇄`）⇄ 右侧 6 格铸铁锭模。支持 **直接点击或拖拽竹料篓入炉/入模**，按住或点击炉下 **可拉动箱式木风箱与朱漆拉杆** 鼓风成炉，触发炽热熔液沿青石槽注模、火花与淬火水蒸汽粒子；底部嵌入黄铜滑尺直接拨选 `1 / 10 / 100 / 1k / 1m / max`（支持滚轮步进），左下暗木料签对齐显示本次消耗与产出（`ForgeWorkshop` 实时报价）。
2. **中 · 刀铭铁砧特写（`AnvilTable`）**：上方黑漆悬绳刀铭架（带铜钉阶标、`装` 朱点与末格 `+ 铭刻` 悬牌）+ 中央钢制铁砧与二段挥锤动画 + 左侧红砖余烬熔毁炭口 + 右侧杉木淬火水槽（持有/激活淬火砂时浮现砂囊）+ 底部黑漆木槽武士点将槽（支持最多 50 名角色）。**点击铁砧上的胚件挥锤铭刻/精锻**（触发白热冲击波与微震），**拖入或点击左炭口** 触发二段确认熔毁（`熔毁` → `确认熔毁？`）；底部点将槽智能置顶当前持铭者与甲/乙出阵队，支持 `全部 / 出阵 / 未铭` 速筛、6 卡分页翻页与拖拽系铭，人数超 6 时露出 **「名册 N ▾」** 铜扣展开 5 列 **悬纸点将簿**（支持分队/未铭/全 6 职业速筛与即时搜索，点选一步穿卸，`Esc` 优先收起）。
3. **右后 · 工坊技艺案台特写（`ScrollTable`）**：青铜油灯映照下的蓝染轴头宣纸秘传长卷，4 项全队永久加成（**装备强化 / 熔炉提纯 / 刀铭工艺 / 药油调制**）各带工坊徽记与 5 颗黄铜铆钉，选中行行内直显 `→ ...` 下级预览；下方铸铜镇纸条居中嵌显本次耗材，点按右下 **瓷盒朱泥印章**（`研习 Lv.N`）落章升级并伴随微震与金朱光尘。
4. **前右 · 战备药油铜釜特写（`CauldronTable`）**：厚杉木四格药架陈列 4 款手绘釉陶药瓶与手工和纸标（`×N` / `—`），中央红铜大釜实时呈对应药油色泽并冒起气泡与香雾。**拖拽药瓶（42° 倾斜滴油）或点击底部红/蓝双队布制军旗牌** 即可涂抹并点亮胜场玉珠（零存瓶且料足时支持一键「现煮并涂抹」`forge_brew_and_apply_oil`）；点击铜釜下方红炭炉门（`添火熬制 +1`）可熬制新瓶入囊。

## 键鼠流畅操控与跨页联动

- **快捷键与鼠控**：`Q / E` 顺逆切换四座近景工位，`Enter` 触发当前台面核心器物动作（拉风箱 / 落锻锤 / 盖朱印 / 添火熬油），`Esc` / 右键 / 点左上「‹ 工坊」逐层收回源藏茶托、取消熔毁确认、从铭刻图谱退回刃架或拉远回归全景，滚轮步进当前焦点项。
- **居所装备页**：点击刀铭行可直达锻造坊刀铭特写。全站实体刀铭统一显示带阶名称（如「铁壁铭I」）。
- **远征准备栏**：队伍切换栏旁展示当前队伍已涂抹药油与剩余胜场，支持一键快速涂抹或跳转药油铜釜。

## 契约、接口与多层次声景规范

- **唯一契约真相源（`scripts/contracts/forge_contract.gd`）**：集中声明 `VALID_STATIONS`（`smelt / inscriptions / doctrines / oils`）、`VALID_ACTIONS`（10 项 `forge_*` 动作）、`VALID_SOUNDS`（20 类工坊与器物拟真音效键）、`SNAPSHOT_KEYS` 及 `validate_snapshot(snap)`。
- **视图与舞台接口**：
  - `ForgePage`（`scripts/views/forge/forge_page.gd`）：信号 `forge_action_requested`、`bag_item_use_requested`、`npc_interact_requested`、`npc_codex_requested`、`camp_expand_requested`、`camp_requested`、`sound_requested`、`station_changed(station_key)`；完整兼容 `render` / `present` / `present_snapshot` / `snapshot_domains`、`open_station`、`open_smelt_for`、`open_inscriptions_for`、`close_drawer`、`step_station`、`handle_escape`、`handle_confirm`、`handle_shortcut`、`is_drawer_open`、`set_motion_enabled`、`set_environment`、`apply_environment_context`、`set_npc_environment`、`show_npc_result`。
  - `ForgeCloseupBase` / `ForgeAnvilTable` / `ForgeCloseupTables`（`scripts/views/forge/forge_{closeup_base,anvil_table,closeup_tables}.gd`）：统一封装抽象基类与 `SmeltTable / ForgeAnvilTable / ScrollTable / CauldronTable` 四座独立台面组件，提供 `present_state / get_primary_control / get_cost_row / get_output_label / get_salvage_control / set_daylight / set_motion_enabled / handle_escape / reset_transient_state` 统一契约（零跨类私有字段访问）。
- **分工位环境声景与 20 类程序化 Foley（`camp_ambient_audio.gd` + `ui_audio.gd`）**：
  - `ForgePage.station_changed` 驱动 `CampAmbientAudio.set_forge_station()`，在全景/熔炉/铁砧/技艺案台/药油铜釜间实时调节炉火轰鸣与铜釜沸腾环境声权重。
  - 在原有 15 类工坊音效基础上新增 5 类程序化合成器物拟真音：`bellows_draw`（风箱吸气）、`molten_pour`（熔液倾泻）、`quench_hiss`（热铁入水淬火嘶鸣）、`cork_pop`（药瓶拔塞）、`oil_pour`（药油倾倒）；全部按钮声明 `ui_custom_audio = true` 杜绝双响。

## 隔离预览与验证

```sh
python3 tools/ui/generate_forge_art.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/ui/preview_forge_workshop.gd -- --smoke-test
```

预览使用隔离存档，9 张实机截图写入 `.local/artifacts/forge-workshop/`。
