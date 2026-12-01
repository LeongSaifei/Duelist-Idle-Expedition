extends RefCounted
## 策略模式的入口：成长曲线可替换，模型与界面只依赖这里返回的四/五个方法。
## 新增一种曲线只需提供 level_mult / level_cost / gear_mult /
## gear_interval_mult / forge_cost，然后在 make() 里登记。

const EXPONENTIAL := preload("res://scripts/models/roster/growth_curve_exponential.gd")
const LINEAR := preload("res://scripts/models/roster/growth_curve_linear.gd")

const KIND_EXPONENTIAL := "exponential"
const KIND_LINEAR := "linear"
const DEFAULT_KIND := KIND_EXPONENTIAL


static func make(kind: String = DEFAULT_KIND) -> RefCounted:
	match kind:
		KIND_LINEAR:
			return LINEAR.new()
		_:
			return EXPONENTIAL.new()
