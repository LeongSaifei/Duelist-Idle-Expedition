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
		var entry: Dictionary = entries[index] if filled else {}
		# **id 是槽位号，不是立绘号**。以前这里存的是立绘 id，某个人一旦没绑上
		# 立绘（美术目录缺素材、或槽位职业重复被顶掉）就会变成空串，
		# 于是按钮灰掉、点了没反应——而名字还在，看起来就是"这个人无效"。
		var entry_id := str(entry.get("id", ""))
		button.text = str(entry.get("name", "空位")) if filled else "空位"
		button.disabled = not filled or entry_id.is_empty()
		button.tooltip_text = "查看并整备 " + button.text if filled else "选中旅团成员后，可在右侧安排上阵。"
		var is_current := filled and (entry_id == selected or str(entry.get("visual", "")) == selected)
		button.set_pressed_no_signal(is_current)
