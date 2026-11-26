# 文档导航

[项目首页](../README.md) · [版本说明](RELEASE_NOTES.md) · [场景导航](../scenes/README.md)

## 按任务查找

| 想做什么 | 入口 |
| --- | --- |
| 启动游戏、配置引擎、导出应用、找存档 | [启动与导出](development/getting-started.md) |
| 了解代码和场景分别放在哪里 | [工程目录](development/project-structure.md) |
| 运行自动检查、界面检查和专项验证 | [检查与验收](development/testing.md) |
| 对接玩法、远征、数据与存档 | [接口清单](INTERFACES.md) |
| 修改营地、旅团界面、主题、字体和动效 | [界面文档](UI/README.md) |
| 查养成、成就与营地天气规则 | [玩法文档](gameplay/README.md) |
| 查战斗接口、表现、地图主题与工具 | [战斗文档](battle/README.md) |
| 查角色表、制作记录和背景设计 | [动画与美术资料](animation/README.md) |
| 新增、生成、移动或重命名素材 | [素材整理规范](ASSET_ORGANIZATION.md) |
| 查停用素材、历史快照与归档清单 | [素材归档总录](../archive/README.md) |
| 查近期改动与过去的交付记录 | [版本说明](RELEASE_NOTES.md) |

## 目录职责

- `development/`：启动、导出、工程结构和检查方法。
- `UI/`：当前界面设计与维护指南；目录名保留既有大小写，早期历史预览图已归档至 `archive/ui/legacy_doc_previews_20261127/`。
- `gameplay/`：养成、经济、成就与营地天气规则。
- `battle/`：战斗接口、核心说明、战斗表现、地图主题与编辑器、性能摘要和验收记录。
- `animation/`：角色与背景的设计、制作资料；正式运行图片与动画资源放在 `assets/`。
- `releases/`：按日期保存的历史交付记录。
- 根目录保留本导航、接口清单、素材规范和版本摘要，作为稳定入口。

## 维护约定

一个主题优先维护一份正文，其他 README 提供导航。新增文章放入对应分类，并补充该分类 README 的链接。根 README 只保留项目简介、快速启动和主要入口。

正文描述当前实现；历史方案、性能样本和批次记录明确标注日期或适用版本。资源数量以图录和清单为准，不在多个入口重复写容易过期的数字。截图仅作视觉参考，运行界面与源码决定当前行为。

文档内使用相对链接，移动文章同时更新引用。不要为了整理文章移动 `animation/sprite/concepts/` 的母图、生成记录与相对路径，或改写历史哈希。素材变更遵循 [素材整理规范](ASSET_ORGANIZATION.md)。
