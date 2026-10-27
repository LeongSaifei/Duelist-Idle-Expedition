extends VBoxContainer
## Compact deployed lineup, independent of the roster model and page navigation.
signal character_selected(id: String)
@onready var summary: Label = $Summary
@onready var slots: GridContainer = $Slots
var members: Array = []

func present(entries: Array, capacity: int, selected: String) -> void:
	members = entries
	summary.text = "出阵 %d / %d · 点击成员整备" % [entries.size(), capacity]
	while slots.get_child_count() < capacity:
		var button := Button.new()
		button.theme_type_variation = &"CaptionQuietButton"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.toggle_mode = true
		var index := slots.get_child_count()
		button.pressed.connect(func():
			if index < members.size():
				character_selected.emit(str(members[index].id)))
		slots.add_child(button)
	while slots.get_child_count() > capacity:
		slots.get_child(-1).free()
	for index in capacity:
		var button: Button = slots.get_child(index)
		var filled := index < entries.size()
		button.text = str(entries[index].name) if filled else "空位"
		button.disabled = not filled or str(entries[index].id).is_empty()
		button.tooltip_text = "查看并整备 " + button.text if filled else "选中旅团成员后，可在右侧安排上阵。"
		button.set_pressed_no_signal(filled and str(entries[index].id) == selected)
