<!-- doc-meta: kind=index status=active -->
# 动画与美术资料

[文档首页](../README.md) · [素材整理规范](../ASSET_ORGANIZATION.md)

| 查找内容 | 入口 |
| --- | --- |
| 角色正式名与分类 | [角色素材表](../../data/characters.json) |
| 角色资料结构与维护方式 | [角色资料说明](sprite/README.md) |
| 角色生产记录与母图 | [制作资料索引](sprite/concepts/README.md) |
| 人类简约像素重绘与旧版归档 | [31位人类交付索引](sprite/HUMAN_PIXEL_REVISION.md) |
| 魔物简约像素重绘与旧版归档 | [41只魔物交付索引](sprite/MONSTER_PIXEL_REVISION.md) |
| 背景设计资料 | [背景预览与验证](#背景预览与验证) |
| 素材制作与导出 | [sprite-forge](../../.agents/skills/sprite-forge/SKILL.md)、[处理工具](../../tools/sprite_cleanup/README.md) |

## 当前资源范围

[正式图录](../../assets/characters/gallery_catalog.json)记录角色与特效，[逐帧清单](../../assets/characters/asset_manifest.json)记录运行素材。图片和 Godot 动画都在 [角色素材目录](../../assets/characters/)。动作的播放速度与循环设置以对应的 SpriteFrames 为准。

已退役的 28 位灵宠及所属特效见[灵宠归档](../../archive/retired_familiars_20261111/README.md)。历史工作簿中的 128 个编号包含这些灵宠。

## 历史资料的含义

`sprite/records/` 是批次快照；`sprite/reference/` 是旧设计预览；[更早的制作记录](../../archive/docs/animation) 与 [素材归档](../../archive/README.md) 只描述当时版本。不要用旧截图、配额失败或 pending 文件覆盖当前交付状态。

高清母图保留在 `sprite/concepts/` 的既有目录并由 Git 忽略；Git 中的生产元数据并不保证另一台机器拥有母图。整理不移动这些母图及其相对路径。

## 颜色处理（2026-10-30）

2026-10-30曾将素材表序号39–128中的89个角色及所属特效恢复为1,575张滤镜前HD PNG；序号96的灵猫影刃原本未经过滤镜，12张旧图集保持原样。该段为历史记录，后续重绘已替换其中部分资源。当前简约像素版本继续采用C方案原色与二倍精度，不添加后期调色、柔光、Bloom或锐化；当前数量与颜色来源读取asset_manifest.json。

## 背景预览与验证

[营地绘图](../../scripts/views/camp/dock/camp_decoration_art.gd)生成草丛、花丛、苔石和落叶的八帧循环。风、雨雪和「减少动态效果」影响播放。可在[预览场景](../../scenes/dev/previews/background_animation_preview.tscn)逐项对照首帧与动画。远征地图另见[战斗地图主题](../battle/MAP_THEMES.md)和[地图素材](../../assets/expedition/map/)。

在已导入资源的隔离工程运行背景检查：

```sh
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --headless --path . --script tests/backgrounds/test_background_animations.gd
```

预览场景支持 `-- --smoke-test`，连续八帧截图写入 `.local/artifacts/background-animation/`。
