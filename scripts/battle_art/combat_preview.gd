extends Control
## Isolated formal expedition renderer. Never reads or writes a player save.
const Layer=preload("res://scripts/views/expedition/battle/expedition_battle_layer.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
const Data=preload("res://scripts/models/game_data.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const UI=preload("res://scripts/views/shared/widgets/ui_theme.gd")
var battle: Control
var layer: Control
var simulation=Expedition.new()
var paused:=false
var theme_id:="art_spring_shrine"
var layout_stage := 0
var layout_selector: OptionButton
var theme_selector: OptionButton
var light_selector: OptionButton
var light_profile: String
func _ready() -> void:
	if get_parent()==get_tree().root:
		var window:=get_window()
		window.title=GameText.battle_ui("combat_preview.ready.window_title")
		window.transparent=false;window.transparent_bg=false;window.borderless=false
		window.unfocusable=false;window.always_on_top=false;window.unresizable=false
		window.min_size=Vector2i(640,480);window.size=Vector2i(1280,860)
		window.content_scale_size=window.size
		window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	layer=Layer.new();add_child(layer);layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.offset_top=48
	battle=layer.battle_view
	layer.abort_requested.connect(restart)
	var choices:=HBoxContainer.new();choices.theme=UI.create();choices.add_theme_constant_override("separation",12)
	add_child(choices);choices.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	choices.offset_left=16;choices.offset_right=-16;choices.offset_top=6;choices.offset_bottom=42
	layout_selector = _choice(choices,GameText.battle_ui("combat_preview.ready.layout_selector"))
	var seen := {}
	for index in Expedition.total_stages():
		var id: String = Expedition.layout_id_at(index)
		if seen.has(id) or not Expedition.MAPS.has(id): continue
		seen[id] = true
		layout_selector.add_item(Expedition.MAPS[id].name)
		layout_selector.set_item_metadata(layout_selector.item_count-1,index)
	layout_selector.item_selected.connect(func(index):
		layout_stage = int(layout_selector.get_item_metadata(index))
		restart()
		battle.reset_camera())
	theme_selector = _choice(choices,GameText.battle_ui("combat_preview.ready.theme_selector"))
	theme_selector.get_popup().max_size=Vector2i(4096,420)
	theme_selector.item_selected.connect(func(index):set_scene_theme(theme_selector.get_item_metadata(index)))
	light_selector = _choice(choices,GameText.battle_ui("combat_preview.ready.light_selector"))
	for profile in Library.LIGHT_LABELS:
		light_selector.add_item(Library.LIGHT_LABELS[profile])
		light_selector.set_item_metadata(light_selector.item_count-1,profile)
	light_selector.item_selected.connect(func(index):
		light_profile=str(light_selector.get_item_metadata(index))
		layer.set_snapshot(display_snapshot()))
	_sync_theme_choices()
	var hint:=Label.new();hint.text=GameText.battle_ui("combat_preview.ready.hint_text");hint.z_index=2
	hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color",Color("645642"));hint.add_theme_font_size_override("font_size",11)
	add_child(hint);hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left=16;hint.offset_top=-28;hint.offset_right=300;hint.offset_bottom=-8
	restart()

func _choice(row: HBoxContainer, caption: String) -> OptionButton:
	var label := Label.new()
	label.text = caption
	label.add_theme_color_override("font_color",Color("645642"))
	row.add_child(label)
	var choice := OptionButton.new()
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(choice)
	return choice

func _sync_theme_choices() -> void:
	var recipes := Library.theme_ids()
	theme_selector.clear()
	for id in recipes:
		theme_selector.add_item(id)
		theme_selector.set_item_metadata(theme_selector.item_count-1,id)
	theme_selector.select(recipes.find(theme_id))
	light_profile=Library.recipe(theme_id).effects.profile
	light_selector.select(Library.LIGHT_LABELS.keys().find(light_profile))

func set_scene_theme(id: String) -> bool:
	if Library.recipe(id).is_empty():return false
	theme_id=Library.canonical_recipe(id)
	_sync_theme_choices()
	restart();battle.reset_camera();return true

func display_snapshot() -> Dictionary:
	var shot: Dictionary=simulation.snapshot().duplicate(true)
	if not shot.is_empty():
		shot.map=Library.with_appearance(shot.map,{"theme":theme_id,"seed":20261109,"effects":{"profile":light_profile}},true)
	return shot
func restart() -> void:
	layer.clear()
	simulation.begin(layout_stage,["knight","ranger","cleric"],Data.starting_state().roster,7)
	layer.set_snapshot(display_snapshot())
	for sprite in battle._sprites.values():sprite.speed_scale=0.0 if paused else 1.0
func _process(delta: float) -> void:
	if paused:return
	simulation.tick(minf(delta,.1));layer.set_snapshot(display_snapshot())
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode==KEY_R:restart()
	elif event.keycode==KEY_SPACE:
		paused=not paused;battle.set_process(not paused);battle.set_motion_enabled(not paused)
		for sprite in battle._sprites.values():sprite.speed_scale=0.0 if paused else 1.0
