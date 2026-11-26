# 项目字体

[字体规范](../../docs/UI/typography.md) · [设计理念与视觉规范](../../docs/UI/design-principles.md)

游戏 UI 采用「专用数字/拉丁双轨 + 中文双字族回退」搭配，六个语义字号仍为 12 / 14 / 15 / 16 / 18 / 24，保留所有 profile UID 且零侵入业务代码：

- **仪式 / 标题组（`display` / `heading` / `section`）**：**Crimson Pro**（580 字重，开启 `lnum=1` 齐线 + `tnum=1` 等宽数字）负责阿拉伯数字、符号与单位，中文回退至 **Noto Serif SC**（550 字重），呈现古籍雕版与木版账簿笔意。
- **高频 / 正文组（`body` / `action` / `caption`）**：**IBM Plex Sans**（480 字重，开启 `tnum=1` 等宽数字）负责高频数字、时钟与紧凑读数，中文回退至 **Noto Sans SC**（450 字重），兼顾 11–14px 锐利度与零抖动对齐。

目录组成：
- `numerals/CrimsonPro-VF.ttf` 与 `numerals/IBMPlexSans-VF.ttf`：官方 SIL OFL 可变字体原始文件，由 `numerals/source.json` 固定来源与 SHA256，附 `OFL-*.txt` 许可证。
- `noto/NotoSansSC-VF.ttf` 与 `noto/NotoSerifSC-VF.ttf`：官方 Noto CJK 可变字体原始文件（SIL OFL），分别由 `source.json` 与 `source_serif.json` 固定来源与 SHA256。
- `plaque/MaShanZheng-Regular.ttf`：建筑匾额专用毛笔楷书字体（SIL OFL 1.1 授权，`source.json` 固定来源与 SHA256），仅用于场景内实体木匾（如居所横梁「壹楼·大堂」），不介入六大 UI 正文字体 profile；运行封装为 `runtime/plaque_calligraphy.res`，变体配置为 `profiles/plaque.tres`（回退 `noto_serif_sc.res` 承接中圆点等标点），可通过 `Godot --headless --path . --script tools/fonts/build_plaque_font.gd` 重建。
- `runtime/*.res` 与 `runtime/noto_*_sc_*.tres`：封装完整字体字节与带真实字重轴的中文回退变体，首次启动或导出不依赖导入缓存和本机字体。
- `profiles/*.tres`：六个语义角色的外观入口，保留原有 Godot UID。

重建当前游戏字体：

```sh
Godot --headless --path . --script tools/fonts/build_readable_ui.gd
```

此生成器同步更新六个 profile 与中文回退封装，保留身份。字体规范与接入见 [字体规范](../../docs/UI/typography.md)。美术编辑器仍使用独立的系统默认字体。
