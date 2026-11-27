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

2026-11-28 精修：十组远景、和纸舆图下卷及 `sunlit_valley.png` 全面升级为 `tools/backgrounds/generate_pixel_expedition_biomes.py` 原生 **`768×384`** 全分辨率浮世绘青绿和纸像素绘制（像素密度提升 4×，彻底告别 `384×192` 拉伸锯齿与硬矩形云条），同步移除远景与下卷着色器的 `384×192` 半分辨率降采样及 20 级天色断层；旧版暗岩归档包已按设计基调统一决策清理。

地表网格跟随关卡脚底高度，纹理沿固定世界坐标展开。章节边界从关卡数据推导，在两侧各180逻辑像素内混合地表、天空、远景及物件调色；拖动不会重置地形或溪流位置。前3组复用营地原动画，后7组使用独立透明前景和像素Shader风摆；花丛、粉色树和重复神龛已从当前组合中移除。
