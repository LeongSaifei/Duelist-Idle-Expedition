# 项目字体

游戏 UI 统一使用 Noto Sans SC，中文、数字、英文共用同一字族。正文、按钮、辅助信息使用真实 450 字重；标题和属性数值使用真实 550 字重。六个语义字号仍为 12 / 14 / 15 / 16 / 18 / 24，不改变控件的语义角色。

- `noto/NotoSansSC-VF.ttf`：官方可变字体原始文件；`LICENSE.txt` 为 SIL OFL 授权，`source.json` 固定来源版本、文件路径与 SHA256。
- `runtime/noto_sans_sc.res`：封装完整字体字节，首次启动或导出不依赖导入缓存和本机已安装字体。
- `profiles/*.tres`：六个角色的字号外观和字重入口，保留原有 Godot UID。
- 当前六个 profile 仅引用 Noto，不设置旧像素字体回退。旧方正运行封装、`ronin/` 及其封装作为历史资源保留，不属于当前 UI 字体依赖；方正源 TTF 已移除。

重建当前游戏字体：

```sh
Godot --headless --path . --script tools/fonts/build_readable_ui.gd
```

此生成器同步更新六个 profile，保留身份。旧 `tools/ui/build_runtime_fonts.gd` 仍只负责历史 Ronin / 方正资源；它不会切换当前 profile。字体规范与接入见 [字体规范](../../docs/UI/typography.md)。美术编辑器仍使用独立的系统默认字体。
