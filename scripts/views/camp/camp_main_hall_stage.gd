extends "res://scripts/views/shared/interior_stage_base.gd"
## Full-bleed 1120x700 skeuomorphic Japanese Council & Architect Hall ("本阵议事堂 · 营造案台"):
## - 560x350 offline 2x pixel-art interior with live Kumiko shoji daylight/weather window
## - Grand cedar architect's drafting table holding the live 5-tier procedural Main Hall scale model
## - 4 diegetic interactive desk/tokonoma craft props (Andon lantern, rolled blueprint tubes, cinnabar seal box, seasonal celadon vase)
## - 5-tier Tokonoma hanging accent evolving with camp architectural stage + cedar milestone tag below table

signal blueprint_roll_clicked
signal decree_requested(decree_id: String)
signal sound_requested(kind: String)

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const MainHallShader = preload("res://assets/camp/main_hall/main_hall_interior.gdshader")
const MainHallTex: Texture2D = preload("res://assets/camp/main_hall/main_hall_interior.png")
const ProceduralBuildings = preload("res://scripts/views/camp/camp_buildings_procedural.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const CampHub = preload("res://scripts/models/camp_hub.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")

const ART_W := 560.0
const ART_H := 350.0
const PROP_ART_RECTS := {
	"decree": Rect2(22.0, 64.0, 26.0, 62.0),
	"lantern": Rect2(50.0, 220.0, 28.0, 48.0),
	"blueprint_roll": Rect2(84.0, 300.0, 110.0, 20.0),
	"seal_box": Rect2(264.0, 264.0, 32.0, 24.0),
	"vase": Rect2(326.0, 158.0, 32.0, 50.0),
}

var motion_enabled := true
var elapsed := 0.0
var daylight := Vector3.ZERO
var season := 0
var camp_level := 1
var blueprint_active := false
var upgrade_flash := 0.0
var _lantern_flare := 0.0
var _seal_shimmer := 0.0
var _hovered_prop := ""
var _vase_particles: Array[Dictionary] = []
var _milestone_text := ""
var _decree_id := CampHub.DEFAULT_DECREE
var _decree_short := ""
var _decrees: Array = []
var _decree_rack_open := false
var _hovered_decree_idx := -1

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

	_overlay = make_overlay("MainHallMilestoneOverlay", _draw_overlay)
	add_child(_overlay)

	MotionGuard.bind(self, _sync_process, false)
	_sync_shader_uniforms()
	_sync_process()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		elapsed = 0.0
		upgrade_flash = 0.0
		_lantern_flare = 0.0
		_seal_shimmer = 0.0
		_vase_particles.clear()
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
	if not _hovered_prop.is_empty() or _hovered_decree_idx != -1:
		_hovered_prop = ""
		_hovered_decree_idx = -1
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()


func hovered_prop() -> String:
	return _hovered_prop


func is_decree_rack_open() -> bool:
	return _decree_rack_open


func active_decree_id() -> String:
	return _decree_id


func handle_escape() -> bool:
	if _decree_rack_open:
		_decree_rack_open = false
		_hovered_decree_idx = -1
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()
		return true
	return false


func _decree_rack_rect() -> Rect2:
	var pr := prop_rect("decree")
	if not pr.has_area():
		return Rect2()
	var rw := 214.0
	var rh := 152.0
	return Rect2(floorf(pr.end.x + 8.0), floorf(pr.position.y - 2.0), rw, rh)


func decree_slip_rect(index: int) -> Rect2:
	var rr := _decree_rack_rect()
	if not rr.has_area() or index < 0 or index >= 3:
		return Rect2()
	var top := rr.position.y + 28.0 + float(index) * 40.0
	return Rect2(rr.position.x + 8.0, top, rr.size.x - 16.0, 36.0)


func prop_rect(prop_id: String) -> Rect2:
	if not PROP_ART_RECTS.has(prop_id) or size.x < 120.0 or size.y < 100.0:
		return Rect2()
	var ar: Rect2 = PROP_ART_RECTS[prop_id]
	var sx := size.x / ART_W
	var sy := size.y / ART_H
	return Rect2(floorf(ar.position.x * sx), floorf(ar.position.y * sy), floorf(ar.size.x * sx), floorf(ar.size.y * sy))


func _prop_at(pos: Vector2) -> String:
	for pid in ["decree", "lantern", "blueprint_roll", "seal_box", "vase"]:
		if prop_rect(pid).has_point(pos):
			return pid
	return ""


func handle_hover(pos: Vector2) -> bool:
	if _decree_rack_open:
		var next_idx := -1
		for i in mini(3, _decrees.size()):
			if decree_slip_rect(i).has_point(pos):
				next_idx = i
				break
		if next_idx != _hovered_decree_idx:
			_hovered_decree_idx = next_idx
			if is_instance_valid(_overlay):
				_overlay.queue_redraw()
		if next_idx >= 0 or _decree_rack_rect().has_point(pos):
			return true
	var next_prop := _prop_at(pos)
	if next_prop != _hovered_prop or _hovered_decree_idx != -1:
		_hovered_prop = next_prop
		_hovered_decree_idx = -1
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()
	return not _hovered_prop.is_empty()


func handle_click(pos: Vector2) -> bool:
	if _decree_rack_open:
		for i in mini(3, _decrees.size()):
			if decree_slip_rect(i).has_point(pos):
				var target_id := String((_decrees[i] as Dictionary).get("id", ""))
				_decree_rack_open = false
				_hovered_decree_idx = -1
				sound_requested.emit("seal")
				if not target_id.is_empty():
					decree_requested.emit(target_id)
				if is_instance_valid(_overlay):
					_overlay.queue_redraw()
				return true
		if not prop_rect("decree").has_point(pos):
			_decree_rack_open = false
			_hovered_decree_idx = -1
			if is_instance_valid(_overlay):
				_overlay.queue_redraw()
			return _decree_rack_rect().has_point(pos)
	var hit := _prop_at(pos)
	if hit.is_empty():
		return false
	match hit:
		"decree":
			_decree_rack_open = not _decree_rack_open
			_hovered_decree_idx = -1
			sound_requested.emit("wood")
		"lantern":
			_lantern_flare = 1.0 if motion_enabled else 0.0
			_sync_shader_uniforms()
			sound_requested.emit("lantern_sway")
		"blueprint_roll":
			sound_requested.emit("paper")
			blueprint_roll_clicked.emit()
		"seal_box":
			_seal_shimmer = 1.0 if motion_enabled else 0.0
			sound_requested.emit("seal")
		"vase":
			sound_requested.emit("paper")
			if motion_enabled:
				_spawn_vase_petals()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()
	return true


func _spawn_vase_petals() -> void:
	var vr := prop_rect("vase")
	var origin := Vector2(vr.position.x + vr.size.x * 0.52, vr.position.y + vr.size.y * 0.28)
	var palette := _season_blossom_colors()
	for i in 6:
		var spread := float(i - 2.5) * 8.0
		_vase_particles.append({
			"pos": origin + Vector2(spread * 0.4, -float(i % 2) * 6.0),
			"vel": Vector2(spread * 1.4 - 6.0, 18.0 + float(i % 3) * 8.0),
			"age": 0.0,
			"life": 1.35 + float(i % 3) * 0.25,
			"col": palette[i % palette.size()],
			"size": 4.0 if i % 2 == 0 else 3.0,
		})
	if _vase_particles.size() > 18:
		_vase_particles = _vase_particles.slice(_vase_particles.size() - 18)


func _season_blossom_colors() -> Array[Color]:
	match season:
		0:
			return [Color("f5b5c4"), Color("fbd8e0"), Color("e68da5")] # Spring sakura
		1:
			return [Color("6da860"), Color("92c77d"), Color("f0f4df")] # Summer bamboo & iris
		2:
			return [Color("d95932"), Color("e89a38"), Color("b83c24")] # Autumn maple
		_:
			return [Color("e65a6e"), Color("f7edf0"), Color("c93b52")] # Winter plum


func reset_session() -> void:
	blueprint_active = false
	upgrade_flash = 0.0
	_lantern_flare = 0.0
	_seal_shimmer = 0.0
	_hovered_prop = ""
	_decree_rack_open = false
	_hovered_decree_idx = -1
	_vase_particles.clear()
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
	var hub: Dictionary = snapshot.get("camp_hub", {}) if snapshot.get("camp_hub") is Dictionary else {}
	var next_dec := String(hub.get("decree_id", CampHub.DEFAULT_DECREE))
	var next_short := String(hub.get("decree_short", CampHub.decree_short(next_dec)))
	var next_list: Array = hub.get("decrees", CampHub.decree_specs(next_dec))
	var dirty := next_dec != _decree_id or next_short != _decree_short or _decrees.is_empty()
	_decree_id = next_dec
	_decree_short = next_short
	_decrees = next_list
	var next_txt := _compute_milestone_text(lvl)
	if next_txt != _milestone_text:
		_milestone_text = next_txt
		dirty = true
	if dirty and is_instance_valid(_overlay):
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
	var dirty_overlay := false
	if upgrade_flash > 0.0:
		upgrade_flash = maxf(0.0, upgrade_flash - delta * 1.15)
	if _lantern_flare > 0.0:
		_lantern_flare = maxf(0.0, _lantern_flare - delta * 1.65)
	if _seal_shimmer > 0.0:
		_seal_shimmer = maxf(0.0, _seal_shimmer - delta * 1.9)
		dirty_overlay = true
	if not _vase_particles.is_empty():
		dirty_overlay = true
		for i in range(_vase_particles.size() - 1, -1, -1):
			var p: Dictionary = _vase_particles[i]
			p["age"] = float(p.age) + delta
			var sway := sin(elapsed * 4.0 + float(i) * 1.3) * 12.0
			p["pos"] = Vector2(p.pos) + (Vector2(p.vel) + Vector2(sway, 0.0)) * delta
			if float(p.age) >= float(p.life):
				_vase_particles.remove_at(i)
	_sync_shader_uniforms()
	if dirty_overlay and is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _sync_shader_uniforms() -> void:
	if _backdrop_material == null:
		return
	_backdrop_material.set_shader_parameter("tier", float(ProceduralBuildings.stage_tier(camp_level)))
	_backdrop_material.set_shader_parameter("elapsed", elapsed)
	_backdrop_material.set_shader_parameter("motion_enabled", 1.0 if motion_enabled else 0.0)
	_backdrop_material.set_shader_parameter("blueprint_mode", 1.0 if blueprint_active else 0.0)
	_backdrop_material.set_shader_parameter("upgrade_flash", upgrade_flash)
	_backdrop_material.set_shader_parameter("lantern_flare", _lantern_flare)


func _draw_overlay() -> void:
	if size.x < 400.0 or size.y < 300.0:
		return
	_draw_tokonoma_tier_accent()
	_draw_seasonal_ikebana()
	_draw_decree_plaque()
	_draw_prop_interactions()
	_draw_milestone_tag()
	if _decree_rack_open:
		_draw_decree_rack()


func _draw_decree_plaque() -> void:
	var pr := prop_rect("decree")
	if not pr.has_area():
		return
	var is_hov := (_hovered_prop == "decree") or _decree_rack_open
	# Crafted dark-walnut hanging wooden decree plaque (炉火令牌) over the left cedar wall bay
	_overlay.draw_rect(Rect2(pr.position + Vector2(2.0, 3.0), pr.size), Color(0.05, 0.03, 0.02, 0.36))
	var base_col := Color("4f3322") if is_hov else Color("3b2619")
	_overlay.draw_rect(pr, base_col)
	_overlay.draw_rect(Rect2(pr.position + Vector2(3.0, 4.0), pr.size - Vector2(6.0, 8.0)), Color("5c3d28") if is_hov else Color("4a3120"))
	_overlay.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - 4.0, 2.0), Color("f0ce82") if is_hov else Color("b89052"))
	# Brass hanging cord & crimson seal dot at top
	var mid_x := floorf(pr.position.x + pr.size.x * 0.5)
	_overlay.draw_rect(Rect2(mid_x - 3.0, pr.position.y - 4.0, 6.0, 5.0), Color("d9ad52"))
	_overlay.draw_rect(Rect2(mid_x - 3.0, pr.position.y + 8.0, 6.0, 6.0), Color("b83c2c"))
	# Vertical 2-char woodblock calligraphy for the active decree (兴农 / 砺兵 / 纳贤)
	var label_txt := _decree_short if not _decree_short.is_empty() else CampHub.decree_short(_decree_id)
	var f := UI.Typography.HEADING
	if f != null and not label_txt.is_empty():
		var fs := 15
		var chars := label_txt.split("")
		var y_start := pr.position.y + 34.0
		for i in mini(2, chars.size()):
			var ch := String(chars[i])
			var cw := UI.Typography.text_width(f, ch, fs)
			UI.Typography.draw_text(_overlay, f, Vector2(mid_x - cw * 0.5, y_start + float(i) * 26.0), ch, fs, Color("fae8c0"))
	# Crimson tassel hanging cleanly under the wooden slip
	_overlay.draw_rect(Rect2(mid_x - 2.0, pr.end.y, 4.0, 12.0), Color("b83c2c"))
	_overlay.draw_rect(Rect2(mid_x - 1.0, pr.end.y + 10.0, 2.0, 4.0), Color("e6b85c"))


func _draw_decree_rack() -> void:
	var rr := _decree_rack_rect()
	if not rr.has_area():
		return
	var specs := _decrees if not _decrees.is_empty() else CampHub.decree_specs(_decree_id)
	# Borderless dark-walnut wooden rack floating cleanly over upper-left plaster/window edge
	_overlay.draw_rect(Rect2(rr.position + Vector2(2.0, 4.0), rr.size), Color(0.05, 0.03, 0.02, 0.44))
	_overlay.draw_rect(rr, Color("362419f7"))
	_overlay.draw_rect(Rect2(rr.position.x + 2.0, rr.position.y, rr.size.x - 4.0, 1.5), Color(0.95, 0.80, 0.50, 0.55))
	var head_f := UI.Typography.CAPTION
	if head_f != null:
		UI.Typography.draw_text(_overlay, head_f, Vector2(rr.position.x + 12.0, rr.position.y + 19.0), GameText.camp_ui("camp_main_hall_stage.decree.title"), 11, Color("e6c88a"))
	var name_f := UI.Typography.HEADING
	var body_f := UI.Typography.CAPTION
	for i in mini(3, specs.size()):
		var spec: Dictionary = specs[i]
		var sr := decree_slip_rect(i)
		var is_cur := String(spec.get("id", "")) == _decree_id
		var is_hov := (_hovered_decree_idx == i)
		var slip_bg := Color("593826") if is_cur else (Color("4a3123") if is_hov else Color("3e2a1e"))
		_overlay.draw_rect(sr, slip_bg)
		if is_cur:
			_overlay.draw_rect(Rect2(sr.position.x, sr.position.y, 3.0, sr.size.y), Color("d94c38"))
		elif is_hov:
			_overlay.draw_rect(Rect2(sr.position.x, sr.position.y, 3.0, sr.size.y), Color("e6c072"))
		if name_f != null:
			UI.Typography.draw_text(_overlay, name_f, Vector2(sr.position.x + 10.0, sr.position.y + 15.0), String(spec.get("name", "")), 12, Color("fae8c0") if is_cur else Color("e8d7b8"))
		if body_f != null:
			UI.Typography.draw_text(_overlay, body_f, Vector2(sr.position.x + 10.0, sr.position.y + 30.0), String(spec.get("summary", "")), 11, Color("d4be96"))


func _draw_tokonoma_tier_accent() -> void:
	# 5-tier Tokonoma hanging scroll accent tucked cleanly into the visible left strip (art x=330..356, y=64..148)
	var tier := ProceduralBuildings.stage_tier(camp_level)
	var sx := size.x / ART_W
	var sy := size.y / ART_H
	var x0 := floorf(331.0 * sx)
	var y0 := floorf(64.0 * sy)
	var w := floorf(24.0 * sx)
	var h := floorf(80.0 * sy)
	# Subtle drop shadow & silk mounting border
	_overlay.draw_rect(Rect2(x0 + 2.0, y0 + 2.0, w, h), Color(0.08, 0.05, 0.03, 0.28))
	var mount_col := Color("594c3e") if tier == 0 else (Color("48584d") if tier == 1 else (Color("3a4d66") if tier == 2 else (Color("6e3a2d") if tier == 3 else Color("5c4220"))))
	_overlay.draw_rect(Rect2(x0, y0, w, h), mount_col)
	# Top/bottom scroll roller rods
	_overlay.draw_rect(Rect2(x0 - 3.0, y0 - 2.0, w + 6.0, 4.0), Color("2f2015"))
	_overlay.draw_rect(Rect2(x0 - 3.0, y0 + h - 2.0, w + 6.0, 5.0), Color("2f2015"))
	if tier >= 3:
		_overlay.draw_rect(Rect2(x0 - 3.0, y0 + h - 2.0, 5.0, 5.0), Color("d9ad52"))
		_overlay.draw_rect(Rect2(x0 + w - 2.0, y0 + h - 2.0, 5.0, 5.0), Color("d9ad52"))
	# Inner washi / gold-leaf painting strip
	var paper_col := Color("f2e6cf") if tier < 4 else Color("f6e4b4")
	_overlay.draw_rect(Rect2(x0 + 4.0, y0 + 6.0, w - 8.0, h - 14.0), paper_col)
	# Minimalist Sumi-e motif scaling with tier (0: brush line, 1+: mountain peak, 2+: red sun/hanko, 3+: golden clouds, 4: crane crest)
	var ix := x0 + 6.0
	var iy := y0 + 12.0
	var iw := w - 12.0
	_overlay.draw_rect(Rect2(ix + 2.0, iy + 26.0, iw - 4.0, 6.0), Color(0.24, 0.22, 0.20, 0.45))
	if tier >= 1:
		_overlay.draw_rect(Rect2(ix + 6.0, iy + 18.0, iw - 12.0, 8.0), Color(0.28, 0.27, 0.25, 0.55))
		_overlay.draw_rect(Rect2(ix + 10.0, iy + 13.0, iw - 20.0, 5.0), Color(0.32, 0.30, 0.28, 0.45))
	if tier >= 2:
		_overlay.draw_rect(Rect2(ix + iw - 10.0, iy + 4.0, 6.0, 6.0), Color("b83c2c"))
	if tier >= 3:
		_overlay.draw_rect(Rect2(ix + 2.0, iy + 36.0, iw - 4.0, 3.0), Color("d4a448"))
		_overlay.draw_rect(Rect2(ix + 6.0, iy + 42.0, iw - 10.0, 2.0), Color("d4a448"))
	if tier >= 4:
		_overlay.draw_rect(Rect2(ix + 4.0, iy + 4.0, 6.0, 2.0), Color("f5d276"))
		_overlay.draw_rect(Rect2(ix + 2.0, iy + 48.0, iw - 4.0, 3.0), Color("b83c2c"))


func _draw_seasonal_ikebana() -> void:
	# Seasonal blossoms resting cleanly on the celadon vase pine sprig (art x=334..352, y=162..176)
	var vr := prop_rect("vase")
	if not vr.has_area():
		return
	var sx := size.x / ART_W
	var sy := size.y / ART_H
	var palette := _season_blossom_colors()
	var spots := [
		Vector2(335.0, 165.0), Vector2(341.0, 163.0), Vector2(346.0, 168.0),
		Vector2(338.0, 171.0), Vector2(349.0, 173.0),
	]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var px := floorf(sp.x * sx)
		var py := floorf(sp.y * sy)
		var bsz := 6.0 if i % 2 == 0 else 4.0
		_overlay.draw_rect(Rect2(px, py, bsz, bsz), palette[i % palette.size()])
		if i % 2 == 0:
			_overlay.draw_rect(Rect2(px + 1.0, py + 1.0, 2.0, 2.0), Color(1.0, 0.98, 0.92, 0.72))


func _draw_prop_interactions() -> void:
	if not _hovered_prop.is_empty():
		var hr := prop_rect(_hovered_prop)
		if hr.has_area():
			_overlay.draw_rect(hr, Color(1.0, 0.90, 0.62, 0.14))
			_overlay.draw_rect(Rect2(hr.position.x + 2.0, hr.position.y, hr.size.x - 4.0, 2.0), Color(0.98, 0.86, 0.56, 0.48))
	if _seal_shimmer > 0.01:
		var sr := prop_rect("seal_box")
		var c := sr.get_center()
		var rad := 10.0 + (1.0 - _seal_shimmer) * 14.0
		_overlay.draw_arc(c, rad, 0.0, TAU, 16, Color(0.86, 0.24, 0.18, _seal_shimmer * 0.78), 2.0)
	for p in _vase_particles:
		var frac := clampf(float(p.age) / maxf(0.01, float(p.life)), 0.0, 1.0)
		var col: Color = p.col
		col.a = (1.0 - smoothstep(0.55, 1.0, frac)) * 0.92
		var pos: Vector2 = p.pos
		var sz := float(p.size)
		_overlay.draw_rect(Rect2(floorf(pos.x / 2.0) * 2.0, floorf(pos.y / 2.0) * 2.0, sz, sz), col)


func _draw_milestone_tag() -> void:
	if _milestone_text.is_empty():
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
