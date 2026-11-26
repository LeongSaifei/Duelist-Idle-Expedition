# 远征绘卷原图与配景

当前远征以营地原生动画剪影组合远山与树木；15张关卡建筑分别参考营地兵舍和本阵重制，6张路边细节见 [roadside/README.md](roadside/README.md)。新编译器保留作者原色与分离细节，不压缩成固定32／56色。相关命令为 `tools/icons/build_expedition_landmarks.py` 和 `tools/backgrounds/build_expedition_roadside.py`。

`sunlit_valley.png` 是当前山谷母版，由内置 image_gen 参考当时的地标图集生成，完整提示词在 `sunlit_valley.prompt.json`；当前云与溪流也来自其分层参考。早期的 `mountain_trail.png`、`mountain_valley.png` 及各自提示词已归档至 `archive/backgrounds/legacy_sources_20261127/`。

`uv run --with pillow python tools/backgrounds/build_expedition_landscape.py` 将原图编译为 640×360、56 色、近邻采样的运行纹理，输出到 `assets/backgrounds/frames/expedition/mountain_valley.png`，保留该资源的导入 UID。原图 SHA-256 和显示参数记录在 `assets/backgrounds/metadata/expedition/landscape.json`。运行时保留原画受光与阴影色差，在原画边界内移动裁切范围，形成缓慢横向视差；关卡位置由可扩展的长路线生成。选中处添加柔和局部日光，云影、谷雾、水面微光与前景雾共用页面时钟，减少动态时冻结当前帧。

`scenery.png` 为六种配景的透明母版，包含松树、碎石、草簇、石堆、石灯与篝火，由内置 image_gen 参考地标图集生成，完整提示词在 `scenery.prompt.json`。通过 `uv run --with pillow python tools/backgrounds/build_expedition_scenery.py` 编译为同名运行图集。六帧各 64×64，共用地标色表与脚底 (32,58)，二值透明、近邻采样；原图 SHA-256 和区域记录在 `assets/backgrounds/metadata/expedition/scenery.json`。

场景与全部素材位置见 [远征绘卷说明](../../../../../docs/UI/expedition-preparation.md)。
