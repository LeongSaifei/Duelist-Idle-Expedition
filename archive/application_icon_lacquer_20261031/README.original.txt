# 正式应用图标与 macOS 菜单栏标志

应用图标以深青漆面、暖金刀锋、山岳和朱红日轮构成统一徽记，采用细颗粒与浅浮雕光影。图案没有文字；圆角主体外保留透明留白，供 Dock、Finder 和桌面应用使用。

## 正式资源

| 文件 | 用途 |
| --- | --- |
| `expedition-guild-master.png` | ImageGen 生成并清理透明边缘的 RGBA 母图，原始像素保留 |
| `expedition-guild.png` | 1024×1024 项目图标，Godot 从母图等比缩小 |
| `expedition-guild.icns` | macOS 原生多分辨率图标；16/32/128/256/512 逻辑像素，各含 1× 与 2×，最大 1024 |
| `expedition-guild.ico` | Windows 原生图标；16/24/32/48/64/128/256 像素的 PNG 编码 RGBA 条目 |
| `prompts.json` | 初次绘图与透明边缘清理的完整提示词、工具与来源标识 |
| `manifest.json` | 正式文件用途、尺寸规格及 SHA-256 |
| `menu_bar.svg` | 菜单栏专用山峰与剑的简化透明轮廓，适合小尺寸；不使用复杂应用插画替代 |

图像通过内置 ImageGen 生成，导出工具只执行分辨率转换与容器打包，不重绘母图。`project.godot` 使用正式 PNG 与 ICNS；macOS / Windows 导出预设分别使用 ICNS / ICO。

## 重建与维护

从仓库根目录执行，`Godot` 替换为本机引擎路径：

```sh
Godot --headless --path . --script tools/icons/generate_application_icons.gd
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tests/ui/test_macos_desktop.gd -- --smoke-test
```

生成器从母图创建正式 PNG、ICO 和 `.local/artifacts/application.iconset/`。macOS 额外调用 `/usr/bin/iconutil` 生成 ICNS；其他系统保留已提交的 ICNS，在 Mac 上更新后一起提交。母图变化后同步更新来源提示词与 manifest 哈希，保留现有 `.import` 身份。

菜单栏使用独立轮廓标志：Godot StatusIndicator 不提供 NSImage template 属性，现有标志通过深色主体与浅色描边兼顾背景。它不加入游戏按钮动画清单。

原先的 `app.svg`、`app.png`、`app.icns` 与导入身份已完整保留在 [旧图标归档](../../../../../archive/application_icons_20261031/README.md)，内容哈希未变。当前应用不再引用旧路径。

应用导出和签名方式见 [启动与导出](../../../../../docs/development/getting-started.md)，新增或移动素材遵循 [素材规范](../../../../../docs/ASSET_ORGANIZATION.md)。
