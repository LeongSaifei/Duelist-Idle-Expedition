extends RefCounted
## 线性成长曲线：旧原型的规则，保留下来做数值对照实验。
## 它不是推荐方案，只用来证明"换成指数曲线后，同样资源能买到多少属性"的差别。

const LEVEL_STEP := 0.02
const GEAR_STEP := 0.02
const COST_BASE := 35.0
const COST_PER_LEVEL := 25.0
const FORGE_BASE := 12.0
const FORGE_PER_GEAR := 10.0


func level_mult(level: int) -> float:
	return 1.0 + LEVEL_STEP * maxi(0, level - 1)


func level_cost(level: int) -> int:
	return int(COST_BASE + COST_PER_LEVEL * level)


func gear_mult(gear: int) -> float:
	return 1.0 + GEAR_STEP * maxi(0, gear)


func gear_interval_mult(_gear: int) -> float:
	return 1.0


func forge_cost(gear: int) -> int:
	return int(FORGE_BASE + FORGE_PER_GEAR * gear)
