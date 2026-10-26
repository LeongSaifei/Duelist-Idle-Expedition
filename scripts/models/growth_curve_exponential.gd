extends RefCounted
## 指数成长曲线（v2：20 级小数值）。
##
## 与 v1 的差别：
## - 等级上限从 50 压到 20，每级 +9% 左右，让"升一级"肉眼可见。
## - 生命与攻击的斜率由职业配置提供（见 game_data.HEROES 的 hp_step / atk_step），
##   曲线本身只负责"复利几步"这件事，不再假设所有职业同一个斜率。
## - 成本随之抬高：40 × 1.92^(L-1)。1.92 是"升级难度翻一倍"的落点——
##   0→10 级累计 15,373 金币，正好等于旧曲线（40 × 1.28）练到 20 级的 15,412。
##   也就是同样一笔资源，原来够 20 级，现在只够 10 级。
## - 强化材料 90 × 1.35^g（专属料线再 ×1.35），金币 40 × 1.35^g，0→10 分别累计 4913 / 6633 / 2183。

const COST_BASE := 40.0
const COST_RATE := 1.92

const GEAR_STEP := 1.05
const GEAR_SPEED_STEP := 0.98

## 强化同时吃"材料 + 金币"两种资源：
## - 材料走该角色自己的线（木材 / 铁锭 / 兽皮 / 晶尘 / 圣灰 / 琥珀脂）
## - 金币是通用门票，所有角色一个价
## 两个底数分开定（不是共用比例），因为金币还要付升级和扩建，不能跟着材料一起疯涨。
## 90 / 40 这对数值是按"材料吃到 9~11 小时、金币吃到 60 小时"定的：
## 材料是副轴，金币是主轴；以前 30 / 12 时材料 1 小时就吃满，整条材料线等于不存在。
const FORGE_BASE := 90.0
const FORGE_RATE := 1.35
const FORGE_GOLD_BASE := 40.0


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


## 强化的金币部分。与材料同增长率，所以两条线同步吃紧。
func forge_gold_cost(gear: int) -> int:
	return int(round(FORGE_GOLD_BASE * pow(FORGE_RATE, maxi(0, gear))))
