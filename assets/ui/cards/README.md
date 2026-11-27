# 人物与怪物插画封面

[素材规范](../../../docs/ASSET_ORGANIZATION.md) · [旅团整备与卡片表现](../../../docs/UI/roster-preparation.md)

本目录保存名录与上阵卡片使用的插画；中间舞台继续播放原来的像素动画，两套图片各自独立。

## 目录与来源

| 路径 | 内容 |
| --- | --- |
| `monsters/*.png` | 异闻图鉴（魔物卷）的 50 张 3:4 独立封面，以正式怪物像素造型为参考，使用内置 ImageGen 绘制。背景统一为浅米色纸面，便于在画册小卡上辨认轮廓。 |
| `monsters/manifest.json` | 怪物完整 ID、角色参考、初绘提示词、统一的背景修改提示词及当前成图 SHA-256。 |
| `humans/*.png` | 当前 50 个 Humans 本体角色各一张正式插画，使用稳定文件名 |
| `humans/*.png.import` | Godot 导入身份与设置；运行纹理长边限制为 512，原始 PNG 保留 |
| `humans/manifest.json` | 角色完整 ID、动画资源、图片名、生成来源标识、参考图坐标和 SHA-256 |
| `humans/prompts.json` | 2026-10-31 初版 50 张插画的历史提示词 |
| `archive/sources/ui/cards/reference/human_pixel_identity.jpg` | 标注了角色 ID 的像素角色参考拼图（制作源已归档至 `archive/sources/`） |
| `archive/sources/ui/cards/authoring/source/gameplay_identity/` | 六位玩法成员的校正原图和提示词 |
| `archive/sources/ui/cards/authoring/source/catalog_identity/` | 其余 44 位角色的校正原图和提示词 |
| `archive/sources/ui/cards/reference/gameplay_identity/`、`catalog_identity/` | 校正时使用的独立正式精灵参考 |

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

名录布局、悬浮信息、即时拖放编队与共同比例尺统一说明在 [旅团整备](../../../docs/UI/roster-preparation.md)，图鉴画册墙与沉浸详情页见 [异闻图鉴](../../../docs/UI/codex-system-design.md) 与 [角色图鉴数据说明](../../../docs/UI/character-codex.md)，避免在素材文档重复维护操作规则。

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

## 六位玩法成员身份校正

2026-11-08 使用内置 image_gen，以原卡面和对应正式 idle 精灵为双参考，校正守卫、游侠、圣骑士、法师、刺客、统领六张插画。新生成原图在 `authoring/source/gameplay_identity/`，完整提示词在同目录 `prompts.json`，独立精灵参考在 `reference/gameplay_identity/`。清单逐角色记录源图、参考和哈希。

执行 `python3 tools/ui/compile_identity_cards.py`（需要 Pillow）可从新源图重建这六张正式 PNG，保持原画布尺寸及已有 `.import` 身份。旧封面和旧清单保存在 `archive/ui/cards/pre_refinement_20261108/`。

## 完整图录身份校正

2026-11-09 使用内置 image_gen 逐张重制其余 44 位角色的卡面，覆盖炼金、刺客、骑士、武僧、游侠、武士、术士七系谱。每张以旧卡面、对应正式精灵和已校正守卫卡面为参考，统一低饱和水粉、暖色纸纹、柔和日光和安静山景；分别保留职业服装、发型、面具和武器。此前六张正式 PNG 保持不变。

校正源图和逐角色完整提示词位于 `authoring/source/catalog_identity/`；对应精灵参考位于 `reference/catalog_identity/`。旧 44 张卡面与校正前清单保存在 `archive/ui/cards/pre_catalog_refinement_20261109/`。现在 50 张正式卡面均有可核对的校正来源；本次不新增玩法成员或解锁图录角色，不修改精灵帧、播放速度、像素密度或锚点。

以下命令在仓库根目录执行，Python 工具需要 Pillow：

```sh
Godot --headless --path . --script tools/ui/export_identity_references.gd
python3 tools/ui/compile_identity_cards.py --scope catalog
python3 tools/ui/check_card_catalog.py
Godot --path . --script tools/ui/preview_card_catalog.gd -- --smoke-test
```

编译器默认只重建此前六张；`--scope catalog` 只重建本次 44 张，`--scope all` 重建全部。输出保持原 1086×1448 画布与稳定路径，原图比例不合时采用等比裁切而非拉伸。图录检查核对 50 个身份映射、源图/参考/正式图哈希、尺寸和提示词完整性；原生预览使用实际卡片组件，按七系谱输出到 `.local/artifacts/card-catalog-20261109/native/`，不加载玩家存档。
