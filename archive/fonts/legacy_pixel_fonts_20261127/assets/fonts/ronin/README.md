# Ronin UI · 原创数字与英文字体（历史资源）

> 历史字体资源：当前正式 UI 已统一迁移至随包打包的 **Noto Serif SC + Noto Sans SC** 双字族（见 [项目字体](../README.md) 与 [字体规范](../../../docs/UI/typography.md)）。本目录与对应 `.res` 封装作为历史资产保留，不再被当前 `profiles/*.tres` 引用。

早期为本游戏绘制的方正切角像素字体。提供 12、14、15、16、18、24 六个原生字号的 TrueType 文件，配合纸色、墨字、朱红的武士风界面。

- 覆盖全部可打印 ASCII：大小写字母、数字、空格与标点。
- 补充 `× ÷ − – — · …` 与全角 ASCII 别名，共 197 个 Unicode 码位，对应 102 个原创字形设计。
- `0–9` 默认等宽，适合资源余额、属性与倒计时；英文采用比例字宽。
- 零使用斜线，字母 O 使用空心轮廓；1、I、l 分别设计。小写保留独立 x-height、上伸部与下伸部。
- 每个字号先映射到整数像素网格再导出轮廓。使用抗锯齿关闭、Hinting None、子像素关闭、Oversampling 1。
- 中文不包含在这些字体内；旧版六个 `profiles/*.tres` 曾以 Ronin UI 为主字体并回退到对应字号的方正像素资源。

## 编辑与重建

`tools/fonts/build_ronin_latin.py` 中的 `PATTERNS` 是逐字绘制的点阵设计源，`SIZES` 定义六个字号的光学校正。`glyph-designs.json` 是可检查的导出副本。构建依赖 `fonttools`；游戏运行不需要 Python。

```sh
python3 tools/fonts/build_ronin_latin.py
Godot --headless --path . --script tools/ui/build_runtime_fonts.gd
Godot --path . --script tools/fonts/preview_ronin_font.gd
```

六个 `.ttf` 可独立安装和使用；`assets/fonts/runtime/ronin_ui_*.res` 为游戏封装相同 TTF 字节，使全新检出在字体导入缓存生成之前也能显示。字体与绘制源按本项目 MIT 许可证发布，见 `LICENSE.txt`。

对比样张：`docs/UI/ronin-latin-specimen.png`。
