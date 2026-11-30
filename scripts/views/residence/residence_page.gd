extends VBoxContainer

const ResidenceHallStage = preload("res://scripts/views/residence/residence_hall_stage.gd")
const VenueNeighbors = preload("res://scripts/views/camp/camp_venue_neighbors.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")

const Bindings = preload("res://scripts/views/shared/scene_bindings.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const LOCKED_TINT := Color(0.60, 0.65, 0.72)

signal action_requested(action: String, id: String)

var refs: Dictionary
var roster_cards: Dictionary
var visual_members: Dictionary
var character_library: RefCounted
var ui_audio: Node
var presentation: Dictionary
var selected_visual := ""
var selected_hero := ""
var roster_filter := 1
var roster_team := 0
var talent_block: VBoxContainer
var talent_rows: BoxContainer
var talent_attempt: Label
var talent_talisman_btn: Button
var talent_signature := ""

signal visual_shortcut_requested(id: String)
signal floor_audio_requested(kind: String)
signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal npc_veranda_requested(npc_id: String)

@onready var roster = $Roster

var hall_host: Control
var hall_stage: Control
var residence_neighbors: VenueNeighbors
var top_bar: HBoxContainer
var top_left_pill: PanelContainer
var top_left_row: HBoxContainer
var floor_pill: PanelContainer
var floor_row: HBoxContainer
var floor_down_btn: Button
var floor_title_lbl: Label
var floor_up_btn: Button


func _ready() -> void:
	_build_hall_shell()


func _build_hall_shell() -> void:
	hall_host = Control.new()
	hall_host.name = "HallHost"
	hall_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hall_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hall_host.clip_contents = true
	add_child(hall_host)
	move_child(hall_host, 0)

	# 1. Full-canvas procedural 3-floor Japanese Residence Interior Stage
	hall_stage = ResidenceHallStage.new()
	hall_stage.name = "ResidenceHallStage"
	hall_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	hall_stage.prop_interacted.connect(func(kind: String): floor_audio_requested.emit(kind))
	hall_stage.feedback_audio_requested.connect(func(kind: String): floor_audio_requested.emit(kind))
	hall_host.add_child(hall_stage)

	# 1b. Scheduled visiting neighbors strolling the 1F Machiya bottom wooden corridor (strictly below front-row nameplates & clear of right drawer!)
	residence_neighbors = VenueNeighbors.new()
	residence_neighbors.name = "ResidenceNeighbors"
	residence_neighbors.configure_venue("residence", [
		{"x_min": 0.10, "x_max": 0.24, "y": 0.982, "speed": 17.0, "phase": 0.6},
		{"x_min": 0.29, "x_max": 0.43, "y": 0.985, "speed": 20.0, "phase": 1.8},
		{"x_min": 0.48, "x_max": 0.60, "y": 0.980, "speed": 18.0, "phase": 3.0},
	], false, 1.9)
	hall_stage.character_clicked.connect(func(_vid: String):
		if residence_neighbors != null:
			residence_neighbors.handle_escape())
	residence_neighbors.npc_interact_requested.connect(func(npc_id: String, verb: String):
		floor_audio_requested.emit("wood" if verb == "wake" else "paper")
		npc_interact_requested.emit(npc_id, verb))
	residence_neighbors.codex_jump_requested.connect(func(npc_id: String):
		floor_audio_requested.emit("wood")
		npc_codex_requested.emit(npc_id))
	residence_neighbors.veranda_jump_requested.connect(func(npc_id: String):
		floor_audio_requested.emit("wood")
		npc_veranda_requested.emit(npc_id))
	hall_host.add_child(residence_neighbors)

	# 2. Reparent RosterPage cleanly on top of hall_stage (left open area passes clicks straight to hall_stage!)
	roster.reparent(hall_host, false)
	roster.set_anchors_preset(Control.PRESET_FULL_RECT)
	roster.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Keep index_view laid out behind the opaque hall_stage so card cover aspect ratios & drag contracts stay 100% exact
	if roster.index_view != null:
		roster.index_view.reparent(hall_host, false)
		hall_host.move_child(roster.index_view, 0)
		roster.index_view.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		roster.index_view.position = Vector2.ZERO
		roster.index_view.size = Vector2(264.0, 420.0)
		roster.index_view.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 3. Whisper-light floating Top Bar (zero borders — warm translucent washi pills)
	top_bar = HBoxContainer.new()
	top_bar.name = "HallTopBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12.0
	top_bar.offset_top = 10.0
	top_bar.offset_right = -12.0
	top_bar.offset_bottom = 48.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 8)
	hall_host.add_child(top_bar)

	top_left_pill = PanelContainer.new()
	top_left_pill.name = "TopLeftPill"
	top_left_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_left_pill.add_theme_stylebox_override("panel", _floating_pill_style())
	top_left_pill.visible = false
	top_bar.add_child(top_left_pill)

	top_left_row = HBoxContainer.new()
	top_left_row.add_theme_constant_override("separation", 8)
	top_left_pill.add_child(top_left_row)

	# Keep legacy search/filter/count nodes hidden from the Residence Hall UI
	if roster.compact_search_row != null:
		roster.compact_search_row.reparent(top_left_row, false)
		roster.compact_search_row.visible = false
	if roster.count != null:
		roster.count.reparent(top_left_row, false)
		roster.count.visible = false

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer)

	# Staircase hover & click handles floor navigation diegetically; keep top-right beam clutter-free.
	floor_pill = PanelContainer.new()
	floor_pill.name = "FloorSwitcher"
	floor_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_pill.visible = false
	floor_pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top_bar.visible = false
	top_bar.add_child(floor_pill)

	floor_row = HBoxContainer.new()
	floor_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_row.add_theme_constant_override("separation", 8)
	floor_pill.add_child(floor_row)

	floor_down_btn = _create_wood_plaque_button("FloorDown", GameText.residence_ui("residence_page.build_hall_shell.floor_down_btn"), GameText.residence_ui("residence_page.build_hall_shell.floor_down_btn_2"))
	floor_down_btn.pressed.connect(func():
		if hall_stage != null and hall_stage.current_floor > 0:
			hall_stage.go_to_floor(hall_stage.current_floor - 1, true))
	floor_row.add_child(floor_down_btn)

	# Hidden label kept for compatibility; the visible floor title is mounted on the interior back wall
	floor_title_lbl = Label.new()
	floor_title_lbl.name = "FloorTitle"
	floor_title_lbl.visible = false
	UI.set_copy(floor_title_lbl, GameText.residence_ui("residence_page.build_hall_shell.floor_title_lbl_text"))
	floor_row.add_child(floor_title_lbl)

	floor_up_btn = _create_wood_plaque_button("FloorUp", GameText.residence_ui("residence_page.build_hall_shell.floor_up_btn"), GameText.residence_ui("residence_page.build_hall_shell.floor_up_btn_2"))
	floor_up_btn.pressed.connect(func():
		if hall_stage != null and hall_stage.current_floor < hall_stage.floor_count() - 1:
			hall_stage.go_to_floor(hall_stage.current_floor + 1, true))
	floor_row.add_child(floor_up_btn)

	# Put top_bar cleanly above hall_stage, and RosterPage (right drawer) ABOVE top_bar so drawer is NEVER overlapped!
	hall_host.move_child(top_bar, hall_host.get_child_count() - 1)
	hall_host.move_child(roster, hall_host.get_child_count() - 1)

	hall_stage.floor_changed.connect(_on_floor_changed)
	roster.bind_hall_stage(hall_stage, top_bar)
	if roster.has_signal("drawer_progress_changed"):
		roster.drawer_progress_changed.connect(func(_avail_w: float):
			if is_instance_valid(residence_neighbors) and is_instance_valid(hall_stage):
				residence_neighbors.offset_right = -hall_stage.drawer_width)


func _create_wood_plaque_button(node_name: String, label_text: String, tip: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.theme_type_variation = "CaptionLabel"
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(88, 30)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.set_copy(btn, label_text)
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_stylebox_override("normal", _wood_plaque_style("453122f5", "7a583d"))
	btn.add_theme_stylebox_override("hover", _wood_plaque_style("5e432ef8", "a67c52"))
	btn.add_theme_stylebox_override("pressed", _wood_plaque_style("362519fa", "63452e"))
	btn.add_theme_stylebox_override("disabled", _wood_plaque_style("33251bd8", "4d3929"))
	btn.add_theme_stylebox_override("focus", _wood_plaque_style("5e432ef8", "a67c52"))
	btn.add_theme_color_override("font_color", Color("f7efdd"))
	btn.add_theme_color_override("font_hover_color", Color("f7dc8d"))
	btn.add_theme_color_override("font_pressed_color", Color("f4d88c"))
	btn.add_theme_color_override("font_disabled_color", Color("8a7865"))
	btn.draw.connect(_draw_plaque_studs.bind(btn))
	return btn


func _wood_plaque_style(bg_hex: String, hi_hex: String) -> StyleBox:
	return UI.padded_ornament(bg_hex, hi_hex, 12.0, 4.0, "plaque", false)


func _draw_plaque_studs(btn: Button) -> void:
	if not is_instance_valid(btn) or btn.size.x < 16.0 or btn.size.y < 14.0:
		return
	var r := Rect2(Vector2.ZERO, btn.size)
	var stud := Color("75624e") if btn.disabled else (Color("f7dc8d") if btn.is_hovered() else Color("d9ad52"))
	btn.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.5), Color(1.0, 0.92, 0.76, 0.24 if btn.disabled else 0.42))
	btn.draw_rect(Rect2(r.position.x + 2.0, r.end.y - 1.5, r.size.x - 4.0, 1.5), Color(0.08, 0.05, 0.03, 0.42))
	for pt in [
		Vector2(4.0, 4.0),
		Vector2(r.size.x - 6.0, 4.0),
		Vector2(4.0, r.size.y - 6.0),
		Vector2(r.size.x - 6.0, r.size.y - 6.0),
	]:
		btn.draw_rect(Rect2(Vector2(pt), Vector2(2.0, 2.0)), stud)


func _floating_pill_style(pad_x := 8.0, pad_y := 4.0) -> StyleBox:
	return UI.padded_ornament("f2ead7eb", "9d8462", pad_x, pad_y, "panel", false, "estate_card")


func present_hall(library: RefCounted, owned_entries: Array, other_entries: Array = [], selected_id := "", unlocked_floor_count := -1, next_unlock_camp := -1) -> void:
	if hall_stage == null:
		return
	hall_stage.present_roster(library, owned_entries, other_entries, selected_id, unlocked_floor_count, next_unlock_camp)
	if residence_neighbors != null:
		residence_neighbors.visible = hall_stage.current_floor == 0
	_rebuild_floor_buttons()


func apply_environment_context(env: Dictionary) -> void:
	set_environment(env.daylight, int(env.season), int(env.camp_level), float(env.moon_phase),
		float(env.rain_rate), float(env.snow_rate), float(env.wind))
	set_npc_environment(env.daylight, env.npc_env)


func set_environment(daylight: Vector3, season := 0, camp_level := 1, moon_phase := -1.0, rain_rate := -1.0, snow_rate := -1.0, wind := 0.0) -> void:
	if hall_stage != null:
		hall_stage.set_environment(daylight, season, camp_level, moon_phase, rain_rate, snow_rate, wind)


func present_npcs(full_snapshot: Dictionary) -> void:
	if residence_neighbors != null:
		residence_neighbors.present(full_snapshot)
		residence_neighbors.visible = hall_stage == null or hall_stage.current_floor == 0


func set_npc_environment(daylight: Vector3, env: Dictionary) -> void:
	if residence_neighbors != null:
		residence_neighbors.set_environment(daylight, env)


func set_npc_motion_enabled(enabled: bool) -> void:
	if residence_neighbors != null:
		residence_neighbors.set_motion_enabled(enabled)


func apply_npc_feedback(result: Dictionary) -> void:
	if residence_neighbors != null and residence_neighbors.visible:
		residence_neighbors.apply_venue_feedback(result)


func handle_escape() -> bool:
	if residence_neighbors != null and residence_neighbors.visible and residence_neighbors.handle_escape():
		return true
	return false


func _rebuild_floor_buttons() -> void:
	_sync_floor_button_states()


func _on_floor_changed(floor_index: int, _total: int) -> void:
	if residence_neighbors != null:
		residence_neighbors.visible = floor_index == 0
	_sync_floor_button_states()
	var dir := int(hall_stage.last_floor_direction) if hall_stage != null else 0
	floor_audio_requested.emit("stair_up" if dir > 0 else ("stair_down" if dir < 0 else "wood"))


func _sync_floor_button_states(_avail_w := -1.0) -> void:
	if hall_stage == null or floor_down_btn == null or floor_up_btn == null:
		return
	var total: int = hall_stage.floor_count()
	var idx: int = hall_stage.current_floor
	var info: Dictionary = hall_stage.floor_info(idx)
	if floor_title_lbl != null:
		UI.set_copy(floor_title_lbl, String(info.title))
	var can_down := idx > 0
	var can_up := idx < total - 1
	floor_down_btn.disabled = not can_down
	floor_up_btn.disabled = not can_up
	UI.set_copy(floor_down_btn, (GameText.residence_ui("residence_hall_stage.draw_staircase_hover_highlight_2") % idx) if can_down else GameText.residence_ui("residence_page.build_hall_shell.floor_down_btn"))
	UI.set_copy(floor_up_btn, (GameText.residence_ui("residence_hall_stage.draw_staircase_hover_highlight") % (idx + 2)) if can_up else GameText.residence_ui("residence_page.sync_floor_button_states.floor_up_btn_text"))
	floor_down_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_down else Control.CURSOR_ARROW
	floor_up_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_up else Control.CURSOR_ARROW
	floor_down_btn.queue_redraw()
	floor_up_btn.queue_redraw()
	floor_pill.visible = false
	top_bar.visible = false



func bind_presentation(cards: Dictionary, visual_ids: Dictionary, library: RefCounted, audio: Node) -> void:
	refs = Bindings.collect(self, "game_ref")
	roster_cards = cards
	visual_members = visual_ids
	character_library = library
	ui_audio = audio
	_build_talent_block()


func snapshot_domains() -> Array[String]:
	return ["common", "roster", "bag", "neighbors"]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	refresh_roster(snapshot)
	RosterPagePresenter.refresh_details(self)
	_refresh_talent()
	RosterPagePresenter.refresh_equipment(self)
	present_npcs(snapshot)


func refresh_roster(snapshot: Dictionary) -> void:
	presentation = snapshot
	RosterPagePresenter.refresh_roster(self)


func keep_selection_visible() -> void:
	RosterPagePresenter.keep_selection_visible(self)


func finish_session_reset(snapshot: Dictionary) -> void:
	selected_hero = str(snapshot.catalog[0].id) if not snapshot.catalog.is_empty() else ""
	refs.search.text = ""
	roster_filter = 1
	roster_team = 0
	refs.filter.select(roster_filter)


func _number(value: int) -> String:
	return CopyFormat.amount_short_exact(value)


func _member_team(id: String) -> int:
	var teams: Array = presentation.get("teams", [])
	for index in teams.size():
		if Array(teams[index].get("ids", [])).has(id):
			return index
	return 0 if presentation.party.has(id) else -1


func _build_talent_block() -> void:
	# 组员把旅团档案重排成 Details/Journal/Body/Scroll/Content，节点名不再是 Dossier。
	# 所以按"属性值所在的父节点"定位，不按固定名字找 —— 以后再改名也不会挂错地方。
	var stats: Dictionary = refs.get("stat_values", {})
	var anchor: Node = stats.get("interval")
	var host: Node = refs.roster_browser.journal_view.content
	if host == null:
		return
	var block := VBoxContainer.new()
	block.name = "TalentBlock"
	block.add_theme_constant_override("separation", 2)
	block.add_child(HSeparator.new())
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 6)
	var title := Label.new()
	UI.set_copy(title, GameText.residence_ui("residence_page.build_talent_block.title_text"))
	title.theme_type_variation = "SectionLabel"
	title.add_theme_color_override("font_color", UI.ORANGE)
	heading.add_child(title)
	talent_attempt = Label.new()
	talent_attempt.mouse_filter = Control.MOUSE_FILTER_PASS
	talent_attempt.theme_type_variation = "CaptionLabel"
	talent_attempt.add_theme_color_override("font_color", UI.MUTED)
	talent_attempt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talent_attempt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(talent_attempt)
	talent_talisman_btn = Button.new()
	talent_talisman_btn.name = "TalentTalismanButton"
	UI.set_copy(talent_talisman_btn, GameText.residence_ui("residence_page.build_talent_block.talent_talisman_btn_text"))
	talent_talisman_btn.visible = false
	talent_talisman_btn.focus_mode = Control.FOCUS_NONE
	talent_talisman_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_tablet_button(talent_talisman_btn, 7.0, 2.0)
	talent_talisman_btn.add_theme_font_size_override("font_size", 11)
	talent_talisman_btn.pressed.connect(func():
		var tid := str(visual_members.get(selected_visual, ""))
		if not tid.is_empty():
			if ui_audio != null:
				ui_audio.play("seal", -14.0)
			action_requested.emit("bag_use", "reroll_talisman@" + tid))
	heading.add_child(talent_talisman_btn)
	block.add_child(heading)
	talent_rows = HBoxContainer.new()
	talent_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talent_rows.add_theme_constant_override("separation", 12)
	block.add_child(talent_rows)
	host.add_child(block)
	# 放在属性行（Hp/Atk/Def/Interval）之后、技能标题之前。
	var target := host.get_child_count() - 1
	if anchor != null:
		target = host.get_node("Attributes").get_index() + 1 if host.has_node("Attributes") else mini(target, anchor.get_parent().get_index() + 1)
	host.move_child(block, maxi(0, target))
	talent_block = block


## 天赋面板刷新。三项互相独立，各自标倍率 + 档位。
## 只画读数，不做任何"重掷"——天赋在招募那一刻就固定了。
func _refresh_talent() -> void:
	if talent_block == null or presentation.is_empty():
		return
	var talent_id := str(visual_members.get(selected_visual, ""))
	var data: Dictionary = presentation.members.get(talent_id, {})
	talent_block.visible = bool(data.get("owned", false))
	var talent: Dictionary = data.get("talent", {})
	var tiers: Dictionary = data.get("talent_tiers", {})
	var owned := bool(data.get("owned", false))
	var attempt := int(data.get("talent_attempt", 0))
	var talisman_qty := 0
	for s_raw in (presentation.get("bag", {}) as Dictionary).get("slots", []):
		if s_raw is Dictionary and String(s_raw.get("kind", "")) == "item" and String(s_raw.get("id", "")) == "reroll_talisman":
			talisman_qty = int(s_raw.get("qty", 0))
			break
	var locked_exp := false
	for t_raw in (presentation.get("bag", {}) as Dictionary).get("targets", []):
		if t_raw is Dictionary and String(t_raw.get("id", "")) == talent_id:
			locked_exp = bool(t_raw.get("locked", false))
			break
	if talent_talisman_btn != null:
		talent_talisman_btn.visible = owned and talisman_qty > 0
		if talent_talisman_btn.visible:
			UI.set_copy(talent_talisman_btn, GameText.residence_ui("residence_page.refresh_talent.talent_talisman_btn_text") % talisman_qty)
			talent_talisman_btn.disabled = locked_exp
	# 数值只在真的变了才重建节点，避免每次数值推送都重排一次详情列。
	var signature := JSON.stringify(talent) + str(attempt) + str(owned) + str(selected_hero) + ":" + str(talisman_qty) + ":" + str(locked_exp)
	if signature == talent_signature:
		return
	talent_signature = signature
	for child in talent_rows.get_children():
		talent_rows.remove_child(child)
		child.queue_free()
	for key in ["hp", "atk", "spd"]:
		var value := float(talent.get(key, 1.0))
		var t_col := _talent_color(value)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 5)
		row.set_meta("talent_value", value)
		row.set_meta("talent_color", t_col)
		var caption := Label.new()
		UI.set_copy(caption, {"hp": GameText.residence_ui("residence_page.refresh_talent.hp"), "atk": GameText.residence_ui("residence_page.refresh_talent.atk"), "spd": GameText.residence_ui("residence_page.refresh_talent.spd")}[key])
		caption.theme_type_variation = "CaptionLabel"
		caption.add_theme_color_override("font_color", Color("665644"))
		row.add_child(caption)
		var amount := Label.new()
		UI.set_copy(amount, "%+.0f%%" % ((value-1.0)*100.0) if not is_equal_approx(value,1.0) else GameText.residence_ui("residence_page.refresh_talent.amount_text"))
		amount.mouse_filter = Control.MOUSE_FILTER_PASS
		amount.theme_type_variation = "CaptionLabel"
		amount.add_theme_color_override("font_color", t_col)
		row.add_child(amount)
		talent_rows.add_child(row)
	talent_rows.queue_redraw()
	UI.set_copy(talent_attempt, "")


## 档位配色按组员的米色纸面重挑：原来的浅金/浅绿是给深色皮肤用的，
## 压在 ded0af 上几乎看不见。现在只用"深一档的同色系"表达强弱，靠明度差辨高低。
func _talent_color(value: float) -> Color:
	if value >= 1.12:
		return Color("9a5f27")
	if value > 1.005:
		return UI.GREEN
	if value < 0.995:
		return Color("9e4a38")
	return UI.MUTED


func handle_shortcut(event: InputEventKey, viewport: Viewport) -> bool:
	var focus_owner := viewport.gui_get_focus_owner()
	var kc := event.keycode
	var hall = hall_stage
	var browser = roster
	var drawer_was_open: bool = is_instance_valid(browser) and browser.has_method("is_drawer_open") and bool(browser.is_drawer_open())
	if kc == KEY_UP or kc == KEY_W:
		if hall.current_floor < hall.floor_count() - 1:
			hall.go_to_floor(hall.current_floor + 1, true)
			return true
		if hall.floor_count() > 1 and ui_audio != null:
			ui_audio.play_residence("locked_thud")
			return true
	elif kc == KEY_DOWN or kc == KEY_S:
		if hall.current_floor > 0:
			hall.go_to_floor(hall.current_floor - 1, true)
			return true
		if hall.floor_count() > 1 and ui_audio != null:
			ui_audio.play_residence("locked_thud")
			return true
	elif kc == KEY_LEFT or kc == KEY_A or kc == KEY_RIGHT or kc == KEY_D:
		var vids: Array[String] = hall.ordered_floor_visuals()
		if not vids.is_empty():
			var step := -1 if (kc == KEY_LEFT or kc == KEY_A) else 1
			var target_idx := 0
			if not drawer_was_open:
				target_idx = 0 if step > 0 else vids.size() - 1
			else:
				var cur_idx := vids.find(selected_visual)
				target_idx = (0 if step > 0 else vids.size() - 1) if cur_idx < 0 else posmod(cur_idx + step, vids.size())
			var target_vid: String = vids[target_idx]
			if drawer_was_open and target_vid == selected_visual:
				if ui_audio != null:
					ui_audio.play_residence("locked_thud")
			else:
				hall.play_reaction(target_vid)
				if ui_audio != null:
					ui_audio.play_residence("focus_tick" if drawer_was_open else "drawer_open")
				visual_shortcut_requested.emit(target_vid)
			return true
		if ui_audio != null:
			ui_audio.play_residence("locked_thud")
		return true
	elif InputActions.tab_step(event) != 0 or (kc == KEY_TAB and not (focus_owner is TabBar)):
		if drawer_was_open and browser.journal_tabs != null:
			var tabs: TabBar = browser.journal_tabs
			if tabs.tab_count >= 2:
				if not tabs.is_tab_disabled(1):
					if focus_owner != null and focus_owner is BaseButton:
						focus_owner.release_focus()
					tabs.current_tab = 1 - tabs.current_tab
				elif ui_audio != null:
					ui_audio.play_residence("locked_thud")
				return true
	elif (kc == KEY_SPACE or kc == KEY_ENTER) and not (focus_owner is BaseButton):
		if drawer_was_open:
			var tab_idx: int = browser.journal_tabs.current_tab if browser.journal_tabs != null else 0
			var btn: Button = refs.upgrade if tab_idx == 0 else refs.forge
			if btn != null and btn.visible:
				if not btn.disabled:
					if browser.has_method("pulse_action_button"):
						browser.pulse_action_button(tab_idx)
					btn.pressed.emit()
				else:
					if ui_audio != null:
						ui_audio.play_residence("locked_thud")
					if browser.has_method("nudge_blocked_action"):
						browser.nudge_blocked_action(tab_idx)
				return true
	return false
