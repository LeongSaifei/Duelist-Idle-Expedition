extends Control
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Skeuomorphic 「町街茶亭暖廊」 (Camp Neighbors) room mounted as the 4th full-bleed interior inside 本阵.
## Composes the 1120x700 panoramic pixel veranda stage (CampNeighborsStage) with the restrained
## slide-out dark-walnut 茶札 dossier (CampNeighborDossier). Zero CRM lists, zero walls of text.

const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
signal interact_requested(npc_id: String, verb: String)
signal keepsake_toggle_requested(keepsake_id: String)
signal codex_jump_requested(npc_id: String)
signal sound_requested(kind: String)

const NeighborsStage = preload("res://scripts/views/camp/neighbors/camp_neighbors_stage.gd")
const NeighborDossier = preload("res://scripts/views/camp/neighbors/camp_neighbor_dossier.gd")
const DateTray = preload("res://scripts/views/camp/neighbors/camp_npc_date_tray.gd")
const WeddingCeremony = preload("res://scripts/views/camp/neighbors/camp_wedding_ceremony.gd")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const HoverPlacement = preload("res://scripts/views/shared/widgets/hover_placement.gd")
const Artifacts = preload("res://scripts/views/camp/neighbors/camp_tea_artifacts.gd")
const ArtifactBtn = preload("res://scripts/views/camp/neighbors/camp_tea_artifact_btn.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")

const TABLE_W := 864.0
const TABLE_H := 156.0
const STAGE_LIFT_Y := 68.0

var selected_npc_id := ""
var dossier_open := false
var motion_enabled := true
var daylight := Vector3.ZERO
var season := 0
var env_context := {"weather_mode": "clear", "phase": "day", "phenomenon": "", "summer_sun": false, "occasion": ""}

var _snapshot: Dictionary = {}
var _dossier_t := 0.0
var _dossier_tween: Tween
var _brazier_hovered := false

var _ground_ext: TextureRect
var stage: NeighborsStage
var tea_party_btn: ArtifactBtn
var _brazier_slip: Control
var dossier_slot: Control
var dossier: NeighborDossier
var date_tray: DateTray
var wedding_ceremony: WeddingCeremony


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true

	# Seamless shader-matched raked-gravel garden extension revealed at the bottom edge when stage lifts!
	_ground_ext = TextureRect.new()
	_ground_ext.name = "VerandaGroundExtension"
	_ground_ext.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground_ext.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground_ext.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ground_ext.stretch_mode = TextureRect.STRETCH_SCALE
	_ground_ext.flip_v = true
	_ground_ext.visible = false
	add_child(_ground_ext)

	stage = NeighborsStage.new()
	stage.name = "NeighborsStage"
	stage.neighbor_clicked.connect(_on_neighbor_clicked)
	stage.empty_clicked.connect(_on_empty_clicked)
	stage.prop_interacted.connect(_on_prop_interacted)
	stage.wing_changed.connect(func(_w: int):
		sound_requested.emit("paper")
		_sync_ground_ext())
	add_child(stage)

	# Standalone physical Charcoal Brazier + Cast-Iron Teapot in bottom-left veranda corner (zero box chrome!)
	tea_party_btn = ArtifactBtn.new()
	tea_party_btn.name = "TeaPartyButton"
	tea_party_btn.custom_minimum_size = Vector2(96, 102)
	tea_party_btn.grounded_plaque = true
	tea_party_btn.configure_artifact("brazier_kettle", GameText.npc_interactions("camp_npcs.action_plain_ui.tea_party.caption_2"), "", Color("fae294"), "", "normal", null, [])
	tea_party_btn.hover_detail_changed.connect(func(_b: Button, active: bool):
		_brazier_hovered = active
		if is_instance_valid(_brazier_slip):
			_brazier_slip.queue_redraw())
	tea_party_btn.pressed.connect(func():
		interact_requested.emit("all", "tea_party"))
	add_child(tea_party_btn)

	_brazier_slip = Control.new()
	_brazier_slip.name = "BrazierHoverSlip"
	_brazier_slip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_brazier_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brazier_slip.z_index = 12
	_brazier_slip.draw.connect(_draw_brazier_slip)
	add_child(_brazier_slip)

	dossier_slot = Control.new()
	dossier_slot.name = "DossierSlot"
	dossier_slot.visible = false
	dossier_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dossier_slot)

	dossier = NeighborDossier.new()
	dossier.name = "NeighborDossier"
	dossier.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dossier.interact_requested.connect(func(npc_id: String, verb: String):
		interact_requested.emit(npc_id, verb))
	dossier.codex_jump_requested.connect(func(npc_id: String):
		sound_requested.emit("wood")
		codex_jump_requested.emit(npc_id))
	dossier.keepsake_toggle_requested.connect(func(ks_id: String):
		sound_requested.emit("seal")
		keepsake_toggle_requested.emit(ks_id))
	dossier.close_requested.connect(func():
		sound_requested.emit("paper")
		set_dossier_open(false, true))
	dossier.cycle_requested.connect(_on_cycle_neighbor)
	dossier_slot.add_child(dossier)

	date_tray = DateTray.new()
	date_tray.name = "NeighborDateTray"
	date_tray.sound_requested.connect(func(kind: String):
		sound_requested.emit(kind))
	date_tray.choice_selected.connect(func(npc_id: String, idx: int):
		interact_requested.emit(npc_id, "date:%d" % idx))
	add_child(date_tray)

	wedding_ceremony = WeddingCeremony.new()
	wedding_ceremony.name = "NeighborWeddingCeremony"
	wedding_ceremony.sound_requested.connect(func(kind: String):
		sound_requested.emit(kind))
	add_child(wedding_ceremony)

	resized.connect(func(): _apply_dossier_progress(_dossier_t))


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if stage != null:
		stage.set_motion_enabled(enabled)
	if dossier != null:
		dossier.set_motion_enabled(enabled)
	if tea_party_btn != null:
		tea_party_btn.set_motion_enabled(enabled)
	if date_tray != null:
		date_tray.set_motion_enabled(enabled)
	if wedding_ceremony != null:
		wedding_ceremony.set_motion_enabled(enabled)
	if not enabled and _dossier_tween != null:
		_dossier_tween.kill()
		_dossier_tween = null
		_apply_dossier_progress(1.0 if dossier_open else 0.0)


func set_environment(new_daylight: Vector3, new_env := {}, new_season := -1) -> void:
	daylight = new_daylight
	if new_season >= 0:
		season = clampi(new_season, 0, 3)
	if not new_env.is_empty():
		env_context = new_env.duplicate()
	var lvl := int(_snapshot.get("camp", {}).get("level", 1))
	if stage != null:
		stage.set_environment(daylight, season, lvl, env_context)
		_sync_ground_ext()
	if dossier_open and not selected_npc_id.is_empty() and not _snapshot.is_empty():
		dossier.present_neighbor(_snapshot, selected_npc_id, env_context, daylight)


func present(full_snapshot: Dictionary) -> void:
	_snapshot = full_snapshot
	var lvl := int(full_snapshot.get("camp", {}).get("level", 1))
	var npcs_data: Dictionary = full_snapshot.get("camp_npcs", {}).duplicate(true)
	# Enrich moment_pending using live env_context so scene sparkles stay real-time accurate!
	var by_id: Dictionary = npcs_data.get("by_id", {})
	var occ_live := CampNpcs.active_festival_id(env_context, full_snapshot)
	for id in by_id:
		var info: Dictionary = by_id[id]
		if bool(info.get("unlocked", false)):
			var m := CampNpcs.active_moment_for(String(id), env_context)
			info["moment"] = m
			var is_occ_m := not occ_live.is_empty() and String(m.get("key", "")).begins_with("occasion:")
			info["moment_pending"] = (not bool(info.get("festival_done_today", false))) if is_occ_m else (not m.is_empty() and not bool(info.get("moment_done_today", false)))
	if stage != null:
		stage.set_environment(daylight, season, lvl, env_context)
		stage.present_neighbors(npcs_data, selected_npc_id)
		_sync_ground_ext()
	_refresh_tea_party_btn(full_snapshot, npcs_data)
	if dossier_open and not selected_npc_id.is_empty():
		dossier.present_neighbor(_snapshot, selected_npc_id, env_context, daylight)


func _refresh_tea_party_btn(full_snapshot: Dictionary, npcs_data: Dictionary) -> void:
	if tea_party_btn == null:
		return
	var done := bool(npcs_data.get("tea_party_done", false))
	var cost := int(npcs_data.get("tea_party_cost", CampNpcs.TEA_PARTY_WOOD_COST))
	var tea_need := int(npcs_data.get("tea_party_spirit_cost", CampNpcs.TEA_PARTY_SPIRIT_COST))
	var tea_rem := int(npcs_data.get("tea_spirit_remaining", CampNpcs.TEA_SPIRIT_MAX))
	var wood := int(full_snapshot.get("wood", 0))
	var tp_ui := CampNpcs.action_plain_ui("all", "tea_party", full_snapshot, "veranda", env_context)
	if done:
		tea_party_btn.disabled = true
		tea_party_btn.configure_artifact("brazier_kettle", String(tp_ui.caption), "", Color("9c8b76"), String(tp_ui.detail), "disabled", null, [])
	else:
		var costs := CampNpcs.action_cost_items("all", "tea_party", full_snapshot)
		tea_party_btn.disabled = wood < cost or tea_rem < tea_need
		tea_party_btn.configure_artifact("brazier_kettle", String(tp_ui.caption), "", Color("fae294"), String(tp_ui.detail), "normal", null, costs)
	_layout_tea_party_btn()


func _layout_tea_party_btn() -> void:
	if tea_party_btn == null or size.x < 40.0 or size.y < 40.0:
		return
	var sz := Vector2(96.0, 102.0)
	tea_party_btn.position = Vector2(18.0, size.y - sz.y - 10.0)
	tea_party_btn.size = sz


func select_npc(npc_id: String, animate := true) -> void:
	if npc_id.is_empty() or not CampNpcs.is_known(npc_id):
		set_dossier_open(false, animate)
		return
	var lvl := int(_snapshot.get("camp", {}).get("level", 1))
	if not CampNpcs.is_unlocked(npc_id, lvl):
		return
	selected_npc_id = npc_id
	if stage != null:
		var tw := stage.wing_of(npc_id)
		if tw != stage.current_wing:
			stage.set_wing(tw, false)
		stage.set_selected_neighbor(npc_id)
		var npcs_blk: Dictionary = _snapshot.get("camp_npcs", {})
		var sel_info: Dictionary = (npcs_blk.get("by_id", {}) as Dictionary).get(npc_id, {})
		var line := CampNpcs.contextual_line(npc_id, env_context, "greet", 0, int(sel_info.get("bond_level", 0)), int(npcs_blk.get("day", 0)))
		stage.show_bubble(npc_id, line, false, true)
	if dossier != null and not _snapshot.is_empty():
		dossier.present_neighbor(_snapshot, npc_id, env_context, daylight)
	set_dossier_open(true, animate)


func attention_neighbor_ids() -> Array[String]:
	var out: Array[String] = []
	var npcs_blk: Dictionary = _snapshot.get("camp_npcs", {}) if _snapshot.get("camp_npcs") is Dictionary else {}
	var by_id: Dictionary = npcs_blk.get("by_id", {}) if npcs_blk.get("by_id") is Dictionary else {}
	var occ_live := CampNpcs.active_festival_id(env_context, _snapshot)
	for id in CampNpcs.all_ids():
		var info: Dictionary = by_id.get(id, {})
		if info.is_empty() or not bool(info.get("unlocked", false)):
			continue
		var has_wish := bool(info.get("has_wish", false)) and not bool(info.get("wish_done_today", false))
		var has_favor := bool(info.get("favor_available", false)) and not bool(info.get("favor_done_today", false))
		var has_ks := bool(info.get("keepsake_claimable", false))
		var has_spouse_gift := bool(info.get("spouse_gift_ready", false))
		var has_marry := bool(info.get("can_marry", false))
		var has_bday := bool(info.get("is_birthday_today", false)) and not bool(info.get("birthday_done_today", false))
		var has_story := bool(info.get("story_available", false))
		var has_unmet := not bool(info.get("met", true))
		var has_fest := not occ_live.is_empty() and not bool(info.get("festival_done_today", false))
		var has_moment := bool(info.get("moment_pending", false))
		if has_wish or has_favor or has_ks or has_spouse_gift or has_marry or has_bday or has_story or has_unmet or has_fest or has_moment:
			out.append(id)
	return out


func jump_next_attention() -> bool:
	var list := attention_neighbor_ids()
	if list.is_empty():
		return false
	var idx := list.find(selected_npc_id)
	var next_id := list[0] if idx < 0 else list[(idx + 1) % list.size()]
	sound_requested.emit("wood")
	select_npc(next_id, true)
	return true


func set_dossier_open(open: bool, animate := true) -> void:
	var next_open := open and not selected_npc_id.is_empty()
	dossier_open = next_open
	if not next_open:
		selected_npc_id = ""
		if stage != null:
			stage.set_selected_neighbor("")
	if _dossier_tween != null:
		_dossier_tween.kill()
		_dossier_tween = null
	var target_t := 1.0 if next_open else 0.0
	if animate and motion_enabled and is_visible_in_tree():
		if next_open and dossier_slot != null:
			dossier_slot.visible = true
		_dossier_tween = TweenSlots.restart_tween(self, &"dossier_tween").set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_dossier_tween.tween_method(_apply_dossier_progress, _dossier_t, target_t, 0.16)
		if not next_open:
			_dossier_tween.finished.connect(func():
				if not dossier_open and dossier_slot != null:
					dossier_slot.visible = false)
	else:
		_apply_dossier_progress(target_t)
		if dossier_slot != null:
			dossier_slot.visible = next_open


func clear_hover_state() -> void:
	if stage != null and stage.has_method("clear_hover_state"):
		stage.clear_hover_state()


func reset_session() -> void:
	set_dossier_open(false, false)
	if date_tray != null and date_tray.has_method("handle_escape"):
		date_tray.handle_escape()
	if wedding_ceremony != null and wedding_ceremony.has_method("handle_escape"):
		wedding_ceremony.handle_escape()
	clear_hover_state()


func handle_escape() -> bool:
	if wedding_ceremony != null and wedding_ceremony.handle_escape():
		sound_requested.emit("paper")
		return true
	if date_tray != null and date_tray.handle_escape():
		sound_requested.emit("paper")
		return true
	if dossier_open:
		set_dossier_open(false, true)
		return true
	return false


func apply_interaction_feedback(result: Dictionary) -> void:
	if not bool(result.get("ok", false)):
		return
	var verb := String(result.get("verb", "greet"))
	if verb == "tea_party":
		var guests: Array = result.get("guests", [])
		if stage != null:
			stage.play_tea_party_celebration(guests)
			var fest_item := String(result.get("festival_item_name", ""))
			var party_reward := String(result.get("reward_text", ""))
			var party_banner := fest_item if party_reward.is_empty() else (CopyFormat.meta(fest_item, party_reward) if not fest_item.is_empty() else party_reward)
			if not guests.is_empty() and not party_banner.is_empty():
				stage.play_interaction_vfx(String(guests[0]), "tea_pour", 0, true, party_banner)
		sound_requested.emit("tea_served")
		return
	var npc_id := String(result.get("npc_id", selected_npc_id))
	var delta := int(result.get("bond_delta", 0))
	var leveled := bool(result.get("leveled_up", false))
	var wish_hit := bool(result.get("wish_hit", false))
	var play_great := bool(result.get("play_great", false))
	var play_tag := String(result.get("play_tag", ""))
	var reward_text := String(result.get("reward_text", ""))
	if not play_tag.is_empty():
		reward_text = play_tag if reward_text.is_empty() else (CopyFormat.meta(play_tag, reward_text))
	var npc := CampNpcs.npc_of(npc_id)
	var anim_kind := "wake" if verb == "wake" else String(npc.get("anim_kind", "tea_pour"))
	var line := CampNpcs.feedback_line(result, env_context)
	if stage != null:
		stage.show_bubble(npc_id, line, verb != "wake" and (leveled or wish_hit or play_great or verb in ["gift", "wish_gift", "favor", "moment", "toast", "lesson", "festival", "stroll"]))
		stage.play_interaction_vfx(npc_id, anim_kind, delta, verb != "wake" and (leveled or wish_hit or play_great or verb in ["favor", "moment", "toast", "lesson", "festival", "stroll"]), reward_text)
	if verb == "wake":
		sound_requested.emit("wood")
	elif leveled or wish_hit or play_great or verb == "festival":
		sound_requested.emit("chime")
	elif verb in ["moment", "favor", "toast", "lesson", "stroll"]:
		sound_requested.emit("seal")
	else:
		sound_requested.emit("paper")


func _sync_ground_ext() -> void:
	if _ground_ext == null or stage == null:
		return
	var tex := stage.get_ground_ext_texture()
	if tex != null:
		_ground_ext.texture = tex
	var mat := stage.get_backdrop_material()
	if mat != null:
		_ground_ext.material = mat


func _draw_brazier_slip() -> void:
	if not _brazier_hovered or tea_party_btn == null or not tea_party_btn.visible:
		return
	if not tea_party_btn.has_hover_copy():
		return
	var font := Typography.CAPTION
	if font == null:
		return
	Artifacts.draw_action_slip(
		_brazier_slip,
		HoverPlacement.rect_in(_brazier_slip, tea_party_btn),
		tea_party_btn.detail_text,
		tea_party_btn.cost_items,
		font
	)


func _apply_dossier_progress(t: float) -> void:
	_dossier_t = clampf(t, 0.0, 1.0)
	_layout_tea_party_btn()
	if dossier_slot != null and size.x > 40.0:
		var tw := minf(TABLE_W, size.x - 138.0)
		var th := TABLE_H
		var slide_y := (1.0 - _dossier_t) * (th + 24.0)
		var left_x := floorf(maxf(124.0, (size.x - tw) * 0.5 + 24.0))
		dossier_slot.position = Vector2(left_x, size.y - th - 6.0 + slide_y)
		dossier_slot.size = Vector2(tw, th)
		dossier_slot.modulate.a = clampf(0.15 + _dossier_t * 0.85, 0.0, 1.0)
	var lift := roundf(STAGE_LIFT_Y * _dossier_t)
	if stage != null:
		# Layout-safe gentle upward camera tilt so ALL 14 neighbors stay above the Lacquer Tea Table!
		stage.offset_top = -lift
		stage.offset_bottom = -lift
		stage.set_drawer_transition(_dossier_t, 0.0, dossier_open)
	if _ground_ext != null and size.x > 40.0:
		_ground_ext.visible = lift > 0.5
		if _ground_ext.visible:
			_sync_ground_ext()
			_ground_ext.position = Vector2(0.0, size.y - lift - 2.0)
			_ground_ext.size = Vector2(size.x, lift + 4.0)


func _on_neighbor_clicked(npc_id: String) -> void:
	if dossier_open and selected_npc_id == npc_id:
		sound_requested.emit("paper")
		set_dossier_open(false, true)
		return
	sound_requested.emit("wood")
	select_npc(npc_id, true)


func _on_empty_clicked() -> void:
	if dossier_open:
		sound_requested.emit("paper")
		set_dossier_open(false, true)


func _on_prop_interacted(prop_id: String) -> void:
	if prop_id == "tea_kettle" and tea_party_btn != null and not tea_party_btn.disabled:
		interact_requested.emit("all", "tea_party")
		return
	if prop_id in ["wind_chime", "tsukubai"]:
		sound_requested.emit("chime")
	elif prop_id in ["stone_lantern", "dango_tray"]:
		sound_requested.emit("paper")
	else:
		sound_requested.emit("wood")


func step_wing(direction: int) -> bool:
	if stage == null:
		return false
	return stage.step_wing(direction, true)


func step_neighbor(direction: int) -> bool:
	if _snapshot.is_empty():
		return false
	var lvl := int(_snapshot.get("camp", {}).get("level", 1))
	var unlocked: Array[String] = []
	for entry in CampNpcs.NPCS:
		var nid := String(entry.id)
		if CampNpcs.is_unlocked(nid, lvl):
			unlocked.append(nid)
	if unlocked.is_empty():
		return false
	var idx := unlocked.find(selected_npc_id)
	var next_idx: int
	if not dossier_open or idx < 0:
		next_idx = 0 if direction >= 0 else unlocked.size() - 1
	else:
		next_idx = posmod(idx + direction, unlocked.size())
	sound_requested.emit("paper")
	select_npc(unlocked[next_idx], not dossier_open)
	return true


func _on_cycle_neighbor(direction: int) -> void:
	step_neighbor(direction)
