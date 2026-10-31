# 动画与美术资料

[文档首页](../README.md)。统计核对：2026-10-31。新增、移动素材前先读 [素材整理规范](../ASSET_ORGANIZATION.md)。

| 查找内容 | 入口 |
| --- | --- |
| 角色策划、技能与实际交付状态 | [角色素材表](sprite/sprite_list.xlsx) |
| 角色资料结构与维护方式 | [角色资料说明](sprite/README.md) |
| 角色生产记录与母图 | [制作资料索引](sprite/concepts/README.md) |
| 最近两批交付 | [98–113](sprite/records/98-113/README.md)、[114–128](sprite/records/114-128/README.md) |
| 旧版表格预览与脑图 | [历史参考](sprite/reference/README.md) |
| UI 角色插画封面与来源 | [卡片素材](../../assets/ui/cards/README.md) |
| 背景设计资料 | [背景资料](background/README.md) |
| 素材制作与导出 | [sprite-forge](../../.agents/skills/sprite-forge/SKILL.md)、[处理工具](../../tools/sprite_cleanup/README.md) |

## 当前资源范围

正式图录包含 **128 个角色、100 套附属效果、228 套资源、925 个动作**；角色素材目录包含 **1,928 张 PNG**。PNG 文件数与动画帧数不同：旧图集一张 PNG 可以包含多帧，多个动作也可能共享图片。

实际路径、动作、FPS、循环及像素密度以 [正式图录](../../assets/animations/characters/gallery_catalog.json)、[逐帧清单](../../assets/animations/characters/asset_manifest.json) 和 SpriteFrames 为准。表格中的技能与机制描述是策划要求，不能作为战斗逻辑已实现的证明。GearProwler 已交付，但母图柔光边缘问题保留为待调整事项。

运行图片放 `assets/sprites/`，Godot 动画放 `assets/animations/characters/`。此目录保存设计与制作资料，不作为新的运行素材根目录。旧角色精度为 1，后期独立帧通常为 2；透明画布不等于角色净高，不在整理资料时统一缩放或改锚点。

## 历史资料的含义

`sprite/records/` 是批次快照；`sprite/reference/` 是旧设计预览；[更早的制作记录](../../archive/docs/animation) 与 [素材归档](../../archive/README.md) 只描述当时版本。不要用旧截图、配额失败或 pending 文件覆盖当前交付状态。

高清母图保留在 `sprite/concepts/` 的既有目录并由 Git 忽略；Git 中的生产元数据并不保证另一台机器拥有母图。整理不移动这些母图及其相对路径。

## 颜色处理（2026-10-30）

素材表序号 39–128 已撤销统一后期滤镜：89 个角色及所属特效恢复 1,575 张滤镜前 HD PNG；序号 96 的灵猫影刃原本未经过滤镜，12 张旧图集保持原样。保留 C 方案色板与二倍精度，画布、锚点、Alpha、帧序、FPS、时长及循环均不变。母图自带的颜色与光效不会因撤销后期滤镜而自动消失；GearProwler 的源图视觉偏差记录继续保留。批次记录是加滤镜时的历史快照，当前颜色来源读取 asset_manifest.json。
