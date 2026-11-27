# 远征分层场景

七张独立母版通过内置 image_gen 生成，共同参考 [sunlit_valley.png](../sunlit_valley.png)，完整提示词在 [prompts.json](prompts.json)。

| 原图 | 用途 | 运行原生尺寸 |
| --- | --- | --- |
| [distant_ridges.png](distant_ridges.png) | 远山、远林、空气透视 | 640×360 |
| [valley_terrain.png](valley_terrain.png) | 中景台地与开阔草地 | 640×360 |
| [near_canopy.png](near_canopy.png) | 前景树冠、岩石、草 | 640×360 |
| [cloud_banks.png](cloud_banks.png) | 独立流云；另生成柔和投影遮罩 | 480×64 |
| [creek.png](creek.png) | 溪流与溪岸，另生成水面遮罩 | 512×192 |
| [ground_aprons.png](ground_aprons.png) | 林地、荒原、遗迹三种地表 | 384×64，三格各128×64 |
| [falling_leaves.png](falling_leaves.png) | 落叶翻转八帧 | 64×32，八格各16×16 |

```sh
uv run --with pillow python tools/backgrounds/build_expedition_layers.py
python3 tools/check_asset_layout.py
```

生成器保留母版；输出在 `assets/backgrounds/frames/expedition/layers/`，区域、原图 SHA-256、采样与锚点登记于 `assets/backgrounds/metadata/expedition/layers.json`。运行颜色取自山谷的固定56色表，图片采用二值透明与近邻采样；云影遮罩采用连续透明，以表达投影的半影。远山、中景的透明轮廓保留，修复轮廓内部的生成孔洞。

同一生成器还从现有建筑和配景生成材质法线，原图、帧序、脚底与像素密度保持原样。建筑脚底锚点为原生 (32,58)，地表锚点为 (64,37)；前方仅11像素草石条参与遮挡。

运行组件为 `expedition_world.gd`、`expedition_ground_aprons.gd`、`expedition_scenery.gd`、`expedition_leaves.gd`，光照由 `expedition_light_rig.gd` 和 `expedition_lighting.gdshaderinc` 统一计算。逐像素法线接受同一太阳方向、云影和有距离衰减的局部光；建筑轮廓按该太阳方向投影。选中关卡和营火的光同时作用于附近地表与建筑，悬浮文字保持独立可读。

所有动态由地图的显式时钟驱动。减少动态会冻结云影、水面、树冠、落叶与空气层；手动浏览和选关仍可用。山体保持稳定轮廓，通过独立视差、云影和空气变化呈现动态。
