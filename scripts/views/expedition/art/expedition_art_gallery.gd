extends Control
## Standalone art review surface. No model, save access or combat controller.
const Map=preload("res://scripts/views/expedition/world/expedition_map.gd")
const Art=preload("res://scripts/views/expedition/art/expedition_art_catalog.gd")
const Biomes=preload("res://scripts/views/expedition/world/expedition_biomes.gd")
const UI=preload("res://scripts/views/shared/widgets/ui_theme.gd")
var map_view: Control
var regions: OptionButton
var caption: Label
var heading: Label
var entries:=Art.entries()
var selection:="preview_003"

func _ready() -> void:
	theme=UI.create()
	var paper:=ColorRect.new();paper.color=Color("e4decd");paper.mouse_filter=MOUSE_FILTER_IGNORE
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT);add_child(paper)
	var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,16)
	add_child(margin)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",12);margin.add_child(column)
	var top:=HBoxContainer.new();top.add_theme_constant_override("separation",12);column.add_child(top)
	heading=Label.new();UI.set_copy(heading, GameText.battle_ui("expedition_art_gallery.ready.heading_text"));heading.add_theme_font_size_override("font_size",24)
	heading.size_flags_horizontal=SIZE_EXPAND_FILL;top.add_child(heading)
	regions=OptionButton.new();regions.custom_minimum_size=Vector2(225,36)
	for item in Biomes.catalogue():
		regions.add_item(UI.Typography.native_item_copy(GameText.battle_ui("expedition_art_gallery.ready") % [item.name, item.stage_range[0], item.stage_range[1]]))
	top.add_child(regions);regions.item_selected.connect(show_region)
	map_view=Map.new();map_view.name="MapView";map_view.size_flags_vertical=SIZE_EXPAND_FILL
	var empty:=Label.new();empty.name="EmptyState";map_view.add_child(empty);column.add_child(map_view)
	map_view.set_available(true);map_view.set_map(null,entries,selection)
	map_view.location_requested.connect(_select)
	map_view.chapter_changed.connect(func(title):UI.set_copy(heading, title))
	var footer:=HBoxContainer.new();column.add_child(footer)
	caption=Label.new();UI.set_copy(caption, GameText.battle_ui("expedition_art_gallery.ready.caption_text"));caption.size_flags_horizontal=SIZE_EXPAND_FILL;footer.add_child(caption)
	var previous:=Button.new();UI.set_copy(previous, "‹");previous.custom_minimum_size=Vector2(44,34);footer.add_child(previous)
	var next:=Button.new();UI.set_copy(next, "›");next.custom_minimum_size=Vector2(44,34);footer.add_child(next)
	previous.pressed.connect(func():show_region(maxi(0,regions.selected-1)))
	next.pressed.connect(func():show_region(mini(9,regions.selected+1)))
	var motion:=CheckButton.new();UI.set_copy(motion, GameText.battle_ui("expedition_art_gallery.ready.motion_text"));motion.button_pressed=true;footer.add_child(motion)
	motion.toggled.connect(func(value):map_view.set_motion_enabled(value))
	show_region.call_deferred(0)

func _select(id: String) -> void:
	selection=id;map_view.set_map(null,entries,id)
	for entry in entries:
		if entry.id==id:UI.set_copy(caption, entry.label);regions.select(int(entry.region_index));break

func show_region(index: int) -> void:
	regions.select(index)
	var entry: Dictionary=entries[index*5+2]
	_select(str(entry.id));map_view.ensure_location_visible(str(entry.id),true)
