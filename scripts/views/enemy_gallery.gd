extends HBoxContainer
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const Library = preload("res://scripts/views/character_library.gd")
const Card = preload("res://scripts/views/character_card.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
var library := Library.new()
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

func _ready() -> void:
	var nodes := Bindings.collect(self, "gallery_ref")
	for key in nodes:
		if key != "grid":
			set(key, nodes[key])
	var grid: GridContainer = nodes.grid
	filter.item_selected.connect(_filter)
	action_picker.item_selected.connect(func(index): preview.play_action(action_picker.get_item_metadata(index)))
	replay.pressed.connect(func(): preview.play_action(action_picker.get_selected_metadata()))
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
	select(str(library.roles("Monsters")[0].id))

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
