class_name EconomyDelta
extends RefCounted
## Typed resource ledger delta using Godot 4.7 typed Dictionary[StringName, int].
## Eliminates stringly-typed `.get("gold", 0)` boilerplate across reward and cost paths.

var amounts: Dictionary[StringName, int] = {}
var channel: StringName = &"general"


static func from_dict(raw: Dictionary, source_channel: StringName = &"general") -> RefCounted:
	var delta := new()
	delta.channel = source_channel
	for k in raw:
		var val := int(raw[k])
		if val != 0:
			delta.amounts[StringName(String(k))] = val
	return delta


func add(resource_id: StringName, amount: int) -> void:
	if amount == 0:
		return
	var next := int(amounts.get(resource_id, 0)) + amount
	if next == 0:
		amounts.erase(resource_id)
	else:
		amounts[resource_id] = next


func merge_delta(other: Variant) -> void:
	if other == null or not (other is Object) or not ("amounts" in other):
		return
	for k: StringName in other.amounts:
		add(k, int(other.amounts[k]))


func amount_of(resource_id: StringName) -> int:
	return int(amounts.get(resource_id, 0))


func is_empty() -> bool:
	return amounts.is_empty()


func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for k: StringName in amounts:
		out[String(k)] = amounts[k]
	return out
