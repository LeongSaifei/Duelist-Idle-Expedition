# 应用与 macOS 菜单栏图标

- `app.svg`：沿用 `assets/icon.svg` 的山峰与剑，增加 Dock 光学留白，1024×1024 画布；原资源与身份保留。
- `app.png`：源 SVG 导出的高清预览。
- `app.icns`：macOS 原生多分辨率图标，16—1024 像素，含 Retina 规格；供项目与导出预设共用。
- `menu_bar.svg`：菜单栏专用透明轮廓标志，44 像素供 Retina 缩放；深色主体加浅色描边兼顾明暗背景。Godot StatusIndicator 不提供 NSImage template 属性，因此不依赖系统自动反色。

在仓库根目录重建（Godot 渲染 SVG，macOS `iconutil` 打包）：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tools/icons/generate_application_icons.gd
python3 tools/check_asset_layout.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import --quit
```

中间 iconset 只输出到 `.local/artifacts/application.iconset/`。本目录是应用身份图标，不加入游戏按钮动画清单。

macOS 原生集成测试（使用隔离存档）：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . --script tests/ui/test_macos_desktop.gd -- --smoke-test
```

菜单接入说明：[Godot NativeMenu](https://docs.godotengine.org/en/4.7/classes/class_nativemenu.html)、[StatusIndicator](https://docs.godotengine.org/en/stable/classes/class_statusindicator.html)。
