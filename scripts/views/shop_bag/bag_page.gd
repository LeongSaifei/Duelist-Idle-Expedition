extends Control
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## 随身行囊（和风桐木榫卯百宝匣 · 1120 × 700 无顶栏固定画布）。
## 左侧为 6 列凹刻桐木多宝格（内凹木榫阴影 + 品级锦缎袱纱座垫 + 2× 近邻像素器物 + 木刻计数角牌）；
## 右侧为黑漆绒垫器物展台（竖排品级印 + 暖光束）+ 手抄物性/来源/估价和纸折笺 + 沉稳木案朱砂主印，彻底消灭大面积留白。

const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const CraftButtons = preload("res://scripts/views/camp/camp_craft_buttons.gd")
const ForgeButtons = preload("res://scripts/views/forge/forge_craft_buttons.gd")
const MapChrome = preload("res://scripts/views/expedition/expedition_map_chrome.gd")

const WALNUT_TEX: Texture2D = preload("res://assets/ui/samurai/textures/walnut_grain.png")

signal bag_action_requested(action: String, payload: String)
signal shop_requested(tab: String)
signal forge_requested(station: String)
signal expedition_requested()
signal camp_lobby_requested()
signal item_codex_requested(item_id: String)
signal neighbor_visit_requested(npc_id: String)
signal sound_requested(kind: String)

var motion_enabled := true
var active_category := "all"
var selected_key := ""
var _selected_hero_id := ""
var _selected_npc_id := ""
var _use_batch := 1
var _sell_armed_key := ""
var _sell_timer := 0.0
var _primary_cb: Callable = Callable()
var _live_weather_cat := "sunny"
var _live_weather_title := GameText.shop_bag_ui("bag_page.live_weather_title")

var _snapshot: Dictionary = {}
var _bag: Dictionary = {}
var _filtered_slots: Array[Dictionary] = []

var cat_buttons: Dictionary = {}
var gold_lbl: Label
var charm_lbl: Label
var curio_display_bar: PanelContainer
var curio_count_lbl: Label
var curio_slots_row: HBoxContainer
var curio_bonus_lbl: Label
var keepsake_equip_bar: PanelContainer
var keepsake_count_lbl: Label
var keepsake_slots_row: HBoxContainer
var keepsake_bonus_lbl: Label
var grid_container: GridContainer
var empty_box: VBoxContainer
var empty_lbl: Label
var empty_go: Button
var detail_title: Label
var detail_meta: Label
var lock_item_btn: Button
var showcase_stage: ShopCraftChrome.ArtifactShowcaseStage
var washi_body: VBoxContainer
var ledge_note: Label
var primary_seal_btn: Button
var quick_sell_btn: Button
var stamp_fx: ShopCraftChrome.HankoStampFx


func _ready() -> void:
	clip_contents = true
	_build_ui()
	set_process(false)


func _draw() -> void:
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	# Deep warm paulownia/walnut lacquer travel chest backdrop
	draw_rect(Rect2(0, 0, vw, vh), Color("261a12"))
	if WALNUT_TEX != null:
		draw_texture_rect(WALNUT_TEX, Rect2(0, 0, vw, vh), true, Color(0.76, 0.58, 0.44, 0.34))
	# Top lacquer lid ledge & brass mortise trim line
	draw_rect(Rect2(0, 0, vw, 58.0), Color(0.13, 0.09, 0.06, 0.58))
	draw_rect(Rect2(16, 57.0, vw - 32.0, 1.5), Color("c49c54", 0.30))
	# Subtle antique brass corner clasps on chest frame
	for pt in [Vector2(10, 68), Vector2(vw - 10, 68), Vector2(10, vh - 10), Vector2(vw - 10, vh - 10)]:
		draw_rect(Rect2(pt - Vector2(3, 3), Vector2(6, 6)), Color("b89149", 0.45))


func _build_ui() -> void:
	var root_col := VBoxContainer.new()
	root_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_col.add_theme_constant_override("separation", 0)
	add_child(root_col)

	# ── 1. Top Slotted Cedar Index Strip ─────────────────────────────────────
	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 22)
	top_margin.add_theme_constant_override("margin_right", 22)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.add_theme_constant_override("margin_bottom", 8)
	root_col.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_margin.add_child(top_bar)

	# Left Carved Chest Plaque with brass rivet
	var plate := PanelContainer.new()
	var psb := UI.flat_box({
		"bg_color": Color(0.16, 0.11, 0.08, 0.88),
		"shadow_color": Color(0.04, 0.02, 0.01, 0.34),
		"shadow_size": 5,
		"shadow_offset": Vector2(0, 2),
		"content_margin_left": 10,
		"content_margin_right": 14,
		"content_margin_top": 5,
		"content_margin_bottom": 5,
	})
	plate.add_theme_stylebox_override("panel", psb)
	plate.draw.connect(func():
		var s := plate.size
		plate.draw_rect(Rect2(2, 0, s.x - 4, 1.0), Color("c49c54", 0.48)))
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	var bar_acc := ColorRect.new()
	bar_acc.custom_minimum_size = Vector2(3, 18)
	bar_acc.color = UI.SEAL
	ph.add_child(bar_acc)
	var title_lbl := Label.new()
	title_lbl.text = GameText.shop_bag_ui("bag_page.build_ui.title_lbl_text")
	Typography.apply(title_lbl, &"heading")
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color("f4ead5"))
	ph.add_child(title_lbl)
	plate.add_child(ph)
	top_bar.add_child(plate)

	# Center slotted wooden divider index tags
	var cat_row := HBoxContainer.new()
	cat_row.name = "CategoryBar"
	cat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cat_row.add_theme_constant_override("separation", 6)
	for cat_id: String in BagShop.CATEGORY_ORDER:
		var btn := Button.new()
		btn.text = String(BagShop.CATEGORY_LABELS[cat_id])
		btn.custom_minimum_size = Vector2(64, 30)
		CraftButtons.style_eave_tag(btn, cat_id == active_category)
		var cid := cat_id
		btn.pressed.connect(func(): _select_category(cid))
		cat_buttons[cat_id] = btn
		cat_row.add_child(btn)
	top_bar.add_child(cat_row)

	# Right quiet charm badge, purse & direct Yorozuya plaque
	var right_info := HBoxContainer.new()
	right_info.add_theme_constant_override("separation", 10)
	charm_lbl = Label.new()
	charm_lbl.visible = false
	Typography.apply(charm_lbl, &"caption")
	charm_lbl.add_theme_font_size_override("font_size", 11)
	charm_lbl.add_theme_color_override("font_color", Color("f0c878"))
	right_info.add_child(charm_lbl)

	var gold_box := HBoxContainer.new()
	gold_box.add_theme_constant_override("separation", 4)
	var g_icon := UI.icon_rect("gold", 16, &"dark")
	gold_box.add_child(g_icon)
	gold_lbl = Label.new()
	gold_lbl.text = "0"
	Typography.apply(gold_lbl, &"heading")
	gold_lbl.add_theme_font_size_override("font_size", 14)
	gold_lbl.add_theme_color_override("font_color", Color("f2d594"))
	gold_box.add_child(gold_lbl)
	right_info.add_child(gold_box)

	var codex_btn := Button.new()
	codex_btn.name = "GoItemCodexButton"
	codex_btn.text = GameText.shop_bag_ui("bag_page.build_ui.codex_btn_text")
	codex_btn.custom_minimum_size = Vector2(68, 28)
	codex_btn.tooltip_text = CopyCatalog.BAG["codex_link_tip"]
	CraftButtons.style_wood_redirect(codex_btn)
	codex_btn.pressed.connect(func():
		sound_requested.emit("paper")
		item_codex_requested.emit(selected_key))
	right_info.add_child(codex_btn)

	var shop_btn := Button.new()
	shop_btn.name = "GoShopButton"
	shop_btn.text = GameText.shop_bag_ui("bag_page.build_ui.shop_btn_text")
	shop_btn.custom_minimum_size = Vector2(68, 28)
	CraftButtons.style_wood_redirect(shop_btn)
	shop_btn.pressed.connect(func():
		sound_requested.emit("paper")
		shop_requested.emit("daily"))
	right_info.add_child(shop_btn)
	top_bar.add_child(right_info)

	# ── 2. Main Split Paulownia Chest & Lacquer Showcase Appraisal Cabinet ───
	var body_margin := MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 22)
	body_margin.add_theme_constant_override("margin_right", 22)
	body_margin.add_theme_constant_override("margin_top", 10)
	body_margin.add_theme_constant_override("margin_bottom", 18)
	root_col.add_child(body_margin)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	body_margin.add_child(split)

	# Left Recessed Paulownia Mortise Chest Tray (~654px)
	var tray_panel := PanelContainer.new()
	tray_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tray_sb := UI.flat_box({
		"bg_color": Color("1f150e"),
		"shadow_color": Color(0.03, 0.02, 0.01, 0.48),
		"shadow_size": 9,
		"shadow_offset": Vector2(0, 3),
		"content_margin_left": 14,
		"content_margin_right": 14,
		"content_margin_top": 14,
		"content_margin_bottom": 14,
	})
	tray_panel.add_theme_stylebox_override("panel", tray_sb)
	tray_panel.draw.connect(func():
		var s := tray_panel.size
		if s.x > 20.0 and s.y > 20.0:
			tray_panel.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, s), true, Color(0.75, 0.58, 0.42, 0.16))
			# Inner recessed cedar frame catchlight & brass corner pins
			tray_panel.draw_rect(Rect2(0, 0, s.x, 4.0), Color(0.06, 0.03, 0.02, 0.55))
			tray_panel.draw_rect(Rect2(6, s.y - 1.5, s.x - 12, 1.5), Color("a88154", 0.36))
			for pt in [Vector2(7, 7), Vector2(s.x - 7, 7), Vector2(7, s.y - 7), Vector2(s.x - 7, s.y - 7)]:
				tray_panel.draw_rect(Rect2(pt - Vector2(2, 2), Vector2(4, 4)), Color("c49c54", 0.65)))
	split.add_child(tray_panel)

	var tray_stack := VBoxContainer.new()
	tray_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray_stack.add_theme_constant_override("separation", 10)
	tray_panel.add_child(tray_stack)

	# Quiet 3-Slot Curio Tokonoma Display Strip ("床之间陈设 · 最多 3 件"), visible ONLY in 「珍玩」 tab
	curio_display_bar = PanelContainer.new()
	curio_display_bar.name = "CurioDisplayStrip"
	curio_display_bar.visible = false
	var cdb_sb := UI.flat_box({
		"bg_color": Color("2a1c14"),
		"shadow_color": Color(0.03, 0.02, 0.01, 0.30),
		"shadow_size": 4,
		"shadow_offset": Vector2(0, 2),
		"content_margin_left": 12,
		"content_margin_right": 12,
		"content_margin_top": 8,
		"content_margin_bottom": 8,
	})
	curio_display_bar.add_theme_stylebox_override("panel", cdb_sb)
	curio_display_bar.draw.connect(func():
		var s := curio_display_bar.size
		if s.x > 20.0:
			curio_display_bar.draw_rect(Rect2(4, 0, s.x - 8, 1.0), Color("d6b272", 0.44))
			curio_display_bar.draw_rect(Rect2(0, 8, 2.5, s.y - 16), Color("c49c54")))
	var cdb_vbox := VBoxContainer.new()
	cdb_vbox.add_theme_constant_override("separation", 6)
	curio_display_bar.add_child(cdb_vbox)

	var cdb_row := HBoxContainer.new()
	cdb_row.add_theme_constant_override("separation", 10)
	cdb_vbox.add_child(cdb_row)

	var cdb_title_col := VBoxContainer.new()
	cdb_title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cdb_title_col.add_theme_constant_override("separation", 1)
	var cdb_h := Label.new()
	cdb_h.text = GameText.shop_bag_ui("bag_page.build_ui.cdb_h_text")
	Typography.apply(cdb_h, &"heading")
	cdb_h.add_theme_font_size_override("font_size", 13)
	cdb_h.add_theme_color_override("font_color", Color("f4ead5"))
	cdb_title_col.add_child(cdb_h)
	curio_count_lbl = Label.new()
	curio_count_lbl.text = GameText.shop_bag_ui("bag_page.build_ui.curio_count_lbl_text")
	Typography.apply(curio_count_lbl, &"caption")
	curio_count_lbl.add_theme_font_size_override("font_size", 10)
	curio_count_lbl.add_theme_color_override("font_color", Color("c9b392"))
	cdb_title_col.add_child(curio_count_lbl)
	cdb_row.add_child(cdb_title_col)

	curio_slots_row = HBoxContainer.new()
	curio_slots_row.name = "DisplayedCurioSlots"
	curio_slots_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curio_slots_row.add_theme_constant_override("separation", 8)
	cdb_row.add_child(curio_slots_row)

	curio_bonus_lbl = Label.new()
	curio_bonus_lbl.name = "CurioBonusSummary"
	curio_bonus_lbl.clip_text = true
	curio_bonus_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(curio_bonus_lbl, &"caption")
	curio_bonus_lbl.add_theme_font_size_override("font_size", 11)
	curio_bonus_lbl.add_theme_color_override("font_color", Color("e6ca86"))
	cdb_vbox.add_child(curio_bonus_lbl)
	tray_stack.add_child(curio_display_bar)

	# Quiet 3-Slot Equipped Keepsake Strip ("随身佩带 · 最多 3 件"), visible ONLY in 「信物」 tab
	keepsake_equip_bar = PanelContainer.new()
	keepsake_equip_bar.name = "KeepsakeEquipStrip"
	keepsake_equip_bar.visible = false
	var ksb_sb := UI.flat_box({
		"bg_color": Color("2a1c14"),
		"shadow_color": Color(0.03, 0.02, 0.01, 0.30),
		"shadow_size": 4,
		"shadow_offset": Vector2(0, 2),
		"content_margin_left": 12,
		"content_margin_right": 12,
		"content_margin_top": 8,
		"content_margin_bottom": 8,
	})
	keepsake_equip_bar.add_theme_stylebox_override("panel", ksb_sb)
	keepsake_equip_bar.draw.connect(func():
		var s := keepsake_equip_bar.size
		if s.x > 20.0:
			keepsake_equip_bar.draw_rect(Rect2(4, 0, s.x - 8, 1.0), Color("c49c54", 0.38))
			keepsake_equip_bar.draw_rect(Rect2(0, 8, 2.5, s.y - 16), UI.SEAL))
	var ksb_vbox := VBoxContainer.new()
	ksb_vbox.add_theme_constant_override("separation", 6)
	keepsake_equip_bar.add_child(ksb_vbox)

	var ksb_row := HBoxContainer.new()
	ksb_row.add_theme_constant_override("separation", 10)
	ksb_vbox.add_child(ksb_row)

	var ksb_title_col := VBoxContainer.new()
	ksb_title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ksb_title_col.add_theme_constant_override("separation", 1)
	var ksb_h := Label.new()
	ksb_h.text = GameText.shop_bag_ui("bag_page.build_ui.ksb_h_text")
	Typography.apply(ksb_h, &"heading")
	ksb_h.add_theme_font_size_override("font_size", 13)
	ksb_h.add_theme_color_override("font_color", Color("f4ead5"))
	ksb_title_col.add_child(ksb_h)
	keepsake_count_lbl = Label.new()
	keepsake_count_lbl.text = GameText.shop_bag_ui("bag_page.build_ui.keepsake_count_lbl_text")
	Typography.apply(keepsake_count_lbl, &"caption")
	keepsake_count_lbl.add_theme_font_size_override("font_size", 10)
	keepsake_count_lbl.add_theme_color_override("font_color", Color("c9b392"))
	ksb_title_col.add_child(keepsake_count_lbl)
	ksb_row.add_child(ksb_title_col)

	keepsake_slots_row = HBoxContainer.new()
	keepsake_slots_row.name = "EquippedKeepsakeSlots"
	keepsake_slots_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keepsake_slots_row.add_theme_constant_override("separation", 8)
	ksb_row.add_child(keepsake_slots_row)

	keepsake_bonus_lbl = Label.new()
	keepsake_bonus_lbl.name = "KeepsakeBonusSummary"
	keepsake_bonus_lbl.visible = false
	keepsake_bonus_lbl.clip_text = true
	keepsake_bonus_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(keepsake_bonus_lbl, &"caption")
	keepsake_bonus_lbl.add_theme_font_size_override("font_size", 11)
	keepsake_bonus_lbl.add_theme_color_override("font_color", Color("e6ca86"))
	ksb_vbox.add_child(keepsake_bonus_lbl)
	tray_stack.add_child(keepsake_equip_bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray_stack.add_child(scroll)

	var grid_host := VBoxContainer.new()
	grid_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_host.add_theme_constant_override("separation", 10)
	scroll.add_child(grid_host)

	grid_container = GridContainer.new()
	grid_container.name = "CubbyGrid"
	grid_container.columns = 6
	grid_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_container.add_theme_constant_override("h_separation", 9)
	grid_container.add_theme_constant_override("v_separation", 9)
	grid_host.add_child(grid_container)

	empty_box = VBoxContainer.new()
	empty_box.visible = false
	empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	empty_box.add_theme_constant_override("separation", 10)
	empty_lbl = Label.new()
	empty_lbl.text = CopyCatalog.BAG["empty_generic"]
	empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(empty_lbl, &"body")
	empty_lbl.add_theme_color_override("font_color", Color("ccbca2"))
	empty_box.add_child(empty_lbl)
	empty_go = Button.new()
	empty_go.text = GameText.shop_bag_ui("bag_page.build_ui.empty_go_text")
	empty_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	CraftButtons.style_wood_redirect(empty_go)
	empty_go.pressed.connect(func():
		sound_requested.emit("paper")
		shop_requested.emit("daily"))
	empty_box.add_child(empty_go)
	grid_host.add_child(empty_box)

	# Right Bespoke Lacquer Showcase & Hand-Ruled Washi Appraisal Cabinet (404px)
	var detail_frame := PanelContainer.new()
	detail_frame.name = "AppraisalSlip"
	detail_frame.custom_minimum_size = Vector2(404, 0)
	detail_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_frame.add_theme_stylebox_override("panel", UI.padded_ornament("362418f8", "8c6645", 14.0, 12.0, "panel", false, "wood_drawer"))
	detail_frame.draw.connect(func():
		var s := detail_frame.size
		if s.x > 16.0 and s.y > 16.0:
			detail_frame.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, s), true, Color(1.0, 0.96, 0.90, 0.24))
			detail_frame.draw_rect(Rect2(4, 0, s.x - 8, 1.5), Color("d6b272", 0.50)))
	split.add_child(detail_frame)

	var dcol := VBoxContainer.new()
	dcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dcol.add_theme_constant_override("separation", 9)
	detail_frame.add_child(dcol)

	# Header (Title + Meta + Quiet Lock Toggle for Tangible Items)
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	var hdr := VBoxContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_constant_override("separation", 1)
	detail_title = Label.new()
	detail_title.text = GameText.shop_bag_ui("bag_page.build_ui.detail_title_text")
	Typography.apply(detail_title, &"heading")
	detail_title.add_theme_font_size_override("font_size", 17)
	detail_title.add_theme_color_override("font_color", Color("f7ecd6"))
	hdr.add_child(detail_title)
	detail_meta = Label.new()
	detail_meta.text = GameText.shop_bag_ui("bag_page.build_ui.detail_meta_text")
	Typography.apply(detail_meta, &"caption")
	detail_meta.add_theme_font_size_override("font_size", 11)
	detail_meta.add_theme_color_override("font_color", Color("cbb798"))
	hdr.add_child(detail_meta)
	hdr_row.add_child(hdr)

	lock_item_btn = Button.new()
	lock_item_btn.name = "LockItemButton"
	lock_item_btn.visible = false
	lock_item_btn.text = GameText.shop_bag_ui("bag_page.build_ui.lock_item_btn_text")
	lock_item_btn.custom_minimum_size = Vector2(68, 26)
	lock_item_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lock_item_btn.focus_mode = Control.FOCUS_NONE
	lock_item_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	CraftButtons.style_wood_redirect(lock_item_btn)
	lock_item_btn.pressed.connect(func():
		var cur_slot := _find_selected()
		if not cur_slot.is_empty() and String(cur_slot.get("kind", "")) == "item":
			sound_requested.emit("chest_latch")
			bag_action_requested.emit("bag_toggle_lock", String(cur_slot.id)))
	hdr_row.add_child(lock_item_btn)
	dcol.add_child(hdr_row)

	# Top Dark-Lacquer Silk-Cushion Artifact Showcase Stage (Hero Visual!)
	showcase_stage = ShopCraftChrome.ArtifactShowcaseStage.new()
	dcol.add_child(showcase_stage)

	# Compact Hand-Ruled Washi Appraisal Slip (Provenance + Description + Contextual Controls)
	var washi_panel := PanelContainer.new()
	washi_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	washi_panel.add_theme_stylebox_override("panel", UI.padded_ornament("f4ecd9", "d8caa9", 13.0, 11.0, "panel", false, "washi_inlay"))
	washi_panel.draw.connect(func():
		var s := washi_panel.size
		if s.x > 16.0 and s.y > 16.0:
			UI.draw_washi_grain(washi_panel, Rect2(Vector2.ZERO, s), 0.22, Color(1.0, 0.98, 0.92))
			# Delicate bottom-right vermilion antiquary watermark seal ("行囊")
			var sr := Rect2(s.x - 44.0, s.y - 44.0, 30.0, 30.0)
			washi_panel.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.06))
			washi_panel.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.28), false, 1.3)
			var fh: Font = Typography.HEADING
			if fh != null:
				washi_panel.draw_string(fh, Vector2(sr.position.x + 8.5, sr.position.y + 13.0), GameText.shop_bag_ui("bag_page.build_ui"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.74, 0.22, 0.16, 0.36))
				washi_panel.draw_string(fh, Vector2(sr.position.x + 8.5, sr.position.y + 25.0), GameText.shop_bag_ui("bag_page.build_ui_2"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.74, 0.22, 0.16, 0.36)))
	dcol.add_child(washi_panel)

	var w_scroll := ScrollContainer.new()
	w_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	washi_panel.add_child(w_scroll)

	washi_body = VBoxContainer.new()
	washi_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	washi_body.add_theme_constant_override("separation", 8)
	w_scroll.add_child(washi_body)

	# Bottom Lacquer Action Apron
	var ledge := VBoxContainer.new()
	ledge.add_theme_constant_override("separation", 6)
	dcol.add_child(ledge)

	ledge_note = Label.new()
	ledge_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ledge_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(ledge_note, &"caption")
	ledge_note.add_theme_font_size_override("font_size", 11)
	ledge_note.add_theme_color_override("font_color", Color("e8d6b7"))
	ledge.add_child(ledge_note)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	ledge.add_child(btn_row)

	primary_seal_btn = Button.new()
	primary_seal_btn.name = "PrimarySeal"
	primary_seal_btn.custom_minimum_size = Vector2(188, 38)
	ForgeButtons.style_forge_seal(primary_seal_btn)
	primary_seal_btn.pressed.connect(func():
		if _primary_cb.is_valid():
			_primary_cb.call())
	btn_row.add_child(primary_seal_btn)

	quick_sell_btn = Button.new()
	quick_sell_btn.name = "QuickSellButton"
	quick_sell_btn.visible = false
	quick_sell_btn.text = GameText.shop_bag_ui("bag_page.build_ui.quick_sell_btn_text")
	ForgeButtons.style_quiet_salvage(quick_sell_btn, false)
	quick_sell_btn.pressed.connect(_on_quick_sell_pressed)
	btn_row.add_child(quick_sell_btn)

	# Instant Hanko Stamp FX overlay on Appraisal Cabinet
	stamp_fx = ShopCraftChrome.HankoStampFx.new()
	stamp_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	detail_frame.add_child(stamp_fx)


func render(snapshot: Dictionary) -> void:
	present(snapshot)


func present(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_bag = snapshot.get("bag", {})
	_refresh_header()
	_rebuild_grid()
	_rebuild_detail()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if showcase_stage != null:
		showcase_stage.motion_enabled = enabled
	if stamp_fx != null:
		stamp_fx.motion_enabled = enabled
	_rebuild_grid()


func apply_environment_context(env: Dictionary) -> void:
	set_live_weather(String(env.weather_category), String(env.weather_label))


func set_live_weather(weather_cat: String, weather_title := "") -> void:
	var category := weather_cat.strip_edges().to_lower()
	if category.is_empty():
		category = "sunny"
	var title := _live_weather_title if weather_title.is_empty() else weather_title
	if category == _live_weather_cat and title == _live_weather_title:
		return
	_live_weather_cat = category
	_live_weather_title = title
	if is_visible_in_tree() and not _snapshot.is_empty():
		_rebuild_detail()


func select_item_by_id(item_id: String, category := "") -> void:
	var iid := item_id.strip_edges()
	if iid.is_empty():
		return
	var target_cat := category
	if target_cat.is_empty():
		var idef := BagShop.item_def(iid)
		target_cat = String(idef.get("category", "all")) if not idef.is_empty() else "all"
	if not BagShop.CATEGORY_ORDER.has(target_cat):
		target_cat = "all"
	active_category = target_cat
	selected_key = "item:" + iid
	_sell_armed_key = ""
	_use_batch = 1
	_refresh_header()
	_rebuild_grid()
	_rebuild_detail()
	var slot := _find_selected()
	if not slot.is_empty() and bool(slot.get("unseen", false)):
		bag_action_requested.emit("bag_mark_seen", iid)


func handle_escape() -> bool:
	if not _sell_armed_key.is_empty():
		_sell_armed_key = ""
		_rebuild_detail()
		return true
	return false


func step_category(dir: int) -> void:
	var idx := BagShop.CATEGORY_ORDER.find(active_category)
	if idx < 0:
		idx = 0
	var nxt := posmod(idx + dir, BagShop.CATEGORY_ORDER.size())
	_select_category(String(BagShop.CATEGORY_ORDER[nxt]))


func _select_category(cat_id: String) -> void:
	if active_category == cat_id:
		return
	active_category = cat_id
	_sell_armed_key = ""
	_use_batch = 1
	sound_requested.emit("chest_latch")
	_refresh_header()
	_rebuild_grid()
	_rebuild_detail()


func _process(delta: float) -> void:
	if _sell_timer > 0.0:
		_sell_timer -= delta
		if _sell_timer <= 0.0:
			_sell_armed_key = ""
			set_process(false)
			_rebuild_detail()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var win := get_window()
	if win != null and not win.visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_Q:
				step_category(-1)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_E:
				step_category(1)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
				if primary_seal_btn != null and primary_seal_btn.visible and not primary_seal_btn.disabled and _primary_cb.is_valid():
					_primary_cb.call()
					get_viewport().set_input_as_handled()


func _refresh_header() -> void:
	if gold_lbl != null:
		gold_lbl.text = ResourceText.compact_amount(int(_snapshot.get("gold", 0)))
	var charms: Dictionary = _bag.get("charms", {})
	var f_w := int(charms.get("fortune_wins", 0))
	var e_w := int(charms.get("edict_wins", 0))
	var d_w := int(charms.get("drum_wins", 0))
	var t_r := int(charms.get("temper_ready", 0))
	var c_parts: Array[String] = []
	if f_w > 0:
		c_parts.append(GameText.shop_bag_ui("bag_page.refresh_header") % f_w)
	if e_w > 0:
		c_parts.append(GameText.shop_bag_ui("bag_page.refresh_header_2") % e_w)
	if d_w > 0:
		c_parts.append(GameText.shop_bag_ui("bag_page.refresh_header_3") % d_w)
	if t_r > 0:
		c_parts.append(GameText.shop_bag_ui("bag_page.refresh_header_4") % t_r)
	if charm_lbl != null:
		charm_lbl.visible = not c_parts.is_empty()
		charm_lbl.text = CopyFormat.join_meta(c_parts.slice(0, 3)) + (" …" if c_parts.size() > 3 else "")
		charm_lbl.tooltip_text = GameText.tooltips("bag_page.refresh_header.charm_lbl") % "\n".join(c_parts)

	var counts: Dictionary = _bag.get("counts", {})
	var unseen_cat: Dictionary = _bag.get("unseen_by_category", {})
	for cat_id: String in cat_buttons:
		var btn: Button = cat_buttons[cat_id]
		var cnt := int(counts.get(cat_id, 0))
		var u_cnt := int(unseen_cat.get(cat_id, 0))
		var base_lbl := String(BagShop.CATEGORY_LABELS.get(cat_id, cat_id))
		var dot := " •" if (u_cnt > 0 and cat_id != "all" and cat_id != active_category) else ""
		btn.text = ("%s %d%s" % [base_lbl, cnt, dot]) if (cat_id != "all" and cnt > 0) else (base_lbl + dot)
		CraftButtons.style_eave_tag(btn, cat_id == active_category)


func _rebuild_grid() -> void:
	for child in grid_container.get_children():
		grid_container.remove_child(child)
		child.queue_free()

	_filtered_slots.clear()
	var raw_slots: Array = _bag.get("slots", [])
	for s_raw in raw_slots:
		var s: Dictionary = s_raw
		if int(s.get("qty", 0)) <= 0 and active_category != "materials":
			continue
		if active_category != "all" and String(s.get("category", "")) != active_category:
			continue
		_filtered_slots.append(s)

	var found_sel := false
	for s: Dictionary in _filtered_slots:
		if String(s.key) == selected_key:
			found_sel = true
			break
	if not found_sel:
		selected_key = String(_filtered_slots[0].key) if not _filtered_slots.is_empty() else ""

	_refresh_curio_display_bar()
	_refresh_keepsake_equip_bar()

	empty_box.visible = _filtered_slots.is_empty()
	grid_container.visible = not _filtered_slots.is_empty()
	if empty_lbl != null and empty_go != null:
		if active_category == "keepsakes":
			empty_lbl.text = CopyCatalog.BAG["empty_keepsakes_fmt"] % Glossary.bond_title(5)
			empty_go.visible = false
		else:
			empty_lbl.text = CopyCatalog.BAG["empty_generic"]
			empty_go.visible = true

	for s: Dictionary in _filtered_slots:
		var skey := String(s.key)
		var cell := ShopCraftChrome.PaulowniaCubbyCell.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.item_name = CopyFormat.split_meta(String(s.name), true, 1)[0]
		cell.icon_tex = UI.Icons.item(String(s.get("icon_id", "coin")))
		cell.qty = int(s.get("qty", 0))
		cell.rarity = String(s.get("rarity", "common"))
		cell.owner_str = String(s.get("owner", ""))
		cell.is_locked = bool(s.get("locked", false))
		cell.is_unseen = bool(s.get("unseen", false))
		cell.is_selected = (skey == selected_key)
		cell.motion_enabled = motion_enabled
		cell.tooltip_text = GameText.tooltips("bag_page.cell.format") % [String(s.name), String(s.get("short", ""))]
		var was_unseen := bool(s.get("unseen", false))
		var item_iid := String(s.get("id", ""))
		cell.pressed.connect(func():
			if was_unseen and String(s.get("kind", "")) == "item":
				bag_action_requested.emit("bag_mark_seen", item_iid)
			if selected_key != skey:
				selected_key = skey
				_sell_armed_key = ""
				_use_batch = 1
				sound_requested.emit("abacus_clack")
				_rebuild_grid()
				_rebuild_detail())
		grid_container.add_child(cell)


func _find_selected() -> Dictionary:
	for s: Dictionary in _filtered_slots:
		if String(s.key) == selected_key:
			return s
	return {}


func _rebuild_detail() -> void:
	for child in washi_body.get_children():
		washi_body.remove_child(child)
		child.queue_free()
	_primary_cb = Callable()
	quick_sell_btn.visible = false

	var slot := _find_selected()
	if lock_item_btn != null:
		lock_item_btn.visible = false
	if slot.is_empty():
		detail_title.text = GameText.shop_bag_ui("bag_page.build_ui.detail_title_text")
		detail_meta.text = GameText.shop_bag_ui("bag_page.rebuild_detail.detail_meta_text")
		showcase_stage.set_artifact(UI.Icons.item("coin"), "common", GameText.shop_bag_ui("bag_page.rebuild_detail"), "", CopyCatalog.BAG["empty_bag_title"])
		var l := Label.new()
		l.text = GameText.shop_bag_ui("bag_page.rebuild_detail.l_text")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(l, &"body")
		l.add_theme_color_override("font_color", UI.MUTED)
		washi_body.add_child(l)
		_set_seal(GameText.shop_bag_ui("bag_page.rebuild_detail_2"), true, GameText.shop_bag_ui("bag_page.rebuild_detail_3"), func():
			sound_requested.emit("paper")
			shop_requested.emit("daily"))
		return

	var rar := String(slot.get("rarity", "common"))
	var qty := int(slot.get("qty", 0))
	var kind := String(slot.get("kind", ""))
	if lock_item_btn != null and kind == "item" and qty > 0:
		var is_lk := bool(slot.get("locked", false))
		lock_item_btn.visible = true
		lock_item_btn.text = GameText.shop_bag_ui("bag_page.rebuild_detail.lock_item_btn_text") if is_lk else GameText.shop_bag_ui("bag_page.build_ui.lock_item_btn_text")
		lock_item_btn.tooltip_text = GameText.tooltips("bag_page.rebuild_detail.lock_item_btn") if is_lk else GameText.tooltips("bag_page.rebuild_detail.lock_item_btn_2")
		CraftButtons.style_eave_tag(lock_item_btn, is_lk)
	var cat_label := String(BagShop.CATEGORY_LABELS.get(String(slot.get("category", "")), GameText.shop_bag_ui("bag_page.rebuild_detail.cat_label")))
	var s_tag := String(slot.get("season_tag", ""))
	detail_title.text = String(slot.name)
	detail_meta.text = CopyFormat.join_meta([ItemIcons.rarity_label(rar), cat_label, s_tag])

	# Populate Top Lacquer Showcase Stage
	var stage_badge := (GameText.shop_bag_ui("bag_page.rebuild_detail.stage_badge") if bool(slot.get("equipped", false)) else GameText.shop_bag_ui("bag_page.rebuild_detail.stage_badge_2")) if kind == "keepsake" else (GameText.shop_bag_ui("bag_page.rebuild_detail_4") % ResourceText.compact_amount(qty))
	var stage_sub := (CopyFormat.meta(String(slot.get("npc_name", "")), String(slot.get("npc_title", "")))) if kind == "keepsake" else String(slot.get("short", ""))
	showcase_stage.set_artifact(
		UI.Icons.item(String(slot.get("icon_id", "coin"))),
		rar,
		GameText.shop_bag_ui("bag_page.rebuild_detail_5") if kind == "keepsake" else ItemIcons.rarity_label(rar),
		stage_badge,
		stage_sub
	)

	# Hand-Copied Description
	var item_id := String(slot.get("id", ""))
	var desc := CopyCatalog.item_desc_for_rich_text(item_id, String(slot.get("desc", "")))
	if item_id == "timber_bundle":
		desc = ResourceTooltip.mark_amounts(desc)
	if desc.contains("[[icon:"):
		var rich_desc := ResourceText.new()
		rich_desc.role = &"body"
		rich_desc.icon_extent = 13
		rich_desc.add_theme_color_override("default_color", UI.INK)
		washi_body.add_child(rich_desc)
		rich_desc.add_theme_font_size_override("normal_font_size", 12)
		rich_desc.set_description(desc)
	else:
		var desc_l := Label.new()
		desc_l.text = desc
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(desc_l, &"body")
		desc_l.add_theme_font_size_override("font_size", 12)
		desc_l.add_theme_color_override("font_color", UI.INK)
		washi_body.add_child(desc_l)

	washi_body.add_child(_rule())

	# Antiquary Provenance & Appraisal Ledger Rows (fills slip with crisp, purposeful Japanese registry info!)
	_append_provenance_rows(slot)

	washi_body.add_child(_rule())

	# Contextual tactile controls per item kind (zero OptionButtons!)
	if kind == "item":
		_build_item_controls(slot)
	elif kind == "keepsake":
		_build_keepsake_controls(slot)
	elif kind == "material":
		_build_material_controls(slot)
	elif kind == "inscription":
		_build_inscription_controls(slot)
	elif kind == "oil":
		_build_oil_controls(slot)

	# Quiet 2-step quick-sell for sellable items & unequipped inscriptions
	if bool(slot.get("sellable", false)) and kind != "material" and qty > 0:
		var unit_p := int(slot.get("sell_unit", 0))
		if unit_p > 0:
			quick_sell_btn.visible = true
			var armed := (_sell_armed_key == String(slot.key))
			quick_sell_btn.text = GameText.shop_bag_ui("bag_page.rebuild_detail.quick_sell_btn_text") if armed else (GameText.shop_bag_ui("bag_page.rebuild_detail.quick_sell_btn_text_2") % unit_p)
			ResourceTooltip.assign(quick_sell_btn, CopyCatalog.bag_tooltip("quick_sell_confirm_fmt") % unit_p)
			ForgeButtons.style_quiet_salvage(quick_sell_btn, armed)


func _append_provenance_rows(slot: Dictionary) -> void:
	var kind := String(slot.get("kind", ""))
	var cat := String(slot.get("category", ""))
	if kind == "keepsake":
		var is_eq := bool(slot.get("equipped", false))
		_add_ledger_kv(CopyCatalog.BAG["keepsake_giver_label"], CopyCatalog.BAG["keepsake_giver_fmt"] % [String(slot.get("npc_name", "")), String(slot.get("npc_title", ""))])
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows"), GameText.shop_bag_ui("bag_page.append_provenance_rows_2") % String(slot.get("passive_text", "")))
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.build_ui.ksb_h_text"), "%s（%s）" % [String(slot.get("equip_text", "")), GameText.shop_bag_ui("bag_page.append_provenance_rows_3") if is_eq else GameText.shop_bag_ui("bag_page.append_provenance_rows_4")])
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_5"), GameText.shop_bag_ui("bag_page.append_provenance_rows_6"))
		return
	var prop: Dictionary = _bag.get("proprietor", {})
	var sell_bonus := int(prop.get("sell_bonus_pct", 0))
	var unit_sell := int(slot.get("sell_unit", 0))

	var source_txt := GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt")
	if kind == "material":
		source_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt_2") if String(slot.id) == "metal" else GameText.shop_bag_ui("bag_page.append_provenance_rows_7")
	elif kind == "inscription":
		source_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt_3")
	elif kind == "oil":
		source_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt_4")
	elif cat == "curios":
		source_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt_5")
	elif cat == "gifts":
		source_txt = CopyCatalog.BAG["gift_source_label"]

	var val_txt := GameText.shop_bag_ui("bag_page.append_provenance_rows.val_txt")
	if bool(slot.get("locked", false)):
		val_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.val_txt_2")
	elif kind == "item" and bool(slot.get("displayed", false)) and int(slot.get("qty", 0)) <= 1:
		val_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.val_txt_3")
	elif kind == "inscription" and String(slot.get("owner", "")) != "":
		val_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.val_txt_4")
	elif bool(slot.get("sellable", false)) and unit_sell > 0:
		var bonus_s := (GameText.shop_bag_ui("shop_page.fill_sell_counter_4") % sell_bonus) if sell_bonus > 0 else ""
		val_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.val_txt_5", true) % [unit_sell, bonus_s]
	elif kind == "oil":
		val_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.val_txt_6")

	_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_8"), source_txt)
	_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_5"), val_txt)

	# Third dynamic status row tailored to item function
	var camp_raw: Variant = _snapshot.get("camp", 1)
	var camp_lv := maxi(1, int((camp_raw as Dictionary).get("level", 1)) if camp_raw is Dictionary else int(camp_raw))
	var use_kind := String(slot.get("use_kind", ""))
	if use_kind == "camp_harvest":
		var est_g := Data.camp_gold(camp_lv) * 30
		var est_w := Data.camp_wood(camp_lv) * 30
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_9"), GameText.shop_bag_ui("bag_page.append_provenance_rows_10", true) % [ResourceText.compact_amount(est_g), ResourceText.compact_amount(est_w)])
	elif use_kind == "open_wood":
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_11"), GameText.shop_bag_ui("bag_page.append_provenance_rows_12", true) % BagShop.wood_bundle_amount(camp_lv))
	elif use_kind == "charm_fortune":
		var fw := int((_bag.get("charms", {}) as Dictionary).get("fortune_wins", 0))
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_13"), (GameText.shop_bag_ui("bag_page.append_provenance_rows_14") % fw) if fw > 0 else GameText.shop_bag_ui("bag_page.append_provenance_rows_15"))
	elif use_kind == "charm_edict":
		var ew := int((_bag.get("charms", {}) as Dictionary).get("edict_wins", 0))
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_16"), (GameText.shop_bag_ui("bag_page.append_provenance_rows_17") % ew) if ew > 0 else GameText.shop_bag_ui("bag_page.append_provenance_rows_18"))
	elif use_kind == "charm_drum":
		var dw := int((_bag.get("charms", {}) as Dictionary).get("drum_wins", 0))
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_19"), (GameText.shop_bag_ui("bag_page.append_provenance_rows_20") % dw) if dw > 0 else CopyCatalog.BAG["oil_protect_inactive"])
	elif use_kind == "temper_forge":
		var tr := int((_bag.get("charms", {}) as Dictionary).get("temper_ready", 0))
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_21"), (GameText.shop_bag_ui("bag_page.append_provenance_rows_22") % tr) if tr > 0 else GameText.shop_bag_ui("bag_page.append_provenance_rows_23"))
	elif use_kind == "weather_pray":
		var wp := _weather_pray_preview()
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_24"), GameText.shop_bag_ui("bag_page.append_provenance_rows_25") % [String(wp.label), String(wp.yield_text)])
	elif use_kind == "recruit_lobby":
		var open_n := (_snapshot.get("lobby", []) as Array).size()
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_26"), (GameText.shop_bag_ui("bag_page.append_provenance_rows_27") % open_n) if open_n > 0 else GameText.shop_bag_ui("bag_page.append_provenance_rows_28"))
	elif cat == "curios":
		var dfx := String(slot.get("display_effect_text", ""))
		if not dfx.is_empty():
			var d_state := GameText.shop_bag_ui("bag_page.append_provenance_rows.d_state") if bool(slot.get("displayed", false)) else GameText.shop_bag_ui("bag_page.append_provenance_rows.d_state_2")
			_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_29"), "%s（%s）" % [dfx, d_state])
		var set_names := _curio_set_hints_for(String(slot.get("id", "")))
		if not set_names.is_empty():
			_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_30"), set_names)
		if int(slot.get("season", -1)) >= 0:
			_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_31"), GameText.shop_bag_ui("bag_page.append_provenance_rows_32") % [int(_bag.get("seasonal_discovered", 0)), int(_bag.get("seasonal_total", 8))])
		else:
			_add_ledger_kv(CopyCatalog.BAG["collection_progress_label"], GameText.shop_bag_ui("bag_page.append_provenance_rows_33") % [int(_bag.get("curio_discovered", 0)), int(_bag.get("curio_total", 10))])
	elif kind == "inscription":
		var own_name := String(slot.get("owner_name", ""))
		_add_ledger_kv(GameText.shop_bag_ui("bag_page.append_provenance_rows_34"), (GameText.shop_bag_ui("bag_page.append_provenance_rows_35") % own_name) if not own_name.is_empty() else GameText.shop_bag_ui("bag_page.append_provenance_rows_36"))


func _add_ledger_kv(k: String, v: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var kl := Label.new()
	kl.text = k
	kl.custom_minimum_size = Vector2(64, 0)
	Typography.apply(kl, &"caption")
	kl.add_theme_font_size_override("font_size", 11)
	kl.add_theme_color_override("font_color", UI.MUTED)
	hb.add_child(kl)
	if v.contains("[[icon:"):
		hb.add_child(ResourceText.description_label(v, UI.INK))
	else:
		var vl := Label.new()
		vl.text = v
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(vl, &"caption")
		vl.add_theme_font_size_override("font_size", 11)
		vl.add_theme_color_override("font_color", UI.INK)
		hb.add_child(vl)
	washi_body.add_child(hb)


func _build_item_controls(slot: Dictionary) -> void:
	var iid := String(slot.id)
	var qty := int(slot.qty)
	var use_kind := String(slot.get("use_kind", ""))

	if use_kind == "open_wood" or use_kind == "open_mats":
		if qty > 1:
			var batch_row := HBoxContainer.new()
			batch_row.add_theme_constant_override("separation", 6)
			var bl := Label.new()
			bl.text = GameText.shop_bag_ui("bag_page.build_item_controls.bl_text")
			Typography.apply(bl, &"caption")
			bl.add_theme_color_override("font_color", UI.MUTED)
			batch_row.add_child(bl)
			for b in [1, 5]:
				var bv := mini(int(b), qty)
				if int(b) == 5 and qty < 2:
					continue
				var nb := Button.new()
				nb.text = "×%d" % bv
				ForgeButtons.style_bamboo_notch(nb, _use_batch == bv)
				nb.pressed.connect(func():
					_use_batch = bv
					sound_requested.emit("abacus_clack")
					_rebuild_detail())
				batch_row.add_child(nb)
			washi_body.add_child(batch_row)
		var eff_b := clampi(_use_batch, 1, qty)
		_set_seal(CopyFormat.meta(String(slot.use_label), "×%d" % eff_b), true, GameText.shop_bag_ui("bag_page.build_item_controls"), func():
			sound_requested.emit("chest_latch")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_2"))
			bag_action_requested.emit("bag_use", "%s@%d" % [iid, eff_b]))

	elif use_kind == "weather_pray":
		var wp := _weather_pray_preview()
		if qty > 1:
			var batch_row := HBoxContainer.new()
			batch_row.add_theme_constant_override("separation", 6)
			var bl := Label.new()
			bl.text = GameText.shop_bag_ui("bag_page.build_item_controls.bl_text_2")
			Typography.apply(bl, &"caption")
			bl.add_theme_color_override("font_color", UI.MUTED)
			batch_row.add_child(bl)
			for b in [1, 5]:
				var bv := mini(int(b), qty)
				if int(b) == 5 and qty < 2:
					continue
				var nb := Button.new()
				nb.text = "×%d" % bv
				ForgeButtons.style_bamboo_notch(nb, _use_batch == bv)
				nb.pressed.connect(func():
					_use_batch = bv
					sound_requested.emit("abacus_clack")
					_rebuild_detail())
				batch_row.add_child(nb)
			washi_body.add_child(batch_row)
		var eff_b := clampi(_use_batch, 1, qty)
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_3") % eff_b, true, GameText.shop_bag_ui("bag_page.build_item_controls_4") % String(wp.label), func():
			sound_requested.emit("seal")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_5"))
			bag_action_requested.emit("bag_use", "%s@%s:%d" % [iid, _live_weather_cat, eff_b]))

	elif use_kind == "temper_forge":
		var tr := int((_bag.get("charms", {}) as Dictionary).get("temper_ready", 0))
		var can_t := tr < BagShop.MAX_TEMPER_STACK
		var go_row := HBoxContainer.new()
		var go_forge := Button.new()
		go_forge.text = GameText.shop_bag_ui("bag_page.build_item_controls.go_forge_text")
		go_forge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CraftButtons.style_wood_redirect(go_forge)
		go_forge.pressed.connect(func():
			sound_requested.emit("paper")
			forge_requested.emit("inscriptions"))
		go_row.add_child(go_forge)
		washi_body.add_child(go_row)
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_6") if can_t else GameText.shop_bag_ui("bag_page.build_item_controls_7") % [tr, BagShop.MAX_TEMPER_STACK], can_t,
			GameText.shop_bag_ui("bag_page.build_item_controls_8"), func():
				sound_requested.emit("blade_ring")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_9"))
				bag_action_requested.emit("bag_use", iid))

	elif use_kind == "recruit_lobby":
		var open_n := (_snapshot.get("lobby", []) as Array).size()
		var can_r := open_n > 0
		var go_row := HBoxContainer.new()
		var go_lobby := Button.new()
		go_lobby.text = GameText.shop_bag_ui("bag_page.build_item_controls.go_lobby_text")
		go_lobby.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CraftButtons.style_wood_redirect(go_lobby)
		go_lobby.pressed.connect(func():
			sound_requested.emit("paper")
			camp_lobby_requested.emit())
		go_row.add_child(go_lobby)
		washi_body.add_child(go_row)
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_10") if can_r else GameText.shop_bag_ui("bag_page.build_item_controls_11"), can_r,
			GameText.shop_bag_ui("bag_page.build_item_controls_12"), func():
				sound_requested.emit("seal")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_13"))
				bag_action_requested.emit("bag_use", iid))

	elif use_kind == "charm_drum":
		var dw := int((_bag.get("charms", {}) as Dictionary).get("drum_wins", 0))
		var can_d := dw < BagShop.MAX_CHARM_WINS
		var go_row := HBoxContainer.new()
		var go_exp := Button.new()
		go_exp.text = GameText.shop_bag_ui("bag_page.build_item_controls.go_exp_text")
		go_exp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CraftButtons.style_wood_redirect(go_exp)
		go_exp.pressed.connect(func():
			sound_requested.emit("paper")
			expedition_requested.emit())
		go_row.add_child(go_exp)
		washi_body.add_child(go_row)
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_14") if can_d else GameText.shop_bag_ui("bag_page.build_item_controls_15") % [dw, BagShop.MAX_CHARM_WINS], can_d,
			CopyCatalog.BAG["oil_protect_hint"], func():
				sound_requested.emit("seal")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_16"))
				bag_action_requested.emit("bag_use", iid))

	elif use_kind == "camp_harvest" or use_kind == "charm_fortune" or use_kind == "charm_edict" or use_kind == "seasonal_brew" or use_kind == "seasonal_hearth":
		var charms_cur: Dictionary = _bag.get("charms", {})
		var can_use := true
		var seal_lbl := String(slot.use_label)
		if use_kind == "charm_fortune" and int(charms_cur.get("fortune_wins", 0)) >= BagShop.MAX_CHARM_WINS:
			can_use = false
			seal_lbl = GameText.shop_bag_ui("bag_page.build_item_controls.seal_lbl") % [int(charms_cur.get("fortune_wins", 0)), BagShop.MAX_CHARM_WINS]
		elif use_kind == "charm_edict" and int(charms_cur.get("edict_wins", 0)) >= BagShop.MAX_CHARM_WINS:
			can_use = false
			seal_lbl = GameText.shop_bag_ui("bag_page.build_item_controls.seal_lbl_2") % [int(charms_cur.get("edict_wins", 0)), BagShop.MAX_CHARM_WINS]
		var hint: String = GameText.shop_bag_ui("bag_page.build_item_controls.hint") if use_kind == "camp_harvest" else (GameText.shop_bag_ui("bag_page.build_item_controls_17") if use_kind == "seasonal_brew" else (CopyCatalog.BAG["winter_pack_short"] if use_kind == "seasonal_hearth" else GameText.shop_bag_ui("bag_page.build_item_controls_18")))
		_set_seal(seal_lbl, can_use, hint, func():
			sound_requested.emit("seal")
			stamp_fx.trigger(GameText.shop_bag_ui("shop_page.fill_daily_stall_2"))
			bag_action_requested.emit("bag_use", iid))

	elif use_kind == "reroll_hero":
		var lbl := Label.new()
		lbl.text = GameText.shop_bag_ui("bag_page.build_item_controls.lbl_text")
		Typography.apply(lbl, &"caption")
		lbl.add_theme_color_override("font_color", UI.MUTED)
		washi_body.add_child(lbl)

		var targets: Array = _bag.get("targets", [])
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		var valid_sel := false
		for t_raw in targets:
			var t: Dictionary = t_raw
			if String(t.id) == _selected_hero_id:
				valid_sel = true
		if not valid_sel and not targets.is_empty():
			_selected_hero_id = String((targets[0] as Dictionary).id)

		var sel_locked := false
		var sel_name := ""
		for t_raw in targets:
			var t: Dictionary = t_raw
			var tid := String(t.id)
			var is_sel := (tid == _selected_hero_id)
			var t_locked := bool(t.get("locked", false))
			if is_sel:
				sel_locked = t_locked
				sel_name = String(t.name)
			var slip := Button.new()
			slip.text = "%s%s" % [String(t.name), GameText.shop_bag_ui("bag_page.build_item_controls.slip_text") if t_locked else ""]
			slip.disabled = t_locked
			ForgeButtons.style_hero_slip(slip, is_sel, t_locked)
			slip.pressed.connect(func():
				_selected_hero_id = tid
				sound_requested.emit("abacus_clack")
				_rebuild_detail())
			flow.add_child(slip)
		washi_body.add_child(flow)

		var ok := (not _selected_hero_id.is_empty()) and (not sel_locked)
		var note := (GameText.shop_bag_ui("bag_page.build_item_controls.note") % sel_name) if ok else GameText.shop_bag_ui("bag_page.build_item_controls.note_2")
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_19"), ok, note, func():
			sound_requested.emit("seal")
			stamp_fx.trigger(GameText.shop_bag_ui("shop_page.fill_daily_stall_2"))
			bag_action_requested.emit("bag_use", "%s@%s" % [iid, _selected_hero_id]))

	elif use_kind == "gift_npc":
		var lbl := Label.new()
		lbl.text = CopyCatalog.BAG["gift_picker_hint"]
		Typography.apply(lbl, &"caption")
		lbl.add_theme_color_override("font_color", UI.MUTED)
		washi_body.add_child(lbl)

		var npcs: Array = (_snapshot.get("camp_npcs", {}) as Dictionary).get("items", [])
		var unlocked: Array[Dictionary] = []
		for n_raw in npcs:
			var n: Dictionary = n_raw
			if bool(n.get("unlocked", false)):
				unlocked.append(n)
		var valid_npc := false
		for n: Dictionary in unlocked:
			if String(n.id) == _selected_npc_id:
				valid_npc = true
		if not valid_npc and not unlocked.is_empty():
			_selected_npc_id = String(unlocked[0].id)

		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		var sel_npc_name := ""
		var art_gain := int(slot.get("artisan_bond_gain", 0))
		var season_gain := int(slot.get("season_bond_gain", 0))
		var is_in_season := bool(slot.get("in_season", false))
		for n: Dictionary in unlocked:
			var nid := String(n.id)
			var is_sel := (nid == _selected_npc_id)
			var is_art := art_gain > 0 and BagShop.is_artisan_npc(nid)
			if is_sel:
				sel_npc_name = String(n.name)
			var slip := Button.new()
			slip.text = "%s Lv.%d%s" % [String(n.name), int(n.get("bond_level", 0)), "★" if is_art else ""]
			ForgeButtons.style_hero_slip(slip, is_sel, false)
			slip.pressed.connect(func():
				_selected_npc_id = nid
				sound_requested.emit("abacus_clack")
				_rebuild_detail())
			flow.add_child(slip)
		washi_body.add_child(flow)

		var ok := not _selected_npc_id.is_empty()
		var gift_note: String = CopyCatalog.BAG["gift_seasonal_hint"] if (is_in_season and season_gain > 0) else CopyCatalog.BAG["gift_instant_hint"]
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_20") % sel_npc_name, ok, gift_note, func():
			sound_requested.emit("seal")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_21"))
			bag_action_requested.emit("bag_use", "%s@%s" % [iid, _selected_npc_id]))

	else:
		# Curio Tokonoma Display Toggle + Yorozuya Consignment Jump
		var is_disp := bool(slot.get("displayed", false))
		var disp_ids: Array = _bag.get("displayed_curios", [])
		var max_disp := int(_bag.get("curio_max_displayed", 3))
		var tip := Label.new()
		tip.text = CopyCatalog.BAG["curio_display_guide_fmt"] % max_disp
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(tip, &"caption")
		tip.add_theme_color_override("font_color", UI.MUTED)
		washi_body.add_child(tip)

		var shop_row := HBoxContainer.new()
		var go_sell := Button.new()
		go_sell.text = GameText.shop_bag_ui("bag_page.build_item_controls.go_sell_text")
		go_sell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CraftButtons.style_wood_redirect(go_sell)
		go_sell.pressed.connect(func():
			sound_requested.emit("paper")
			shop_requested.emit("sell"))
		shop_row.add_child(go_sell)
		washi_body.add_child(shop_row)

		if is_disp:
			_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_22"), true, GameText.shop_bag_ui("bag_page.build_item_controls_23"), func():
				sound_requested.emit("wood")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_24"))
				bag_action_requested.emit("bag_display_curio", iid))
		elif disp_ids.size() < max_disp:
			_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_25"), true, GameText.shop_bag_ui("bag_page.build_item_controls_26") % String(slot.get("display_effect_text", GameText.shop_bag_ui("bag_page.build_item_controls_27"))), func():
				sound_requested.emit("seal")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_28"))
				bag_action_requested.emit("bag_display_curio", iid))
		else:
			_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_29") % [disp_ids.size(), max_disp], false, GameText.shop_bag_ui("bag_page.build_item_controls_30"), Callable())


func _weather_pray_preview() -> Dictionary:
	if _live_weather_cat in ["rain", "storm", "drizzle", "typhoon", "shower", "plum_rain"]:
		return {"label": GameText.shop_bag_ui("bag_page.weather_pray_preview.label") % _live_weather_title, "yield_text": GameText.shop_bag_ui("bag_page.weather_pray_preview.yield_text", true)}
	if _live_weather_cat in ["snow", "fog", "frost", "blizzard", "sleet", "cold_snap", "mist"]:
		return {"label": GameText.shop_bag_ui("bag_page.weather_pray_preview.label_2") % _live_weather_title, "yield_text": GameText.shop_bag_ui("bag_page.weather_pray_preview.yield_text_2", true)}
	return {"label": GameText.shop_bag_ui("bag_page.weather_pray_preview.label_3") % _live_weather_title, "yield_text": GameText.shop_bag_ui("bag_page.weather_pray_preview.yield_text_3", true)}


func _curio_set_hints_for(curio_id: String) -> String:
	var disp_ids: Array = _bag.get("displayed_curios", [])
	var parts: Array[String] = []
	for sdef: Dictionary in BagShop.CURIO_SETS:
		var members: Array = sdef.members
		if not members.has(curio_id):
			continue
		var matched := 0
		for mid in members:
			if disp_ids.has(String(mid)):
				matched += 1
		var req := int(sdef.min_count)
		var state_s := GameText.shop_bag_ui("bag_page.curio_set_hints_for.state_s") if matched >= req else ("%d/%d" % [matched, req])
		parts.append("【%s】%s（%s）" % [String(sdef.name), String(sdef.text), state_s])
	return CopyFormat.join_meta(parts)


func _refresh_curio_display_bar() -> void:
	if curio_display_bar == null or curio_slots_row == null:
		return
	var show_bar := (active_category == "curios")
	curio_display_bar.visible = show_bar
	if not show_bar:
		return
	var disp_entries: Array = _bag.get("displayed_curio_entries", [])
	var max_disp := int(_bag.get("curio_max_displayed", 3))
	var c_disc := int(_bag.get("curio_discovered", 0))
	var c_tot := int(_bag.get("curio_total", 10))
	if curio_count_lbl != null:
		curio_count_lbl.text = GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.curio_count_lbl_text") % [disp_entries.size(), max_disp, c_disc, c_tot]
	if curio_bonus_lbl != null:
		var active_sets: Array = _bag.get("curio_active_sets", [])
		var summary: Array = _bag.get("curio_bonus_summary", [])
		var line_parts: Array[String] = []
		for aset_raw in active_sets:
			var aset: Dictionary = aset_raw
			line_parts.append("【%s】" % String(aset.name))
		for s_txt in summary:
			line_parts.append(String(s_txt))
		if line_parts.is_empty():
			curio_bonus_lbl.text = GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.curio_bonus_lbl_text")
			curio_bonus_lbl.add_theme_color_override("font_color", Color("bda98b"))
			curio_bonus_lbl.tooltip_text = ""
		else:
			curio_bonus_lbl.text = GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.curio_bonus_lbl_text_2") + CopyFormat.join_meta(line_parts)
			curio_bonus_lbl.add_theme_color_override("font_color", Color("e6ca86"))
			curio_bonus_lbl.tooltip_text = GameText.tooltips("bag_page.refresh_curio_display_bar.curio_bonus_lbl") % "\n• ".join(line_parts)
	for child in curio_slots_row.get_children():
		curio_slots_row.remove_child(child)
		child.queue_free()
	for i in range(max_disp):
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		if i < disp_entries.size():
			var ce: Dictionary = disp_entries[i]
			var cid := String(ce.id)
			var in_s := bool(ce.get("in_season", false))
			sb.bg_color = Color("432e1b") if in_s else Color("3c281b")
			sb.shadow_color = Color(0.04, 0.02, 0.01, 0.28)
			sb.shadow_size = 3
			sb.shadow_offset = Vector2(0, 1)
			var sb_h := sb.duplicate() as StyleBoxFlat
			sb_h.bg_color = Color("4f3622")
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb_h)
			btn.add_theme_stylebox_override("pressed", sb)
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.tooltip_text = GameText.tooltips("bag_page.refresh_curio_display_bar.btn") % [String(ce.name), String(ce.get("effect_text", ""))]
			var hb := HBoxContainer.new()
			hb.set_anchors_preset(Control.PRESET_FULL_RECT)
			hb.offset_left = 7
			hb.offset_right = -7
			hb.add_theme_constant_override("separation", 6)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(UI.icon_rect(cid, 22))
			var nl := Label.new()
			nl.text = String(ce.name) + (GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.nl_text") if in_s else "")
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.clip_text = true
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			Typography.apply(nl, &"caption")
			nl.add_theme_font_size_override("font_size", 11)
			nl.add_theme_color_override("font_color", Color("fae2a4") if in_s else Color("f4ead5"))
			hb.add_child(nl)
			btn.add_child(hb)
			btn.pressed.connect(func():
				sound_requested.emit("wood")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_24"))
				bag_action_requested.emit("bag_display_curio", cid))
		else:
			sb.bg_color = Color(0.11, 0.08, 0.05, 0.65)
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("disabled", sb)
			btn.disabled = true
			btn.text = GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.btn_text")
			Typography.apply(btn, &"caption")
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_color_override("font_disabled_color", Color("806d58"))
		curio_slots_row.add_child(btn)


func _refresh_keepsake_equip_bar() -> void:
	if keepsake_equip_bar == null or keepsake_slots_row == null:
		return
	var show_bar := (active_category == "keepsakes")
	keepsake_equip_bar.visible = show_bar
	if not show_bar:
		return
	var eq_ids: Array = _bag.get("equipped_keepsakes", [])
	var max_eq := int(_bag.get("keepsake_max_equipped", 3))
	var ks_cnt := int(_bag.get("keepsake_count", 0))
	var ks_tot := int(_bag.get("keepsake_total", 36))
	if keepsake_count_lbl != null:
		keepsake_count_lbl.text = GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar.keepsake_count_lbl_text") % [eq_ids.size(), max_eq, ks_cnt, ks_tot]
	if keepsake_bonus_lbl != null:
		var bonus_tags: Array = _bag.get("keepsake_bonus_summary", [])
		if bonus_tags.is_empty():
			keepsake_bonus_lbl.visible = false
			keepsake_bonus_lbl.text = ""
			keepsake_bonus_lbl.tooltip_text = ""
		else:
			keepsake_bonus_lbl.visible = true
			var preview_tags: Array[String] = []
			for idx in range(mini(4, bonus_tags.size())):
				preview_tags.append(String(bonus_tags[idx]))
			var suffix := (GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar.suffix") % bonus_tags.size()) if bonus_tags.size() > 4 else ""
			keepsake_bonus_lbl.text = GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar.keepsake_bonus_lbl_text") % [CopyFormat.join_meta(preview_tags), suffix]
			var all_lines: Array[String] = []
			for t in bonus_tags:
				all_lines.append("• %s" % String(t))
			keepsake_bonus_lbl.tooltip_text = GameText.tooltips("bag_page.refresh_keepsake_equip_bar.keepsake_bonus_lbl") % "\n".join(all_lines)
	for child in keepsake_slots_row.get_children():
		keepsake_slots_row.remove_child(child)
		child.queue_free()
	for i in range(max_eq):
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 34)
		btn.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		if i < eq_ids.size():
			var kid := String(eq_ids[i])
			var ks := CampNpcs.Keepsakes.keepsake_of_id(kid)
			sb.bg_color = Color("3c281b")
			sb.shadow_color = Color(0.04, 0.02, 0.01, 0.28)
			sb.shadow_size = 3
			sb.shadow_offset = Vector2(0, 1)
			var sb_h := sb.duplicate() as StyleBoxFlat
			sb_h.bg_color = Color("4a3222")
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb_h)
			btn.add_theme_stylebox_override("pressed", sb)
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.tooltip_text = GameText.tooltips("bag_page.refresh_keepsake_equip_bar.btn") % [String(ks.get("name", kid)), String(ks.get("equip_text", ""))]
			var hb := HBoxContainer.new()
			hb.set_anchors_preset(Control.PRESET_FULL_RECT)
			hb.offset_left = 7
			hb.offset_right = -7
			hb.add_theme_constant_override("separation", 6)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(UI.icon_rect(kid, 22))
			var nl := Label.new()
			nl.text = String(ks.get("name", kid))
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.clip_text = true
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			Typography.apply(nl, &"caption")
			nl.add_theme_font_size_override("font_size", 11)
			nl.add_theme_color_override("font_color", Color("f4ead5"))
			hb.add_child(nl)
			btn.add_child(hb)
			btn.pressed.connect(func():
				sound_requested.emit("wood")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar"))
				bag_action_requested.emit("bag_equip_keepsake", kid))
		else:
			sb.bg_color = Color(0.11, 0.08, 0.05, 0.65)
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("disabled", sb)
			btn.disabled = true
			btn.text = GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar.btn_text")
			Typography.apply(btn, &"caption")
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_color_override("font_disabled_color", Color("806d58"))
		keepsake_slots_row.add_child(btn)


func _build_keepsake_controls(slot: Dictionary) -> void:
	var kid := String(slot.id)
	var nid := String(slot.get("npc_id", ""))
	var npc_name := String(slot.get("npc_name", GameText.shop_bag_ui("bag_page.build_keepsake_controls.npc_name")))
	var is_eq := bool(slot.get("equipped", false))
	var eq_ids: Array = _bag.get("equipped_keepsakes", [])
	var max_eq := int(_bag.get("keepsake_max_equipped", 3))

	var tip := Label.new()
	tip.text = GameText.shop_bag_ui("bag_page.build_keepsake_controls.tip_text") % [max_eq, eq_ids.size(), max_eq]
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(tip, &"caption")
	tip.add_theme_color_override("font_color", UI.MUTED)
	washi_body.add_child(tip)

	if not nid.is_empty():
		var visit_row := HBoxContainer.new()
		visit_row.add_theme_constant_override("separation", 8)
		var visit_btn := Button.new()
		visit_btn.name = "VisitKeepsakeFriendBtn"
		visit_btn.text = GameText.shop_bag_ui("bag_page.build_keepsake_controls.visit_btn_text") % npc_name
		visit_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CraftButtons.style_wood_redirect(visit_btn)
		visit_btn.pressed.connect(func():
			sound_requested.emit("paper")
			neighbor_visit_requested.emit(nid))
		visit_row.add_child(visit_btn)
		washi_body.add_child(visit_row)

	if is_eq:
		_set_seal(GameText.shop_bag_ui("bag_page.build_keepsake_controls"), true, GameText.shop_bag_ui("bag_page.build_keepsake_controls_2"), func():
			sound_requested.emit("wood")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar"))
			bag_action_requested.emit("bag_equip_keepsake", kid))
	elif eq_ids.size() < max_eq:
		_set_seal(GameText.shop_bag_ui("bag_page.build_ui.ksb_h_text"), true, GameText.shop_bag_ui("bag_page.build_item_controls_26") % String(slot.get("equip_text", "")), func():
			sound_requested.emit("seal")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_keepsake_controls_3"))
			bag_action_requested.emit("bag_equip_keepsake", kid))
	else:
		_set_seal(GameText.shop_bag_ui("bag_page.build_keepsake_controls_4") % [eq_ids.size(), max_eq], false, GameText.shop_bag_ui("bag_page.build_keepsake_controls_5"), Callable())


func _build_material_controls(slot: Dictionary) -> void:
	var mid := String(slot.id)
	var qty := int(slot.qty)
	var unit_sell := int(slot.get("sell_unit", 0))
	if mid == "metal":
		var l := Label.new()
		l.text = GameText.shop_bag_ui("bag_page.build_material_controls.l_text")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(l, &"caption")
		l.add_theme_color_override("font_color", UI.MUTED)
		washi_body.add_child(l)
		_set_seal(GameText.shop_bag_ui("bag_page.build_material_controls"), false, CopyCatalog.BAG["mithril_no_shop"], Callable())
	else:
		_set_seal(GameText.shop_bag_ui("bag_page.build_material_controls_2"), true, GameText.shop_bag_ui("bag_page.build_material_controls_3"), func():
			sound_requested.emit("paper")
			forge_requested.emit("smelt"))
		if qty > 0 and unit_sell > 0:
			quick_sell_btn.visible = true
			var sell_n := mini(5, qty)
			var armed := (_sell_armed_key == String(slot.key))
			quick_sell_btn.text = GameText.shop_bag_ui("bag_page.build_material_controls.quick_sell_btn_text") % sell_n if armed else (GameText.shop_bag_ui("bag_page.build_material_controls.quick_sell_btn_text_2") % [sell_n, sell_n * unit_sell])
			ForgeButtons.style_quiet_salvage(quick_sell_btn, armed)


func _build_inscription_controls(slot: Dictionary) -> void:
	var uid := int(slot.uid)
	var cur_owner := String(slot.get("owner", ""))
	var owner_locked := bool(slot.get("owner_locked", false))

	var lbl := Label.new()
	lbl.text = GameText.shop_bag_ui("bag_page.build_inscription_controls.lbl_text")
	Typography.apply(lbl, &"caption")
	lbl.add_theme_color_override("font_color", UI.MUTED)
	washi_body.add_child(lbl)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for t_raw in _bag.get("targets", []):
		var t: Dictionary = t_raw
		var tid := String(t.id)
		var is_mine := (tid == cur_owner)
		var t_locked := bool(t.get("locked", false))
		var slip := Button.new()
		slip.text = "%s%s" % [String(t.name), GameText.shop_bag_ui("bag_page.build_inscription_controls.slip_text") if is_mine else (GameText.shop_bag_ui("bag_page.build_item_controls.slip_text") if t_locked else "")]
		slip.disabled = t_locked or (owner_locked and not is_mine)
		ForgeButtons.style_hero_slip(slip, is_mine, slip.disabled)
		slip.pressed.connect(func():
			if is_mine:
				sound_requested.emit("wood")
				bag_action_requested.emit("forge_equip_inscription", "%d@" % uid)
			else:
				sound_requested.emit("blade_ring")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_keepsake_controls_3"))
				bag_action_requested.emit("forge_equip_inscription", "%d@%s" % [uid, tid]))
		flow.add_child(slip)
	washi_body.add_child(flow)

	_set_seal(GameText.shop_bag_ui("bag_page.build_inscription_controls"), true, CopyCatalog.BAG["inscription_usage_note"], func():
		sound_requested.emit("paper")
		forge_requested.emit("inscriptions"))


func _build_oil_controls(slot: Dictionary) -> void:
	var oid := String(slot.id)
	var lbl := Label.new()
	lbl.text = GameText.shop_bag_ui("bag_page.build_oil_controls.lbl_text")
	Typography.apply(lbl, &"caption")
	lbl.add_theme_color_override("font_color", UI.MUTED)
	washi_body.add_child(lbl)

	var team_row := HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	var team_oils: Array = _bag.get("team_oils", [])
	var apply_offers: Array = slot.get("apply_actions", [])
	for t in Data.EXPEDITION_TEAMS:
		var to: Dictionary = team_oils[t] if t < team_oils.size() else {}
		var a_offer: Dictionary = apply_offers[t] if t < apply_offers.size() else {"ok": false, "reason": ""}
		var active_name := String(to.get("name", ""))
		var charges := int(to.get("charges", 0))
		var has_oil := (not active_name.is_empty()) and charges > 0

		var tbtn := Button.new()
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 48)
		tbtn.disabled = not bool(a_offer.get("ok", false))
		ForgeButtons.style_team_banner_tile(tbtn, t, has_oil)
		var tidx := t
		tbtn.pressed.connect(func():
			sound_requested.emit("paper")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_oil_controls"))
			bag_action_requested.emit("forge_apply_oil", "%s@%d" % [oid, tidx]))

		var tr := HBoxContainer.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 8
		tr.offset_right = -8
		tr.offset_top = 4
		tr.offset_bottom = -4
		tr.add_theme_constant_override("separation", 6)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tbtn.add_child(tr)

		tr.add_child(UI.texture_rect(MapChrome.team_banner_texture(t, true), 22))

		var tc := VBoxContainer.new()
		tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var th := Label.new()
		th.text = String(to.get("label", Glossary.team_name(t)))
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(th, &"heading")
		th.add_theme_font_size_override("font_size", 12)
		th.add_theme_color_override("font_color", UI.INK)
		tc.add_child(th)
		var ts := Label.new()
		ts.text = (GameText.shop_bag_ui("bag_page.build_oil_controls.ts_text") % [active_name.left(2), charges]) if has_oil else GameText.shop_bag_ui("bag_page.build_oil_controls.ts_text_2")
		ts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(ts, &"caption")
		ts.add_theme_font_size_override("font_size", 11)
		ts.add_theme_color_override("font_color", UI.GREEN if has_oil else UI.MUTED)
		tc.add_child(ts)
		tr.add_child(tc)
		team_row.add_child(tbtn)
	washi_body.add_child(team_row)

	_set_seal(GameText.shop_bag_ui("bag_page.build_oil_controls_2"), true, CopyCatalog.BAG["oil_refill_tip"], func():
		sound_requested.emit("paper")
		forge_requested.emit("oils"))


func _on_quick_sell_pressed() -> void:
	var slot := _find_selected()
	if slot.is_empty():
		return
	var skey := String(slot.key)
	if _sell_armed_key == skey:
		_sell_armed_key = ""
		_sell_timer = 0.0
		set_process(false)
		sound_requested.emit("seal")
		stamp_fx.trigger(GameText.shop_bag_ui("shop_page.fill_sell_counter_7"))
		var kind := String(slot.kind)
		if kind == "item":
			bag_action_requested.emit("shop_sell_item", "%s@1" % String(slot.id))
		elif kind == "material":
			var sell_n := mini(5, int(slot.qty))
			bag_action_requested.emit("shop_sell_material", "%s@%d" % [String(slot.id), sell_n])
		elif kind == "inscription":
			bag_action_requested.emit("shop_sell_inscription", str(int(slot.uid)))
	else:
		_sell_armed_key = skey
		_sell_timer = 2.6
		set_process(true)
		sound_requested.emit("abacus_clack")
		_rebuild_detail()


func _set_seal(label: String, enabled: bool, note: String, cb: Callable) -> void:
	primary_seal_btn.text = label
	primary_seal_btn.disabled = not enabled
	_primary_cb = cb if enabled else Callable()
	ledge_note.text = note
	ledge_note.visible = not note.is_empty()


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 1)
	r.color = Color(0.56, 0.45, 0.31, 0.24)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func snapshot_domains() -> Array[String]:
	return ["common", "roster", "bag", "neighbors"]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	render(snapshot)
