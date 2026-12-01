<!-- doc-meta: kind=index status=active -->
# 角色素材资料

## 角色登记

[角色表](../../../data/characters.json) 保存正式名与职业或魔物族群。角色文件夹直接存放 PNG、动作帧、SpriteFrames 和场景。当前动作、帧数、FPS 与循环见[动画图录](../../../assets/characters/gallery_catalog.json)。旧编号、制作说明和表格留在[历史工作簿](../../../archive/characters/workbook_20261129/README.md)。

后期[人类像素重绘](HUMAN_PIXEL_REVISION.md)（31位人类角色及41套附属特效）与[魔物像素重绘](MONSTER_PIXEL_REVISION.md)（41只魔物及43套附属特效）均已接入；2026-11-27 进一步完成全部 74 位后期角色及 97 套附属特效向 `#1–#26` 对齐的**原生 1× 暗黑精炼像素与抗抖动重构**（详见 [pixel_1x_overhaul_progress.json](pixel_1x_overhaul_progress.json) 与归档 [pixel_1x_overhaul_20261127](../../../archive/character_revisions/pixel_1x_overhaul_20261127/README.md)），全仓 100 位现役角色统一为 `pixel_density = 1`，素材表已同步正式帧数及动作明细。

## 目录与命名

```text
sprite/
├── README.md
├── concepts/            # 稳定生产路径，角色及本地母图
├── records/
│   ├── 98-113/          # README、batch.json、preview.png、validation_日期.json
│   └── 114-128/
└── reference/           # 历史表格导出、脑图和 Sketch 源文件
```

新增说明使用 `README.md` 或用途明确的 `snake_case.md`；新日期采用 `YYYY-MM-DD`。既有 JSON 中的生产日期、批次 stamp、哈希来源路径保留原值，不为改名而重写历史证据。批次验证文件只说明当次检查，不自动代表最新版本。

## 更新顺序

1. 在角色表登记正式名和归属，人物使用 `job`，魔物使用 `family`。
2. 将角色图片、动画场景和附属特效发布至同一角色目录，再更新图录。
3. 运行 `python3 tools/check_characters.py`、Godot 导入与动画校验。

批次历史见 `98–113`、`114–128`。来源、当前与历史文件的判定见 [制作资料索引](concepts/README.md)。

## 在 Godot 中使用

正式 PNG 位于 `assets/characters/`，Godot 定义位于 `assets/characters/`。完整目录读取 `gallery_catalog.json`；`catalog.json` 保留早期图集兼容用途，不代表当前全部资源。

将角色的 `animated_sprite.tscn` 拖入场景即可播放，或将 `sprite_frames.tres` 赋给 AnimatedSprite2D。角色场景已包含对应精度的显示缩放；不要为了统一画布尺寸改写源帧和锚点。

打开 `scenes/dev/previews/sprite_animation_preview.tscn` 按 F6，可独立选择角色、动作、镜像、缩放、暂停与倍速。资源发布和检查见 [处理工具](../../../tools/sprite_cleanup/README.md)，当前数量与颜色来源见 [美术资料首页](../README.md)。旧横向图集生成器用于兼容流程，不能覆盖当前 HD 正式资源。
