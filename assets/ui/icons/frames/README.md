# 图标动画 PNG 帧图集

45 张透明 PNG，每张 96 × 96，由 4 × 4 个 24 × 24 动画帧组成。每枚图标有 16 帧，共 720 帧；`manifest.json` 保存各自独立的语义动作和时长，例如太刀挥斩、金币翻转、锻锤敲击、沙漏翻身、鬼面眨眼。

本目录只存放图片素材、导入配置和素材清单；Godot `SpriteFrames` 动画定义位于 `assets/animations/icons/icon_animations.tres`。

## 编辑和重建

```sh
python3 tools/icons/build_samurai_icon_animations.py
Godot --headless --path . --script tools/icons/rasterize_samurai_icon_animations.gd
Godot --headless --path . --editor --import --quit
```

逐个动作的分层绘制源为 `tools/icons/build_samurai_icon_animations.py`，原图位于 `../source/`。Godot 编译工具将绘制结果输出到本目录。图集关闭 Mipmap 与整图透明边缘扩散，避免相邻帧串色；运行时裁出单帧并共享纹理。

实际逐项预览：`docs/UI/icon-animations-preview.gif`。预览同时播放全部图标仅用于审阅，游戏内按实际悬停分别触发。

```sh
Godot --path . --script tools/icons/preview_samurai_icon_animations.gd
python3 tools/ui/encode_ui_motion.py --source .local/artifacts/icon-motion-frames --out docs/UI/icon-animations-preview.gif
```

编码 GIF 需要 Pillow；游戏与帧图集编译不需要 Python 第三方包。
