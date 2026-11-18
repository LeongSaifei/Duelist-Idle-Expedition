# 素材归档

[`retired_familiars_20261111/`](retired_familiars_20261111/README.md)保存已从游戏及图鉴移除的全部灵宠动画：28位灵宠、14套特效、228组动画，以及运行帧、制作输入、导入身份、旧图录和素材表快照。当前素材表保留原编号并标记归档。

`references/godot_autobattler_reference-main/` 保存完整的外部参考工程及其许可证。它有自己的 `project.godot`，需要单独导入，不能作为主游戏的素材目录扫描。

`docs/` 保留历史评审、素材制作记录和旧文档索引；当前使用入口在根目录 README，成员对接仍在 `docs/INTERFACES.md`。

旧 PvE 与圆形战斗核心的交接、验收和规划记录保存在 `docs/pve-legacy/`；恢复的开发场景位于仓库 `scenes/tools/`，启动入口见根目录 README。

`character_assets_20261026/` 保存目录整理前的文件，归档时按 SHA-256 校验原样保留。

- `source/sprites/`：原 `assets/sprites/`，含原图、导入配置及原有表格。
- `source/animations/characters/`：原制作版动画资源与导出记录。
- `versions/samurai_dark_v1/`：第一版像素清理结果。
- `versions/samurai_hd_v2/`：C 方案高清素材，尚未统一调色。
- `versions/samurai_tone_v3/`：统一调色及锐化后的版本，作为此次正式发布来源。
- `archive_manifest.json`：9,212 个素材及制作文件的校验值，不包含 Finder 自动生成的 `.DS_Store`。

归档根目录包含 `.gdignore`，且已排除在导出配置之外；游戏不引用此目录。历史 JSON/TSCN 内的旧 URI 原样保留作追溯，不应直接拖入游戏。当前 PNG 统一在 `assets/sprites/`，当前动画统一在 `assets/animations/characters/`。

后续重建的中间文件写入 `.tools/sprite_cleanup/work/versions/`，不会改写这些历史快照。

`character_revisions/shadowblade_simple_20261111/` 保存37号人类影刃及残影被替换前的48个正式文件、清单、素材表和制作输入。[新版制作记录](../docs/animation/sprite/concepts/ShadowBlade/simple_pixel_20261111/README.md)对应60张简约像素PNG；96号同名灵猫没有改动。

`.DS_Store` 是 macOS 的文件夹显示配置，不属于素材，也不保证内容固定。归档清单和版本管理必须排除它；验证器会拒绝包含此文件的清单。不要通过更新素材哈希来修复系统元数据造成的校验失败。

归档保存独立文件，不使用指向工作目录的符号链接。原角色表格链接已固化为内容哈希一致的 XLSX 快照；`verify_current.py --archive` 同时检查文件完整性和链接依赖，确保其他机器可以验证。

## 旧场景

[`legacy_scenes/`](legacy_scenes/README.md) 保留三个缺少脚本依赖的旧战斗工具场景，附原路径、UID 和哈希记录。
