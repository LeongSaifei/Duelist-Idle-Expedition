extends RefCounted
## 指数成长曲线（默认方案）。
##
## 设计依据：
## - 等级走复利（每级 ×1.022），并逢 10 级给一次突破（×1.10），
##   让人在前 10 级和 10 的整数倍都有可感知的台阶。
## - 成本走指数（×1.15），使"每点属性的金币价格"随等级上升，
##   避免出现"越练越划算"的倒挂。
## - 满级倍率约 4.7 倍，落在同类作品 3~5 倍的区间内；
##   1 级倍率为 1.0，即战斗基准值，接入战斗时不需要改动对方的基准表。
## - 强化单独给一条攻速线（每 2 级 ×0.98），但战斗核心存在
##   interval >= windup + backswing 的硬下限，所以攻速上限受职业常数约束。

const LEVEL_STEP := 1.022
const BREAK_EVERY := 10
const BREAK_MULT := 1.10

const GEAR_STEP := 1.05
const GEAR_SPEED_STEP := 0.98
const GEAR_SPEED_EVERY := 1

const COST_BASE := 35.0
const COST_RATE := 1.15

const FORGE_BASE := 30.0
const FORGE_RATE := 1.62


func level_mult(level: int) -> float:
	var total := 1.0
	for current in range(2, level + 1):
		total *= LEVEL_STEP
		if current % BREAK_EVERY == 0:
			total *= BREAK_MULT
	return total


func level_cost(level: int) -> int:
	return int(round(COST_BASE * pow(COST_RATE, maxi(0, level - 1))))


func gear_mult(gear: int) -> float:
	return pow(GEAR_STEP, maxi(0, gear))


func gear_interval_mult(gear: int) -> float:
	return pow(GEAR_SPEED_STEP, floori(maxi(0, gear) / GEAR_SPEED_EVERY))


func forge_cost(gear: int) -> int:
	return int(round(FORGE_BASE * pow(FORGE_RATE, maxi(0, gear))))
