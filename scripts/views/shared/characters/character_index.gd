extends PanelContainer

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
## Shared character index; page controllers provide filters and card state.
signal character_selected(id: String)
signal recall_requested(id: String)
var recall_hover := false
var roster_drag_enabled := false
var deployed_ids: Array = []
var party_offers := {}
func can_recall(data: Variant) -> bool:
	return roster_drag_enabled and data is Dictionary and data.get("kind", "") == "roster_member" and data.get("source", "") == "lineup" and deployed_ids.has(str(data.get("id", ""))) and bool(party_offers.get(str(data.get("id", "")), {}).get("ok", false))
func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	recall_hover = can_recall(data)
	queue_redraw()
	return recall_hover
func _drop_data(_position: Vector2, data: Variant) -> void:
	if can_recall(data):
		recall_requested.emit(str(data.id))
const Card = preload("res://scripts/views/shared/characters/character_card.gd")
@onready var heading: Label = $Content/Heading/Title
@onready var count: Label = $Content/Heading/Count
@onready var search: LineEdit = $Content/Search
@onready var filters: VBoxContainer = $Content/Filters
@onready var scroll: ScrollContainer = $Content/Scroll
@onready var grid: GridContainer = scroll.get_node("Cards/Grid")
@onready var empty: Label = scroll.get_node("Cards/Empty")
var cards: Dictionary = {}
var compact_list := false
var normal_card_height := 94.0
var motion_enabled := true

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		recall_hover = false
		queue_redraw()
func _draw() -> void:
	if recall_hover:
		draw_rect(Rect2(Vector2(2,2),size-Vector2(4,4)),Color("7a9365"),false,2.0)
func _ready() -> void:
	mouse_exited.connect(func(): recall_hover = false; queue_redraw())
	scroll.resized.connect(_resize_cards)

func add_character(library: RefCounted, id: String, visible_now := false) -> Button:
	if cards.has(id):
		return cards[id]
	var card := Card.new()
	card.custom_minimum_size = Vector2(78, normal_card_height)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Thumbnails use the same category ruler as portraits.
	card.preview.preserve_relative_size = true
	card.apply_codex_skin()
	UI.set_copy(card.caption, library.title(id))
	card.recall_target = self
	card.visible = visible_now
	card.pressed.connect(func(): character_selected.emit(id))
	cards[id] = card
	grid.add_child(card)
	if visible_now:
		prepare_card(library, id)
	_resize_cards()
	return card

func prepare_card(library: RefCounted, id: String, _include_covered_preview := false, still := false) -> void:
	var card = cards[id]
	const Actor = preload("res://scripts/views/shared/characters/pixel_actor.gd")
	card.preview.set_visual(library, id, Actor.VisualMode.STILL if still else Actor.VisualMode.ALL_ACTIONS)
	card.set_motion_enabled(motion_enabled)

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
		card.set_motion_enabled(enabled)

func adapt(narrow: bool) -> void:
	grid.columns = 1 if compact_list else 2 if narrow else 3
	grid.add_theme_constant_override("v_separation",4 if compact_list else 12)
	custom_minimum_size.x = 156 if compact_list else 180 if narrow else 264

func _resize_cards() -> void:
	var height := clampf(scroll.size.y, 84.0, normal_card_height)
	for card in cards.values():
		card.set_compact_layout(compact_list)
		card.custom_minimum_size.y = 44 if compact_list else height
