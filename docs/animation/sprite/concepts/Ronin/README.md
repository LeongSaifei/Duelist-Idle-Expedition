# Ronin 浪人

以用户认可的 `Preview_20261028.png` 固定角色身份：斗笠、藏蓝短褂与袴、褪红腰带、腰间武士刀。3.5头身，朝右四分之三视角，简约像素造型，透明PNG，无地面投影。

素材表来源：`docs/animation/sprite/sprite list.xlsx`，`sprite list` 第8行，序号97。招牌技能为「无相浪迹·残影一刀」，击杀刷新居合斩冷却是策划设定；此交付仅包含视觉动画，不修改战斗逻辑或数值。

## 已交付动作

|动作|导出帧数|FPS|循环|
|---|---:|---:|---|
|Idle|3|6|是|
|Attack1|4|16|否|
|Attack2|4|14|否|
|Run|4|10|是|
|Hit|3|12|否|
|Death|3|7|否，停留在倒地末帧|
|Dash|4|18|否|

共25张正式帧PNG。帧时长及有意复用的待机、起手、回稳和循环闭合姿势见 `animation.json`。已有预览加14次内置生图，合计15张独立母图，均保存在 `raw/`；提示词和来源见 `generation_log.json`。未进行重生或多帧条带切割。

逻辑画布162×162，根锚点(81,101)，标准待机净高约50px。资源画布324×324，根锚点(162,202)，pixel_density=2；场景scale=(0.5,0.5)，offset=(-162,-202)。下蹲、腾空和倒地保留自然尺寸变化。

正式图片：`assets/sprites/Humans/Samurai/Ronin/{Action}/{frame}.png`。

正式角色场景：`assets/animations/characters/Humans/Samurai/Ronin/animated_sprite.tscn`，可直接拖入Godot场景；内含七段SpriteFrames动画。

附属残影场景：同目录 `afterimage_trail.tscn`。它复用Dash/002纹理，在角色后方形成三层低透明度残像并于0.18秒内淡出，不包含地面阴影。需要时在角色世界根位置实例化，播放结束后由调用方释放；它不属于独立生图或新增战斗单位。

## 本地制作

`build_animations.py` 调用现有锚定导出、C方案二倍采样、共用色板及原生调色工具，只发布Ronin并合并当前图录和哈希清单。共享工作版本及已有2716个运行文件保持原字节。逻辑暂存与HD/调色版本均留在 `.tools/sprite_cleanup/work/`。脚本拒绝覆盖已有暂存和正式贴图；重做前先保存历史版本。

实际交付数量、动作参数及处理报告入口见 `delivery.json`。素材表已按正式PNG逐项登记，并保留已有其他角色的内容、公式、表格范围和冻结窗格。
