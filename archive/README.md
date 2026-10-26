# 素材归档

`character_assets_20261026/` 保存目录整理前的文件，归档时按 SHA-256 校验原样保留。

- `source/sprites/`：原 `assets/sprites/`，含原图、导入配置及原有表格。
- `source/animations/characters/`：原制作版动画资源与导出记录。
- `versions/samurai_dark_v1/`：第一版像素清理结果。
- `versions/samurai_hd_v2/`：C 方案高清素材，尚未统一调色。
- `versions/samurai_tone_v3/`：统一调色及锐化后的版本，作为此次正式发布来源。
- `archive_manifest.json`：9,224 个被移动文件的校验值。

归档根目录包含 `.gdignore`，且已排除在导出配置之外；游戏不引用此目录。历史 JSON/TSCN 内的旧 URI 原样保留作追溯，不应直接拖入游戏。当前 PNG 统一在 `assets/sprites/`，当前动画统一在 `assets/animations/characters/`。

后续重建的中间文件写入 `.tools/sprite_cleanup/work/versions/`，不会改写这些历史快照。

归档保存独立文件，不使用指向工作目录的符号链接。原角色表格链接已固化为内容哈希一致的 XLSX 快照；`verify_current.py --archive` 同时检查文件完整性和链接依赖，确保其他机器可以验证。
