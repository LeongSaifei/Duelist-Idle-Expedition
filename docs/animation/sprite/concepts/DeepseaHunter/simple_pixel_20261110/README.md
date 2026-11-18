# 深渊猎手 · 简约像素动画

已接入游戏：56张PNG，逻辑身体48px，资源密度2×，各本体/特效资源最多18色，Alpha为0/255。

[正式PNG](../../../../../../assets/sprites/Monsters/Abyssal/DeepseaHunter) · [SpriteFrames](../../../../../../assets/animations/characters/Monsters/Abyssal/DeepseaHunter/sprite_frames.tres) · [角色场景](../../../../../../assets/animations/characters/Monsters/Abyssal/DeepseaHunter/animated_sprite.tscn)

在主项目中打开[动画预览场景](../../../../../../scenes/dev/previews/sprite_animation_preview.tscn)后按F6，或从游戏角色图鉴切换动作及所属特效。

| 本体动作 | 帧数 | FPS | 循环 | 总时长（秒） |
| --- | ---: | ---: | --- | ---: |
| Attack1 | 8 | 18.67 | 否 | 0.4286 |
| Attack2 | 8 | 18.67 | 否 | 0.4286 |
| Death | 8 | 7 | 否 | 1.143 |
| Hit | 4 | 16 | 否 | 0.25 |
| Idle | 8 | 8 | 是 | 1 |
| Run | 8 | 20 | 是 | 0.4 |
| WaterDash | 6 | 16 | 否 | 0.375 |

![原生慢放动作预览](preview_staged.gif)

此GIF由Godot原生场景按姿势慢放采样；游戏资源保留原动作总时长、循环和透明结束停留时间。

[姿势与锚点](animation.json) · [提示词](prompts.json) · [独立母图](raw/) · [生成记录](generation_records/)

`delivery.json`为正式接入回执；`staged_delivery.json`与`staged_native_validation.json`保留独立预览校验记录。
战斗层使用逻辑身体标尺和标定锚点，保留巨兽显示系数及悬浮间距；旧版素材见[历史归档](../../../../../../archive/character_revisions/monsters_simple_20261110)。
