# 项目字体

游戏所用的字体随项目交付。界面用六个语义字号，具体用途见[字体规范](../../docs/UI/design-principles.md#字体)。

| 用途 | 英文和数字 | 中文 | 项目源文件 |
| --- | --- | --- | --- |
| 标题、分节、重要数值 | Crimson Pro | 方正FW筑紫A老明朝简D | [FZFWZhuZiAOldMinchoD.TTF](mincho/FZFWZhuZiAOldMinchoD.TTF) |
| 正文、按钮、辅助信息 | IBM Plex Sans | 霞鹜文楷 Regular | [LXGWWenKai-Regular.ttf](wenkai/LXGWWenKai-Regular.ttf) |
| 场景木匾 | 匡山楷书字形 | 字酷堂匡山楷书简 | [ZKTKuangSKSJW.TTF](plaque/ZKTKuangSKSJW.TTF) |

- 霞鹜文楷采用 [v1.530 官方原版](https://github.com/lxgw/LxgwWenKai/releases/tag/v1.530)，导出保留 [OFL 1.1](wenkai/OFL.txt)。
- 方正和字酷堂源文件来自本机安装。各字库目录的 `source.json` 记录来源和 SHA-256。
- `runtime/` 中的 `.res` 含完整字体字节，`profiles/` 保留六个角色和木匾入口。原有 Noto 资源补齐缺字。拉丁原文件与许可证位于 `numerals/`。

在工程根目录重建运行资源。

```sh
Godot --headless --path . --script tools/fonts/build_readable_ui.gd
Godot --headless --path . --script tools/fonts/build_plaque_font.gd
```
