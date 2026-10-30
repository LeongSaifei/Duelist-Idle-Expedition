---
name: sprite-forge
description: Create simple low-resolution pixel-art character poses matching the project's visual reference for Duelist-Idle-Expedition, then export anchored Godot animations and register the sprite workbook.
---

# Sprite Forge

为《Duelist-Idle-Expedition》制作角色与附属特效：单姿势透明母图 → 锚点标定 → C 方案二倍精度 → 原色直接发布 → 图鉴与清单登记。

## 首要风格：简约低分辨率像素

生图前读取 [风格规格](references/simple_pixel_style.md)，查看并附上[用户选定的风格图](references/simple_pixel_reference.png)。以图中的大像素阶梯轮廓、平涂色块、简化脸部为准。背景、法杖、兜帽、紫色衣服和老年男性身份不属于必须复制的风格。

- 按 **20–64px 逻辑身体高度的可读性**设计，不画高细节角色插画再靠缩小制造像素感。高分辨率母图应像低分辨率像素角色的等比放大图，不能包含更多解剖、材质或装饰细节。
- 每种主要材质使用少量平涂色块区分结构，不画光照阴影或高光效果。默认目标约12–18个可见设计色，复杂角色可到24色；这是造型预算，不是生成工具能保证的精确颜色数。
- 脸部只留少量像素标记；衣服用大块面与少量主要折面；毛发、甲片、鳞片以成组轮廓暗示，不逐根逐片描绘。日本武士特征也用少量衣襟、腰带或武器轮廓表达。
- 不用高清立绘、细腻日系插画、精致3D公仔、写实纹理、细线勾边、连续渐变、镜面高光或大片发光雾来定义角色。特效使用稀疏像素弧、少量火舌与色块，不能吞没角色剪影。
- **2×是资源密度，不是细节预算翻倍。** 逻辑身体50px的角色即使导出为100个资源像素高，也仍按50px角色的色块与细节设计。后处理不能修复过度复杂的母图；不能把通过调色/尺寸检查当作风格已达标。

本次只更新后续制作规则。未被用户要求重做的已有素材不自动重生或重新调色。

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
