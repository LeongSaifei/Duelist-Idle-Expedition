# 日本武士像素风成就勋章

15 枚 PNG 分别由内置 `image_gen` 图片生成器绘制，按 `scripts/models/game_data.gd` 的成就 ID 命名。原图保留透明背景和生成分辨率，运行时最近邻缩放到成就册的 96×96 显示区域。

- `prompts.json`：每张图片实际使用的完整生成提示词。
- `manifest.json`：对应名称、文件名、尺寸、SHA-256 和生成方式。
- `*.png`：正式原图；外部透明区域属于素材的一部分，替换时保留 alpha。

重新绘制时，使用 `prompts.json` 中对应提示词调用内置 `image_gen`，检查主体与透明背景后替换同 ID 文件，同时更新 `manifest.json` 的尺寸与 SHA-256，再执行 Godot 导入和回归检查。新增成就时还要更新 `achievement_badge.gd` 的 `ARTWORK` 和 `DESIGNS`。

这批图片不加入通用 24px 图标的 `source/manifest.json` 或 `icon_animations.tres`。徽章的浮动、星芒与解锁光芒由 Godot 实时绘制；不需要把静态原图放到 `frames/` 或动画资源目录。

完整预览：

```sh
Godot --path . --script tools/preview_achievement_icons.gd
```

输出：`artifacts/achievement-medals.png`。预览过程不会读写玩家存档。
