extends HBoxContainer

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
## Base class for read-only almanacs and interactive roster pages.
## Owns shared view composition; subclasses/controllers own page data and commands.
signal character_presented
signal character_selected(id: String)
signal selection_requested(id: String)
signal reset_requested()
const IndexView = preload("res://scripts/views/shared/characters/character_index.gd")
const PortraitView = preload("res://scripts/views/shared/characters/character_portrait.gd")
const JournalView = preload("res://scripts/views/shared/characters/character_journal.gd")
@export var card_height := 94.0
@export var index_caption := GameText.interface("character_browser.index_caption")
@onready var index_view: IndexView = $Index
@onready var portrait_view: PortraitView = $Details/Portrait
@onready var journal_view: JournalView = $Details/Journal
var cards: Dictionary = {}
var preview: Control
var title: Label
var subtitle: Label
var role_badge: Label
var filter
var action_picker: OptionButton
var replay: Button
var scroll: ScrollContainer
var search: LineEdit
var count: Label
var empty: Label
var info_panel: Control
var details: Control
var playback: Button
var speed: OptionButton
var animation_info: Label
var page_navigation: Control
var previous_entry: Button
var next_entry: Button
var page_number: Label
var index_title: Control
var journal_scroll: ScrollContainer
var motion_enabled := true
var paused: bool:
	get: return portrait_view.paused if portrait_view != null else false
	set(value):
		if portrait_view != null:
			portrait_view.paused = value
var current_selection := ""
var _presented_selection := ""

func _ready() -> void:
	cards = index_view.cards
	index_view.normal_card_height = card_height
	UI.set_copy(index_view.heading, index_caption)
	index_view.heading.visible = not index_caption.is_empty()
	preview = portrait_view.preview
	title = portrait_view.title
	subtitle = portrait_view.subtitle
	role_badge = portrait_view.badge
	action_picker = portrait_view.action_picker
	replay = portrait_view.replay
	scroll = index_view.scroll
	search = index_view.search
	count = index_view.count
	empty = index_view.empty
	info_panel = journal_view
	details = $Details
	playback = portrait_view.playback
	speed = portrait_view.speed
	animation_info = portrait_view.animation_info
	page_navigation = portrait_view.navigation
	previous_entry = portrait_view.previous
	next_entry = portrait_view.next
	page_number = portrait_view.page_number
	index_title = index_view.heading
	journal_scroll = journal_view.scroll
	index_view.character_selected.connect(func(id): character_selected.emit(id))
	portrait_view.page_requested.connect(_request_neighbor)
	resized.connect(adapt_layout)
	$EmptySelection/Message/Reset.pressed.connect(func():
		reset_requested.emit()
		search.grab_focus.call_deferred())
	call_deferred("adapt_layout")

func add_character(source: RefCounted, id: String, visible_now := false) -> Button:
	return index_view.add_character(source, id, visible_now)

func show_character(source: RefCounted, id: String, include_effects := false, force := false) -> void:
	# Pagination may already point at a new selection before its dossier is presented.
	var changed := _presented_selection != id
	_presented_selection = id
	current_selection = id
	index_view.mark_selected(id)
	portrait_view.set_character(source, id, include_effects, force)
	update_page_number(id)
	if changed:
		character_presented.emit()
		if cards.has(id) and cards[id].visible:
			scroll.ensure_control_visible.call_deferred(cards[id])

func set_has_results(value: bool) -> void:
	details.visible = value
	$EmptySelection.visible = not value

func update_page_number(id: String) -> void:
	current_selection = id
	var ids := index_view.visible_ids()
	UI.set_copy(page_number, "%02d / %02d" % [ids.find(id) + 1, ids.size()])
	previous_entry.disabled = ids.size() < 2
	next_entry.disabled = ids.size() < 2

func _request_neighbor(direction: int) -> void:
	var ids := index_view.visible_ids()
	if ids.is_empty():
		return
	var id := str(ids[posmod(ids.find(current_selection) + direction, ids.size())])
	selection_requested.emit(id)
	scroll.ensure_control_visible(cards[id])

func _play_selected() -> void:
	portrait_view.play_selected()

func _sync_motion() -> void:
	portrait_view.sync_motion()

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	portrait_view.set_motion_enabled(enabled)
	index_view.set_motion_enabled(enabled)

func adapt_layout() -> void:
	if not is_node_ready():
		return
	index_view.adapt(false)
	portrait_view.adapt(false, false)
	index_title.visible = not index_caption.is_empty()
