extends RefCounted
## 指数成长曲线（v3：周期 30 秒 + 更缓的等级底数）。
##
## v3 的两处改动：
## - 营地从 5 秒一跳改成 30 秒一跳，单位时间产出降到 1/6，所以所有价格整体 /6
##   （强化材料 90→15、强化金币 40→7、扩建 120→20、招募 180→30）。
## - 等级底数从 1.92 降到 1.6：1.92 每级贵近一倍，Lv.10 之后基本走不动，
##   玩家会卡在"打不过也练不动"的死点上。1.6 仍然是指数墙（1→10 级累计 790），
##   但前半段是"看得见进展"的，真正变慢发生在营火等级的硬墙之后。
##
## 0→10 级累计：(7 × (1.6^9 − 1)) / 0.6 = 790 金币。
## 0→10 强化累计：材料 15 × (1.35^10 − 1)/0.35 = 819（专属料 ×1.35 = 1,106），金币 382。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")

static var _values: Dictionary = Catalog.table("game_balance", "economy", Catalog.EMPTY_DICTIONARY).get("growth", Catalog.EMPTY_DICTIONARY)

static var COST_BASE: float = _values.get("cost_base", 0.0)
static var COST_RATE: float = _values.get("cost_rate", 0.0)

static var GEAR_STEP: float = _values.get("gear_step", 0.0)
static var GEAR_SPEED_STEP: float = _values.get("gear_speed_step", 0.0)

## 强化同时吃"材料 + 金币"两种资源：
## - 材料走该角色自己的线（木材 / 铁锭 / 兽皮 / 晶尘 / 圣灰 / 琥珀脂）
## - 金币是通用门票，所有角色一个价
## 两个底数分开定（不是共用比例），因为金币还要付升级和扩建，不能跟着材料一起疯涨。
## 材料是副轴、金币是主轴：按营火 Lv.20 的产出，材料吃到 9~11 小时、金币吃到 60 小时。
static var FORGE_BASE: float = _values.get("forge_base", 0.0)
static var FORGE_RATE: float = _values.get("forge_rate", 0.0)
static var FORGE_GOLD_BASE: float = _values.get("forge_gold_base", 0.0)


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
