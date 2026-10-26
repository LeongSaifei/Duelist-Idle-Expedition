extends HBoxContainer
## Read-only character codex. New artwork never assigns combat rules or roster jobs.
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const Library = preload("res://scripts/views/character_library.gd")
const Card = preload("res://scripts/views/character_card.gd")
var library := Library.new(true)
var skill_name: Label
var skill_description: Label
var advice: Label
var story: Label
var role_badge: Label
var entry_number: Label
var page_number: Label
var signature_play: Button
var previous_entry: Button
var next_entry: Button
var page_navigation: Control
var index_title: Control
var journal_scroll: ScrollContainer
var almanac: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/character_almanac.json"))
var notes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/character_codex.json"))
var cards: Dictionary = {}
var preview: Control
var filter: OptionButton
var action_picker: OptionButton
var title: Label
var subtitle: Label
var replay: Button
var selected := ""
var traits: Label
var attribute_rows: GridContainer
var enemy_details: Dictionary = {}
var scroll: ScrollContainer
var search: LineEdit
var count: Label
var empty: Label
var notes_heading: Control
var notes_separator: Control
var info_panel: Control
var details: Control
var playback: Button
var speed: OptionButton
var animation_info: Label
var human_tab: Button
var monster_tab: Button
var familiar_tab: Button
var category := "Monsters"
var paused := false
var motion_enabled := true
var _last_selection: Dictionary = {}

func _ready() -> void:
	var nodes := Bindings.collect(self, "gallery_ref")
	for key in nodes:
		if key != "grid":
			set(key, nodes[key])
	scroll.resized.connect(_resize_cards)
	resized.connect(_adapt_almanac)
	previous_entry.pressed.connect(_turn_page.bind(-1))
	next_entry.pressed.connect(_turn_page.bind(1))
	signature_play.pressed.connect(_demonstrate_signature)
	filter.item_selected.connect(_filter)
	search.text_changed.connect(func(_text): _filter(filter.selected))
	action_picker.item_selected.connect(func(_index): _play_selected())
	replay.pressed.connect(_play_selected)
	playback.pressed.connect(func():
		paused = not paused
		_sync_motion())
	speed.item_selected.connect(func(index): preview.actor.speed_scale = [0.5, 1.0, 2.0][index])
	for entry in [["Humans", human_tab], ["Monsters", monster_tab], ["Familiars", familiar_tab]]:
		entry[1].pressed.connect(set_category.bind(entry[0]))
	var grid: GridContainer = nodes.grid
	for group in Library.CATEGORIES:
		for role in library.roles(group):
			var id := str(role.id)
			var card := Card.new()
			card.custom_minimum_size.x = 78
			card.preview.preserve_relative_size = true
			card.apply_codex_skin()
			card.caption.text = library.title(id)
			card.tooltip_text = library.title(id) + " · " + str(role.name)
			card.pressed.connect(select.bind(id))
			card.visible = false
			cards[id] = card
			grid.add_child(card)
	set_category(category)
	_resize_cards()
	_adapt_almanac()

func set_category(value: String) -> void:
	if not Library.CATEGORIES.has(value):
		return
	if not selected.is_empty():
		_last_selection[category] = selected
	category = value
	for entry in [["Humans", human_tab], ["Monsters", monster_tab], ["Familiars", familiar_tab]]:
		entry[1].set_pressed_no_signal(entry[0] == category)
	search.text = ""
	filter.clear()
	filter.add_item("全部" + str(Library.CATEGORIES[category]))
	filter.set_item_metadata(0, "")
	var groups: Array = []
	for role in library.roles(category):
		var group: String = role.id.get_slice("/", 1)
		if not groups.has(group):
			groups.append(group)
	for group in groups:
		filter.add_item(str(Library.GROUPS.get(group, group)))
		filter.set_item_metadata(filter.item_count - 1, group)
	filter.select(0)
	selected = str(_last_selection.get(category, ""))
	_filter(0)

func _filter(index: int) -> void:
	var first := ""
	var visible_count := 0
	var query := search.text.strip_edges().to_lower()
	var group := str(filter.get_item_metadata(index)) if index >= 0 else ""
	for id in cards:
		var card = cards[id]
		var matches: bool = id.begins_with(category + "/") and (group.is_empty() or id.get_slice("/", 1) == group)
		matches = matches and (query.is_empty() or (library.title(id) + " " + str(id) + " " + library.group_title(id)).to_lower().contains(query))
		card.visible = matches
		if matches:
			visible_count += 1
			if card.preview.visual_id.is_empty():
				card.preview.set_visual(library, id)
			card.preview.set_motion_enabled(motion_enabled)
			if first.is_empty():
				first = id
	count.text = "%d / %d" % [visible_count, library.roles(category).size()]
	empty.visible = first.is_empty()
	details.visible = not first.is_empty()
	info_panel.visible = not first.is_empty()
	if not cards.has(selected) or not cards[selected].visible:
		selected = first
	if not first.is_empty():
		select(selected)
	else:
		preview.set_motion_enabled(false)

func select(id: String) -> void:
	if not cards.has(id) or not cards[id].visible:
		return
	selected = id
	_last_selection[category] = id
	for key in cards:
		cards[key].set_pressed_no_signal(key == id)
	title.text = library.title(id)
	subtitle.text = library.group_title(id) + " · " + str(library.entries[id].name)
	action_picker.clear()
	var default_action: StringName = library.default_action(id)
	var default_index := 0
	for entry in library.entries[id].animations:
		var index := action_picker.item_count
		action_picker.add_item(str(Library.ACTIONS.get(entry.name, entry.name)))
		action_picker.set_item_metadata(index, str(entry.name))
		if entry.name == default_action:
			default_index = index
	for effect in library.effects(id):
		for entry in effect.animations:
			action_picker.add_item("特效 · " + str(effect.name) + " / " + str(Library.ACTIONS.get(entry.name, entry.name)))
			action_picker.set_item_metadata(action_picker.item_count - 1, str(effect.id) + "::" + str(entry.name))
	action_picker.select(default_index)
	_play_selected()
	_refresh_details()
	_update_page_number()
	journal_scroll.scroll_vertical = 0

func _play_selected() -> void:
	if selected.is_empty() or action_picker.selected < 0:
		return
	var value := str(action_picker.get_selected_metadata())
	var id := value.get_slice("::", 0) if value.contains("::") else selected
	var action := value.get_slice("::", 1) if value.contains("::") else value
	preview.set_visual(library, id)
	preview.play_action(action)
	preview.actor.speed_scale = [0.5, 1.0, 2.0][speed.selected]
	var frames: SpriteFrames = preview.actor.sprite_frames
	animation_info.text = "%d 帧 · %s fps · %s" % [frames.get_frame_count(action), frames.get_animation_speed(action), "循环" if frames.get_animation_loop(action) else "单次"]
	_sync_motion()

func _sync_motion() -> void:
	preview.set_motion_enabled(motion_enabled and not paused)
	playback.text = "继续" if paused else "暂停"

## Optional authored gameplay descriptions; no stats are invented from artwork.
func set_enemy_details(values: Dictionary) -> void:
	enemy_details = values.duplicate(true)
	if is_node_ready():
		_refresh_details()

func _refresh_details() -> void:
	var data: Dictionary = enemy_details.get(selected, {})
	var profile: Dictionary = almanac.get(selected, {})
	traits.text = str(data.get("traits", profile.get("summary", notes.get(selected, ""))))
	skill_name.text = str(profile.get("skill_name", ""))
	skill_description.text = str(profile.get("skill", ""))
	advice.text = str(profile.get("advice", ""))
	story.text = "「%s」" % str(profile.get("story", ""))
	role_badge.text = str(profile.get("role", ""))
	var signature_index := _signature_index()
	signature_play.disabled = signature_index < 0
	var gesture := str(action_picker.get_item_metadata(signature_index)) if signature_index >= 0 else ""
	signature_play.text = "演示招式 →" if gesture not in ["meow", "meow_vfx", "bark"] else "查看动作 →"
	if signature_index < 0:
		signature_play.text = "暂无招式演示"

	var position := library.roles(category).find(library.entries.get(selected, {})) + 1
	entry_number.text = "%s卷  /  第 %02d 号" % [Library.CATEGORIES[category], position]
	traits.visible = not traits.text.is_empty()
	notes_heading.visible = traits.visible
	notes_separator.visible = traits.visible
	for child in attribute_rows.get_children():
		attribute_rows.remove_child(child)
		child.queue_free()
	var attributes: Dictionary = data.get("attributes", {})
	if attributes.is_empty() and library.entries.has(selected):
		attributes = {"归属": Library.CATEGORIES[category], "系谱": library.group_title(selected), "定位": str(profile.get("role", "")), "招式": "%d 类" % library.entries[selected].animations.size()}
	for key in attributes:
		for value in [str(key), str(attributes[key])]:
			var label := Label.new()
			label.text = value
			label.theme_type_variation = "BodyLabel"
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			attribute_rows.add_child(label)

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_motion()
	for card in cards.values():
		card.preview.set_motion_enabled(enabled)

func _resize_cards() -> void:
	# Keep a whole clickable card visible even in a short management window.
	var height := clampf(scroll.size.y, 30.0, 94.0)
	for card in cards.values():
		card.custom_minimum_size.y = height


func _visible_ids() -> Array:
	var result: Array = []
	for id in cards:
		if cards[id].visible:
			result.append(id)
	return result

func _update_page_number() -> void:
	var ids := _visible_ids()
	page_number.text = "%02d / %02d" % [ids.find(selected) + 1, ids.size()]
	previous_entry.disabled = ids.size() < 2
	next_entry.disabled = ids.size() < 2

func _turn_page(direction: int) -> void:
	var ids := _visible_ids()
	if ids.is_empty():
		return
	var index := posmod(ids.find(selected) + direction, ids.size())
	select(str(ids[index]))
	scroll.ensure_control_visible(cards[selected])

func _signature_index() -> int:
	var preferred := str(almanac.get(selected, {}).get("action", ""))
	for action in [preferred, "flame_breath", "time_rewind", "frost_cast", "spore_aura", "gravity_net", "rift_open", "tomb_place", "trap_place", "smoke", "cast", "howl", "attack2", "attack1", "attack", "roll_attack", "meow_vfx", "meow", "bark", "transform"]:
		for index in action_picker.item_count:
			if str(action_picker.get_item_metadata(index)) == action:
				return index
	return -1

func _demonstrate_signature() -> void:
	var chosen := _signature_index()
	if chosen < 0:
		return
	paused = false
	action_picker.select(chosen)
	_play_selected()

func _adapt_almanac() -> void:
	# Short native windows retain the portrait and playback; the journal scrolls.
	page_navigation.visible = size.y >= 280
	role_badge.visible = size.y >= 250
	index_title.visible = size.y >= 280
