extends "res://scripts/views/shared/interior_stage_base.gd"
## Full-bleed 1120x700 skeuomorphic Japanese Council & Architect Hall ("本阵议事堂 · 营造案台"):
## - 560x350 offline 2x pixel-art interior with live Kumiko shoji daylight/weather window
## - Grand cedar architect's drafting table holding the live 5-tier procedural Main Hall scale model
## - Diegetic cedar milestone wooden tag below the drafting table showing the next camp tier unlock

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const MainHallShader = preload("res://assets/camp/main_hall/main_hall_interior.gdshader")
const MainHallTex: Texture2D = preload("res://assets/camp/main_hall/main_hall_interior.png")
const ProceduralBuildings = preload("res://scripts/views/camp/camp_buildings_procedural.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")

var motion_enabled := true
var elapsed := 0.0
var daylight := Vector3.ZERO
var season := 0
var camp_level := 1
var blueprint_active := false
var upgrade_flash := 0.0
var _milestone_text := ""

var _backdrop: TextureRect
var _backdrop_material: ShaderMaterial
var _overlay: Control


func _init() -> void:
	configure_stage()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_backdrop = make_backdrop("MainHallBackdrop", MainHallShader)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.texture = MainHallTex
	_backdrop_material = _backdrop.material as ShaderMaterial
	add_child(_backdrop)

	_overlay = make_overlay("MainHallMilestoneOverlay", _draw_milestone_tag)
	add_child(_overlay)

	MotionGuard.bind(self, _sync_process, false)
	_sync_shader_uniforms()
	_sync_process()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		elapsed = 0.0
		upgrade_flash = 0.0
	_sync_shader_uniforms()
	_sync_process()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func set_environment(new_daylight: Vector3, new_season := -1, new_level := -1) -> void:
	var changed := not daylight.is_equal_approx(new_daylight)
	daylight = new_daylight
	if new_season >= 0 and season != clampi(new_season, 0, 3):
		season = clampi(new_season, 0, 3)
		changed = true
	if new_level >= 1 and camp_level != clampi(new_level, 1, 39):
		camp_level = clampi(new_level, 1, 39)
		_milestone_text = _compute_milestone_text(camp_level)
		changed = true
	if changed:
		_sync_shader_uniforms()
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()


func set_blueprint_active(active: bool) -> void:
	if blueprint_active != active:
		blueprint_active = active
		_sync_shader_uniforms()
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()


func is_blueprint_active() -> bool:
	return blueprint_active


func clear_hover_state() -> void:
	pass


func reset_session() -> void:
	blueprint_active = false
	upgrade_flash = 0.0
	_milestone_text = ""
	_sync_shader_uniforms()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func trigger_upgrade_flash() -> void:
	upgrade_flash = 1.0 if motion_enabled else 0.0
	_sync_shader_uniforms()


func present(snapshot: Dictionary) -> void:
	var lvl := clampi(int(snapshot.get("camp", {}).get("level", camp_level)), 1, 39)
	camp_level = lvl
	var next_txt := _compute_milestone_text(lvl)
	if next_txt != _milestone_text:
		_milestone_text = next_txt
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()
	_sync_shader_uniforms()


func milestone_text() -> String:
	return _milestone_text


func _compute_milestone_text(lvl: int) -> String:
	var next_tier_lvl := -1
	var features := PackedStringArray()
	# 1. Next CampNpcs unlock tier (dynamically from CampNpcs.UNLOCK_TIERS)
	for tier_lvl in CampNpcs.UNLOCK_TIERS:
		if int(tier_lvl) > lvl:
			next_tier_lvl = int(tier_lvl)
			break
	# 2. Next residence floor unlock (dynamically from Data.residence_next_floor_camp)
	var next_floor_lvl := Data.residence_next_floor_camp(lvl)
	# Pick earliest upcoming milestone level
	var target_lvl := next_tier_lvl
	if next_floor_lvl > 0 and (target_lvl < 0 or next_floor_lvl < target_lvl):
		target_lvl = next_floor_lvl
	if target_lvl <= 0:
		return ""
	if next_tier_lvl == target_lvl:
		var count_new := CampNpcs.tier_unlocked_npcs(target_lvl).size()
		if count_new > 0:
			features.append(GameText.camp_ui("camp_main_hall_stage.milestone.new_npc_one") if count_new <= 1 else GameText.camp_ui("camp_main_hall_stage.milestone.new_npc_many") % count_new)
	if next_floor_lvl == target_lvl:
		features.append(GameText.camp_ui("camp_main_hall_stage.milestone.floor") % Data.residence_unlocked_floors(target_lvl))
	if ProceduralBuildings.stage_tier(target_lvl) > ProceduralBuildings.stage_tier(lvl):
		features.append(GameText.camp_ui("camp_main_hall_stage.milestone.renovate"))
	if features.is_empty():
		return ""
	var all_parts := PackedStringArray([GameText.camp_ui("camp_main_hall_stage.milestone.prefix"), CopyFormat.level(target_lvl)])
	all_parts.append_array(features)
	return CopyFormat.join_meta(all_parts)


func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled and is_visible_in_tree())


func _process(delta: float) -> void:
	elapsed += delta
	if upgrade_flash > 0.0:
		upgrade_flash = maxf(0.0, upgrade_flash - delta * 1.15)
	_sync_shader_uniforms()


func _sync_shader_uniforms() -> void:
	if _backdrop_material == null:
		return
	_backdrop_material.set_shader_parameter("tier", float(ProceduralBuildings.stage_tier(camp_level)))
	_backdrop_material.set_shader_parameter("elapsed", elapsed)
	_backdrop_material.set_shader_parameter("motion_enabled", 1.0 if motion_enabled else 0.0)
	_backdrop_material.set_shader_parameter("blueprint_mode", 1.0 if blueprint_active else 0.0)
	_backdrop_material.set_shader_parameter("upgrade_flash", upgrade_flash)


func _draw_milestone_tag() -> void:
	if _milestone_text.is_empty() or size.x < 400.0 or size.y < 300.0:
		return
	var font := UI.Typography.CAPTION
	if font == null:
		return
	var fs := 12
	var tw := UI.Typography.text_width(font, _milestone_text, fs)
	var pw := clampf(tw + 26.0, 160.0, 480.0)
	var ph := 26.0
	# Centered cleanly along the lower front apron below the cedar drafting table (x ≈ 362, y ≈ 664)
	var cx := floorf(size.x * 0.323)
	var px := floorf(clampf(cx - pw * 0.5, 24.0, size.x * 0.62 - pw))
	var py := floorf(size.y - ph - 12.0)
	var r := Rect2(px, py, pw, ph)
	# Recessed dark-walnut wooden architectural tag (zero outer wireframe border, warm bevel highlight)
	_overlay.draw_rect(Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.05, 0.03, 0.02, 0.34))
	_overlay.draw_rect(r, Color("3b271be6"))
	_overlay.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.5), Color(0.92, 0.78, 0.52, 0.36))
	# Two miniature brass tack pins at ends
	_overlay.draw_rect(Rect2(r.position.x + 6.0, r.position.y + ph * 0.5 - 1.5, 3.0, 3.0), Color("d9ad52"))
	_overlay.draw_rect(Rect2(r.end.x - 9.0, r.position.y + ph * 0.5 - 1.5, 3.0, 3.0), Color("d9ad52"))
	var ty := py + ph * 0.5 + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	UI.Typography.draw_text(_overlay, font, Vector2(px + (pw - tw) * 0.5, ty), _milestone_text, fs, Color("f5e5c4"))
