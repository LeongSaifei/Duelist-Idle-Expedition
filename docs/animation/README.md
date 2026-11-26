# 动画与美术资料

[文档首页](../README.md)。统计核对：2026-11-11。新增、移动素材前先读 [素材整理规范](../ASSET_ORGANIZATION.md)。

| 查找内容 | 入口 |
| --- | --- |
| 角色策划、技能与实际交付状态 | [角色素材表](sprite/sprite_list.xlsx) |
| 角色资料结构与维护方式 | [角色资料说明](sprite/README.md) |
| 角色生产记录与母图 | [制作资料索引](sprite/concepts/README.md) |
| 人类简约像素重绘与旧版归档 | [31位人类交付索引](sprite/HUMAN_PIXEL_REVISION.md) |
| 魔物简约像素重绘与旧版归档 | [41只魔物交付索引](sprite/MONSTER_PIXEL_REVISION.md) |
| 最近两批交付 | [98–113](sprite/records/98-113/README.md)、[114–128](sprite/records/114-128/README.md) |
| 旧版表格预览与脑图 | [历史参考](sprite/reference/README.md) |
| UI 角色插画封面与来源 | [卡片素材](../../assets/ui/cards/README.md) |
| 背景设计资料 | [背景资料](background/README.md) |
| 素材制作与导出 | [sprite-forge](../../.agents/skills/sprite-forge/SKILL.md)、[处理工具](../../tools/sprite_cleanup/README.md) |

## 当前资源范围

正式图录包含 **100 个角色、86 套附属效果、186 套资源、732 个动作**；角色素材目录包含 **3,838 张 PNG**。PNG 文件数与动画帧数不同：旧图集一张 PNG 可以包含多帧，多个动作也可能共享图片。

灵宠类别已从游戏与图鉴移除，28位灵宠、14套特效、228组动画、336张正式PNG及制作输入完整保存在[灵宠归档](../../archive/retired_familiars_20261111/README.md)。素材表保留全部128个稳定编号和历史动作明细；灵宠标为已归档，表内合计包含历史资源，不等于当前游戏资源数量。

实际路径、动作、FPS、循环及像素密度以 [正式图录](../../assets/animations/characters/gallery_catalog.json)、[逐帧清单](../../assets/animations/characters/asset_manifest.json) 和 SpriteFrames 为准。表格中的技能与机制描述是策划要求，不能作为战斗逻辑已实现的证明。后续41只魔物及43套所属特效已完成简约像素重绘并接入，共1,978张PNG；齿轮潜伏（GearProwler）的旧柔光版本已归档。

37号人类影刃及残影已单独补做为60张简约像素PNG，补齐奔跑；[制作与预览](sprite/concepts/ShadowBlade/simple_pixel_20261111/README.md)。96号同名灵猫现随灵宠类别归档。

运行图片放 `assets/sprites/`，Godot 动画放 `assets/animations/characters/`。此目录保存设计与制作资料，不作为新的运行素材根目录。旧角色精度为 1，后期独立帧通常为 2；透明画布不等于角色净高，不在整理资料时统一缩放或改锚点。

## 历史资料的含义

`sprite/records/` 是批次快照；`sprite/reference/` 是旧设计预览；[更早的制作记录](../../archive/docs/animation) 与 [素材归档](../../archive/README.md) 只描述当时版本。不要用旧截图、配额失败或 pending 文件覆盖当前交付状态。

高清母图保留在 `sprite/concepts/` 的既有目录并由 Git 忽略；Git 中的生产元数据并不保证另一台机器拥有母图。整理不移动这些母图及其相对路径。

## 颜色处理（2026-10-30）

2026-10-30曾将素材表序号39–128中的89个角色及所属特效恢复为1,575张滤镜前HD PNG；序号96的灵猫影刃原本未经过滤镜，12张旧图集保持原样。该段为历史记录，后续重绘已替换其中部分资源。当前简约像素版本继续采用C方案原色与二倍精度，不添加后期调色、柔光、Bloom或锐化；当前数量与颜色来源读取asset_manifest.json。
