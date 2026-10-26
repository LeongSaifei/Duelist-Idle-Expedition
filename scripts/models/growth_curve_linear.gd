extends RefCounted
## 线性成长曲线：仅用于数值对照实验，不是推荐方案。
## 它刻意忽略职业斜率，用来验证"换成指数曲线后，同样的资源能买到多少属性"。

const LEVEL_STEP := 0.02
const GEAR_STEP := 0.02
const COST_BASE := 35.0
const COST_PER_LEVEL := 25.0
const FORGE_BASE := 12.0
const FORGE_PER_GEAR := 10.0


func growth_mult(steps: int, _step: float) -> float:
	return 1.0 + LEVEL_STEP * maxi(0, steps)


func level_cost(level: int) -> int:
	return int(COST_BASE + COST_PER_LEVEL * level)


func gear_mult(gear: int) -> float:
	return 1.0 + GEAR_STEP * maxi(0, gear)


func gear_interval_mult(_gear: int) -> float:
	return 1.0


func forge_cost(gear: int) -> int:
	return int(FORGE_BASE + FORGE_PER_GEAR * gear)
