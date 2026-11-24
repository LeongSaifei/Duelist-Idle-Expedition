# 战斗与开发工具

[文档首页](../README.md) · [模块接口](../INTERFACES.md)

## 当前接入与工具

| 文档 | 内容 |
| --- | --- |
| [远征整备与行军绘卷](../UI/expedition-preparation.md) | 准备地图、关卡简报、出战角色卡与资源加载流程 |
| [当前战斗接入](integration.md) | 正式远征、v28 实验室和旧 PvE 的调用链与边界 |
| [旧实验与 PvE 接口](BATTLE_CORE_API.md) | v4/v5/v6 与旧 PvE 的详细格式及历史接口 |
| [后台预计算与缓冲](BATTLE_CORE_BUFFERING.md) | 有界队列、播放接口、生产者生命周期与错误处理 |
| [索敌逻辑对比](TARGETING_COMPARISON.md) | 不同调用链的索敌行为与适用边界 |
| [墙体接缝修复](WALL_UNION_FIX.md) | 地图边缘、障碍并集与相关回归 |
| [地图编辑与战斗实验室](../../tools/battle_lab/README.md) | 启动、布阵、地图 JSON 和测试 |
| [角色与战斗表现](COMBAT_PRESENTATION.md) | 人物/小型敌人体型、脚底锚点、细血条、命中反馈及实战预览 |
| [远征布局与美术手册](MAP_THEMES.md) | 30 套方案、13 张正式布局与带实机图的扩展指南 |
| [地图美术编辑器](MAP_ART_EDITOR.md) | 为正式关卡预览、保存美术方案与光照 |

统一检查：`python3 tools/check_battle_integration.py --godot <Godot可执行文件路径>`。结果写入 `.local/artifacts/battle-integration/`；通用检查步骤见 [检查与验收](../development/testing.md)。

旧 PvE 编辑器与测试器位于 `tools/pve/`，对应开发场景在 `scenes/dev/battle/`，历史交接资料见 [旧 PvE 文档](../../archive/docs/pve-legacy/)。不要把旧波次/复活逻辑与 v28 核心接口混用。

## 检查点与历史验收

| 记录 | 适用范围 |
| --- | --- |
| [v28 同步核心](BATTLE_CORE_V28.md) | 2026-10-24 独立交付检查点，包含后续修复说明 |
| [v28 缓冲验收](BATTLE_CORE_BUFFERING_ACCEPTANCE.md) | 当日机器、夹具与 1× 性能样本，不代表当前整款游戏性能 |
| [性能摘要 JSON](BATTLE_CORE_BUFFERING_METRICS.json) | 对应历史验收的精简指标 |
| [来源与模块哈希](BATTLE_CORE_V28_PROVENANCE.json) | 原始检查点来源，不等于后来修复文件的当前哈希 |

历史记录中“尚未接入游戏”描述的是交付当时；当前调用关系以 [接入导航](integration.md) 和源码为准。保留基准摘要与原始数值，后续测试另记日期，不覆盖旧证据。
