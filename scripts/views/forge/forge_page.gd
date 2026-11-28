extends Control
## 兵装锻坊主页面（1120 × 700 无顶栏全幅固定画布 · 504px 中幅克制差异化工位台）。
## 极简减法与和风匠造体验：
## - 全景零常驻黑底浮牌，左上「‹ 庭院」+ 静默杉木铭牌，底沿「金币 + 六系资材」点击直达熔炉
## - 顶沿双麻绳悬檐四工位木额（熔炉 · 刀铭 · 研造 · 油膏），工位展开时与底栏互斥且居中对齐工位台
## - 四大差异化精巧工位（零啰嗦说明文、零 OptionButton、全部操作一步直达）：
##   1. 刀铭刃架：黑漆像素铭印刃架 + 末格「＋ 新铸」锻印（免顶栏切页）+ 成员名签一键佩卸
##   2. 红砖熔炉：双坩埚炭火流道 + 左源右目一步直选（选同料自动对调）+ ×1/×3/×5/满炉竹筹
##   3. 军械图卷案：上下木轴展开图卷 + 像素工坊徽记 + 行内「现效 → 下阶」直显
##   4. 药油铜釜：厚杉木铜釜油瓶层板 + 双队军旗胜场圆珠（存瓶直涂 / 零瓶一键现熬涂抹）

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal forge_action_requested(action: String, payload: String)
signal bag_item_use_requested(item_id: String)
signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal camp_expand_requested
signal camp_requested
signal sound_requested(kind: String)

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Data = preload("res://scripts/models/game_data.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ForgeContract = preload("res://scripts/contracts/forge_contract.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CraftButtons = preload("res://scripts/views/camp/camp_craft_buttons.gd")
const ForgeButtons = preload("res://scripts/views/forge/forge_craft_buttons.gd")
const ForgeStage = preload("res://scripts/views/forge/forge_workshop_stage.gd")
const InteriorArt = preload("res://scripts/views/forge/forge_interior_art.gd")
const QuickMenu = preload("res://scripts/views/camp/camp_npc_quick_menu.gd")
const MapChrome = preload("res://scripts/views/expedition/expedition_map_chrome.gd")

const WALNUT_TEX: Texture2D = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX: Texture2D = preload("res://assets/ui/samurai/textures/washi_paper.png")

const DRAWER_W := 504.0
const STATION_ORDER := ["smelt", "inscriptions", "doctrines", "oils"]
static var STATION_META: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/forge_ui.json").data["forge_page.station_meta"])
const DOCTRINE_ICONS := {
	"tempering": "forge",
	"smelting": "smelt",
	"engraving": "inscription",
	"provisions": "oil",
}

var stage: Control
var back_to_camp_btn: Button
var nameplate: PanelContainer
var nameplate_label: Label
var eave_bar: Control
var eave_buttons := {}
var veranda_bar: PanelContainer
var veranda_gold_lbl: Label
var mat_chips := {}

var drawer_box: PanelContainer
var drawer: PanelContainer
var drawer_title: Label
var drawer_sub: Label
var drawer_gold_lbl: Label
var body_host: VBoxContainer
var washi_sheet: PanelContainer
var washi_body: VBoxContainer
var action_ledge: PanelContainer
var ledge_cost: Label
var primary_seal_btn: Button
var salvage_btn: Button
var stamp_fx: ShopCraftChrome.HankoStampFx

var quick_menu: QuickMenu

var active_station := ""
var motion_enabled := true
var _snapshot := {}
var _forge := {}
var _daylight := Vector3(0.15, 0.0, 0.85)
var _env := {"season": 0, "weather": 0, "day_bucket": 1, "festival": "", "minute": 600.0}
var _drawer_t := 0.0
var _drawer_tween: Tween
var _folio_tween: Tween
var _nudge_tween: Tween

# Tactile workbench selection state
var _ins_tab := 0 # 0 = 刃架 (rack with inline +新铸), 1 = 新铸图谱 (6-recipe forge picker)
var _selected_ins_uid := -1
var _selected_recipe_id := "ironwall"
var _salvage_armed_uid := -1
var _salvage_timer := 0.0

var _smelt_from := "wood"
var _smelt_to := "iron"
var _smelt_batches := 1

var _selected_doctrine_id := "tempering"
var _selected_oil_id := "whetstone"

var _primary_callback: Callable = Callable()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()
	set_process(false)
	resized.connect(_sync_drawer_geometry)


func _process(delta: float) -> void:
	if _salvage_timer > 0.0:
		_salvage_timer = maxf(0.0, _salvage_timer - delta)
		if _salvage_timer <= 0.0 and _salvage_armed_uid >= 0:
			_salvage_armed_uid = -1
			_rebuild_folio()
	if _salvage_timer <= 0.0:
		set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var win := get_window()
	if win != null and not win.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_ENTER or kc == KEY_KP_ENTER:
			if not active_station.is_empty() and not (quick_menu != null and quick_menu.is_open):
				if primary_seal_btn != null and primary_seal_btn.visible:
					if not primary_seal_btn.disabled and _primary_callback.is_valid():
						_primary_callback.call()
					else:
						_nudge_blocked_ledge()
					get_viewport().set_input_as_handled()


func _build_ui() -> void:
	# 1. Full-bleed high-craft pixel smithy stage
	stage = ForgeStage.new()
	stage.name = "ForgeStage"
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.station_clicked.connect(func(key: String):
		if active_station == key:
			close_drawer()
		else:
			open_station(key))
	stage.genzo_clicked.connect(_open_genzo_card)
	stage.empty_clicked.connect(func():
		if quick_menu != null and quick_menu.is_open:
			_close_genzo_card()
		elif not active_station.is_empty():
			close_drawer())
	stage.feedback_audio_requested.connect(func(kind: String): sound_requested.emit(kind))
	add_child(stage)

	# 2. Top-left Return Pass ("‹ 庭院") + Quiet Cedar Nameplate ("兵装锻坊")
	var top_left_row := HBoxContainer.new()
	top_left_row.name = "TopLeftChrome"
	top_left_row.position = Vector2(20, 14)
	top_left_row.add_theme_constant_override("separation", 8)
	add_child(top_left_row)

	back_to_camp_btn = Button.new()
	back_to_camp_btn.name = "BackToCampButton"
	back_to_camp_btn.text = GameText.forge_ui("forge_page.build_ui.back_to_camp_btn_text")
	back_to_camp_btn.tooltip_text = GameText.tooltips("shop_page.build_ui.back_to_camp_btn")
	back_to_camp_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_to_camp_btn.focus_mode = Control.FOCUS_NONE
	back_to_camp_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_return_pass(back_to_camp_btn)
	back_to_camp_btn.pressed.connect(func():
		sound_requested.emit("wood")
		camp_requested.emit())
	top_left_row.add_child(back_to_camp_btn)

	nameplate = PanelContainer.new()
	nameplate.name = "Nameplate"
	nameplate.mouse_filter = Control.MOUSE_FILTER_PASS
	var np_box := UI.flat_box({
		"bg_color": Color("362418ea"),
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"shadow_size": 6,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.06, 0.04, 0.02, 0.36),
		"content_margin_left": 12.0,
		"content_margin_right": 14.0,
		"content_margin_top": 5.0,
		"content_margin_bottom": 5.0,
	})
	nameplate.add_theme_stylebox_override("panel", np_box)
	nameplate.draw.connect(func():
		var s := nameplate.size
		if s.x < 12.0:
			return
		nameplate.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 1.5), Color("d4b068", 0.42))
		nameplate.draw_rect(Rect2(4.0, 6.0, 2.5, s.y - 12.0), Color("b8432e")))
	top_left_row.add_child(nameplate)

	nameplate_label = Label.new()
	nameplate_label.text = GameText.forge_ui("forge_page.build_ui.nameplate_label_text")
	Typography.apply(nameplate_label, &"heading")
	nameplate_label.add_theme_font_size_override("font_size", 15)
	nameplate_label.add_theme_color_override("font_color", Color("fbf0d6"))
	nameplate.add_child(nameplate_label)

	# 3. Top Hanging Cedar Eave Plaques (Icon-Only) centered right above the 504px right workbench
	eave_bar = Control.new()
	eave_bar.name = "StationEaveBar"
	eave_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	eave_bar.offset_left = -(DRAWER_W + 18.0)
	eave_bar.offset_right = -18.0
	eave_bar.offset_top = 12.0
	eave_bar.offset_bottom = 48.0
	eave_bar.visible = false
	eave_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(eave_bar)

	var eave_row := HBoxContainer.new()
	eave_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	eave_row.alignment = BoxContainer.ALIGNMENT_CENTER
	eave_row.add_theme_constant_override("separation", 12)
	eave_bar.add_child(eave_row)

	var station_icons := {"inscriptions": "inscription", "smelt": "smelt", "doctrines": "doctrine", "oils": "oil"}
	for key: String in STATION_ORDER:
		var btn := Button.new()
		btn.name = "Eave_" + key
		btn.text = ""
		btn.tooltip_text = String(STATION_META[key].title)
		btn.focus_mode = Control.FOCUS_NONE
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_constant_override("h_separation", 0)
		btn.set_meta("ui_custom_audio", true)
		btn.custom_minimum_size = Vector2(46, 34)
		CraftButtons.style_eave_tag(btn, false)
		UI.button_icon(btn, String(station_icons.get(key, "forge")), 18, &"dark_color")
		btn.draw.connect(func():
			var bs := btn.size
			btn.draw_line(Vector2(10.0, -12.0), Vector2(10.0, 3.0), Color("d4c09b", 0.78), 1.5)
			btn.draw_line(Vector2(bs.x - 10.0, -12.0), Vector2(bs.x - 10.0, 3.0), Color("d4c09b", 0.78), 1.5)
			btn.draw_circle(Vector2(10.0, 4.0), 1.6, Color("c49c54", 0.85))
			btn.draw_circle(Vector2(bs.x - 10.0, 4.0), 1.6, Color("c49c54", 0.85)))
		var k: String = key
		btn.pressed.connect(func():
			if active_station == k:
				close_drawer()
			else:
				open_station(k))
		eave_row.add_child(btn)
		eave_buttons[key] = btn

	# 4. Slim Bottom Cedar Veranda Trough (Gold + 6 live materials — click any material to smelt!)
	veranda_bar = PanelContainer.new()
	veranda_bar.name = "VerandaDock"
	veranda_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	veranda_bar.offset_left = 22.0
	veranda_bar.offset_right = -22.0
	veranda_bar.offset_top = -50.0
	veranda_bar.offset_bottom = -10.0
	var vb_style := UI.flat_box({
		"bg_color": Color("342317ee"),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 8,
		"shadow_offset": Vector2(0, -2),
		"shadow_color": Color(0.05, 0.03, 0.01, 0.36),
		"content_margin_left": 14.0,
		"content_margin_right": 14.0,
		"content_margin_top": 5.0,
		"content_margin_bottom": 5.0,
	})
	veranda_bar.add_theme_stylebox_override("panel", vb_style)
	veranda_bar.draw.connect(func():
		var s := veranda_bar.size
		if s.x < 16.0:
			return
		veranda_bar.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, s), true, Color(1.0, 0.96, 0.90, 0.24))
		veranda_bar.draw_rect(Rect2(6.0, 0.0, s.x - 12.0, 1.2), Color("d4b068", 0.36)))
	add_child(veranda_bar)

	var mats_row := HBoxContainer.new()
	mats_row.name = "MaterialTrough"
	mats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mats_row.add_theme_constant_override("separation", 10)
	veranda_bar.add_child(mats_row)

	# Quiet Gold Purse Tally on left of veranda trough
	var g_wrap := HBoxContainer.new()
	g_wrap.add_theme_constant_override("separation", 5)
	var g_ico := TextureRect.new()
	g_ico.texture = UI.icon("coin", &"dark")
	g_ico.custom_minimum_size = Vector2(15, 15)
	g_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	g_wrap.add_child(g_ico)
	veranda_gold_lbl = Label.new()
	veranda_gold_lbl.text = "0"
	Typography.apply(veranda_gold_lbl, &"heading")
	veranda_gold_lbl.add_theme_font_size_override("font_size", 13)
	veranda_gold_lbl.add_theme_color_override("font_color", Color("f4d793"))
	g_wrap.add_child(veranda_gold_lbl)
	mats_row.add_child(g_wrap)

	var v_div := ColorRect.new()
	v_div.custom_minimum_size = Vector2(1, 18)
	v_div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v_div.color = Color("d4b068", 0.26)
	mats_row.add_child(v_div)

	for mat_id: String in ForgeWorkshop.SMELT_MATERIALS:
		var chip := Button.new()
		chip.name = "Mat_" + mat_id
		chip.focus_mode = Control.FOCUS_NONE
		chip.set_meta("ui_custom_audio", true)
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chip.custom_minimum_size = Vector2(94, 28)
		chip.icon = UI.icon(mat_id, &"dark_color")
		chip.expand_icon = true
		chip.add_theme_constant_override("icon_max_width", 16)
		chip.add_theme_constant_override("h_separation", 6)
		Typography.apply(chip, &"caption")
		chip.add_theme_font_size_override("font_size", 12)
		var c_norm := UI.flat_box({
			"bg_color": Color("261910a8"),
			"corner_radius_top_left": 2, "corner_radius_top_right": 2,
			"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
			"content_margin_left": 8.0,
			"content_margin_right": 8.0,
		})
		var c_hov := c_norm.duplicate()
		c_hov.bg_color = Color("4a3220d8")
		chip.add_theme_stylebox_override("normal", c_norm)
		chip.add_theme_stylebox_override("hover", c_hov)
		chip.add_theme_stylebox_override("pressed", c_hov)
		chip.add_theme_stylebox_override("focus", c_hov)
		chip.add_theme_color_override("font_color", Color("f4e8d1"))
		chip.add_theme_color_override("font_hover_color", Color("fff6e0"))
		chip.text = "%s 0" % Data.material_name(mat_id)
		chip.tooltip_text = GameText.tooltips("forge_page.build_ui.chip") % Data.material_name(mat_id)
		var mid := mat_id
		chip.pressed.connect(func(): open_smelt_for(mid))
		mats_row.add_child(chip)
		mat_chips[mat_id] = chip

	# 5. Right 504px Adaptive Dark-Walnut Craft Workbench Container
	drawer_box = PanelContainer.new()
	drawer = drawer_box
	drawer_box.name = "StationDrawer"
	drawer_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	drawer_box.size = Vector2(DRAWER_W, 480.0)
	drawer_box.visible = false
	drawer_box.mouse_filter = Control.MOUSE_FILTER_STOP
	drawer_box.add_theme_stylebox_override("panel", UI.padded_ornament("362418f8", "8c6645", 13.0, 11.0, "panel", false, "wood_drawer"))
	drawer_box.draw.connect(func():
		var s := drawer_box.size
		if s.x > 16.0 and s.y > 16.0:
			drawer_box.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, s), true, Color(1.0, 0.96, 0.90, 0.24))
			drawer_box.draw_rect(Rect2(4, 0, s.x - 8, 1.5), Color("d6b272", 0.50))
			for pt in [Vector2(8, 8), Vector2(s.x - 8, 8), Vector2(8, s.y - 8), Vector2(s.x - 8, s.y - 8)]:
				drawer_box.draw_rect(Rect2(pt - Vector2(2, 2), Vector2(4, 4)), Color("c49c54", 0.70)))
	drawer_box.gui_input.connect(_on_folio_gui_input)
	add_child(drawer_box)

	var d_col := VBoxContainer.new()
	d_col.name = "FolioColumn"
	d_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_col.add_theme_constant_override("separation", 8)
	drawer_box.add_child(d_col)

	# 5a. Direct Walnut Header (Single-line Title + Quiet Discount Tag + Live Gold + Quiet × Close)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	d_col.add_child(hdr)

	var tcol := HBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 8)
	hdr.add_child(tcol)

	drawer_title = Label.new()
	Typography.apply(drawer_title, &"heading")
	drawer_title.add_theme_font_size_override("font_size", 16)
	drawer_title.add_theme_color_override("font_color", Color("fbf1dc"))
	tcol.add_child(drawer_title)

	drawer_sub = Label.new()
	drawer_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(drawer_sub, &"caption")
	drawer_sub.add_theme_font_size_override("font_size", 11)
	drawer_sub.add_theme_color_override("font_color", Color("d6b87c"))
	tcol.add_child(drawer_sub)

	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 4)
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p_ico := TextureRect.new()
	p_ico.texture = UI.icon("coin", &"dark")
	p_ico.custom_minimum_size = Vector2(14, 14)
	p_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	purse.add_child(p_ico)
	drawer_gold_lbl = Label.new()
	drawer_gold_lbl.text = "0"
	Typography.apply(drawer_gold_lbl, &"heading")
	drawer_gold_lbl.add_theme_font_size_override("font_size", 13)
	drawer_gold_lbl.add_theme_color_override("font_color", Color("f4d793"))
	purse.add_child(drawer_gold_lbl)
	hdr.add_child(purse)

	var close_btn := Button.new()
	close_btn.name = "CloseDrawer"
	close_btn.text = "×"
	close_btn.custom_minimum_size = Vector2(26, 26)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.tooltip_text = GameText.tooltips("camp_recruit_dossier.ready.close_btn")
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_quiet_close(close_btn)
	close_btn.pressed.connect(close_drawer)
	hdr.add_child(close_btn)

	# 5b. Station-Specific Physical Fixture Host (zero generic wrapper!)
	body_host = VBoxContainer.new()
	body_host.name = "BodyHost"
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.add_theme_constant_override("separation", 8)
	d_col.add_child(body_host)

	# Legacy references kept cleanly alive inside body_host when needed
	washi_sheet = null
	washi_body = body_host

	# 5c. Bottom Walnut Action Ledge (cost readout + ONE centered cinnabar hanko seal + quiet salvage!)
	action_ledge = PanelContainer.new()
	action_ledge.name = "ActionLedge"
	action_ledge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var al_empty := StyleBoxEmpty.new()
	al_empty.content_margin_left = 4.0
	al_empty.content_margin_right = 4.0
	al_empty.content_margin_top = 4.0
	al_empty.content_margin_bottom = 2.0
	action_ledge.add_theme_stylebox_override("panel", al_empty)
	d_col.add_child(action_ledge)

	var ledge_col := VBoxContainer.new()
	ledge_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledge_col.add_theme_constant_override("separation", 6)
	action_ledge.add_child(ledge_col)

	ledge_cost = Label.new()
	ledge_cost.name = "LedgeCost"
	ledge_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ledge_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(ledge_cost, &"caption")
	ledge_cost.add_theme_font_size_override("font_size", 11)
	ledge_cost.add_theme_color_override("font_color", Color("e8d6b7"))
	ledge_col.add_child(ledge_cost)

	var seal_row := HBoxContainer.new()
	seal_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seal_row.add_theme_constant_override("separation", 10)
	ledge_col.add_child(seal_row)

	primary_seal_btn = Button.new()
	primary_seal_btn.name = "PrimarySeal"
	ForgeButtons.style_forge_seal(primary_seal_btn)
	primary_seal_btn.custom_minimum_size = Vector2(188, 38)
	primary_seal_btn.pressed.connect(func():
		if _primary_callback.is_valid():
			_primary_callback.call())
	seal_row.add_child(primary_seal_btn)

	salvage_btn = Button.new()
	salvage_btn.name = "SalvageButton"
	salvage_btn.text = Glossary.verb("salvage")
	salvage_btn.visible = false
	ForgeButtons.style_quiet_salvage(salvage_btn, false)
	salvage_btn.pressed.connect(_on_salvage_pressed)
	seal_row.add_child(salvage_btn)

	# Instant Vermilion Hanko Stamp FX overlay inside workbench
	stamp_fx = ShopCraftChrome.HankoStampFx.new()
	stamp_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	drawer_box.add_child(stamp_fx)

	# 6. Genzo Neighbor Contextual QuickMenu (reuses canonical CampNpcQuickMenu)
	_build_genzo_menu()


func _build_genzo_menu() -> void:
	quick_menu = QuickMenu.new()
	quick_menu.name = "ForgeNpcQuickMenu"
	quick_menu.interact_requested.connect(func(nid: String, verb: String):
		var g_snd := "furnace_bellows" if verb == "greet" or verb.begins_with("venue:") else ("seal" if verb == "gift" else "anvil_tink")
		sound_requested.emit(g_snd)
		npc_interact_requested.emit(nid, verb))
	quick_menu.codex_jump_requested.connect(func(nid: String):
		npc_codex_requested.emit(nid))
	quick_menu.closed.connect(func():
		if stage != null:
			stage.set_quick_menu_open(false))
	add_child(quick_menu)


## ── 公共接口（GameView 调用）───────────────────────────────────────────────────
func render(snapshot: Dictionary) -> void:
	present(snapshot)


func present(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_forge = snapshot.get("forge", {})
	if stage != null:
		stage.apply_snapshot(_forge)
	_refresh_chrome()
	if not active_station.is_empty():
		_rebuild_folio()
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _genzo_perk_badge())


func open_station(key: String, focus_member := "", target_mat := "") -> void:
	if not STATION_META.has(key):
		return
	_close_genzo_card()
	var mat_target := target_mat if not target_mat.is_empty() else (focus_member if key == "smelt" else "")
	if key == "smelt" and ForgeWorkshop.SMELT_MATERIALS.has(mat_target):
		_smelt_to = mat_target
		if _smelt_from == _smelt_to:
			_smelt_from = "wood" if _smelt_to != "wood" else "iron"
	elif key == "inscriptions":
		var rack: Array = _forge.get("rack", [])
		if not focus_member.is_empty():
			_ins_tab = 0
			for item in rack:
				if String(item.get("owner", "")) == focus_member:
					_selected_ins_uid = int(item.uid)
					break
		elif rack.is_empty():
			_ins_tab = 1
		else:
			_ins_tab = 0
	_salvage_armed_uid = -1
	var switching_open := not active_station.is_empty() and active_station != key
	active_station = key
	sound_requested.emit("paper")
	_sync_eave_tags()
	_rebuild_folio()
	if switching_open:
		_pulse_folio_sheet()
	_set_drawer_open(true)
	if stage != null:
		stage.set_drawer_focus(key, DRAWER_W)


func open_smelt_for(target_mat: String) -> void:
	open_station("smelt", target_mat)


func open_inscriptions_for(member_id: String) -> void:
	open_station("inscriptions", member_id)


func close_drawer() -> void:
	if active_station.is_empty():
		return
	active_station = ""
	_salvage_armed_uid = -1
	sound_requested.emit("wood")
	_sync_eave_tags()
	_set_drawer_open(false)
	if stage != null:
		stage.set_drawer_focus("", DRAWER_W)


func step_station(dir: int) -> bool:
	if quick_menu != null and quick_menu.is_open:
		return false
	if active_station.is_empty():
		open_station(STATION_ORDER[0] if dir >= 0 else STATION_ORDER[STATION_ORDER.size() - 1])
		return true
	var idx := STATION_ORDER.find(active_station)
	if idx < 0:
		idx = 0
	var nxt := posmod(idx + dir, STATION_ORDER.size())
	open_station(STATION_ORDER[nxt])
	return true


func handle_escape() -> bool:
	if quick_menu != null and quick_menu.handle_escape():
		return true
	if _salvage_armed_uid >= 0:
		_salvage_armed_uid = -1
		_rebuild_folio()
		return true
	if active_station == "inscriptions" and _ins_tab == 1 and not (_forge.get("rack", []) as Array).is_empty():
		_ins_tab = 0
		sound_requested.emit("paper")
		_rebuild_folio()
		return true
	if not active_station.is_empty():
		close_drawer()
		return true
	return false


func is_drawer_open() -> bool:
	return not active_station.is_empty()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if stage != null:
		stage.set_motion_enabled(enabled)
	if stamp_fx != null:
		stamp_fx.motion_enabled = enabled
	if quick_menu != null:
		quick_menu.set_motion_enabled(enabled)
	if not enabled:
		if _drawer_tween != null:
			_drawer_tween.kill()
			_drawer_tween = null
		if _folio_tween != null:
			_folio_tween.kill()
			_folio_tween = null
		if _nudge_tween != null:
			_nudge_tween.kill()
			_nudge_tween = null
		_apply_drawer_t(1.0 if not active_station.is_empty() else 0.0)
		if drawer_box != null:
			drawer_box.visible = not active_station.is_empty()
		if body_host != null:
			body_host.modulate = Color.WHITE
		if ledge_cost != null:
			ledge_cost.modulate = Color.WHITE
	if not active_station.is_empty():
		_rebuild_folio()


func _pulse_folio_sheet() -> void:
	if not motion_enabled or body_host == null or not is_inside_tree():
		return
	if _folio_tween != null:
		_folio_tween.kill()
	body_host.modulate = Color(1.0, 1.0, 1.0, 0.72)
	_folio_tween = TweenSlots.restart_tween(self, &"folio_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_folio_tween.tween_property(body_host, "modulate:a", 1.0, 0.11)
	_folio_tween.finished.connect(func(): _folio_tween = null)


func _nudge_blocked_ledge() -> void:
	sound_requested.emit("locked_thud")
	if not motion_enabled or ledge_cost == null or not ledge_cost.visible or not is_inside_tree():
		return
	if _nudge_tween != null:
		_nudge_tween.kill()
	ledge_cost.modulate = Color(1.18, 0.92, 0.86, 1.0)
	_nudge_tween = TweenSlots.restart_tween(self, &"nudge_tween").set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_nudge_tween.tween_property(ledge_cost, "modulate", Color.WHITE, 0.18)
	_nudge_tween.finished.connect(func(): _nudge_tween = null)


func set_environment(dl: Vector3, s_idx := -1, mp := -1.0) -> void:
	_daylight = dl
	if stage != null:
		stage.set_environment(dl, s_idx, mp)


func apply_environment_context(env: Dictionary) -> void:
	if not env.npc_env.is_empty():
		set_npc_environment(env.daylight, env.npc_env, int(env.season))


func set_npc_environment(dl: Vector3, env: Dictionary, s_idx := -1) -> void:
	_daylight = dl
	_env = env.duplicate()
	if s_idx >= 0 and stage != null:
		stage.set_environment(dl, s_idx, -1.0)
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _genzo_perk_badge())


func show_npc_result(result: Dictionary) -> void:
	if String(result.get("npc_id", "")) != ForgeWorkshop.GENZO_NPC_ID:
		return
	var line := String(result.get("custom_line", result.get("line", "")))
	if line.is_empty():
		line = CampNpcs.feedback_line(result, _env)
	var delta := int(result.get("bond_delta", 0))
	var rew := String(result.get("reward_text", ""))
	var tag := String(result.get("play_tag", ""))
	var pop := ""
	if delta != 0:
		pop = GameText.forge_ui("forge_page.show_npc_result.pop") if delta > 0 else GameText.forge_ui("forge_page.show_npc_result.pop_2")
		if delta > 0:
			if not rew.is_empty():
				pop += " · " + rew
			elif not tag.is_empty():
				pop = tag + " · " + pop
	if stage != null:
		stage.trigger_fx("genzo")
		stage.show_genzo_bubble(line, delta > 0, pop, delta < 0)
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _genzo_perk_badge())


## ── 鼠标滚轮切换当前工位聚焦项 ──────────────────────────────────────────────────
func _on_folio_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			close_drawer()
			drawer_box.accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var step := -1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			if _cycle_station_selection(step):
				sound_requested.emit("focus_tick")
				_rebuild_folio()
				drawer_box.accept_event()


func _cycle_station_selection(step: int) -> bool:
	match active_station:
		"inscriptions":
			if _ins_tab == 0:
				var rack: Array = _forge.get("rack", [])
				if rack.size() <= 1:
					return false
				var cur := 0
				for i in rack.size():
					if int(rack[i].uid) == _selected_ins_uid:
						cur = i
						break
				_selected_ins_uid = int(rack[posmod(cur + step, rack.size())].uid)
				_salvage_armed_uid = -1
				return true
			else:
				var recipes: Array = _forge.get("recipes", [])
				if recipes.size() <= 1:
					return false
				var cur := 0
				for i in recipes.size():
					if String(recipes[i].id) == _selected_recipe_id:
						cur = i
						break
				_selected_recipe_id = String(recipes[posmod(cur + step, recipes.size())].id)
				return true
		"smelt":
			var max_b := _max_smelt_batches()
			var next_b := clampi(_smelt_batches - step, 1, maxi(1, max_b))
			if next_b != _smelt_batches:
				_smelt_batches = next_b
				return true
			return false
		"doctrines":
			var docs: Array = _forge.get("doctrines", [])
			if docs.size() <= 1:
				return false
			var cur := 0
			for i in docs.size():
				if String(docs[i].id) == _selected_doctrine_id:
					cur = i
					break
			_selected_doctrine_id = String(docs[posmod(cur + step, docs.size())].id)
			return true
		"oils":
			var oils: Array = _forge.get("oils", [])
			if oils.size() <= 1:
				return false
			var cur := 0
			for i in oils.size():
				if String(oils[i].id) == _selected_oil_id:
					cur = i
					break
			_selected_oil_id = String(oils[posmod(cur + step, oils.size())].id)
			return true
	return false


## ── 壳层刷新与自适应高度工位台 ───────────────────────────────────────────────────
func _refresh_chrome() -> void:
	var gold := int(_snapshot.get("gold", 0))
	var gold_txt := ResourceText.compact_amount(gold)
	if veranda_gold_lbl != null:
		veranda_gold_lbl.text = gold_txt
	if drawer_gold_lbl != null:
		drawer_gold_lbl.text = gold_txt
	var camp_lv := maxi(1, int(_forge.get("camp", 1)))
	var g: Dictionary = _forge.get("genzo", {})
	var disc := int(g.get("discount_pct", 0))
	if nameplate != null:
		nameplate.tooltip_text = GameText.tooltips("forge_page.refresh_chrome.nameplate") % [
			camp_lv, int(g.get("bond_level", 0)), disc]
	var mats: Dictionary = _forge.get("materials", {})
	for mat_id in mat_chips:
		var chip: Button = mat_chips[mat_id]
		var amt := int(mats.get(mat_id, 0))
		chip.text = "%s %s" % [Data.material_name(mat_id), ResourceText.compact_amount(amt)]
		ResourceTooltip.assign(chip, GameText.tooltips("forge_page.refresh_chrome.chip", true) % [CopyFormat.resource_icon(mat_id), amt])
	_sync_eave_tags()


func _sync_eave_tags() -> void:
	if eave_bar != null:
		eave_bar.visible = not active_station.is_empty()
	if veranda_bar != null:
		veranda_bar.visible = active_station.is_empty()
	for key in eave_buttons:
		CraftButtons.style_eave_tag(eave_buttons[key], key == active_station)
		(eave_buttons[key] as Control).queue_redraw()


func _set_drawer_open(open: bool) -> void:
	if _drawer_tween != null:
		_drawer_tween.kill()
		_drawer_tween = null
	var target: float = 1.0 if open else 0.0
	if open:
		drawer_box.visible = true
	if motion_enabled and is_inside_tree():
		_drawer_tween = TweenSlots.restart_tween(self, &"drawer_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_drawer_tween.tween_method(_apply_drawer_t, _drawer_t, target, 0.22)
		_drawer_tween.finished.connect(func():
			_drawer_tween = null
			_apply_drawer_t(target)
			if not open:
				drawer_box.visible = false)
	else:
		_apply_drawer_t(target)
		drawer_box.visible = open


func _apply_drawer_t(t: float) -> void:
	_drawer_t = clampf(t, 0.0, 1.0)
	_sync_drawer_geometry()


func _sync_drawer_geometry() -> void:
	if drawer_box == null:
		return
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	var w := minf(DRAWER_W, vw - 480.0)
	drawer_box.custom_minimum_size.x = w
	drawer_box.reset_size()
	var min_h := drawer_box.get_combined_minimum_size().y
	var h := clampf(roundf(min_h + 4.0), 260.0, vh - 72.0)
	var x := roundf(lerpf(vw + 20.0, vw - w - 18.0, _drawer_t))
	var y := roundf(clampf((vh - h) * 0.5 + 16.0, 56.0, maxf(56.0, vh - h - 16.0)))
	drawer_box.size = Vector2(w, h)
	drawer_box.position = Vector2(x, y)
	drawer_box.modulate.a = clampf(_drawer_t * 1.25, 0.0, 1.0)


func _clear_body() -> void:
	for child in body_host.get_children():
		body_host.remove_child(child)
		child.queue_free()


func _rebuild_folio() -> void:
	if body_host == null or active_station.is_empty():
		return
	_clear_body()
	_primary_callback = Callable()
	salvage_btn.visible = false
	action_ledge.visible = true
	ledge_cost.visible = true
	primary_seal_btn.visible = true

	var meta: Dictionary = STATION_META.get(active_station, {})
	drawer_title.text = String(meta.get("title", GameText.forge_ui("forge_page.build_ui.nameplate_label_text")))
	drawer_title.tooltip_text = String(meta.get("sub", ""))
	var g: Dictionary = _forge.get("genzo", {})
	var disc := int(g.get("discount_pct", 0))
	drawer_sub.text = (GameText.forge_ui("forge_page.rebuild_folio.drawer_sub_text") % disc) if disc > 0 else ""
	drawer_sub.visible = disc > 0

	match active_station:
		"inscriptions":
			_fill_inscriptions_bench()
		"smelt":
			_fill_smelt_bench()
		"doctrines":
			_fill_doctrines_scroll()
		"oils":
			_fill_oils_cauldron()

	call_deferred("_sync_drawer_geometry")


func _emit_forge(action: String, payload: String, fx_station: String, snd: String, stamp_glyph := "") -> void:
	sound_requested.emit(snd)
	if not stamp_glyph.is_empty() and stamp_fx != null:
		stamp_fx.trigger(stamp_glyph)
	if stage != null and not fx_station.is_empty():
		stage.trigger_fx(fx_station)
	forge_action_requested.emit(action, payload)


func _configure_primary_seal(label: String, enabled: bool, cost_text: String, reason: String, cb: Callable) -> void:
	primary_seal_btn.text = label
	primary_seal_btn.disabled = not enabled
	ResourceTooltip.assign(primary_seal_btn, ResourceTooltip.mark_amounts(cost_text if enabled else reason))
	_primary_callback = cb if enabled else Callable()
	if not enabled and not reason.is_empty() and not cost_text.is_empty():
		ledge_cost.text = "%s  ·  %s" % [cost_text, reason]
		ledge_cost.add_theme_color_override("font_color", Color("f2cb8c"))
	elif not enabled and not reason.is_empty():
		ledge_cost.text = reason
		ledge_cost.add_theme_color_override("font_color", Color("f2cb8c"))
	else:
		ledge_cost.text = cost_text
		ledge_cost.add_theme_color_override("font_color", Color("e8d6b7"))
	ledge_cost.visible = not ledge_cost.text.is_empty()


func _make_washi_box(pad_x := 12.0, pad_y := 10.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UI.padded_ornament("f3ebd7", "c9b693", pad_x, pad_y, "panel", false, "washi_inlay"))
	p.draw.connect(func():
		var s := p.size
		if s.x > 16.0 and s.y > 16.0:
			p.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(1.0, 0.98, 0.94, 0.22)))
	return p


## ── 1. 刀铭刃架（黑漆像素铭印刃架 + 末格「＋ 新铸」一体流，零顶栏双页签）─────────
func _fill_inscriptions_bench() -> void:
	var unlocks: Dictionary = _forge.get("unlocks", {})
	if not bool(unlocks.get("inscriptions", false)):
		_fill_locked_folio(GameText.forge_ui("forge_page.fill_inscriptions_bench") % int(unlocks.get("inscriptions_camp", 2)), CopyCatalog.FORGE["locked_inscriptions"])
		return

	var rack: Array = _forge.get("rack", [])
	if rack.is_empty():
		_ins_tab = 1

	if _ins_tab == 1:
		_fill_inscription_craft_mode(rack)
	else:
		_fill_inscription_rack_mode(rack)


func _fill_inscription_rack_mode(rack: Array) -> void:
	var selected_item: Dictionary = {}
	for item in rack:
		if int(item.uid) == _selected_ins_uid:
			selected_item = item
			break
	if selected_item.is_empty():
		selected_item = rack[0]
		_selected_ins_uid = int(selected_item.uid)

	# Dark-Lacquer Physical Rack Tray holding 4-column Pixel Medallion Tiles + trailing "+ 新铸" Anvil Tile
	var rack_tray := PanelContainer.new()
	var rsb := UI.flat_box({
		"bg_color": Color("1f150f"),
		"shadow_color": Color(0.04, 0.02, 0.01, 0.42),
		"shadow_size": 5,
		"shadow_offset": Vector2(0, 2),
		"content_margin_left": 10,
		"content_margin_right": 10,
		"content_margin_top": 10,
		"content_margin_bottom": 10,
	})
	rack_tray.add_theme_stylebox_override("panel", rsb)
	body_host.add_child(rack_tray)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 108 if rack.size() < 4 else 196)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rack_tray.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	for item in rack:
		var uid := int(item.uid)
		var is_sel: bool = (uid == _selected_ins_uid)
		var is_eq: bool = not String(item.get("owner", "")).is_empty()
		var tile := ForgeCraftChrome.InscriptionRackTile.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.title_text = String(item.name)
		tile.icon_tex = ItemIcons.texture(ForgeCraftChrome.inscription_icon_id(String(item.get("kind", "ironwall"))))
		tile.accent = Color(String(item.get("accent", "a83928")))
		tile.tier = int(item.tier)
		tile.equipped = is_eq
		tile.is_selected = is_sel
		tile.motion_enabled = motion_enabled
		tile.tooltip_text = GameText.tooltips("forge_page.tile.format") % [
			String(item.label), String(item.effect_text),
			(GameText.forge_ui("forge_page.fill_inscription_rack_mode") + String(item.owner_name)) if is_eq else GameText.forge_ui("forge_page.fill_inscription_rack_mode_2")]
		tile.pressed.connect(func():
			_selected_ins_uid = uid
			_salvage_armed_uid = -1
			sound_requested.emit("anvil_tink")
			_rebuild_folio())
		grid.add_child(tile)

	# Trailing "+ 新铸" Anvil Forge Tile right at the end of the rack!
	var add_tile := ForgeCraftChrome.NewForgeAnvilTile.new()
	add_tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_tile.disabled = rack.size() >= int(_forge.get("rack_cap", ForgeWorkshop.MAX_INSCRIPTIONS))
	add_tile.motion_enabled = motion_enabled
	add_tile.tooltip_text = GameText.tooltips("forge_page.fill_inscription_rack_mode.add_tile") % [rack.size(), int(_forge.get("rack_cap", ForgeWorkshop.MAX_INSCRIPTIONS))]
	add_tile.pressed.connect(func():
		_ins_tab = 1
		_salvage_armed_uid = -1
		sound_requested.emit("paper")
		_rebuild_folio()
		_pulse_folio_sheet())
	grid.add_child(add_tile)

	# Compact Washi Specimen Appraisal & 1-Click Hero Name-Slips (ZERO verbose instructional text!)
	var slip := _make_washi_box(12.0, 10.0)
	body_host.add_child(slip)
	var scol := VBoxContainer.new()
	scol.add_theme_constant_override("separation", 8)
	slip.add_child(scol)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	scol.add_child(top)

	var ico := TextureRect.new()
	ico.texture = ItemIcons.texture(ForgeCraftChrome.inscription_icon_id(String(selected_item.get("kind", "ironwall"))))
	ico.custom_minimum_size = Vector2(36, 36)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(ico)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	top.add_child(tv)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	tv.add_child(name_row)

	var d_name := Label.new()
	d_name.text = String(selected_item.label)
	d_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Typography.apply(d_name, &"heading")
	d_name.add_theme_font_size_override("font_size", 14)
	d_name.add_theme_color_override("font_color", UI.INK)
	name_row.add_child(d_name)

	var tier_val := int(selected_item.tier)
	var rivets := Control.new()
	rivets.custom_minimum_size = Vector2(30, 12)
	rivets.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rivets.draw.connect(func(): ForgeButtons.draw_brass_rivets(rivets, Vector2(0, 3), tier_val, ForgeWorkshop.MAX_INSCRIPTION_TIER, 6.0, 4.0))
	name_row.add_child(rivets)

	var eff := Label.new()
	eff.text = String(selected_item.effect_text)
	Typography.apply(eff, &"body")
	eff.add_theme_font_size_override("font_size", 12)
	eff.add_theme_color_override("font_color", UI.GREEN)
	tv.add_child(eff)

	scol.add_child(_hairline_rule())

	# Clean 1-Click Hero Equip Row ("佩刃" label + clickable hero name slips)
	var eq_row := HBoxContainer.new()
	eq_row.add_theme_constant_override("separation", 8)
	scol.add_child(eq_row)

	var eq_tag := Label.new()
	eq_tag.text = GameText.forge_ui("forge_page.fill_inscription_rack_mode.eq_tag_text")
	eq_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(eq_tag, &"caption")
	eq_tag.add_theme_font_size_override("font_size", 11)
	eq_tag.add_theme_color_override("font_color", UI.MUTED)
	eq_row.add_child(eq_tag)

	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 5)
	var owner_id := String(selected_item.get("owner", ""))
	var cur_uid := int(selected_item.uid)
	var owner_locked := bool(selected_item.get("owner_locked", false))
	for t in _forge.get("equip_targets", []):
		var tid := String(t.id)
		var is_mine: bool = (tid == owner_id)
		var t_locked: bool = bool(t.locked) or (owner_locked and not is_mine)
		var h_slip := Button.new()
		var other_ins := String(t.get("inscription_label", ""))
		h_slip.text = String(t.name)
		if t_locked:
			h_slip.tooltip_text = GameText.tooltips("forge_page.fill_inscription_rack_mode.h_slip") % String(t.name)
		elif is_mine:
			h_slip.tooltip_text = GameText.tooltips("forge_page.fill_inscription_rack_mode.h_slip_2") % String(t.name)
		elif not other_ins.is_empty():
			h_slip.tooltip_text = GameText.tooltips("forge_page.fill_inscription_rack_mode.h_slip_3") % [String(t.name), other_ins]
		else:
			h_slip.tooltip_text = GameText.tooltips("forge_page.fill_inscription_rack_mode.h_slip_4") % String(t.name)
		ForgeButtons.style_hero_slip(h_slip, is_mine, t_locked)
		h_slip.pressed.connect(func():
			if is_mine:
				_emit_forge("forge_unequip_inscription", str(cur_uid), "inscriptions", "anvil_tink")
			else:
				_emit_forge("forge_equip_inscription", "%d@%s" % [cur_uid, tid], "inscriptions", "blade_ring", GameText.forge_ui("forge_page.fill_inscription_rack_mode_3")))
		flow.add_child(h_slip)
	eq_row.add_child(flow)
	_append_temper_sand_strip(scol, tier_val < ForgeWorkshop.MAX_INSCRIPTION_TIER)

	# Bottom Walnut Action Ledge: Upgrade Seal + Quiet 2-step Salvage
	var t_offer: Dictionary = selected_item.get("upgrade_action", {"ok": false, "reason": ""})
	var next_tier := tier_val + 1
	var roman := ["Ⅰ", "Ⅱ", "Ⅲ"]
	if tier_val >= ForgeWorkshop.MAX_INSCRIPTION_TIER:
		_configure_primary_seal(GameText.forge_ui("forge_page.fill_inscription_rack_mode_4"), false, "", "", Callable())
	else:
		var lbl := "%s · %s" % [Glossary.verb("refine"), roman[clampi(next_tier - 1, 0, 2)]]
		var cost_txt := _cost_with_discount(selected_item.get("next_cost", {}))
		_configure_primary_seal(lbl, bool(t_offer.get("ok", false)), cost_txt, String(t_offer.get("reason", "")), func():
			_emit_forge("forge_upgrade_inscription", str(cur_uid), "inscriptions", "forge_anvil", GameText.forge_ui("forge_page.fill_inscription_rack_mode_5")))

	var s_offer: Dictionary = selected_item.salvage_action
	salvage_btn.visible = true
	salvage_btn.disabled = not bool(s_offer.ok)
	var armed: bool = (_salvage_armed_uid == cur_uid and bool(s_offer.ok))
	salvage_btn.text = GameText.forge_ui("forge_page.fill_inscription_rack_mode.salvage_btn_text") if armed else Glossary.verb("salvage")
	var eng_lv := 0
	for d in _forge.get("doctrines", []):
		if String(d.get("id", "")) == "engraving":
			eng_lv = int(d.get("level", 0))
			break
	var ref_pct := clampi(50 + eng_lv * 5, 50, 75)
	salvage_btn.tooltip_text = String(s_offer.reason) if not bool(s_offer.ok) else (GameText.tooltips("forge_page.fill_inscription_rack_mode.salvage_btn") % ref_pct)
	ForgeButtons.style_quiet_salvage(salvage_btn, armed)


func _fill_inscription_craft_mode(rack: Array) -> void:
	var recipes: Array = _forge.get("recipes", [])
	var selected_rec: Dictionary = {}
	for r in recipes:
		if String(r.id) == _selected_recipe_id:
			selected_rec = r
			break
	if selected_rec.is_empty() and not recipes.is_empty():
		selected_rec = recipes[0]
		_selected_recipe_id = String(selected_rec.id)

	# Quiet top return strip when rack is non-empty (zero bulky tab bar!)
	if not rack.is_empty():
		var bar := HBoxContainer.new()
		body_host.add_child(bar)
		var back_btn := Button.new()
		back_btn.text = GameText.forge_ui("forge_page.fill_inscription_craft_mode.back_btn_text") % [rack.size(), int(_forge.get("rack_cap", 36))]
		ForgeButtons.style_quiet_salvage(back_btn, false)
		back_btn.pressed.connect(func():
			_ins_tab = 0
			sound_requested.emit("paper")
			_rebuild_folio()
			_pulse_folio_sheet())
		bar.add_child(back_btn)

	# 3×2 Dark-Lacquer Pixel Medallion Recipe Catalog
	var tray := PanelContainer.new()
	var tsb := UI.flat_box({
		"bg_color": Color("1f150f"),
		"content_margin_left": 10,
		"content_margin_right": 10,
		"content_margin_top": 10,
		"content_margin_bottom": 10,
	})
	tray.add_theme_stylebox_override("panel", tsb)
	body_host.add_child(tray)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	tray.add_child(grid)

	for rec in recipes:
		var rid := String(rec.id)
		var tile := ForgeCraftChrome.InscriptionRackTile.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.title_text = String(rec.name)
		tile.icon_tex = ItemIcons.texture(ForgeCraftChrome.inscription_icon_id(rid))
		tile.accent = Color(String(rec.get("accent", "a83928")))
		tile.tier = 0
		tile.is_selected = (rid == _selected_recipe_id)
		tile.motion_enabled = motion_enabled
		tile.tooltip_text = GameText.tooltips("forge_page.fill_inscription_craft_mode.tile") % [String(rec.name), String(rec.subtitle), String(rec.effect_text)]
		tile.pressed.connect(func():
			_selected_recipe_id = rid
			sound_requested.emit("anvil_tink")
			_rebuild_folio())
		grid.add_child(tile)

	if selected_rec.is_empty():
		return

	# Crisp Washi Recipe Spec Bar (concise — zero tutorial filler!)
	var slip := _make_washi_box(12.0, 9.0)
	body_host.add_child(slip)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	slip.add_child(sh)

	var ico := TextureRect.new()
	ico.texture = ItemIcons.texture(ForgeCraftChrome.inscription_icon_id(String(selected_rec.id)))
	ico.custom_minimum_size = Vector2(36, 36)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sh.add_child(ico)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	sh.add_child(tv)

	var r_hdr := Label.new()
	r_hdr.text = String(selected_rec.name)
	Typography.apply(r_hdr, &"heading")
	r_hdr.add_theme_font_size_override("font_size", 14)
	r_hdr.add_theme_color_override("font_color", UI.INK)
	tv.add_child(r_hdr)

	var r_eff := Label.new()
	r_eff.text = String(selected_rec.effect_text)
	Typography.apply(r_eff, &"body")
	r_eff.add_theme_font_size_override("font_size", 12)
	r_eff.add_theme_color_override("font_color", UI.GREEN)
	tv.add_child(r_eff)
	_append_temper_sand_strip(tv, true)

	var offer: Dictionary = selected_rec.action
	var rid := String(selected_rec.id)
	_configure_primary_seal(Glossary.verb("inscribe"), bool(offer.ok), _cost_with_discount(selected_rec.cost), String(offer.reason), func():
		_ins_tab = 0
		_emit_forge("forge_craft_inscription", rid, "inscriptions", "forge_anvil", GameText.forge_ui("forge_page.fill_inscription_craft_mode")))


func _append_temper_sand_strip(host: VBoxContainer, can_apply: bool) -> void:
	if host == null or not can_apply:
		return
	var bag_d: Dictionary = _snapshot.get("bag", {})
	var temper_ready := int((bag_d.get("charms", {}) as Dictionary).get("temper_ready", 0))
	var sand_qty := 0
	for s_raw in bag_d.get("slots", []):
		if s_raw is Dictionary and String(s_raw.get("kind", "")) == "item" and String(s_raw.get("id", "")) == "temper_sand":
			sand_qty = int(s_raw.get("qty", 0))
			break
	if temper_ready <= 0 and sand_qty <= 0:
		return
	var row := HBoxContainer.new()
	row.name = "TemperSandStrip"
	row.add_theme_constant_override("separation", 8)
	row.add_child(UI.icon_rect("temper_sand", 18))
	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Typography.apply(lbl, &"caption")
	lbl.add_theme_font_size_override("font_size", 11)
	if temper_ready > 0:
		lbl.text = GameText.forge_ui("forge_page.append_temper_sand_strip.lbl_text") % temper_ready
		lbl.add_theme_color_override("font_color", UI.SEAL)
	else:
		lbl.text = GameText.forge_ui("forge_page.append_temper_sand_strip.lbl_text_2") % sand_qty
		lbl.add_theme_color_override("font_color", UI.MUTED)
	row.add_child(lbl)
	if sand_qty > 0 and temper_ready < 3:
		var btn := Button.new()
		btn.name = "SprinkleTemperSandButton"
		btn.text = GameText.forge_ui("forge_page.append_temper_sand_strip.btn_text") if temper_ready > 0 else GameText.forge_ui("forge_page.append_temper_sand_strip.btn_text_2")
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ForgeButtons.style_hero_slip(btn, false, false)
		btn.tooltip_text = GameText.tooltips("forge_page.append_temper_sand_strip.btn")
		btn.pressed.connect(func():
			sound_requested.emit("blade_ring")
			if stamp_fx != null:
				stamp_fx.trigger(GameText.forge_ui("forge_page.append_temper_sand_strip"))
			bag_item_use_requested.emit("temper_sand"))
		row.add_child(btn)
	host.add_child(row)


func _on_salvage_pressed() -> void:
	if _selected_ins_uid < 0:
		return
	if _salvage_armed_uid == _selected_ins_uid:
		var uid := _selected_ins_uid
		_salvage_armed_uid = -1
		_salvage_timer = 0.0
		_emit_forge("forge_salvage_inscription", str(uid), "smelt", "hearth_crackle", GameText.forge_ui("forge_page.on_salvage_pressed"))
	else:
		_salvage_armed_uid = _selected_ins_uid
		_salvage_timer = 2.6
		set_process(true)
		sound_requested.emit("wood")
		_rebuild_folio()


## ── 2. 红砖熔炉（双坩埚炭火流道 + 左源右目一步直选 + ×1/×3/×5/满炉竹筹）─────────
func _smelt_unit_ratio() -> Dictionary:
	var ratios: Dictionary = _forge.get("smelt_ratios", {})
	if _smelt_from == "wood":
		return ratios.get("wood_to_spec", ForgeWorkshop.smelt_ratio("wood_to_spec"))
	if _smelt_to == "wood":
		return ratios.get("spec_to_wood", ForgeWorkshop.smelt_ratio("spec_to_wood"))
	return ratios.get("spec_to_spec", ForgeWorkshop.smelt_ratio("spec_to_spec"))


func _max_smelt_batches() -> int:
	var base_q := _smelt_unit_ratio()
	var unit_in := maxi(1, int(base_q.get("unit_in", 2)))
	var mats: Dictionary = _forge.get("materials", {})
	var have_from := int(mats.get(_smelt_from, 0))
	var by_mat := int(have_from / unit_in)
	var disc_pct := int(_forge.get("genzo", {}).get("discount_pct", 0))
	var unit_g := maxi(1, Data.price(int(round(float(ForgeWorkshop.SMELT_BASE_GOLD) * (1.0 - float(disc_pct) / 100.0)))))
	var by_gold := int(int(_snapshot.get("gold", 0)) / unit_g)
	return clampi(mini(by_mat, by_gold), 1, ForgeWorkshop.SMELT_PICKER_BATCH_CAP)


func _fill_smelt_bench() -> void:
	var base_q := _smelt_unit_ratio()
	var unit_in := int(base_q.get("unit_in", 2))
	var unit_out := int(base_q.get("unit_out", 1))
	var max_b := _max_smelt_batches()
	_smelt_batches = clampi(_smelt_batches, 1, maxi(int(ForgeWorkshop.SMELT_BATCH_OPTIONS.back()), max_b))
	var in_amt := unit_in * _smelt_batches
	var out_amt := unit_out * _smelt_batches
	var disc_pct := int(_forge.get("genzo", {}).get("discount_pct", 0))
	var gold_need := maxi(1, Data.price(int(round(float(ForgeWorkshop.SMELT_BASE_GOLD * _smelt_batches) * (1.0 - float(disc_pct) / 100.0)))))
	var mats: Dictionary = _forge.get("materials", {})
	var have_from := int(mats.get(_smelt_from, 0))
	var have_to := int(mats.get(_smelt_to, 0))
	var have_gold := int(_snapshot.get("gold", 0))

	# 2a. Glowing Molten Ember Crucible Bridge (Left Source -> Fire Flow + Swap -> Right Target)
	var bridge := ForgeCraftChrome.SmeltFlowBridge.new()
	bridge.from_name = Data.material_name(_smelt_from)
	bridge.from_tex = ItemIcons.texture(_smelt_from)
	bridge.from_amt = in_amt
	bridge.from_stock = have_from
	bridge.to_name = Data.material_name(_smelt_to)
	bridge.to_tex = ItemIcons.texture(_smelt_to)
	bridge.to_amt = out_amt
	bridge.to_stock = have_to
	bridge.motion_enabled = motion_enabled
	bridge.swap_btn.pressed.connect(func():
		var tmp := _smelt_from
		_smelt_from = _smelt_to
		_smelt_to = tmp
		sound_requested.emit("wood")
		_rebuild_folio())
	body_host.add_child(bridge)

	# 2b. Side-by-Side 1-Click Direct Material Matrix (Source Left | Target Right — auto-swaps on same!)
	var washi := _make_washi_box(11.0, 9.0)
	body_host.add_child(washi)
	var wcol := VBoxContainer.new()
	wcol.add_theme_constant_override("separation", 8)
	washi.add_child(wcol)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	wcol.add_child(cols)

	cols.add_child(_build_smelt_picker_col(GameText.forge_ui("forge_page.fill_smelt_bench"), true, mats, Color("c44a32")))

	var vsep := ColorRect.new()
	vsep.custom_minimum_size = Vector2(1, 0)
	vsep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vsep.color = Color(0.56, 0.45, 0.31, 0.24)
	cols.add_child(vsep)

	cols.add_child(_build_smelt_picker_col(GameText.forge_ui("forge_page.fill_smelt_bench_2"), false, mats, Color("466b43")))

	wcol.add_child(_hairline_rule())

	# 2c. Bamboo Batch Notches (×1 · ×3 · ×5 · 满) + Refined Rate Jump
	var notch_row := HBoxContainer.new()
	notch_row.add_theme_constant_override("separation", 6)
	wcol.add_child(notch_row)

	for b in ForgeWorkshop.SMELT_BATCH_OPTIONS:
		var bv := int(b)
		var nb := Button.new()
		nb.text = "×%d" % bv
		ForgeButtons.style_bamboo_notch(nb, _smelt_batches == bv)
		nb.pressed.connect(func():
			_smelt_batches = bv
			sound_requested.emit("focus_tick")
			_rebuild_folio())
		notch_row.add_child(nb)

	if max_b > 1:
		var mb := Button.new()
		mb.text = GameText.forge_ui("forge_page.fill_smelt_bench.mb_text") % max_b
		ForgeButtons.style_bamboo_notch(mb, _smelt_batches == max_b and not (max_b in ForgeWorkshop.SMELT_BATCH_OPTIONS))
		mb.pressed.connect(func():
			_smelt_batches = max_b
			sound_requested.emit("focus_tick")
			_rebuild_folio())
		notch_row.add_child(mb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notch_row.add_child(sp)

	var lv := int(_forge.get("smelt_level", 0))
	var doc_link := Button.new()
	doc_link.text = GameText.forge_ui("forge_page.fill_smelt_bench.doc_link_text") % lv
	doc_link.theme_type_variation = "CaptionQuietButton"
	doc_link.focus_mode = Control.FOCUS_NONE
	doc_link.set_meta("ui_custom_audio", true)
	doc_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	doc_link.add_theme_color_override("font_color", UI.SEAL)
	doc_link.pressed.connect(func(): open_station("doctrines"))
	notch_row.add_child(doc_link)

	# Bottom Walnut Action Ledge
	var can_smelt := _smelt_from != _smelt_to and have_from >= in_amt and have_gold >= gold_need
	var miss: Array[String] = []
	if have_from < in_amt:
		miss.append(GameText.forge_ui("forge_page.fill_smelt_bench_3") % [Data.material_name(_smelt_from), in_amt - have_from])
	if have_gold < gold_need:
		miss.append(GameText.forge_ui("forge_page.fill_smelt_bench_4") % (gold_need - have_gold))
	var fee_txt := GameText.forge_ui("forge_page.fill_smelt_bench.fee_txt") % gold_need
	_configure_primary_seal("%s · +%d %s" % [Glossary.verb("smelt"), out_amt, Data.material_name(_smelt_to)], can_smelt, fee_txt, " / ".join(miss), func():
		_emit_forge("forge_smelt", "%s@%s@%d" % [_smelt_from, _smelt_to, _smelt_batches], "smelt", "furnace_bellows", GameText.forge_ui("forge_page.fill_smelt_bench_5")))


func _build_smelt_picker_col(heading: String, is_source: bool, mats: Dictionary, accent: Color) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 5)

	var lbl := Label.new()
	lbl.text = heading
	Typography.apply(lbl, &"caption")
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent)
	col.add_child(lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	col.add_child(grid)

	for mat_id: String in ForgeWorkshop.SMELT_MATERIALS:
		var amt := int(mats.get(mat_id, 0))
		var is_sel: bool = (_smelt_from == mat_id) if is_source else (_smelt_to == mat_id)
		var cell := Button.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(0, 32)
		cell.icon = UI.icon(mat_id)
		cell.expand_icon = true
		cell.add_theme_constant_override("icon_max_width", 14)
		cell.text = "%s %s" % [Data.material_name(mat_id), ResourceText.compact_amount(amt)]
		ForgeButtons.style_material_cell(cell, is_sel, accent)
		var mid := mat_id
		cell.pressed.connect(func():
			if is_source:
				if mid == _smelt_to:
					_smelt_to = _smelt_from
				_smelt_from = mid
			else:
				if mid == _smelt_from:
					_smelt_from = _smelt_to
				_smelt_to = mid
			sound_requested.emit("wood")
			_rebuild_folio())
		grid.add_child(cell)
	return col


## ── 3. 军械图卷案（木轴展开图卷 + 像素工坊徽记 + 行内「现效 → 下阶」直显）─────────
func _fill_doctrines_scroll() -> void:
	var unlocks: Dictionary = _forge.get("unlocks", {})
	if not bool(unlocks.get("doctrines", false)):
		_fill_locked_folio(GameText.forge_ui("forge_page.fill_doctrines_scroll") % int(unlocks.get("doctrines_camp", 3)), CopyCatalog.FORGE["locked_doctrines"])
		return

	var docs: Array = _forge.get("doctrines", [])
	var selected_doc: Dictionary = {}
	for d in docs:
		if String(d.id) == _selected_doctrine_id:
			selected_doc = d
			break
	if selected_doc.is_empty() and not docs.is_empty():
		selected_doc = docs[0]
		_selected_doctrine_id = String(selected_doc.id)

	var scroll_wrap := VBoxContainer.new()
	scroll_wrap.add_theme_constant_override("separation", 0)
	body_host.add_child(scroll_wrap)

	scroll_wrap.add_child(ForgeCraftChrome.DoctrineScrollRoller.new(true))

	var washi := _make_washi_box(12.0, 10.0)
	scroll_wrap.add_child(washi)

	var list_col := VBoxContainer.new()
	list_col.add_theme_constant_override("separation", 7)
	washi.add_child(list_col)

	for doc in docs:
		var did := String(doc.id)
		var is_sel: bool = (did == _selected_doctrine_id)
		var lv := int(doc.level)
		var max_lv := int(doc.max_level)

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 62 if (is_sel and lv < max_lv) else 50)
		ForgeButtons.style_doctrine_slip(btn, is_sel)
		btn.pressed.connect(func():
			_selected_doctrine_id = did
			sound_requested.emit("ink_brush")
			_rebuild_folio())

		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10.0
		row.offset_right = -10.0
		row.offset_top = 6.0
		row.offset_bottom = -6.0
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row)

		var emb := TextureRect.new()
		emb.texture = UI.icon(String(DOCTRINE_ICONS.get(did, "forge")), &"light_color")
		emb.custom_minimum_size = Vector2(22, 22)
		emb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		emb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(emb)

		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		row.add_child(box)

		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(top)

		var nm := Label.new()
		nm.text = "%s  Lv.%d" % [String(doc.name), lv]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(nm, &"heading")
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", UI.INK)
		top.add_child(nm)

		var rivets := Control.new()
		rivets.custom_minimum_size = Vector2(46, 12)
		rivets.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rivets.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rivets.draw.connect(func(): ForgeButtons.draw_brass_rivets(rivets, Vector2(0, 3), lv, max_lv, 6.0, 4.0))
		top.add_child(rivets)

		var sum := Label.new()
		sum.text = String(doc.summary)
		sum.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(sum, &"caption")
		sum.add_theme_font_size_override("font_size", 11)
		sum.add_theme_color_override("font_color", UI.MUTED if not is_sel else Color("544332"))
		box.add_child(sum)

		# Inline next-level delta directly inside the selected scroll (zero separate preview paragraph!)
		if is_sel and lv < max_lv:
			var delta_l := Label.new()
			delta_l.text = "→ " + String(doc.next_summary)
			delta_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			Typography.apply(delta_l, &"caption")
			delta_l.add_theme_font_size_override("font_size", 11)
			delta_l.add_theme_color_override("font_color", UI.GREEN)
			box.add_child(delta_l)

		list_col.add_child(btn)

	scroll_wrap.add_child(ForgeCraftChrome.DoctrineScrollRoller.new(false))

	if selected_doc.is_empty():
		return

	var s_lv := int(selected_doc.level)
	var s_max := int(selected_doc.max_level)
	if s_lv < s_max:
		var offer: Dictionary = selected_doc.action
		var did := String(selected_doc.id)
		_configure_primary_seal("%s · Lv.%d" % [Glossary.verb("research"), s_lv + 1], bool(offer.ok), _cost_with_discount(selected_doc.cost), String(offer.reason), func():
			_emit_forge("forge_research", did, "doctrines", "recruit_seal", GameText.forge_ui("forge_page.fill_inscription_rack_mode_5")))
	else:
		_configure_primary_seal(GameText.forge_ui("forge_page.fill_doctrines_scroll_2"), false, "", "", Callable())


## ── 4. 药油铜釜（厚杉木铜釜油瓶层板 + 双队军旗胜场圆珠 + 零瓶一键现熬涂抹）─────────
func _fill_oils_cauldron() -> void:
	var oils: Array = _forge.get("oils", [])
	var selected_oil: Dictionary = {}
	for o in oils:
		if String(o.id) == _selected_oil_id:
			selected_oil = o
			break
	if selected_oil.is_empty() and not oils.is_empty():
		selected_oil = oils[0]
		_selected_oil_id = String(selected_oil.id)

	# 4a. Physical Beveled Cedar Apothecary Shelf with Copper Cauldron Under-Glow
	var shelf_bay := ForgeCraftChrome.OilShelfBay.new()
	body_host.add_child(shelf_bay)

	for i in oils.size():
		var oil: Dictionary = oils[i]
		var oid := String(oil.id)
		var tile := ForgeCraftChrome.OilShelfBottleTile.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.short_name = String(oil.name).left(2)
		tile.bottle_tex = InteriorArt.oil_bottle_texture(i)
		tile.stock = int(oil.stock)
		tile.accent = Color(String(oil.get("accent", "c44a32")))
		tile.is_selected = (oid == _selected_oil_id)
		tile.motion_enabled = motion_enabled
		tile.tooltip_text = GameText.tooltips("forge_page.fill_oils_cauldron.tile") % [String(oil.name), String(oil.effect_text), int(oil.stock), int(oil.cap)]
		tile.pressed.connect(func():
			_selected_oil_id = oid
			sound_requested.emit("focus_tick")
			_rebuild_folio())
		shelf_bay.bottles_box.add_child(tile)

	if selected_oil.is_empty():
		return

	# 4b. Concise Effect Header + Dual War-Banner One-Click Apply (or 1-Click Brew & Apply!)
	var washi := _make_washi_box(12.0, 10.0)
	body_host.add_child(washi)
	var wcol := VBoxContainer.new()
	wcol.add_theme_constant_override("separation", 8)
	washi.add_child(wcol)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	wcol.add_child(hdr)

	var o_hdr := Label.new()
	o_hdr.text = String(selected_oil.name)
	o_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Typography.apply(o_hdr, &"heading")
	o_hdr.add_theme_font_size_override("font_size", 14)
	o_hdr.add_theme_color_override("font_color", UI.INK)
	hdr.add_child(o_hdr)

	var o_eff := Label.new()
	o_eff.text = GameText.forge_ui("forge_page.fill_oils_cauldron.o_eff_text") % [String(selected_oil.effect_text), int(selected_oil.charges)]
	Typography.apply(o_eff, &"caption")
	o_eff.add_theme_font_size_override("font_size", 12)
	o_eff.add_theme_color_override("font_color", UI.GREEN)
	hdr.add_child(o_eff)

	wcol.add_child(_hairline_rule())

	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 10)
	wcol.add_child(team_row)

	var team_oils: Array = _forge.get("team_oils", [])
	var apply_offers: Array = selected_oil.get("apply_actions", [])
	var brew_offer: Dictionary = selected_oil.brew_action
	var stock_n := int(selected_oil.stock)
	var oid := String(selected_oil.id)
	var max_chg := int(selected_oil.charges)

	for t in Data.EXPEDITION_TEAMS:
		var to: Dictionary = team_oils[t] if t < team_oils.size() else {}
		var a_offer: Dictionary = apply_offers[t] if t < apply_offers.size() else {"ok": false, "reason": ""}
		var active_name := String(to.get("name", ""))
		var charges := int(to.get("charges", 0))
		var has_oil := not active_name.is_empty() and charges > 0
		var locked := bool(to.get("locked", false))
		var can_direct_apply := bool(a_offer.ok)
		var can_brew_apply := (not can_direct_apply) and stock_n <= 0 and (not locked) and bool(brew_offer.ok)

		var tbtn := ForgeCraftChrome.WarBannerOilTile.new()
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.team_idx = t
		tbtn.team_label = String(to.get("label", GameText.forge_ui("forge_workshop.snapshot") if t == 0 else GameText.forge_ui("forge_workshop.snapshot_2")))
		tbtn.banner_tex = MapChrome.team_banner_texture(t, true)
		tbtn.active_oil_name = active_name
		tbtn.charges = charges
		tbtn.max_pips = max_chg
		tbtn.is_locked = locked
		tbtn.is_brew_direct = can_brew_apply
		tbtn.motion_enabled = motion_enabled
		tbtn.disabled = (not can_direct_apply) and (not can_brew_apply)

		if has_oil:
			tbtn.action_sub = "%s · %d" % [active_name.left(2), charges]
		elif can_direct_apply:
			tbtn.action_sub = GameText.forge_ui("forge_page.fill_oils_cauldron.tbtn_action_sub")
		elif can_brew_apply:
			tbtn.action_sub = GameText.forge_ui("forge_page.fill_oils_cauldron.tbtn_action_sub_2")
		else:
			tbtn.action_sub = GameText.forge_ui("forge_page.fill_oils_cauldron.tbtn_action_sub_3") if locked else GameText.forge_ui("forge_page.fill_oils_cauldron.tbtn_action_sub_4")

		if can_direct_apply:
			ResourceTooltip.assign(tbtn, GameText.tooltips("forge_page.fill_oils_cauldron.tbtn", true) % [tbtn.team_label, String(selected_oil.name)])
		elif can_brew_apply:
			ResourceTooltip.assign(tbtn, GameText.tooltips("forge_page.fill_oils_cauldron.tbtn_2", true) % [tbtn.team_label, ResourceTooltip.mark_amounts(_cost_with_discount(selected_oil.cost))])
		else:
			ResourceTooltip.assign(tbtn, ResourceTooltip.mark_amounts(String(a_offer.reason)))

		var tidx := t
		var direct_mode := can_brew_apply
		tbtn.pressed.connect(func():
			if direct_mode:
				_emit_forge("forge_brew_and_apply_oil", "%s@%d" % [oid, tidx], "oils", "oil_brew", GameText.forge_ui("forge_page.fill_oils_cauldron"))
			else:
				_emit_forge("forge_apply_oil", "%s@%d" % [oid, tidx], "oils", "oil_brew", GameText.forge_ui("forge_page.fill_oils_cauldron")))
		team_row.add_child(tbtn)

	# Bottom Walnut Action Ledge: Pure Stockpile Craft Seal
	_configure_primary_seal(Glossary.verb("brew") + " · +1", bool(brew_offer.ok), _cost_with_discount(selected_oil.cost), String(brew_offer.reason), func():
		_emit_forge("forge_brew_oil", oid, "oils", "oil_brew", GameText.forge_ui("forge_page.fill_oils_cauldron_2")))


## ── 未解锁引导折帖 ─────────────────────────────────────────────────────────────
func _fill_locked_folio(heading: String, detail: String) -> void:
	var washi := _make_washi_box(12.0, 11.0)
	body_host.add_child(washi)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	washi.add_child(col)

	var h := Label.new()
	h.text = heading
	Typography.apply(h, &"heading")
	h.add_theme_font_size_override("font_size", 14)
	h.add_theme_color_override("font_color", UI.INK)
	col.add_child(h)

	var d := Label.new()
	d.text = detail
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(d, &"body")
	d.add_theme_font_size_override("font_size", 12)
	d.add_theme_color_override("font_color", UI.MUTED)
	col.add_child(d)

	_configure_primary_seal(GameText.forge_ui("forge_page.fill_locked_folio"), true, "", "", func():
		camp_expand_requested.emit())


## ── 源藏漆木小茶托（复用 CampNpcQuickMenu）───────────────────────────────────
func _genzo_perk_badge() -> String:
	var g: Dictionary = _forge.get("genzo", {})
	var disc := int(g.get("discount_pct", 0))
	if disc > 0:
		return GameText.forge_ui("forge_page.genzo_perk_badge") % disc
	return GameText.forge_ui("forge_page.genzo_perk_badge_2")


func _open_genzo_card() -> void:
	if quick_menu == null:
		return
	sound_requested.emit("anvil_tink")
	var anchor: Vector2 = stage.genzo_anchor_pos() if stage != null else Vector2(560.0, 420.0)
	if stage != null:
		stage.set_quick_menu_open(true)
	quick_menu.open_near(anchor, _snapshot, ForgeWorkshop.GENZO_NPC_ID, "forge", _env, _daylight, _genzo_perk_badge())


func _close_genzo_card() -> void:
	if quick_menu != null:
		quick_menu.close_menu()
	if stage != null:
		stage.set_quick_menu_open(false)


## ── 通用分隔与耗材格式 ─────────────────────────────────────────────────────────
func _hairline_rule() -> ColorRect:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.56, 0.45, 0.31, 0.24)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _cost_with_discount(cost: Dictionary) -> String:
	return _cost_summary(cost)


static func _cost_summary(cost: Dictionary) -> String:
	var parts: Array[String] = []
	var g := int(cost.get("gold", 0))
	if g > 0:
		parts.append(GameText.forge_ui("forge_page.fill_smelt_bench.fee_txt") % g)
	var mats: Dictionary = cost.get("mats", {})
	for mk in mats:
		var amt := int(mats[mk])
		if amt > 0:
			parts.append("%s %d" % [Data.material_name(String(mk)), amt])
	return " · ".join(parts)


func snapshot_domains() -> Array[String]:
	return ["common", "forge", "bag", "neighbors"]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	render(snapshot)
