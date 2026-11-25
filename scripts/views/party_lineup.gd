extends VBoxContainer
## Compact deployed lineup, independent of the roster model and page navigation.
signal character_selected(id: String)
signal deployment_requested(id: String, deployed: bool)
const UI = preload("res://scripts/views/ui_theme.gd")
const Slot = preload("res://scripts/views/party_drag_slot.gd")
var capacity := 0
var offers := {}
var motion_enabled := true
var card_height := 104.0
func _ready() -> void:
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(_resize_slots)
	slots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
func set_card_height(value: float) -> void:
	card_height = value
	_resize_slots()
func _resize_slots() -> void:
	var count := slots.get_child_count()
	if count == 0:
		return
	var max_width := (card_height-16)*Slot.COVER_ASPECT+14
	var width := minf(max_width,maxf(20,(size.x-8*(count-1))/count))
	for slot in slots.get_children():
		slot.custom_minimum_size = Vector2(width,(width-14)/Slot.COVER_ASPECT+16)
func set_motion_enabled(value: bool) -> void:
	motion_enabled = value
	for slot in slots.get_children():
		slot.set_motion_enabled(value)
func can_deploy(data: Variant) -> bool:
	if not data is Dictionary or data.get("kind", "") != "roster_member" or data.get("source", "") != "roster":
		return false
	var id := str(data.get("id", ""))
	return not id.is_empty() and bool(offers.get(id, {}).get("ok", false)) and members.size() < capacity and not members.any(func(entry): return str(entry.id) == id)
func request_deploy(data: Variant) -> void:
	if can_deploy(data):
		deployment_requested.emit(str(data.id), true)
func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return can_deploy(data)
func _drop_data(_position: Vector2, data: Variant) -> void:
	request_deploy(data)
@onready var summary: Label = $Header/Summary
@onready var slots: GridContainer = $Slots
var members: Array = []

## `caption` 写的是"这是哪一队的出阵位"。有了二队之后，居所这一条不可能同时
## 画下两队（十个位置），所以它固定显示一队，靠标题把话说清楚；
## 二队的编队在远征页底部选队后拖放。不写标题就会被当成"全旅团的出阵名单"。
func present(entries: Array, limit: int, selected: String, caption := "上阵") -> void:
	capacity = clampi(limit,0,preload("res://scripts/models/game_data.gd").PARTY_LIMIT)
	members = entries
	slots.columns = maxi(1, capacity)
	summary.text = "%s  %d / %d" % [caption, entries.size(), capacity]
	while slots.get_child_count() < capacity:
		var button := Slot.new()
		button.lineup = self
		button.set_meta("ui_allow_caption_trim",true)
		button.custom_minimum_size = Vector2(28,104)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.clip_text = true
		button.toggle_mode = true
		var index := slots.get_child_count()
		button.pressed.connect(func():
			if index < members.size():
				character_selected.emit(str(members[index].id)))
		slots.add_child(button)
		button.set_motion_enabled(motion_enabled)
	while slots.get_child_count() > capacity:
		slots.get_child(-1).free()
	for index in capacity:
		var button: Button = slots.get_child(index)
		var filled := index < entries.size()
		var entry: Dictionary = entries[index] if filled else {}
		var entry_id := str(entry.get("id", ""))
		var is_current := filled and (entry_id == selected or str(entry.get("visual", "")) == selected)
		button.present_member(entry,is_current)
	_resize_slots()
