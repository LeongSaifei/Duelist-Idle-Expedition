# 营地前景装饰

草丛、花丛、苔石和落叶各有一个目录。编号 PNG 与动画纹理 `animation.tres` 放在一起。营地场景直接加载动画纹理。

修改编号帧或播放参数后，更新 [播放清单](manifest.json)，再运行 Godot 的 `--headless --path . --script tools/backgrounds/generate_background_assets.gd`。加上 `-- --check` 可核对生成结果。[预览场景](../../../scenes/dev/previews/background_animation_preview.tscn) 并排显示首帧和循环动画。
