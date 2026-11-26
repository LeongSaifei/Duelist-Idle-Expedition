# 停用像素字体资产归档（RoninUI 源字体与方正/Ronin 运行封装）

- **归档日期**：2026-11-27
- **文件数量**：27 个（共 4,719,552 字节，保留原仓库相对路径与 `.import` / `.uid` 身份文件）
- **归档原因**：UI 字体已全面切换为 Noto Serif SC + Noto Sans SC 双字族，六个 `assets/fonts/profiles/*.tres` 不再引用旧像素字体回退，且 `tests/ui/test_typography.gd` 强制断言无像素回退。原方正源 TTF 早前已移除，现将零运行引用的 `assets/fonts/ronin/` 与 `assets/fonts/runtime/{fz_pixel,ronin_ui}_*.res` 统一归档。
- **现行替代**：`assets/fonts/noto/NotoSansSC-VF.ttf`、`NotoSerifSC-VF.ttf`、`assets/fonts/runtime/noto_{sans,serif}_sc.res` 与 `assets/fonts/profiles/*.tres`（由 `tools/fonts/build_readable_ui.gd` 构建）。
- **完整性清单**：详见同目录 [`archive_manifest.json`](archive_manifest.json)（SHA-256，不含 `.DS_Store`）。
