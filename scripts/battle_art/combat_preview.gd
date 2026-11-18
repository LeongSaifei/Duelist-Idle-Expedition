extends Control
## Isolated formal expedition renderer. Never reads or writes a player save.
const Layer=preload("res://scripts/views/expedition_battle_layer.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
const Data=preload("res://scripts/models/game_data.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const UI=preload("res://scripts/views/ui_theme.gd")
var battle: Control
var layer: Control
var simulation=Expedition.new()
var paused:=false
var theme_id:="spring_shrine"
var theme_selector: OptionButton
func _ready() -> void:
	if get_parent()==get_tree().root:
		var window:=get_window()
		window.title="远征战斗预览 · 滚轮缩放 / 中键拖动"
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
	var title:=Label.new();title.text="战斗场景";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color",Color("645642"));choices.add_child(title)
	theme_selector=OptionButton.new();theme_selector.custom_minimum_size=Vector2(225,34);choices.add_child(theme_selector)
	for id in Library.THEME_IDS:theme_selector.add_item(str(Library.recipe(id).get("name",id)))
	theme_selector.select(Library.THEME_IDS.find(theme_id))
	theme_selector.item_selected.connect(func(index):set_scene_theme(Library.THEME_IDS[index]))
	var hint:=Label.new();hint.text="战斗预览 · 空格暂停 · R 重播";hint.z_index=2
	hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color",Color("645642"));hint.add_theme_font_size_override("font_size",11)
	add_child(hint);hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left=16;hint.offset_top=-28;hint.offset_right=300;hint.offset_bottom=-8
	restart()

func set_scene_theme(id: String) -> bool:
	if not id in Library.THEME_IDS:return false
	theme_id=id
	if is_instance_valid(theme_selector):theme_selector.select(Library.THEME_IDS.find(id))
	restart();battle.reset_camera();return true

func display_snapshot() -> Dictionary:
	var shot: Dictionary=simulation.snapshot().duplicate(true)
	if not shot.is_empty():
		var seed: int=shot.get("map",{}).get("visual",{}).get("seed",20261101)
		shot.map.visual=Library.preset(theme_id);shot.map.visual.seed=seed
		shot.map.name=Library.recipe(theme_id).get("name",shot.map.get("name","战斗预览"))
	return shot
func restart() -> void:
	layer.clear()
	simulation.begin(0,["knight","ranger","cleric"],Data.starting_state().roster,7)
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
