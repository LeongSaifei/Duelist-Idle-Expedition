extends VBoxContainer
## Compact deployed lineup, independent of the roster model and page navigation.
signal character_selected(id: String)
signal team_requested(team: int)
signal member_action_requested(id: String)
signal slot_requested(id: String, slot: int)
signal reserve_filter_requested(active: bool)
signal deployment_requested(id: String, deployed: bool)
const UI = preload("res://scripts/views/ui_theme.gd")
const Slot = preload("res://scripts/views/party_drag_slot.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
var capacity := 0
var offers := {}
var motion_enabled := true
var card_height := 104.0
var team_buttons: Array[Button] = []
var member_action := Button.new()
var _selected_member := ""
var reserve_filter := Button.new()
var _locked := false
var _other_members: Array = []
func _ready() -> void:
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(_resize_slots)
	slots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var header := summary.get_parent()
	var group := ButtonGroup.new()
	for team in preload("res://scripts/models/game_data.gd").EXPEDITION_TEAMS:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.button_group = group
		tab.theme_type_variation = &"TabButton"
		tab.pressed.connect(func(): team_requested.emit(team))
		header.add_child(tab)
		team_buttons.append(tab)
	header.add_child(member_action)
	member_action.theme_type_variation = &"UtilityButton"
	member_action.pressed.connect(func(): member_action_requested.emit(_selected_member))
	reserve_filter.text = "待命"
	reserve_filter.tooltip_text = "只显示尚未编队的已招募成员"
	reserve_filter.theme_type_variation = &"UtilityButton"
	reserve_filter.toggle_mode = true
	reserve_filter.toggled.connect(func(active): reserve_filter_requested.emit(active))
	header.add_child(reserve_filter)
	summary.hide()


func present_teams(teams: Array, selected_team: int, member_id: String, owned: bool) -> void:
	for team in team_buttons.size():
		var row: Dictionary = teams[team] if team < teams.size() else {}
		var tab := team_buttons[team]
		var label := Glossary.team_name(team)
		tab.text = "%s %d/%d" % [label, int(row.get("count", 0)), int(row.get("cap", capacity))]
		if bool(row.get("locked", false)):
			tab.text += " · 远征中"
		tab.set_pressed_no_signal(team == selected_team)
		if bool(row.get("locked", false)):
			tab.tooltip_text = "结束远征或撤退后可调整编队"
		else:
			tab.tooltip_text = summary.tooltip_text if team == selected_team else ""
	var current: Dictionary = teams[selected_team] if selected_team < teams.size() else {}
	_locked = bool(current.get("locked", false))
	_other_members.clear()
	for team in teams.size():
		if team != selected_team:
			_other_members.append_array(teams[team].get("ids", []))
	_selected_member = member_id
	var is_deployed := members.any(func(entry): return str(entry.id) == member_id)
	var offer: Dictionary = offers.get(member_id, {})
	member_action.visible = owned
	member_action.text = "撤下" if is_deployed else "加入"
	member_action.disabled = not bool(offer.get("ok", false))
	member_action.tooltip_text = str(offer.get("reason", ""))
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
func can_place(data: Variant, slot: int) -> bool:
	if _locked or slot < 0 or slot >= capacity or not data is Dictionary:
		return false
	if data.get("kind", "") != "roster_member":
		return false
	var id := str(data.get("id", ""))
	if id.is_empty() or _other_members.has(id):
		return false
	match data.get("source", ""):
		"roster":
			return offers.has(id)
		"lineup":
			return members.any(func(entry): return str(entry.id) == id)
	return false


func request_place(data: Variant, slot: int) -> void:
	if can_place(data, slot):
		slot_requested.emit(str(data.id), slot)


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
