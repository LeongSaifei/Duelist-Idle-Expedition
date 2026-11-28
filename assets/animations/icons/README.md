# Godot 图标动画资源

[图标目录指南](../../ui/icons/README.md) · [素材整理规范](../../../docs/ASSET_ORGANIZATION.md)

本目录仅存放 Godot 动画定义，不存放 PNG 或 SVG 图片素材。

`icon_animations.tres` 是包含 62 个独立单次动画的 `SpriteFrames` 资源，每个动画有 16 帧。它通过 `AtlasTexture` 引用 `assets/ui/icons/frames/<分类>/*.png`，名称和时长与该图片目录的 `manifest.json` 一致，运行时统一使用 `TEXTURE_FILTER_NEAREST` 近邻像素采样。

- 原始图片：`assets/ui/icons/source/`。
- 动画帧图集：`assets/ui/icons/frames/`。
- 动画资源生成工具：`tools/icons/build_samurai_icon_animations.py` 与 `tools/icons/compile_pixel_icons.gd`，会同时更新图片清单、导入配置和本目录的 `.tres`。
- 运行时：`scripts/views/shared/icon_animation_player.gd`，每个按钮独立播放、共用帧纹理。

支持悬停播放、点击重播、离开复位及减少动态效果；只移动图标像素，不改变文字、命中区域或营地建筑透明背景。

素材编译和预览命令见 [PNG 帧图集说明](../../ui/icons/frames/README.md)。

分类与新增步骤见 [图标目录指南](../../ui/icons/README.md)；动画库继续统一保存，各图通过分类后的图片路径引用，ID 和播放参数不变。
