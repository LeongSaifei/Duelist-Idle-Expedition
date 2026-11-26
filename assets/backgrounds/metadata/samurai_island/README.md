# 武士空岛 · 2.5D 完整场景参考

[背景素材目录](../../README.md) · [地图美术编辑器](../../../../docs/battle/MAP_ART_EDITOR.md)

本包依据用户的 Japanese Floating Island Arena 规格，以内置 imagegen 生成完整 RGBA 场景。1536×1024，透明背景；包括斜俯视木地板与白砂、自然溪流、木桥和瀑布、注连绳石柱、鸟居、枫松、石灯、断崖、古根和云雾。

- 运行图片：`assets/backgrounds/frames/samurai_island/arena.png`
- 原始母版：`assets/backgrounds/authoring/source/samurai_island/arena.png`
- 实际提示词：同目录 `prompt.json`
- Godot 场景：`scenes/dev/previews/samurai_floating_island.tscn`，F6 运行，空格暂停动态。
- 编辑器入口：地图美术编辑器顶部「2.5D 场景预览」。它打开独立预览窗口，不覆盖草稿。
- Shader：`assets/shaders/battle/samurai_spring.gdshader`。按原图青色水体估计细微水纹，按浅色半透明像素估计云雾漂移；保留外部透明度。灯光和主体阴影已绘在原图中，不是运行时几何投光。

当前是固定构图美术参考，不是模块化 tile 套件。提示词要求 8×8；图上的绘制接缝未作为严格 64 格几何边界验收。现有正俯视地图编辑与正式战斗逻辑尚未切换到该投影。正式接入需单独校准 8×8 地面投影、河流占格与碰撞，以及角色脚底、遮挡和点击逆变换，不能把整张图拉伸到原来的矩形格上。预览不根据插画自行推断可通行区域。

`manifest.json` 保存路径、尺寸和 PNG SHA-256。源图与运行图为同一份原始生成内容，不做人工抠图或非等比拉伸。原生渲染截图 `.local/artifacts/samurai-island-native.png`，日志 `.local/artifacts/samurai-island-*.log`。
