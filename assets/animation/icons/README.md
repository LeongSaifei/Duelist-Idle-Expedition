# 45 枚武士图标的专属动画

每枚图标按语义单独绘制 16 帧，共 720 帧，透明背景、原生 24 × 24。不是统一旋转或晃动整颗按钮：旗面、火焰、眼睛、调节钮、锻锤、卷页、门扉等部件使用各自的动作。

完整动作名称、时长与图集文件见 `manifest.json`。例如太刀挥斩、金币翻转、锻锤敲击、御守摆动、鬼面眨眼、沙漏翻转。每次动作约 0.6–1.05 秒。

## 文件

- `*.png`：每枚图标一张 96 × 96 的 4 × 4 帧图集。
- `icon_animations.tres`：编辑器可检查的 SpriteFrames 资源，45 个独立的一次性动画。
- `manifest.json`：逐个动作说明与时长。
- `tools/build_samurai_icon_animations.py`：逐个动作的分层矢量绘制源。
- `tools/rasterize_samurai_icon_animations.gd`：Godot SVG 栅格化与透明图集编译。

```sh
python3 tools/build_samurai_icon_animations.py
Godot --headless --path . --script tools/rasterize_samurai_icon_animations.gd
Godot --headless --path . --editor --import --quit
```

图集不生成 Mipmap，不对整张图集扩散透明边缘颜色，以免相邻帧串色。运行时将单帧裁为共享的小纹理，再分别修复其透明边缘。首尾帧直接复用原有 SVG 纹理，避免静态/动态切换时轮廓改变。

## 游戏中的播放

`icon_animation_player.gd` 为每个按钮或图标控件建立独立的暂停/播放状态，帧纹理只缓存一份。同类图标不会因为悬停了其中一个而一起播放。

- 鼠标悬停或键盘聚焦播放一次，停留不无限循环；点击可以重播。
- 鼠标离开、控件隐藏、禁用、关闭窗口或开启「减少动态效果」时恢复原静态图。
- 状态改变后会切换对应动画，例如暂停/继续、招募/修习/锁定；数值未变的界面刷新不重启动作；资源实际增减时会触发对应资源动画。
- 覆盖原生按钮图标、搜索框放大镜、资源和属性图标，以及营地建筑的牌匾图标。
- 只动图标像素，文字、按钮布局、命中区域和建筑主体都不跟随缩放或位移。

动画图集：`docs/UI/icon-animations-preview.gif`。其中同时播放全部动作仅用于审阅，游戏内按实际悬停分别触发。

```sh
Godot --path . --script tools/preview_samurai_icon_animations.gd
python3 tools/encode_ui_motion.py --source artifacts/icon-motion-frames --out docs/UI/icon-animations-preview.gif
```

编码 GIF 需要 Pillow；游戏与图集编译不需要任何 Python 第三方包。动画资产与绘制源沿用本项目许可证。
