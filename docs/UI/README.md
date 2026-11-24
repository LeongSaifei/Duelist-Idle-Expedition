# 界面设计与维护

[文档首页](../README.md) · [场景导航](../../scenes/README.md)

当前正式界面使用统一纸色主题、墨色文字、朱红强调和旧金细节。旅团卡片用悬浮层次表达选中；营地通过景物、光影和建筑反馈表达空间。历史截图可能与当前版本不同。

本轮逐项修正见 [UI 与美术复查修正](ui-refinement-20261108.md)。

## 当前指南

| 文档 | 内容 |
| --- | --- |
| [场景编辑](scene-editing.md) | 场景入口、固定与动态节点、布局适配、替换素材 |
| [旅团整备](roster-preparation.md) | 三栏布局、插画卡片、拖放编队与动画比例 |
| [设置页面](settings.md) | 分区导航、窗口偏好、旅团档案与开发工具 |
| [成就册](../gameplay/ACHIEVEMENTS.md) | 紧凑网格、阶段筛选、悬浮纸卡与秘闻遮蔽 |
| [角色图鉴](character-codex.md) | 图录、展示文案、共用组件和播放交互 |
| [统一主题](samurai-theme.md) | 全局 Theme、公共样式、边框与纸面 |
| [字体规范](typography.md) | Noto Sans SC、语义字号、字重与渲染 |
| [资源图标](resource-icons.md) | 图标清晰度、全部材料、费用与奖励的统一显示 |
| [动效规范](motion.md) | 操作反馈、减少动态效果、帧率和验证 |

## 按效果定位实现

| 内容 | 入口 |
| --- | --- |
| 全局主题与样式 | `assets/ui/game_theme.tres`、`assets/ui/samurai/`、`scripts/views/ui_theme.gd` |
| 公共纸面材质 | `scripts/views/ui_surface_effects.gd`、`assets/ui/shaders/paper_surface.gdshader` |
| 卡片颗粒、光照与柔和投影 | `scripts/views/character_card.gd`、`assets/ui/shaders/floating_card_*.gdshader` |
| 角色展示台、远山与水岸 | `scripts/views/codex_stage.gd`、`assets/ui/shaders/portrait_stage_light.gdshader` |
| 营地建筑与悬浮反馈 | `scripts/views/camp_facility.gd`、`assets/ui/shaders/camp_building.gdshader` |
| 营地景物与动态 | `scripts/views/camp_scenery.gd`、`scripts/views/camp_texture_motion.gd`、`assets/ui/shaders/camp_*.gdshader` |
| 公共按钮反馈与减少动态效果 | `scripts/views/ui_motion.gd`、`scripts/views/ui_button_feedback.gd` |

原生窗口预览和回归命令见 [检查与验收](../development/testing.md)。界面图片、动画和 Shader 的放置规则见 [素材规范](../ASSET_ORGANIZATION.md)。

## 营地光照

营地的建筑、树叶、草地与道路通过 `assets/ui/shaders/camp_lighting.gdshaderinc` 共用一套光照场。云影使用场景坐标缓慢移动，斜向天光与暖色地面光斑保持同一方向；屋顶和树冠有轻微受光，阴面偏冷。装饰不改变建筑的布局或点击范围，原像素素材保持不变。

营地按系统的 Unix 时间每 20 分钟循环一次，从白昼到深夜相隔 10 分钟。关掉游戏、休眠和切换页面期间，天色都按实际经过的时间推进。低角度日光拉长建筑阴影，夜间可见月色、窗灯和暖色地面光斑。

建筑的窗格、灯笼和室内开口按原图像素坐标登记在 `assets/backgrounds/metadata/camp_lighting/windows.json`。修改开口后执行 `python3 tools/backgrounds/build_camp_window_atlas.py` 重新生成光照图集。前 39 格对应各级本阵，营地建筑和管理页共用这套窗光。窗格与灯笼的暖光在墙面上逐渐衰减。营地地面和邻近建筑底部共用投光位置，范围与强度按光源配置，并随建筑尺寸和位置调整。

屋顶积雪、雨点击瓦和檐下滴水共用 `assets/backgrounds/metadata/camp_lighting/roofs.json` 标出的屋面。修改建筑后执行 `python3 tools/backgrounds/build_camp_roof_atlas.py` 重新生成图集。地面的春季落樱、秋季落叶和冬季雪堆按营地逻辑像素绘制。减少动态效果会停用溅水与滴水，保留湿地和积雪。

材质参数 `lighting_strength` 控制云影与斜光强度，默认 0.8。共享光照场基于营地的 1280×160 设计画布，修改画布或场景区边距时需要同步 `camp_coordinates()`。减少动态效果会静止云层、树叶和粒子，缓慢的昼夜过渡继续进行。

原生对照与悬浮录制（隔离预览，不读写玩家存档）：

```sh
Godot --path . --script tools/ui/preview_camp_effects.gd -- --smoke-test --lighting-compare --record
```

前后对照输出到 `.local/artifacts/camp-lighting/`，悬浮与环境动态帧输出到 `.local/artifacts/camp-polish/frames/`。这是 2D 材质光照与云影表现，不是实体几何投射的实时阴影系统。

## 营地管理：本阵总览

`scenes/ui/pages/camp_page.tscn` 将营地分为四个层级：上方的原创营建小景与小时产出、旁边的扩建费用与收益、中间带图标的容量指标、下方的行囊物资与来访者。已删除旅途手记与日志展示；没有来访者时隐藏招募面板，让行囊占满下方。离线收益保留结算记录入口；详细结算规则、库存和天赋通过悬浮说明查看。

固定布局与绑定在场景中，`scripts/views/camp_management.gd` 负责快照展示与材料卡片；`camp_overview_art.gd` 根据营火等级切换原创建筑，并绘制炊烟、风中落叶和流动光影。Lv.1–39 每级独立图片，不复用旧房屋；原图和提示词在 `assets/backgrounds/authoring/source/camp_levels/`，归一化运行帧在 `assets/backgrounds/frames/camp_levels/`，锚点和哈希清单在 `assets/backgrounds/metadata/camp_levels/`。招募、扩建、换一批和离线记录继续经过 GameView / Controller，未改变经济、离线结算或招募规则。金币与木材按模型的实际结算周期换算小时产出，费用、资源不足和区域上限也取自快照。

```sh
Godot --path . --script tools/ui/preview_camp_management.gd -- --smoke-test
```

原生预览使用隔离存档，截图输出到 `.local/artifacts/camp-management/`。页面使用流式容器和独立滚动，窄窗口自动换行。减少动态效果暂停小景的独立动画，不修改共用素材。

## 历史方案

[早期暗色管理界面](dark-art-direction.md) 保留为设计演变记录，不能用于判断当前配色、选中样式和上下阵流程。既有预览图保留原文件名；重新生成时同步检查说明，避免把旧截图标成当前效果。

本阵首屏在短窗口压缩小景和重复说明，将扩建操作与实际资源缺口保留在可见区域。营地条的本阵入口同步使用同一个等级原创建筑；容量与物资继续在独立滚动内容中。
