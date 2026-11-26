# 图标原图

按用途存放 SVG、生成 PNG、提示词和独立素材包。分类、清单结构与扩展步骤见 [图标目录与扩展指南](../README.md)。

- `catalog.json`：118 个登记 ID 的分类和路径，包括 62 枚通用 SVG、5 个成就分类、50 个远征地标与 1 张地标母版。
- `manifest.json`：相同 ID 的中文名称。
- 通用 SVG：`resources/`、`combat/`、`camp/`、`controls/`、`system/`、`expedition/`。
- 独立美术：`achievement_categories/`、`achievements/`、`application/`，远征地标 PNG 放在 `expedition/`。

通用 SVG 为透明 24×24 设计网格，以 2× 密度导入。对应的运行帧图集在 `../frames/` 下的同名分类；原图与动画首尾保持一致。
