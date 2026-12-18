<!-- doc-meta: kind=index status=active -->
# 玩法与数值

[文档首页](../README.md)

[物品图鉴与操作手册](远征旅团-物品图鉴与操作手册.html) 可按名称、用途和来源搜索。持有数量取自通关 35 关的中期示例存档。

## 角色养成

| 查找内容 | 入口 |
| --- | --- |
| 五职业 25 人、技能、天赋、装备和招募 | [新旅团养成设计](progression/design.md) |
| 升级与突破费用、组队预算、原料产出 | [数值验算与参考](progression/balance.md) |
| 按角色或等级对比属性与消耗 | [成长曲线](progression/curves/growth.png) · [本地计算器](progression/curves/index.html) |
| 旧旅团的职业槽位、突破、专精与觉醒 | [旧旅团养成与共用经济](GROWTH_RULES.md) |

## 远征与营地

| 查找内容 | 入口 |
| --- | --- |
| 编队、派遣、双队并行 | [双队规则](battle/integration.md#双队编队与派遣) · [整备操作](../UI/README.md#远征整备) |
| 关卡奖励、敌人掉落与功能物品 | [战利品](EXPEDITION_DROPS.md) |
| 成就条件与领奖 | [成就系统](ACHIEVEMENTS.md) |
| 邻里作息、互动与信物 | [营地邻里](CAMP_NPCS.md) |
| 四季、天气与营历 | [营地天气](CAMP_WEATHER.md) |

重算 25 人曲线用 `python3 tools/balance/plot_five_class_curves.py`；复核旧旅团用 `python3 tools/balance/economy_model.py` 或 `python3 tools/balance/build_economy_workbook.py`。
