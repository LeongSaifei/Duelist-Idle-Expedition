# 素材整理约定

新增、移动、重命名或重新生成素材之前，先阅读 [素材整理规范](docs/ASSET_ORGANIZATION.md)，并检查仓库现有目录与资源引用。

- 动画资源根目录必须是 `assets/animations/`（复数）；不要创建单数近似目录。
- 图标图片按用途放到 `assets/ui/icons/source/`（原图）和 `assets/ui/icons/frames/`（PNG 帧图集/序列帧），各自在下面按用途分类，并在 `source/catalog.json` 登记路径。不要重新增加 `icons/samurai/` 风格层。
- 图标 Godot 动画资源放到 `assets/animations/icons/`。PNG/SVG 图片不能混放在此目录；Theme、StyleBox、字体配置仍留在各自目录。
- 移动资源要同步更新生成器输出、运行引用、清单、测试和文档。保留 `.import` / `.uid` 身份，更新路径并重新导入；不要只移动现有图片而遗漏生成工具。
- 素材路径变化不得改变帧顺序、循环、速度、像素密度、锚点或透明背景。营地建筑保持透明，图标动画只作用于图标。
- 素材变更后执行 `python3 tools/check_asset_layout.py`；运行资源或路径变化还需完成 Godot 导入和相应回归测试，具体命令见规范。
