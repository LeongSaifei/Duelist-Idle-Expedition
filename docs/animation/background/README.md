<!-- doc-meta: kind=index status=active -->
# 背景设计资料

`reference/background_table.sketch` 为背景设计表源文件；`reference/background_table.png` 为对应历史预览。它们不作为正式背景资源清单。

草丛、花丛、苔石和落叶由[营地绘图代码](../../../scripts/views/camp/dock/camp_decoration_art.gd)生成八帧循环，逐节点响应风、雨雪和减少动态效果设置。战斗背景见[地图主题](../../battle/MAP_THEMES.md)，远征行军图与地图参数见[远征地图素材](../../../assets/expedition/map/)。

打开[背景动画预览](../../../scenes/dev/previews/background_animation_preview.tscn) 可逐项对照首帧与动画。使用 `-- --smoke-test` 可将连续八张实机截图保存到 `.local/artifacts/background-animation/`。

现役背景的验收命令也用于 GitHub Actions：

```sh
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --headless --path . --script tests/backgrounds/test_background_animations.gd
```

macOS 可将 `godot` 替换为 `/Applications/Godot.app/Contents/MacOS/Godot`。
首次先导入 Godot 工程。验证时使用隔离项目，图形检查输出保存在 `.local/artifacts/`。
