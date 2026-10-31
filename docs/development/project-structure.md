# 工程目录

[开发文档](README.md) · [场景导航](../../scenes/README.md) · [素材规范](../ASSET_ORGANIZATION.md)

## 代码

| 路径 | 职责 |
| --- | --- |
| `scripts/main.gd` | 创建模块、连接控制器与界面，作为模块接入入口 |
| `scripts/contracts/` | 玩法与远征契约，未实现的入口默认不可用 |
| `scripts/models/` | 游戏状态、配置、玩法规则与原型模型 |
| `scripts/views/` | 数据展示、页面、营地、窗口和交互信号 |
| `scripts/controllers/` | 操作执行、刷新、保存、退出与模块绑定 |
| `scripts/services/` | 存档与显示设置读写 |
| `scripts/battle_core/` | 战斗模拟核心与适配层，具体调用链见战斗接口 |
| `scripts/legacy/` | 未接入当前界面的旧战斗显示参考 |
| `data/` | 玩法配置、关卡与角色图鉴文案 |

View 显示数据副本并发出操作信号，Controller 调用 Model 并保存。对接约定见 [接口清单](../INTERFACES.md)。

## 场景

`scenes/main.tscn` 是游戏入口，`scenes/ui/game_view.tscn` 是正式界面的组合根。

- `scenes/camp/`：营地建筑、景物、前景和行走角色。
- `scenes/ui/windows/`：管理窗口、悬浮窗、确认弹窗。
- `scenes/ui/pages/`：旅团、远征、营地、竞技场和设置页面。
- `scenes/ui/components/`：名录、角色展示、资料区、上阵栏等复用组件。
- `scenes/dev/previews/`：角色与背景预览、横版美术示例。
- `scenes/dev/battle/`：战斗实验室、PvE 编辑器与测试器。

固定节点主要保存在 `.tscn`；数据卡片、整备页的信息栏重排、属性分组和部分装饰由表现脚本在运行时创建。编辑时同时参考 [场景编辑](../UI/scene-editing.md)。

## 素材、文档与本地产物

| 路径 | 内容 |
| --- | --- |
| `assets/sprites/` | 正式像素角色 PNG |
| `assets/animations/characters/` | 角色 SpriteFrames、场景、图录与清单 |
| `assets/backgrounds/` | 背景图片、制作源图、切片与动画帧 |
| `assets/animations/backgrounds/` | 背景纹理定义与可复用场景 |
| `assets/ui/cards/` | 角色插画封面、提示词、来源清单与参考图 |
| `assets/ui/shaders/` | UI 纸面、卡片光影及营地材质效果 |
| `assets/ui/`、`assets/fonts/` | 主题、样式、图标和字体；细分规则见素材规范 |
| `tools/` | 启动、安装与检查；制作工具按用途放入子目录 |
| `tests/` | 测试入口与界面、战斗、角色、背景专项检查 |
| `docs/` | 当前维护指南、设计资料和历史记录 |
| `archive/` | 历史素材与参考工程，不参与当前游戏运行 |
| `.local/artifacts/` | 本地截图、日志和验证输出 |
| `.local/build/` | 应用导出结果 |
| `.local/archive/` | 本地旧安装包与检查记录 |

`.godot/`、`.tools/`、`.local/` 是本地产物，不提交。图片、Godot 动画和制作记录的完整规则见 [素材整理规范](../ASSET_ORGANIZATION.md)。
