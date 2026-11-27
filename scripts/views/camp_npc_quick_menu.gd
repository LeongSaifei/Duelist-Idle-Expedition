extends Control
## Ultra-Restrained Contextual Physical Interaction Menu ("随身漆木小茶托") popping up beside any clicked NPC.
## - Zero rectangular chrome, zero redundant close button, zero verbose sleep banners or spoiler badges!
## - Top strip: 1-line Name · Title + 5 miniature plum-blossom bond dots (+ quiet moon glyph when sleeping)
## - Top-right walnut rim: 6 glazed celadon Tea-Spirit beads (茶兴 X/6)
## - Artifact tray: 5-6 curated non-rectangular 1.5x NEAREST physical artifacts (or wake bell + codex when sleeping)
## - Hovering any paid artifact floats ONLY a minimal pixel Cost Chip ([icon] -N); 0-cost items show no slip!
## - 1-click direct switching to another NPC in the scene, wheel cycling, right-click or click-outside to close.

signal interact_requested(npc_id: String, verb: String)
signal codex_jump_requested(npc_id: String)
signal veranda_jump_requested(npc_id: String)
signal cycle_requested(direction: int)
signal closed

const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const Artifacts = preload("res://scripts/views/camp_tea_artifacts.gd")
const ArtifactBtn = preload("res://scripts/views/camp_tea_artifact_btn.gd")
const Typography = preload("res://scripts/views/typography.gd")
const UI = preload("res://scripts/views/ui_theme.gd")

const IVORY := Color("fbf1dc")
const INK := Color("34291f")
const MUTED := Color("73624e")
const GOLD_HI := Color("f7dc8e")
const SEAL := Color("b03f2c")
const SEAL_HI := Color("de5b45")
const INDIGO_HI := Color("7ba6d4")
const BAMBOO_HI := Color("a8cc93")
const CELADON_HI := Color("a2cfc0")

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
var _bond_level := 0
var _tea_rem := CampNpcs.TEA_SPIRIT_MAX
var _tea_max := CampNpcs.TEA_SPIRIT_MAX
var _beads_rect := Rect2()
var _beads_hovered := false
var _hovered_btn: ArtifactBtn = null

var _dismiss_bg: Control
var _tray: Control
var _name_lbl: Label
var _beads_hit: Control
var _actions_row: HBoxContainer
var _hover_slip: Control

var _venue_btn: ArtifactBtn
var _play_btn: ArtifactBtn
var _gift_btn: ArtifactBtn
var _bag_gift_btn: ArtifactBtn
var _bag_gift_popup: PopupMenu
var _favor_btn: ArtifactBtn
var _moment_btn: ArtifactBtn
var _toast_btn: ArtifactBtn
var _lesson_btn: ArtifactBtn
var _rumor_btn: ArtifactBtn
var _charm_btn: ArtifactBtn
var _keepsake_btn: ArtifactBtn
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
	Typography.apply(_name_lbl, &"heading")
	_name_lbl.add_theme_font_size_override("font_size", 13)
	_name_lbl.add_theme_color_override("font_color", IVORY)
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
	_actions_row.add_theme_constant_override("separation", 4)
	_tray.add_child(_actions_row)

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
	return [_venue_btn, _play_btn, _gift_btn, _bag_gift_btn, _favor_btn, _moment_btn, _toast_btn, _lesson_btn, _rumor_btn, _charm_btn, _keepsake_btn, _wake_btn, _codex_btn]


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

	_name_lbl.text = String(entry.name)

	for b in [_venue_btn, _play_btn, _gift_btn, _bag_gift_btn, _favor_btn, _moment_btn, _toast_btn, _lesson_btn, _rumor_btn, _charm_btn, _keepsake_btn, _wake_btn]:
		b.hide()

	if _is_sleeping:
		_wake_btn.show()
		_wake_btn.disabled = false
		var wake_costs := CampNpcs.action_cost_items(current_npc_id, "wake", _snapshot)
		var wake_ui := CampNpcs.action_plain_ui(current_npc_id, "wake", _snapshot, current_venue_id, _env)
		_wake_btn.configure_artifact("wake_bell", String(wake_ui.caption), "", SEAL_HI, String(wake_ui.detail), "normal", null, wake_costs)
	else:
		# 1. Venue-Specific Signature Action
		var vdone := bool(info.get("venue_done_today", false))
		var vcosts := CampNpcs.action_cost_items(current_npc_id, "venue", _snapshot)
		var vui := CampNpcs.action_plain_ui(current_npc_id, "venue", _snapshot, current_venue_id, _env)
		_venue_btn.show()
		if vdone:
			_venue_btn.disabled = false
			_venue_btn.configure_artifact("teacup_poke", String(vui.caption), "", BAMBOO_HI, String(vui.detail), "normal", null, [])
		else:
			_venue_btn.disabled = not _costs_affordable(vcosts)
			_venue_btn.configure_artifact("seal_hanko", String(vui.caption), "", SEAL_HI, String(vui.detail), "normal", null, vcosts)

		# 2. Daily Play Micro-Game (Omikuji)
		var played := bool(info.get("played_today", false))
		var pcosts := CampNpcs.action_cost_items(current_npc_id, "play", _snapshot)
		var pui := CampNpcs.action_plain_ui(current_npc_id, "play", _snapshot, current_venue_id, _env)
		_play_btn.show()
		if played:
			_play_btn.disabled = true
			_play_btn.configure_artifact("omikuji_box", String(pui.caption), "", MUTED, String(pui.detail), "disabled", null, [])
		else:
			_play_btn.disabled = not _costs_affordable(pcosts)
			_play_btn.configure_artifact("omikuji_box", String(pui.caption), "", BAMBOO_HI, String(pui.detail), "normal", null, pcosts)

		# 3. Gift / Daily Wish (Furoshiki — visual brocade+Noshi signifies Daily Wish without text spoilers!)
		var gifted := bool(info.get("gifted_today", false))
		var wish_p := bool(info.get("wish_pending", false))
		var gcosts := CampNpcs.action_cost_items(current_npc_id, "gift", _snapshot)
		var gui := CampNpcs.action_plain_ui(current_npc_id, "gift", _snapshot, current_venue_id, _env)
		_gift_btn.show()
		if gifted:
			_gift_btn.disabled = true
			_gift_btn.configure_artifact("furoshiki_bundle", String(gui.caption), "", MUTED, String(gui.detail), "disabled", null, [])
		else:
			_gift_btn.disabled = not _costs_affordable(gcosts)
			_gift_btn.configure_artifact(
				"furoshiki_bundle", String(gui.caption), "", GOLD_HI if wish_p else IVORY, String(gui.detail),
				"wish" if wish_p else "normal", UI.icon(String(entry.get("wish_icon", "coin"))), gcosts
			)

		# 3b. Quiet Conditional Bag Gift Box Tray ("送礼盒", visible ONLY when owning >= 1 gift box)
		var owned_gifts := _owned_bag_gifts()
		if not owned_gifts.is_empty():
			_bag_gift_btn.show()
			_bag_gift_btn.disabled = false
			var best_ico: Texture2D = UI.Icons.item(String((owned_gifts[0] as Dictionary).get("icon_id", "uji_tea_box")))
			var bgui := CampNpcs.action_plain_ui(current_npc_id, "bag_gift", _snapshot, current_venue_id, _env)
			_bag_gift_btn.configure_artifact("furoshiki_bundle", String(bgui.caption), "", GOLD_HI, String(bgui.detail), "wish", best_ico, [])

		# 4. Curated 1 Extra Verb on QuickMenu (Lv.5 keepsake_box takes priority at 0 cost!)
		var can_claim_keepsake := bool(info.get("keepsake_claimable", false))
		var can_offer_charm := (not can_claim_keepsake) and _bond_level >= CampNpcs.CHARM_BOND_LEVEL and not bool(npcs_data.get("charm_claimed_today", false))
		var max_ex := 0 if (can_claim_keepsake or can_offer_charm) else 1
		var has_favor := bool(info.get("has_favor", false))
		var moment := CampNpcs.active_moment_for(current_npc_id, _env)
		var has_moment := not moment.is_empty()
		var extras: Array[String] = []
		if max_ex > 0:
			extras = CampNpcs.curated_extra_verbs(current_npc_id, has_favor, has_moment, max_ex, _bond_level)
		_moment_key = String(moment.get("key", "")) if has_moment else ""

		if can_claim_keepsake:
			_keepsake_btn.show()
			_keepsake_btn.disabled = false
			var kui := CampNpcs.action_plain_ui(current_npc_id, "keepsake", _snapshot, current_venue_id, _env)
			_keepsake_btn.configure_artifact("keepsake_box", String(kui.caption), "", GOLD_HI, String(kui.detail), "normal", null, [])
		elif can_offer_charm:
			var cspec := CampNpcs.charm_spec_of(current_npc_id)
			var ccosts := CampNpcs.action_cost_items(current_npc_id, "charm", _snapshot)
			var cui := CampNpcs.action_plain_ui(current_npc_id, "charm", _snapshot, current_venue_id, _env)
			var pal := "%s|%s" % [String(cspec.get("palette_main", "b53e2e")), String(cspec.get("palette_trim", "f4d47c"))]
			_charm_btn.show()
			_charm_btn.disabled = not _costs_affordable(ccosts)
			_charm_btn.configure_artifact("omamori_charm", String(cui.caption), "", GOLD_HI, String(cui.detail), pal, null, ccosts)

		for ev_name in extras:
			match ev_name:
				"moment":
					var mdone := bool(info.get("moment_done_today", false))
					var ema_v := String(moment.get("ema_variant", _moment_key))
					var mcosts := CampNpcs.action_cost_items(current_npc_id, "moment", _snapshot)
					var mui := CampNpcs.action_plain_ui(current_npc_id, "moment", _snapshot, current_venue_id, _env)
					_moment_btn.show()
					if mdone:
						_moment_btn.disabled = true
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", MUTED, String(mui.detail), "disabled", null, [])
					else:
						_moment_btn.disabled = not _costs_affordable(mcosts)
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", GOLD_HI, String(mui.detail), ema_v, null, mcosts)
				"favor":
					var fdone := bool(info.get("favor_done_today", false))
					var fcosts := CampNpcs.action_cost_items(current_npc_id, "favor", _snapshot)
					var fui := CampNpcs.action_plain_ui(current_npc_id, "favor", _snapshot, current_venue_id, _env)
					_favor_btn.show()
					if fdone:
						_favor_btn.disabled = true
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", MUTED, String(fui.detail), "disabled", null, [])
					else:
						_favor_btn.disabled = not _costs_affordable(fcosts)
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", INDIGO_HI, String(fui.detail), "normal", null, fcosts)
				"toast":
					var tdone := bool(info.get("toasted_today", false))
					var tcosts := CampNpcs.action_cost_items(current_npc_id, "toast", _snapshot)
					var tui := CampNpcs.action_plain_ui(current_npc_id, "toast", _snapshot, current_venue_id, _env)
					_toast_btn.show()
					if tdone:
						_toast_btn.disabled = true
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", MUTED, String(tui.detail), "disabled", null, [])
					else:
						_toast_btn.disabled = not _costs_affordable(tcosts)
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", SEAL_HI, String(tui.detail), "normal", null, tcosts)
				"lesson":
					var ldone := bool(info.get("lesson_done_today", false))
					var lcosts := CampNpcs.action_cost_items(current_npc_id, "lesson", _snapshot)
					var lui := CampNpcs.action_plain_ui(current_npc_id, "lesson", _snapshot, current_venue_id, _env)
					_lesson_btn.show()
					if ldone:
						_lesson_btn.disabled = true
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", MUTED, String(lui.detail), "disabled", null, [])
					else:
						_lesson_btn.disabled = not _costs_affordable(lcosts)
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", INDIGO_HI, String(lui.detail), "normal", null, lcosts)
				"rumor":
					var rdone := bool(info.get("rumor_done_today", false)) or int(npcs_data.get("rumors_remaining", CampNpcs.RUMOR_DAILY_CAP)) <= 0
					var rcosts := CampNpcs.action_cost_items(current_npc_id, "rumor", _snapshot)
					var rui := CampNpcs.action_plain_ui(current_npc_id, "rumor", _snapshot, current_venue_id, _env)
					_rumor_btn.show()
					if rdone:
						_rumor_btn.disabled = true
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", MUTED, String(rui.detail), "disabled", null, [])
					else:
						_rumor_btn.disabled = not _costs_affordable(rcosts)
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", GOLD_HI, String(rui.detail), "normal", null, rcosts)

	# Always show miniature 3D stab-bound Codex booklet
	var codex_ui := CampNpcs.action_plain_ui(current_npc_id, "codex", _snapshot, current_venue_id, _env)
	_codex_btn.show()
	_codex_btn.configure_artifact("codex_book", String(codex_ui.caption), "", GOLD_HI, String(codex_ui.detail), "normal", null, [])


func _owned_bag_gifts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var bag: Dictionary = _snapshot.get("bag", {})
	for s_raw in bag.get("slots", []):
		if s_raw is Dictionary and String(s_raw.get("kind", "")) == "item" and String(s_raw.get("use_kind", "")) == "gift_npc" and int(s_raw.get("qty", 0)) > 0:
			out.append(s_raw)
	return out


func _open_bag_gift_menu() -> void:
	if _bag_gift_popup == null or _bag_gift_btn == null or current_npc_id.is_empty():
		return
	var gifts := _owned_bag_gifts()
	if gifts.is_empty():
		return
	_bag_gift_popup.clear()
	var is_art := BagShop.is_artisan_npc(current_npc_id)
	for i in gifts.size():
		var g: Dictionary = gifts[i]
		var gid := String(g.id)
		var gain := int(g.get("bond_gain", 30))
		var tag := ""
		if int(g.get("artisan_bond_gain", 0)) > 0 and is_art:
			gain = int(g.artisan_bond_gain)
			tag = "★匠师偏爱"
		elif bool(g.get("in_season", false)) and int(g.get("season_bond_gain", 0)) > gain:
			gain = int(g.season_bond_gain)
			tag = "·当令"
		_bag_gift_popup.add_item("%s ×%d  （情谊 +%d%s）" % [String(g.name), int(g.qty), gain, tag], i)
		_bag_gift_popup.set_item_metadata(i, gid)
	var r := _bag_gift_btn.get_global_rect()
	_bag_gift_popup.position = Vector2i(int(r.position.x), int(r.position.y - maxi(72, gifts.size() * 28 + 16)))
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
	var nm_w := hfont.get_string_size(_name_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if hfont != null else 96.0
	var perk_w := 0.0
	if not perk_badge_text.is_empty():
		perk_w = (cfont.get_string_size(perk_badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x if cfont != null else 64.0) + 20.0
	var beads_w := float(maxi(1, _tea_max) - 1) * 11.0 + 24.0
	var min_hdr_w := 24.0 + nm_w + 84.0 + perk_w + beads_w + 22.0
	var tray_w := clampf(maxf(float(vis_cnt) * 72.0 + 32.0, min_hdr_w), 278.0, 584.0)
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
	var nm_w := hfont.get_string_size(_name_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if hfont != null else 96.0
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
	var lv_font := Typography.CAPTION
	if lv_font != null and right_cursor + 26.0 < _beads_rect.position.x - 8.0:
		var lv_str := "Lv.%d" % _bond_level
		_tray.draw_string(lv_font, Vector2(floorf(right_cursor), 22.0), lv_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("cbb696"))
		right_cursor += lv_font.get_string_size(lv_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
	if _is_sleeping:
		_tray.draw_circle(Vector2(right_cursor + 2.0, dot_cy), 4.0, Color("8da8db"))
		_tray.draw_circle(Vector2(right_cursor + 4.0, dot_cy - 1.0), 3.2, base_c)
	elif not perk_badge_text.is_empty():
		var cfont := Typography.CAPTION
		if cfont != null:
			var pw := cfont.get_string_size(perk_badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
			var px := floorf(right_cursor)
			if px + pw <= _beads_rect.position.x - 8.0:
				var py := 10.0
				var ph := 16.0
				_tray.draw_rect(Rect2(px + 1.0, py, pw - 2.0, ph), Color("4f331ecc"))
				_tray.draw_rect(Rect2(px, py + 1.0, pw, ph - 2.0), Color("4f331ecc"))
				_tray.draw_rect(Rect2(px + 2.0, py, pw - 4.0, 1.0), Color("e6c178", 0.34))
				_tray.draw_string(cfont, Vector2(px + 6.0, py + 12.0), perk_badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD_HI)


func _draw_hover_slip() -> void:
	var font := Typography.CAPTION
	if font == null:
		return
	if _beads_hovered:
		var txt := "今日互动次数（茶兴） · 余 %d/%d" % [_tea_rem, _tea_max]
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var bw := tw + 18.0
		var bh := 22.0
		var cx := _beads_rect.position.x + _beads_rect.size.x * 0.5
		var p_sz_b := size if size.x > 100.0 else Vector2(1120.0, 700.0)
		var bx := clampf(floorf(cx - bw * 0.5), 12.0 - _tray.position.x, maxf(12.0 - _tray.position.x, p_sz_b.x - 12.0 - _tray.position.x - bw))
		var by := -26.0
		var paper := Color("f7f0df")
		_hover_slip.draw_rect(Rect2(bx + 2.0, by + 3.0, bw - 2.0, bh), Color(0.06, 0.03, 0.01, 0.28))
		_hover_slip.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper)
		_hover_slip.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper)
		_hover_slip.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, 2.0), CELADON_HI)
		_hover_slip.draw_string(font, Vector2(bx + 9.0, by + 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
		return
	if _hovered_btn == null or not is_instance_valid(_hovered_btn) or not _hovered_btn.visible:
		return
	if _hovered_btn.detail_text.is_empty() and _hovered_btn.cost_items.is_empty():
		return
	var target_cx := _hovered_btn.global_position.x - _tray.global_position.x + _hovered_btn.size.x * 0.5
	var p_sz := size if size.x > 100.0 else Vector2(1120.0, 700.0)
	var min_x := 12.0 - _tray.position.x
	var max_x := p_sz.x - 12.0 - _tray.position.x
	Artifacts.draw_action_slip(
		_hover_slip,
		target_cx,
		-26.0,
		min_x,
		max_x,
		_hovered_btn.detail_text,
		_hovered_btn.cost_items,
		font,
		Callable(UI, "icon")
	)
