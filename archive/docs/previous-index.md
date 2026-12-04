# 项目文档索引

本页区分当前实现规范和历史制作记录。运行及启动入口见 [项目 README](../../README.md)。

## 当前界面

| 文档 | 内容 |
| --- | --- |
| [场景编辑与组件结构](../../docs/UI/scene-editing.md) | Godot 可编辑场景、共用 CharacterBrowser、统一旅团整备、信号和控制器职责 |
| [角色图鉴](../../docs/UI/character-codex.md) | 全角色图录、动画演示、档案与资料来源 |
| [界面美术方向](../../docs/UI/design-principles.md#主题与控件) | 全界面武士绘卷主题、透明营地建筑与镶饰 |
| [字体规范](../../docs/UI/design-principles.md#字体) | Ronin UI 数字英文、方正像素中文、字号与应用方式 |

当前旅团只有一个整备页。左侧筛选与出阵快捷选择，中间动画展示，右侧招募、修习和兵装强化；不再维护独立锻造页或四套重复导航。与图鉴共用索引、预览与资料栏组件，修习/兵装共用培养操作组件。

## 美术素材

- [素材整理规范](../../docs/animation/assets.md)：图片与 Godot 动画资源的目录职责、命名、移动流程和自动检查。

- [美术资料索引](../../docs/ANIMATION/README.md)：角色与背景目录、正式资源入口和历史说明。
- [素材处理工具](../../tools/sprite_cleanup/README.md)：C 方案二倍精度、统一调色、锐化、发布及验证命令。
- [当前贴图约定](../../assets/sprites/README.md)：逻辑尺寸与像素密度。
- [旧素材归档](../README.md)：历史源文件、处理版本和完整性清单。

## 玩法与模块接口

- [成员接口清单](../../docs/development/api/integration.md)
- [养成系统](../../docs/gameplay/GROWTH_SYSTEM.md)
- [成就](../../docs/gameplay/ACHIEVEMENTS.md)
- [战斗 API](../../docs/gameplay/battle/BATTLE_CORE_API.md)、[V28 说明](../../docs/gameplay/battle/BATTLE_CORE_V28.md)
- [战斗缓冲设计](../../docs/gameplay/battle/BATTLE_CORE_BUFFERING.md)、[验收](../../docs/gameplay/battle/BATTLE_CORE_BUFFERING_ACCEPTANCE.md)

`reviews/DESIGN_REVIEW_2026-10-23.md` 和 `ANIMATION/sprite/generated_*.md`、`regenerated_*.md` 是对应日期的历史记录。其中的旧输出路径、角色数量及制作参数不代表当前运行配置，以本索引链接的当前规范和正式图录为准。

## 课程资料

`coursework/` 保存 C1 组需求规格说明书的 Word、PDF 及往年样例；课程文件与游戏开发接口分开保存。

## 提交与本地文件

提交正式运行资源、共用组件、处理工具、图录、校验清单、必要原始素材归档和制作文字记录。`.local/`、`.tools/`、Python 缓存和 concepts 内的高清 PNG 保留本地；后者不是运行依赖，重建时需另行准备母图。独立参考工程位于 `archive/references/`，不会被主工程导入或打包。
