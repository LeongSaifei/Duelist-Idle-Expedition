# 自动像素素材清理

无需生图、网络或模型。处理已有 PNG，统一色彩与内部像素处理方式。原文件不覆盖，画布和 alpha 不变，不重新缩放、裁切或对齐。当前 v1 已批量处理 96 个角色及其附属特效，共 1169 张 PNG，并导出 151 套可独立预览的 SpriteFrames。

## 使用

在项目根目录执行：

```sh
# 处理指定角色，包含其整套动画和附属特效
./tools/cleanup_sprites.sh --character DrownedCaptain

# 重名角色使用完整 ID；也可重复 --character
./tools/cleanup_sprites.sh --character Humans/Assassin/ShadowBlade

# 全量统一处理
./tools/cleanup_sprites.sh --all

# 只处理某一大类
./tools/cleanup_sprites.sh --all --category Monsters
```

脚本优先使用项目 `.tools/sprite-cleanup` 虚拟环境，其次使用 Codex 桌面自带 Python，再尝试系统 Python。也可以通过 `SPRITE_CLEANUP_PYTHON` 指定解释器。缺少依赖时会输出安装命令；依赖仅 Pillow、numpy。

默认输出 `outputs/sprite_cleanup/v1/`：

| 文件/目录 | 用途 |
| --- | --- |
| `comparison.png` | 代表角色的原图 / 处理结果，整数倍放大，无平滑 |
| `sprites/` | 保留原有目录结构的处理后 PNG |
| `animations/` | 仅替换贴图路径的 SpriteFrames，帧数、时长、循环与帧区域保留 |
| `palettes.json` | 每个角色 / 特效的固定色板缓存 |
| `report.json` | 本次运行的源文件哈希、结果哈希、色数、尺寸和透明度检查记录 |

输出位于项目目录内时导出 SpriteFrames；外部输出目录只导出图片和报告。在 Godot 中先导入输出文件，再将 AnimatedSprite2D 的 SpriteFrames 指向 `outputs/.../animations/.../sprite_frames.tres` 即可预览。当前游戏已切换为 `assets/pixel_style/samurai_dark_v1/` 下的正式资源；`outputs/` 保留批处理对比与报告。

## 固定处理规则

1. 从 `sprite_frames.tres` 枚举实际使用的图片；附属效果随所属角色处理。原有横向图集按图录中的帧尺寸独立处理后拼回，防止跨帧采样。
2. 所有角色使用 `style.json` 中同一套 80 色材质色阶，覆盖冷灰、皮肤、铜金、绿、青、蓝、紫、红及暖色。无抖色、无随机量。
3. 汇总整个角色所有帧的颜色，在 OKLab 色彩空间中为该角色挑选最多 24 色，兼顾出现频率与颜色覆盖。附属效果单独挑选子集，保留稀少的亮色粒子。
4. 将像素映射到固定子集后，在 3×3 邻域中合并内部低支持度的碎色。颜色保真项与邻域一致性项共同决定替换；保留透明边缘、细线及高明暗反差点。
5. 全部帧复用色板，复跑复用缓存。仅 RGB 变化；透明像素的原 RGB 及所有 alpha 值保留，不删碎片、不补轮廓、不改变特效大小。

这是固定风格的色彩规范化和有限去噪，不包含姿势重画、轮廓重设计或骨骼修正。复杂造型与高对比碎纹理仍可能保留；单像素五官与噪点不能总靠算法区分。保持低失真比完全抹平更适合现有动画。

## 调整参数

复制 `style.json`，改参数后使用新的输出目录，例如：

```sh
./tools/cleanup_sprites.sh --all --style tools/sprite_cleanup/style.json --output outputs/sprite_cleanup/v2
```

| 参数 | v1 | 调整意义 |
| --- | --- | --- |
| `character_colors` | 24 | 减少到 16 更简洁，也会损失材质与色彩细节 |
| `passes` | 2 | 0 仅统一用色；增加会合并更多内部碎色 |
| `smoothness` | 0.004 | 增大更偏向邻域的大色块 |
| `neighbor_minimum` | 7 | 至少几个相邻不透明像素才处理；降低会影响更多边缘 |
| `majority_minimum` | 3 | 候选颜色至少需要多少邻域支持 |
| `color_distance` | 0.14 | 允许合并的最大 OKLab 色差 |
| `lightness_distance` | 0.10 | 保护眼睛、刀刃等明暗反差细节 |

修改风格配置必须换输出目录，工具会拒绝在同一目录混用不同配置。同风格新增动画默认沿用旧色板；确需重新挑选角色色板时，加 `--rebuild-palettes`，并处理该角色整套动画。不要逐帧分别运行减色。

## 验证

使用已安装依赖的 Python 执行：

```sh
python3 -m unittest discover -s tools/sprite_cleanup -p 'test_*.py'
python3 tools/sprite_cleanup/verify_report.py outputs/sprite_cleanup/v1/report.json
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tools/sprite_cleanup/verify_animations.gd
```

自动检查包括：低反差孤立点合并、高反差细节与细线保留、任意 alpha 值保留、图集帧边界隔离、确定性；全量报告核对原图未变、输出尺寸与 alpha 完全相同、颜色均来自指定色板；Godot 检查 SpriteFrames 的帧数、帧尺寸、帧时长、速度及循环一致。

## 正式游戏资源

全量输出通过验证后执行：

```sh
python3 tools/sprite_cleanup/promote.py
```

发布工具核对完整角色覆盖、源图与处理结果哈希，再将图片、SpriteFrames、独立角色场景和两个图录发布到 `assets/pixel_style/samurai_dark_v1/`。复制资源时移除原始 UID，防止 Godot 通过缓存重新解析回原素材。原图、原动画资源保留不覆盖。

游戏的 CharacterLibrary、独立动画预览和背景演示角色均引用这个正式目录。新增或修改动画后，依次更新原图录、全量清理、发布，再让 Godot 导入资源。
