# 素材归档总录

本目录集中存放已停用、被新版替代或仅作历史溯源的素材、旧文档、旧场景与外部参考工程。归档根目录包含 `.gdignore`，且已排除在导出配置之外；正式游戏不引用此目录。历史 JSON / TSCN 内的旧 URI 原样保留作追溯，不应直接拖入游戏。

> **完整性约定**：
> - 归档保存独立文件，不使用指向工作目录的符号链接；`.DS_Store` 不得写入任何归档或校验清单。
> - `character_assets_20261026/` 与 `retired_familiars_20261111/` 受自动化哈希验证器保护（`python3 tools/sprite_cleanup/verify_current.py --archive`），禁止改动其内容；后续重建中间文件写入 `.tools/sprite_cleanup/work/versions/`。

## 1. 角色与灵宠归档

| 目录 | 说明 |
| --- | --- |
| `character_assets_20261026/` | 2026-10-26 目录整理前完整快照，含 `source/`（原 `assets/sprites/`、`source/animations/characters/`）、`versions/{samurai_dark_v1,samurai_hd_v2,samurai_tone_v3}/` 与 `archive_manifest.json`（9,212 个文件 SHA-256 校验，原角色表格已固化为独立 XLSX 快照） |
| [`retired_familiars_20261111/`](retired_familiars_20261111/README.md) | 已从游戏与图鉴移除的全部灵宠资产：28 位灵宠、14 套特效、228 组动画，以及运行帧、制作输入、导入身份、旧图录与素材表快照（1,345 个归档文件 SHA-256 校验） |
| `character_revisions/` | 单角色/批次像素重绘前的正式文件与制作输入备份：含 `chronomancer_20261109/`、`humans_simple_20261109/`、`monsters_simple_20261110/`（含 `INTEGRATED_2026-11-11.md`）、`poisoner_terminal_20261110/`、[`shadowblade_simple_20261111/`](character_revisions/shadowblade_simple_20261111/README.md)（37 号人类影刃及残影 48 个旧文件，[新版制作记录](../docs/animation/sprite/concepts/ShadowBlade/simple_pixel_20261111/README.md)）、`toxicologist_case_canonical_20261110/`、`toxicologist_path_repair_before_20261110/`、`windrunner_pixel_cleanup_20261110/`，以及 [`pixel_1x_overhaul_20261127/`](character_revisions/pixel_1x_overhaul_20261127/README.md)（2026-11-27 后期角色回归原生 1× 重绘前备份，含 SHA-256 清单） |

## 2. 界面、图标与字体归档

| 目录 | 说明 |
| --- | --- |
| [`ui/retired_expedition_shaders_and_prompts_20261128/`](ui/retired_expedition_shaders_and_prompts_20261128/README.md) | 2026-11-28 归档的 8 个全仓零引用远征残留文件：`assets/ui/shaders/expedition_{camp_scenery,prop,world_layer}.gdshader`（含 `.uid`）及旧版地标生图提示词 `landmarks.{camp,expansion}-prompts.json`，附 SHA-256 清单 |
| [`ui/legacy_styles_20261127/`](ui/legacy_styles_20261127/README.md) | 2026-11-27 归档的 68 个零引用旧界面样式资源：`assets/ui/dark/`（14）、早期程序烘培皮肤 `assets/ui/skin/`（48）、旧独立图鉴样式 `assets/ui/codex/{frame,theme}.tres`（2）及已被统一主题收编的 `assets/ui/samurai/{paper_18,utility_*}.tres`（4） |
| [`ui/legacy_doc_previews_20261127/`](ui/legacy_doc_previews_20261127/README.md) | 2026-11-27 归档的 20 个旧版 `docs/UI/` 界面预览截图/GIF 与失效 `.import` 文件（暗色/边框铆钉旧主题、旧像素字体与旧列表式界面历史记录） |
| [`fonts/legacy_pixel_fonts_20261127/`](fonts/legacy_pixel_fonts_20261127/README.md) | 2026-11-27 归档的 27 个停用像素字体资产：`assets/fonts/ronin/`（源 TTF、导入配置与字形设计）及 `assets/fonts/runtime/{fz_pixel,ronin_ui}_*.res`；现行 UI 字体仅使用 `assets/fonts/noto/` 与 `runtime/noto_{sans,serif}_sc.res` |
| [`achievement_art/ornate/`](achievement_art/ornate/README.md) | 早期复杂华丽版成就勋章原图、清单与哈希记录（已被 96px 简约和风像素成就图标替代） |
| `ui/achievements/pre_refinement_20261108/` | 2026-11-08 精修前的旧版成就图标备份 |
| `ui/cards/` | 角色插画卡片精修前备份：`pre_refinement_20261108/` 与 `pre_catalog_refinement_20261109/` |
| `ui/expedition_landmarks_before_camp_20261112/` | 2026-11-12 参考营地建筑重制前的远征地标备份（含 `hashes.json`、`landmarks*.json`） |
| [`ui/expedition_landmarks_illustrated/`](ui/expedition_landmarks_illustrated/README.md) | 早期插画版远征地标备份（含 `source_hashes.json`） |
| [`icons/expedition_landmarks_before_shogi_20261127/`](icons/expedition_landmarks_before_shogi_20261127/README.md) | 2026-11-27 升级为和风将棋木棋地标前的远征地标图集备份（含 SHA-256 清单） |
| `ui_icons/pre_redesign_20261111/` | 2026-11-11 全站图标重绘前的旧 UI 图标资源与工具脚本备份 |
| [`application_icon_lacquer_20261031/`](application_icon_lacquer_20261031/README.md) / [`application_icons_20261031/`](application_icons_20261031/README.md) | 2026-10-31 历史漆器版与早期版应用图标（`.icns` / `.ico` / `.png` / `.svg`）备份 |

## 3. 背景与场景归档

| 目录 | 说明 |
| --- | --- |
| [`backgrounds/legacy_sources_20261127/`](backgrounds/legacy_sources_20261127/README.md) | 2026-11-27 归档的 42 个早期背景源图：被透明 PNG 主图集取代的 `assets/backgrounds/originals/raw/`（18 组 JPEG + `.import`）与远征早期草图 `mountain_trail` / `mountain_valley` 及提示词 |
| `backgrounds/camp_levels/` | Lv.1–39 营地本阵多轮迭代备份：`pre_refinement_20261108/`、`pre_flat_front_20261110/`、`pre_flat_upgrades_20261110/`、`pre_gray_roofs_20261111/` |
| `backgrounds/shrine_board/first_pass/` | 正交战斗棋盘 `shrine_board` 初版材质备份 |
| [`legacy_scenes/`](legacy_scenes/README.md) | 三个缺少脚本依赖的旧战斗工具场景（`battle_lab.tscn`、`pve_editor.tscn`、`pve_tester.tscn`），附原路径、UID 与哈希记录 |

## 4. 历史文档与外部参考工程

| 目录 | 说明 |
| --- | --- |
| `docs/` | 历史文档归档：包含 [`legacy_docs_20261128/`](docs/legacy_docs_20261128/README.md)（2026-11-28 归档的 10 份已冻结/历史文档：`GROWTH_SYSTEM.md`、`BATTLE_CORE_API/V28/BUFFERING_ACCEPTANCE/METRICS/PROVENANCE`、`WALL_UNION_FIX.md`、`TARGETING_COMPARISON.md` 与 `releases/2026-10-27/28.md`，附 SHA-256 清单）、`previous-index.md`（旧文档索引）、`reviews/DESIGN_REVIEW_2026-10-23.md`（早期设计评审）、`ui/`（早期暗色管理界面 `dark-art-direction.md` 与 `ui-refinement-20261108.md` 阶段复查记录）、`animation/`（12 份历史角色批量生成记录）及 `pve-legacy/`（旧 PvE 与圆形战斗核心的交接、验收和规划记录；恢复的开发场景位于 `scenes/dev/battle/`）。当前文档入口在根目录 [README.md](../README.md)，成员对接见 [接口清单](../docs/INTERFACES.md) |
| `references/godot_autobattler_reference-main/` | 完整的外部自走棋参考工程及其许可证；它有独立的 `project.godot`，需要单独导入，不能作为主游戏素材目录扫描 |
