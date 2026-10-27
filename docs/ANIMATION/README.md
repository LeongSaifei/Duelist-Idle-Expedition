# 美术资料索引

新增或移动素材前，先读 [素材整理规范](../ASSET_ORGANIZATION.md)。运行动画资源统一使用复数目录 `assets/animations/`。

## 当前角色资源

游戏读取 `assets/sprites/` 与 `assets/animations/characters/`。完整图录为 `gallery_catalog.json`，当前 96 个角色（人类 33、怪物 35、灵宠 28）、55 套所属效果、682 个动作、1,169 张 PNG。所属投射物/碰撞效果不作为角色卡片重复收录。

旧横向图集保持已有风格和精度；后期独立帧使用 C 方案二倍精度、固定调色与锐化。显示通过 pixel_density 还原逻辑体型，不把整张透明画布当作角色净高。处理参数和命令以 [素材处理工具](../../tools/sprite_cleanup/README.md) 为准。

- [当前素材目录](../../assets/sprites/README.md)
- [历史源素材与处理版本](../../archive/README.md)
- [角色清单及美术设计资料](sprite/)
- [背景清单及设计资料](background/)
- [角色制作技能](../../.agents/skills/sprite-forge/SKILL.md)

## 历史制作记录

`sprite/generated_*.md` 和 `sprite/regenerated_*.md` 保留各批次的生成约定、完成情况与制作来源。它们中的旧目录和原始数量只描述当时状态；当前路径、帧数、循环及精度应读取正式图录、SpriteFrames 和 `asset_manifest.json`。

`sprite/concepts/` 保存制作提示词、任务记录和可重现的处理脚本；高清母图 PNG 保留本地，不进入此次提交，也不在 Godot 中导入。归档保留过去已发布的小尺寸原图和处理版本，经过哈希检查；它不依赖这些高清制作母图即可供追溯。完整重建独立帧则需要另行准备对应母图。
