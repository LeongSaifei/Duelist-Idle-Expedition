extends RefCounted
## 指数成长曲线（v2：20 级小数值）。
##
## 与 v1 的差别：
## - 等级上限从 50 压到 20，每级 +9% 左右，让"升一级"肉眼可见。
## - 生命与攻击的斜率由职业配置提供（见 game_data.HEROES 的 hp_step / atk_step），
##   曲线本身只负责"复利几步"这件事，不再假设所有职业同一个斜率。
## - 成本随之抬高：40 × 1.28^(L-1)，单人满级约 1.98 万金币。
## - 强化成本降到 30 × 1.35^g，0→10 累计约 1638 木材，让木材成为日常而非瓶颈。

const COST_BASE := 40.0
const COST_RATE := 1.28

const GEAR_STEP := 1.05
const GEAR_SPEED_STEP := 0.98

const FORGE_BASE := 30.0
const FORGE_RATE := 1.35


## 复利：从 1 级走到 steps 步之后的倍率。
func growth_mult(steps: int, step: float) -> float:
	return pow(maxf(step, 1.0), maxi(0, steps))


func level_cost(level: int) -> int:
	return int(round(COST_BASE * pow(COST_RATE, maxi(0, level - 1))))


func gear_mult(gear: int) -> float:
	return pow(GEAR_STEP, maxi(0, gear))


func gear_interval_mult(gear: int) -> float:
	return pow(GEAR_SPEED_STEP, maxi(0, gear))


func forge_cost(gear: int) -> int:
	return int(round(FORGE_BASE * pow(FORGE_RATE, maxi(0, gear))))
