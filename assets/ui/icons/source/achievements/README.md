# 简约武士像素风成就图标

[图标目录指南](../../README.md) · [成就系统](../../../../../docs/gameplay/ACHIEVEMENTS.md)

每枚图标只有一个主题符号，使用统一的像素网格与少量明暗色。没有勋章外框、背景场景和装饰纹样。

## 尺寸与风格约定

- 正式运行 PNG：统一 **96×96**，透明背景。
- 主体最长边：统一 **80 像素**，其余留白居中，四周至少 8 像素。
- 所有图标使用同一套 11 色色板；透明度仅为 0 或 1，保持清晰像素边缘。
- 成就绘马牌使用 48×48 逻辑显示区，按显示区完整取景并使用 `TEXTURE_FILTER_NEAREST` 近邻像素采样，保持与全站 UI 图标一致的锐利像素质感。
- 动效采用静置沉静、仅悬停轻抬与领奖短暂光芒，取消常驻逐帧重绘。

## 文件

- `*.png`：经过规范化的正式 96px 图标，名称对应成就 ID（覆盖全部 32 条公开成就与 18 条秘闻；秘闻未解锁时游戏内仍仅显示暗木 `?` 盲牌）。
- `originals/*.png`：独立生成的原图，保留原始文件与透明通道。
- `prompts.json`：当前 50 张图的完整生成提示词。
- `manifest.json`：运行尺寸、主体范围、色板及运行图 / 原图 SHA-256。

上一套复杂勋章原样保存在 `archive/achievement_art/ornate/`。

## 重新生成

先使用 `prompts.json` 中的提示词通过内置图片生成器生成对应原图，保存到 `originals/<成就ID>.png`，再运行：

```sh
Godot --headless --path . --script tools/icons/build_achievement_icons.gd
Godot --headless --path . --editor --import --quit
Godot --path . --script tools/icons/preview_achievement_icons.gd
```

编译工具先以最近邻缩放和统一色板处理原图，再根据实际不透明主体统一尺寸、居中到 96px 画布，更新清单。原图不会被修改。预览输出到 `.local/artifacts/achievement-icons-simple.png`，不会读写玩家存档。

仅检查单枚武士兜的编译效果：

```sh
Godot --headless --path . --script tools/icons/build_achievement_icons.gd -- --sample
```

这套图片不加入通用 24px SVG 图标清单或 `icon_animations.tres`；没有额外的动画帧图集。

编译器会清理量化后与主体断开的 1–3px 输出碎点，再归一化主体。原始生成 PNG 不变；清理前的运行图和清单保存在 `archive/ui/achievements/pre_refinement_20261108/`。
