---
name: sprite-forge
description: Create simple low-resolution pixel-art character poses matching the project's visual reference for Duelist-Idle-Expedition, then export anchored Godot animations and register the sprite workbook.
---

# Sprite Forge

为《Duelist-Idle-Expedition》制作角色与附属特效（**方案 C v2：单张原生 `1×` 无线稿暗黑基准图 → 14 色标杆校色 → 2D 层次骨骼 + `#1–#26` 骨白月牙刀光烘焙 → 原生 `1×` 发布与严格防抖验收**）。

## 首要风格：原生 `1×` 暗黑无线稿像素（深度对齐 `#1–#26`）

生图前必须附上[无线稿暗黑标杆参考板](references/hero_lineless_1x_reference.png)（采样自 `#01 Berserker`、`#02 Blademaster`、`#03 Executioner`、`#04 SwordSaint`、`#05 Warlord`、`#06 Bulwark`、`#09 Paladin`、`#12 Necromancer`；必要时辅以[全阵营参考板](references/hero_pixel_1x_reference.png)）。

- **每角色仅需 1 张 `Base` 母图（节省 75% 生图额度）**：使用 `image-generator` 生成单张四分之三朝右战斗立姿 `Base`（纯白/纯绿单一背景，`transparent_background: true`，无地面阴影、无文字、无网格、无多余特效），存入 `docs/animation/sprite/concepts/<Unit>/pixel_1x_20261127/raw/Base/000.png`。
- **对齐 `#1–#26` 视觉基因**：
  - **纯原生 `1×` 像素精度（`pixel_density = 1.0`）**：标准画布 `162×162`，根锚点 `(81, 101)`，场景 `scale = Vector2(1, 1)`，彻底杜绝 Mixels。
  - **无线稿 / 冷灰紫暗部色块 + 严格 14 色低饱和调色板**：禁用厚重纯黑外描边与高饱和霓虹配色；经 `rig_bake_1x.harmonize_to_house_style()` 统一校色至 `#1–#26` 实测区间（`14` 色、`med_sat ≈ 0.35`、`p90_sat ≤ 0.56`、冷灰紫阴影 `#221C2E`）。
  - **2D 层次骨骼与 4× EPX RotSprite 无损旋转**：由 `tools/sprite_cleanup/rig_bake_1x.py` 将单张 `Base` 拆件补全关节并驱动全套动作（`Idle / Run / Attack1 / Attack2 / Special / Hit / Death`）；地面待机严格锁脚 `foot_y_range = 0.0 px`、`8 fps`、**无悬浮噪点粒子**、`mean_churn <= 30%`。
  - **`#02 剑客` / `#05 战将` 招牌骨白月牙刀光与受击反馈**：攻击峰值帧绘制实心羊皮骨白（`#F2EACE`）大弧月牙 + 极克制低饱和元素镶边，下一帧急速收细为 1–3px 锐利残弧并辅以 `#01 狂战` 式 `1px` 气劲电丝（禁止违和街机大星芒与大面积棋盘格残影）；受击首帧统一为 `#02 剑客` 经典纯骨白剪影。
- **透明硬边与零后期滤镜**：PNG 必须为真实 Alpha 透明（`Alpha ∈ {0, 255}`），严禁半透明抗锯齿像素、地面投影、Bloom、Sepia 或锐化滤镜。
- **质检、发布与安全同步（方案 C v3 闭环）**：
  - 生成前可用 `python3 tools/sprite_cleanup/forge_unit_1x.py --unit <UnitId> --print-prompt --desc "<外观特征>"` 生成标准「开放轮廓无线稿暗黑风」提示词；
  - 单角色一键执行 `python3 tools/sprite_cleanup/forge_unit_1x.py --unit <UnitId> --src <BaseImg>`（内置 `humanoid / floating / quadruped / amorphous` 4 套拓扑骨架，普攻纯骨白月牙 + 大招分阵营 `#01–#26` 低饱和像素特效，自动跑**防断肢连通性门禁**与严格防抖审计，若极端姿势触发断肢则自动无损降级为分层防抖+大招合成并登记 `rig_modes`）；
  - 批次完成后用 `python3 tools/sprite_cleanup/render_qa_sheet.py --units ... --out-png ... --out-gif ...` 输出质检接触表与动态对比 GIF；
  - 同步至主工作区统一使用 `python3 tools/sprite_cleanup/sync_to_main.py`（自动执行 6 职业 `glossary.gd` 防回退守卫与主仓全套校验）。

## 不变要求

- 日本武士 / 暗黑妖怪风，保留用户指定武器、生物结构与职业特征；默认朝右四分之三侧面，不强制正侧视或人人持刀。
- 每次生图只生成一个姿势或一个独立特效状态；每个计划姿势只生成一次。使用相同身份参考，不仅沿上一帧串联引用。
- **PNG 必须是真实 Alpha 透明背景**，主体之外 Alpha 为 0。内置生图调用设置 `transparent_background: true`。禁止地面阴影、接触阴影、投影、环境遮蔽、背景色板及模拟透明的棋盘格；参考图中的背景和阴影一律忽略。角色内部保持平涂色块，不添加光照阴影、柔光或阴影图层。
- 提示词强调清楚轮廓、大色块、有限色板，避免微纹理和散点高光。不让生图模型模拟最终调色、Bloom 或锐化。
- **不添加后期滤镜。** C 导出后保留该版本原色，不执行 Sepia、Gloom、HueAdjust、Bloom、UnsharpMask，也不运行 `--tone` 或 `--apply-tone`。已有滤镜应恢复其滤镜前 HD 文件，不能在成品上反向调色猜测原色。
- 工具不保证生成精确尺寸。保留实际母图，由本地程序缩小；不能将现有 50px 小图放大冒充高清母图。
- 不做多帧条带、猜网格切割、切片加间距、重叠检查或审美驱动的自动重生成。必要的文件、几何和资源检查仍要执行；失败保留母图并说明原因。429/额度失败时记录待补，不改走 CLI/API 或循环重试。

## 精度与正式目录

**逻辑尺寸决定角色体型，资源像素密度决定清晰度。** 早期「多帧合在一张 PNG」的图集保持 1× 和已有颜色，不经过新流程；新角色及其独立特效使用 2×。同屏显示时归一化精度，不把新角色显示成两倍大。

| 类型 | 逻辑待机净高 | 逻辑画布 / 根锚点 | 新素材实际画布 / 锚点 |
| --- | --- | --- | --- |
| 5 头身 | 58–64px，默认 61px | 162×162 / (81,101) | 324×324 / (162,202) |
| 3.5 头身 | 48–52px，默认 50px | 162×162 / (81,101) | 324×324 / (162,202) |
| 3 头身 | 36–42px，默认 39px | 162×162 / (81,101) | 324×324 / (162,202) |
| 1.5–2 头身 / 灵宠 | 18–30px，默认 24px | 100×100 / (50,64) | 200×200 / (100,128) |

用户指定净高优先；90×90 或特殊特效画布单独标定后同比乘 2。净高只约束标准待机身体，不限制下蹲、腾空、突刺和死亡的包围盒。武器、披风、翅膀、特效外沿不能充当身体标尺。

- 正式 PNG：`assets/sprites/{Category}/{Subclass}/{Unit}/`。
- 正式动画：`assets/animations/characters/{Category}/{Subclass}/{Unit}/`。
- 附属特效放所属角色下一级，例如 `{Unit}/Arrow/`；只在图鉴动作菜单中展示，不混作角色卡。
- 母图 / manifest：`docs/animation/sprite/concepts/{Unit}/`。
- 制作暂存：`.tools/sprite_cleanup/work/source/{sprites,animations/characters}/`；历史暂存移到 `work/history/`，不要在角色目录里套 `v2/frames-v2`。
- 中间版本：`.tools/sprite_cleanup/work/versions/`。归档 `archive/character_assets_20261026/` 只读、不导入、不打包。

## 工作步骤

1. **计划角色与动作。** 先遵守上面的风格规格，再明确身份、逻辑净高、画布、相机、根锚点与必要关键姿势，用时长和计划内复用表达节奏，不强制每个动作八帧。先读 [specifications.md](references/specifications.md)；按需读 [animation_reference.md](references/animation_reference.md)。
2. **保留标准参考和单姿势母图。** 每张源图存 `raw/{Action}/000.png`。记录参考身体净高和各帧实际源锚点；不可按 Alpha 包围盒自动底对齐或缩放。漂移仅用有根据的 `source_pixel_ratio` 标定。
3. **制作 manifest，并导出逻辑暂存。** 按 [export_workflow.md](references/export_workflow.md) 使用 `export_animation.py`。此阶段的 1× PNG 用于标定和记录，**不是最终交付**；不得直接覆盖正式 `assets/sprites`。
4. **C 导出、原色发布。** 按 [processing_pipeline.md](references/processing_pipeline.md) 运行 `--hd` 并直接发布未加滤镜的 HD 文件。从母图 BOX 面积平均缩小至二倍目标精度，共用角色全帧色板；不再增加调色、柔光或锐化。单角色发布器默认无滤镜，新暂存角色会覆盖同 ID 的制作输入，不改归档。
5. **接入图鉴和登记。** 更新中文显示名、该角色的图鉴本传 / 定位 / 招式 / 手记与必要动作译名；不捏造实装战斗数值。用最终 `assets/sprites/...` 执行 `register_sprite.py`，默认登记文档中的素材表，不在素材目录新建表格副本。
6. **检查并交付。** 确认正式引用、Alpha、画布、pixel_density、根位置与动画时间正确；旧图集不变。报告实际生成帧数、逻辑与资源尺寸、最终路径及缺失项。不得把标定暂存或中间版本当成已交付游戏素材。

单姿势提示词可使用 `scripts/generate_prompt.py`，详见 [prompt_templates.md](references/prompt_templates.md)。导出依赖 Pillow，C 方案依赖 numpy，登记依赖 openpyxl；优先使用项目或捆绑 Python。默认制作不依赖 Core Image / Xcode；游戏运行不依赖这些制作工具。

`pixelate.py` / `validate_strip.py` 仅用于明确要求的历史条带兼容。旧 `monster_catalog.md` 只供角色内容参考，其旧条带布局和旧导出命令不覆盖本流程。
