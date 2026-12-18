extends Control
## Ultra-Restrained Contextual Physical Interaction Menu ("随身漆木小茶托") popping up beside any clicked NPC.
## - Zero rectangular chrome, zero redundant close button, zero verbose sleep banners or spoiler badges!
## - Top strip: 1-line Name · Title + 5 miniature plum-blossom bond dots (+ quiet moon glyph when sleeping)
## - Top-right walnut rim: 6 glazed celadon Tea-Spirit beads (茶兴 X/6)
## - Artifact tray: 5-6 curated non-rectangular 1.5x NEAREST physical artifacts (or wake bell + codex when sleeping)
## - Hovering an artifact shows a washi slip with its explanation, costs and rewards where applicable.
## - 1-click direct switching to another NPC in the scene, wheel cycling, right-click or click-outside to close.

signal interact_requested(npc_id: String, verb: String)
signal codex_jump_requested(npc_id: String)
signal veranda_jump_requested(npc_id: String)
signal cycle_requested(direction: int)
signal closed

const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const HoverPlacement = preload("res://scripts/views/shared/widgets/hover_placement.gd")
const Artifacts = preload("res://scripts/views/camp/neighbors/camp_tea_artifacts.gd")
const ArtifactBtn = preload("res://scripts/views/camp/neighbors/camp_tea_artifact_btn.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")

const IVORY := Color("fbf1dc")
const MUTED := Color("73624e")
const GOLD_HI := Color("f7dc8e")
const SEAL := Color("b03f2c")
const SEAL_HI := Color("de5b45")
const INDIGO_HI := Color("7ba6d4")
const BAMBOO_HI := Color("a8cc93")

var is_open := false
var current_npc_id := ""
var current_venue_id := "courtyard"
var perk_badge_text := ""
var motion_enabled := true
var outside_click_handler: Callable = Callable()

var _snapshot: Dictionary = {}
var _env: Dictionary = {}
var _daylight := Vector3.ZERO
var _anchor_pos := Vector2.ZERO
var _is_sleeping := false
var _moment_key := ""
var _festival_occ := ""
var _bond_level := 0
var _tea_rem := CampNpcs.TEA_SPIRIT_MAX
var _tea_max := CampNpcs.TEA_SPIRIT_MAX
var _beads_rect := Rect2()
var _beads_hovered := false
var _hovered_btn: ArtifactBtn = null
var _revealed_actions: Array = []

var _dismiss_bg: Control
var _tray: Control
var _name_lbl: Label
var _beads_hit: Control
var _actions_row: HBoxContainer
var _hover_slip: Control

var _festival_btn: ArtifactBtn
var _venue_btn: ArtifactBtn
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
var _birthday_btn: ArtifactBtn
var _story_btn: ArtifactBtn
var _date_btn: ArtifactBtn
var _marry_btn: ArtifactBtn
var _spouse_gift_btn: ArtifactBtn
var _wake_btn: ArtifactBtn
var _codex_btn: ArtifactBtn


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 40
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_dismiss_bg = Control.new()
	_dismiss_bg.name = "QuickMenuDismiss"
	_dismiss_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dismiss_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_dismiss_bg.gui_input.connect(_on_dismiss_input)
	add_child(_dismiss_bg)

	_tray = Control.new()
	_tray.name = "QuickMenuTray"
	_tray.mouse_filter = Control.MOUSE_FILTER_STOP
	_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tray.draw.connect(_draw_tray_bg)
	_tray.gui_input.connect(_on_tray_input)
	add_child(_tray)

	_name_lbl = Label.new()
	_name_lbl.name = "QuickNpcName"
	Typography.apply(_name_lbl, &"heading", 13)
	UI.set_ink(_name_lbl, IVORY)
	_name_lbl.position = Vector2(22, 9)
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(_name_lbl)

	_beads_hit = Control.new()
	_beads_hit.name = "TeaSpiritBeads"
	_beads_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_beads_hit.mouse_entered.connect(func():
		_beads_hovered = true
		if is_instance_valid(_hover_slip):
			_hover_slip.queue_redraw())
	_beads_hit.mouse_exited.connect(func():
		_beads_hovered = false
		if is_instance_valid(_hover_slip):
			_hover_slip.queue_redraw())
	_tray.add_child(_beads_hit)

	_actions_row = HBoxContainer.new()
	_actions_row.name = "QuickArtifactsRow"
	_actions_row.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_spacing(_actions_row, 4)
	_tray.add_child(_actions_row)

	_festival_btn = _make_slot("QuickFestivalAction", Vector2(70, 84))
	_festival_btn.pressed.connect(func():
		if not current_npc_id.is_empty() and not _festival_occ.is_empty():
			_festival_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "festival:" + _festival_occ))
	_actions_row.add_child(_festival_btn)

	_venue_btn = _make_slot("QuickVenueAction", Vector2(70, 84))
	_venue_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_venue_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "venue:" + current_venue_id))
	_actions_row.add_child(_venue_btn)

	_play_btn = _make_slot("QuickPlayAction", Vector2(68, 84))
	_play_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_play_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "play"))
	_actions_row.add_child(_play_btn)

	_gift_btn = _make_slot("QuickGiftAction", Vector2(72, 84))
	_gift_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_gift_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "gift"))
	_actions_row.add_child(_gift_btn)

	_bag_gift_btn = _make_slot("QuickBagGiftAction", Vector2(72, 84))
	_bag_gift_btn.visible = false
	_bag_gift_btn.pressed.connect(_open_bag_gift_menu)
	_actions_row.add_child(_bag_gift_btn)

	_bag_gift_popup = PopupMenu.new()
	_bag_gift_popup.name = "QuickBagGiftMenu"
	_bag_gift_popup.id_pressed.connect(_on_bag_gift_selected)
	add_child(_bag_gift_popup)

	_stroll_btn = _make_slot("QuickStrollAction", Vector2(68, 84))
	_stroll_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_stroll_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "stroll"))
	_actions_row.add_child(_stroll_btn)

	_favor_btn = _make_slot("QuickFavorAction", Vector2(68, 84))
	_favor_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_favor_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "favor"))
	_actions_row.add_child(_favor_btn)

	_moment_btn = _make_slot("QuickMomentAction", Vector2(72, 84))
	_moment_btn.pressed.connect(func():
		if not current_npc_id.is_empty() and not _moment_key.is_empty():
			_moment_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "moment:" + _moment_key))
	_actions_row.add_child(_moment_btn)

	_toast_btn = _make_slot("QuickToastAction", Vector2(70, 84))
	_toast_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_toast_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "toast"))
	_actions_row.add_child(_toast_btn)

	_lesson_btn = _make_slot("QuickLessonAction", Vector2(70, 84))
	_lesson_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_lesson_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "lesson"))
	_actions_row.add_child(_lesson_btn)

	_rumor_btn = _make_slot("QuickRumorAction", Vector2(70, 84))
	_rumor_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_rumor_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "rumor"))
	_actions_row.add_child(_rumor_btn)

	_charm_btn = _make_slot("QuickCharmAction", Vector2(70, 84))
	_charm_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_charm_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "charm"))
	_actions_row.add_child(_charm_btn)

	_keepsake_btn = _make_slot("QuickKeepsakeAction", Vector2(76, 84))
	_keepsake_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_keepsake_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "keepsake"))
	_actions_row.add_child(_keepsake_btn)

	_birthday_btn = _make_slot("QuickBirthdayAction", Vector2(72, 84))
	_birthday_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_birthday_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "birthday"))
	_actions_row.add_child(_birthday_btn)

	_story_btn = _make_slot("QuickStoryAction", Vector2(72, 84))
	_story_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			var nid := current_npc_id
			close_menu()
			interact_requested.emit(nid, "story_open"))
	_actions_row.add_child(_story_btn)

	_date_btn = _make_slot("QuickDateAction", Vector2(72, 84))
	_date_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			var nid := current_npc_id
			close_menu()
			interact_requested.emit(nid, "date_open"))
	_actions_row.add_child(_date_btn)

	_marry_btn = _make_slot("QuickMarryAction", Vector2(76, 84))
	_marry_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			var nid := current_npc_id
			close_menu()
			interact_requested.emit(nid, "marry"))
	_actions_row.add_child(_marry_btn)

	_spouse_gift_btn = _make_slot("QuickSpouseGiftAction", Vector2(76, 84))
	_spouse_gift_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			_spouse_gift_btn.trigger_pulse()
			interact_requested.emit(current_npc_id, "spouse_gift"))
	_actions_row.add_child(_spouse_gift_btn)

	_wake_btn = _make_slot("QuickWakeAction", Vector2(78, 84))
	_wake_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			interact_requested.emit(current_npc_id, "wake")
			close_menu())
	_actions_row.add_child(_wake_btn)

	_codex_btn = _make_slot("QuickCodexAction", Vector2(62, 84))
	_codex_btn.pressed.connect(func():
		if not current_npc_id.is_empty():
			var target_id := current_npc_id
			close_menu()
			codex_jump_requested.emit(target_id))
	_actions_row.add_child(_codex_btn)

	_hover_slip = Control.new()
	_hover_slip.name = "QuickHoverSlip"
	_hover_slip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hover_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_slip.z_index = 10
	_hover_slip.draw.connect(_draw_hover_slip)
	_tray.add_child(_hover_slip)


func _all_action_buttons() -> Array[ArtifactBtn]:
	return [_birthday_btn, _festival_btn, _story_btn, _venue_btn, _play_btn, _gift_btn, _bag_gift_btn, _stroll_btn, _favor_btn, _moment_btn, _toast_btn, _lesson_btn, _rumor_btn, _charm_btn, _keepsake_btn, _date_btn, _marry_btn, _spouse_gift_btn, _wake_btn, _codex_btn]


func _reveal_artifact(btn: ArtifactBtn) -> void:
	btn.show()
	if not _revealed_actions.has(btn):
		_revealed_actions.append(btn)


func _make_slot(node_name: String, min_sz: Vector2) -> ArtifactBtn:
	var btn := ArtifactBtn.new()
	btn.name = node_name
	btn.custom_minimum_size = min_sz
	btn.pixel_scale = 1.5
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.hover_detail_changed.connect(_on_btn_hover_changed)
	return btn


func _on_dismiss_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton):
		return
	var mb := ev as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and outside_click_handler.is_valid():
		if bool(outside_click_handler.call(mb.position)):
			_dismiss_bg.accept_event()
			return
	close_menu()
	_dismiss_bg.accept_event()


func _on_tray_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton):
		return
	var mb := ev as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		close_menu()
		_tray.accept_event()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		cycle_requested.emit(-1)
		_tray.accept_event()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		cycle_requested.emit(1)
		_tray.accept_event()


func _on_btn_hover_changed(btn: Button, active: bool) -> void:
	if active:
		_hovered_btn = btn as ArtifactBtn
	elif _hovered_btn == btn:
		_hovered_btn = null
	if is_instance_valid(_hover_slip):
		_hover_slip.queue_redraw()


func set_hovered_artifact_for_preview(btn: ArtifactBtn) -> void:
	_hovered_btn = btn
	_beads_hovered = false
	if is_instance_valid(_hover_slip):
		_hover_slip.queue_redraw()


func is_sleeping_mode() -> bool:
	return _is_sleeping


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for b in _all_action_buttons():
		if b != null:
			b.set_motion_enabled(enabled)


func set_perk_badge(text: String) -> void:
	var cleaned := text.strip_edges()
	if perk_badge_text == cleaned:
		return
	perk_badge_text = cleaned
	if is_open:
		_position_tray()


func open_near(anchor_pos: Vector2, full_snapshot: Dictionary, npc_id: String, venue_id: String, env := {}, daylight := Vector3.ZERO, perk_badge := "") -> void:
	if npc_id.is_empty() or not CampNpcs.is_known(npc_id):
		close_menu()
		return
	current_npc_id = npc_id
	current_venue_id = venue_id
	perk_badge_text = perk_badge.strip_edges()
	_anchor_pos = anchor_pos
	_snapshot = full_snapshot
	_env = env.duplicate()
	_daylight = daylight
	is_open = true
	visible = true
	_hovered_btn = null
	_beads_hovered = false
	_populate()
	_position_tray()


func refresh_if_open(full_snapshot: Dictionary, env := {}, daylight := Vector3.ZERO, perk_badge := "") -> void:
	_snapshot = full_snapshot
	if not env.is_empty():
		_env = env.duplicate()
	_daylight = daylight
	if not perk_badge.is_empty() or current_venue_id in ["shop", "forge"]:
		perk_badge_text = perk_badge.strip_edges()
	if is_open and not current_npc_id.is_empty():
		_populate()
		_position_tray()


func close_menu() -> void:
	if not is_open and not visible:
		return
	is_open = false
	visible = false
	_hovered_btn = null
	_beads_hovered = false
	closed.emit()


func handle_escape() -> bool:
	if is_open:
		close_menu()
		return true
	return false


func _costs_affordable(costs: Array) -> bool:
	for raw in costs:
		if raw is Dictionary and not bool(raw.get("affordable", true)):
			return false
	return true


func _populate() -> void:
	var npcs_data: Dictionary = _snapshot.get("camp_npcs", {})
	var info: Dictionary = npcs_data.get("by_id", {}).get(current_npc_id, {})
	var entry := CampNpcs.npc_of(current_npc_id)
	if entry.is_empty():
		return
	var sched := CampNpcs.current_schedule_for(current_npc_id, _env, _daylight)
	_is_sleeping = bool(sched.get("sleeping", false)) and not bool(info.get("woken_today", false))
	_bond_level = clampi(int(info.get("bond_level", 0)), 0, 5)
	_tea_max = int(npcs_data.get("tea_spirit_max", CampNpcs.TEA_SPIRIT_MAX))
	_tea_rem = int(npcs_data.get("tea_spirit_remaining", _tea_max))

	var is_sp := bool(info.get("is_spouse", false))
	UI.set_copy(_name_lbl, CopyFormat.meta(String(entry.name), GameText.npc_interactions("camp_npc_quick_menu.spouse_badge")) if is_sp else String(entry.name))

	_revealed_actions.clear()
	_festival_occ = ""

	if _is_sleeping:
		_reveal_artifact(_wake_btn)
		_wake_btn.disabled = false
		var wake_costs := CampNpcs.action_cost_items(current_npc_id, "wake", _snapshot)
		var wake_ui := CampNpcs.action_plain_ui(current_npc_id, "wake", _snapshot, current_venue_id, _env)
		_wake_btn.configure_artifact("wake_bell", String(wake_ui.caption), "", SEAL_HI, String(wake_ui.detail), "normal", null, wake_costs)
	else:
		# 0a. Birthday Celebration Button (0 Tea Spirit, guaranteed signature trinket!)
		if bool(info.get("is_birthday_today", false)):
			var bdone_q := bool(info.get("birthday_done_today", false))
			var bui_q := CampNpcs.action_plain_ui(current_npc_id, "birthday", _snapshot, current_venue_id, _env)
			_reveal_artifact(_birthday_btn)
			_birthday_btn.disabled = bdone_q
			_birthday_btn.configure_artifact("birthday_mochi", String(bui_q.caption), "", MUTED if bdone_q else Color("ffb4c4"), String(bui_q.detail), "disabled" if bdone_q else "normal", null, [], "", bui_q.get("reward_amounts", {}))

		# 0b. 3-Act Personal Story Arc Button (0 Tea Spirit!)
		if bool(info.get("story_available", false)):
			var sui_q := CampNpcs.action_plain_ui(current_npc_id, "story", _snapshot, current_venue_id, _env)
			_reveal_artifact(_story_btn)
			_story_btn.disabled = false
			_story_btn.configure_artifact("story_scroll", String(sui_q.caption), "", GOLD_HI, String(sui_q.detail), "normal", null, [])

		# 0. Dedicated Festival-Exclusive Interaction Button (0 Tea Spirit, ALWAYS visible during any of the 12 festivals!)
		_festival_occ = CampNpcs.active_festival_id(_env, _snapshot)
		if not _festival_occ.is_empty():
			var fspec_q := CampNpcs.Festivals.festival_spec(_festival_occ)
			var fdone_q := bool(info.get("festival_done_today", false))
			var fui_q := CampNpcs.action_plain_ui(current_npc_id, "festival", _snapshot, current_venue_id, _env)
			var fpal_q := "%s|%s" % [String(fspec_q.get("accent", "d94e34")), String(fspec_q.get("trim", "fae088"))]
			_reveal_artifact(_festival_btn)
			if fdone_q:
				_festival_btn.disabled = true
				_festival_btn.configure_artifact("festival_lantern", String(fui_q.caption), "", MUTED, String(fui_q.detail), "disabled", null, [])
			else:
				_festival_btn.disabled = false
				_festival_btn.configure_artifact("festival_lantern", String(fui_q.caption), "", GOLD_HI, String(fui_q.detail), fpal_q, null, [], "", fui_q.get("reward_amounts", {}))

		# 1. Venue-Specific Signature Action
		var vdone := bool(info.get("venue_done_today", false))
		var vcosts := CampNpcs.action_cost_items(current_npc_id, "venue", _snapshot)
		var vui := CampNpcs.action_plain_ui(current_npc_id, "venue", _snapshot, current_venue_id, _env)
		_reveal_artifact(_venue_btn)
		if vdone:
			_venue_btn.disabled = false
			_venue_btn.configure_artifact("teacup_poke", String(vui.caption), "", BAMBOO_HI, String(vui.detail), "normal", null, [], "", vui.get("reward_amounts", {}))
		else:
			_venue_btn.disabled = not _costs_affordable(vcosts)
			_venue_btn.configure_artifact("seal_hanko", String(vui.caption), "", SEAL_HI, String(vui.detail), "normal", null, vcosts, "", vui.get("reward_amounts", {}))

		# 2. Daily Play Micro-Game (Omikuji)
		var played := bool(info.get("played_today", false))
		var pcosts := CampNpcs.action_cost_items(current_npc_id, "play", _snapshot)
		var pui := CampNpcs.action_plain_ui(current_npc_id, "play", _snapshot, current_venue_id, _env)
		_reveal_artifact(_play_btn)
		if played:
			_play_btn.disabled = true
			_play_btn.configure_artifact("omikuji_box", String(pui.caption), "", MUTED, String(pui.detail), "disabled", null, [])
		else:
			_play_btn.disabled = not _costs_affordable(pcosts)
			_play_btn.configure_artifact("omikuji_box", String(pui.caption), "", BAMBOO_HI, String(pui.detail), "normal", null, pcosts, String(pui.get("reward", "")), pui.get("reward_amounts", {}), pui.get("reward_options", {}))

		# 3. Gift / Daily Wish (Furoshiki — visual brocade+Noshi signifies Daily Wish without text spoilers!)
		var gifted := bool(info.get("gifted_today", false))
		var wish_p := bool(info.get("wish_pending", false))
		var gcosts := CampNpcs.action_cost_items(current_npc_id, "gift", _snapshot)
		var gui := CampNpcs.action_plain_ui(current_npc_id, "gift", _snapshot, current_venue_id, _env)
		_reveal_artifact(_gift_btn)
		if gifted:
			_gift_btn.disabled = true
			_gift_btn.configure_artifact("furoshiki_bundle", String(gui.caption), "", MUTED, String(gui.detail), "disabled", null, [])
		else:
			_gift_btn.disabled = not _costs_affordable(gcosts)
			_gift_btn.configure_artifact(
				"furoshiki_bundle", String(gui.caption), "", GOLD_HI if wish_p else IVORY, String(gui.detail),
				"wish" if wish_p else "normal", UIIcons.texture_at(String(entry.get("wish_icon", "coin")), 18), gcosts, "", gui.get("reward_amounts", {})
			)

		# 3b. Quiet Conditional Bag Gift Box Tray ("送礼盒", visible ONLY when owning >= 1 gift box)
		var owned_gifts := _owned_bag_gifts()
		if not owned_gifts.is_empty():
			_reveal_artifact(_bag_gift_btn)
			_bag_gift_btn.disabled = false
			var best_ico: Texture2D = UIIcons.item_at(String((owned_gifts[0] as Dictionary).get("icon_id", "uji_tea_box")), 18)
			var bgui := CampNpcs.action_plain_ui(current_npc_id, "bag_gift", _snapshot, current_venue_id, _env)
			_bag_gift_btn.configure_artifact("furoshiki_bundle", String(bgui.caption), "", GOLD_HI, String(bgui.detail), "wish", best_ico, [])

		# 4. Curated 1 Extra Verb on QuickMenu (Lv.5 keepsake_box & spouse/romance actions take priority at 0 cost!)
		var can_claim_keepsake := bool(info.get("keepsake_claimable", false))
		var has_romance_slot := bool(info.get("can_marry", false)) or bool(info.get("is_spouse", false)) or bool(info.get("romance_unlocked", false))
		var can_offer_charm := _bond_level >= CampNpcs.CHARM_BOND_LEVEL and not bool(npcs_data.get("charm_claimed_today", false))
		var max_ex := 0 if (can_claim_keepsake or has_romance_slot or can_offer_charm) else 1
		var has_favor := bool(info.get("has_favor", false))
		var moment := CampNpcs.active_moment_for(current_npc_id, _env)
		if not _festival_occ.is_empty() and String(moment.get("key", "")).begins_with("occasion:"):
			moment = {}
		var has_moment := not moment.is_empty()
		var extras: Array[String] = []
		if max_ex > 0:
			extras = CampNpcs.curated_extra_verbs(current_npc_id, has_favor, has_moment, max_ex, _bond_level)
		_moment_key = String(moment.get("key", "")) if has_moment else ""

		if can_claim_keepsake:
			_reveal_artifact(_keepsake_btn)
			_keepsake_btn.disabled = false
			var kui := CampNpcs.action_plain_ui(current_npc_id, "keepsake", _snapshot, current_venue_id, _env)
			_keepsake_btn.configure_artifact("keepsake_box", String(kui.caption), "", GOLD_HI, String(kui.detail), "normal", null, [], String(kui.get("reward", "")))
		if bool(info.get("can_marry", false)):
			_reveal_artifact(_marry_btn)
			_marry_btn.disabled = false
			var mry_q := CampNpcs.action_plain_ui(current_npc_id, "marry", _snapshot, current_venue_id, _env)
			_marry_btn.configure_artifact("red_knot", String(mry_q.caption), "", SEAL_HI, String(mry_q.detail), "normal", null, [])
		elif bool(info.get("is_spouse", false)):
			var sg_ready_q := bool(info.get("spouse_gift_ready", false))
			var sg_q := CampNpcs.action_plain_ui(current_npc_id, "spouse_gift", _snapshot, current_venue_id, _env)
			_reveal_artifact(_spouse_gift_btn)
			_spouse_gift_btn.disabled = not sg_ready_q
			_spouse_gift_btn.configure_artifact("spouse_box", String(sg_q.caption), "", GOLD_HI if sg_ready_q else MUTED, String(sg_q.detail), "normal" if sg_ready_q else "disabled", null, [])
		elif bool(info.get("romance_unlocked", false)):
			var d_done_q := bool(info.get("date_done_today", false))
			var d_costs_q := CampNpcs.action_cost_items(current_npc_id, "date", _snapshot)
			var dui_q := CampNpcs.action_plain_ui(current_npc_id, "date", _snapshot, current_venue_id, _env)
			_reveal_artifact(_date_btn)
			if d_done_q:
				_date_btn.disabled = true
				_date_btn.configure_artifact("romance_fan", String(dui_q.caption), "", MUTED, String(dui_q.detail), "disabled", null, [])
			else:
				_date_btn.disabled = not _costs_affordable(d_costs_q)
				_date_btn.configure_artifact("romance_fan", String(dui_q.caption), "", Color("f598a4"), String(dui_q.detail), "normal", null, d_costs_q)
		if can_offer_charm:
			var cspec := CampNpcs.charm_spec_of(current_npc_id)
			var ccosts := CampNpcs.action_cost_items(current_npc_id, "charm", _snapshot)
			var cui := CampNpcs.action_plain_ui(current_npc_id, "charm", _snapshot, current_venue_id, _env)
			var pal := "%s|%s" % [String(cspec.get("palette_main", "b53e2e")), String(cspec.get("palette_trim", "f4d47c"))]
			_reveal_artifact(_charm_btn)
			_charm_btn.disabled = not _costs_affordable(ccosts)
			_charm_btn.configure_artifact("omamori_charm", String(cui.caption), "", GOLD_HI, String(cui.detail), pal, null, ccosts, String(cui.get("reward", "")))

		for ev_name in extras:
			match ev_name:
				"stroll":
					var stdone := bool(info.get("stroll_done_today", false))
					var stcosts := CampNpcs.action_cost_items(current_npc_id, "stroll", _snapshot)
					var stui := CampNpcs.action_plain_ui(current_npc_id, "stroll", _snapshot, current_venue_id, _env)
					_reveal_artifact(_stroll_btn)
					if stdone:
						_stroll_btn.disabled = true
						_stroll_btn.configure_artifact("stroll_parasol", String(stui.caption), "", MUTED, String(stui.detail), "disabled", null, [])
					else:
						_stroll_btn.disabled = not _costs_affordable(stcosts)
						_stroll_btn.configure_artifact("stroll_parasol", String(stui.caption), "", BAMBOO_HI, String(stui.detail), "normal", null, stcosts, "", stui.get("reward_amounts", {}))
				"moment":
					var mdone := bool(info.get("moment_done_today", false))
					var ema_v := String(moment.get("ema_variant", _moment_key))
					var mcosts := CampNpcs.action_cost_items(current_npc_id, "moment", _snapshot)
					var mui := CampNpcs.action_plain_ui(current_npc_id, "moment", _snapshot, current_venue_id, _env)
					_reveal_artifact(_moment_btn)
					if mdone:
						_moment_btn.disabled = true
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", MUTED, String(mui.detail), "disabled", null, [])
					else:
						_moment_btn.disabled = not _costs_affordable(mcosts)
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", GOLD_HI, String(mui.detail), ema_v, null, mcosts, String(mui.get("reward", "")), mui.get("reward_amounts", {}), mui.get("reward_options", {}))
				"favor":
					var fdone := bool(info.get("favor_done_today", false))
					var fcosts := CampNpcs.action_cost_items(current_npc_id, "favor", _snapshot)
					var fui := CampNpcs.action_plain_ui(current_npc_id, "favor", _snapshot, current_venue_id, _env)
					_reveal_artifact(_favor_btn)
					if fdone:
						_favor_btn.disabled = true
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", MUTED, String(fui.detail), "disabled", null, [])
					else:
						_favor_btn.disabled = not _costs_affordable(fcosts)
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", INDIGO_HI, String(fui.detail), "normal", null, fcosts, "", fui.get("reward_amounts", {}))
				"toast":
					var tdone := bool(info.get("toasted_today", false))
					var tcosts := CampNpcs.action_cost_items(current_npc_id, "toast", _snapshot)
					var tui := CampNpcs.action_plain_ui(current_npc_id, "toast", _snapshot, current_venue_id, _env)
					_reveal_artifact(_toast_btn)
					if tdone:
						_toast_btn.disabled = true
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", MUTED, String(tui.detail), "disabled", null, [])
					else:
						_toast_btn.disabled = not _costs_affordable(tcosts)
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", SEAL_HI, String(tui.detail), "normal", null, tcosts, String(tui.get("reward", "")), tui.get("reward_amounts", {}), tui.get("reward_options", {}))
				"lesson":
					var ldone := bool(info.get("lesson_done_today", false))
					var lcosts := CampNpcs.action_cost_items(current_npc_id, "lesson", _snapshot)
					var lui := CampNpcs.action_plain_ui(current_npc_id, "lesson", _snapshot, current_venue_id, _env)
					_reveal_artifact(_lesson_btn)
					if ldone:
						_lesson_btn.disabled = true
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", MUTED, String(lui.detail), "disabled", null, [])
					else:
						_lesson_btn.disabled = not _costs_affordable(lcosts)
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", INDIGO_HI, String(lui.detail), "normal", null, lcosts, String(lui.get("reward", "")), lui.get("reward_amounts", {}), lui.get("reward_options", {}))
				"rumor":
					var rdone := bool(info.get("rumor_done_today", false)) or int(npcs_data.get("rumors_remaining", CampNpcs.RUMOR_DAILY_CAP)) <= 0
					var rcosts := CampNpcs.action_cost_items(current_npc_id, "rumor", _snapshot)
					var rui := CampNpcs.action_plain_ui(current_npc_id, "rumor", _snapshot, current_venue_id, _env)
					_reveal_artifact(_rumor_btn)
					if rdone:
						_rumor_btn.disabled = true
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", MUTED, String(rui.detail), "disabled", null, [])
					else:
						_rumor_btn.disabled = not _costs_affordable(rcosts)
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", GOLD_HI, String(rui.detail), "normal", null, rcosts)

	# Always show miniature 3D stab-bound Codex booklet
	var codex_ui := CampNpcs.action_plain_ui(current_npc_id, "codex", _snapshot, current_venue_id, _env)
	_reveal_artifact(_codex_btn)
	for b in _all_action_buttons():
		if b != null and not _revealed_actions.has(b):
			b.hide()
	if _hovered_btn != null and not _hovered_btn.visible:
		_hovered_btn = null
		if is_instance_valid(_hover_slip):
			_hover_slip.queue_redraw()
	_codex_btn.configure_artifact("codex_book", String(codex_ui.caption), "", GOLD_HI, String(codex_ui.detail), "normal", null, [])


func _owned_bag_gifts() -> Array[Dictionary]:
	return CampNpcs.owned_bag_gifts(_snapshot, current_npc_id, _env)


func _open_bag_gift_menu() -> void:
	if _bag_gift_popup == null or _bag_gift_btn == null or current_npc_id.is_empty():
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
	if _bag_gift_popup == null or current_npc_id.is_empty():
		return
	var idx := _bag_gift_popup.get_item_index(id)
	if idx < 0:
		return
	var gid := String(_bag_gift_popup.get_item_metadata(idx))
	if not gid.is_empty():
		_bag_gift_btn.trigger_pulse()
		interact_requested.emit(current_npc_id, "bag_gift:" + gid)


func _position_tray() -> void:
	var vis_cnt := 0
	for b in _all_action_buttons():
		if b.visible:
			vis_cnt += 1
	var hfont := Typography.HEADING
	var cfont := Typography.CAPTION
	var nm_w := Typography.text_width(hfont, _name_lbl.text, 13) if hfont != null else 96.0
	var perk_w := 0.0
	if not perk_badge_text.is_empty():
		perk_w = (Typography.text_width(cfont, perk_badge_text, 10) if cfont != null else 64.0) + 20.0
	var beads_w := float(maxi(1, _tea_max) - 1) * 11.0 + 24.0
	var min_hdr_w := 24.0 + nm_w + 84.0 + perk_w + beads_w + 22.0
	var sep := 6 if vis_cnt <= 6 else (4 if vis_cnt <= 8 else 2)
	var tray_w := clampf(maxf(float(vis_cnt) * 70.0 + 32.0, min_hdr_w), 278.0, 720.0)
	var avail_w := maxf(220.0, tray_w - 24.0)
	var fit_w := floorf((avail_w - float(maxi(0, vis_cnt - 1)) * float(sep)) / float(maxi(1, vis_cnt)))
	var slot_w := clampf(fit_w, 42.0, 72.0)
	var pscale := 1.5 if vis_cnt <= 7 else (1.35 if vis_cnt <= 10 else 1.2)
	for b in _all_action_buttons():
		if b != null:
			b.custom_minimum_size = Vector2(slot_w, 84.0)
			b.pixel_scale = pscale
	_actions_row.add_theme_constant_override("separation", sep)
	var tray_h := 118.0
	var p_sz := size if size.x > 100.0 else Vector2(1120.0, 700.0)
	var tx := clampf(floorf(_anchor_pos.x - tray_w * 0.5), 16.0, maxf(16.0, p_sz.x - tray_w - 16.0))
	var ty := floorf(_anchor_pos.y - tray_h - 62.0)
	if ty < 52.0:
		ty = clampf(floorf(_anchor_pos.y + 18.0), 52.0, maxf(52.0, p_sz.y - tray_h - 16.0))
	_tray.position = Vector2(tx, ty)
	_tray.size = Vector2(tray_w, tray_h)
	_actions_row.position = Vector2(12.0, 32.0)
	_actions_row.size = Vector2(tray_w - 24.0, 82.0)
	_beads_rect = Rect2(tray_w - beads_w - 14.0, 11.0, beads_w, 14.0)
	_beads_hit.position = _beads_rect.position
	_beads_hit.size = _beads_rect.size
	_tray.queue_redraw()
	if is_instance_valid(_hover_slip):
		_hover_slip.queue_redraw()


func _draw_tray_bg() -> void:
	var s := _tray.size
	if s.x < 80.0 or s.y < 60.0:
		return
	var bevel := 8.0
	# Whisper-soft ambient shadow (zero heavy dark slab or blocky notch)
	var sh_poly := PackedVector2Array([
		Vector2(bevel, 5.0), Vector2(s.x - bevel, 5.0),
		Vector2(s.x + 1.0, s.y + 4.0), Vector2(-1.0, s.y + 4.0),
	])
	_tray.draw_colored_polygon(sh_poly, Color(0.03, 0.02, 0.01, 0.30))
	# Restrained matte walnut-lacquer tray (soft midnight indigo when sleeping)
	var base_c := Color("202536ea") if _is_sleeping else Color("302016ec")
	var top_poly := PackedVector2Array([
		Vector2(bevel, 2.0), Vector2(s.x - bevel, 2.0),
		Vector2(s.x - 1.0, s.y - 3.0), Vector2(1.0, s.y - 3.0),
	])
	_tray.draw_colored_polygon(top_poly, base_c)
	_tray.draw_rect(Rect2(2.0, s.y - 4.0, s.x - 4.0, 4.0), Color("161a26") if _is_sleeping else Color("21150e"))
	_tray.draw_rect(Rect2(bevel + 2.0, 2.0, s.x - bevel * 2.0 - 4.0, 1.5), Color("8da4d4", 0.32) if _is_sleeping else Color("e8cfa0", 0.24))

	# Quiet hairline ink divider under header row (no glaring full-width white strip!)
	_tray.draw_rect(Rect2(14.0, 31.0, s.x - 28.0, 1.0), Color(0.92, 0.84, 0.70, 0.12))
	# Delicate 2px vermilion / moon-blue vertical ink tick beside the name
	_tray.draw_rect(Rect2(15.0, 11.0, 2.0, 14.0), Color("6e8cc4") if _is_sleeping else Color("b54938"))

	# 6-8 understated matte celadon Tea-Spirit beads along top-right walnut rim
	_beads_rect = Artifacts.draw_tea_spirit_beads(_tray, s.x - 18.0, 18.0, _tea_rem, _tea_max)
	if is_instance_valid(_beads_hit):
		_beads_hit.position = _beads_rect.position
		_beads_hit.size = _beads_rect.size

	# 5 understated inlaid bond dots tucked quietly right after the name text (guaranteed clear of Tea-Spirit beads!)
	var hfont := Typography.HEADING
	var nm_w := Typography.text_width(hfont, _name_lbl.text, 13) if hfont != null else 96.0
	var max_dots_x := maxf(24.0, _beads_rect.position.x - 44.0)
	var dot_start_x := minf(22.0 + nm_w + 12.0, max_dots_x)
	var dot_cy := 18.0
	for i in range(5):
		var dx := dot_start_x + float(i) * 7.0
		var filled := _bond_level >= i + 1
		_tray.draw_circle(Vector2(dx, dot_cy), 2.3 if filled else 1.7, Color("c45440") if filled else Color(0.84, 0.76, 0.64, 0.22))
		if filled:
			_tray.draw_circle(Vector2(dx, dot_cy), 0.8, Color("f2d896"))
	var right_cursor := dot_start_x + 36.0
	var level_width := Typography.level_width(_bond_level, 12)
	if right_cursor + level_width < _beads_rect.position.x - 8.0:
		Typography.draw_level(_tray, Vector2(floorf(right_cursor), 22.0), _bond_level, 12, Color("cbb696"))
		right_cursor += level_width + 10.0
	if _is_sleeping:
		_tray.draw_circle(Vector2(right_cursor + 2.0, dot_cy), 4.0, Color("8da8db"))
		_tray.draw_circle(Vector2(right_cursor + 4.0, dot_cy - 1.0), 3.2, base_c)
	elif not perk_badge_text.is_empty():
		var cfont := Typography.CAPTION
		if cfont != null:
			var pw := Typography.text_width(cfont, perk_badge_text, 10) + 12.0
			var px := floorf(right_cursor)
			if px + pw <= _beads_rect.position.x - 8.0:
				var py := 10.0
				var ph := 16.0
				_tray.draw_rect(Rect2(px + 1.0, py, pw - 2.0, ph), Color("4f331ecc"))
				_tray.draw_rect(Rect2(px, py + 1.0, pw, ph - 2.0), Color("4f331ecc"))
				_tray.draw_rect(Rect2(px + 2.0, py, pw - 4.0, 1.0), Color("e6c178", 0.34))
				Typography.draw_text(_tray, cfont, Vector2(px + 6.0, py + 12.0), perk_badge_text, 10, GOLD_HI)


func _draw_hover_slip() -> void:
	var font := Typography.CAPTION
	if font == null:
		return
	var bounds := (_hover_slip.get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(-12.0)
	var _visible_y := Vector2(bounds.position.y, bounds.end.y)
	var _below_y := _tray.size.y + 8.0
	var anchor := HoverPlacement.rect_in(_hover_slip, _tray)
	if _beads_hovered:
		var txt := GameText.npc_interactions("camp_neighbor_dossier.draw_hover_slip.txt") % [_tea_rem, _tea_max]
		anchor.position.x = _beads_rect.get_center().x
		anchor.size.x = 0.0
		Artifacts.draw_action_slip(_hover_slip, anchor, txt, [], font)
		return
	if _hovered_btn == null or not is_instance_valid(_hovered_btn) or not _hovered_btn.visible:
		return
	if not _hovered_btn.has_hover_copy():
		return
	anchor.position.x = HoverPlacement.rect_in(_hover_slip, _hovered_btn).get_center().x
	anchor.size.x = 0.0
	Artifacts.draw_action_slip(
		_hover_slip,
		anchor,
		_hovered_btn.detail_text,
		_hovered_btn.cost_items,
		font,
		_hovered_btn.reward_text,
		_hovered_btn.reward_amounts,
		_hovered_btn.reward_options
	)
