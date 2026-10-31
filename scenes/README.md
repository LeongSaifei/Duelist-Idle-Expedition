# 场景导航

从 Godot 运行整个游戏：打开 `main.tscn`，或按 F5。只运行某个预览 / 调试工具：打开 `dev/` 下对应场景后按 F6。

```text
scenes/
├── main.tscn                   # 游戏入口
├── camp/                       # 营地布局与景物
│   ├── camp_dock.tscn          # 建筑、牌匾、点击入口与营地条
│   ├── camp_scenery.tscn       # 天空、远景、树木与地面
│   └── camp_foreground.tscn    # 花丛、草、石头与落叶
├── ui/
│   ├── game_view.tscn          # 正式界面的组合根
│   ├── windows/               # 管理窗口、悬浮窗、确认弹窗
│   ├── pages/                 # 远征、旅团、营地、竞技场、设置页面
│   └── components/            # 角色浏览、图鉴、远征准备等复用组件
└── dev/
    ├── battle/                # 战斗实验室、PvE 编辑器与测试器
    └── previews/              # 角色动画、背景动画与横版背景预览
```

## 想调整什么，打开哪个场景

| 内容 | 场景 |
| --- | --- |
| 单栋建筑、功绩阁、牌匾及建筑入口 | [camp/camp_dock.tscn](camp/camp_dock.tscn) |
| 树木、山峰、地面、灯笼 | [camp/camp_scenery.tscn](camp/camp_scenery.tscn) |
| 花丛、草、石头、落叶 | [camp/camp_foreground.tscn](camp/camp_foreground.tscn) |
| 管理窗口标题、页面组合 | [ui/windows/management_panel.tscn](ui/windows/management_panel.tscn) |
| 悬浮窗 | [ui/windows/floating_status.tscn](ui/windows/floating_status.tscn) |
| 确认弹窗 | [ui/windows/confirmation_dialog.tscn](ui/windows/confirmation_dialog.tscn) |
| 旅团整备页 | [ui/pages/roster_page.tscn](ui/pages/roster_page.tscn) |
| 远征页面与图鉴组合 | [ui/pages/expedition_page.tscn](ui/pages/expedition_page.tscn) |
| 远征准备地图与操作区 | [ui/components/expedition_preparation.tscn](ui/components/expedition_preparation.tscn) |
| 图鉴 | [ui/components/enemy_gallery.tscn](ui/components/enemy_gallery.tscn) |
| 共用角色索引、播放器、资料区 | [ui/components/character_browser.tscn](ui/components/character_browser.tscn) 及同目录 `character_*` |
| 角色动画预览 | [dev/previews/sprite_animation_preview.tscn](dev/previews/sprite_animation_preview.tscn) |
| 背景动画预览 | [dev/previews/background_animation_preview.tscn](dev/previews/background_animation_preview.tscn) |
| 横版背景预览 | [dev/previews/background_side_scroller.tscn](dev/previews/background_side_scroller.tscn) |

旅团信息栏、上阵卡片和部分装饰在运行时由脚本创建或重排，Local 场景树不完全代表最终布局。当前整备结构见 [旅团整备说明](../docs/UI/roster-preparation.md)。

具体拖动、替换素材和子场景编辑方法见 [场景编辑说明](../docs/UI/scene-editing.md)。成就册目前由 `scripts/views/achievement_page.gd` 构建，入口建筑在 `camp/camp_dock.tscn`。

战斗实验室、PvE 编辑器与测试器已整合远端脚本，正式入口位于 `dev/battle/`。旧场景快照保存在 [旧场景归档](../archive/legacy_scenes/README.md)。

开发工具：`dev/battle/battle_lab.tscn`、`dev/battle/pve_editor.tscn`、`dev/battle/pve_tester.tscn`。营地行走成员层为 `camp/camp_residents.tscn`。

## 新场景的归类

- 根目录只放游戏入口 `main.tscn`。
- 营地的建筑与景物场景放 `camp/`；业务整页放 `ui/pages/`；复用界面组合放 `ui/components/`；独立窗口放 `ui/windows/`。
- 预览、编辑和调试工具场景放 `dev/`。场景对应脚本继续使用现有 `scripts/` 分类。
- 素材包自带的角色 / 背景动画场景继续留在 `assets/animations/`，遵循 [素材整理规范](../docs/ASSET_ORGANIZATION.md)。
- 移动场景时保留场景 UID、节点、资源 ID、布局及 `.uid` 等关联文件，并同步更新引用、测试、工具和文档。

文档总入口见 [文档导航](../docs/README.md)，完整代码和素材分工见 [工程目录](../docs/development/project-structure.md)。
