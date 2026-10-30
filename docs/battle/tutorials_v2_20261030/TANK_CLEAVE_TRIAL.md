# 短程近战群攻卫试验（2026-10-31）

加载 tools/battle_lab/pve_v2/data/levels/tutorial_v2_03_tank_cleave_trial.json 即可试玩。独立试验文件，正式坦克关及精英杂兵旧试验关均保留，玩家职业数据不变。

## 群攻行为与参数

使用已有mage攻击形态，不改战斗核心：400HP、单次伤害30、间隔0.8秒、射程0.3、前摇0、后摇0.15、移动速度1.8、受击半径0.3、爆炸半径0.8、弹速64。以目标释放时的位置为落点圆形群伤，无扇形或全屏攻击；极短弹道在下一帧结算。单目标理论DPS37.5，同时命中三人/四人时总DPS112.5/150。范围圆与受击形状相交判定，因此受击中心可在爆炸圆外0.3格时被波及。

地图仍9×7、15格连续部署、最多4人、单波180秒。群攻卫位于(7,3)，两名6HP/伤害4/间隔1秒杂兵位于(6,2)(6,4)，均开波存在。坐标从0起算。

## 验收范围与限制

暂停前完成8种配置×45阵容初筛；迁移后重跑中断的768组扩大验收（三组站位×四职业满编组合）。全部四战士及三战士+射手/法师样本失败；带坦克+射手、法师等有通关解。完整结果及无坦克反例见 tank_cleave_results.json。

扩大验收：230/768通关；其中带坦克206组，无坦克24/243组。无坦克通关组合为[('archer', 'archer', 'archer', 'warrior'), ('archer', 'archer', 'mage', 'warrior'), ('archer', 'archer', 'warrior', 'warrior'), ('archer', 'mage', 'warrior', 'warrior')]。这说明局部群攻有效压制多战士，但尚未达到严格必带坦克，不能用有限测试宣称数学必胜或必败。

## 参考阵容

| 文件后缀 | 组成 | 用时（秒） | 剩余HP |
|---|---|---:|---:|
| solution_01.json | tank + archer + archer + archer | 10.68 | 340 |
| solution_02.json | mage + tank + archer + mage | 13.97 | 240 |
| solution_03.json | tank + mage + tank + archer | 16.32 | 100 |
| solution_04.json | tank + archer + warrior + archer | 11.80 | 240 |

在测试器中加载关卡后，再用加载阵容选择同ID的solution_01至04。四份保存阵容会按实际仓库文件重新加载重放，见 tank_cleave_delivery_check.json。已有独立试验数据保留作版本对照。
