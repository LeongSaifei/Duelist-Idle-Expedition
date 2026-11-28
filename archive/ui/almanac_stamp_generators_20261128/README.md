# 岁时印章生成脚本归档

这里保存 2026-11-28 导出前的岁时印章绘制源码。节气专用脚本与 UID 按原相对路径归档。历书和岁时卷两个混合脚本保存的是导出时的副本，原运行文件继续提供景窗、曲线和动效。

复刻导出时，在临时检出中将本目录的 `scripts/views/` 文件按原路径放回，复制 `export_stamps.gd` 到临时检出的 `.local/`，导入项目后从该检出运行：

```sh
Godot --headless --path . --script .local/export_stamps.gd -- .local/stamp-export
```

输出为 `stamps.png`、`stamps.tres` 与用于像素比对的 `pixels.json`。正式纹理见 [岁时印章素材包](../../../assets/ui/icons/source/almanac/README.md)。
