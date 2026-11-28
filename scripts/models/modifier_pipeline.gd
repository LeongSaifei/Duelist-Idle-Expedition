extends RefCounted
## Ordered modifiers. Group additive bonuses on a factor before multiplying it
## into another factor when a rule specifies separate stacking groups.

static func entry(source: StringName, stat: StringName, op: StringName, value: float) -> Dictionary:
	return {"source": source, "stat": stat, "op": op, "value": value}


static func evaluate(base: Dictionary, modifiers: Array) -> Dictionary:
	var totals := base.duplicate()
	for modifier in modifiers:
		var stat: StringName = modifier.stat
		var op: StringName = modifier.op
		var value: float = modifier.value
		match op:
			&"add":
				totals[stat] = float(totals.get(stat, 0.0)) + value
			&"pct":
				totals[stat] = float(totals.get(stat, 1.0)) * (1.0 + value)
			&"mul":
				totals[stat] = float(totals.get(stat, 1.0)) * value
	return totals
