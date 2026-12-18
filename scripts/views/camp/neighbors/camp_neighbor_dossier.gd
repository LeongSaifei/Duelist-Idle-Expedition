extends Control
## Rule-Breaking Bottom-Rising Japanese Lacquer Tea Table ("漆木茶案器物台") for the Teahouse Veranda!
## - Zero rectangular sidebar box & zero rectangular buttons!
## - Carved beveled dark-walnut horizontal tabletop (~836x156) rising from the bottom edge
## - Left tabletop: slightly angled handmade Washi Calling Card (1-char Hanko crest + 5 plum-blossom bond seals)
##   with a resting 3D miniature stab-bound Codex booklet (线装《邻里卷》)
## - Right tabletop: 3 to 5 free-shaped physical Japanese craft artifacts standing organically on the wood:
##     1. 朱漆印泥盒+圆木印 / 青瓷茶碗 (greet / poke)
##     2. 八角御神签筒 (free daily micro-game, shakes on hover!)
##     3. 打兔耳结菱形风吕敷包袱 (gift / Daily Wish with origami Noshi ribbon)
##     4. 靛绳和纸小卷轴 (conditional daily favor barter, unfurls on hover!)
##     5. 红绳悬垂五角实景绘马 (conditional weather/festival moment, sways like a real shrine plaque!)
## - Hovering any artifact floats a crisp handmade washi inspection slip directly above the object!

signal interact_requested(npc_id: String, verb: String)
signal keepsake_toggle_requested(keepsake_id: String)
signal codex_jump_requested(npc_id: String)
signal cycle_requested(direction: int)
signal close_requested

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const HoverPlacement = preload("res://scripts/views/shared/widgets/hover_placement.gd")
const Artifacts = preload("res://scripts/views/camp/neighbors/camp_tea_artifacts.gd")
const ArtifactBtn = preload("res://scripts/views/camp/neighbors/camp_tea_artifact_btn.gd")

const IVORY := Color("fbf1dc")
const WARM_SUB := Color("d6c1a0")
const INK := Color("34291f")
const MUTED := Color("73624e")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")
const SEAL := Color("b03f2c")
const SEAL_HI := Color("de5b45")
const INDIGO_HI := Color("7ba6d4")
const BAMBOO_HI := Color("a8cc93")
const SPOIL_COPY := {"resident": "spoil.resident", "artisan": "spoil.artisan", "elder": "spoil.elder", "pet": "spoil.pet"}

static var CREST_GLYPHS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/npc_interactions.json").data["camp_neighbor_dossier.crest_glyphs"])

const LevelBadge = preload("res://scripts/views/shared/widgets/level_badge.gd")

var current_id := ""
var motion_enabled := true
var _crest_char := GameText.npc_interactions("camp_neighbor_dossier.crest_char")
var _bond_level := 0
var _bond_frac := 0.0
var _moment_key := ""
var _festival_occ := ""
var _last_snapshot: Dictionary = {}
var _last_env: Dictionary = {}
var _tea_rem := CampNpcs.TEA_SPIRIT_MAX
var _tea_max := CampNpcs.TEA_SPIRIT_MAX
var _beads_rect := Rect2()
var _beads_hovered := false
var _hovered_artifact: ArtifactBtn = null
var _revealed_artifacts: Array = []
var _bond_hovered := false
var _bond_perk_text := ""

var _table_bg: Control
var _crest_canvas: Control
var _name_label: Label
var _sub_label: Label
var _seals_canvas: Control
var _bond_title_label: LevelBadge
var _bond_rank_sub: Label
var _footer_hint: Label
var _keepsake_toggle_btn: Button
var _current_keepsake_id := ""
var _divorce_btn: Button
var _divorce_armed := false
var _beads_hit: Control

var _artifact_tray: HBoxContainer
var _festival_btn: ArtifactBtn
var _greet_btn: ArtifactBtn
var _play_btn: ArtifactBtn
var _gift_btn: ArtifactBtn
var _bag_gift_btn: ArtifactBtn
var _bag_gift_popup: PopupMenu
var _stroll_btn: ArtifactBtn
var _favor_btn: ArtifactBtn
var _moment_btn: ArtifactBtn
var _toast_btn: ArtifactBtn
var _lesson_btn: ArtifactBtn
var _rumor_btn: ArtifactBtn
var _charm_btn: ArtifactBtn
var _keepsake_btn: ArtifactBtn
var _date_btn: ArtifactBtn
var _marry_btn: ArtifactBtn
var _spouse_gift_btn: ArtifactBtn
var _birthday_btn: ArtifactBtn
var _story_btn: ArtifactBtn
var _codex_btn: ArtifactBtn
var _hover_overlay: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			close_requested.emit()
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_requested.emit(-1)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_requested.emit(1)
			accept_event()


func _ready() -> void:
	# 1. Carved beveled Japanese Dark-Walnut Lacquer Tea Table ("漆木茶案") backdrop
	_table_bg = Control.new()
	_table_bg.name = "LacquerTabletop"
	_table_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_table_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table_bg.draw.connect(_draw_lacquer_tabletop)
	add_child(_table_bg)

	# 2. Left Zone: Handmade Washi Calling Card ("和纸名刺") resting on the walnut deck
	var card_box := Control.new()
	card_box.name = "WashiCallingCard"
	card_box.position = Vector2(26, 20)
	card_box.size = Vector2(236, 118)
	card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_box)

	var card_v := VBoxContainer.new()
	card_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_v.offset_left = 10
	card_v.offset_top = 8
	card_v.offset_right = -10
	card_v.offset_bottom = -8
	UI.set_spacing(card_v, 6)
	card_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_box.add_child(card_v)

	# Calling card header: 1-char Hanko crest + Name + Role
	var hdr := HBoxContainer.new()
	UI.set_spacing(hdr, 8)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_v.add_child(hdr)

	_crest_canvas = Control.new()
	_crest_canvas.name = "NeighborCrest"
	_crest_canvas.custom_minimum_size = Vector2(28, 28)
	_crest_canvas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_crest_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest_canvas.draw.connect(_draw_hanko_crest)
	hdr.add_child(_crest_canvas)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.set_spacing(title_col, 0)
	title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(title_col)

	_name_label = Label.new()
	_name_label.name = "NeighborName"
	Typography.apply(_name_label, &"heading")
	UI.set_ink(_name_label, INK)
	title_col.add_child(_name_label)

	_sub_label = Label.new()
	_sub_label.name = "NeighborRole"
	Typography.apply(_sub_label, &"caption", 11)
	UI.set_ink(_sub_label, MUTED)
	title_col.add_child(_sub_label)

	# 5 Plum-Blossom Lacquer Bond Seals row
	var seal_row := HBoxContainer.new()
	UI.set_spacing(seal_row, 4)
	seal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_v.add_child(seal_row)

	_seals_canvas = Control.new()
	_seals_canvas.name = "BondSeals"
	_seals_canvas.custom_minimum_size = Vector2(138, 26)
	_seals_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seals_canvas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seals_canvas.draw.connect(_draw_bond_seals)
	seal_row.add_child(_seals_canvas)

	var rank_col := VBoxContainer.new()
	rank_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rank_col.add_theme_constant_override("separation", -1)
	rank_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal_row.add_child(rank_col)

	_bond_title_label = LevelBadge.new()
	_bond_title_label.name = "BondTitle"
	_bond_title_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_bond_title_label.set_number_size(13)
	_bond_title_label.set_ink(SEAL)
	_bond_title_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_bond_title_label.mouse_entered.connect(func():
		_bond_hovered = true
		if is_instance_valid(_hover_overlay):
			_hover_overlay.queue_redraw())
	_bond_title_label.mouse_exited.connect(func():
		_bond_hovered = false
		if is_instance_valid(_hover_overlay):
			_hover_overlay.queue_redraw())
	rank_col.add_child(_bond_title_label)

	_bond_rank_sub = Label.new()
	_bond_rank_sub.name = "BondRankSub"
	_bond_rank_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Typography.apply(_bond_rank_sub, &"caption", 11)
	UI.set_ink(_bond_rank_sub, MUTED)
	rank_col.add_child(_bond_rank_sub)

	# Quiet bottom warmth stamp + keepsake quick-toggle + discreet 2-click peaceful divorce link (spouse only) on the washi calling card
	var foot_row := HBoxContainer.new()
	UI.set_spacing(foot_row, 4)
	card_v.add_child(foot_row)

	_footer_hint = Label.new()
	_footer_hint.name = "FooterHint"
	_footer_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_hint.clip_text = true
	_footer_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(_footer_hint, &"caption", 11)
	UI.set_ink(_footer_hint, Color("85725c"))
	foot_row.add_child(_footer_hint)

	var make_foot_btn := func(b_name: String, col_idle: Color, col_hi: Color, col_down: Color) -> Button:
		var b := Button.new()
		b.name = b_name
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		Typography.apply(b, &"caption", 11)
		for kv in [["font_color", col_idle], ["font_hover_color", col_hi], ["font_pressed_color", col_down]]:
			b.add_theme_color_override(String(kv[0]), kv[1])
		b.hide()
		foot_row.add_child(b)
		return b

	_keepsake_toggle_btn = make_foot_btn.call("KeepsakeToggleAction", Color("7a5828"), Color("a87228"), Color("61441e"))
	_keepsake_toggle_btn.pressed.connect(func():
		if not _current_keepsake_id.is_empty():
			keepsake_toggle_requested.emit(_current_keepsake_id))

	_divorce_btn = make_foot_btn.call("DivorceAction", Color("9c6a5a"), SEAL, SEAL)
	_divorce_btn.pressed.connect(func():
		if current_id.is_empty():
			return
		if not _divorce_armed:
			_divorce_armed = true
			UI.set_copy(_divorce_btn, GameText.npc_interactions("camp_neighbor_dossier.divorce.armed"))
			UI.set_ink(_divorce_btn, SEAL)
			return
		_divorce_armed = false
		UI.set_copy(_divorce_btn, GameText.npc_interactions("camp_neighbor_dossier.divorce.idle"))
		UI.set_ink(_divorce_btn, Color("9c6a5a"))
		interact_requested.emit(current_id, "divorce"))

	# 2b. Miniature 3D Stab-Bound Codex Booklet resting right beside the Washi Calling Card (0-cost -> no slip!)
	_codex_btn = ArtifactBtn.new()
	_codex_btn.name = "OpenNeighborCodex"
	_codex_btn.position = Vector2(266, 40)
	_codex_btn.size = Vector2(72, 88)
	_codex_btn.configure_artifact("codex_book", GameText.npc_interactions("camp_npcs.action_plain_ui.codex.caption"), "", GOLD_HI, GameText.npc_interactions("camp_npcs.action_plain_ui.codex.detail"), "normal", null, [])
	_codex_btn.hover_detail_changed.connect(_on_artifact_hover_changed)
	_codex_btn.pressed.connect(func():
		if not current_id.is_empty():
			codex_jump_requested.emit(current_id))
	add_child(_codex_btn)

	# 3. Right Tabletop Zone: Free-Shaped Physical Artifacts Resting on the Dark-Walnut Lacquer Deck!
	_artifact_tray = HBoxContainer.new()
	_artifact_tray.name = "ArtifactTray"
	_artifact_tray.position = Vector2(342, 24)
	_artifact_tray.size = Vector2(490, 114)
	_artifact_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_spacing(_artifact_tray, 8)
	add_child(_artifact_tray)

	_festival_btn = _make_artifact_slot("FestivalAction", Vector2(76, 108))
	_festival_btn.pressed.connect(func():
		if not current_id.is_empty() and not _festival_occ.is_empty():
			_festival_btn.trigger_pulse()
			interact_requested.emit(current_id, "festival:" + _festival_occ))
	_festival_btn.hide()
	_artifact_tray.add_child(_festival_btn)

	_greet_btn = _make_artifact_slot("GreetAction", Vector2(78, 108))
	_greet_btn.pressed.connect(func():
		if not current_id.is_empty():
			_greet_btn.trigger_pulse()
			var verb := "wake" if _greet_btn.artifact_kind == "wake_bell" else "greet"
			interact_requested.emit(current_id, verb))
	_artifact_tray.add_child(_greet_btn)

	_play_btn = _make_artifact_slot("PlayAction", Vector2(76, 108))
	_play_btn.pressed.connect(func():
		if not current_id.is_empty():
			_play_btn.trigger_pulse()
			interact_requested.emit(current_id, "play"))
	_artifact_tray.add_child(_play_btn)

	_gift_btn = _make_artifact_slot("GiftAction", Vector2(82, 108))
	_gift_btn.pressed.connect(func():
		if not current_id.is_empty():
			_gift_btn.trigger_pulse()
			interact_requested.emit(current_id, "gift"))
	_artifact_tray.add_child(_gift_btn)

	_bag_gift_btn = _make_artifact_slot("BagGiftAction", Vector2(74, 108))
	_bag_gift_btn.pressed.connect(_open_bag_gift_menu)
	_bag_gift_btn.hide()
	_artifact_tray.add_child(_bag_gift_btn)

	_bag_gift_popup = PopupMenu.new()
	_bag_gift_popup.name = "TeaTableBagGiftMenu"
	_bag_gift_popup.id_pressed.connect(_on_bag_gift_selected)
	add_child(_bag_gift_popup)

	_stroll_btn = _make_artifact_slot("StrollAction", Vector2(74, 108))
	_stroll_btn.pressed.connect(func():
		if not current_id.is_empty():
			_stroll_btn.trigger_pulse()
			interact_requested.emit(current_id, "stroll"))
	_stroll_btn.hide()
	_artifact_tray.add_child(_stroll_btn)

	_favor_btn = _make_artifact_slot("FavorAction", Vector2(76, 108))
	_favor_btn.pressed.connect(func():
		if not current_id.is_empty():
			_favor_btn.trigger_pulse()
			interact_requested.emit(current_id, "favor"))
	_favor_btn.hide()
	_artifact_tray.add_child(_favor_btn)

	_moment_btn = _make_artifact_slot("MomentAction", Vector2(80, 108))
	_moment_btn.pressed.connect(func():
		if not current_id.is_empty() and not _moment_key.is_empty():
			_moment_btn.trigger_pulse()
			interact_requested.emit(current_id, "moment:" + _moment_key))
	_moment_btn.hide()
	_artifact_tray.add_child(_moment_btn)

	_toast_btn = _make_artifact_slot("ToastAction", Vector2(76, 108))
	_toast_btn.pressed.connect(func():
		if not current_id.is_empty():
			_toast_btn.trigger_pulse()
			interact_requested.emit(current_id, "toast"))
	_toast_btn.hide()
	_artifact_tray.add_child(_toast_btn)

	_lesson_btn = _make_artifact_slot("LessonAction", Vector2(76, 108))
	_lesson_btn.pressed.connect(func():
		if not current_id.is_empty():
			_lesson_btn.trigger_pulse()
			interact_requested.emit(current_id, "lesson"))
	_lesson_btn.hide()
	_artifact_tray.add_child(_lesson_btn)

	_rumor_btn = _make_artifact_slot("RumorAction", Vector2(76, 108))
	_rumor_btn.pressed.connect(func():
		if not current_id.is_empty():
			_rumor_btn.trigger_pulse()
			interact_requested.emit(current_id, "rumor"))
	_rumor_btn.hide()
	_artifact_tray.add_child(_rumor_btn)

	_charm_btn = _make_artifact_slot("CharmAction", Vector2(76, 108))
	_charm_btn.pressed.connect(func():
		if not current_id.is_empty():
			_charm_btn.trigger_pulse()
			interact_requested.emit(current_id, "charm"))
	_charm_btn.hide()
	_artifact_tray.add_child(_charm_btn)

	_keepsake_btn = _make_artifact_slot("KeepsakeAction", Vector2(82, 108))
	_keepsake_btn.pressed.connect(func():
		if not current_id.is_empty():
			_keepsake_btn.trigger_pulse()
			interact_requested.emit(current_id, "keepsake"))
	_keepsake_btn.hide()
	_artifact_tray.add_child(_keepsake_btn)

	_date_btn = _make_artifact_slot("DateAction", Vector2(78, 108))
	_date_btn.pressed.connect(func():
		if not current_id.is_empty():
			_date_btn.trigger_pulse()
			interact_requested.emit(current_id, "date_open"))
	_date_btn.hide()
	_artifact_tray.add_child(_date_btn)

	_marry_btn = _make_artifact_slot("MarryAction", Vector2(82, 108))
	_marry_btn.pressed.connect(func():
		if not current_id.is_empty():
			_marry_btn.trigger_pulse()
			interact_requested.emit(current_id, "marry"))
	_marry_btn.hide()
	_artifact_tray.add_child(_marry_btn)

	_spouse_gift_btn = _make_artifact_slot("SpouseGiftAction", Vector2(82, 108))
	_spouse_gift_btn.pressed.connect(func():
		if not current_id.is_empty():
			_spouse_gift_btn.trigger_pulse()
			interact_requested.emit(current_id, "spouse_gift"))
	_spouse_gift_btn.hide()
	_artifact_tray.add_child(_spouse_gift_btn)

	_birthday_btn = _make_artifact_slot("BirthdayAction", Vector2(78, 108))
	_birthday_btn.pressed.connect(func():
		if not current_id.is_empty():
			_birthday_btn.trigger_pulse()
			interact_requested.emit(current_id, "birthday"))
	_birthday_btn.hide()
	_artifact_tray.add_child(_birthday_btn)

	_story_btn = _make_artifact_slot("StoryAction", Vector2(78, 108))
	_story_btn.pressed.connect(func():
		if not current_id.is_empty():
			_story_btn.trigger_pulse()
			interact_requested.emit(current_id, "story_open"))
	_story_btn.hide()
	_artifact_tray.add_child(_story_btn)

	# 4. Tea-Spirit 6 celadon beads hover hotspot inlaid along the top-right walnut rim (no redundant × close pin!)
	_beads_hit = Control.new()
	_beads_hit.name = "TeaSpiritBeads"
	_beads_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_beads_hit.mouse_entered.connect(func():
		_beads_hovered = true
		if is_instance_valid(_hover_overlay):
			_hover_overlay.queue_redraw())
	_beads_hit.mouse_exited.connect(func():
		_beads_hovered = false
		if is_instance_valid(_hover_overlay):
			_hover_overlay.queue_redraw())
	add_child(_beads_hit)

	# 5. Floating Minimalist Washi Cost Chip Overlay (renders cleanly above the hovered artifact!)
	_hover_overlay = Control.new()
	_hover_overlay.name = "ArtifactHoverOverlay"
	_hover_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hover_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_overlay.z_index = 10
	_hover_overlay.draw.connect(_draw_hover_slip)
	add_child(_hover_overlay)

	resized.connect(_layout_table_zones)
	_layout_table_zones()


func _make_artifact_slot(node_name: String, min_sz: Vector2) -> ArtifactBtn:
	var btn := ArtifactBtn.new()
	btn.name = node_name
	btn.custom_minimum_size = min_sz
	btn.pixel_scale = 1.75
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.hover_detail_changed.connect(_on_artifact_hover_changed)
	return btn


func _all_tray_buttons() -> Array[ArtifactBtn]:
	return [_birthday_btn, _festival_btn, _story_btn, _greet_btn, _play_btn, _gift_btn, _bag_gift_btn, _stroll_btn, _favor_btn, _moment_btn, _toast_btn, _lesson_btn, _rumor_btn, _charm_btn, _keepsake_btn, _date_btn, _marry_btn, _spouse_gift_btn]


func _reveal_artifact(btn: ArtifactBtn) -> void:
	btn.show()
	if not _revealed_artifacts.has(btn):
		_revealed_artifacts.append(btn)


func _layout_table_zones() -> void:
	if size.x < 300.0:
		return
	if _artifact_tray != null:
		var vis_count := 0
		for b in _all_tray_buttons():
			if b != null and b.visible:
				vis_count += 1
		var sep := 22 if vis_count <= 3 else (12 if vis_count == 4 else (7 if vis_count == 5 else (4 if vis_count == 6 else (2 if vis_count <= 10 else 1))))
		var avail_w := maxf(220.0, size.x - 366.0)
		var fit_w := floorf((avail_w - float(maxi(0, vis_count - 1)) * float(sep)) / float(maxi(1, vis_count)))
		var slot_w := clampf(fit_w, 32.0, 80.0)
		var pscale := 1.75 if vis_count <= 6 else (1.55 if vis_count == 7 else (1.40 if vis_count <= 9 else (1.25 if vis_count <= 11 else 1.10)))
		for b in _all_tray_buttons():
			if b != null:
				b.custom_minimum_size = Vector2(slot_w, 108.0)
				b.pixel_scale = pscale
		_artifact_tray.add_theme_constant_override("separation", sep)
		_artifact_tray.position = Vector2(342.0, 28.0)
		_artifact_tray.size = Vector2(avail_w, 110.0)
	if is_instance_valid(_table_bg):
		_table_bg.queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for b in _all_tray_buttons():
		if b != null:
			b.set_motion_enabled(enabled)
	if _codex_btn != null:
		_codex_btn.set_motion_enabled(enabled)


func set_hovered_artifact_for_preview(btn: ArtifactBtn) -> void:
	_hovered_artifact = btn
	_beads_hovered = false
	if is_instance_valid(_hover_overlay):
		_hover_overlay.queue_redraw()


func _on_artifact_hover_changed(btn: Button, active: bool) -> void:
	if active:
		_hovered_artifact = btn as ArtifactBtn
	elif _hovered_artifact == btn:
		_hovered_artifact = null
	if is_instance_valid(_hover_overlay):
		_hover_overlay.queue_redraw()


func _costs_affordable(costs: Array) -> bool:
	for raw in costs:
		if raw is Dictionary and not bool(raw.get("affordable", true)):
			return false
	return true


func present_neighbor(full_snapshot: Dictionary, npc_id: String, env := {}, new_daylight := Vector3.ZERO) -> void:
	if current_id != npc_id:
		_divorce_armed = false
		if _divorce_btn != null:
			UI.set_copy(_divorce_btn, GameText.npc_interactions("camp_neighbor_dossier.divorce.idle"))
			UI.set_ink(_divorce_btn, Color("9c6a5a"))
	current_id = npc_id
	_last_snapshot = full_snapshot
	_last_env = env.duplicate()
	var data: Dictionary = full_snapshot.get("camp_npcs", {})
	var by_id: Dictionary = data.get("by_id", {})
	var info: Dictionary = by_id.get(npc_id, {})
	if info.is_empty():
		return
	_tea_max = int(data.get("tea_spirit_max", CampNpcs.TEA_SPIRIT_MAX))
	_tea_rem = int(data.get("tea_spirit_remaining", _tea_max))

	_crest_char = String(CREST_GLYPHS.get(npc_id, GameText.npc_interactions("camp_neighbor_dossier.crest_char")))
	_crest_canvas.queue_redraw()

	UI.set_copy(_name_label, String(info.get("name", "")))
	UI.set_copy(_sub_label, String(info.get("title", "")))

	var pts := int(info.get("bond", 0))
	_bond_level = clampi(int(info.get("bond_level", 0)), 0, 5)
	var fl := int(info.get("bond_floor", 0))
	var nxt := int(info.get("bond_next", 20))
	var is_max := bool(info.get("bond_max", false))
	_bond_frac = 1.0 if is_max else clampf(float(pts - fl) / float(maxi(1, nxt - fl)), 0.0, 1.0)
	_bond_title_label.set_level(_bond_level, String(info.get("bond_title", GameText.npc_interactions("camp_neighbor_dossier.present_neighbor.bond_title_label_text"))))
	var perks: Dictionary = data.get("production_perks", {})
	var group := String(info.get("group", ""))
	var perk_key: String = SPOIL_COPY.get(group, "")
	_bond_perk_text = GameText.npc_interactions(perk_key) % int(perks[group]) if not perk_key.is_empty() and perks.has(group) else ""
	if _bond_hovered and is_instance_valid(_hover_overlay):
		_hover_overlay.queue_redraw()
	UI.set_copy(_bond_rank_sub, "")
	_bond_rank_sub.hide()
	_seals_canvas.queue_redraw()

	# Curate optional extra slots; slots not revealed this pass hide at the end so a hovered artifact keeps its hover state.
	_revealed_artifacts.clear()
	_festival_occ = ""
	if _divorce_btn != null:
		var sp_now := bool(info.get("is_spouse", false))
		_divorce_btn.visible = sp_now
		if not sp_now:
			_divorce_armed = false
			UI.set_copy(_divorce_btn, GameText.npc_interactions("camp_neighbor_dossier.divorce.idle"))
			UI.set_ink(_divorce_btn, Color("9c6a5a"))

	var sched := CampNpcs.current_schedule_for(npc_id, env, new_daylight)
	var asleep := bool(sched.get("sleeping", false)) and not bool(info.get("woken_today", false))

	if asleep:
		_play_btn.hide()
		_gift_btn.hide()
		_reveal_artifact(_greet_btn)
		_greet_btn.disabled = false
		var wake_costs := CampNpcs.action_cost_items(npc_id, "wake", full_snapshot)
		var wake_ui := CampNpcs.action_plain_ui(npc_id, "wake", full_snapshot, "veranda", env)
		_greet_btn.configure_artifact("wake_bell", String(wake_ui.caption), "", SEAL_HI, String(wake_ui.detail), "normal", null, wake_costs)
	else:
		_reveal_artifact(_play_btn)
		_reveal_artifact(_gift_btn)
		_reveal_artifact(_greet_btn)

		# 1. Greet Artifact: Cinnabar Inkpad + Round Hanko Seal -> Celadon Teacup (free repeat poke!)
		var greeted_today := bool(info.get("greeted_today", false))
		var greet_costs := CampNpcs.action_cost_items(npc_id, "greet", full_snapshot)
		var greet_ui := CampNpcs.action_plain_ui(npc_id, "greet", full_snapshot, "veranda", env)
		if greeted_today:
			_greet_btn.disabled = false
			_greet_btn.configure_artifact("teacup_poke", String(greet_ui.caption), "", BAMBOO_HI, String(greet_ui.detail), "normal", null, [])
		else:
			_greet_btn.disabled = not _costs_affordable(greet_costs)
			_greet_btn.configure_artifact("seal_hanko", String(greet_ui.caption), "", SEAL_HI, String(greet_ui.detail), "normal", null, greet_costs, "", greet_ui.get("reward_amounts", {}))

		# 2. Play Artifact: Octagonal Cedar Omikuji Cylinder
		var played_today := bool(info.get("played_today", false))
		var play_costs := CampNpcs.action_cost_items(npc_id, "play", full_snapshot)
		var play_ui := CampNpcs.action_plain_ui(npc_id, "play", full_snapshot, "veranda", env)
		if played_today:
			_play_btn.disabled = true
			_play_btn.configure_artifact("omikuji_box", String(play_ui.caption), "", MUTED, String(play_ui.detail), "disabled", null, [])
		else:
			_play_btn.disabled = not _costs_affordable(play_costs)
			_play_btn.configure_artifact("omikuji_box", String(play_ui.caption), "", BAMBOO_HI, String(play_ui.detail), "normal", null, play_costs, String(play_ui.get("reward", "")), play_ui.get("reward_amounts", {}), play_ui.get("reward_options", {}))

		# 3. Gift Artifact: Knotted Diamond Furoshiki Cloth Parcel (brocade + Noshi tag signifies Wish!)
		var gifted_today := bool(info.get("gifted_today", false))
		var wish_pending := bool(info.get("wish_pending", false))
		var gift_costs := CampNpcs.action_cost_items(npc_id, "gift", full_snapshot)
		var wish_icon_key := String(info.get("wish_icon", "coin"))
		var gift_ui := CampNpcs.action_plain_ui(npc_id, "gift", full_snapshot, "veranda", env)
		if gifted_today:
			_gift_btn.disabled = true
			_gift_btn.configure_artifact("furoshiki_bundle", String(gift_ui.caption), "", MUTED, String(gift_ui.detail), "disabled", null, [])
		else:
			_gift_btn.disabled = not _costs_affordable(gift_costs)
			_gift_btn.configure_artifact(
				"furoshiki_bundle", String(gift_ui.caption), "", GOLD_HI if wish_pending else WARM_SUB, String(gift_ui.detail),
				"wish" if wish_pending else "normal", UIIcons.texture_at(wish_icon_key, 18), gift_costs, "", gift_ui.get("reward_amounts", {})
			)

		# 0a. Birthday Celebration Artifact (0 Tea Spirit, guaranteed signature trinket on NPC's camp-calendar birthday!)
		if bool(info.get("is_birthday_today", false)):
			var bdone := bool(info.get("birthday_done_today", false))
			var bui := CampNpcs.action_plain_ui(npc_id, "birthday", full_snapshot, "veranda", env)
			_reveal_artifact(_birthday_btn)
			_birthday_btn.disabled = bdone
			_birthday_btn.configure_artifact("birthday_mochi", String(bui.caption), "", MUTED if bdone else Color("ffb4c4"), String(bui.detail), "disabled" if bdone else "normal", null, [], "", bui.get("reward_amounts", {}))

		# 0b. 3-Act Personal Story Arc Artifact (0 Tea Spirit, opens Dual-Fold Washi Story Folio!)
		if bool(info.get("story_available", false)):
			var sui := CampNpcs.action_plain_ui(npc_id, "story", full_snapshot, "veranda", env)
			_reveal_artifact(_story_btn)
			_story_btn.disabled = false
			_story_btn.configure_artifact("story_scroll", String(sui.caption), "", GOLD_HI, String(sui.detail), "normal", null, [])

		# 0. Dedicated Festival-Exclusive Interaction Button (ALWAYS visible during any of the 12 festivals, 0 Tea Spirit!)
		_festival_occ = CampNpcs.active_festival_id(env, full_snapshot)
		if not _festival_occ.is_empty():
			var fspec_occ := CampNpcs.Festivals.festival_spec(_festival_occ)
			var f_done := bool(info.get("festival_done_today", false))
			var fui_occ := CampNpcs.action_plain_ui(npc_id, "festival", full_snapshot, "veranda", env)
			var fpal := "%s|%s" % [String(fspec_occ.get("accent", "d94e34")), String(fspec_occ.get("trim", "fae088"))]
			_reveal_artifact(_festival_btn)
			if f_done:
				_festival_btn.disabled = true
				_festival_btn.configure_artifact("festival_lantern", String(fui_occ.caption), "", MUTED, String(fui_occ.detail), "disabled", null, [])
			else:
				_festival_btn.disabled = false
				_festival_btn.configure_artifact("festival_lantern", String(fui_occ.caption), "", GOLD_HI, String(fui_occ.detail), fpal, null, [], "", fui_occ.get("reward_amounts", {}))

		# 3b. Bag Gift / Trinket / Festival Gift Shortcut directly on Tea Table!
		var owned_gifts := _owned_bag_gifts()
		if not owned_gifts.is_empty():
			_reveal_artifact(_bag_gift_btn)
			_bag_gift_btn.disabled = false
			var best_ico: Texture2D = UIIcons.item_at(String((owned_gifts[0] as Dictionary).get("icon_id", "uji_tea_box")), 18)
			var bgui := CampNpcs.action_plain_ui(npc_id, "bag_gift", full_snapshot, "veranda", env)
			_bag_gift_btn.configure_artifact("furoshiki_bundle", String(bgui.caption), "", GOLD_HI, String(bgui.detail), "wish", best_ico, [])

		# 4. Curated Extra Verbs on the Lacquer Tea Table (richer daily options without displacing festival / keepsake / romance!)
		var can_claim_keepsake := bool(info.get("keepsake_claimable", false))
		var is_spouse_now := bool(info.get("is_spouse", false))
		var can_marry_now := bool(info.get("can_marry", false))
		var rom_unlocked := bool(info.get("romance_unlocked", false))
		var can_offer_charm := (not can_marry_now) and _bond_level >= CampNpcs.CHARM_BOND_LEVEL and not bool(data.get("charm_claimed_today", false))
		var reserved := (1 if can_claim_keepsake else 0) + (1 if can_offer_charm else 0) + (1 if (can_marry_now or is_spouse_now or rom_unlocked) else 0)
		var max_ex := 1 if (not _festival_occ.is_empty() and reserved >= 2) else maxi(1, 3 - reserved)
		var has_favor := bool(info.get("has_favor", false))
		var moment := CampNpcs.active_moment_for(npc_id, env)
		# Avoid duplicating an occasion moment when the dedicated Festival Lantern button is already active!
		if not _festival_occ.is_empty() and String(moment.get("key", "")).begins_with("occasion:"):
			moment = {}
		var has_moment := not moment.is_empty()
		_moment_key = String(moment.get("key", "")) if has_moment else ""
		var extras: Array[String] = []
		if max_ex > 0:
			extras = CampNpcs.curated_extra_verbs(npc_id, has_favor, has_moment, max_ex, _bond_level)

		if can_claim_keepsake:
			_reveal_artifact(_keepsake_btn)
			_keepsake_btn.disabled = false
			var kui := CampNpcs.action_plain_ui(npc_id, "keepsake", full_snapshot, "veranda", env)
			_keepsake_btn.configure_artifact("keepsake_box", String(kui.caption), "", GOLD_HI, String(kui.detail), "normal", null, [], String(kui.get("reward", "")))

		if can_marry_now:
			_reveal_artifact(_marry_btn)
			_marry_btn.disabled = false
			var mry_ui := CampNpcs.action_plain_ui(npc_id, "marry", full_snapshot, "veranda", env)
			_marry_btn.configure_artifact("red_knot", String(mry_ui.caption), "", SEAL_HI, String(mry_ui.detail), "normal", null, [])
		elif is_spouse_now:
			var sg_ready := bool(info.get("spouse_gift_ready", false))
			var sg_ui := CampNpcs.action_plain_ui(npc_id, "spouse_gift", full_snapshot, "veranda", env)
			_reveal_artifact(_spouse_gift_btn)
			_spouse_gift_btn.disabled = not sg_ready
			_spouse_gift_btn.configure_artifact("spouse_box", String(sg_ui.caption), "", GOLD_HI if sg_ready else MUTED, String(sg_ui.detail), "normal" if sg_ready else "disabled", null, [])
		elif rom_unlocked:
			var d_done := bool(info.get("date_done_today", false))
			var d_costs := CampNpcs.action_cost_items(npc_id, "date", full_snapshot)
			var dui := CampNpcs.action_plain_ui(npc_id, "date", full_snapshot, "veranda", env)
			_reveal_artifact(_date_btn)
			if d_done:
				_date_btn.disabled = true
				_date_btn.configure_artifact("romance_fan", String(dui.caption), "", MUTED, String(dui.detail), "disabled", null, [])
			else:
				_date_btn.disabled = not _costs_affordable(d_costs)
				_date_btn.configure_artifact("romance_fan", String(dui.caption), "", Color("f598a4"), String(dui.detail), "normal", null, d_costs)

		if can_offer_charm:
			var cspec := CampNpcs.charm_spec_of(npc_id)
			var ccosts := CampNpcs.action_cost_items(npc_id, "charm", full_snapshot)
			var cui := CampNpcs.action_plain_ui(npc_id, "charm", full_snapshot, "veranda", env)
			var pal := "%s|%s" % [String(cspec.get("palette_main", "b53e2e")), String(cspec.get("palette_trim", "f4d47c"))]
			_reveal_artifact(_charm_btn)
			_charm_btn.disabled = not _costs_affordable(ccosts)
			_charm_btn.configure_artifact("omamori_charm", String(cui.caption), "", GOLD_HI, String(cui.detail), pal, null, ccosts, String(cui.get("reward", "")))

		for ev_name in extras:
			match ev_name:
				"stroll":
					_reveal_artifact(_stroll_btn)
					var st_done := bool(info.get("stroll_done_today", false))
					var st_costs := CampNpcs.action_cost_items(npc_id, "stroll", full_snapshot)
					var st_ui := CampNpcs.action_plain_ui(npc_id, "stroll", full_snapshot, "veranda", env)
					if st_done:
						_stroll_btn.disabled = true
						_stroll_btn.configure_artifact("stroll_parasol", String(st_ui.caption), "", MUTED, String(st_ui.detail), "disabled", null, [])
					else:
						_stroll_btn.disabled = not _costs_affordable(st_costs)
						_stroll_btn.configure_artifact("stroll_parasol", String(st_ui.caption), "", BAMBOO_HI, String(st_ui.detail), "normal", null, st_costs, "", st_ui.get("reward_amounts", {}))
				"favor":
					_reveal_artifact(_favor_btn)
					var favor_done := bool(info.get("favor_done_today", false))
					var fcosts := CampNpcs.action_cost_items(npc_id, "favor", full_snapshot)
					var fui := CampNpcs.action_plain_ui(npc_id, "favor", full_snapshot, "veranda", env)
					if favor_done:
						_favor_btn.disabled = true
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", MUTED, String(fui.detail), "disabled", null, [])
					else:
						_favor_btn.disabled = not _costs_affordable(fcosts)
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", INDIGO_HI, String(fui.detail), "normal", null, fcosts, "", fui.get("reward_amounts", {}))
				"moment":
					_reveal_artifact(_moment_btn)
					var ema_v := String(moment.get("ema_variant", _moment_key))
					var moment_done := bool(info.get("moment_done_today", false))
					var mcosts := CampNpcs.action_cost_items(npc_id, "moment", full_snapshot)
					var mui := CampNpcs.action_plain_ui(npc_id, "moment", full_snapshot, "veranda", env)
					if moment_done:
						_moment_btn.disabled = true
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", MUTED, String(mui.detail), "disabled", null, [])
					else:
						_moment_btn.disabled = not _costs_affordable(mcosts)
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", GOLD_HI, String(mui.detail), ema_v, null, mcosts, String(mui.get("reward", "")), mui.get("reward_amounts", {}), mui.get("reward_options", {}))
				"toast":
					_reveal_artifact(_toast_btn)
					var tdone := bool(info.get("toasted_today", false))
					var tcosts := CampNpcs.action_cost_items(npc_id, "toast", full_snapshot)
					var tui := CampNpcs.action_plain_ui(npc_id, "toast", full_snapshot, "veranda", env)
					if tdone:
						_toast_btn.disabled = true
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", MUTED, String(tui.detail), "disabled", null, [])
					else:
						_toast_btn.disabled = not _costs_affordable(tcosts)
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", SEAL_HI, String(tui.detail), "normal", null, tcosts, String(tui.get("reward", "")), tui.get("reward_amounts", {}), tui.get("reward_options", {}))
				"lesson":
					_reveal_artifact(_lesson_btn)
					var ldone := bool(info.get("lesson_done_today", false))
					var lcosts := CampNpcs.action_cost_items(npc_id, "lesson", full_snapshot)
					var lui := CampNpcs.action_plain_ui(npc_id, "lesson", full_snapshot, "veranda", env)
					if ldone:
						_lesson_btn.disabled = true
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", MUTED, String(lui.detail), "disabled", null, [])
					else:
						_lesson_btn.disabled = not _costs_affordable(lcosts)
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", INDIGO_HI, String(lui.detail), "normal", null, lcosts, String(lui.get("reward", "")), lui.get("reward_amounts", {}), lui.get("reward_options", {}))
				"rumor":
					_reveal_artifact(_rumor_btn)
					var rdone := bool(info.get("rumor_done_today", false)) or int(data.get("rumors_remaining", CampNpcs.RUMOR_DAILY_CAP)) <= 0
					var rcosts := CampNpcs.action_cost_items(npc_id, "rumor", full_snapshot)
					var rui := CampNpcs.action_plain_ui(npc_id, "rumor", full_snapshot, "veranda", env)
					if rdone:
						_rumor_btn.disabled = true
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", MUTED, String(rui.detail), "disabled", null, [])
					else:
						_rumor_btn.disabled = not _costs_affordable(rcosts)
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", GOLD_HI, String(rui.detail), "normal", null, rcosts)

	# Quiet single-line whereabouts + romance/spouse stamp on the calling card (fits cleanly inside 216px)
	var v_lbl := String(sched.get("venue_label", CampNpcs.venue_label("veranda")))
	var v_act := String(sched.get("activity", GameText.npc_interactions("camp_npcs.current_schedule_for.activity")))
	var footer_text := (GameText.npc_interactions("camp_neighbor_dossier.present_neighbor.footer_hint_text") % v_lbl) if asleep else (GameText.npc_interactions("camp_neighbor_dossier.present_neighbor.footer_hint_text_2") % [v_lbl, v_act])
	var is_sp := bool(info.get("is_spouse", false))
	if is_sp:
		footer_text = CopyFormat.meta(GameText.npc_interactions("camp_npc_quick_menu.spouse_badge"), footer_text)
	elif bool(info.get("romance_unlocked", false)):
		footer_text = CopyFormat.join_meta([String(info.get("romance_title", GameText.npc_interactions("camp_neighbor_dossier.romance.default_title"))), v_lbl])
	UI.set_copy(_footer_hint, footer_text)
	var ks_id := String(info.get("keepsake_id", ""))
	var ks_claimed := bool(info.get("keepsake_claimed", false))
	var ks_equipped := bool(info.get("keepsake_equipped", false))
	_current_keepsake_id = ks_id if ks_claimed else ""
	if _keepsake_toggle_btn != null:
		_keepsake_toggle_btn.visible = ks_claimed and not ks_id.is_empty()
		if _keepsake_toggle_btn.visible:
			UI.set_copy(_keepsake_toggle_btn, GameText.npc_interactions("camp_neighbor_dossier.keepsake.equipped") if ks_equipped else GameText.npc_interactions("camp_neighbor_dossier.keepsake.equip"))
			UI.set_ink(_keepsake_toggle_btn, Color("a66b1e") if ks_equipped else Color("6e5a42"))
	_divorce_armed = false
	if _divorce_btn != null:
		_divorce_btn.visible = is_sp
		UI.set_copy(_divorce_btn, GameText.npc_interactions("camp_neighbor_dossier.divorce.idle"))
		UI.set_ink(_divorce_btn, Color("9c6a5a"))

	for b in _all_tray_buttons():
		if b != null and not _revealed_artifacts.has(b):
			b.hide()
	if _hovered_artifact != null and not _hovered_artifact.visible:
		_hovered_artifact = null
	_layout_table_zones()
	if is_instance_valid(_hover_overlay):
		_hover_overlay.queue_redraw()


func _owned_bag_gifts() -> Array[Dictionary]:
	return CampNpcs.owned_bag_gifts(_last_snapshot, current_id, _last_env)


func _open_bag_gift_menu() -> void:
	if _bag_gift_popup == null or _bag_gift_btn == null or current_id.is_empty():
		return
	var gifts := _owned_bag_gifts()
	if gifts.is_empty():
		return
	_bag_gift_popup.clear()
	for i in gifts.size():
		var g: Dictionary = gifts[i]
		var gid := String(g.id)
		_bag_gift_popup.add_icon_item(
			UIIcons.item_at(String(g.get("icon_id", gid)), 24),
			Typography.native_item_copy(String(g.get("menu_label", String(g.name)))),
			i
		)
		_bag_gift_popup.set_item_metadata(i, gid)
	var r := _bag_gift_btn.get_global_rect()
	_bag_gift_popup.position = Vector2i(int(r.position.x), int(r.position.y - maxi(72, mini(10, gifts.size()) * 28 + 16)))
	_bag_gift_popup.popup()


func _on_bag_gift_selected(id: int) -> void:
	if _bag_gift_popup == null or current_id.is_empty():
		return
	var idx := _bag_gift_popup.get_item_index(id)
	if idx < 0:
		return
	var gid := String(_bag_gift_popup.get_item_metadata(idx))
	if not gid.is_empty():
		_bag_gift_btn.trigger_pulse()
		interact_requested.emit(current_id, "bag_gift:" + gid)


func _can_afford(snap: Dictionary, cost: Dictionary) -> bool:
	var mats: Dictionary = snap.get("materials", {})
	var row_amounts := {}
	for mrow in snap.get("material_rows", []):
		if mrow is Dictionary:
			row_amounts[String(mrow.get("id", ""))] = int(mrow.get("amount", 0))
	for k in cost:
		var need := int(cost[k])
		if need <= 0:
			continue
		var ks := String(k)
		var have := 0
		if ks == "gold":
			have = int(snap.get("gold", 0))
		elif ks == "wood":
			have = int(snap.get("wood", 0))
		else:
			have = int(row_amounts.get(ks, int(mats.get(ks, 0))))
		if have < need:
			return false
	return true


func _draw_lacquer_tabletop() -> void:
	# Understated Matte Dark-Walnut Lacquer Tea Table ("素面胡桃木漆案") — quiet, airy, museum-clean!
	var s := _table_bg.size
	if s.x < 100.0 or s.y < 60.0:
		return
	var bevel := 16.0
	var sh_poly := PackedVector2Array([
		Vector2(bevel + 2.0, 14.0),
		Vector2(s.x - bevel - 2.0, 14.0),
		Vector2(s.x, s.y + 3.0),
		Vector2(0.0, s.y + 3.0),
	])
	_table_bg.draw_colored_polygon(sh_poly, Color(0.04, 0.02, 0.01, 0.30))

	# Front vertical walnut skirt (clean dark edge, no clunky leg blocks)
	_table_bg.draw_rect(Rect2(4.0, s.y - 10.0, s.x - 8.0, 10.0), Color("21150e"))
	# Matte perspective dark-walnut tabletop plane
	var top_poly := PackedVector2Array([
		Vector2(bevel, 10.0),
		Vector2(s.x - bevel, 10.0),
		Vector2(s.x - 2.0, s.y - 9.0),
		Vector2(2.0, s.y - 9.0),
	])
	_table_bg.draw_colored_polygon(top_poly, Color("322116ee"))
	# Whisper-thin top sunlit bevel lip
	_table_bg.draw_rect(Rect2(bevel + 2.0, 10.0, s.x - bevel * 2.0 - 4.0, 1.5), Color(0.92, 0.80, 0.58, 0.24))

	# Calm recessed matte tea runner under artifacts (zero crimson brocade hems or stripes!)
	var mat_r := Rect2(344.0, 34.0, maxf(180.0, s.x - 368.0), 94.0)
	_table_bg.draw_rect(mat_r, Color(0.14, 0.09, 0.06, 0.28))

	# 6 understated matte celadon Tea-Spirit beads along top-right walnut rim
	_beads_rect = Artifacts.draw_tea_spirit_beads(_table_bg, s.x - 34.0, 22.0, _tea_rem, _tea_max)
	if is_instance_valid(_beads_hit):
		_beads_hit.position = _beads_rect.position
		_beads_hit.size = _beads_rect.size

	# Quiet Echizen Washi Calling Card ("越前素和纸名刺") — zero brass paperweight, flecks, or deckle clutter!
	var cr := Rect2(26.0, 20.0, 236.0, 114.0)
	_table_bg.draw_rect(Rect2(cr.position + Vector2(2.0, 3.0), cr.size), Color(0.05, 0.02, 0.01, 0.26))
	_table_bg.draw_rect(Rect2(cr.position.x + 2.0, cr.position.y, cr.size.x - 4.0, cr.size.y), Color("f2e8d4"))
	_table_bg.draw_rect(Rect2(cr.position.x, cr.position.y + 2.0, cr.size.x, cr.size.y - 4.0), Color("f2e8d4"))
	_table_bg.draw_rect(Rect2(cr.position.x + 2.0, cr.position.y, cr.size.x - 4.0, 1.5), Color("fbf5e8"))
	_table_bg.draw_rect(Rect2(cr.position.x + 2.0, cr.end.y - 1.5, cr.size.x - 4.0, 1.5), Color("d6c9ae", 0.70))


func _draw_hover_slip() -> void:
	var font := Typography.CAPTION
	if font == null:
		return
	var anchor := HoverPlacement.rect_in(_hover_overlay, self)
	if _beads_hovered:
		var txt := GameText.npc_interactions("camp_neighbor_dossier.draw_hover_slip.txt") % [_tea_rem, _tea_max]
		anchor.position.x = _beads_rect.get_center().x
		anchor.size.x = 0.0
		Artifacts.draw_action_slip(_hover_overlay, anchor, txt, [], font)
		return
	if _bond_hovered and not _bond_perk_text.is_empty() and is_instance_valid(_bond_title_label):
		anchor = HoverPlacement.rect_in(_hover_overlay, _bond_title_label)
		anchor.position.x = anchor.get_center().x
		anchor.size.x = 0.0
		Artifacts.draw_action_slip(_hover_overlay, anchor, _bond_perk_text, [], font)
		return
	if _hovered_artifact == null or not is_instance_valid(_hovered_artifact) or not _hovered_artifact.visible:
		return
	if not _hovered_artifact.has_hover_copy():
		return
	anchor.position.x = HoverPlacement.rect_in(_hover_overlay, _hovered_artifact).get_center().x
	anchor.size.x = 0.0
	Artifacts.draw_action_slip(
		_hover_overlay,
		anchor,
		_hovered_artifact.detail_text,
		_hovered_artifact.cost_items,
		font,
		_hovered_artifact.reward_text,
		_hovered_artifact.reward_amounts,
		_hovered_artifact.reward_options
	)


func _draw_hanko_crest() -> void:
	var s := _crest_canvas.size
	var r := Rect2(1.0, 1.0, s.x - 2.0, s.y - 2.0)
	_crest_canvas.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, r.size.y), SEAL)
	_crest_canvas.draw_rect(Rect2(r.position.x, r.position.y + 2.0, r.size.x, r.size.y - 4.0), SEAL)
	var in_col := Color("f7e8ca", 0.56)
	_crest_canvas.draw_rect(Rect2(r.position.x + 3.0, r.position.y + 3.0, r.size.x - 6.0, 1.0), in_col)
	_crest_canvas.draw_rect(Rect2(r.position.x + 3.0, r.end.y - 4.0, r.size.x - 6.0, 1.0), in_col)
	_crest_canvas.draw_rect(Rect2(r.position.x + 3.0, r.position.y + 3.0, 1.0, r.size.y - 6.0), in_col)
	_crest_canvas.draw_rect(Rect2(r.end.x - 4.0, r.position.y + 3.0, 1.0, r.size.y - 6.0), in_col)
	var font := Typography.HEADING
	if font != null:
		var tw := Typography.text_width(font, _crest_char, 13)
		Typography.draw_text(_crest_canvas, font, Vector2(floorf(s.x * 0.5 - tw * 0.5), floorf(s.y * 0.5 + 5.0)), _crest_char, 13, IVORY)


func _draw_bond_seals() -> void:
	var s := _seals_canvas.size
	if s.x < 90.0 or s.y < 18.0:
		return
	var cy := floorf(s.y * 0.5)
	var step := minf(26.0, (s.x - 22.0) / 4.0)
	var start_x := 11.0
	_seals_canvas.draw_line(Vector2(start_x, cy), Vector2(start_x + step * 4.0, cy), Color(0.58, 0.47, 0.34, 0.30), 1.5)
	for i in range(5):
		var cx := floorf(start_x + float(i) * step)
		var lvl_idx := i + 1
		var center := Vector2(cx, cy)
		if _bond_level >= lvl_idx:
			for p in range(5):
				var ang := -PI * 0.5 + float(p) * (TAU / 5.0)
				_seals_canvas.draw_circle(center + Vector2(cos(ang), sin(ang)) * 4.4, 3.4, SEAL)
			_seals_canvas.draw_circle(center, 3.8, SEAL)
			_seals_canvas.draw_circle(center, 1.8, Color("f7dc8e"))
		elif _bond_level == i and _bond_frac > 0.01:
			for p in range(5):
				var ang := -PI * 0.5 + float(p) * (TAU / 5.0)
				_seals_canvas.draw_circle(center + Vector2(cos(ang), sin(ang)) * 3.8, 2.6, Color("ddd0b6"))
			_seals_canvas.draw_circle(center, 5.6, Color("e6dac0"))
			_seals_canvas.draw_arc(center, 6.6, -PI * 0.5, -PI * 0.5 + TAU * _bond_frac, 20, Color("c78028"), 2.2)
			_seals_canvas.draw_circle(center, 2.0, Color("b88b48"))
		else:
			for p in range(5):
				var ang := -PI * 0.5 + float(p) * (TAU / 5.0)
				_seals_canvas.draw_circle(center + Vector2(cos(ang), sin(ang)) * 3.6, 2.5, Color("e0d4bc"))
			_seals_canvas.draw_circle(center, 1.8, Color("c6b89e"))
