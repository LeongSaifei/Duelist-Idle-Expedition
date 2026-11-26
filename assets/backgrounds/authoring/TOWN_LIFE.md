# town 生活动画

[背景制作与重建](README.md) · [背景素材目录](../README.md)

15个物件全部使用48帧、8 fps、6秒循环。人物动作由内置 image_gen 生成，随后合成到原图。
角色活动会错开相位，建筑屋顶、墙体、地基和画布尺寸保持固定。

| 物件 | 活动 |
| --- | --- |
| row_house 町屋 | 拉开推拉门，住户走出、停留、返回，随后关门 |
| cloth_shop 布店 | 客人经过暖帘，出店停留后返回，门帘被带动 |
| tea_shop 茶铺 | 店主在台面后递茶、收盘、致意 |
| plaster_storehouse 白墙仓房 | 开门后伙计提桶出入，返回关门 |
| barracks 长屋 | 守卫走出、巡视、远望、返回，门启闭 |
| forge 铁匠铺 | 举锤、落锤、恢复，铁砧前有短促火星，间歇休息 |
| stone_well 石井 | 居民弯身提桶，井内悬桶与绳索上下变化 |
| mini_shrine 小祠 | 访客合掌、鞠躬、收手 |
| wayside_shrine 路边神社 | 访客参拜、起身、停留 |
| palisade_gate 寨门 | 门启闭，守卫行走巡视并遮目远望 |
| inn 旅馆 | 旅客从入口出来，停步后回店，经过时暖帘摆动 |
| grain_store 粮仓 | 伙计提货走动、搬运、放下 |
| watchtower 瞭望塔 | 窗内守卫探身、遮目远望、收手，栏杆遮挡下身 |
| market_stall 市集摊位 | 摊主在柜台后摆盘、递茶、招呼，柜台遮挡下身 |
| town_lantern 町灯 | 灯室暖光变化，小飞虫绕灯盘旋 |

图片：`assets/backgrounds/frames/town/<id>/000.png` 至 `047.png`。
完整图集：`assets/backgrounds/atlases/town_01`、`town_02`、`town_03`。
Godot动画定义：`assets/animations/backgrounds/textures/town/<id>.tres`。
Godot动画场景：`assets/animations/backgrounds/scenes/town/<id>.tscn`。

循环的动作区域、人物高度、门口、路线、柜台遮挡和相位均配置在 `profiles.json` 的 `life` 字段。
源图和实际提示词位于 `source/town-life/`。

```sh
godot --headless --path . --script tools/backgrounds/generate_background_animations.gd -- --town-only
godot --headless --path . --editor --import
godot --path . scenes/dev/previews/background_animation_preview.tscn -- --town-life --smoke-test
```
