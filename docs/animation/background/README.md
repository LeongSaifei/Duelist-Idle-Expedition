# 背景设计资料

`reference/background_table.sketch` 为背景设计表源文件；`reference/background_table.png` 为对应历史预览。它们不作为正式背景资源清单。

正式图片在 [assets/backgrounds](../../../assets/backgrounds/)，Godot 背景动画在 [assets/animations/backgrounds](../../../assets/animations/backgrounds/)。制作工具见 [tools/backgrounds](../../../tools/backgrounds/)，目录规范见 [素材整理规范](../../ASSET_ORGANIZATION.md)。

## 预览与制作记录

打开 [背景动画预览](../../../scenes/dev/previews/background_animation_preview.tscn) 可查看现行素材。此前包含四层视差、地面碰撞和行走示例的横版场景已移至 历史场景。

早期透明图集的切片规格和生成步骤保存在制作记录。现行的运行帧、动画定义和元数据见[背景素材说明](../../../assets/backgrounds/README.md)。

历史表格预览与可编辑 Sketch 原稿保留在本目录的 `reference/` 中。

- 将 `assets/animations/backgrounds/scenes/<分类>/*.tscn` 拖入场景即可摆放 Sprite2D；原点统一为物件底边中央。
- `textures/` 保存运行时使用的 AnimatedTexture。
- 所有图片保存在 `assets/backgrounds/`，其中 `frames/` 是独立动画帧，`atlases/` 是完整动画图集。
- `assets/backgrounds/metadata/catalog.json` 记录名称、来源、切片区域、纹理和唯一场景路径。
- `assets/backgrounds/metadata/layout.json` 记录早期静态图集的人工分割区域。旧静态图集生成器依赖对应历史原图，复查旧版时应使用包含原图与布局的同一历史版本。

编辑示例场景中的 Far、Distant、Middle、Foreground 节点即可调整物件位置和视差。
背景物件默认只负责显示；示例的地面碰撞独立设置，建筑与树木不会自动成为障碍物。
现役背景的验收命令也用于 GitHub Actions：

```sh
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --headless --path . --script tests/backgrounds/test_background_animations.gd
```

macOS 可将 `godot` 替换为 `/Applications/Godot.app/Contents/MacOS/Godot`。
首次先导入 Godot 工程。验证时使用隔离项目，图形检查输出保存在 `.local/artifacts/`。
