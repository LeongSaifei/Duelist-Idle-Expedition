# 营地风格的远征细节

使用内置 image_gen 分别生成六张透明物件，参考现有营地兵舍、本阵Lv.11和枫树，保留细线轮廓与原有材料色彩。完整提示词和参考路径在 [prompts.json](prompts.json)，同一文件还保留本轮15张地标的生成记录。

| 原图 | 场景用途 |
| --- | --- |
| [reed_clump.png](reed_clump.png) | 溪岸芦苇与草梢 |
| [moss_boulders.png](moss_boulders.png) | 路边苔石、建筑基础接缝 |
| [road_shrine.png](road_shrine.png) | 小路旁的旧祠龛 |
| [rope_fence.png](rope_fence.png) | 路旁木桩与绳栏 |
| [supply_stack.png](supply_stack.png) | 营寨、补给站的木箱和麻袋 |
| [flower_bank.png](flower_bank.png) | 前景花草、脚边遮挡 |
| [creek_detail.png](creek_detail.png) | 重新细化的溪岸石块、芦苇与水面，提示词见 [creek_detail.prompt.json](creek_detail.prompt.json) |

```sh
uv run --with pillow python tools/icons/build_expedition_landmarks.py
uv run --with pillow python tools/backgrounds/build_expedition_roadside.py
python3 tools/check_asset_layout.py
```

运行图集在 `assets/backgrounds/frames/expedition/roadside/`，每格128×128，脚底 (64,116)；登记在 `assets/backgrounds/metadata/expedition/roadside.json`。编译保留原图色彩，近邻采样、二值透明，并输出法线。云按原有原图重新编译为720×96，溪流使用本轮的新图编译为768×224，保留细节与色彩。

当前远景和岩土使用配套的[三组地貌](../biomes/README.md)。中景与前景保留营地枫树、巨石和石塔动画，按原帧序和时长在远征时钟上取帧；减少动态不会修改营地主界面的播放状态。低饱和度调色仅在远征材质中应用。花丛、粉色树、重复小祠龛和绳栏已从当前组合中移除，原素材仍保留。
