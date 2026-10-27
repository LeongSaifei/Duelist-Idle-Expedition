extends PanelContainer
## Shared character index; page controllers provide filters and card state.
signal character_selected(id: String)
const Card = preload("res://scripts/views/character_card.gd")
@onready var heading: Label = $Content/Heading/Title
@onready var count: Label = $Content/Heading/Count
@onready var search: LineEdit = $Content/Search
@onready var filters: VBoxContainer = $Content/Filters
@onready var scroll: ScrollContainer = $Content/Scroll
@onready var grid: GridContainer = $Content/Scroll/Cards/Grid
@onready var empty: Label = $Content/Scroll/Cards/Empty
var cards: Dictionary = {}
var normal_card_height := 94.0
var motion_enabled := true

func _ready() -> void:
	scroll.resized.connect(_resize_cards)

func add_character(library: RefCounted, id: String, visible_now := false) -> Button:
	if cards.has(id):
		return cards[id]
	var card := Card.new()
	card.custom_minimum_size = Vector2(78, normal_card_height)
	# Each thumbnail is a readable portrait, independent of other catalog sizes.
	card.preview.preserve_relative_size = false
	card.apply_codex_skin()
	card.caption.text = library.title(id)
	card.tooltip_text = library.title(id) + " · " + str(library.entries[id].name)
	card.visible = visible_now
	card.pressed.connect(func(): character_selected.emit(id))
	cards[id] = card
	grid.add_child(card)
	if visible_now:
		prepare_card(library, id)
	_resize_cards()
	return card

func prepare_card(library: RefCounted, id: String) -> void:
	var card = cards[id]
	if card.preview.visual_id.is_empty():
		card.preview.set_visual(library, id)
	card.preview.set_motion_enabled(motion_enabled)

func visible_ids() -> Array:
	var result: Array = []
	for id in cards:
		if cards[id].visible:
			result.append(id)
	return result

func mark_selected(id: String) -> void:
	for key in cards:
		cards[key].set_pressed_no_signal(key == id)

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for card in cards.values():
		card.preview.set_motion_enabled(enabled)

func adapt(narrow: bool) -> void:
	grid.columns = 2 if narrow else 3
	custom_minimum_size.x = 180 if narrow else 264

func _resize_cards() -> void:
	var height := clampf(scroll.size.y, 30.0, normal_card_height)
	for card in cards.values():
		card.custom_minimum_size.y = height
