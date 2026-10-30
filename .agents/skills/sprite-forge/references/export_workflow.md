# 锚定姿势与逻辑暂存

`scripts/export_animation.py` 读取单姿势 PNG 与 JSON manifest，输出 1× 标定 PNG、原始动画定义和 `export_report.json`。它不生图、不猜锚点；最终二倍精度与无滤镜发布见 [processing_pipeline.md](processing_pipeline.md)。

## Manifest 坐标约定

复用 [animation_manifest.example.json](animation_manifest.example.json)，替换为实际测量值：

- `schema_version: 1`，`unit_name` 为 PascalCase。
- `canvas` / `pivot` / `scale_reference.target_height_px` **均为逻辑 1× 数值**，例如 162×162、(81,101)、48px；不要预先改成二倍，否则后处理会再乘二。
- `scale_reference.source` 指向实际标准母图；`body_height_px` 是源图身体净高，排除武器、披风外沿等。
- `animations` 记录 FPS、loop 与有序 frames；动作名导出为小写。
- 帧字段：`source` 相对 manifest 的源文件、`anchor` 源图实际根锚点、`offset` 逻辑像素偏移（默认 [0,0]）、`duration` 相对 1/FPS 时长（默认 1）。
- `source_pixel_ratio` 是有测量依据的源图尺度校正，默认 1；不可从整姿势包围盒计算。
- `allow_empty: true` 仅用于明确计划的全透明终帧。普通空帧或溢出应报错，不自动重生成。

腾空可使用动作坐标系的虚拟源根，或显式 offset；同一位移不要记录两遍。参考身体 600px、逻辑净高 48px 时基础缩放为 0.08；蹲姿身体 360px 应约 29px，不能拉回 48px。最终 C 导出从母图以 0.16 采样，而非放大此处的低清 PNG。

## 暂存路径与命令

```sh
python3 .agents/skills/sprite-forge/scripts/export_animation.py \
  --manifest docs/animation/sprite/concepts/Duelist/animation.json \
  --sprite-dir .tools/sprite_cleanup/work/source/sprites/Humans/Assassin/Duelist \
  --animation-dir .tools/sprite_cleanup/work/source/animations/characters/Humans/Assassin/Duelist \
  --dry-run
```

预检通过后去掉 `--dry-run` 导出。目录必须新建或为空；更新已有暂存时，先把旧暂存的该角色移到 `.tools/sprite_cleanup/work/history/{time}/`，不要删除母图、改写只读归档或在角色内部嵌套版本文件夹。

投射物与特效使用独立 manifest、画布、标尺及锚点，目录位于所属角色下，例如 `.../Duelist/RiposteFlash/`。源 `unit_name` 继续满足 PascalCase，不以文件夹身份推断人物净高。

暂存结构：

```text
source/sprites/Humans/Assassin/Duelist/Idle/000.png
source/sprites/Humans/Assassin/Duelist/Attack1/000.png
source/animations/characters/Humans/Assassin/Duelist/sprite_frames.tres
source/animations/characters/Humans/Assassin/Duelist/animated_sprite.tscn
source/animations/characters/Humans/Assassin/Duelist/export_report.json
```

报告保存母图位置、每帧有效缩放、源锚点及偏移。C 导出自动合并该暂存与历史制作输入，同 ID 以暂存为准。不要把报告改成指向低清暂存 PNG，也不要直接用暂存场景替代正式场景。

几何预检只负责真实 Alpha、有效数值、空帧与溢出，不证明身份 / 解剖 / 动作一致性。若标尺或锚点无法可靠确定，应报告具体缺失信息。
