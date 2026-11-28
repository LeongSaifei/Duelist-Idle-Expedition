# 素材整理规范

[文档首页](README.md) · [工程目录](development/project-structure.md) · [检查与验收](development/testing.md)

本文件是本仓库新增、移动、生成、引用素材时的统一目录规范。先检查已有目录及本文件，再确定输出位置；不要根据口头名称或记忆另建近似目录。

## 1. 图片素材与 Godot 动画资源分开

| 类别 | 正式位置 | 存放内容 |
| --- | --- | --- |
| 图标原图 | `assets/ui/icons/source/` | 原始 SVG、静态 PNG 等图片，静态图标清单及对应 `.import` |
| 图标动画图片 | `assets/ui/icons/frames/` | PNG 帧图集或序列帧、动作素材清单及对应 `.import` |
| 图标 Godot 动画 | `assets/animations/icons/` | `SpriteFrames`、`AnimatedTexture`、关联 `AtlasTexture` 等 `.tres` / `.res`，必要的动画组件场景 |
| 角色图片 | `assets/sprites/` | 按类别、系谱、角色、动作组织的正式 PNG |
| 角色 Godot 动画 | `assets/animations/characters/` | SpriteFrames、可复用角色场景、角色图录及动画元数据 |
| 背景图片 | `assets/backgrounds/` | 原图、参考图、制作源图、帧图片、图集、预览与图片元数据，各自分目录 |
| 背景 Godot 动画 | `assets/animations/backgrounds/` | 静态纹理定义、动画纹理定义和可复用动画场景 |
| UI 主题与样式 | `assets/ui/` 中相应样式目录 | Theme、StyleBox 等非动画资源；不能仅因后缀是 `.tres` 就搬进动画目录 |
| 战斗背景 Shader | `assets/shaders/battle/` | `.gdshader`、共享 `.gdshaderinc` 与使用说明；不放入图片或动画资源目录 |
| 字体 | `assets/fonts/` | 字体原文件、运行封装与角色配置，按各自子目录保存 |
| 制作与生成工具 | `tools/backgrounds/`、`tools/icons/`、`tools/fonts/`、`tools/ui/`、`tools/sprite_cleanup/` | 绘制、编译、生成与预览脚本；通用启动和目录检查保留在 `tools/` 根目录 |
| 历史素材 | `archive/` | 被替代的源图和历史版本，不作为当前运行依赖 |
| 临时与检查输出 | `.local/artifacts/`、`.local/outputs/` | 中间构建数据、临时帧截图与本地检查结果，不作为运行依赖 |

**动画资源目录统一拼写为 `assets/animations/`，使用复数。禁止创建 `assets/animation/`。** `docs/animation/` 是历史美术资料目录，不作为运行素材目录。

按素材的用途分类，不只看文件后缀。例如 `.tres` 可以是 UI 样式、字体配置或动画资源，分别留在自己的业务目录；PNG 即使包含动画帧，依然是图片素材，应放在相应图片目录。

角色独立编号帧保留完整原图。Godot 的角色帧导入器把可见区域及边缘像素存入运行纹理，并记录原画布尺寸、裁切位置和可见边界。角色发布工具会为新帧配置导入器。手动添加编号帧后可运行 `python tools/sprite_cleanup/configure_pose_imports.py`，再执行 Godot 导入。传统整张动作图继续使用其原有的分帧区域。

## 2. 图标目录的最终结构

```text
assets/
├── ui/icons/
│   ├── README.md                  分类索引和扩展步骤
│   ├── source/
│   │   ├── catalog.json           ID、分类和原图 / 帧图路径
│   │   ├── manifest.json          ID 与中文名称
│   │   ├── resources/ combat/ camp/ controls/ system/ expedition/
│   │   ├── achievement_categories/
│   │   ├── achievements/          独立徽章包
│   │   ├── application/           独立应用图标包
│   │   └── almanac/               独立历书小徽与岁时印章包
│   └── frames/
│       ├── manifest.json          图片与动画元数据
│       └── 与 source 对齐的用途分类目录
└── animations/icons/
    ├── README.md
    └── icon_animations.tres
```

- `source/` 与 `frames/` 保留制作阶段分工，下面再按用途分类；原图 / 帧图使用同一分类和稳定 ID，不在根目录散放图片。每个用途目录应有 README。
- 通用 SVG、成就分类和远征地标在 `source/catalog.json` 中登记 `category`、`source`、`frames`。后两项分别相对 `source/` 与 `frames/`，格式为 `分类/文件名`。生成器统一通过 `tools/icons/icon_paths.py` 读取路径。
- `source/manifest.json` 记录相同 ID 的中文名称；`frames/manifest.json` 的 `atlas` 相对 `frames/`，`source` 相对 `source/`，包含分类前缀。补充清单放在其分类目录，但仍遵守同样的根目录相对路径规则。
- 成就徽章 `source/achievements/`、应用图标 `source/application/` 与历书小徽和岁时印章 `source/almanac/` 是索引中显式声明的独立包，继续维护各自的清单与规格，不加入通用 SVG 动画库。
- 当前只有一套通用图标，不增加 `icons/samurai/` 等风格前缀。分类按含义选择，同一图标不因跨页面使用而复制多份。
- Godot 动画定义引用分类目录内的图片，不把图片复制到 `assets/animations/icons/`。
- `.import` 紧邻图片并保留 UID；路径变化要同步更新导入源路径、缓存目标和运行引用。帧顺序、循环、时长、像素密度、锚点与透明背景不因整理目录而改变。
- 分类规则、注册示例、各类型生成器与维护命令见 [图标目录指南](../assets/ui/icons/README.md)。

## 3. 命名和原始文件

- 新资源使用稳定、描述用途的英文 ID，例如 `weapon.svg`、`weapon.png`；源图与帧图集使用同一 ID 便于关联。
- 原图、运行帧、制作中间结果和历史版本各自分开；不要用复制文件或随意追加 `final2` 代替清楚的目录与清单。
- 保留已有角色、背景的类别、动作名称和尺寸约定。不要在整理路径时改动画帧序、循环、播放速度、像素密度、锚点或业务含义。
- PNG 等正式图片保留必要透明通道。营地建筑背景必须透明，牌匾图标动画不改变建筑主体或点击区域。
- 当前素材目录只保留正式运行所需内容。历史版本放归档，检查截图和构建中间数据放检查输出目录，长期审阅示例按现有文档或素材预览目录保存。
- `.DS_Store` 等操作系统元数据不属于素材，不得加入 Git 或归档哈希清单。`.gitignore` 不会停止跟踪已经入库的文件，发现时需移出版本管理及清单；正式素材的原始哈希必须保留。

## 4. 移动素材时必须一起更新的内容

1. 检查目标目录是否已经存在、是否有同名资源；优先复用既有分类，不能覆盖未确认来源的同名文件。
2. 移动图片及其 `.import`；移动有 `.uid` 的资源/脚本时带上对应文件。保持已有 UID 身份，不为路径整理随意重新生成 UID。
3. 更新 `preload`、`load`、`res://`、`.tscn`、`.tres`、清单以及路径常量中的全部引用。
4. 同步修改生成工具的输出目录、编译脚本、预览工具、测试路径与 README。只改现有文件而不改生成工具，会在下次重建时重新混放。
5. 图片路径改变后，更新其导入源路径及缓存目标，由 Godot 重新导入；不提交 `.godot/` 导入缓存。生成工具也必须保留正确的导入设置。
6. 检查原路径是否已经清空并移除空的错误目录；仓库中不能同时保留单复数或大小写近似的两套正式路径。
7. 搜索残留旧引用，执行目录规范检查、Godot 导入和回归测试。若需要合并提交，确认最终目录结构、测试结果与 Git 工作区状态。

## 5. 验证与防回归

先执行目录检查，它不依赖 Godot 或第三方 Python 包：

```sh
python3 tools/check_asset_layout.py
```

该检查会拒绝单数错误目录、图标图片与 Godot 资源混放、过时的活动路径引用、错误的图片导入源路径，以及清单与素材文件不一致。已接入 GitHub Actions，在 Godot 导入之前执行。

目录或运行资源发生改变后，还需要执行：

```sh
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . -- --smoke-test --keyboard-smoke
```

引擎可执行文件名按本机安装位置调整。测试使用隔离存档；不要为了截图或检查加载、覆盖玩家存档。

仓库根目录的 `AGENTS.md` 要求后续处理素材前先读本规范，并在变更后执行检查。目录规则变更时应同时更新本文件、目录检查与相关工具，避免出现多份相互矛盾的约定。

## 6. 游戏组合场景

`scenes/` 的目录导航见 [场景导航](../scenes/README.md)。根目录只保留 `main.tscn`；营地布局放 `scenes/camp/`，界面窗口、业务页面和复用组件分别放 `scenes/ui/windows/`、`scenes/ui/pages/`、`scenes/ui/components/`，预览 / 调试工具放 `scenes/dev/`。正式界面的组合根为 `scenes/ui/game_view.tscn`。

素材包自带的角色、背景动画场景仍放 `assets/animations/` 中的既有分类。移动游戏场景需要保留 UID、节点资源 ID、布局和已有子场景覆盖，只更新文件位置及相关路径；同步更新运行引用、测试、生成工具和文档，再执行本文件第 5 节的验证。
