@tool
extends Control
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
## Scene strip composition. Seasonal background and facility textures are replaceable.
const TOP := 32.0
const RAIL := 36.0
const TAB_WIDTH := 104.0
## 顶栏资源格：金币 / 木材 / 铁锭 / 秘银。前两格在 .tscn 里，后两格由
## _ensure_extra_resources() 在运行时补——组员的场景只有两种资源，
## 在这里补既不冲突场景文件，也不会因为场景重排而错位。
const RESOURCES := [
	{"key": "gold", "icon": "coin", "tip": "金币 · 招募、升级与营火扩建", "color": "gold"},
	{"key": "wood", "icon": "wood", "tip": "木材 · 通用建材与游侠强化", "color": "wood"},
	{"key": "iron", "icon": "iron", "tip": "铁锭 · 守卫强化与营火扩建", "color": "iron"},
	{"key": "metals", "icon": "metal", "tip": "秘银 · 突破与觉醒，星台每 12 小时凝 1 枚", "color": "metals"},
]
## 顶栏底是米色羊皮纸（#eee6cc），数字必须是深色才看得见。
## 之前 iron 借用了 UI.INK —— 那是深色主题的浅米白 #e8dfcc，压在米色底上几乎完全隐形。
## 这四个颜色与场景里 Gold / Wood 两个 Label 的 font_color 同一族，四格亮度一致。
const RESOURCE_COLORS := {
	"gold": Color("a56632"),
	"wood": Color("3c7865"),
	"iron": Color("454a52"),
	"metals": Color("3f5a72"),
}
var refs := {}
var nav := {}
var background_texture: Texture2D
var scenery: Control
var foreground_scenery: Control
@onready var residents: Control = $Residents
var message_timer: Timer
var save_failed := false
var resource_width := 340.0
var status_width := 210.0

func _ready() -> void:
	refs = Bindings.collect(self, "dock_ref")
	nav = Bindings.collect(self, "dock_nav")
	scenery = $Scenery
	foreground_scenery = $ForegroundScenery
	message_timer = $MessageTimer
	_ensure_extra_resources()
	_style_chrome()
	message_timer.timeout.connect(func(): refs.toast.visible = false; _update_status())
	for button in [refs.home, nav.expedition]:
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		button.toggled.connect(func(_pressed): queue_redraw())
	resized.connect(arrange)
	arrange()

## 补齐 .tscn 里没有的两格资源。节点同时写 game_ref 与 dock_ref，
## 这样 GameView 的 Bindings.collect(self, "game_ref") 也能拿到同一批节点。
func _ensure_extra_resources() -> void:
	for entry in RESOURCES:
		var key := String(entry.key)
		var icon_key := String(key) + "_icon"
		if refs.has(key) and refs.has(icon_key):
			continue
		var label := Label.new()
		label.name = key.capitalize()
		label.theme_type_variation = "CaptionLabel"
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_color_override("font_color", RESOURCE_COLORS[String(entry.color)])
		label.add_theme_font_size_override("font_size", 12)
		label.tooltip_text = String(entry.tip)
		label.set_meta("dock_ref", key)
		label.set_meta("game_ref", key)
		add_child(label)
		refs[key] = label
		var rect := TextureRect.new()
		rect.name = key.capitalize() + "Icon"
		rect.texture = UI.icon(String(entry.icon))
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.tooltip_text = String(entry.tip)
		rect.set_meta("dock_ref", icon_key)
		rect.set_meta("game_ref", icon_key)
		add_child(rect)
		refs[icon_key] = rect

func arrange() -> void:
	if refs.is_empty() or size.x < 400 or size.y < 128:
		return
	status_width = minf(210, (size.x - TAB_WIDTH * 2) / 2 - 12)
	resource_width = minf(340, (size.x - TAB_WIDTH * 2) / 2 - 12)
	_arrange_resources()
	residents.set_ground(scenery.position.y + scenery.ground_level() - residents.position.y)
	if has_node("Atmosphere"):
		$Atmosphere.material.set_shader_parameter("extent", $Atmosphere.size)
	queue_redraw()

## 四格等分右上角。场景里写的 offset 只当编辑器预览，运行时一律按实际宽度重排，
## 免得两格变四格之后挤成一团。
func _arrange_resources() -> void:
	var slot := resource_width / float(RESOURCES.size())
	var base := size.x - resource_width
	for i in range(RESOURCES.size()):
		var key := String(RESOURCES[i].key)
		var label: Label = refs.get(key)
		var rect: TextureRect = refs.get(key + "_icon")
		var left := base + slot * i
		if is_instance_valid(rect):
			rect.position = Vector2(left + 4, 12)
			rect.size = Vector2(16, 16)
		if is_instance_valid(label):
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.position = Vector2(left + 22, 9)
			label.size = Vector2(maxf(24.0, slot - 24.0), 22)


func set_background(texture: Texture2D) -> void:
	background_texture = texture
	if is_instance_valid(scenery):
		scenery.visible = texture == null
	if is_instance_valid(foreground_scenery):
		foreground_scenery.visible = texture == null
	queue_redraw()

func show_message(value: String) -> void:
	refs.toast.text = value
	refs.toast.visible = true
	message_timer.start()
	_update_status()

func set_save_failed(failed: bool) -> void:
	save_failed = failed
	_update_status()

func _update_status() -> void:
	refs.save_status.visible = save_failed
	refs.camp_badge.visible = not save_failed and not refs.toast.visible
	if save_failed:
		refs.toast.visible = false

func window_polygon() -> PackedVector2Array:
	# The continuous paper header and its native input region share one outline.
	var w := size.x
	return PackedVector2Array([Vector2(2, 0), Vector2(w - 2, 0), Vector2(w, 2), Vector2(w, size.y), Vector2(0, size.y), Vector2(0, 2)])

func _style_chrome() -> void:
	for button in [refs.home, nav.expedition]:
		for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, Color("493e31"))
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("h_separation", 8)
	for button in [refs.compact_dock, refs.save, refs.hide_dock, refs.dock_drag, nav.settings, refs.quit]:
		# Large input targets remain; only the visual chrome becomes lighter.
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", UI.ornament("f8f0da", "d0bd96", 4, "button"))
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, UI.ornament("dcc8a3", "b29b72", 4, "button"))
		button.add_theme_stylebox_override("focus", UI.ornament("00000000", "a5794e", 4, "focus"))
		button.add_theme_constant_override("icon_max_width", 17)
	refs.camp_badge.add_theme_color_override("font_color", Color("5e7159"))

func _draw() -> void:
	if refs.is_empty() or size.x < 1:
		return
	var w := size.x
	var h := size.y
	var scene := Rect2(0, TOP, w, h - TOP)
	if background_texture != null:
		var extent := background_texture.get_size()
		var factor := maxf(scene.size.x / extent.x, scene.size.y / extent.y)
		var crop := scene.size / factor
		draw_texture_rect_region(background_texture, scene, Rect2(Vector2((extent.x - crop.x) / 2, extent.y - crop.y), crop))
	else:
		draw_rect(scene, Color("d8e9e5"))
	# One quiet paper surround replaces the stacked raised control frames.
	draw_rect(Rect2(0, 0, w, TOP), Color("eee8d8"))
	draw_line(Vector2(2, 1), Vector2(w - 2, 1), Color("faf5e8"))
	draw_line(Vector2(0, TOP - 1), Vector2(w, TOP - 1), Color("b9ad91"))
	for x in [0.0, w - RAIL]:
		draw_rect(Rect2(x, TOP, RAIL, h - TOP), Color("e7dfca"))
		for index in [1, 2]:
			var y: float = TOP + (h - TOP) * index / 3.0
			draw_line(Vector2(x + 10, y), Vector2(x + RAIL - 10, y), Color("c9b995"))
	draw_line(Vector2(RAIL - 1, TOP), Vector2(RAIL - 1, h), Color("baae91"))
	draw_line(Vector2(w - RAIL, TOP), Vector2(w - RAIL, h), Color("baae91"))
	draw_line(Vector2(0, h - 1), Vector2(w, h - 1), Color("b6a887"))
	# Compact navigation reads like two labels on a single wooden rail.
	for i in range(2):
		var button: Button = refs.home if i == 0 else nav.expedition
		var selected := button.button_pressed
		var hovered := button.is_hovered() or button.has_focus()
		var x := w / 2 - TAB_WIDTH + TAB_WIDTH * i
		if selected or hovered:
			draw_style_box(UI.ornament("e1cfab" if selected else "f7efdd", "c6b18b", 0, "button"), Rect2(x + 4, 4, TAB_WIDTH - 8, TOP - 8))
		if selected:
			draw_line(Vector2(x + 18, TOP - 4), Vector2(x + TAB_WIDTH - 18, TOP - 4), Color("985e45"), 2.0)
		elif hovered:
			draw_line(Vector2(x + 22, TOP - 4), Vector2(x + TAB_WIDTH - 22, TOP - 4), Color("b4a17d"))
	# Resource dividers group the inventory without boxing every number.
	var slot := resource_width / float(RESOURCES.size())
	for index in range(1, RESOURCES.size()):
		var x := w - resource_width + slot * index
		draw_line(Vector2(x, 10), Vector2(x, 23), Color("d3c6aa"))
