---
name: sprite-forge
description: Create Japanese samurai-inspired character poses for Duelist-Idle-Expedition, export mixed-density Godot animations, apply the project's fixed color and sharpen pipeline, publish canonical assets, and register the sprite workbook.
---

# Sprite Forge

为《Duelist-Idle-Expedition》制作角色与附属特效：单姿势透明母图 → 锚点标定 → C 方案二倍精度 → 统一调色与锐化 → 正式目录发布 → 图鉴与清单登记。

## 不变要求

- 日本武士 / 暗黑妖怪风，保留用户指定武器、生物结构与职业特征；默认朝右四分之三侧面，不强制正侧视或人人持刀。
- 每次生图只生成一个姿势或一个独立特效状态；每个计划姿势只生成一次。使用相同身份参考，不仅沿上一帧串联引用。
- PNG 必须有真实 Alpha。内置生图调用设置 `transparent_background: true`；无背景、棋盘格、地面或投影。
- 提示词强调清楚轮廓、大色块、有限色板，避免微纹理和散点高光。不让生图模型模拟最终调色、Bloom 或锐化。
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
- 母图 / manifest：`docs/ANIMATION/sprite/concepts/{Unit}/`。
- 制作暂存：`.tools/sprite_cleanup/work/source/{sprites,animations/characters}/`；历史暂存移到 `work/history/`，不要在角色目录里套 `v2/frames-v2`。
- 中间版本：`.tools/sprite_cleanup/work/versions/`。归档 `archive/character_assets_20261026/` 只读、不导入、不打包。

## 工作步骤

1. **计划角色与动作。** 明确身份、逻辑净高、画布、相机、根锚点与必要关键姿势，用时长和计划内复用表达节奏，不强制每个动作八帧。先读 [specifications.md](references/specifications.md)；按需读 [animation_reference.md](references/animation_reference.md)。
2. **保留标准参考和单姿势母图。** 每张源图存 `raw/{Action}/000.png`。记录参考身体净高和各帧实际源锚点；不可按 Alpha 包围盒自动底对齐或缩放。漂移仅用有根据的 `source_pixel_ratio` 标定。
3. **制作 manifest，并导出逻辑暂存。** 按 [export_workflow.md](references/export_workflow.md) 使用 `export_animation.py`。此阶段的 1× PNG 用于标定和记录，**不是最终交付**；不得直接覆盖正式 `assets/sprites`。
4. **C 导出、调色、发布。** 严格按 [processing_pipeline.md](references/processing_pipeline.md) 运行 `--hd`、`--tone`。从母图 BOX 面积平均缩小至二倍目标精度，共用角色全帧色板，再按项目固定滤镜处理；不重复叠加已有调色。新暂存角色会覆盖同 ID 的制作输入，不改归档。
5. **接入图鉴和登记。** 更新中文显示名、该角色的图鉴本传 / 定位 / 招式 / 手记与必要动作译名；不捏造实装战斗数值。用最终 `assets/sprites/...` 执行 `register_sprite.py`，默认登记文档中的素材表，不在素材目录新建表格副本。
6. **检查并交付。** 确认正式引用、Alpha、画布、pixel_density、根位置与动画时间正确；旧图集不变。报告实际生成帧数、逻辑与资源尺寸、最终路径及缺失项。不得把标定暂存或中间版本当成已交付游戏素材。

单姿势提示词可使用 `scripts/generate_prompt.py`，详见 [prompt_templates.md](references/prompt_templates.md)。导出依赖 Pillow，调色依赖 numpy、macOS Core Image / Xcode，登记依赖 openpyxl；优先使用项目或捆绑 Python。游戏运行不依赖这些制作工具。

`pixelate.py` / `validate_strip.py` 仅用于明确要求的历史条带兼容。旧 `monster_catalog.md` 只供角色内容参考，其旧条带布局和旧导出命令不覆盖本流程。
