# Duelist-Idle-Expedition · 远征旅团

Windows / macOS 桌面放置游戏，Godot 4.7.2 / GDScript。养成系统已接通：营地产出、招募与天赋、等级／突破／觉醒／强化、3 个区域 15 关的远征与自动战斗；对战页与部分营地设施仍是占位。每次交付包含什么、数值规则怎么算、验证结果与已知问题见 [版本说明](docs/RELEASE_NOTES.md)。

素材存放、移动与生成遵循 [素材整理规范](docs/ASSET_ORGANIZATION.md)。

成员对接见 [接口清单](docs/INTERFACES.md)，界面维护见 [场景编辑规范](docs/UI/scene-editing.md)。

## 启动

双击 `Start-Game.cmd`。优先使用项目内 `.tools/Godot-4.7.2/` 的引擎；缺失时查找 `GODOT_PATH` 和系统 PATH，再自动下载并校验固定版本。首次准备需要联网。

启动时会保留一个控制台窗口，逐段报告进度（校验素材缓存 → 重建素材 → 启动引擎），游戏窗口真正出现后该窗口自动关闭。只有贴图、字体这类**需要 Godot 导入**的资源变化时才重扫素材库，约 20~40 秒，期间会显示引擎自己的百分比；改脚本或场景不触发重扫。要强制重建素材缓存用 `-Reimport`。

macOS 安装 Godot 到“应用程序”后，使用 `tools/启动游戏-macOS.command`。

macOS 菜单栏常驻山峰与剑图标，可显示营地、打开旅团／远征／设置、保存、切换悬浮窗、隐藏和保存后退出。应用菜单支持 `⌘,` 设置、`⌘S` 保存、`⌘0` 显示营地、`⌘1` 旅团、`⌘2` 远征；`⌘Q` 走正常保存流程。Dock 右键菜单也提供恢复营地与设置入口。

在 Godot 安装同版本导出模板后，选择 `macOS` 预设导出 Universal 应用（Apple Silicon / Intel），或运行：

```sh
mkdir -p .local/build/macos
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release macOS
```

输出为 `.local/build/macos/ExpeditionGuild.zip`，内含带原生图标的 `.app`。预设使用本地临时签名；公开分发仍需开发者签名与公证。应用图标源文件与重建命令见 [应用图标说明](assets/ui/icons/source/application/README.md)。

也可用 Godot 4.7.2 标准版导入 `project.godot`，按 F5 运行。默认字体为仓库内的方正像素系列，字号与字重见 [字体规范](docs/UI/typography.md)。

```powershell
.\tools\Start-Game.ps1 -Editor
.\tools\Start-Game.ps1 -GodotPath 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
```

## 操作与当前范围

- CAMP／BATTLE 在营地上沿正中，金币／木材在右上角；点击设施打开独立管理窗口。
- 左侧：悬浮窗、保存、眼睛隐藏／恢复。右侧：拖动、设置、电源退出。
- 按 1—5 切换页面，Esc 关闭弹窗或管理窗口；关闭面板和隐藏营地不暂停产出。
- 已接通招募、升级、上下阵、原型装备强化、营地扩建及离线收益；没有独立装备背包。
- 远征准备与自动战斗已接通；对战页只读，只列出出战名单，不摆放点了没反应的按钮。启动、读档、切页和调整成员均不开始战斗。
- 旅团整备将名录、出阵选择、招募、修习和兵装强化整合为一页；工坊建筑直接定位到强化区域。
- 角色图鉴覆盖人类、怪物和灵宠，采用与旅团共用组件的纸色绘卷界面。

## 代码位置

| 路径 | 内容 |
| --- | --- |
| `scripts/main.gd` | 创建模块、连接控制器与界面；成员实现的接入入口 |
| `scripts/contracts/` | 玩法与远征模块契约，未实现的入口默认不可用 |
| `scripts/models/` | Model：游戏状态、配置与规则；当前保留原型实现供替换 |
| `scripts/views/` | View：页面、营地、悬浮窗、窗口适配；显示数据副本并发出操作信号 |
| `scripts/controllers/` | Controller：操作转发、刷新、保存与退出流程、远征模块绑定 |
| `scripts/services/` | 游戏存档与显示设置读写 |
| `scripts/legacy/` | 未接入当前界面的旧战斗显示，供战斗成员参考 |
| `assets/` | 正式运行素材；图片与 Godot 动画资源分目录保存 |
| `scenes/main.tscn`、`scenes/ui/` | 主游戏入口与界面场景 |
| `scenes/dev/previews/`、`scenes/dev/previews/`、`scenes/dev/battle/` | 素材预览、横版示例与独立 PvE 开发场景 |
| `tools/` | 根目录保留启动、引擎安装和目录检查；制作工具按 `backgrounds/`、`icons/`、`fonts/`、`ui/`、`sprite_cleanup/` 归类 |
| `tests/` | 主测试入口与框架检查；界面、角色、背景检查分别在 `ui/`、`sprites/`、`backgrounds/` |
| `docs/` | 接口与素材规范；战斗、养成、界面、美术和课程资料分别归类 |
| `archive/` | 保留原始哈希的素材历史与独立参考工程，不参与游戏运行 |
| `.local/` | 本机截图与日志在 `artifacts/`，导出产物在 `build/`，旧安装包和检查记录在 `archive/`；不提交、不打包 |

## 角色动画资源

当前正式目录为 `assets/sprites/`（PNG）和 `assets/animations/characters/`（SpriteFrames、角色场景及图录）。共有 **96 个角色、55 套附属效果、682 个动作、1,169 张 PNG**；人类 33、怪物 35、灵宠 28。旅团名录自动读取完整人类目录，只有已绑定玩法数据的成员开放招募、升级和强化。

- `gallery_catalog.json` 是完整图录，`catalog.json` 保留早期图集目录供兼容。
- 将对应角色的 `animated_sprite.tscn` 拖入场景即可播放，或把 `sprite_frames.tres` 赋给已有 AnimatedSprite2D。
- 早期多帧图集保留原有效果；后期独立帧采用二倍精度，直接使用未加滤镜的 C 导出原色。正式场景自带缩放，逻辑体型与锚点不变。
- `asset_manifest.json` 记录图片哈希、动画规格与像素密度。旧素材及历史处理版本保存在 `archive/character_assets_20261026/`，不导入和打包。
- 制作流程与验证命令见 [素材处理工具](tools/sprite_cleanup/README.md)，目录职责及历史记录见 [美术资料索引](docs/animation/README.md)。
- 打开 `scenes/dev/previews/sprite_animation_preview.tscn` 按 F6，可独立选择角色、动作、镜像、缩放、暂停与倍速。

旧横向图集生成器用于兼容制作流程，不应覆盖当前双精度正式资源。

## 背景素材与横版示例

打开 `scenes/dev/previews/background_side_scroller.tscn` 按 F6，运行独立 1280×720 横版场景：
6000 像素的山间参道、神社与竹林、宿场町，包含四层视差、地面碰撞和角色动画。
使用 A/D 或方向键行走、空格跳跃、R 回到起点、G 查看素材图鉴（Esc 关闭）。
场景是美术搭建与移动示例，未接入战斗和存档，也不更改主游戏入口或桌面窗口配置。

`assets/backgrounds/originals/` 的 18 张原始透明 PNG 已整理为 98 个独立素材：
远景 16、中景 42、前景 19、城镇 15、装饰 6。目录导航见 [背景素材说明](assets/backgrounds/README.md)。

完整背景预览图和可编辑 Sketch 原稿见 [背景素材资料](docs/animation/background)。

- 将 `assets/animations/backgrounds/scenes/<分类>/*.tscn` 拖入场景即可摆放 Sprite2D；原点统一为物件底边中央。
- `static/` 保存原图的 AtlasTexture，`textures/` 保存引用动画帧图的 AnimatedTexture；静态和动画分开。
- 所有图片保存在 `assets/backgrounds/`，其中 `frames/` 是独立动画帧，`atlases/` 是完整动画图集。
- `assets/backgrounds/metadata/catalog.json` 记录名称、来源、切片区域、纹理和唯一场景路径。
- `assets/backgrounds/metadata/layout.json` 记录人工核对的分割区域。未使用规则网格，避免切断宽建筑；
  生成器只在各物件范围内按 Alpha 收紧区域，不改动原 PNG。部分剪影的原图顶部已截断，保留原样。

编辑示例场景中的 Far、Distant、Middle、Foreground 节点即可调整物件位置和视差。
背景物件默认只负责显示；示例的地面碰撞独立设置，建筑与树木不会自动成为障碍物。
添加新图集或修改分割范围后，重新生成资源（会覆盖生成的 `.tres` / `.tscn`）：

```sh
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd
godot --headless --path . --script tools/backgrounds/generate_background_assets.gd -- --check
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --path . scenes/dev/previews/background_side_scroller.tscn -- --smoke-test
```

macOS 可将 `godot` 替换为 `/Applications/Godot.app/Contents/MacOS/Godot`。
首次先导入 Godot 工程；图形自检截图保存在 `.local/artifacts/background-*.png`。

## 战斗开发工具

[地图编辑器与独立战斗测试台](tools/battle_lab) 支持JSON地图编辑、布阵和v28缓冲核心的1倍速测试。Windows双击 `tools/battle_lab/launch.cmd`，或运行 `.\tools\battle_lab\Start-BattleLab.ps1`；正式游戏入口保持不变。

旧 PvE 关卡编辑器和测试器分别使用 `tools/pve/Start-PveEditor.cmd`、`tools/pve/Start-PveTester.cmd`，示例关卡与布阵在 `data/pve/`。它们保留波次、复活和旧版圆形核心，用于独立开发验证；不会替换主游戏的 v28 远征模型或读写玩家存档。对应历史交接资料在 `archive/docs/pve-legacy/`。

运行全部战斗与开发工具检查：`python3 tools/check_battle_integration.py --godot <Godot可执行文件路径>`。结果保存在 `.local/artifacts/battle-integration/`。

## 检查

```powershell
.\tools\Start-Game.ps1 -Test
.\tools\Start-Game.ps1 -SmokeTest
```

测试使用独立存档；截图输出到 `.local/artifacts/`。鼠标检查要求桌面解锁且游戏窗口无遮挡。`godot --path . -- --smoke-test --keyboard-smoke` 可检查键盘流程和渲染，不替代鼠标验收。

界面冒烟测试会开**真实窗口**逐个点按钮，因此带 300 秒看门狗：超时无条件退出，跑完自动清掉本次的临时存档，不会留下点了没反应的窗口。测试用例中途抛错时协程不会走到 `quit()`，这是看门狗存在的唯一理由。

## 存档与导出

进度每 10 秒、手动保存和正常退出时写入 `user://expedition_v1.json`，保留 `.bak` 备份。Windows 通常位于 `%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\`。新旅团会先独立备份；显示偏好保存在同目录 `interface_settings.cfg`。

安装 Godot 同版本导出模板后，使用 `Windows Desktop` 预设：

```powershell
New-Item -ItemType Directory -Force .local/build/windows
godot --headless --path . --export-release 'Windows Desktop'
```

`.godot/`、`.tools/` 及 `.local/` 内的本地产物不提交。许可证见 [LICENSE](LICENSE)。

场景与营地编辑入口见 [场景导航](scenes/README.md)，成就系统见 [成就说明](docs/gameplay/ACHIEVEMENTS.md)。
