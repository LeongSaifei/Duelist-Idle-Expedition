extends Control
## 行囊（俯视旅人案几与敞开桐木百宝箱 · 1120 × 700 固定无顶栏画布）。
## 全幅实木案面实时联动营地昼夜窗光、雨雪窗影与案角黄铜旅灯；
## 左侧为敞开的桐木榫卯百宝箱（箱缘 7 枚嵌入式木刻隔层签 + 滑轨切层 + 6 列锦缎多宝格）；
## 右侧为实木案头操作台：微型床之间木架 / 三股丝绦挂扣 + 染布鉴物绒垫（黄铜锁扣 / 竹筹 / 直接点物触发仪式）
## + 极简翻角手抄折笺（正面 2~3 行，右下翘角翻背看详注）+ 案角四器（朱砂圆印 / 外域木札 / 拴绳钱囊 / 万屋铜铃）。
## 支持物理拿起拖拽（拖向床之间、丝绦、绒垫、钱囊或目标木牌）与单击/快捷键无障碍双轨操作。

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const UIMotion = preload("res://scripts/views/shared/ui_motion.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const CraftButtons = preload("res://scripts/views/camp/camp_craft_buttons.gd")
const ForgeButtons = preload("res://scripts/views/forge/forge_craft_buttons.gd")
const BagDeskChrome = preload("res://scripts/views/shop_bag/bag_desk_chrome.gd")
const BagSceneDioramas = preload("res://scripts/views/shop_bag/bag_scene_dioramas.gd")

const WALNUT_TEX: Texture2D = preload("res://assets/ui/textures/walnut_grain.png")
const DESK_SHADER: Shader = preload("res://assets/bag/shaders/bag_desk.gdshader")
const DRAG_THRESHOLD_PX := 7.0

signal bag_action_requested(action: String, payload: String)
signal shop_requested(tab: String)
signal forge_requested(station: String)
signal expedition_requested()
signal camp_lobby_requested()
signal neighbor_visit_requested(npc_id: String)
signal item_codex_requested(item_id: String)
signal sound_requested(kind: String)

var motion_enabled := true
var active_category := "all"
var selected_key := ""
var _selected_hero_id := ""
var _selected_npc_id := ""
var _use_batch := 1
var _sell_armed_key := ""
var _sell_armed_qty := 0
var _sell_armed_unit := 0
var _sell_timer := 0.0
var _primary_cb: Callable = Callable()
var _live_weather_cat := "sunny"
var _live_weather_title := GameText.shop_bag_ui("bag_page.live_weather_title")

# Live camp environment state driving the desk GPU lighting shader
var _daylight := Vector3(0.05, 0.08, 0.16)
var _season := 0
var _rain_rate := 0.0
var _snow_rate := 0.0
var _shader_time := 0.0

var _snapshot: Dictionary = {}
var _bag: Dictionary = {}
var _filtered_slots: Array[Dictionary] = []

# Public / contract-visible nodes
var desk_backdrop: TextureRect
var desk_mat: ShaderMaterial
var cat_buttons: Dictionary = {}
var chest_body: PanelContainer
var grid_host: VBoxContainer
var grid_container: GridContainer
var empty_box: VBoxContainer
var empty_lbl: Label
var empty_go: Button
var curio_display_bar: BagSceneDioramas.TokonomaAlcoveStage
var curio_bonus_lbl: Label
var keepsake_equip_bar: BagSceneDioramas.KeepsakeObiStage
var keepsake_bonus_lbl: Label
var ambient_strip: BagSceneDioramas.DeskStillLifeStage
var lamp_prop: BagDeskChrome.TravelerLampProp
var appraisal_mat: BagDeskChrome.AppraisalMatProp
var lock_item_btn: BagDeskChrome.BrassLockClasp
var codex_jump_btn: Button
var batch_bar: HBoxContainer
var flip_slip: BagDeskChrome.FlipWashiSlip
var washi_body: VBoxContainer
var washi_back: VBoxContainer
var primary_seal_btn: BagDeskChrome.MiniHankoSealButton
var context_pass_btn: BagDeskChrome.WoodPassToken
var quick_sell_btn: BagDeskChrome.DrawstringPouchProp
var shop_bell_btn: BagDeskChrome.ShopBellProp
var light_veil: Control
var stamp_fx: ShopCraftChrome.HankoStampFx
var ritual_fx: BagDeskChrome.BagRitualFx
var drag_ghost: BagDeskChrome.BagDragGhost

# Tactile drag-and-drop state
var _press_slot: Dictionary = {}
var _press_cell: ShopCraftChrome.PaulowniaCubbyCell = null
var _press_origin := Vector2.ZERO
var _dragging := false
var _drag_slot: Dictionary = {}
var _drag_out_kind := "" # "curio" | "keepsake" | ""
var _drag_out_id := ""
var _drag_drop_targets: Array[Dictionary] = [] # [{node, callback}]
var _veil_clock := MotionGuard.RedrawClock.new()
var _curio_resonance_pairs: Array[Vector2i] = []


func _ready() -> void:
	clip_contents = true
	_build_ui()
	MotionGuard.bind(self, _sync_motion_process)
	_sync_motion_process()


func _sync_motion_process() -> void:
	var need_shader := motion_enabled and MotionGuard.visible(self)
	var need_timer := _sell_timer > 0.0
	set_process(need_shader or need_timer)
	_push_shader_uniforms()


func _build_ui() -> void:
	# ── 0. Full-bleed Top-Down Traveler's Wooden Desk Backdrop (GPU Lighting Shader) ──
	desk_backdrop = TextureRect.new()
	desk_backdrop.name = "DeskBackdrop"
	desk_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk_backdrop.texture = WALNUT_TEX
	desk_backdrop.stretch_mode = TextureRect.STRETCH_TILE
	desk_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk_mat = ShaderMaterial.new()
	desk_mat.shader = DESK_SHADER
	desk_backdrop.material = desk_mat
	add_child(desk_backdrop)

	# ── 1. Main Two-Column Tabletop Composition (1120 × 700, zero top dashboard bar!) ──
	var outer := MarginContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 20)
	outer.add_theme_constant_override("margin_right", 20)
	outer.add_theme_constant_override("margin_top", 14)
	outer.add_theme_constant_override("margin_bottom", 16)
	add_child(outer)

	var desk_split := HBoxContainer.new()
	desk_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desk_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desk_split.add_theme_constant_override("separation", 20)
	outer.add_child(desk_split)

	# ── LEFT COLUMN: Open Mortise-and-Tenon Paulownia Travel Chest (~630px) ───────────
	var chest_col := VBoxContainer.new()
	chest_col.name = "PaulowniaChest"
	chest_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chest_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chest_col.add_theme_constant_override("separation", 0)
	desk_split.add_child(chest_col)

	# Carved Wooden Drawer Divider Tabs tucked directly into the chest's top lip
	var tab_margin := MarginContainer.new()
	tab_margin.add_theme_constant_override("margin_left", 14)
	tab_margin.add_theme_constant_override("margin_right", 14)
	chest_col.add_child(tab_margin)

	var cat_row := HBoxContainer.new()
	cat_row.name = "CategoryBar"
	cat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_row.add_theme_constant_override("separation", 4)
	for cat_id: String in BagShop.CATEGORY_ORDER:
		var btn := BagDeskChrome.ChestDrawerTab.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.set_copy(btn, String(BagShop.CATEGORY_LABELS[cat_id]))
		btn.is_active = (cat_id == active_category)
		btn.motion_enabled = motion_enabled
		var cid := cat_id
		btn.pressed.connect(func(): _select_category(cid))
		cat_buttons[cat_id] = btn
		cat_row.add_child(btn)
	tab_margin.add_child(cat_row)

	# Open Paulownia Chest Interior Body (thick carved cedar rim + antique brass clasps)
	chest_body = PanelContainer.new()
	chest_body.name = "ChestInterior"
	chest_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chest_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chest_body.mouse_filter = Control.MOUSE_FILTER_PASS
	var chest_sb := UI.flat_box({
		"bg_color": Color("1e140d"),
		"shadow_color": Color(0.03, 0.015, 0.01, 0.56),
		"shadow_size": 12,
		"shadow_offset": Vector2(0, 5),
		"content_margin_left": 14,
		"content_margin_right": 14,
		"content_margin_top": 14,
		"content_margin_bottom": 16,
	})
	chest_body.add_theme_stylebox_override("panel", chest_sb)
	chest_body.draw.connect(_draw_chest_rim)
	chest_body.gui_input.connect(_on_chest_wood_input)
	chest_col.add_child(chest_body)

	var scroll := ScrollContainer.new()
	scroll.name = "ChestScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	chest_body.add_child(scroll)

	grid_host = VBoxContainer.new()
	grid_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_host.add_theme_constant_override("separation", 10)
	scroll.add_child(grid_host)

	grid_container = GridContainer.new()
	grid_container.name = "CubbyGrid"
	grid_container.columns = 6
	grid_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_container.add_theme_constant_override("h_separation", 8)
	grid_container.add_theme_constant_override("v_separation", 8)
	grid_host.add_child(grid_container)

	empty_box = VBoxContainer.new()
	empty_box.visible = false
	empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	empty_box.add_theme_constant_override("separation", 10)
	var empty_spacer := Control.new()
	empty_spacer.custom_minimum_size = Vector2(0, 68)
	empty_box.add_child(empty_spacer)
	empty_lbl = Label.new()
	UI.set_copy(empty_lbl, CopyCatalog.BAG["empty_generic"])
	empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_lbl.add_theme_constant_override("line_spacing", 4)
	Typography.apply(empty_lbl, &"body")
	empty_lbl.add_theme_color_override("font_color", Color("ccbca2"))
	empty_box.add_child(empty_lbl)
	empty_go = Button.new()
	UI.set_copy(empty_go, GameText.shop_bag_ui("bag_page.build_ui.empty_go_text"))
	empty_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	CraftButtons.style_wood_redirect(empty_go)
	empty_go.pressed.connect(func():
		sound_requested.emit("lucky_bell")
		shop_requested.emit("daily"))
	empty_box.add_child(empty_go)
	grid_host.add_child(empty_box)

	# ── RIGHT COLUMN: Living Physical Appraisal Desk (442px, real diorama stages!) ──
	var right_col := VBoxContainer.new()
	right_col.name = "AppraisalDesk"
	right_col.custom_minimum_size = Vector2(442, 0)
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	desk_split.add_child(right_col)

	# 1. Top Desk Row: Miniature Physical Dioramas (Tokonoma Alcove / Woven Obi / Still Life) + Brass Lamp
	var top_desk_row := HBoxContainer.new()
	top_desk_row.add_theme_constant_override("separation", 8)
	right_col.add_child(top_desk_row)

	var shelf_host := VBoxContainer.new()
	shelf_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_desk_row.add_child(shelf_host)

	_build_tokonoma_rack(shelf_host)
	_build_keepsake_silk_rack(shelf_host)
	_build_ambient_desk_strip(shelf_host)

	lamp_prop = BagDeskChrome.TravelerLampProp.new()
	lamp_prop.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	lamp_prop.motion_enabled = motion_enabled
	lamp_prop.lamp_level_changed.connect(func(_lv: int, _pwr: float):
		sound_requested.emit("lamp_wick")
		_push_shader_uniforms())
	top_desk_row.add_child(lamp_prop)

	# 2. Unfolded Silk Fukusa Appraisal Mat with Mounted Brass Lock Clasp & Side Bamboo Tallies
	var mat_wrap := Control.new()
	mat_wrap.custom_minimum_size = Vector2(0, 144)
	mat_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_child(mat_wrap)

	appraisal_mat = BagDeskChrome.AppraisalMatProp.new()
	appraisal_mat.set_anchors_preset(Control.PRESET_FULL_RECT)
	appraisal_mat.empty_hint = GameText.shop_bag_ui("bag_page.desk.mat_empty_hint")
	appraisal_mat.drop_hint = GameText.shop_bag_ui("bag_page.desk.mat_drop_hint")
	appraisal_mat.motion_enabled = motion_enabled
	appraisal_mat.artifact_activated.connect(_on_mat_artifact_activated)
	mat_wrap.add_child(appraisal_mat)

	lock_item_btn = BagDeskChrome.BrassLockClasp.new()
	lock_item_btn.visible = false
	lock_item_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	lock_item_btn.offset_left = -52
	lock_item_btn.offset_right = -14
	lock_item_btn.offset_top = 26
	lock_item_btn.offset_bottom = 62
	lock_item_btn.motion_enabled = motion_enabled
	lock_item_btn.pressed.connect(func():
		var cur_slot := _find_selected()
		if not cur_slot.is_empty() and String(cur_slot.get("kind", "")) == "item":
			sound_requested.emit("brass_latch")
			bag_action_requested.emit("bag_toggle_lock", String(cur_slot.id)))
	mat_wrap.add_child(lock_item_btn)

	codex_jump_btn = BagDeskChrome.build_codex_jump_button(func():
		var cur_slot := _find_selected()
		if not cur_slot.is_empty():
			sound_requested.emit("paper")
			item_codex_requested.emit(String(cur_slot.get("icon_id", cur_slot.get("id", "")))))
	mat_wrap.add_child(codex_jump_btn)

	batch_bar = HBoxContainer.new()
	batch_bar.name = "BambooBatchBar"
	batch_bar.visible = false
	batch_bar.add_theme_constant_override("separation", 5)
	batch_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	batch_bar.offset_left = -104
	batch_bar.offset_right = -16
	batch_bar.offset_top = -34
	batch_bar.offset_bottom = -8
	batch_bar.alignment = BoxContainer.ALIGNMENT_END
	mat_wrap.add_child(batch_bar)

	# 3. Minimalist Hand-Copied Flip-Corner Washi Slip (front: 2~3 concise lines, back: full provenance)
	flip_slip = BagDeskChrome.FlipWashiSlip.new()
	flip_slip.flip_label_back = GameText.shop_bag_ui("bag_page.desk.slip_flip_back")
	flip_slip.flip_label_front = GameText.shop_bag_ui("bag_page.desk.slip_flip_front")
	flip_slip.motion_enabled = motion_enabled
	flip_slip.flipped_changed.connect(func(_is_back: bool):
		sound_requested.emit("page_flip"))
	washi_body = flip_slip.front_body
	washi_back = flip_slip.back_body
	right_col.add_child(flip_slip)

	# 4. Bottom Desk Prop Row (Hanko Seal + On-demand Wooden Pass + Drawstring Coin Pouch + Shop Bell)
	var prop_row := HBoxContainer.new()
	prop_row.name = "DeskPropRow"
	prop_row.custom_minimum_size = Vector2(0, 54)
	prop_row.add_theme_constant_override("separation", 8)
	prop_row.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_child(prop_row)

	primary_seal_btn = BagDeskChrome.MiniHankoSealButton.new()
	primary_seal_btn.motion_enabled = motion_enabled
	primary_seal_btn.pressed.connect(func():
		if _primary_cb.is_valid():
			_primary_cb.call())
	prop_row.add_child(primary_seal_btn)

	context_pass_btn = BagDeskChrome.WoodPassToken.new()
	context_pass_btn.visible = false
	context_pass_btn.motion_enabled = motion_enabled
	prop_row.add_child(context_pass_btn)

	var prop_spacer := Control.new()
	prop_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prop_row.add_child(prop_spacer)

	quick_sell_btn = BagDeskChrome.DrawstringPouchProp.new()
	quick_sell_btn.visible = false
	quick_sell_btn.idle_label = GameText.shop_bag_ui("bag_page.desk.pouch_idle")
	quick_sell_btn.drop_hint = GameText.shop_bag_ui("bag_page.desk.pouch_drop_hint")
	quick_sell_btn.motion_enabled = motion_enabled
	quick_sell_btn.pressed.connect(_on_quick_sell_pressed)
	prop_row.add_child(quick_sell_btn)

	shop_bell_btn = BagDeskChrome.ShopBellProp.new()
	shop_bell_btn.tag_text = GameText.shop_bag_ui("bag_page.desk.shop_bell_tag")
	shop_bell_btn.motion_enabled = motion_enabled
	shop_bell_btn.pressed.connect(func():
		shop_bell_btn.ring()
		sound_requested.emit("lucky_bell")
		shop_requested.emit("daily"))
	prop_row.add_child(shop_bell_btn)

	# ── 5. Full-Page Top Overlays: Atmospheric Light Veil + Ritual Particles + Hanko Stamp + Drag Ghost ──
	light_veil = Control.new()
	light_veil.name = "DeskLightVeil"
	light_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	light_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light_veil.draw.connect(_draw_light_veil)
	add_child(light_veil)

	ritual_fx = BagDeskChrome.BagRitualFx.new()
	ritual_fx.motion_enabled = motion_enabled
	add_child(ritual_fx)

	stamp_fx = ShopCraftChrome.HankoStampFx.new()
	stamp_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	stamp_fx.motion_enabled = motion_enabled
	mat_wrap.add_child(stamp_fx)

	drag_ghost = BagDeskChrome.BagDragGhost.new()
	add_child(drag_ghost)


func _build_tokonoma_rack(parent: Control) -> void:
	curio_display_bar = BagSceneDioramas.TokonomaAlcoveStage.new()
	curio_display_bar.title_text = GameText.shop_bag_ui("bag_page.build_ui.cdb_h_text")
	curio_display_bar.drop_hint = GameText.shop_bag_ui("bag_page.desk.tokonoma_drop_hint")
	curio_display_bar.again_remove_hint = GameText.shop_bag_ui("bag_page.desk.tokonoma_again_remove")
	curio_display_bar.season_tag = GameText.shop_bag_ui("bag_page.desk.season_in_tag")
	curio_display_bar.motion_enabled = motion_enabled
	curio_bonus_lbl = curio_display_bar.curio_bonus_lbl
	curio_display_bar.curio_focused.connect(func(cid: String):
		sound_requested.emit("porcelain_tap")
		select_item_by_id(cid, "curios"))
	curio_display_bar.curio_remove_requested.connect(func(cid: String):
		sound_requested.emit("wood")
		stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_24"))
		bag_action_requested.emit("bag_display_curio", cid))
	curio_display_bar.curio_place_requested.connect(func(slot_idx: int):
		var cur_sel := _find_selected()
		if not cur_sel.is_empty() and String(cur_sel.get("category", "")) == "curios" and not bool(cur_sel.get("displayed", false)):
			sound_requested.emit("porcelain_tap")
			ritual_fx.play_ritual("curio", _to_local(curio_display_bar.slot_global_center(slot_idx)))
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_28"))
			bag_action_requested.emit("bag_display_curio", String(cur_sel.id)))
	curio_display_bar.curio_hovered.connect(func(gpos: Vector2):
		if ritual_fx != null:
			ritual_fx.play_ritual("sparkle", _to_local(gpos)))
	curio_display_bar.curio_drag_out_started.connect(func(cid: String, tex: Texture2D, gpos: Vector2):
		_begin_diorama_drag_out("curio", cid, tex, gpos))
	parent.add_child(curio_display_bar)


func _build_keepsake_silk_rack(parent: Control) -> void:
	keepsake_equip_bar = BagSceneDioramas.KeepsakeObiStage.new()
	keepsake_equip_bar.title_text = GameText.shop_bag_ui("bag_page.build_ui.ksb_h_text")
	keepsake_equip_bar.drop_hint = GameText.shop_bag_ui("bag_page.desk.keepsake_drop_hint")
	keepsake_equip_bar.again_remove_hint = GameText.shop_bag_ui("bag_page.desk.keepsake_again_remove")
	keepsake_equip_bar.motion_enabled = motion_enabled
	keepsake_bonus_lbl = keepsake_equip_bar.keepsake_bonus_lbl
	keepsake_equip_bar.keepsake_focused.connect(func(kid: String):
		sound_requested.emit("silk_rustle")
		selected_key = "keepsake:" + kid
		_sell_armed_key = ""
		if flip_slip != null:
			flip_slip.reset_to_front()
		_rebuild_grid()
		_rebuild_detail())
	keepsake_equip_bar.keepsake_remove_requested.connect(func(kid: String):
		sound_requested.emit("silk_rustle")
		stamp_fx.trigger(GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar"))
		bag_action_requested.emit("bag_equip_keepsake", kid))
	keepsake_equip_bar.keepsake_equip_requested.connect(func(slot_idx: int):
		var cur_sel := _find_selected()
		if not cur_sel.is_empty() and String(cur_sel.get("kind", "")) == "keepsake" and not bool(cur_sel.get("equipped", false)):
			sound_requested.emit("silk_rustle")
			ritual_fx.play_ritual("keepsake", _to_local(keepsake_equip_bar.slot_global_center(slot_idx)))
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_keepsake_controls_3"))
			bag_action_requested.emit("bag_equip_keepsake", String(cur_sel.id)))
	keepsake_equip_bar.keepsake_drag_out_started.connect(func(kid: String, tex: Texture2D, gpos: Vector2):
		_begin_diorama_drag_out("keepsake", kid, tex, gpos))
	parent.add_child(keepsake_equip_bar)


func _build_ambient_desk_strip(parent: Control) -> void:
	ambient_strip = BagSceneDioramas.DeskStillLifeStage.new()
	ambient_strip.title_text = GameText.shop_bag_ui("bag_page.desk.still_life_title")
	ambient_strip.quiet_text = GameText.shop_bag_ui("bag_page.desk.still_life_quiet")
	ambient_strip.motion_enabled = motion_enabled
	parent.add_child(ambient_strip)


func _draw_chest_rim() -> void:
	BagDeskChrome.draw_chest_rim(chest_body, not empty_box.visible)


func _draw_light_veil() -> void:
	BagDeskChrome.draw_light_veil(light_veil, _daylight, _rain_rate, _snow_rate, lamp_prop.current_power() if lamp_prop != null else 1.0, _shader_time, motion_enabled)


func _on_chest_wood_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not _dragging:
			# Subtle easter egg: tapping empty paulownia wood interior gives a hollow wood knock
			sound_requested.emit("wood")
			if ritual_fx != null:
				ritual_fx.play_ritual("sparkle", get_local_mouse_position())


func _desk_dioramas() -> Array:
	var list: Array = []
	for d in [curio_display_bar, keepsake_equip_bar, ambient_strip]:
		if d != null:
			list.append(d)
	return list


func _desk_env_dict() -> Dictionary:
	return {
		"season": _season,
		"daylight": _daylight,
		"rain_rate": _rain_rate,
		"snow_rate": _snow_rate,
		"lamp_power": lamp_prop.current_power() if lamp_prop != null else 1.0,
	}


func _motion_widgets() -> Array:
	var list: Array = []
	for btn in cat_buttons.values():
		if btn != null:
			list.append(btn)
	for w in [lamp_prop, curio_display_bar, keepsake_equip_bar, ambient_strip, appraisal_mat, lock_item_btn, flip_slip, primary_seal_btn, context_pass_btn, quick_sell_btn, shop_bell_btn, stamp_fx, ritual_fx]:
		if w != null:
			list.append(w)
	return list


func _push_shader_uniforms() -> void:
	var env := _desk_env_dict()
	if desk_mat != null:
		desk_mat.set_shader_parameter("time_sec", _shader_time)
		desk_mat.set_shader_parameter("dusk_weight", clampf(_daylight.y, 0.0, 1.0))
		desk_mat.set_shader_parameter("night_weight", clampf(_daylight.z, 0.0, 1.0))
		desk_mat.set_shader_parameter("rain_weight", clampf(_rain_rate, 0.0, 1.0))
		desk_mat.set_shader_parameter("snow_weight", clampf(_snow_rate, 0.0, 1.0))
		desk_mat.set_shader_parameter("season_idx", float(_season))
		desk_mat.set_shader_parameter("motion_enabled", 1.0 if motion_enabled else 0.0)
		desk_mat.set_shader_parameter("lamp_power", float(env.lamp_power))
	for d in _desk_dioramas():
		d.apply_desk_env(env)
	if light_veil != null:
		light_veil.queue_redraw()


func render(snapshot: Dictionary) -> void:
	present(snapshot)


func present(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_bag = snapshot.get("bag", {})
	_refresh_categories()
	_rebuild_grid()
	_rebuild_detail()
	_refresh_ambient_desk_strip()
	if _dragging:
		_update_drag_highlights(get_local_mouse_position())


func reset_session() -> void:
	_cancel_drag()
	UIMotion.kill_tween(self, &"bag_drawer_slide")
	UIMotion.kill_tween(self, &"bag_sand_flip")
	active_category = "all"
	selected_key = ""
	_selected_hero_id = ""
	_selected_npc_id = ""
	_use_batch = 1
	_sell_armed_key = ""
	_sell_armed_qty = 0
	_sell_armed_unit = 0
	_sell_timer = 0.0
	if flip_slip != null:
		flip_slip.reset_to_front()
	_sync_motion_process()


func finish_session_reset(snapshot: Dictionary) -> void:
	present(snapshot)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for w in _motion_widgets():
		w.motion_enabled = enabled
	_sync_motion_process()
	_rebuild_grid()


func apply_environment_context(env: Dictionary) -> void:
	if env.has("daylight") and env.daylight is Vector3:
		_daylight = env.daylight
	if env.has("season"):
		_season = int(env.season)
	if env.has("rain_rate"):
		_rain_rate = float(env.rain_rate)
	if env.has("snow_rate"):
		_snow_rate = float(env.snow_rate)
	_push_shader_uniforms()
	set_live_weather(String(env.get("weather_category", "sunny")), String(env.get("weather_label", "")))


func set_live_weather(weather_cat: String, weather_title := "") -> void:
	var category := weather_cat.strip_edges().to_lower()
	if category.is_empty():
		category = "sunny"
	var title := _live_weather_title if weather_title.is_empty() else weather_title
	if category == _live_weather_cat and title == _live_weather_title:
		return
	_live_weather_cat = category
	_live_weather_title = title
	_refresh_ambient_desk_strip()
	if is_visible_in_tree() and not _snapshot.is_empty():
		_rebuild_detail()


func select_item_by_id(item_id: String, category := "") -> void:
	var iid := item_id.strip_edges()
	if iid.is_empty():
		return
	var resolved := BagDeskChrome.resolve_slot_by_item_id(_bag.get("slots", []), iid, category)
	var target_cat := String(resolved.get("category", ""))
	var resolved_key := String(resolved.get("key", "item:" + iid))
	if target_cat.is_empty():
		var idef := BagShop.item_def(iid)
		target_cat = String(idef.get("category", "all")) if not idef.is_empty() else "all"
	if not BagShop.CATEGORY_ORDER.has(target_cat):
		target_cat = "all"
	active_category = target_cat
	selected_key = resolved_key
	_sell_armed_key = ""
	_use_batch = 1
	if flip_slip != null:
		flip_slip.reset_to_front()
	_refresh_categories()
	_rebuild_grid()
	_rebuild_detail()
	var slot := _find_selected()
	if not slot.is_empty() and bool(slot.get("unseen", false)):
		bag_action_requested.emit("bag_mark_seen", iid)


func handle_escape() -> bool:
	if _dragging or not _drag_out_kind.is_empty():
		_cancel_drag()
		return true
	if not _sell_armed_key.is_empty():
		_sell_armed_key = ""
		_sell_timer = 0.0
		_sync_motion_process()
		_rebuild_detail()
		return true
	if flip_slip != null and flip_slip.is_back:
		flip_slip.toggle_flip()
		return true
	return false


func step_category(dir: int) -> void:
	var idx := BagShop.CATEGORY_ORDER.find(active_category)
	if idx < 0:
		idx = 0
	var nxt := posmod(idx + dir, BagShop.CATEGORY_ORDER.size())
	_select_category(String(BagShop.CATEGORY_ORDER[nxt]), dir)


func _select_category(cat_id: String, slide_dir := 0) -> void:
	if active_category == cat_id:
		return
	var prev_idx := BagShop.CATEGORY_ORDER.find(active_category)
	var next_idx := BagShop.CATEGORY_ORDER.find(cat_id)
	var dir := slide_dir if slide_dir != 0 else (1 if next_idx > prev_idx else -1)
	active_category = cat_id
	_sell_armed_key = ""
	_use_batch = 1
	if flip_slip != null:
		flip_slip.reset_to_front()
	sound_requested.emit("drawer_open")
	_refresh_categories()
	_rebuild_grid()
	_rebuild_detail()
	_refresh_ambient_desk_strip()
	_animate_drawer_slide(dir)


func _animate_drawer_slide(dir: int) -> void:
	if not motion_enabled or grid_container == null:
		return
	grid_container.position.x = float(dir) * 18.0
	grid_container.modulate.a = 0.72
	var tw := UIMotion.restart_tween(self, &"bag_drawer_slide").set_parallel(true)
	tw.tween_property(grid_container, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(grid_container, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if motion_enabled and MotionGuard.visible(self):
		_shader_time += delta
		if desk_mat != null:
			desk_mat.set_shader_parameter("time_sec", _shader_time)
		if light_veil != null and _veil_clock.step(delta):
			light_veil.queue_redraw()
	if _sell_timer > 0.0:
		_sell_timer -= delta
		if _sell_timer <= 0.0:
			_sell_armed_key = ""
			_sync_motion_process()
			_rebuild_detail()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _press_slot.is_empty() and not _dragging and _drag_out_kind.is_empty():
		return
	if event is InputEventMouseMotion:
		var mpos := get_local_mouse_position()
		if not _drag_out_kind.is_empty():
			drag_ghost.update_pos(mpos)
			return
		if not _dragging:
			if mpos.distance_to(_press_origin) >= DRAG_THRESHOLD_PX:
				_begin_drag(_press_slot, mpos)
		if _dragging:
			drag_ghost.update_pos(mpos)
			_update_drag_highlights(mpos)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if not _drag_out_kind.is_empty():
				_finish_diorama_drag_out(get_local_mouse_position())
				return
			if _dragging:
				_finish_drag(get_local_mouse_position())
			_press_slot = {}
			_press_cell = null


func _unhandled_input(event: InputEvent) -> void:
	PageContract.route_standalone_shortcut(self, event)


func _material_sound_for(slot: Dictionary) -> String:
	return BagDeskChrome.material_sound_for(slot)


func _is_drag_curio() -> bool:
	return String(_drag_slot.get("kind", "")) == "item" and (String(_drag_slot.get("category", "")) == "curios" or BagShop.is_curio_id(String(_drag_slot.get("id", ""))))


func _begin_drag(slot: Dictionary, local_pos: Vector2) -> void:
	_dragging = true
	_drag_slot = slot
	if _press_cell != null and is_instance_valid(_press_cell):
		_press_cell.is_lifted = true
		_press_cell.queue_redraw()
	# Focus the lifted item on the appraisal desk so contextual targets (slips/pouch/rack) appear immediately!
	var skey := String(slot.get("key", ""))
	if selected_key != skey:
		selected_key = skey
		_sell_armed_key = ""
		_use_batch = 1
		if flip_slip != null:
			flip_slip.reset_to_front()
		_rebuild_detail()
	var tex := UIIcons.texture_at(ItemIcons.id_for(String(slot.get("icon_id", "coin"))), 48)
	drag_ghost.start_drag(tex, local_pos)
	sound_requested.emit(_material_sound_for(slot))
	_refresh_curio_display_bar()
	_refresh_keepsake_equip_bar()
	_refresh_ambient_desk_strip()
	_update_drag_highlights(local_pos)


func _begin_diorama_drag_out(kind: String, item_id: String, tex: Texture2D, global_pos: Vector2) -> void:
	_drag_out_kind = kind
	_drag_out_id = item_id
	if kind == "curio" and curio_display_bar != null:
		curio_display_bar.set_lifted_id(item_id)
		sound_requested.emit("porcelain_tap")
	elif kind == "keepsake" and keepsake_equip_bar != null:
		keepsake_equip_bar.set_lifted_id(item_id)
		sound_requested.emit("silk_rustle")
	drag_ghost.start_drag(tex, _to_local(global_pos))


func _finish_diorama_drag_out(local_pos: Vector2) -> void:
	var kind := _drag_out_kind
	var iid := _drag_out_id
	var gp := get_global_transform() * local_pos
	_cancel_drag()
	if kind == "curio" and curio_display_bar != null and not curio_display_bar.get_global_rect().has_point(gp):
		sound_requested.emit("wood")
		stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_24"))
		bag_action_requested.emit("bag_display_curio", iid)
	elif kind == "keepsake" and keepsake_equip_bar != null and not keepsake_equip_bar.get_global_rect().has_point(gp):
		sound_requested.emit("silk_rustle")
		stamp_fx.trigger(GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar"))
		bag_action_requested.emit("bag_equip_keepsake", iid)


func _update_drag_highlights(local_pos: Vector2) -> void:
	var gp := get_global_transform() * local_pos
	var sellable := _quick_sell_quantity(_drag_slot) > 0
	var use_kind := String(_drag_slot.get("use_kind", ""))
	var target := String(_drag_slot.get("use_target", ""))
	var mat_can_use := String(_drag_slot.get("kind", "")) == "item" and target != "member" and target != "neighbor" and use_kind != "curio" and String(_drag_slot.get("use_blocked", "")).is_empty()
	if appraisal_mat != null:
		appraisal_mat.set_drop_highlight(mat_can_use and appraisal_mat.get_global_rect().has_point(gp))
	if quick_sell_btn != null:
		quick_sell_btn.set_drop_highlight(sellable and quick_sell_btn.visible and quick_sell_btn.get_global_rect().has_point(gp))
	if curio_display_bar != null and curio_display_bar.visible:
		curio_display_bar.set_drop_highlight(_is_drag_curio())
	if keepsake_equip_bar != null and keepsake_equip_bar.visible:
		keepsake_equip_bar.set_drop_highlight(String(_drag_slot.get("kind", "")) == "keepsake")


func _finish_drag(local_pos: Vector2) -> void:
	var slot := _drag_slot
	var gp := get_global_transform() * local_pos
	_cancel_drag()
	if slot.is_empty():
		return
	var iid := String(slot.get("id", ""))
	var kind := String(slot.get("kind", ""))

	# 1. Dropped onto Drawstring Coin Pouch -> arm or confirm quick consignment!
	if quick_sell_btn != null and quick_sell_btn.visible and quick_sell_btn.get_global_rect().has_point(gp):
		_on_quick_sell_pressed()
		return

	# 2. Curio or displayable trinket dropped onto Miniature Tokonoma Alcove -> display in Tokonoma!
	if kind == "item" and (String(slot.get("category", "")) == "curios" or BagShop.is_curio_id(iid)) and curio_display_bar != null and curio_display_bar.visible and curio_display_bar.get_global_rect().has_point(gp):
		if not bool(slot.get("displayed", false)):
			var disp_ids: Array = _bag.get("displayed_curios", [])
			var max_disp := int(_bag.get("curio_max_displayed", 3))
			if disp_ids.size() < max_disp:
				sound_requested.emit("porcelain_tap")
				ritual_fx.play_ritual("curio", _to_local(curio_display_bar.slot_global_center(disp_ids.size())))
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_28"))
				bag_action_requested.emit("bag_display_curio", iid)
		return

	# 3. Keepsake dropped onto Woven Obi Silk Cord -> tie & equip!
	if kind == "keepsake" and keepsake_equip_bar != null and keepsake_equip_bar.visible and keepsake_equip_bar.get_global_rect().has_point(gp):
		if not bool(slot.get("equipped", false)):
			var eq_ids: Array = _bag.get("equipped_keepsakes", [])
			var max_eq := int(_bag.get("keepsake_max_equipped", 3))
			if eq_ids.size() < max_eq:
				sound_requested.emit("silk_rustle")
				keepsake_equip_bar.impulse_slot(eq_ids.size(), 2.8)
				ritual_fx.play_ritual("keepsake", _to_local(keepsake_equip_bar.slot_global_center(eq_ids.size())))
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_keepsake_controls_3"))
				bag_action_requested.emit("bag_equip_keepsake", iid)
		return

	# 4. Dropped directly onto a contextual wooden target slip (hero / neighbor / team banner)!
	for dt: Dictionary in _drag_drop_targets:
		var node: Control = dt.node
		if is_instance_valid(node) and node.is_visible_in_tree() and node.get_global_rect().has_point(gp):
			var cb: Callable = dt.callback
			if cb.is_valid():
				cb.call()
			return

	# 5. Dropped onto Appraisal Cloth Mat -> trigger direct item ritual!
	if appraisal_mat != null and appraisal_mat.get_global_rect().has_point(gp):
		_on_mat_artifact_activated()


func _cancel_drag() -> void:
	_dragging = false
	_drag_slot = {}
	_drag_out_kind = ""
	_drag_out_id = ""
	if _press_cell != null and is_instance_valid(_press_cell):
		_press_cell.is_lifted = false
		_press_cell.queue_redraw()
	_press_cell = null
	_press_slot = {}
	if drag_ghost != null:
		drag_ghost.end_drag()
	if appraisal_mat != null:
		appraisal_mat.set_drop_highlight(false)
	if quick_sell_btn != null:
		quick_sell_btn.set_drop_highlight(false)
	for d in _desk_dioramas():
		d.set_drop_highlight(false)
		d.set_lifted_id("")
	_refresh_curio_display_bar()
	_refresh_keepsake_equip_bar()
	_refresh_ambient_desk_strip()


func _on_mat_artifact_activated() -> void:
	var slot := _find_selected()
	if slot.is_empty():
		return
	var target := String(slot.get("use_target", ""))
	# For single-step supplies, curios, and keepsakes, clicking/dropping onto the resting artifact directly runs the primary ritual!
	if target != "member" and target != "neighbor" and _primary_cb.is_valid() and not primary_seal_btn.disabled:
		_primary_cb.call()
	else:
		sound_requested.emit(_material_sound_for(slot))
		if ritual_fx != null and appraisal_mat != null:
			ritual_fx.play_ritual("sparkle", _to_local(appraisal_mat.artifact_center_global()))


func _to_local(global_pt: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * global_pt


func _play_item_ritual(use_kind: String) -> void:
	var origin := _to_local(appraisal_mat.artifact_center_global()) if appraisal_mat != null else Vector2(860, 260)
	match use_kind:
		"camp_harvest", "seasonal_brew":
			sound_requested.emit("sand_pour")
			ritual_fx.play_ritual("sand", origin)
			_animate_sandglass_flip()
		"weather_pray":
			sound_requested.emit("incense_ignite")
			ritual_fx.play_ritual("incense", origin)
		"open_wood", "open_mats", "seasonal_hearth":
			sound_requested.emit("wood")
			ritual_fx.play_ritual("wood", origin)
		"temper_forge":
			sound_requested.emit("sand_pour")
			ritual_fx.play_ritual("temper", origin)
		"charm_drum", "charm_fortune", "charm_edict":
			sound_requested.emit("seal")
			ritual_fx.play_ritual("drum", origin)
		"recruit_lobby":
			sound_requested.emit("page_flip")
			ritual_fx.play_ritual("sparkle", origin)
		"gift_npc":
			sound_requested.emit("silk_rustle")
			ritual_fx.play_ritual("sparkle", origin)
		_:
			sound_requested.emit("seal")
			ritual_fx.play_ritual("sparkle", origin)


func _animate_sandglass_flip() -> void:
	if not motion_enabled or appraisal_mat == null:
		return
	appraisal_mat.flip_angle = 0.0
	var tw := UIMotion.restart_tween(self, &"bag_sand_flip")
	tw.tween_method(func(a: float):
		if is_instance_valid(appraisal_mat):
			appraisal_mat.flip_angle = a
			appraisal_mat.queue_redraw(), 0.0, PI, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(appraisal_mat):
			appraisal_mat.flip_angle = 0.0
			appraisal_mat.queue_redraw())


func _refresh_categories() -> void:
	var unseen_by_cat := {}
	for s_raw in _bag.get("slots", []):
		if s_raw is Dictionary and bool(s_raw.get("unseen", false)) and int(s_raw.get("qty", 0)) > 0:
			unseen_by_cat[String(s_raw.get("category", ""))] = true
			unseen_by_cat["all"] = true
	for cat_id: String in cat_buttons:
		var btn: BagDeskChrome.ChestDrawerTab = cat_buttons[cat_id]
		btn.is_active = (cat_id == active_category)
		btn.has_unseen = bool(unseen_by_cat.get(cat_id, false)) and cat_id != "all"
		btn.queue_redraw()


func _refresh_ambient_desk_strip() -> void:
	if ambient_strip == null:
		return
	var show_ambient := (not curio_display_bar.visible) and (not keepsake_equip_bar.visible)
	ambient_strip.visible = show_ambient
	if not show_ambient:
		return
	var parts: Array[String] = []
	var charms: Dictionary = _bag.get("charms", {})
	ambient_strip.charms = charms
	ambient_strip.apply_desk_env(_desk_env_dict())
	var fw := int(charms.get("fortune_wins", 0))
	var ew := int(charms.get("edict_wins", 0))
	var dw := int(charms.get("drum_wins", 0))
	var tr := int(charms.get("temper_ready", 0))
	if fw > 0:
		parts.append(GameText.shop_bag_ui("bag_page.append_provenance_rows_14") % fw)
	if ew > 0:
		parts.append(GameText.shop_bag_ui("bag_page.append_provenance_rows_17") % ew)
	if dw > 0:
		parts.append(CopyFormat.meta(Glossary.item_name("war_drum_order"), "×%d" % dw))
	if tr > 0:
		parts.append(CopyFormat.meta(Glossary.item_name("temper_sand"), "×%d" % tr))
	var curio_sum: Array = _bag.get("curio_bonus_summary", [])
	if parts.is_empty() and not curio_sum.is_empty():
		parts.append(GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.curio_bonus_lbl_text_2") + String(curio_sum[0]))
	if parts.is_empty():
		var wp := _weather_pray_preview()
		ambient_strip.set_status_copy(String(wp.label))
	else:
		ambient_strip.set_status_copy(CopyFormat.join_meta(parts))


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
	_refresh_ambient_desk_strip()

	empty_box.visible = _filtered_slots.is_empty()
	grid_container.visible = not _filtered_slots.is_empty()
	if empty_lbl != null and empty_go != null:
		if active_category == "keepsakes":
			UI.set_copy(empty_lbl, CopyCatalog.BAG["empty_keepsakes_fmt"] % Glossary.bond_title(5))
			empty_go.visible = false
		else:
			UI.set_copy(empty_lbl, CopyCatalog.BAG["empty_generic"])
			empty_go.visible = true

	var partner_ids := _selected_curio_partner_ids()
	for s: Dictionary in _filtered_slots:
		var skey := String(s.key)
		var cell := ShopCraftChrome.PaulowniaCubbyCell.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.item_name = CopyFormat.split_meta(String(s.name), true, 1)[0]
		cell.icon_tex = UIIcons.texture_at(ItemIcons.id_for(String(s.get("icon_id", "coin"))), 48)
		cell.qty = int(s.get("qty", 0))
		cell.rarity = String(s.get("rarity", "common"))
		cell.owner_str = String(s.get("owner", ""))
		cell.is_locked = bool(s.get("locked", false))
		cell.is_unseen = bool(s.get("unseen", false))
		cell.is_selected = (skey == selected_key)
		cell.is_lifted = _dragging and (skey == String(_drag_slot.get("key", "")))
		cell.is_set_partner = (String(s.get("category", "")) == "curios") and partner_ids.has(String(s.get("id", "")))
		cell.motion_enabled = motion_enabled
		var slot_copy := s
		var was_unseen := bool(s.get("unseen", false))
		var item_iid := String(s.get("id", ""))
		cell.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and int(slot_copy.get("qty", 0)) > 0:
					_press_slot = slot_copy
					_press_cell = cell
					_press_origin = get_local_mouse_position())
		cell.pressed.connect(func():
			if was_unseen and String(slot_copy.get("kind", "")) == "item":
				bag_action_requested.emit("bag_mark_seen", item_iid)
			if selected_key != skey:
				selected_key = skey
				_sell_armed_key = ""
				_use_batch = 1
				if flip_slip != null:
					flip_slip.reset_to_front()
				sound_requested.emit(_material_sound_for(slot_copy))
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
	for child in washi_back.get_children():
		washi_back.remove_child(child)
		child.queue_free()
	for child in batch_bar.get_children():
		batch_bar.remove_child(child)
		child.queue_free()
	batch_bar.visible = false
	_drag_drop_targets.clear()
	_primary_cb = Callable()
	quick_sell_btn.visible = false
	context_pass_btn.visible = false
	if lock_item_btn != null:
		lock_item_btn.visible = false
	if codex_jump_btn != null:
		codex_jump_btn.visible = false

	var slot := _find_selected()
	if slot.is_empty():
		appraisal_mat.set_artifact(null, "common", "", "", GameText.shop_bag_ui("bag_page.build_ui.detail_title_text"), GameText.shop_bag_ui("bag_page.rebuild_detail.detail_meta_text"), false)
		flip_slip.has_back_content = false
		flip_slip.reset_to_front()
		var l := Label.new()
		UI.set_copy(l, GameText.shop_bag_ui("bag_page.rebuild_detail.l_text"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", 4)
		Typography.apply(l, &"body", 12)
		l.add_theme_color_override("font_color", UI.MUTED)
		washi_body.add_child(l)
		_set_seal(GameText.shop_bag_ui("bag_page.desk.shop_bell_tag"), true, func():
			shop_bell_btn.ring()
			sound_requested.emit("lucky_bell")
			shop_requested.emit("daily"), "cedar")
		return

	var rar := String(slot.get("rarity", "common"))
	var qty := int(slot.get("qty", 0))
	var kind := String(slot.get("kind", ""))
	if codex_jump_btn != null:
		codex_jump_btn.visible = kind in ["item", "material", "oil", "inscription"]
	if lock_item_btn != null and kind == "item" and qty > 0:
		var is_lk := bool(slot.get("locked", false))
		lock_item_btn.visible = true
		lock_item_btn.is_locked = is_lk
		UI.set_copy(lock_item_btn, GameText.shop_bag_ui("bag_page.rebuild_detail.lock_item_btn_text") if is_lk else GameText.shop_bag_ui("bag_page.build_ui.lock_item_btn_text"))

	var cat_label := String(BagShop.CATEGORY_LABELS.get(String(slot.get("category", "")), GameText.shop_bag_ui("bag_page.rebuild_detail.cat_label")))
	var stage_badge := (GameText.shop_bag_ui("bag_page.rebuild_detail.stage_badge") if bool(slot.get("equipped", false)) else GameText.shop_bag_ui("bag_page.rebuild_detail.stage_badge_2")) if kind == "keepsake" else (GameText.shop_bag_ui("bag_page.rebuild_detail_4") % ResourceText.compact_amount(qty))
	var mat_interactive := (kind == "item" and String(slot.get("use_target", "")) not in ["member", "neighbor"]) or kind == "keepsake"
	appraisal_mat.set_artifact(
		UIIcons.texture_at(ItemIcons.id_for(String(slot.get("icon_id", "coin"))), 68),
		rar,
		GameText.shop_bag_ui("bag_page.rebuild_detail_5") if kind == "keepsake" else ItemIcons.rarity_label(rar),
		stage_badge,
		String(slot.name),
		cat_label,
		mat_interactive,
		GameText.shop_bag_ui("bag_page.desk.mat_drop_hint") if mat_interactive else ""
	)

	# ── Front Face of Flip-Corner Washi Slip (strictly concise: 1-line desc + 1-line key status) ──
	var item_id := String(slot.get("id", ""))
	var desc := CopyCatalog.item_desc_for_rich_text(item_id, String(slot.get("desc", "")))
	if desc.contains("[[icon:"):
		var rich_desc := ResourceText.new()
		rich_desc.role = &"body"
		rich_desc.add_theme_color_override("default_color", UI.INK)
		washi_body.add_child(rich_desc)
		rich_desc.add_theme_font_size_override("normal_font_size", 12)
		rich_desc.set_description(desc)
	else:
		var desc_l := Label.new()
		UI.set_copy(desc_l, desc)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.add_theme_constant_override("line_spacing", 5)
		Typography.apply(desc_l, &"body", 12)
		desc_l.add_theme_color_override("font_color", UI.INK)
		washi_body.add_child(desc_l)

	# Single concise live-status highlight on front face (zero multi-row ERP table!)
	var front_status := _front_status_line(slot)
	if not front_status.is_empty():
		washi_body.add_child(_rule())
		if front_status.contains("[[icon:") or Typography.has_levels(front_status):
			washi_body.add_child(ResourceText.description_label(front_status, Color("7a4c1d")))
		else:
			var sl := Label.new()
			UI.set_copy(sl, front_status)
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.add_theme_constant_override("line_spacing", 4)
			Typography.apply(sl, &"caption", 11)
			sl.add_theme_color_override("font_color", Color("7a4c1d"))
			washi_body.add_child(sl)
	if String(slot.get("category", "")) == "curios":
		BagDeskChrome.append_curio_set_front_strip(washi_body, _curio_set_entries_for(item_id), GameText.shop_bag_ui("bag_page.curio_set.front_label"))

	# ── Back Face of Flip-Corner Washi Slip (provenance, appraisal value, sets, collection) ──
	_append_provenance_rows(slot)
	var effect_text := String(slot.get("effect_text", ""))
	if not effect_text.is_empty():
		_add_ledger_kv(washi_back, GameText.shop_bag_ui("bag_page.ledger.effect"), effect_text)
	flip_slip.has_back_content = washi_back.get_child_count() > 0
	flip_slip.queue_redraw()

	# ── Contextual Interactive Props (Bamboo tallies / Wooden Target Slips / Hanko Seal / Pass Token) ──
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

	# Sync appraisal fukusa direct-activation & accurate hover whisper with final seal availability!
	var can_direct := mat_interactive and _primary_cb.is_valid() and not primary_seal_btn.disabled
	appraisal_mat.can_activate = can_direct
	appraisal_mat.hover_action_hint = primary_seal_btn.text if can_direct else ""
	appraisal_mat.queue_redraw()
	_update_quick_sell(slot)


func _front_status_line(slot: Dictionary) -> String:
	var kind := String(slot.get("kind", ""))
	var cat := String(slot.get("category", ""))
	var camp_raw: Variant = _snapshot.get("camp", 1)
	var camp_lv := maxi(1, int((camp_raw as Dictionary).get("level", 1)) if camp_raw is Dictionary else int(camp_raw))
	var use_kind := String(slot.get("use_kind", ""))
	if kind == "keepsake":
		var is_eq := bool(slot.get("equipped", false))
		return "%s（%s）" % [String(slot.get("equip_text", "")), GameText.shop_bag_ui("bag_page.append_provenance_rows_3") if is_eq else GameText.shop_bag_ui("bag_page.append_provenance_rows_4")]
	if kind == "inscription":
		var eff := String(slot.get("effect_text", ""))
		var own_name := String(slot.get("owner_name", ""))
		return CopyFormat.meta(eff, (GameText.shop_bag_ui("bag_page.append_provenance_rows_35") % own_name) if not own_name.is_empty() else GameText.shop_bag_ui("bag_page.append_provenance_rows_36"))
	if kind == "oil":
		return String(slot.get("effect_text", ""))
	if use_kind == "camp_harvest":
		var est_g := Data.camp_gold(camp_lv) * 30
		var est_w := Data.camp_wood(camp_lv) * 30
		return GameText.shop_bag_ui("bag_page.append_provenance_rows_10", true) % [ResourceText.compact_amount(est_g), ResourceText.compact_amount(est_w)]
	if use_kind == "open_wood":
		return GameText.shop_bag_ui("bag_page.append_provenance_rows_12", true) % BagShop.wood_bundle_amount(camp_lv)
	if use_kind == "charm_fortune":
		var fw := int((_bag.get("charms", {}) as Dictionary).get("fortune_wins", 0))
		return (GameText.shop_bag_ui("bag_page.append_provenance_rows_14") % fw) if fw > 0 else ""
	if use_kind == "charm_edict":
		var ew := int((_bag.get("charms", {}) as Dictionary).get("edict_wins", 0))
		return (GameText.shop_bag_ui("bag_page.append_provenance_rows_17") % ew) if ew > 0 else ""
	if use_kind == "charm_drum":
		var dw := int((_bag.get("charms", {}) as Dictionary).get("drum_wins", 0))
		return (GameText.shop_bag_ui("bag_page.append_provenance_rows_20") % dw) if dw > 0 else ""
	if use_kind == "temper_forge":
		var tr := int((_bag.get("charms", {}) as Dictionary).get("temper_ready", 0))
		return (GameText.shop_bag_ui("bag_page.append_provenance_rows_22") % tr) if tr > 0 else GameText.shop_bag_ui("bag_page.append_provenance_rows_23")
	if use_kind == "weather_pray":
		var wp := _weather_pray_preview()
		return GameText.shop_bag_ui("bag_page.append_provenance_rows_25") % [String(wp.label), String(wp.yield_text)]
	if use_kind == "recruit_lobby":
		var open_n := (_snapshot.get("lobby", []) as Array).size()
		return (GameText.shop_bag_ui("bag_page.append_provenance_rows_27") % open_n) if open_n > 0 else GameText.shop_bag_ui("bag_page.append_provenance_rows_28")
	if cat == "curios" or cat == "trinkets":
		var dfx := String(slot.get("display_effect_text", ""))
		if not dfx.is_empty():
			var d_state := GameText.shop_bag_ui("bag_page.append_provenance_rows.d_state") if bool(slot.get("displayed", false)) else GameText.shop_bag_ui("bag_page.append_provenance_rows.d_state_2")
			return "%s（%s）" % [dfx, d_state]
	return ""


func _append_provenance_rows(slot: Dictionary) -> void:
	var kind := String(slot.get("kind", ""))
	var cat := String(slot.get("category", ""))
	if kind == "keepsake":
		var is_eq := bool(slot.get("equipped", false))
		_add_ledger_kv(washi_back, CopyCatalog.BAG["keepsake_giver_label"], CopyCatalog.BAG["keepsake_giver_fmt"] % [String(slot.get("npc_name", "")), String(slot.get("npc_title", ""))])
		_add_ledger_kv(washi_back, GameText.shop_bag_ui("bag_page.append_provenance_rows"), GameText.shop_bag_ui("bag_page.append_provenance_rows_2") % String(slot.get("passive_text", "")))
		_add_ledger_kv(washi_back, GameText.shop_bag_ui("bag_page.build_ui.ksb_h_text"), "%s（%s）" % [String(slot.get("equip_text", "")), GameText.shop_bag_ui("bag_page.append_provenance_rows_3") if is_eq else GameText.shop_bag_ui("bag_page.append_provenance_rows_4")])
		_add_ledger_kv(washi_back, GameText.shop_bag_ui("bag_page.append_provenance_rows_5"), GameText.shop_bag_ui("bag_page.append_provenance_rows_6"))
		return
	var prop: Dictionary = _bag.get("proprietor", {})
	var sell_bonus := int(prop.get("sell_bonus_pct", 0))
	var unit_sell := int(slot.get("sell_unit", 0))

	var source_txt := CopyFormat.meta(
		GameText.shop_bag_ui("bag_page.sources.shop_staples"),
		GameText.shop_bag_ui("bag_page.sources.shop_daily")
	)
	if kind == "material":
		if String(slot.id) == "metal":
			source_txt = CopyFormat.meta(
				GameText.shop_bag_ui("bag_page.sources.mithril_production"),
				GameText.shop_bag_ui("bag_page.sources.duel_rewards")
			)
		else:
			source_txt = CopyFormat.join_meta([
				GameText.shop_bag_ui("bag_page.sources.camp_production"),
				GameText.shop_bag_ui("bag_page.sources.expedition"),
				GameText.shop_bag_ui("bag_page.sources.smelting"),
			])
	elif kind == "inscription":
		source_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt_3")
	elif kind == "oil":
		source_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt_4")
	elif cat == "curios":
		source_txt = GameText.shop_bag_ui("bag_page.append_provenance_rows.source_txt_5")
	elif cat == "trinkets":
		var fname := String(slot.get("festival_name", ""))
		var gname := String(slot.get("giver_name", ""))
		if not fname.is_empty():
			source_txt = "%s节庆限定" % fname
		elif not gname.is_empty():
			source_txt = "%s日常赠予" % gname
		else:
			source_txt = "邻里互动惊喜偶得"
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

	_add_ledger_kv(washi_back, GameText.shop_bag_ui("bag_page.append_provenance_rows_8"), source_txt)
	_add_ledger_kv(washi_back, GameText.shop_bag_ui("bag_page.append_provenance_rows_5"), val_txt)

	if cat == "curios" or cat == "trinkets":
		BagDeskChrome.append_curio_set_back_blocks(washi_back, _curio_set_entries_for(String(slot.get("id", ""))), GameText.shop_bag_ui("bag_page.append_provenance_rows_30"), GameText.shop_bag_ui("bag_page.curio_set.effect_prefix"))
		if cat == "trinkets":
			_add_ledger_kv(washi_back, CopyCatalog.BAG["collection_progress_label"], "闲趣小物已藏 %d/%d" % [int(_bag.get("trinket_discovered", 0)), int(_bag.get("trinket_total", 54))])
		elif int(slot.get("season", -1)) >= 0:
			_add_ledger_kv(washi_back, GameText.shop_bag_ui("bag_page.append_provenance_rows_31"), GameText.shop_bag_ui("bag_page.append_provenance_rows_32") % [int(_bag.get("seasonal_discovered", 0)), int(_bag.get("seasonal_total", 8))])
		else:
			_add_ledger_kv(washi_back, CopyCatalog.BAG["collection_progress_label"], GameText.shop_bag_ui("bag_page.append_provenance_rows_33") % [int(_bag.get("curio_discovered", 0)), int(_bag.get("curio_total", 10))])


func _add_ledger_kv(target_box: VBoxContainer, k: String, v: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var kl := Label.new()
	UI.set_copy(kl, k)
	kl.custom_minimum_size = Vector2(62, 0)
	Typography.apply(kl, &"caption", 11)
	kl.add_theme_color_override("font_color", UI.MUTED)
	hb.add_child(kl)
	if v.contains("[[icon:") or Typography.has_levels(v):
		hb.add_child(ResourceText.description_label(v, UI.INK))
	else:
		var vl := Label.new()
		UI.set_copy(vl, v)
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vl.add_theme_constant_override("line_spacing", 4)
		Typography.apply(vl, &"caption", 11)
		vl.add_theme_color_override("font_color", UI.INK)
		hb.add_child(vl)
	target_box.add_child(hb)


func _mount_bamboo_batch_tallies(qty: int) -> void:
	if qty <= 1:
		return
	batch_bar.visible = true
	for b in [1, 5]:
		var bv := mini(int(b), qty)
		if int(b) == 5 and qty < 2:
			continue
		var nb := Button.new()
		UI.set_copy(nb, "×%d" % bv)
		ForgeButtons.style_bamboo_notch(nb, _use_batch == bv)
		nb.pressed.connect(func():
			_use_batch = bv
			sound_requested.emit("abacus_clack")
			_rebuild_detail())
		batch_bar.add_child(nb)


func _set_context_pass(label: String, cb: Callable) -> void:
	context_pass_btn.visible = true
	UI.set_copy(context_pass_btn, label)
	context_pass_btn.queue_redraw()
	for conn in context_pass_btn.pressed.get_connections():
		context_pass_btn.pressed.disconnect(conn.callable)
	context_pass_btn.pressed.connect(cb)


func _build_item_controls(slot: Dictionary) -> void:
	var iid := String(slot.id)
	var qty := int(slot.qty)
	var use_kind := String(slot.get("use_kind", ""))
	var target := String(slot.get("use_target", ""))
	var use_blocked := String(slot.get("use_blocked", ""))

	if target == "batch" and use_kind != "weather_pray":
		_mount_bamboo_batch_tallies(qty)
		var eff_b := clampi(_use_batch, 1, qty)
		_set_seal(CopyFormat.meta(String(slot.use_label), "×%d" % eff_b) if eff_b > 1 else String(slot.use_label), true, func():
			_play_item_ritual(use_kind)
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_2"))
			bag_action_requested.emit("bag_use", "%s@%d" % [iid, eff_b]))

	elif use_kind == "weather_pray":
		_mount_bamboo_batch_tallies(qty)
		var eff_b := clampi(_use_batch, 1, qty)
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_3") % eff_b, true, func():
			_play_item_ritual("weather_pray")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_5"))
			bag_action_requested.emit("bag_use", "%s@%s:%d" % [iid, _live_weather_cat, eff_b]))

	elif use_kind == "temper_forge":
		var can_t := use_blocked.is_empty()
		_set_context_pass(GameText.shop_bag_ui("bag_page.desk.pass_forge"), func():
			sound_requested.emit("paper")
			forge_requested.emit("inscriptions"))
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_6") if can_t else GameText.shop_bag_ui("bag_page.desk.seal_full_short"), can_t, func():
			_play_item_ritual("temper_forge")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_9"))
			bag_action_requested.emit("bag_use", iid))

	elif use_kind == "recruit_lobby":
		var can_r := use_blocked.is_empty()
		_set_context_pass(GameText.shop_bag_ui("bag_page.desk.pass_visitors"), func():
			sound_requested.emit("paper")
			camp_lobby_requested.emit())
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_10") if can_r else GameText.shop_bag_ui("bag_page.build_item_controls_11"), can_r, func():
			_play_item_ritual("recruit_lobby")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_13"))
			bag_action_requested.emit("bag_use", iid))

	elif use_kind == "charm_drum":
		var can_d := use_blocked.is_empty()
		_set_context_pass(GameText.shop_bag_ui("bag_page.desk.pass_expedition"), func():
			sound_requested.emit("paper")
			expedition_requested.emit())
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_14") if can_d else GameText.shop_bag_ui("bag_page.desk.seal_full_short"), can_d, func():
			_play_item_ritual("charm_drum")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_16"))
			bag_action_requested.emit("bag_use", iid))

	elif use_kind in ["camp_harvest", "charm_fortune", "charm_edict", "seasonal_brew", "seasonal_hearth", "weather_hearth", "weather_stargaze", "weather_talisman"]:
		var can_use := use_blocked.is_empty()
		var seal_lbl := String(slot.use_label) if can_use else GameText.shop_bag_ui("bag_page.desk.seal_full_short")
		_set_seal(seal_lbl, can_use, func():
			_play_item_ritual(use_kind)
			stamp_fx.trigger(GameText.shop_bag_ui("shop_page.fill_daily_stall_2"))
			bag_action_requested.emit("bag_use", iid))

	elif target == "member":
		var targets: Array = _bag.get("targets", [])
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		var valid_sel := false
		for t_raw in targets:
			if String((t_raw as Dictionary).id) == _selected_hero_id:
				valid_sel = true
		if not valid_sel and not targets.is_empty():
			_selected_hero_id = String((targets[0] as Dictionary).id)

		var sel_locked := false
		for t_raw in targets:
			var t: Dictionary = t_raw
			var tid := String(t.id)
			var is_sel := (tid == _selected_hero_id)
			var t_locked := bool(t.get("locked", false))
			if is_sel:
				sel_locked = t_locked
			var slip := Button.new()
			UI.set_copy(slip, "%s%s" % [String(t.name), GameText.shop_bag_ui("bag_page.build_item_controls.slip_text") if t_locked else ""])
			slip.disabled = t_locked
			ForgeButtons.style_hero_slip(slip, is_sel, t_locked)
			slip.pressed.connect(func():
				_selected_hero_id = tid
				sound_requested.emit("abacus_clack")
				_rebuild_detail())
			if not t_locked:
				_drag_drop_targets.append({"node": slip, "callback": func():
					_play_item_ritual("reroll")
					stamp_fx.trigger(GameText.shop_bag_ui("shop_page.fill_daily_stall_2"))
					bag_action_requested.emit("bag_use", "%s@%s" % [iid, tid])})
			flow.add_child(slip)
		washi_body.add_child(flow)

		var ok := (not _selected_hero_id.is_empty()) and (not sel_locked)
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_19"), ok, func():
			_play_item_ritual("reroll")
			stamp_fx.trigger(GameText.shop_bag_ui("shop_page.fill_daily_stall_2"))
			bag_action_requested.emit("bag_use", "%s@%s" % [iid, _selected_hero_id]))

	elif target == "neighbor":
		var npcs: Array = (_snapshot.get("camp_npcs", {}) as Dictionary).get("items", [])
		var unlocked: Array[Dictionary] = []
		for n_raw in npcs:
			if bool((n_raw as Dictionary).get("unlocked", false)):
				unlocked.append(n_raw)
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
		var fav_rec := String(slot.get("fav_recipient", ""))
		var fest_id := String(slot.get("festival_id", ""))
		var occ_now := CampNpcs.active_festival_id({}, _snapshot)
		var fest_active := (not fest_id.is_empty()) and fest_id == occ_now
		var prioritized: Array[Dictionary] = []
		var regular: Array[Dictionary] = []
		for n: Dictionary in unlocked:
			var nid_p := String(n.id)
			var is_prio := (not fav_rec.is_empty() and fav_rec == nid_p) or bool(n.get("is_birthday_today", false)) or (art_gain > 0 and BagShop.is_artisan_npc(nid_p))
			if is_prio:
				prioritized.append(n)
			else:
				regular.append(n)
		prioritized.append_array(regular)
		for n: Dictionary in prioritized:
			var nid := String(n.id)
			var is_sel := (nid == _selected_npc_id)
			var is_art := art_gain > 0 and BagShop.is_artisan_npc(nid)
			var is_fav := (not fav_rec.is_empty()) and fav_rec == nid
			var is_bday := bool(n.get("is_birthday_today", false))
			var match_tag := ""
			if fest_active:
				match_tag = "★佳节"
			elif is_fav:
				match_tag = "★合拍"
			elif is_bday:
				match_tag = "★生辰"
			elif is_art:
				match_tag = "★"
			if is_sel:
				sel_npc_name = String(n.name)
			var slip := Button.new()
			var lvl_str := CopyFormat.level(int(n.get("bond_level", 0)))
			UI.set_copy(slip, CopyFormat.meta(String(n.name), lvl_str + (CopyFormat.META_SPACE + match_tag if match_tag.length() > 1 else match_tag)))
			ForgeButtons.style_hero_slip(slip, is_sel, false)
			slip.pressed.connect(func():
				_selected_npc_id = nid
				sound_requested.emit("silk_rustle")
				_rebuild_detail())
			_drag_drop_targets.append({"node": slip, "callback": func():
				_play_item_ritual("gift_npc")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_21"))
				bag_action_requested.emit("bag_use", "%s@%s" % [iid, nid])})
			flow.add_child(slip)
		washi_body.add_child(flow)

		var ok := not _selected_npc_id.is_empty()
		_set_seal(GameText.shop_bag_ui("bag_page.build_item_controls_20") % sel_npc_name, ok, func():
			_play_item_ritual("gift_npc")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_21"))
			bag_action_requested.emit("bag_use", "%s@%s" % [iid, _selected_npc_id]))

	else:
		# Curio Tokonoma Display Toggle + Quiet Shop Consignment Pass
		var is_disp := bool(slot.get("displayed", false))
		var disp_ids: Array = _bag.get("displayed_curios", [])
		var max_disp := int(_bag.get("curio_max_displayed", 3))
		_set_context_pass(GameText.shop_bag_ui("bag_page.desk.pass_shop_sell"), func():
			shop_bell_btn.ring()
			sound_requested.emit("lucky_bell")
			shop_requested.emit("sell"))
		if is_disp:
			_set_seal(GameText.shop_bag_ui("bag_page.desk.seal_remove_short"), true, func():
				sound_requested.emit("wood")
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_24"))
				bag_action_requested.emit("bag_display_curio", iid), "cedar")
		elif disp_ids.size() < max_disp:
			_set_seal(GameText.shop_bag_ui("bag_page.desk.seal_display_short"), true, func():
				sound_requested.emit("porcelain_tap")
				ritual_fx.play_ritual("curio", _to_local(appraisal_mat.artifact_center_global()))
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_28"))
				bag_action_requested.emit("bag_display_curio", iid), "gold")
		else:
			_set_seal(GameText.shop_bag_ui("bag_page.desk.seal_full_short"), false, Callable(), "cedar")


func _weather_pray_preview() -> Dictionary:
	var camp_lv := maxi(1, int(_snapshot.get("camp", {}).get("level", 1)))
	var spec := BagShop.weather_pray_yield(camp_lv, _live_weather_cat, 1)
	var mats: Dictionary = spec.mats
	if String(spec.kind) == "rain":
		return {
			"label": GameText.shop_bag_ui("bag_page.weather_pray_preview.label") % _live_weather_title,
			"yield_text": GameText.shop_bag_ui("bag_page.weather_pray_preview.yield_text", true) % [int(spec.gold), int(mats.get("iron", 2)), int(mats.get("ash", 2))],
		}
	if String(spec.kind) == "snow":
		return {
			"label": GameText.shop_bag_ui("bag_page.weather_pray_preview.label_2") % _live_weather_title,
			"yield_text": GameText.shop_bag_ui("bag_page.weather_pray_preview.yield_text_2", true) % [int(spec.gold), int(mats.get("dust", 2)), int(mats.get("amber", 2))],
		}
	return {
		"label": GameText.shop_bag_ui("bag_page.weather_pray_preview.label_3") % _live_weather_title,
		"yield_text": GameText.shop_bag_ui("bag_page.weather_pray_preview.yield_text_3", true) % [int(spec.gold), int(spec.wood), int(mats.get("hide", 2))],
	}


func _selected_curio_partner_ids() -> Dictionary:
	var out := {}
	var sel := _find_selected()
	if sel.is_empty() or String(sel.get("category", "")) != "curios":
		return out
	var sid := String(sel.get("id", ""))
	for sdef: Dictionary in BagShop.CURIO_SETS:
		var members: Array = sdef.members
		if members.has(sid):
			for mid in members:
				var ms := String(mid)
				if ms != sid:
					out[ms] = true
	return out


func _curio_set_entries_for(curio_id: String) -> Array[Dictionary]:
	var disp_ids: Array = _bag.get("displayed_curios", [])
	var owned_ids := {}
	for s_raw in _bag.get("slots", []):
		var sd: Dictionary = s_raw
		if String(sd.get("category", "")) == "curios" and int(sd.get("qty", 0)) > 0:
			owned_ids[String(sd.get("id", ""))] = true
	var out: Array[Dictionary] = []
	for sdef: Dictionary in BagShop.CURIO_SETS:
		var members: Array = sdef.members
		if not members.has(curio_id):
			continue
		var matched := 0
		var m_rows: Array[Dictionary] = []
		for mid in members:
			var ms := String(mid)
			var is_disp := disp_ids.has(ms)
			if is_disp:
				matched += 1
			var idef := BagShop.item_def(ms)
			m_rows.append({"id": ms, "name": String(idef.get("name", ms)), "displayed": is_disp, "owned": owned_ids.has(ms)})
		var req := int(sdef.min_count)
		out.append({
			"id": String(sdef.id), "name": String(sdef.name), "text": String(sdef.text),
			"matched": matched, "required": req, "active": matched >= req,
			"state": GameText.shop_bag_ui("bag_page.curio_set_hints_for.state_s") if matched >= req else ("%d/%d" % [matched, req]),
			"members": m_rows,
		})
	return out


func _refresh_curio_display_bar() -> void:
	if curio_display_bar == null:
		return
	var show_bar := (active_category == "curios" or active_category == "trinkets") or (_dragging and _is_drag_curio())
	curio_display_bar.visible = show_bar
	if not show_bar:
		return
	var disp_entries: Array = _bag.get("displayed_curio_entries", [])
	var max_disp := int(_bag.get("curio_max_displayed", 3))
	var c_disc := int(_bag.get("curio_discovered", 0))
	var c_tot := int(_bag.get("curio_total", 10))
	curio_display_bar.max_slots = max_disp
	curio_display_bar.count_text = GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.curio_count_lbl_text") % [disp_entries.size(), max_disp, c_disc, c_tot]
	# Compute active curio-set pedestal pairs for golden resonance silk arcs!
	_curio_resonance_pairs.clear()
	var id_to_idx := {}
	var stage_entries: Array[Dictionary] = []
	for i in disp_entries.size():
		var ce: Dictionary = disp_entries[i]
		var cid := String(ce.id)
		id_to_idx[cid] = i
		stage_entries.append({
			"id": cid,
			"name": String(ce.name),
			"icon_tex": UIIcons.texture_at(ItemIcons.id_for(cid), 48),
			"in_season": bool(ce.get("in_season", false)),
		})
	for aset_raw in _bag.get("curio_active_sets", []):
		var aset_id := String((aset_raw as Dictionary).get("id", ""))
		for sdef: Dictionary in BagShop.CURIO_SETS:
			if String(sdef.id) == aset_id:
				var present_indices: Array[int] = []
				for mid in sdef.members:
					if id_to_idx.has(String(mid)):
						present_indices.append(int(id_to_idx[String(mid)]))
				if present_indices.size() >= 2:
					_curio_resonance_pairs.append(Vector2i(present_indices[0], present_indices[1]))
	curio_display_bar.entries = stage_entries
	curio_display_bar.resonance_pairs = _curio_resonance_pairs.duplicate()
	var active_set_names: Array[String] = []
	for aset_raw in _bag.get("curio_active_sets", []):
		active_set_names.append(String((aset_raw as Dictionary).name))
	curio_display_bar.active_set_names = active_set_names
	var cur_sel := _find_selected()
	curio_display_bar.selected_curio_id = String(cur_sel.get("id", "")) if (not cur_sel.is_empty() and String(cur_sel.get("category", "")) == "curios") else ""
	curio_display_bar.can_place_selected = (not cur_sel.is_empty()) and String(cur_sel.get("category", "")) == "curios" and not bool(cur_sel.get("displayed", false)) and disp_entries.size() < max_disp
	curio_display_bar.set_drop_highlight(_dragging and _is_drag_curio())
	curio_display_bar.apply_desk_env(_desk_env_dict())
	if curio_bonus_lbl != null:
		var summary: Array = _bag.get("curio_bonus_summary", [])
		var line_parts: Array[String] = []
		for s_txt in summary:
			line_parts.append(String(s_txt))
		if line_parts.is_empty():
			UI.set_copy(curio_bonus_lbl, GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.curio_bonus_lbl_text"))
			curio_bonus_lbl.add_theme_color_override("font_color", Color("bda98b"))
		else:
			UI.set_copy(curio_bonus_lbl, GameText.shop_bag_ui("bag_page.refresh_curio_display_bar.curio_bonus_lbl_text_2") + CopyFormat.join_meta(line_parts))
			curio_bonus_lbl.add_theme_color_override("font_color", Color("e8ca82"))
	curio_display_bar.queue_redraw()


func _refresh_keepsake_equip_bar() -> void:
	if keepsake_equip_bar == null:
		return
	var show_bar := (active_category == "keepsakes") or (_dragging and String(_drag_slot.get("kind", "")) == "keepsake")
	keepsake_equip_bar.visible = show_bar
	if not show_bar:
		return
	var eq_ids: Array = _bag.get("equipped_keepsakes", [])
	var max_eq := int(_bag.get("keepsake_max_equipped", 3))
	var ks_cnt := int(_bag.get("keepsake_count", 0))
	var ks_tot := int(_bag.get("keepsake_total", 36))
	keepsake_equip_bar.max_slots = max_eq
	keepsake_equip_bar.count_text = GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar.keepsake_count_lbl_text") % [eq_ids.size(), max_eq, ks_cnt, ks_tot]
	var stage_entries: Array[Dictionary] = []
	for kid_raw in eq_ids:
		var kid := String(kid_raw)
		var ks := CampNpcs.Keepsakes.keepsake_of_id(kid)
		stage_entries.append({
			"id": kid,
			"name": String(ks.get("name", kid)),
			"icon_tex": UIIcons.texture_at(ItemIcons.id_for(kid), 48),
		})
	keepsake_equip_bar.entries = stage_entries
	var cur_sel := _find_selected()
	keepsake_equip_bar.selected_keepsake_id = String(cur_sel.get("id", "")) if (not cur_sel.is_empty() and String(cur_sel.get("kind", "")) == "keepsake") else ""
	keepsake_equip_bar.can_equip_selected = (not cur_sel.is_empty()) and String(cur_sel.get("kind", "")) == "keepsake" and not bool(cur_sel.get("equipped", false)) and eq_ids.size() < max_eq
	keepsake_equip_bar.set_drop_highlight(_dragging and String(_drag_slot.get("kind", "")) == "keepsake")
	keepsake_equip_bar.apply_desk_env(_desk_env_dict())
	if keepsake_bonus_lbl != null:
		var bonus_tags: Array = _bag.get("keepsake_bonus_summary", [])
		if bonus_tags.is_empty():
			keepsake_bonus_lbl.visible = false
			UI.set_copy(keepsake_bonus_lbl, "")
		else:
			keepsake_bonus_lbl.visible = true
			var preview_tags: Array[String] = []
			for idx in range(mini(3, bonus_tags.size())):
				preview_tags.append(String(bonus_tags[idx]))
			var suffix := (GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar.suffix") % bonus_tags.size()) if bonus_tags.size() > 3 else ""
			UI.set_copy(keepsake_bonus_lbl, GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar.keepsake_bonus_lbl_text") % [CopyFormat.join_meta(preview_tags), suffix])
	keepsake_equip_bar.queue_redraw()


func _build_keepsake_controls(slot: Dictionary) -> void:
	var kid := String(slot.id)
	var nid := String(slot.get("npc_id", ""))
	var npc_name := String(slot.get("npc_name", GameText.shop_bag_ui("bag_page.build_keepsake_controls.npc_name")))
	var is_eq := bool(slot.get("equipped", false))
	var eq_ids: Array = _bag.get("equipped_keepsakes", [])
	var max_eq := int(_bag.get("keepsake_max_equipped", 3))

	if not nid.is_empty():
		var visit_row := HBoxContainer.new()
		visit_row.add_theme_constant_override("separation", 8)
		var visit_btn := Button.new()
		visit_btn.name = "VisitKeepsakeFriendBtn"
		UI.set_copy(visit_btn, GameText.shop_bag_ui("bag_page.build_keepsake_controls.visit_btn_text") % npc_name)
		visit_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		BagDeskChrome.style_parchment_pass(visit_btn)
		visit_btn.pressed.connect(func():
			sound_requested.emit("paper")
			neighbor_visit_requested.emit(nid))
		visit_row.add_child(visit_btn)
		washi_body.add_child(visit_row)

	if is_eq:
		_set_seal(GameText.shop_bag_ui("bag_page.desk.seal_unequip_short"), true, func():
			sound_requested.emit("silk_rustle")
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.refresh_keepsake_equip_bar"))
			bag_action_requested.emit("bag_equip_keepsake", kid), "cedar")
	elif eq_ids.size() < max_eq:
		_set_seal(GameText.shop_bag_ui("bag_page.desk.seal_equip_short"), true, func():
			sound_requested.emit("silk_rustle")
			ritual_fx.play_ritual("keepsake", _to_local(appraisal_mat.artifact_center_global()))
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_keepsake_controls_3"))
			bag_action_requested.emit("bag_equip_keepsake", kid), "vermilion")
	else:
		_set_seal(GameText.shop_bag_ui("bag_page.desk.seal_full_short"), false, Callable(), "cedar")


func _build_material_controls(slot: Dictionary) -> void:
	var mid := String(slot.id)
	if mid == "metal":
		_set_seal(GameText.shop_bag_ui("bag_page.build_material_controls"), false, Callable(), "cedar")
	else:
		_set_seal(GameText.shop_bag_ui("bag_page.desk.pass_forge"), true, func():
			sound_requested.emit("paper")
			forge_requested.emit("smelt"), "cedar")


func _build_inscription_controls(slot: Dictionary) -> void:
	var uid := int(slot.uid)
	var cur_owner := String(slot.get("owner", ""))
	var owner_locked := bool(slot.get("owner_locked", false))

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for t_raw in _bag.get("targets", []):
		var t: Dictionary = t_raw
		var tid := String(t.id)
		var is_mine := (tid == cur_owner)
		var t_locked := bool(t.get("locked", false))
		var slip := Button.new()
		UI.set_copy(slip, "%s%s" % [String(t.name), GameText.shop_bag_ui("bag_page.build_inscription_controls.slip_text") if is_mine else (GameText.shop_bag_ui("bag_page.build_item_controls.slip_text") if t_locked else "")])
		slip.disabled = t_locked or (owner_locked and not is_mine)
		ForgeButtons.style_hero_slip(slip, is_mine, slip.disabled)
		var eq_cb := func():
			if is_mine:
				sound_requested.emit("wood")
				bag_action_requested.emit("forge_equip_inscription", "%d@" % uid)
			else:
				sound_requested.emit("blade_ring")
				ritual_fx.play_ritual("temper", _to_local(appraisal_mat.artifact_center_global()))
				stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_keepsake_controls_3"))
				bag_action_requested.emit("forge_equip_inscription", "%d@%s" % [uid, tid])
		slip.pressed.connect(eq_cb)
		if not slip.disabled:
			_drag_drop_targets.append({"node": slip, "callback": eq_cb})
		flow.add_child(slip)
	if flow.get_child_count() > 0:
		washi_body.add_child(flow)
	else:
		flow.free()

	_set_seal(GameText.shop_bag_ui("bag_page.desk.pass_forge"), true, func():
		sound_requested.emit("paper")
		forge_requested.emit("inscriptions"), "cedar")


func _build_oil_controls(slot: Dictionary) -> void:
	var oid := String(slot.id)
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
		tbtn.custom_minimum_size = Vector2(0, 44)
		tbtn.disabled = not bool(a_offer.get("ok", false))
		ForgeButtons.style_team_banner_tile(tbtn, t, has_oil)
		var tidx := t
		var apply_cb := func():
			sound_requested.emit("oil_brew")
			ritual_fx.play_ritual("sparkle", _to_local(appraisal_mat.artifact_center_global()))
			stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_oil_controls"))
			bag_action_requested.emit("forge_apply_oil", "%s@%d" % [oid, tidx])
		tbtn.pressed.connect(apply_cb)
		if not tbtn.disabled:
			_drag_drop_targets.append({"node": tbtn, "callback": apply_cb})

		var tr := HBoxContainer.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 8
		tr.offset_right = -8
		tr.offset_top = 4
		tr.offset_bottom = -4
		tr.add_theme_constant_override("separation", 6)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tbtn.add_child(tr)
		tr.add_child(UI.texture_rect(UIIcons.team_banner(t, 20), 20))

		var tc := VBoxContainer.new()
		tc.add_theme_constant_override("separation", 1)
		tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var th := Label.new()
		UI.set_copy(th, String(to.get("label", Glossary.team_name(t))))
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(th, &"heading", 11)
		th.add_theme_color_override("font_color", UI.INK)
		tc.add_child(th)
		var ts := Label.new()
		UI.set_copy(ts, (GameText.shop_bag_ui("bag_page.build_oil_controls.ts_text") % [active_name.left(2), charges]) if has_oil else GameText.shop_bag_ui("bag_page.build_oil_controls.ts_text_2"))
		ts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(ts, &"caption", 11)
		ts.add_theme_color_override("font_color", UI.GREEN if has_oil else UI.MUTED)
		tc.add_child(ts)
		tr.add_child(tc)
		team_row.add_child(tbtn)
	washi_body.add_child(team_row)

	_set_seal(GameText.shop_bag_ui("bag_page.desk.pass_forge"), true, func():
		sound_requested.emit("paper")
		forge_requested.emit("oils"), "cedar")


func _quick_sell_quantity(slot: Dictionary) -> int:
	if not bool(slot.get("sellable", false)) or int(slot.get("sell_unit", 0)) <= 0:
		return 0
	return mini(int(slot.qty), 5 if String(slot.kind) == "material" else 1)


func _update_quick_sell(slot: Dictionary) -> void:
	var qty := _quick_sell_quantity(slot)
	var unit := int(slot.get("sell_unit", 0))
	if _sell_armed_key == String(slot.key) and (_sell_armed_qty != qty or _sell_armed_unit != unit):
		_sell_armed_key = ""
	quick_sell_btn.visible = qty > 0
	if not quick_sell_btn.visible:
		return
	var is_armed := (_sell_armed_key == String(slot.key))
	quick_sell_btn.armed = is_armed
	if is_armed:
		quick_sell_btn.icon = null
		quick_sell_btn.unit_total_text = ""
		UI.set_copy(quick_sell_btn, GameText.shop_bag_ui("bag_page.quick_sell.confirm") % qty)
	else:
		var caption := GameText.shop_bag_ui("bag_page.quick_sell.action") % qty
		var amt_str := "+%d" % (qty * unit)
		quick_sell_btn.unit_total_text = amt_str
		UI.set_copy(quick_sell_btn, CopyFormat.meta(caption, amt_str))
		UI.button_icon(quick_sell_btn, UI.resource_symbol("gold"), 12, &"dark")
	quick_sell_btn.queue_redraw()


func _on_quick_sell_pressed() -> void:
	var slot := _find_selected()
	var qty := _quick_sell_quantity(slot)
	if qty <= 0:
		return
	var skey := String(slot.key)
	if _sell_armed_key == skey and _sell_armed_qty == qty and _sell_armed_unit == int(slot.sell_unit):
		_sell_armed_key = ""
		_sell_timer = 0.0
		_sync_motion_process()
		sound_requested.emit("coin_spill")
		quick_sell_btn.trigger_bounce()
		var tex := UIIcons.texture_at(ItemIcons.id_for(String(slot.get("icon_id", "coin"))), 48)
		if ritual_fx != null and appraisal_mat != null:
			ritual_fx.play_ritual(
				"pouch_drop",
				_to_local(appraisal_mat.artifact_center_global()),
				_to_local(quick_sell_btn.global_position + Vector2(28.0, 26.0)),
				tex
			)
		stamp_fx.trigger(GameText.shop_bag_ui("shop_page.fill_sell_counter_7"))
		var kind := String(slot.kind)
		if kind == "item":
			bag_action_requested.emit("shop_sell_item", "%s@1" % String(slot.id))
		elif kind == "material":
			bag_action_requested.emit("shop_sell_material", "%s@%d" % [String(slot.id), qty])
		elif kind == "inscription":
			bag_action_requested.emit("shop_sell_inscription", str(int(slot.uid)))
	else:
		_sell_armed_key = skey
		_sell_armed_qty = qty
		_sell_armed_unit = int(slot.sell_unit)
		_sell_timer = 3.2
		_sync_motion_process()
		quick_sell_btn.trigger_bounce()
		sound_requested.emit("pouch_cinch")
		_rebuild_detail()


func _set_seal(label: String, enabled: bool, cb: Callable, tone := "vermilion") -> void:
	UI.set_copy(primary_seal_btn, label)
	primary_seal_btn.seal_tone = tone
	primary_seal_btn.disabled = not enabled
	primary_seal_btn.queue_redraw()
	_primary_cb = cb if enabled else Callable()


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 1)
	r.color = Color(0.56, 0.45, 0.31, 0.22)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func snapshot_domains() -> Array[String]:
	return ["common", "roster", "bag", "neighbors"]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	render(snapshot)


func handle_shortcut(event: InputEventKey, viewport: Viewport) -> bool:
	var focus_owner := viewport.gui_get_focus_owner()
	var kc := event.keycode
	var step := InputActions.tab_step(event)
	if step != 0:
		step_category(step)
		return true
	if kc in [KEY_ENTER, KEY_KP_ENTER] and not (focus_owner is BaseButton):
		if primary_seal_btn != null and primary_seal_btn.visible and not primary_seal_btn.disabled and _primary_cb.is_valid():
			_primary_cb.call()
			return true
	return false
