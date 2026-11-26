# 应用图标与 macOS 菜单栏标志

[图标目录指南](../../README.md) · [启动与导出](../../../../../docs/development/getting-started.md)

当前图标为简约的山脊与风：雾白底、墨青主形与浅鼠尾草色折面，几条舒展曲线构成山峰与刀光的动势。通过轮廓与留白建立辨识度，不添加文字、金边、日轮或复杂纹理。

## 正式资源

| 文件 | 用途 |
| --- | --- |
| `expedition-guild.svg` | 可编辑的正式矢量源图，1024×1024 画布，圆角主体外透明留白 |
| `expedition-guild.png` | 1024×1024 项目图标 |
| `expedition-guild.icns` | macOS 原生图标；16/32/128/256/512 逻辑像素，分别含 1× 与 2×，最大 1024 |
| `expedition-guild.ico` | Windows 图标；16/24/32/48/64/128/256 像素 RGBA 条目 |
| `prompts.json` | 内置 ImageGen 的探索提示词、来源标识与最终矢量实现说明 |
| `manifest.json` | 正式文件用途、规格与 SHA-256 |
| `menu_bar.svg` | 菜单栏专用简化轮廓标志 |

方向通过内置 ImageGen 探索，正式版本以原生 SVG 实现；生成概念图保留在本地 `.local/artifacts/application-icon-minimal/concept.png`。各尺寸直接从矢量曲线栅格化，不使用概念图的透明边缘。`project.godot` 引用正式 PNG 与 ICNS；macOS / Windows 导出预设分别引用 ICNS / ICO。

## 重建与维护

从仓库根目录执行，`Godot` 替换为本机引擎路径：

```sh
Godot --headless --path . --script tools/icons/generate_application_icons.gd
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tests/ui/test_macos_desktop.gd -- --smoke-test
```

生成器从 SVG 创建正式 PNG、ICO 和 `.local/artifacts/application.iconset/`。macOS 额外调用 `/usr/bin/iconutil` 生成 ICNS；其他系统保留已提交的 ICNS，修改后在 Mac 上更新并一同提交。源图变化后更新 manifest 哈希与来源说明，保留现有 `.import` 身份。

菜单栏使用独立轮廓标志。Godot StatusIndicator 没有 NSImage template 属性，现有图标通过深色主体与浅色描边兼顾背景，不加入游戏按钮动画清单。

## 历史版本

- [漆面金边方案](../../../../../archive/application_icon_lacquer_20261031/README.md)：包含被替换的母图、原始提示词、PNG、ICNS、ICO 与导入身份，哈希未变。
- [早期山峰与剑图标](../../../../../archive/application_icons_20261031/README.md)：原始 SVG、PNG、ICNS 与导入身份。

归档由 `archive/.gdignore` 隔离，不作为当前应用依赖。应用导出见 [启动与导出](../../../../../docs/development/getting-started.md)，素材维护遵循 [素材规范](../../../../../docs/ASSET_ORGANIZATION.md)。
