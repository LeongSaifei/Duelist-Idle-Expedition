# Duelist-Idle-Expedition · 远征旅团

Windows / macOS 桌面放置游戏，使用 Godot 4.7.2 / GDScript。营地产出、招募、角色养成、十区域五十关远征与自动战斗已接通；PvP 与部分设施仍为占位。启动、读档、切页和调整成员均不会自动开始战斗。

## 快速启动

- **Windows**：双击 `Start-Game.cmd`。启动器优先使用项目内固定版本引擎，缺失时自动准备；首次需要联网。
- **macOS**：将 Godot 安装到“应用程序”，运行 `tools/启动游戏-macOS.command`。
- **Godot 编辑器**：使用 4.7.2 标准版导入 `project.godot`，按 F5 运行 `scenes/main.tscn`。

引擎路径、启动参数、应用导出和存档位置见 [启动与导出](docs/development/getting-started.md)。

## 当前玩法与界面

- 营地建筑打开对应管理界面；后台产出和离线收益不依赖管理窗口是否打开。
- 旅团整备整合武者名录、角色动画、上阵卡片、招募、修习与兵装强化；工坊入口定位到强化区域。
- Humans 名录使用独立插画封面与悬浮纸卡。拖入上阵栏编队，拖回名录撤下，直接生效；动画区右键切换动作或暂停。
- 远征需在准备流程显式出发。角色图鉴覆盖人类、怪物与灵宠；未绑定玩法数据的素材仅供查看。
- 支持悬浮窗、隐藏营地、显示设置和 macOS 菜单栏入口；没有独立装备背包。

## 文档入口

| 任务 | 文档 |
| --- | --- |
| 查全部文档 | [文档导航](docs/README.md) |
| 了解近期修改与历史交付 | [版本说明](docs/RELEASE_NOTES.md) |
| 查代码、场景与资源位置 | [工程目录](docs/development/project-structure.md)、[场景导航](scenes/README.md) |
| 接入玩法或远征模块 | [接口清单](docs/INTERFACES.md) |
| 修改营地与整备界面 | [界面文档](docs/UI/README.md) |
| 查养成与成就规则 | [玩法文档](docs/gameplay/README.md) |
| 开发战斗、地图和测试台 | [战斗文档](docs/battle/README.md) |
| 查角色、背景与制作记录 | [美术资料](docs/animation/README.md) |
| 新增或移动素材 | [素材整理规范](docs/ASSET_ORGANIZATION.md) |
| 运行测试与验收 | [检查与验收](docs/development/testing.md) |

## 常用检查

```sh
python3 tools/check_asset_layout.py
Godot --headless --path . --script tests/test_runner.gd
```

`Godot` 替换为本机可执行文件。修改运行素材需先导入，界面改动还需真实窗口检查，完整命令见上方验收文档。

本地截图、日志和导出产物放在 `.local/`，不提交；正式素材和历史资料的边界见素材规范。许可证见 [LICENSE](LICENSE)。
