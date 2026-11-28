@tool
extends HBoxContainer
## Reusable tiered level signature: a mineral-ink LV seal plate (evolves by camp tier) and crisp numeral.
## In sky_mode (CampDock top-left), renders as a compact Edo heraldic castle crest using Crimson Pro display numerals.
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const CRIMSON_FONT = UI.Typography.NUMERAL_SERIF
static var _crest_num_font: FontVariation
static var _crest_tag_font: FontVariation

var stamp := Label.new()
var number := Label.new()
var suffix := Label.new()
var _plate: PanelContainer
var _plate_style := StyleBoxFlat.new()
var _sky_crest: PanelContainer
var _sky_crest_style := StyleBoxFlat.new()
var _sky_glyph: Control
var _sky_lv_lbl: Label
var _sky_num_lbl: Label
var _sky_rim_col := Color("d8b478")
var _sky_mode := false
var lock_stamp_color := false


static func _ensure_crest_fonts() -> void:
	if _crest_num_font == null:
		_crest_num_font = FontVariation.new()
		_crest_num_font.base_font = CRIMSON_FONT
		_crest_num_font.variation_opentype = {StringName("wght"): 720}
		_crest_num_font.spacing_glyph = 0
	if _crest_tag_font == null:
		_crest_tag_font = FontVariation.new()
		_crest_tag_font.base_font = CRIMSON_FONT
		_crest_tag_font.variation_opentype = {StringName("wght"): 600}
		_crest_tag_font.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.14, 1.0), Vector2.ZERO)


func set_sky_mode(enabled: bool) -> void:
	_sky_mode = enabled
	_ensure_crest_fonts()
	if _plate != null:
		_plate.visible = not enabled
	number.visible = not enabled
	suffix.visible = (not enabled) and (not suffix.text.is_empty())
	if _sky_crest != null:
		_sky_crest.visible = enabled
	for label in [number, suffix]:
		if enabled:
			UI.apply_sky_ink(label, Color("faf4e6"), -1, 0.36, 0.72)
		else:
			label.add_theme_color_override("font_color", Color("3e3328"))
			label.add_theme_constant_override("outline_size", 0)
			label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	set_level(int(number.text) if number.text.is_valid_int() else 1, suffix.text)


func _draw_crest_mon() -> void:
	if _sky_glyph == null:
		return
	var c := _sky_glyph
	# Crisp miniature 10x10 Edo camp gable roof-mon directly on sky (with subtle dark backing shadow for snow/cloud contrast)
	var sh := Color(0.05, 0.03, 0.02, 0.65)
	var rim := _sky_rim_col
	var hi := Color("fff5d6")
	c.draw_rect(Rect2(2, 5, 8, 5), sh)
	c.draw_rect(Rect2(1, 5, 9, 1), sh)
	c.draw_rect(Rect2(4, 1, 2, 1), hi)
	c.draw_rect(Rect2(3, 2, 4, 1), rim)
	c.draw_rect(Rect2(2, 3, 6, 1), rim)
	c.draw_rect(Rect2(1, 4, 8, 1), hi)
	c.draw_rect(Rect2(2, 5, 1, 4), rim)
	c.draw_rect(Rect2(7, 5, 1, 4), rim)
	c.draw_rect(Rect2(4, 6, 2, 3), Color("e68346"))
	c.draw_rect(Rect2(4, 7, 2, 1), hi)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	_ensure_crest_fonts()

	# Standard inline LV badge (for Roster / Cards / CampPage)
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_style.bg_color = Color("7c6548")
	_plate_style.content_margin_left = 3.5
	_plate_style.content_margin_right = 3.5
	_plate_style.content_margin_top = 0.5
	_plate_style.content_margin_bottom = 0.5
	_plate_style.corner_radius_top_left = 2
	_plate_style.corner_radius_top_right = 1
	_plate_style.corner_radius_bottom_left = 1
	_plate_style.corner_radius_bottom_right = 2
	_plate.add_theme_stylebox_override("panel", _plate_style)
	_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_plate)
	_plate.add_child(stamp)
	stamp.text = "LV"
	stamp.add_theme_font_override("font", UI.Typography.ACTION)
	stamp.add_theme_font_size_override("font_size", 10)
	stamp.add_theme_color_override("font_color", Color("faf1dc"))
	add_child(number)
	add_child(suffix)
	for label in [number, suffix]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_color", Color("3e3328"))
		label.add_theme_font_size_override("font_size", 12)
	number.add_theme_font_override("font", UI.Typography.HEADING)
	suffix.add_theme_font_override("font", UI.Typography.CAPTION)

	# Pure Frameless Sky-Ink Edo Rank Crest (zero brown/grey box — floats directly on sky canopy alongside weather & tabs!)
	_sky_crest = PanelContainer.new()
	_sky_crest.name = "SkyCrest"
	_sky_crest.visible = false
	_sky_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var empty_crest := StyleBoxEmpty.new()
	empty_crest.content_margin_left = 2.0
	empty_crest.content_margin_right = 2.0
	empty_crest.content_margin_top = 0.0
	empty_crest.content_margin_bottom = 0.0
	_sky_crest.add_theme_stylebox_override("panel", empty_crest)
	add_child(_sky_crest)

	var crow := HBoxContainer.new()
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crow.add_theme_constant_override("separation", 3)
	_sky_crest.add_child(crow)

	_sky_glyph = Control.new()
	_sky_glyph.custom_minimum_size = Vector2(10, 10)
	_sky_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sky_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_glyph.draw.connect(_draw_crest_mon)
	crow.add_child(_sky_glyph)

	_sky_lv_lbl = Label.new()
	_sky_lv_lbl.text = "Lv"
	_sky_lv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sky_lv_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sky_lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_lv_lbl.add_theme_font_override("font", _crest_tag_font)
	UI.apply_sky_ink(_sky_lv_lbl, Color("edd18a"), 11, 0.44, 0.78)
	crow.add_child(_sky_lv_lbl)

	_sky_num_lbl = Label.new()
	_sky_num_lbl.text = "1"
	_sky_num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sky_num_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sky_num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_num_lbl.add_theme_font_override("font", _crest_num_font)
	UI.apply_sky_ink(_sky_num_lbl, Color("fff8e8"), 16, 0.44, 0.82)
	crow.add_child(_sky_num_lbl)

	set_level(1)


func set_level(value: int, detail := "") -> void:
	number.text = str(value)
	suffix.text = detail
	suffix.visible = (not _sky_mode) and (not detail.is_empty())
	tooltip_text = (GameText.tooltips("level_badge.set_level.tooltip_text") if _sky_mode else "Lv.%d") % value
	# Evolve the mineral seal plate & sky castle crest cleanly across all 5 camp eras
	var bg: Color
	var stamp_col: Color
	var sky_bg: Color
	var sky_rim: Color
	if value >= 30:
		bg = Color("38506b")
		stamp_col = Color("f5d888")
		sky_bg = Color(0.15, 0.23, 0.34, 0.84)
		sky_rim = Color("f7dc88")
	elif value >= 20:
		bg = Color("9e3f2e")
		stamp_col = Color("fbf2e2")
		sky_bg = Color(0.47, 0.16, 0.12, 0.84)
		sky_rim = Color("f5c878")
	elif value >= 10:
		bg = Color("8f6736")
		stamp_col = Color("fbf2d6")
		sky_bg = Color(0.39, 0.28, 0.14, 0.84)
		sky_rim = Color("f2cb72")
	elif value >= 4:
		bg = Color("526d4a")
		stamp_col = Color("f6f4e6")
		sky_bg = Color(0.20, 0.30, 0.21, 0.84)
		sky_rim = Color("b2d9a4")
	else:
		bg = Color("7c6548")
		stamp_col = Color("faf1dc")
		sky_bg = Color(0.27, 0.21, 0.15, 0.80)
		sky_rim = Color("d8b882")
	if not lock_stamp_color:
		stamp.add_theme_color_override("font_color", stamp_col)
	bg.a = 0.56 if _sky_mode else 1.0
	_plate_style.bg_color = bg
	if _sky_num_lbl != null:
		_sky_num_lbl.text = str(value)
		_sky_rim_col = sky_rim
		_sky_lv_lbl.add_theme_color_override("font_color", sky_rim)
		_sky_num_lbl.add_theme_color_override("font_color", Color("fff9ea") if value < 10 else sky_rim.lightened(0.32))
		if _sky_glyph != null:
			_sky_glyph.queue_redraw()


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_crest_num_font = null
	_crest_tag_font = null
