# 武士旅团 UI 图标

45 枚项目原创 SVG 图标。透明背景、24 × 24 逻辑像素；采用太刀、兜甲、阵旗、鸟居、御守、卷轴等意象，统一墨色轮廓、旧金高光、朱红重点和铁青金属色。与现有像素角色及纸色图鉴搭配，同时支持深色管理页。

- 源素材：本目录的独立 SVG；`manifest.json` 对应语义名称。
- 生成源：`tools/generate_samurai_icons.py`。在仓库根目录执行 `python3 tools/generate_samurai_icons.py` 可重建 SVG 与清单，不依赖外部包。
- 运行时：`scripts/views/ui_theme.gd` 的 `ICONS` / `icon()` / `button_icon()`。固定控件直接在 `.tscn` 引用 SVG，Godot Inspector 可编辑。
- 标准文字按钮图标宽 20，资源及紧凑入口使用 16–18；保留原有文字说明。只有帮助、关闭及翻页使用带提示的纯图标按钮。
- 状态：招募 / 修习 / 未解锁分别显示阵旗 / 向上箭头 / 锁；暂停 / 继续切换图标。
- 预览：`docs/UI/samurai-icons-preview.png`。使用 Godot 执行 `--path . --script tools/preview_samurai_icons.gd` 可重新渲染预览。

本套沿用项目原有的可编辑图标体系，由矢量绘图脚本生成，未使用生成式图像模型。旧 `assets/ui/skin/icon_*.tres` 保留作为历史资源，当前游戏界面已改为引用这套图标。

悬停动画已扩展为 45 枚逐个语义绘制的动作；帧图集、动作说明和重建方法见 [图标动画](../../animation/icons/README.md)。
