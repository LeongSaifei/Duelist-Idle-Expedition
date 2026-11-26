# 当前游戏素材

这里是游戏实际使用的 PNG，按 `Humans / Monsters → 系谱 → 角色 → 动作` 排列。灵宠类别（`Familiars`）已于 2026-11-11 停用并完整迁移至 `archive/retired_familiars_20261111/`，不再保留在运行目录中。

- 早期多帧横向图集：保留已有色彩与原始显示精度。
- 后期独立姿势帧：使用 C 方案二倍精度，直接使用未加滤镜的原色版本。源 PNG 保持完整画布，编辑器插件 `addons/trimmed_pose/` 在导入时裁切透明留白并记录原画布与裁切偏移以降低运行显存占用。
- 对应 SpriteFrames / 独立角色场景：`assets/animations/characters/`。
- 旧原图与 V1/V2/V3 历史版本：`archive/character_assets_20261026/`，不会导入或打包。

素材精度由图录与 SpriteFrames 元数据记录。高精度角色的像素密度为 2，显示时自动归一化，体型与脚底位置不会翻倍。
