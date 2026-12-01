# scripts/views/ 开发守则（Codex 就近生效）

修改或新建本目录下任何视图脚本时，必须遵守以下由 `tools/check_engineering_standards.py` 强制校验的红线：

1. **禁止直接 `preload("res://scripts/models/...")`**：只读静态目录查询统一走 `GameCatalogView`（`scripts/contracts/game_catalog_view.gd`）或对应域契约。
2. **文案与排版唯一入口**：禁止直接写 `label.text = ...`（白名单可编辑输入框除外），统一用 `UI.set_copy()`；自绘与测宽统一用 `UI.Typography.*`；禁止直接 `preload` 字体文件。
3. **样式、补间与主题变体**：禁止新增 `StyleBoxFlat.new()`（改用 `UI.make_box()` / `UI.flat_box()`，原地修改前先 `.duplicate()`）；禁止新增裸 `create_tween()`（改用 `TweenSlots.restart_tween()` / `UIMotion`）；优先使用 `assets/ui/game_theme.tres` Type Variations（`VermilionStampLabel`、`WashiCaptionMuted`、`InkSectionTitle`、`WashiInkBodyLabel`、`WashiGoldValueLabel`）替代零散 `add_theme_*_override()`。
4. **节点引用与脚本体量**：禁止新增 4 层及以上 `$A/B/C/D+` 脆路径（先缓存父节点或用 `%UniqueName` / `SceneBindings`）；新建视图脚本不超过 `1,200` 行，绝不突破 `2,000` 行。
5. **缓存清理与 UID 配对**：凡定义 `static func clear_cache()` 必须在 `_static_init()` 注册到 `CacheRegistry.register(clear_cache)`；新建 `.gd` 必须运行 `Godot --headless --path . --import` 生成并提交 `.gd.uid`。
6. **音频与线程**：禁止 `.bus = &"Master"`（走 `AudioService.resolve_bus()`）；禁止裸 `Thread.new()`（走 `WorkerService`）；隐藏或关闭动效时用 `MotionGuard` 停掉 `_process`。
