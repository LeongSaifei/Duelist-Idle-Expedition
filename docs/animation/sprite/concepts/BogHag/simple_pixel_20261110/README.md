# 沼泽巫妪 · 简约像素动画

已接入游戏：54张PNG，逻辑身体56px，资源密度2×，各本体/特效资源最多18色，Alpha为0/255。

[正式PNG](../../../../../../assets/sprites/Monsters/Swamp/BogHag) · [SpriteFrames](../../../../../../assets/animations/characters/Monsters/Swamp/BogHag/sprite_frames.tres) · [角色场景](../../../../../../assets/animations/characters/Monsters/Swamp/BogHag/animated_sprite.tscn)

在主项目中打开[动画预览场景](../../../../../../scenes/dev/previews/sprite_animation_preview.tscn)后按F6，或从游戏角色图鉴切换动作及所属特效。

| 本体动作 | 帧数 | FPS | 循环 | 总时长（秒） |
| --- | ---: | ---: | --- | ---: |
| Attack | 8 | 16 | 否 | 0.5 |
| Death | 8 | 12 | 否 | 0.6667 |
| Hit | 4 | 20 | 否 | 0.2 |
| Idle | 8 | 8 | 是 | 1 |
| Spore | 6 | 9.6 | 否 | 0.625 |
| Walk | 8 | 24 | 是 | 0.3333 |

![原生慢放动作预览](preview_staged.gif)

此GIF由Godot原生场景按姿势慢放采样；游戏资源保留原动作总时长、循环和透明结束停留时间。

[姿势与锚点](animation.json) · [提示词](prompts.json) · [独立母图](raw/) · [生成记录](generation_records/)

`delivery.json`为正式接入回执；`staged_delivery.json`与`staged_native_validation.json`保留独立预览校验记录。
战斗层使用逻辑身体标尺和标定锚点，保留巨兽显示系数及悬浮间距；旧版素材见[历史归档](../../../../../../archive/character_revisions/monsters_simple_20261110)。
