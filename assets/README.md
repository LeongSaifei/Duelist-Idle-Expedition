# assets/ 素材目录导航

本目录只存放正式运行时所需的素材与渲染资源，完整规则与搬迁清单见 [素材整理规范](../docs/ASSET_ORGANIZATION.md)，自动校验门禁为 `python3 tools/check_asset_layout.py`。

## 顶层目录（白名单 11 项，禁止新建未登记目录或散放文件）

| 目录 | 职责 | 内部结构约定 |
| --- | --- | --- |
| `audio/` | 音频总线配置与外部音乐/拟音资产 | `default_bus_layout.tres` 及按轨道归档的音频资产 |
| `battle/` | 战斗棋盘主题与战斗着色器 | `map_themes/`（主题图集与 JSON 清单）、`shaders/`（战斗 `.gdshader` / `.gdshaderinc`） |
| `camp/` | 本阵庭院、室内与历书素材 | `main_hall/`、`storehouse/`、`teahouse/`（纯室内图）、`shaders/`（全部营地与历书着色器）、`styles/`（营地样式） |
| `characters/` | 正式角色动画与图录（100 名） | `Humans/`、`Monsters/`（按角色实体同放 PNG、SpriteFrames 与场景） |
| `expedition/` | 远征卷轴地图与远征着色器 | `map/`（区域清单与分层图集）、`shaders/`（远征着色器） |
| `fonts/` | 字体源文件、运行时子集与配置 | `mincho/`、`numerals/`、`plaque/`、`wenkai/`、`profiles/`、`runtime/`（详见 [字体说明](fonts/README.md)） |
| `forge/` | 锻造坊页面素材 | `interior/`（室内与图集）、`closeup/`（特写台面）、`shaders/`（锻造着色器） |
| `icons/` | 全仓登记图标与七档尺寸图集 | 按用途分包与 `_generated/` 自动索引（详见 [图标指南](icons/README.md)） |
| `residence/` | 居所大厅页面素材 | `interior/`（楼层室内与坐垫）、`shaders/`（居所着色器） |
| `shop/` | 商铺与行囊页面素材 | `interior/`（商铺室内）、`closeup/`（案台特写与器物）、`shaders/`（商铺与行囊着色器） |
| `ui/` | 共享主题、控件样式、纹理与通用界面着色器 | `game_theme.tres`、`controls/`、`journal/`、`textures/`、`materials/`（共享纸面/图鉴/设置着色器） |

## 校验命令

```sh
python3 tools/check_asset_layout.py
python3 tools/check_export_budget.py
```
