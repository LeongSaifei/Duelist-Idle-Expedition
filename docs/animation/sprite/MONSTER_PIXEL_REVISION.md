# 后续魔物简约像素重绘

[角色资料说明](README.md) · [动画与美术资料](../README.md) · [素材表](sprite_list.xlsx)

本轮41只魔物及其43套附属特效已全部接入游戏，过时的正式素材及制作输入已归档。
正式PNG位于`assets/sprites/Monsters/`，SpriteFrames与角色场景位于`assets/animations/characters/Monsters/`。
素材表已同步全部41只的正式帧数、动作、FPS、循环及资源位置。

范围：41只魔物与43个所属特效，计划1978张PNG。
当前：已保存1965张独立母图，待补0张；已校验C成品1978张。

每个姿势使用内置生图单独生成。2×只提高资源密度，不增加细节；每个角色或特效资源的全部帧共用一套最多18色的色板，硬边透明，无调色、光晕或锐化。
保留原有世界体型、动作总时长、循环及透明结束停留时间。死亡姿势顺序与接触根点由人工校准，不按包围盒缩放。
海妖幼体基准的帽状头饰已定向移除；原始母图和修正记录均保留。

| 编号 | 魔物 | 待补母图 | PNG | 当前状态 |
| ---: | --- | ---: | ---: | --- |
| 39 | [哀恸女妖](concepts/Banshee/simple_pixel_20261110/) | 0 | 44 | 已接入 |
| 40 | [憎恶巨怪](concepts/Abomination/simple_pixel_20261110/) | 0 | 50 | 已接入 |
| 41 | [天灾死骑](concepts/DreadKnight/simple_pixel_20261110/) | 0 | 44 | 已接入 |
| 42 | [裂隙刃魔](concepts/RiftStalker/simple_pixel_20261110/) | 0 | 42 | 已接入 |
| 43 | [深渊触手](concepts/AbyssTentacle/simple_pixel_20261110/) | 0 | 28 | 已接入 |
| 44 | [星界噬者](concepts/AstralDevourer/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 45 | [石化巨蜥](concepts/Basilisk/simple_pixel_20261110/) | 0 | 36 | 已接入 |
| 46 | [沼泽巫妪](concepts/BogHag/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 58 | [天灾巫妖](concepts/Lich/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 59 | [白骨收割](concepts/BoneReaper/simple_pixel_20261110/) | 0 | 42 | 已接入 |
| 60 | [掘墓人](concepts/GraveDigger/simple_pixel_20261110/) | 0 | 49 | 已接入 |
| 61 | [星界织机](concepts/CosmicWeaver/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 62 | [虚空幼虫](concepts/VoidLarva/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 63 | [裂隙巨神](concepts/RiftColossus/simple_pixel_20261110/) | 0 | 49 | 已接入 |
| 64 | [毒沼九头](concepts/Hydra/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 65 | [菌丝巨人](concepts/FungalGiant/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 78 | [蒸汽巨像](concepts/SteamGoliath/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 79 | [发条狙手](concepts/ClockworkSniper/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 80 | [磁暴球核](concepts/TeslaCore/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 81 | [锯刃发条](concepts/SawbladeScamp/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 82 | [巨螯潮蟹](concepts/CrabBrute/simple_pixel_20261110/) | 0 | 42 | 已接入 |
| 83 | [溺亡船长](concepts/DrownedCaptain/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 84 | [深海塞壬](concepts/Siren/simple_pixel_20261110/) | 0 | 60 | 已接入 |
| 85 | [鮟鱇密使](concepts/AnglerCultist/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 90 | [地狱恶犬](concepts/Hellhound/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 91 | [深渊狱主](concepts/PitLord/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 114 | [泥沼魔怪](concepts/MireFiend/simple_pixel_20261110/) | 0 | 42 | 已接入 |
| 115 | [幽魂恶鬼](concepts/Wraith/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 116 | [虚空巨怪](concepts/VoidBehemoth/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 117 | [齿轮潜伏](concepts/GearProwler/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 118 | [机巧工皇](concepts/ClockworkKing/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 119 | [炽炉傀儡](concepts/FlameAutomaton/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 120 | [护盾工蜂](concepts/ShieldDrone/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 121 | [潮汐先知](concepts/TideCaller/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 122 | [海妖幼体](concepts/Krakenspawn/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 123 | [深渊猎手](concepts/DeepseaHunter/simple_pixel_20261110/) | 0 | 56 | 已接入 |
| 124 | [藤壶魔像](concepts/BarnacleGolem/simple_pixel_20261110/) | 0 | 42 | 已接入 |
| 125 | [烈焰炎鬼](concepts/FireImp/simple_pixel_20261110/) | 0 | 54 | 已接入 |
| 126 | [熔岩巨神](concepts/MagmaColossus/simple_pixel_20261110/) | 0 | 48 | 已接入 |
| 127 | [硫磺魔将](concepts/BrimstoneDemon/simple_pixel_20261110/) | 0 | 50 | 已接入 |
| 128 | [烈焰魅魔](concepts/FlameDancer/simple_pixel_20261110/) | 0 | 48 | 已接入 |

## 查看已完成素材

[游戏动画预览场景](../../../scenes/dev/previews/sprite_animation_preview.tscn)：在主项目中打开后按F6，可切换所有角色、动作及附属特效。角色图鉴也使用同一套正式资源。
本地验收时生成的独立预览工程位于 `.local/artifacts/monsters-simple-20261110/review_project/project.godot`（属 `.local/` 本地产物，不随仓库提交）；用 Godot 打开后按 F5 可选角色、本体/附属特效与动作，支持暂停和逐帧查看，不读取游戏存档。
预览工程的`assets/sprites/Monsters/`保存已完成角色的C方案透明PNG，`assets/animations/characters/Monsters/`保存对应SpriteFrames与角色场景。
各角色链接内保存母图、提示词、源锚点、导出清单与动态动作预览。预览GIF为了逐姿势审阅而减速；Godot资源保留实际播放速度。

战斗层读取标定的逻辑身体高度和脚底锚点，保留巨兽的既有显示系数；小型魔物不会被统一放大，悬浮单位保留离地间距，血条位于可见轮廓上方。

本地审阅导出的像素标尺与待机总览路径为 `.local/artifacts/monsters-simple-20261110/ready_monsters_idle.png` 与 `.local/artifacts/monsters-simple-20261110/ready_monsters_idle.gif`（不提交）；均从主项目正式资源采样，按统一 3× 像素标尺展示。

原版备份：`archive/character_revisions/monsters_simple_20261110/`。
原始只读归档：`archive/character_assets_20261026/`。前38号、人类、灵宠不在本轮重绘范围内。

激光瞄准特效的一张输出被生图服务拦截，未重试或改写该请求。保留五张独立姿势，以2.5fps播放，维持原有2秒总时长；失败记录与省略说明保存在对应角色目录。

## 本轮检查

41只魔物、84个本体/附属特效资源，共1978张C方案PNG。硬边真实透明、每资源最多18色、无可见重复帧，保留13张原有透明结束状态。
旧版1638个正式资源文件及435个制作输入文件已归档，168个动画定义保留原路径，重新导入后736个既有Godot UID保持不变。原始只读归档9212个文件保持字节一致。
战斗表现：49项检查，0项未通过。
图鉴与附属动作：1489项检查，0项未通过。
全项目回归：1507项检查，0项未通过。
原生UI键鼠检查：539项检查，0项未通过。
全项目测试进程退出时仍输出资源未释放提示；断言计数为0失败，相关退出日志保留于game_regression_20261111.log。
