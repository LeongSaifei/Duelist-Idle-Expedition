<!-- doc-meta: kind=reference status=active -->
# 远征50关美术库

[界面文档](README.md) · [远征整备](expedition-preparation.md) · [远征布局与美术手册](../battle/MAP_THEMES.md)

10 组路线地貌各覆盖 5 个正式关卡。50 个地标分别绑定 `stage_001` 至 `stage_050`，从主界面进入远征后可以逐区解锁、出战。独立美术预览使用 `preview_` ID，便于直接查看任意地标。

正式关卡的战场美术按舆图地域选用。各地域适用方案和当前逐关搭配见[舆图地域与战场美术](../battle/MAP_THEMES.md#舆图地域与战场美术)。

| 美术编号 | 场景 | 地形与氛围 |
| --- | --- | --- |
| 1–5 | 风林 | 苔岩、疏林、溪瀑、灰绿雾谷 |
| 6–10 | 秋原 | 页岩、碎石高地、深谷和风尘 |
| 11–15 | 古迹 | 残桥、古石柱、侵蚀基座和冷雾 |
| 16–20 | 苇泽 | 苇沼、泥炭湿岩、根系和细雨 |
| 21–25 | 菌窟 | 石灰岩、菌架、矿道木架和孢子 |
| 26–30 | 晶洞 | 板岩、低饱和度苍晶、地下水和细微反光 |
| 31–35 | 霜林 | 霜枝、冻土、薄雪和冷杉根系 |
| 36–40 | 雪岭 | 风蚀雪岭、冻裂花岗岩和碎雪 |
| 41–45 | 岩谷 | 玄武岩柱、干涸裂谷和微量灰烬 |
| 46–50 | 古垒 | 旧堡残墙、石砌基座、枯根和灰尘 |

全部沿用正面2D像素风、统一左上受光、低饱和度材料色和透明轮廓。地标均有独立原图与轮廓，不以换色替代新图。画面文字继续仅显示「第一关」至「第五十关」，无文字底板。

地图地标以 192 像素母稿编译 121 像素的正式路线稿和 32 像素的紧凑路线稿。每档以相同的格位发布彩色、法线图集，指针命中和队旗定位从显示档取值。运行时以统一图标 ID 和逻辑尺寸读取对应切片。

## 分层与动态

每组远景与地层在对应的图集中各占一行，法线图按相同的行序排列。云影和地标法线单独保存。

边界从美术编号的分组位置推导，两侧各180逻辑像素连续混合天空、远景、岩层和调色。风雪、细雨、孢子、晶石微光与灰烬随当地地貌变化；洞窟不绘制室外云层。地表按世界坐标逐列构建三角形，脚底与地面衔接，滚动不会搬动地形。

## 文件与重建

| 内容 | 文件 |
| --- | --- |
| 分组与材质制作说明 | [regions.art.json](../../archive/sources/backgrounds/authoring/source/expedition/biomes/regions.art.json) |
| 山谷底图母版 | [sunlit_valley.png](../../archive/sources/backgrounds/authoring/source/expedition/sunlit_valley.png)（历史制作参考）。现役天空由着色器绘制 |
| 像素地貌制作中间图 | 生成后位于 `.local/artifacts/expedition/biomes/` |
| 历史地标生图提示词归档 | retired_expedition_shaders_and_prompts_20261128 |
| 50 张地标母稿及锚点、哈希 | [expedition_landmarks.png](../../assets/icons/expedition/landmarks/expedition_landmarks.png)、[landmarks.json](../../assets/icons/expedition/landmarks/landmarks.json) |
| 地标显示尺寸与发布图集 | [尺寸登记](../../assets/icons/expedition/landmarks/display.json)、[发布目录](../../assets/icons/_generated/sizes/) |
| 场景运行清单 | [regions.json](../../assets/expedition/map/regions.json)、[biomes.json](../../assets/expedition/map/biomes.json) |
| 独立可交互美术预览 | [expedition_art_gallery.tscn](../../scenes/dev/previews/expedition_art_gallery.tscn) |

早期制作源图与提示词存放在归档目录。当前地标及地貌层的像素版本由下方生成器重绘，编译器读取生成结果。编译器使用近邻采样和二值透明，地标192×192、脚底(96,176)，远景与岩土768×384，前景192×192。共享远景和岩土图集为768×3840，各有法线；渲染只采样当前位置相邻的两种地貌。

```sh
uv run --with pillow python tools/icons/generate_shogi_landmarks.py
uv run --with pillow python tools/backgrounds/generate_pixel_expedition_biomes.py
uv run --with pillow python tools/icons/build_expedition_landmarks.py
uv run --with pillow python tools/backgrounds/build_expedition_layers.py
uv run --with pillow python tools/icons/build_icon_index.py --rebuild-sizes
uv run --with pillow python tools/check_expedition_art.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --path . scenes/dev/previews/expedition_art_gallery.tscn
```

预览支持左右拖动、分组选择、逐关点击和暂停动态，不读取玩家存档，也没有开始战斗操作。录制全部场景与交界使用`tools/ui/capture/record_expedition_art_catalog.gd`，检查输出保存在`.local/artifacts/expedition-50/`。

## 2026-11-27 兵法沙盘像素与浮世绘微缩地标升级

为与本阵、居所、历书及全站无描边像素规范保持同一精细像素质感，50 枚远征地标与 10 组路线地貌已升级为程序化精绘像素版本（沿用既有路径、尺寸、脚底锚点 `(96,176)` 与 Godot 导入身份）：

- **浮世绘和风微缩建筑地标**：`tools/icons/generate_shogi_landmarks.py` 在 `96×96` 逻辑网格（2× 近邻放大至 `192×192`）上按 10 个章节各自的矿彩色板与地貌特征，为 5 类关卡分别绘制轮廓鲜明的和风微缩建筑（`outpost` 瞭望哨塔/石灯笼、`pass` 鸟居/拱桥/关隘、`supply` 栈仓/补给棚、`camp` 阵幕营帐与篝火、`duel` 多层神社大殿/城楼天守），再经 `tools/icons/build_expedition_landmarks.py` 打包至 `expedition_landmarks.png`。升级前旧版地标归档于 `archive/icons/expedition_landmarks_before_shogi_20261127/`。
- **兵法沙盘等高像素地貌**：`tools/backgrounds/generate_pixel_expedition_biomes.py` 在原生 `768×384` 全分辨率像素网格上绘制 10 组远景与岩土剖面，采用浮世绘青绿和纸矿彩色阶与等高台地浮雕（旧版暗岩归档包已按设计基调统一决策清理）。
