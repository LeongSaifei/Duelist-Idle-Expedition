extends HBoxContainer
const UI = preload("res://scripts/views/ui_theme.gd")
const Library = preload("res://scripts/views/character_library.gd")
const Card = preload("res://scripts/views/character_card.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
var library: Library
var cards: Dictionary = {}
var preview := PixelActor.new()
var filter := OptionButton.new()
var action_picker := OptionButton.new()
var title := Label.new()
var subtitle := Label.new()
var replay := Button.new()
var selected := ""
var traits := Label.new()
var attribute_rows := GridContainer.new()
var enemy_details: Dictionary = {}

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var listing := _panel(264)
	listing.get_parent().size_flags_horizontal = Control.SIZE_FILL
	for group in ["全部敌人", "沼泽", "亡灵", "虚空"]:
		filter.add_item(group)
	filter.item_selected.connect(_filter)
	listing.add_child(filter)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	listing.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for role in library.roles("Monsters"):
		var id := str(role.id)
		var card := Card.new()
		card.custom_minimum_size.x = 78
		card.caption.text = library.title(id)
		card.status.text = ""
		card.tooltip_text = library.title(id) + " · " + str(role.name)
		card.preview.set_visual(library, id)
		card.pressed.connect(select.bind(id))
		cards[id] = card
		grid.add_child(card)
	var detail := _panel(208)
	detail.get_parent().size_flags_horizontal = Control.SIZE_FILL
	title.add_theme_font_size_override("font_size", 21)
	detail.add_child(title)
	subtitle.add_theme_color_override("font_color", UI.MUTED)
	subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.add_child(subtitle)
	preview.custom_minimum_size.y = 40
	preview.max_display_size = Vector2(160, 144)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(preview)
	var actions := HBoxContainer.new()
	detail.add_child(actions)
	action_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_picker.item_selected.connect(func(index): preview.play_action(action_picker.get_item_metadata(index)))
	actions.add_child(action_picker)
	replay.text = "重播"
	replay.pressed.connect(func(): preview.play_action(action_picker.get_selected_metadata()))
	actions.add_child(replay)
	var information := _panel(180)
	var info_scroll := ScrollContainer.new()
	info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	information.add_child(info_scroll)
	var info_content := VBoxContainer.new()
	info_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_scroll.add_child(info_content)
	var traits_heading := Label.new()
	traits_heading.text = "特点"
	traits_heading.add_theme_font_size_override("font_size", 17)
	info_content.add_child(traits_heading)
	traits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	traits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	traits.add_theme_color_override("font_color", UI.MUTED)
	info_content.add_child(traits)
	info_content.add_child(HSeparator.new())
	var attributes_heading := Label.new()
	attributes_heading.text = "属性"
	attributes_heading.add_theme_font_size_override("font_size", 17)
	info_content.add_child(attributes_heading)
	attribute_rows.columns = 2
	attribute_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attribute_rows.add_theme_constant_override("h_separation", 12)
	attribute_rows.add_theme_constant_override("v_separation", 8)
	info_content.add_child(attribute_rows)
	select(str(library.roles("Monsters")[0].id))

func _panel(min_width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = min_width
	panel.add_theme_stylebox_override("panel", UI.pixel_box("e8e1cc", "9a8b76", 8))
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column

func select(id: String) -> void:
	if not cards.has(id):
		return
	selected = id
	for key in cards:
		cards[key].set_pressed_no_signal(key == id)
	title.text = library.title(id)
	subtitle.text = library.group_title(id) + " · " + str(library.entries[id].name)
	preview.set_visual(library, id)
	action_picker.clear()
	var idle_index := 0
	for entry in library.entries[id].animations:
		var index := action_picker.item_count
		action_picker.add_item(str(Library.ACTIONS.get(entry.name, entry.name)))
		action_picker.set_item_metadata(index, str(entry.name))
		if entry.name == "idle":
			idle_index = index
	action_picker.select(idle_index)
	preview.play_action("idle")
	_refresh_details()

## Presentation data keyed by visual_id: traits is text; attributes maps labels to values.
func set_enemy_details(values: Dictionary) -> void:
	enemy_details = values.duplicate(true)
	if is_node_ready():
		_refresh_details()

func _refresh_details() -> void:
	var details: Dictionary = enemy_details.get(selected, {})
	var description := str(details.get("traits", "")).strip_edges()
	traits.text = description if not description.is_empty() else "—"
	for child in attribute_rows.get_children():
		attribute_rows.remove_child(child)
		child.queue_free()
	var attributes: Dictionary = details.get("attributes", {})
	if attributes.is_empty():
		var empty := Label.new()
		empty.text = "—"
		empty.add_theme_color_override("font_color", UI.MUTED)
		attribute_rows.add_child(empty)
	for key in attributes:
		for value in [str(key), str(attributes[key])]:
			var label := Label.new()
			label.text = value
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			attribute_rows.add_child(label)

func _filter(index: int) -> void:
	var first := ""
	for id in cards:
		cards[id].visible = index == 0 or library.group_title(id) == filter.get_item_text(index)
		if cards[id].visible and first.is_empty():
			first = id
	if not cards[selected].visible:
		select(first)

func set_motion_enabled(enabled: bool) -> void:
	preview.set_motion_enabled(enabled)
	for card in cards.values():
		card.preview.set_motion_enabled(enabled)
