# 远征横向地貌（10组）

十组配套地貌通过内置`image_gen`逐件生成，每组包含透明远景与实体岩土剖面；新增7组各有专用前景切片。前3组提示词见[prompts.json](prompts.json)，新增21张素材完整提示词见[expansion.prompts.json](expansion.prompts.json)。原图保留颜色与透明通道，运行材质统一做低饱和度分区调色。分组与美术说明见[regions.art.json](regions.art.json)。

| 分区 | 远景 | 岩土材质 |
| --- | --- | --- |
| 雾林 | `forest_vista.png`：疏林、苔岩、峡谷和溪瀑 | `forest_strata.png`：草沿、根系和土岩 |
| 高地 | `highland_vista.png`：层叠页岩、崖壁和峡谷 | `highland_strata.png`：碎石、页岩和裂隙 |
| 遗迹 | `ruins_vista.png`：残桥、石柱和雾谷 | `ruins_strata.png`：破损铺石、旧基座和自然岩层 |
| 苇沼 | `marsh_vista.png` | `marsh_strata.png`、`marsh_fringe.png` |
| 菌窟 | `fungal_cavern_vista.png` | `fungal_cavern_strata.png`、`fungal_cavern_fringe.png` |
| 晶窟 | `crystal_cavern_vista.png` | `crystal_cavern_strata.png`、`crystal_cavern_fringe.png` |
| 霜林 | `frostwood_vista.png` | `frostwood_strata.png`、`frostwood_fringe.png` |
| 雪岭 | `snow_peaks_vista.png` | `snow_peaks_strata.png`、`snow_peaks_fringe.png` |
| 玄岩 | `basalt_vista.png` | `basalt_strata.png`、`basalt_fringe.png` |
| 古垒 | `ashen_fort_vista.png` | `ashen_fort_strata.png`、`ashen_fort_fringe.png` |

运行图在 `assets/backgrounds/frames/expedition/biomes/`，远景与岩土均为768×384，使用近邻采样并配套生成法线。编译脚本为 `tools/backgrounds/build_expedition_biomes.py`；元数据在 `assets/backgrounds/metadata/expedition/biomes.json`。

2026-11-27 升级：十组远景、岩土剖面及 `sunlit_valley.png` 已改由 `tools/backgrounds/generate_pixel_expedition_biomes.py` 在 `384×192` 精细像素网格（2× 近邻放大至 `768×384`）上生成兵法沙盘等高像素版本，以统一全站暖和纸矿彩与像素建筑质感；升级前原图保留于 `archive/backgrounds/expedition_biomes_before_pixel_20261127/`，原有 `prompts.json` 与 `expansion.prompts.json` 作为历史制作来源保留。

地表网格跟随关卡脚底高度，纹理沿固定世界坐标展开。章节边界从关卡数据推导，在两侧各180逻辑像素内混合地表、天空、远景及物件调色；拖动不会重置地形或溪流位置。前3组复用营地原动画，后7组使用独立透明前景和像素Shader风摆；花丛、粉色树和重复神龛已从当前组合中移除。
