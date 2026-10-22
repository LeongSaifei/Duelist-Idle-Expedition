# Duelist-Idle-Expedition · 远征旅团

Windows 桌面放置游戏，Godot 4.7.2 / GDScript。当前为 v0.1 界面框架，保留原型养成功能；关卡选择、战斗、PvP 联网和正式美术待成员接入。

成员对接见 [接口清单](docs/INTERFACES.md)。仓库说明文档仅保留本 README 和接口清单，未经明确允许不新增文档。

## 启动

双击 `Start-Game.cmd`。优先使用项目内 `.tools/Godot-4.7.2/` 的引擎；缺失时查找 `GODOT_PATH` 和系统 PATH，再自动下载并校验固定版本。首次准备需要联网。

也可用 Godot 4.7.2 标准版导入 `project.godot`，按 F5 运行。中文字体优先使用 Microsoft YaHei。

```powershell
.\tools\Start-Game.ps1 -Editor
.\tools\Start-Game.ps1 -GodotPath 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
```

## 操作与当前范围

- CAMP／BATTLE 在营地上沿正中，金币／木材在右上角；点击设施打开独立管理窗口。
- 左侧：悬浮窗、保存、眼睛隐藏／恢复。右侧：拖动、设置、电源退出。
- 按 1—6 切换页面，Esc 关闭弹窗或管理窗口；关闭面板和隐藏营地不暂停产出。
- 已接通招募、升级、上下阵、原型装备强化、营地扩建及离线收益；没有独立装备背包。
- 远征准备和 PvP 提供界面入口，未接入的按钮禁用。启动、读档、切页和调整成员均不开始战斗。
- 风景、设施剪影和角色展示为占位，可通过接口替换。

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
| `assets/`、`scenes/` | 素材与场景 |
| `tests/`、`tools/` | 检查与启动工具 |

## 新增角色素材分类

本次仅整理素材，没有生成动画、切帧、抠图、缩放或修改游戏场景。
整理后的副本位于 `assets/sprites/library/`，保留原图的像素、透明通道及文件格式；
统一目录和文件名为小写下划线，动作名保留来源含义（如 `move`、`run`、`hurt`、`hit`），不假定它们完全等价。

| 目录 | 内容 |
| --- | --- |
| `assets/sprites/library/humans/` | 骑士、巫医、节日人类角色 |
| `assets/sprites/library/animals/` | 动物及幻想动物，按物种和变体归类 |
| `assets/sprites/library/monsters/` | 石怪、Gollux、骷髅、头骨、史莱姆、雪人 |
| `assets/sprites/library/mounts/horse/` | 马身 I／II、缰绳、骑手组件，分别保留 |
| `assets/sprites/library/effects/` | 独立特效图集，按所属分类、角色和变体归档 |
| `assets/reference/characters/concepts/` | 75 张 JPEG 设定图：英雄 26、Boss 6、敌人 23、NPC 20 |
| `assets/reference/characters/overviews/` | 15 张整套总图，保留原始组合布局 |
| `assets/reference/characters/previews/` | 11 张 GIF 来源预览 |
| `assets/reference/characters/instructions/` | 原作者的坐骑组件说明 |

共归档 288 个来源文件：167 张角色动作 PNG、19 张特效 PNG，以及 102 个参考／说明文件。
人类、动物、怪物按素材形态归类，不决定其游戏阵营，也不表示已经接入游戏。
骑手放在坐骑组件中；Golem 的有甲／无甲、雪人 A—G 和驯鹿变体分别保存，避免混用。

`assets/sprites/library/catalog.json` 逐文件记录原路径、整理后路径、分类、图像尺寸、字节数和 SHA-256。
`source` 字段用于追溯整理前的 `assets/sprites/new/` 路径；该原始收件目录仍保留在本机，不重复提交。
参考目录带 `.gdignore`，不会作为 Godot 运行资源导入。JPEG 中的洋红底姿态、技能和表情图按设定参考处理。

**后续使用前仍需按素材检查布局**：四方向图集、单行长条和多行图集并存；
同一角色不同动作的帧宽也可能不同。`Full`／`Base`／`Complete` 总图保存在参考目录，
不应将整张图片直接当作一个动作。当前清单仅记录整张图片尺寸，不宣称已经确定切帧参数。

## 角色动画资源

`assets/sprites/Humans`、`Monsters`、`Familiars` 的 331 张动作图集已生成
38 套角色动画，共 1933 帧。资源位于 `assets/animations/characters/<分类>/<系列>/<角色>/`：

角色清单、思维导图、预览图及可编辑原稿见 [角色素材资料](docs/ANIMATION/sprite/)。

- 将 `animated_sprite.tscn` 拖入场景，即可使用 AnimatedSprite2D，默认循环播放 `idle`。
- 也可以将 `sprite_frames.tres` 赋给已有 AnimatedSprite2D 的 Sprite Frames 属性。
- 动作名称为 `idle`、`attack1`、`run_fast`、`idle_transformed` 等；用 `play("attack1")` 播放。
  单次动作完成后的切换由使用方控制；投射物和特效供独立特效节点使用。
- 打开 `scenes/sprite_animation_preview.tscn` 按 F6，可选择角色、动作、暂停、重播、镜像、缩放和倍速。
  这是独立预览窗口，启动时使用普通 1280×800 窗口，不继承主游戏的桌面停靠尺寸。

图集通过 AtlasTexture 引用，保留原始透明画布。长方形角色与投射物使用明确的帧尺寸；
帧尺寸、播放速度和循环规则在 `tools/sprite_animation_settings.json` 配置，完整清单见
`assets/animations/characters/catalog.json`。默认 10 FPS，待机和死亡 8 FPS，跑步 12 FPS；
这些是可调整的预览初值，不是素材作者提供的逐帧时长。待机、移动等循环，攻击、受击、死亡等播放一次。

使用 Python 3 标准库重新生成；生成文件的修改会被覆盖，应通过设置文件调整：

```sh
python3 tools/generate_sprite_animations.py
python3 tools/generate_sprite_animations.py --check
godot --headless --path . --script tests/sprites/test_sprite_animations.gd
godot --path . scenes/sprite_animation_preview.tscn -- --smoke-test
```

首次先导入 Godot 项目。macOS 可将 `godot` 替换为 `/Applications/Godot.app/Contents/MacOS/Godot`。
预览自检遍历全部动作并保存 `artifacts/sprite-animation-preview.png`。新素材按
`assets/sprites/<分类>/<系列>/<角色>/` 放置；非整除图集需显式配置帧尺寸。
删除角色后手动清理其旧生成目录。

## 背景素材与横版示例

打开 `scenes/background_side_scroller.tscn` 按 F6，运行独立 1280×720 横版场景：
6000 像素的山间参道、神社与竹林、宿场町，包含四层视差、地面碰撞和角色动画。
使用 A/D 或方向键行走、空格跳跃、R 回到起点、G 查看素材图鉴（Esc 关闭）。
场景是美术搭建与移动示例，未接入战斗和存档，也不更改主游戏入口或桌面窗口配置。

`assets/backgrounds/` 的 18 张透明 PNG 已整理为 98 个独立素材：
远景 16、中景 42、前景 19、城镇 15、装饰 6。资源在 `assets/backgrounds/godot/<分类>/`：

完整背景预览图和可编辑 Sketch 原稿见 [背景素材资料](docs/ANIMATION/background/)。

- 将 `.tscn` 拖入场景即可摆放 Sprite2D；原点统一为物件底边中央。
- 同名 `.tres` 为 AtlasTexture，保留原 PNG 透明度并使用最近邻过滤，无需白底去色材质。
- `catalog.json` 记录名称、来源、切片区域、纹理和场景路径。
- `assets/backgrounds/layout.json` 记录人工核对的分割区域。未使用规则网格，避免切断宽建筑；
  生成器只在各物件范围内按 Alpha 收紧区域，不改动原 PNG。部分剪影的原图顶部已截断，保留原样。

编辑示例场景中的 Far、Distant、Middle、Foreground 节点即可调整物件位置和视差。
背景物件默认只负责显示；示例的地面碰撞独立设置，建筑与树木不会自动成为障碍物。
添加新图集或修改分割范围后，重新生成资源（会覆盖生成的 `.tres` / `.tscn`）：

```sh
godot --headless --path . --script tools/generate_background_assets.gd
godot --headless --path . --script tools/generate_background_assets.gd -- --check
godot --headless --path . --script tests/backgrounds/test_background_assets.gd
godot --path . scenes/background_side_scroller.tscn -- --smoke-test
```

macOS 可将 `godot` 替换为 `/Applications/Godot.app/Contents/MacOS/Godot`。
首次先导入 Godot 工程；图形自检截图保存在 `artifacts/background-*.png`。

## 检查

```powershell
.\tools\Start-Game.ps1 -Test
.\tools\Start-Game.ps1 -SmokeTest
```

测试使用独立存档；截图输出到 `artifacts/`。鼠标检查要求桌面解锁且游戏窗口无遮挡。`godot --path . -- --smoke-test --keyboard-smoke` 可检查键盘流程和渲染，不替代鼠标验收。

## 存档与导出

进度每 10 秒、手动保存和正常退出时写入 `user://expedition_v1.json`，保留 `.bak` 备份。Windows 通常位于 `%APPDATA%\Godot\app_userdata\远征旅团 · Expedition Guild\`。新旅团会先独立备份；显示偏好保存在同目录 `interface_settings.cfg`。

安装 Godot 同版本导出模板后，使用 `Windows Desktop` 预设：

```powershell
New-Item -ItemType Directory -Force build/windows
godot --headless --path . --export-release 'Windows Desktop'
```

`.godot/`、`.tools/`、`artifacts/`、`build/` 不提交。许可证见 [LICENSE](LICENSE)。
