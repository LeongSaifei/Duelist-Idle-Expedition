# Humans 角色插画封面

[素材规范](../../../docs/ASSET_ORGANIZATION.md) · [旅团整备与卡片表现](../../../docs/UI/roster-preparation.md)

本目录保存名录与上阵卡片使用的插画；中间舞台继续播放原来的像素动画，两套图片各自独立。

## 目录与来源

| 路径 | 内容 |
| --- | --- |
| `humans/*.png` | 当前 50 个 Humans 本体角色各一张正式插画，使用稳定文件名 |
| `humans/*.png.import` | Godot 导入身份与设置；运行纹理长边限制为 512，原始 PNG 保留 |
| `humans/manifest.json` | 角色完整 ID、动画资源、图片名、生成来源标识、参考图坐标和 SHA-256 |
| `humans/prompts.json` | 50 张插画的完整提示词 |
| `reference/human_pixel_identity.jpg` | 标注了角色 ID 的像素角色参考拼图 |

插画于 2026-10-31 使用内置 ImageGen 逐角色生成，身份参考来自正式像素素材。统一风格为手绘水粉、细纸纹、成熟比例、清晰半身构图、羊皮纸氛围、克制的象牙色光与青色阴影。图片不包含文字、边框或 UI；卡槽式构图仅借鉴收集卡片的呈现方式，没有使用商业游戏原图。

ShadowBlade 另外校正为尖顶炭紫兜帽、遮面金眼、紫黑皮甲、青铜饰边与弯匕首，移除红色头带、飘带和腰带，保留同系列水粉质感。具体来源以清单和原始提示词为准。

## 更新封面

准备新角色身份参考：

```sh
Godot --path . --script tools/ui/prepare_human_card_references.gd
```

工具将参考与中间结果写入 `.local/artifacts/roster-redesign/`，不会覆盖正式插画。

替换或补充素材时：

1. 先检查正式图录 `assets/animations/characters/gallery_catalog.json` 和现有清单，用完整角色 ID 匹配，附属效果不作为新角色。
2. 选定插画后放入对应稳定文件名，保留已有 `.import` 身份，不改像素角色源图。
3. 同步清单中的来源、文件哈希与提示词；文件名需符合 `character_card.gd::set_cover()` 根据完整 ID 自动拼接的规则。
4. 重新导入并执行素材检查、自动检查与原生预览。

插画使用线性过滤；像素动画保留最近邻过滤与原有像素密度。视觉裁切由 `character_card_cover.gd` 处理，优先保留头部构图，不靠修改原图适配每个卡槽。

## 卡片材质与界面职责

`character_card.gd` 保持固定输入矩形，使用独立视觉纸面与软阴影。材质位于 `assets/ui/shaders/floating_card_stock.gdshader` 和 `floating_card_shadow.gdshader`；选中抬升、指针倾斜与减少动态效果由表现脚本控制，不画进 PNG。

名录布局、悬浮信息、即时拖放编队、动画右键菜单与共同比例尺统一说明在 [旅团整备](../../../docs/UI/roster-preparation.md)，避免在素材文档重复维护操作规则。

## 验证与预览

从仓库根目录执行，`Godot` 替换为本机引擎路径：

```sh
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . --script tools/ui/preview_roster_redesign.gd -- --smoke-test --drag-smoke
Godot --path . --script tools/ui/preview_floating_cards.gd -- --smoke-test
```

原生预览使用隔离存档；截图与动效检查输出位于 `.local/artifacts/roster-redesign/` 和 `.local/artifacts/floating-cards/`，不作为正式运行依赖。
