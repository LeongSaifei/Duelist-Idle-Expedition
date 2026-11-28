# 图标目录与扩展指南

[素材整理规范](../../../docs/ASSET_ORGANIZATION.md) · [资源图标说明](../../../docs/UI/resource-icons.md) · [设计理念与视觉规范](../../../docs/UI/design-principles.md)

按“制作阶段 → 用途”组织。`source/` 保存原图，`frames/` 保存游戏使用的帧图集 / 标准化静态图片；同一图标在两边使用相同的分类与 ID。Godot 动画定义放在 `assets/animations/icons/`。

```text
icons/
├── README.md
├── source/
│   ├── catalog.json               ID、分类、原图与帧图路径索引
│   ├── manifest.json              ID → 中文名称
│   ├── resources/                 金币、材料、收获行囊
│   ├── combat/                    战斗属性、兵装与魔物（历史 `familiar` / `accessory` 已归档）
│   ├── camp/                      营地、成员、招募与成长
│   ├── controls/                  搜索、翻页、播放、确认等操作
│   ├── system/                    设置、窗口、存档与记录
│   ├── expedition/                远征操作 SVG、地标原图与提示词
│   ├── achievement_categories/    成就分类原图与提示词
│   ├── achievements/              成就徽章、生成原图与独立清单
│   ├── application/               应用、菜单栏与平台图标
│   └── almanac/                   月历小徽与岁时印章图集
└── frames/
    ├── manifest.json              ID → 图片、动作、尺寸与时长
    ├── resources/ combat/ camp/ controls/ system/
    ├── expedition/                远征按钮帧图集及静态地标图集
    └── achievement_categories/    标准化成就分类图片
```

## 分类索引

| 目录 | 用途 | 选择原则 |
| --- | --- | --- |
| [resources](source/resources/README.md) | 8 种货币 / 材料与收获行囊 | 资源本体与收益展示 |
| [combat](source/combat/README.md) | 属性、装备、战技、切磋、魔物（历史 `familiar` / `accessory` 已归档） | 表示战斗概念 |
| [camp](source/camp/README.md) | 本阵、营火、锻造、成员、编队、招募、成长 | 营地与成员管理 |
| [controls](source/controls/README.md) | 查询、导航、确认、关闭、播放、房间操作 | 多界面共用的操作 |
| [system](source/system/README.md) | 设置、窗口、存档、指南、目录、记录 | 应用 / 窗口与档案管理 |
| [expedition](source/expedition/README.md) | 出征、地图、重试、撤离与地标 | 远征专属概念 |
| [achievement_categories](source/achievement_categories/README.md) | 成就界面的五个分类 | 分类筛选；不用于成就徽章 |
| [achievements](source/achievements/README.md) | 独立成就徽章与原图 | 每条成就的专属美术 |
| [application](source/application/README.md) | 桌面应用及菜单栏 | 项目与系统集成，不加入按钮动画库 |
| [almanac](source/almanac/README.md) | 月历、预报、营地时令通知与图鉴岁时卷 | 14×14 小徽和 24×24 印章 PNG 图集 |

同一 ID 只有一份原图，可以被多处引用；不为不同页面复制同一个图标。分类按图标的主要含义选择。新增风格不是新增目录的理由。

## 深浅承载面单源适配（禁止复制深色文件）

不要在磁盘上新增 `dark/` 子目录或复制第二套深色 SVG / PNG 动画图集。深色承载面（烟墨玻璃顶条、胡桃木顶栏、朱漆战令木札、暗木战场 HUD、`PrimaryButton`）统一通过运行时像素适配层 `scripts/views/shared/icon_surface.gd` 从同一份 `48×48` 静态图与 16 帧动画派生并全局缓存：

- `UI.icon(id, &"dark")` / `UI.set_icon_surface(ctrl, &"dark")`：按语义自动分流——系统/操作类符号走 **`&"dark_ivory"`**（4 阶象牙蒔絵浮雕），资源/建筑/战斗/图鉴/远征物象走 **`&"dark_color"`**（矿彩暗部提亮 + 柔化棕墨边 + `1px` 安全边内暖纸微背光）。
- 浅色和纸面继续使用默认 `&"light"` 透传原图，零额外开销；严禁使用 `icon_normal_color` 乘法染色企图把深墨轮廓变亮。详见 [设计理念与视觉规范](../../../docs/UI/design-principles.md)。

## 路径和清单约定

- [source/catalog.json](source/catalog.json) 是通用 SVG、成就分类和远征地标的路径索引，当前登记 118 个 ID，包括 62 个按钮 / 资源 SVG、5 个成就分类、50 个逐关远征地标与 1 张地标接触表。`category` 指定分类；`source` 相对 `source/`，`frames` 相对 `frames/`，都写成 `分类/文件名`。
- [source/manifest.json](source/manifest.json) 保留相同 ID 的中文名称。[frames/manifest.json](frames/manifest.json) 的 `atlas` 与 `source` 也分别相对这两个根目录，不能按 JSON 所在子目录再次拼接。
- `achievements/` 与 `application/` 是显式登记的独立素材包，各自维护现有 `manifest.json`；不把徽章 / 应用图片混入按钮动画库。
- 成就分类补充元数据在 [frames/achievement_categories/manifest.json](frames/achievement_categories/manifest.json)；地标区域、锚点及原图哈希在 [frames/expedition/landmarks.json](frames/expedition/landmarks.json)。
- `.import` 紧邻对应图片；移动时一起移动并保留 UID，同时更新 `source_file`、缓存路径及所有引用。不要把 Theme、StyleBox 或 Godot 动画资源放入图片目录。

## 新增一个通用 SVG 图标

1. 选择已有分类和稳定英文 ID。在 `source/catalog.json` 的 `icons` 中登记路径，例如 `category: resources`、`source: resources/new_material.svg`、`frames: resources/new_material.png`。新建分类时同时补充 `categories` 与两边的分类说明。
2. 在 `tools/icons/generate_samurai_icons.py` 增加具名 SVG 部件与中文名称；在 `tools/icons/build_samurai_icon_animations.py` 增加对应动作和时长。两者通过 `tools/icons/icon_paths.py` 读取索引，未登记 ID 会直接报错。
3. 在 `scripts/views/shared/ui_theme.gd` 的 `ICONS` 中增加正式 SVG 的静态 `preload`，业务界面通过 `UI.icon(id)` / `UI.button_icon()` 使用；同步更新分类 README 的文件表。
4. 执行下方重建、导入与验证。检查 18 / 24px 静态图和悬停动作，确认透明边缘、首尾一致、禁用与减少动态效果正确。

通用 SVG 使用 24×24 设计网格、2× 导入密度；动画为 4×4 布局的透明 192×192 PNG、16 个 48×48 帧、单次播放。只移动图标部件，不移动文字、命中区域或营地建筑。

## 其他图标类型

- 成就分类：原图放 `source/achievement_categories/`，提示词维护同目录 `prompts.json`，在路径索引登记 ID，然后执行 `tools/icons/build_achievement_categories.py`。标准化图片为 96×96、48px 设计网格。
- 远征地标：原图放 `source/expedition/`，执行 `tools/icons/build_expedition_landmarks.py`（2026-11-27 起的将棋木棋源图由 `tools/icons/generate_shogi_landmarks.py` 生成；更早的旧版地标提示词 `landmarks.{camp,expansion}-prompts.json` 已归档至 `archive/ui/retired_expedition_shaders_and_prompts_20261128/`）。50个逐关地标及母版在索引登记。共用图集为5×10个192×192像素帧，脚底锚点(96,176)，保留原图颜色、近邻采样及二值透明。首次提取分图可追加`--extract-sheet`，普通重建保留独立原图修改。
- 成就徽章和应用图标：沿用各自目录 README 中的输入、生成器与清单，不运行通用 SVG 生成器处理它们。
- 历史版本放 `archive/`；录屏、构建中间文件和检查截图放 `.local/artifacts/`。

## 重建与验证

以下命令从仓库根目录执行，`Godot` 替换为本机引擎路径。通用图标工具无需 Python 第三方包。

```sh
python3 tools/icons/generate_samurai_icons.py
python3 tools/icons/build_samurai_icon_animations.py
Godot --headless --path . --script tools/icons/compile_pixel_icons.gd
python3 tools/test_asset_layout.py
python3 tools/check_asset_layout.py
Godot --headless --path . --editor --import --quit
Godot --headless --path . --script tests/test_runner.gd
Godot --path . -- --smoke-test --keyboard-smoke
```

全站通用图标、成就徽章与气象/季节图标统一使用 `TEXTURE_FILTER_NEAREST` 近邻像素采样（见 [设计理念与视觉规范](../../../docs/UI/design-principles.md)）；旧栅格化脚本 `tools/icons/rasterize_samurai_icon_animations.gd` 保留兼容。独立静态图片编译器需要 Pillow，可使用 `uv run --with pillow python tools/icons/build_achievement_categories.py`、`uv run --with pillow python tools/icons/generate_shogi_landmarks.py` 或 `uv run --with pillow python tools/icons/build_expedition_landmarks.py`。不要为目录整理重画原图。

原生静态图表：`Godot --path . --script tools/icons/preview_samurai_icons.gd`。原生动画预览：`Godot --path . --script tools/icons/preview_samurai_icon_animations.gd`，追加 `-- --focus` 查看资源与常用按钮。预览输出位于 `.local/artifacts/icon-redesign/`。

完整目录约束见 [素材整理规范](../../../docs/ASSET_ORGANIZATION.md)。
