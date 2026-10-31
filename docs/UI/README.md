# 界面设计与维护

[文档首页](../README.md) · [场景导航](../../scenes/README.md)

当前正式界面使用统一纸色主题、墨色文字、朱红强调和旧金细节。旅团卡片用悬浮层次表达选中；营地通过景物、光影和建筑反馈表达空间。历史截图可能与当前版本不同。

## 当前指南

| 文档 | 内容 |
| --- | --- |
| [场景编辑](scene-editing.md) | 场景入口、固定与动态节点、布局适配、替换素材 |
| [旅团整备](roster-preparation.md) | 三栏布局、插画卡片、拖放编队与动画比例 |
| [角色图鉴](character-codex.md) | 图录、展示文案、共用组件和播放交互 |
| [统一主题](samurai-theme.md) | 全局 Theme、公共样式、边框与纸面 |
| [字体规范](typography.md) | Ronin UI、中文像素字体、字号与渲染 |
| [动效规范](motion.md) | 操作反馈、减少动态效果、帧率和验证 |

## 按效果定位实现

| 内容 | 入口 |
| --- | --- |
| 全局主题与样式 | `assets/ui/game_theme.tres`、`assets/ui/samurai/`、`scripts/views/ui_theme.gd` |
| 公共纸面材质 | `scripts/views/ui_surface_effects.gd`、`assets/ui/shaders/paper_surface.gdshader` |
| 卡片颗粒、光照与柔和投影 | `scripts/views/character_card.gd`、`assets/ui/shaders/floating_card_*.gdshader` |
| 角色展示台、鸟居与日轮 | `scripts/views/codex_stage.gd` |
| 营地建筑与悬浮反馈 | `scripts/views/camp_facility.gd`、`assets/ui/shaders/camp_building.gdshader` |
| 营地景物与动态 | `scripts/views/camp_scenery.gd`、`scripts/views/camp_texture_motion.gd`、`assets/ui/shaders/camp_*.gdshader` |
| 公共按钮反馈与减少动态效果 | `scripts/views/ui_motion.gd`、`scripts/views/ui_button_feedback.gd` |

原生窗口预览和回归命令见 [检查与验收](../development/testing.md)。界面图片、动画和 Shader 的放置规则见 [素材规范](../ASSET_ORGANIZATION.md)。

## 历史方案

[早期暗色管理界面](dark-art-direction.md) 保留为设计演变记录，不能用于判断当前配色、选中样式和上下阵流程。既有预览图保留原文件名；重新生成时同步检查说明，避免把旧截图标成当前效果。
