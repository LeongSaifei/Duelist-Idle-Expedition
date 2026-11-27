# 角色素材资料

## 表格如何使用

唯一维护表为 [sprite_list.xlsx](sprite_list.xlsx)，不在 assets 下另建副本。

| 工作表 | 用途 |
| --- | --- |
| 架构统计 (Overview) | 按阵营、子分类汇总角色与资源数量；保留分类羁绊策划 |
| sprite list | 128 个稳定序号的角色总表；保留技能、动作需求与战斗说明；实际动作只列名称 |
| 动画明细 | 一行一个本体或附属特效动作，记录帧数、FPS、循环、精度及资源位置 |

总表按序号排列；可用筛选器查看阵营、子分类或角色。序号不随排序重新编号。唯一角色键为完整路径 `阵营/子分类/英文名`，不能只用英文名匹配：不同分类可以同名。总表中的 PNG 数是物理文件数；动画帧数请查动画明细。统计只汇总本体动作与特效资源套数，不能把特效当成新角色。

2026-11-11停用灵宠：保留全部128个原编号、历史数量和960行动画明细，不删除、不重新编号。28位灵宠在「核对说明」标为已归档，动画明细的资源路径改指归档；合计明确包含历史资源。当前游戏仅载入人类与魔物，运行名称生成器会跳过已停用类别。[归档说明](../../../archive/retired_familiars_20261111/README.md)。

G、H、P 列保留原有策划输入。I–N 列、Q–U 列与「动画明细」来自正式资源；O 列说明完整文件清单的位置。资源存在不代表战斗逻辑实现。精度、锚点、画布等具体参数读取正式 manifest，不从人物头身比反推。

后期[人类像素重绘](HUMAN_PIXEL_REVISION.md)（31位人类角色及41套附属特效）与[魔物像素重绘](MONSTER_PIXEL_REVISION.md)（41只魔物及43套附属特效）均已接入；2026-11-27 进一步完成全部 74 位后期角色及 97 套附属特效向 `#1–#26` 对齐的**原生 1× 暗黑精炼像素与抗抖动重构**（详见 [pixel_1x_overhaul_progress.json](pixel_1x_overhaul_progress.json) 与归档 [pixel_1x_overhaul_20261127](../../../archive/character_revisions/pixel_1x_overhaul_20261127/README.md)），全仓 100 位现役角色统一为 `pixel_density = 1`，素材表已同步正式帧数及动作明细。

## 目录与命名

```text
sprite/
├── README.md
├── sprite_list.xlsx
├── concepts/            # 稳定生产路径，角色及本地母图
├── records/
│   ├── 98-113/          # README、batch.json、preview.png、validation_日期.json
│   └── 114-128/
└── reference/           # 历史表格导出、脑图和 Sketch 源文件
```

新增说明使用 `README.md` 或用途明确的 `snake_case.md`；新日期采用 `YYYY-MM-DD`。既有 JSON 中的生产日期、批次 stamp、哈希来源路径保留原值，不为改名而重写历史证据。批次验证文件只说明当次检查，不自动代表最新版本。

## 更新顺序

1. 在总表维护角色名、招牌技能、动作需求与策划说明。
2. 使用 sprite-forge 生成并发布正式素材；从正式图录同步总表与动画明细。
3. 使用既有 register_sprite.py 登记角色时，保留稳定 ID 与策划文字；不要将每个 PNG 文件名塞回总表。
4. 若新增角色行，必须扩展原生表格与统计公式范围，并同步动画明细。资源目录变化按仓库素材规范验证。

批次历史见 [98–113](records/98-113/README.md)、[114–128](records/114-128/README.md)。来源、当前与历史文件的判定见 [制作资料索引](concepts/README.md)。

## 在 Godot 中使用

正式 PNG 位于 `assets/sprites/`，Godot 定义位于 `assets/animations/characters/`。完整目录读取 `gallery_catalog.json`；`catalog.json` 保留早期图集兼容用途，不代表当前全部资源。

将角色的 `animated_sprite.tscn` 拖入场景即可播放，或将 `sprite_frames.tres` 赋给 AnimatedSprite2D。角色场景已包含对应精度的显示缩放；不要为了统一画布尺寸改写源帧和锚点。

打开 `scenes/dev/previews/sprite_animation_preview.tscn` 按 F6，可独立选择角色、动作、镜像、缩放、暂停与倍速。资源发布和检查见 [处理工具](../../../tools/sprite_cleanup/README.md)，当前数量与颜色来源见 [美术资料首页](../README.md)。旧横向图集生成器用于兼容流程，不能覆盖当前 HD 正式资源。
