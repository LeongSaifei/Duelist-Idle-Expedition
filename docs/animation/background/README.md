# 背景设计资料

`reference/background_table.sketch` 为背景设计表源文件；`reference/background_table.png` 为对应历史预览。它们不作为正式背景资源清单。

正式图片在 [assets/backgrounds](../../../assets/backgrounds/)，Godot 背景动画在 [assets/animations/backgrounds](../../../assets/animations/backgrounds/)。制作工具见 [tools/backgrounds](../../../tools/backgrounds/)，目录规范见 [素材整理规范](../../ASSET_ORGANIZATION.md)。

## 横版示例与重建

打开 `scenes/dev/previews/background_side_scroller.tscn` 按 F6，运行独立 1280×720 横版场景：
6000 像素的山间参道、神社与竹林、宿场町，包含四层视差、地面碰撞和角色动画。
使用 A/D 或方向键行走、空格跳跃、R 回到起点、G 查看素材图鉴（Esc 关闭）。
场景是美术搭建与移动示例，未接入战斗和存档，也不更改主游戏入口或桌面窗口配置。

`assets/backgrounds/originals/` 的 18 张原始透明 PNG 已整理为 98 个独立素材：
远景 16、中景 42、前景 19、城镇 15、装饰 6。目录导航见 [背景素材说明](../../../assets/backgrounds/README.md)。

历史表格预览与可编辑 Sketch 原稿保留在本目录的 `reference/` 中。

- 将 `assets/animations/backgrounds/scenes/<分类>/*.tscn` 拖入场景即可摆放 Sprite2D；原点统一为物件底边中央。
- `static/` 保存原图的 AtlasTexture，`textures/` 保存引用动画帧图的 AnimatedTexture；静态和动画分开。
- 所有图片保存在 `assets/backgrounds/`，其中 `frames/` 是独立动画帧，`atlases/` 是完整动画图集。
- `assets/backgrounds/metadata/catalog.json` 记录名称、来源、切片区域、纹理和唯一场景路径。
- `assets/backgrounds/metadata/layout.json` 记录人工核对的分割区域。未使用规则网格，避免切断宽建筑；
  生成器只在各物件范围内按 Alpha 收紧区域，不改动原 PNG。部分剪影的原图顶部已截断，保留原样。

编辑示例场景中的 Far、Distant、Middle、Foreground 节点即可调整物件位置和视差。
背景物件默认只负责显示；示例的地面碰撞独立设置，建筑与树木不会自动成为障碍物。
添加新图集或修改分割范围后，重新生成资源（会覆盖生成的 `.tres` / `.tscn`）：

```sh
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd -- --check
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --path . scenes/dev/previews/background_side_scroller.tscn -- --smoke-test
```

macOS 可将 `godot` 替换为 `/Applications/Godot.app/Contents/MacOS/Godot`。
首次先导入 Godot 工程；图形自检截图保存在 `.local/artifacts/background-*.png`。
