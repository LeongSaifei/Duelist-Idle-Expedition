# 图标图片素材

本目录只存放图标图片与其素材清单，按用途区分：

```text
assets/ui/icons/
├── source/    原始 SVG 图标、成就 PNG 及各自清单
└── frames/    PNG 动画帧图集及逐个动作清单
```

- `source/`：45 枚原始 SVG，游戏中的静态图标也直接引用这些文件；`manifest.json` 对应图标名称。
- `source/achievements/`：15 枚图片生成器绘制的简约日本武士像素图标，统一 32px 画布 / 24px 主体，原图、编译工具、提示词和哈希清单见 [成就素材说明](source/achievements/README.md)。
- `frames/`：45 张透明 PNG 帧图集，每张为 4 × 4 布局、每帧 24 × 24，共 720 帧；`manifest.json` 描述各自的动作和时长。
- `.import` 是图片对应的 Godot 导入配置，随图片保存在同一目录。
- Godot 的 `SpriteFrames` 动画资源单独位于 `assets/animations/icons/icon_animations.tres`，本目录不混放 `.tres` 动画资源。

原图生成源：`tools/icons/generate_samurai_icons.py`；逐个动作绘制源：`tools/icons/build_samurai_icon_animations.py`；PNG 编译工具：`tools/icons/rasterize_samurai_icon_animations.gd`。

动画素材说明见 [frames/README.md](frames/README.md)，Godot 动画资源说明见 [assets/animations/icons](../../animations/icons/README.md)。
