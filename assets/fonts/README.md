# 默认字体

游戏使用 `ark-pixel-10px-monospaced-zh_hans.bdf`（Ark Pixel 10px Mono 简体版）。原字体版权和 SIL Open Font License 声明保留在 BDF 文件中。

Godot 的资源导入器不直接识别 BDF；`default_font.res` 通过 `FontFile.load_dynamic_font()` 读取原 BDF，再保存为压缩的原生字体资源。它保留原字形数据，关闭抗锯齿和子像素定位，允许按现有 UI 字号缩放。原字库缺失的汉字使用系统字体回退。

全局入口是 `project.godot` 中的 `gui/theme/custom_font`，公共主题 `assets/ui/game_theme.tres` 和运行时主题 `scripts/views/ui_theme.gd` 使用同一个字体资源。

替换或更新源字体后，在项目目录执行：

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script scripts/tools/build_default_font.gd
```
