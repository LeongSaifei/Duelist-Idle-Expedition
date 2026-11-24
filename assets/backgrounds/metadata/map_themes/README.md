# 四季远景与环境组件

编辑器兼容素材使用 image_gen 原创素材：春山、夏岭、秋寺、雪岭四张 3:2 和纸远景；透明樱树、竹丛、雪松、手水钵；青灰板岩、苔石两张材质母版。

源图与完整提示词在 `../../authoring/source/map_themes/`，运行远景/组件在 `../../frames/map_themes/`，石材图集在 `../../atlases/map_themes/`。清单逐项记录尺寸、区域、锚点、源图和运行图片 SHA-256。树木在编译时只做透明边界裁切、等比缩放、底部锚定；不重新抠图或覆盖透明通道。

新增8组战斗场景另登记在[expansion.json](expansion.json)，包含8张远景和16个透明物件。源图与完整提示词见[扩充素材说明](../../authoring/source/map_themes/expansion/README.md)，通过`tools/backgrounds/build_battle_scenes.py`重建。当前战斗方案目录共 30 套，新增场景继续使用原有浮岛与8层光影模式。

`tools/backgrounds/build_map_themes.py` 从母版重建，`--check` 校验。运行渲染器合并本清单与原有 shrine_board 清单；地面材质 ID 沿用 slate/moss，外观覆盖不影响战斗导航。主题和关卡绑定说明见 [关卡美术文档](../../../../docs/battle/MAP_THEMES.md)。

正式远征使用程序生成的场景。第四关的资源在 `marsh_ferry.json`，其余主题的地面切片、地标、岸缘、动画和远景在 `fieldwork.json`。运行 `python3 tools/backgrounds/build_battle_biomes.py` 可重建后者。
