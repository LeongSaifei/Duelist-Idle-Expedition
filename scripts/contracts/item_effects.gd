extends RefCounted
## Read-only contract exposing declarative item effect specs from data/item_effects.json.

const SOURCE = preload("res://data/item_effects.json")
static var SPECS: Dictionary = SOURCE.data


static func spec(id: String) -> Dictionary:
	return SPECS.get(id, {})


static func amount(id: String, rules: Dictionary, camp: int, args: Dictionary = {}) -> int:
	var quantity: Dictionary = spec(id).get("quantity", {})
	var base := int(args.get("base", rules.get(quantity.get("base_rule", ""), quantity.get("base", 0))))
	var per_camp := int(args.get("per_camp", rules.get(quantity.get("per_camp_rule", ""), 0)))
	return base + maxi(1, camp) * per_camp


static func validate_args(id: String, args: Dictionary) -> bool:
	var definition: Dictionary = spec(id).get("arguments", {})
	for key: String in args:
		var rule: Dictionary = definition.get(key, {})
		if rule.is_empty() or not args[key] is int or args[key] < rule.min or args[key] > rule.max:
			return false
	return true
