extends Container
## Custom Container placing each of the 7 material wooden tally plaques directly at its
## physical storage bay fascia coordinate inside the full-bleed 1120x700 Kura Storehouse.
## Preserves the `forge_materials: Container` and 7-child contract for `test_resource_visuals.gd`.

var rect_provider: Callable


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_place_children()


func _place_children() -> void:
	for child in get_children():
		if not (child is Control):
			continue
		var ctrl := child as Control
		var r := Rect2(0.0, 0.0, 196.0, 58.0)
		if rect_provider.is_valid():
			r = rect_provider.call(String(ctrl.name))
		fit_child_in_rect(ctrl, r)
