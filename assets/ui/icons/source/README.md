# 原始图标

45 枚原始 SVG 图标，透明背景、24 × 24 逻辑像素，采用墨色轮廓、旧金高光、朱红重点与铁青金属色。`manifest.json` 保存图标 ID 与中文名称。

游戏中的静态状态引用本目录的 SVG；悬停动画的首尾也复用原图，保证复位时外观一致。源图可用矢量编辑器编辑，也可从 `tools/icons/generate_samurai_icons.py` 重建。

```sh
python3 tools/icons/generate_samurai_icons.py
```

PNG 动画图片放在同级 `../frames/`，Godot 动画资源放在 `assets/animations/icons/`。
