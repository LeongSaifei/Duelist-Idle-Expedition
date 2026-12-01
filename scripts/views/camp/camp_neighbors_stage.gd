@tool
extends "res://scripts/views/shared/interior_stage_base.gd"
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Full-bleed 1120x700 panoramic pixel-art Teahouse Veranda ("町街茶亭暖廊") stage for Camp Neighbors.
## - 560x350 pure-code procedural pixel veranda & seasonal garden (2x NEAREST) + real-time daylight shader
## - 10 lived-in seats for named townsfolk & village pets (locked Lv.6/Lv.12 show serene empty cushions)
## - Floating pixel wish icons, shared weather/phenomenon moment sparkles, 4 interactive scene props
## - Tactile character-specific VFX bursts & crisp 1-line washi speech bubbles (<= 18 chars)

signal neighbor_clicked(npc_id: String)
signal empty_clicked
signal prop_interacted(prop_id: String)
signal doorway_exit_requested
signal wing_changed(wing_idx: int)

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const NeighborsArt = preload("res://scripts/views/camp/camp_neighbors_art.gd")
const TeahouseShader = preload("res://assets/camp/teahouse/recruit_teahouse.gdshader")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")

const WOOD_DARK := Color("422c1d")
const WOOD_DEEP := Color("2e1e14")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")
const VERMILION := Color("b03f2c")
const IVORY := Color("f7ecd4")

## 3 serene Veranda wings hosting all 36 named residents (12 spacious seats per wing) without crowding!
static var WINGS := [
	{"id": 0, "label": GameText.npc_interactions("camp_neighbors_stage.wings.label")},
	{"id": 1, "label": GameText.npc_interactions("camp_neighbors_stage.wings.label_2")},
	{"id": 2, "label": GameText.npc_interactions("camp_neighbors_stage.wings.label_3")},
]

const WING_SLOTS := [
	{"pos": Vector2(0.11, 0.66), "scale": 2.0, "label_dy": 9.0},
	{"pos": Vector2(0.24, 0.67), "scale": 2.0, "label_dy": 10.0},
	{"pos": Vector2(0.41, 0.67), "scale": 2.0, "label_dy": 10.0},
	{"pos": Vector2(0.57, 0.66), "scale": 2.0, "label_dy": 10.0},
	{"pos": Vector2(0.71, 0.66), "scale": 2.0, "label_dy": 10.0},
	{"pos": Vector2(0.29, 0.56), "scale": 2.0, "label_dy": 8.0},
	{"pos": Vector2(0.49, 0.56), "scale": 2.0, "label_dy": 8.0},
	{"pos": Vector2(0.67, 0.56), "scale": 2.0, "label_dy": 9.0},
	{"pos": Vector2(0.21, 0.832), "scale": 2.0, "label_dy": 10.0},
	{"pos": Vector2(0.37, 0.830), "scale": 2.0, "label_dy": 10.0},
	{"pos": Vector2(0.54, 0.834), "scale": 2.0, "label_dy": 10.0},
	{"pos": Vector2(0.73, 0.830), "scale": 2.0, "label_dy": 10.0},
]

var current_wing := 0
var _hovered_wing_tab := -1
var _tea_remaining := CampNpcs.TEA_SPIRIT_MAX
var _tea_max := CampNpcs.TEA_SPIRIT_MAX
var _hovered_shoji := "" # "" | "left" | "right"
var _preview_shoji_side := ""
var _left_ajar := 0.0
var _right_ajar := 0.0
var _shoji_trans_phase := 0 # 0 = idle, 1 = closing, 2 = opening
var _shoji_trans_t := 0.0
var _pending_wing := -1

## Interactive diegetic props (normalized rects in 560x350 art space).
static var PROPS := {
	"wind_chime": {"rect": Rect2(0.140, 0.135, 0.055, 0.12), "tip": GameText.npc_interactions("camp_neighbors_stage.props.wind_chime.tip")},
	"tea_kettle": {"rect": Rect2(0.305, 0.615, 0.065, 0.085), "tip": GameText.npc_interactions("camp_neighbors_stage.props.tea_kettle.tip")},
	"dango_tray": {"rect": Rect2(0.285, 0.660, 0.032, 0.042), "tip": GameText.npc_interactions("camp_neighbors_stage.props.dango_tray.tip")},
	"tsukubai": {"rect": Rect2(0.315, 0.505, 0.048, 0.065), "tip": GameText.npc_interactions("camp_neighbors_stage.props.tsukubai.tip")},
	"stone_lantern": {"rect": Rect2(0.630, 0.445, 0.055, 0.12), "tip": GameText.npc_interactions("camp_neighbors_stage.props.stone_lantern.tip")},
	"fish_bowl": {"rect": Rect2(0.155, 0.700, 0.048, 0.065), "tip": GameText.npc_interactions("camp_neighbors_stage.props.fish_bowl.tip")},
}

var motion_enabled := true
var camp_level := 1
var daylight := Vector3.ZERO
var season := 0
var env_context := {"weather_mode": "clear", "phase": "day", "phenomenon": "", "summer_sun": false, "occasion": ""}
var elapsed := 0.0

var selected_id := ""
var hovered_id := ""
var hovered_prop := ""
var drawer_open := false
var drawer_width := 0.0
var _drawer_t := 0.0
var _focus_uv := Vector2(0.50, 0.68)

var _npcs_by_id: Dictionary = {}
var _applied_art_key := ""
var _portraits: Dictionary = {} # npc_id -> NpcPortrait
var _hit_rects: Dictionary = {} # npc_id -> Rect2
var _foot_points: Dictionary = {} # npc_id -> Vector2

var _chime_sway := 0.0
var _kettle_flare := 0.0
var _lantern_flare := 0.0
var _bowl_pulse := 0.0
var _bubbles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _backdrop: TextureRect
var _backdrop_material: ShaderMaterial
var _back_overlay: Control
var _actors_host: Control
var _front_overlay: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	configure_stage()
	_rng.seed = 20261127

	_backdrop = make_backdrop("VerandaBackdrop", TeahouseShader)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_material = _backdrop.material as ShaderMaterial
	add_child(_backdrop)

	_back_overlay = make_overlay("StageBackOverlay", _draw_back_overlay, true)
	add_child(_back_overlay)

	_actors_host = Control.new()
	_actors_host.name = "VerandaNeighbors"
	_actors_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_actors_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_actors_host)

	for entry in CampNpcs.NPCS:
		var id := String(entry.id)
		var portrait := NpcPortrait.new()
		portrait.name = "Seat_" + id
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.configure(id, false, 2.0)
		portrait.set_motion_enabled(motion_enabled)
		_actors_host.add_child(portrait)
		_portraits[id] = portrait

	_front_overlay = make_overlay("StageFrontOverlay", _draw_front_overlay, true)
	add_child(_front_overlay)

	resized.connect(_layout_seats)
	MotionGuard.bind(self, _sync_process, false)
	mouse_exited.connect(clear_hover_state)
	_refresh_backdrop_art()
	_sync_shader_uniforms()
	_layout_seats()
	_sync_process()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_shader_uniforms()
	for p in _portraits.values():
		p.set_motion_enabled(enabled)
	_sync_process()
	_queue_redraw_all()


func wing_of(npc_id: String) -> int:
	var all_npcs: Array = CampNpcs.NPCS
	for i in range(all_npcs.size()):
		if String(all_npcs[i].id) == npc_id:
			return clampi(i / 12, 0, WINGS.size() - 1)
	return 0


func wing_npc_ids(wing_idx: int) -> Array[String]:
	var out: Array[String] = []
	var all_npcs: Array = CampNpcs.NPCS
	var start_i := clampi(wing_idx, 0, WINGS.size() - 1) * 12
	var end_i := mini(all_npcs.size(), start_i + 12)
	for i in range(start_i, end_i):
		out.append(String(all_npcs[i].id))
	return out


func can_slide_left() -> bool:
	return current_wing > 0


func can_slide_right() -> bool:
	return current_wing < WINGS.size() - 1


func set_hovered_shoji_for_preview(side: String) -> void:
	_preview_shoji_side = side
	_hovered_shoji = side
	_left_ajar = 1.0 if side == "left" and can_slide_left() else 0.0
	_right_ajar = 1.0 if side == "right" and can_slide_right() else 0.0
	_queue_redraw_all()


func set_wing(wing_idx: int, animate := false) -> void:
	var next_w := clampi(wing_idx, 0, WINGS.size() - 1)
	if next_w == current_wing and _pending_wing < 0:
		return
	if animate and motion_enabled and is_visible_in_tree() and not Engine.is_editor_hint():
		_pending_wing = next_w
		_shoji_trans_phase = 1
		_shoji_trans_t = 0.0
		_hovered_shoji = ""
		_preview_shoji_side = ""
		_left_ajar = 0.0
		_right_ajar = 0.0
		hovered_id = ""
		_bubbles.clear()
		_sync_process()
		_queue_redraw_all()
		return
	_pending_wing = -1
	_shoji_trans_phase = 0
	_shoji_trans_t = 0.0
	current_wing = next_w
	hovered_id = ""
	_hovered_shoji = ""
	_preview_shoji_side = ""
	_left_ajar = 0.0
	_right_ajar = 0.0
	_bubbles.clear()
	_refresh_backdrop_art()
	_sync_portraits_visibility_and_states()
	_layout_seats()
	wing_changed.emit(current_wing)
	_queue_redraw_all()


func step_wing(direction: int, animate := true) -> bool:
	var target := current_wing + (-1 if direction < 0 else 1)
	if target < 0 or target >= WINGS.size():
		return false
	set_wing(target, animate)
	return true


func set_environment(new_daylight: Vector3, new_season: int, new_level: int, new_env := {}) -> void:
	daylight = new_daylight
	season = clampi(new_season, 0, 3)
	camp_level = maxi(1, new_level)
	if not new_env.is_empty():
		env_context = new_env.duplicate()
	_refresh_backdrop_art()
	_sync_portraits_visibility_and_states()
	_sync_shader_uniforms()
	_queue_redraw_all()


func present_neighbors(camp_npcs_data: Dictionary, active_id := "") -> void:
	_npcs_by_id = camp_npcs_data.get("by_id", {}).duplicate(true)
	_tea_remaining = maxi(0, int(camp_npcs_data.get("tea_spirit_remaining", CampNpcs.TEA_SPIRIT_MAX)))
	_tea_max = maxi(1, int(camp_npcs_data.get("tea_spirit_max", CampNpcs.TEA_SPIRIT_MAX)))
	if not active_id.is_empty():
		selected_id = active_id
		var tw := wing_of(active_id)
		if tw != current_wing:
			current_wing = tw
			_refresh_backdrop_art()
	_sync_portraits_visibility_and_states()
	_layout_seats()
	_queue_redraw_all()


func _sync_portraits_visibility_and_states() -> void:
	var occ := String(env_context.get("occasion", ""))
	var visible_ids := wing_npc_ids(current_wing)
	for id in _portraits:
		var portrait: NpcPortrait = _portraits[id]
		var in_wing := visible_ids.has(String(id))
		var info: Dictionary = _npcs_by_id.get(id, {})
		var unlocked := bool(info.get("unlocked", CampNpcs.is_unlocked(String(id), camp_level)))
		portrait.visible = in_wing and unlocked
		if portrait.visible:
			var sched := CampNpcs.current_schedule_for(String(id), env_context, daylight)
			var asleep := bool(sched.get("sleeping", false)) and not bool(info.get("woken_today", false))
			portrait.set_sleeping(asleep)
			portrait.set_occasion(occ)


func set_selected_neighbor(npc_id: String) -> void:
	selected_id = npc_id
	if not npc_id.is_empty():
		var target_w := wing_of(npc_id)
		if target_w != current_wing:
			current_wing = target_w
			_refresh_backdrop_art()
			_sync_portraits_visibility_and_states()
			_layout_seats()
	if not npc_id.is_empty() and _foot_points.has(npc_id) and size.x > 10.0 and size.y > 10.0:
		var fp: Vector2 = _foot_points[npc_id]
		_focus_uv = Vector2(clampf(fp.x / size.x, 0.08, 0.92), clampf(fp.y / size.y, 0.15, 0.92))
	_sync_shader_uniforms()
	_queue_redraw_all()


func set_drawer_transition(t: float, width: float, open: bool) -> void:
	_drawer_t = clampf(t, 0.0, 1.0)
	drawer_width = width
	drawer_open = open
	_layout_seats()
	_queue_redraw_all()


func clear_hover_state() -> void:
	if not hovered_id.is_empty() or not hovered_prop.is_empty() or not _hovered_shoji.is_empty() or _hovered_wing_tab >= 0:
		hovered_id = ""
		hovered_prop = ""
		_hovered_shoji = ""
		_hovered_wing_tab = -1
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		_queue_redraw_all()


func show_bubble(npc_id: String, text: String, is_heart := false, exclusive := false) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	if exclusive:
		_bubbles.clear()
	for b in _bubbles:
		if String(b.get("npc_id", "")) == npc_id:
			b["text"] = clean
			b["life"] = 0.0
			b["max_life"] = 3.6
			b["heart"] = is_heart
			_queue_redraw_all()
			return
	_bubbles.append({
		"npc_id": npc_id,
		"text": clean,
		"life": 0.0,
		"max_life": 3.6,
		"heart": is_heart,
	})
	_queue_redraw_all()


func get_ground_ext_texture() -> Texture2D:
	if _backdrop == null or _backdrop.texture == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = _backdrop.texture
	atlas.region = Rect2(0, 326, 560, 24)
	return atlas


func get_backdrop_material() -> ShaderMaterial:
	return _backdrop_material


func play_interaction_vfx(npc_id: String, anim_kind: String, bond_delta: int, is_special := false, reward_text := "") -> void:
	var is_negative := bond_delta < 0 or anim_kind == "wake"
	if _portraits.has(npc_id):
		var portrait: NpcPortrait = _portraits[npc_id]
		portrait.trigger_reaction(not is_negative and (is_special or anim_kind in ["pet_purr", "dog_fetch"]))
	var foot: Vector2 = _foot_points.get(npc_id, size * 0.5)
	var origin := foot - Vector2(0.0, 56.0)
	if bond_delta != 0:
		var pop_txt := GameText.npc_interactions("camp_neighbors_stage.play_interaction_vfx.pop_txt") if is_negative else GameText.npc_interactions("camp_neighbors_stage.play_interaction_vfx.pop_txt_2")
		if not is_negative and not reward_text.is_empty():
			pop_txt = CopyFormat.meta(pop_txt, reward_text)
		_popups.append({
			"pos": origin - Vector2(0.0, 10.0),
			"text": pop_txt,
			"life": 0.0,
			"max_life": 1.80 if is_negative else 1.65,
			"special": is_special,
			"negative": is_negative,
		})
	if is_negative:
		_queue_redraw_all()
		return
	# Character-tailored pixel particles
	var col_a := GOLD_HI
	var col_b := Color("f08278")
	var count := 8 if is_special else 5
	match anim_kind:
		"forge_bellows":
			col_a = Color("ff9e42")
			col_b = Color("ffe085")
		"tea_pour", "flower_tea", "zen_tea", "chess_tea":
			col_a = Color("f2f0e6")
			col_b = Color("e8a2b2") if anim_kind == "flower_tea" else GOLD_HI
		"pinwheel":
			col_a = Color("8bd685")
			col_b = Color("f5bd60")
		"bell_sweep":
			col_a = GOLD_HI
			col_b = Color("fff7dc")
		"lantern_trim":
			col_a = Color("ffcf66")
			col_b = Color("ff9440")
		"herb_brew":
			col_a = Color("8bd685")
			col_b = Color("e8d88a")
		"taiko_drum":
			col_a = Color("e8685a")
			col_b = Color("f7dc8e")
		"wood_plane":
			col_a = Color("e0be7b")
			col_b = Color("c99246")
		"origami_crane":
			col_a = Color("9ad4ed")
			col_b = Color("f4b8c8")
		"pet_purr", "dog_fetch":
			col_a = Color("e8685a")
			col_b = Color("f7b2a6")
	for i in range(count):
		var ang := -PI * 0.85 + (PI * 0.70) * (float(i) / float(maxi(1, count - 1))) + _rng.randf_range(-0.18, 0.18)
		var spd := _rng.randf_range(26.0, 58.0)
		_particles.append({
			"pos": origin + Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-6.0, 8.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 12.0),
			"col": col_a if i % 2 == 0 else col_b,
			"size": 4.0 if (is_special or anim_kind in ["pet_purr", "dog_fetch"]) else 3.0,
			"life": 0.0,
			"max_life": _rng.randf_range(0.55, 0.95),
			"heart": anim_kind in ["pet_purr", "dog_fetch"] and i % 2 == 0,
		})
	_queue_redraw_all()


func trigger_prop(prop_id: String) -> void:
	match prop_id:
		"wind_chime":
			_chime_sway = 1.0
			var p := _prop_screen_rect("wind_chime").get_center()
			for i in range(5):
				_particles.append({
					"pos": p + Vector2(_rng.randf_range(-6.0, 6.0), 6.0),
					"vel": Vector2(_rng.randf_range(-18.0, 26.0), _rng.randf_range(-24.0, -8.0)),
					"col": Color("bfe4f5") if i % 2 == 0 else GOLD_HI,
					"size": 3.0, "life": 0.0, "max_life": 0.75, "heart": false,
				})
		"tea_kettle":
			_kettle_flare = 1.0
			var p := _prop_screen_rect("tea_kettle").get_center()
			for i in range(6):
				_particles.append({
					"pos": p + Vector2(_rng.randf_range(-6.0, 6.0), -4.0),
					"vel": Vector2(_rng.randf_range(-8.0, 10.0), _rng.randf_range(-34.0, -18.0)),
					"col": Color(0.97, 0.95, 0.90, 0.85),
					"size": 4.0, "life": 0.0, "max_life": 0.95, "heart": false,
				})
		"stone_lantern":
			_lantern_flare = 1.0
		"tsukubai":
			var tp := _prop_screen_rect("tsukubai").get_center()
			for i in range(6):
				_particles.append({
					"pos": tp + Vector2(_rng.randf_range(-6.0, 6.0), -2.0),
					"vel": Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-26.0, -10.0)),
					"col": Color("9fd0d6") if i % 2 == 0 else Color("eef8fa"),
					"size": 3.0, "life": 0.0, "max_life": 0.72, "heart": false,
				})
			if _portraits.has("herbalist_chizuru") and _portraits["herbalist_chizuru"].visible:
				_portraits["herbalist_chizuru"].trigger_reaction(false)
				show_bubble("herbalist_chizuru", GameText.npc_dialogue("camp_neighbors_stage.trigger_prop"), false)
		"dango_tray":
			var dp := _prop_screen_rect("dango_tray").get_center()
			var dcols := [Color("f0b4c0"), Color("f7f2e4"), Color("82a86b")]
			for i in range(6):
				_particles.append({
					"pos": dp + Vector2(_rng.randf_range(-5.0, 5.0), -2.0),
					"vel": Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-30.0, -14.0)),
					"col": dcols[i % 3],
					"size": 3.5, "life": 0.0, "max_life": 0.80, "heart": false,
				})
			if _portraits.has("child_komame") and _portraits["child_komame"].visible:
				_portraits["child_komame"].trigger_reaction(true)
				show_bubble("child_komame", GameText.npc_dialogue("camp_neighbors_stage.trigger_prop_2"), true)
		"fish_bowl":
			_bowl_pulse = 1.0
			if _portraits.has("pet_mikan") and _portraits["pet_mikan"].visible:
				_portraits["pet_mikan"].trigger_reaction(true)
				show_bubble("pet_mikan", GameText.npc_dialogue("camp_neighbors_stage.trigger_prop_3"), true)
	prop_interacted.emit(prop_id)
	_queue_redraw_all()


func play_tea_party_celebration(guests: Array) -> void:
	_kettle_flare = 1.4
	var ket_c := _prop_screen_rect("tea_kettle").get_center()
	for i in range(14):
		_particles.append({
			"pos": ket_c + Vector2(_rng.randf_range(-12.0, 12.0), -4.0),
			"vel": Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-44.0, -18.0)),
			"col": GOLD_HI if i % 2 == 0 else Color("f7f0de"),
			"size": 4.0, "life": 0.0, "max_life": 1.05, "heart": false,
		})
	var toasts := [
		GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration"), GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration_2"), GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration_3"),
		GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration_4"), GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration_5"), GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration_6"),
	]
	for i in range(guests.size()):
		var gid := String(guests[i])
		if _portraits.has(gid) and _portraits[gid].visible:
			_portraits[gid].trigger_reaction(true)
			play_interaction_vfx(gid, "tea_pour", CampNpcs.TEA_PARTY_BOND if i == 0 else 0, true, "")
		if i < 3:
			var toast_txt := String(toasts[posmod(i + int(elapsed), toasts.size())])
			if gid == "pet_mikan":
				toast_txt = GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration.toast_txt")
			elif gid == "pet_kohaku":
				toast_txt = GameText.npc_dialogue("camp_neighbors_stage.play_tea_party_celebration.toast_txt_2")
			show_bubble(gid, toast_txt, true)
	_queue_redraw_all()


func seat_center(npc_id: String) -> Vector2:
	if _hit_rects.has(npc_id):
		return (_hit_rects[npc_id] as Rect2).get_center()
	return size * 0.5


func _prop_screen_rect(prop_id: String) -> Rect2:
	var nrect: Rect2 = PROPS[prop_id].rect
	return Rect2(
		Vector2(nrect.position.x * size.x, nrect.position.y * size.y),
		Vector2(nrect.size.x * size.x, nrect.size.y * size.y)
	)


func _layout_seats() -> void:
	if size.x < 40.0 or size.y < 40.0:
		return
	_hit_rects.clear()
	_foot_points.clear()
	var ids := wing_npc_ids(current_wing)
	for i in range(mini(ids.size(), WING_SLOTS.size())):
		var id := ids[i]
		var seat: Dictionary = WING_SLOTS[i]
		var npos: Vector2 = seat.pos
		var foot := Vector2(
			floorf((npos.x * size.x) / 2.0) * 2.0,
			floorf((npos.y * size.y) / 2.0) * 2.0
		)
		_foot_points[id] = foot
		var box_w := 76.0
		var box_h := 88.0
		if _portraits.has(id):
			var portrait: NpcPortrait = _portraits[id]
			portrait.position = Vector2(foot.x - box_w * 0.5, foot.y - box_h * 0.86)
			portrait.size = Vector2(box_w, box_h)
		var hit_w := 64.0
		var hit_h := 64.0 if id.begins_with("pet_") else 82.0
		_hit_rects[id] = Rect2(foot.x - hit_w * 0.5, foot.y - hit_h + 8.0, hit_w, hit_h)


func _shoji_rect(side: String) -> Rect2:
	if size.x < 40.0 or size.y < 40.0:
		return Rect2()
	var y0 := floorf(size.y * (48.0 / 350.0))
	var h := floorf(size.y * (162.0 / 350.0))
	var w := floorf(size.x * (72.0 / 560.0))
	if side == "left":
		return Rect2(0.0, y0, w, h)
	return Rect2(size.x - w, y0, w, h)


func wing_pending_kind(wing_idx: int) -> String:
	var best := ""
	for id in wing_npc_ids(wing_idx):
		var info: Dictionary = _npcs_by_id.get(id, {})
		if not bool(info.get("unlocked", CampNpcs.is_unlocked(id, camp_level))):
			continue
		if bool(info.get("is_birthday_today", false)) and not bool(info.get("birthday_done_today", false)):
			return "birthday"
		if bool(info.get("story_available", false)) or bool(info.get("keepsake_claimable", false)) or bool(info.get("spouse_gift_ready", false)):
			best = "story"
		elif best.is_empty() and (bool(info.get("wish_pending", false)) or bool(info.get("favor_pending", false))):
			best = "wish"
	return best


func wing_tab_rect(wing_idx: int) -> Rect2:
	if wing_idx < 0 or wing_idx >= WINGS.size() or size.x < 200.0:
		return Rect2()
	var tab_w := 78.0
	var tab_h := 26.0
	var gap := 6.0
	var top_y := 13.0 + maxf(0.0, -offset_top)
	var total_tabs_w := tab_w * float(WINGS.size()) + gap * float(WINGS.size() - 1)
	var tea_block_w := 68.0 + float(_tea_max) * 11.0
	var span_left := 106.0
	var span_right := maxf(span_left + total_tabs_w + 40.0, size.x - 344.0)
	var start_x := floorf(clampf((span_left + span_right - (total_tabs_w + 16.0 + tea_block_w)) * 0.5, span_left, maxf(span_left, span_right - total_tabs_w - 8.0)))
	return Rect2(start_x + float(wing_idx) * (tab_w + gap), top_y, tab_w, tab_h)


func _hit_test_wing_tab(pos: Vector2) -> int:
	for wi in range(WINGS.size()):
		if wing_tab_rect(wi).has_point(pos):
			return wi
	return -1


func _hit_test_shoji(pos: Vector2) -> String:
	if can_slide_left() and _shoji_rect("left").has_point(pos):
		return "left"
	if can_slide_right() and _shoji_rect("right").has_point(pos):
		return "right"
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not _preview_shoji_side.is_empty():
			return
		var pos: Vector2 = event.position
		var hit_tab := _hit_test_wing_tab(pos)
		var hit_npc := "" if hit_tab >= 0 else _hit_test_neighbor(pos)
		var hit_shoji := "" if (hit_tab >= 0 or not hit_npc.is_empty()) else _hit_test_shoji(pos)
		var hit_prop := "" if (hit_tab >= 0 or not hit_npc.is_empty() or not hit_shoji.is_empty()) else _hit_test_prop(pos)
		if hit_tab != _hovered_wing_tab or hit_shoji != _hovered_shoji or hit_npc != hovered_id or hit_prop != hovered_prop:
			_hovered_wing_tab = hit_tab
			_hovered_shoji = hit_shoji
			hovered_id = hit_npc
			hovered_prop = hit_prop
			if hit_tab >= 0:
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			elif not hit_shoji.is_empty():
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				if not motion_enabled:
					_left_ajar = 1.0 if hit_shoji == "left" else 0.0
					_right_ajar = 1.0 if hit_shoji == "right" else 0.0
			elif not hovered_id.is_empty():
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			elif not hovered_prop.is_empty():
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			else:
				mouse_default_cursor_shape = Control.CURSOR_ARROW
				if not motion_enabled:
					_left_ajar = 0.0
					_right_ajar = 0.0
			_queue_redraw_all()
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and not drawer_open:
			if step_wing(-1, true):
				accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and not drawer_open:
			if step_wing(1, true):
				accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2 = mb.position
			var hit_tab := _hit_test_wing_tab(pos)
			if hit_tab >= 0:
				set_wing(hit_tab, true)
				accept_event()
				return
			var hit_npc := _hit_test_neighbor(pos)
			if not hit_npc.is_empty():
				var info: Dictionary = _npcs_by_id.get(hit_npc, CampNpcs.npc_of(hit_npc))
				var unlocked := bool(info.get("unlocked", CampNpcs.is_unlocked(hit_npc, camp_level)))
				if unlocked:
					neighbor_clicked.emit(hit_npc)
					accept_event()
					return
			var hit_shoji := _hit_test_shoji(pos)
			if not hit_shoji.is_empty():
				step_wing(-1 if hit_shoji == "left" else 1, true)
				accept_event()
				return
			var hit_prop := _hit_test_prop(pos)
			if not hit_prop.is_empty():
				trigger_prop(hit_prop)
				accept_event()
				return
			empty_clicked.emit()
			accept_event()


func _hit_test_neighbor(pos: Vector2) -> String:
	# Test foreground seats first so lower-Y characters never shadow foreground ones.
	var best_id := ""
	var best_y := -1.0
	for id in _hit_rects:
		var rect: Rect2 = _hit_rects[id]
		if rect.has_point(pos):
			var fy := float(_foot_points.get(id, Vector2.ZERO).y)
			if fy >= best_y:
				best_y = fy
				best_id = id
	return best_id


func _hit_test_prop(pos: Vector2) -> String:
	for pid in PROPS:
		if _prop_screen_rect(pid).has_point(pos):
			return pid
	return ""


func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled and not Engine.is_editor_hint())


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	_chime_sway = maxf(0.0, _chime_sway - dt * 1.1)
	_kettle_flare = maxf(0.0, _kettle_flare - dt * 1.3)
	_lantern_flare = maxf(0.0, _lantern_flare - dt * 1.1)
	_bowl_pulse = maxf(0.0, _bowl_pulse - dt * 1.4)

	# Smooth physical Shoji door hover ajar motion
	var tgt_l := 1.0 if (_hovered_shoji == "left" and can_slide_left() and _shoji_trans_phase == 0) else 0.0
	var tgt_r := 1.0 if (_hovered_shoji == "right" and can_slide_right() and _shoji_trans_phase == 0) else 0.0
	_left_ajar = move_toward(_left_ajar, tgt_l, dt * 7.5)
	_right_ajar = move_toward(_right_ajar, tgt_r, dt * 7.5)

	# Silky 0.25s physical Shoji slide-shut & slide-open wing transition!
	if _shoji_trans_phase == 1:
		_shoji_trans_t = minf(1.0, _shoji_trans_t + dt * 9.0)
		if _shoji_trans_t >= 1.0:
			if _pending_wing >= 0:
				current_wing = _pending_wing
				_pending_wing = -1
				_refresh_backdrop_art()
				_sync_portraits_visibility_and_states()
				_layout_seats()
				wing_changed.emit(current_wing)
			_shoji_trans_phase = 2
	elif _shoji_trans_phase == 2:
		_shoji_trans_t = maxf(0.0, _shoji_trans_t - dt * 7.2)
		if _shoji_trans_t <= 0.0:
			_shoji_trans_phase = 0

	for i in range(_bubbles.size() - 1, -1, -1):
		_bubbles[i]["life"] = float(_bubbles[i]["life"]) + dt
		if float(_bubbles[i]["life"]) >= float(_bubbles[i]["max_life"]):
			_bubbles.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["life"] = float(_popups[i]["life"]) + dt
		if float(_popups[i]["life"]) >= float(_popups[i]["max_life"]):
			_popups.remove_at(i)
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["life"] = float(pt["life"]) + dt
		pt["pos"] = Vector2(pt["pos"]) + Vector2(pt["vel"]) * dt
		pt["vel"] = Vector2(pt["vel"]) + Vector2(0.0, 28.0) * dt
		if float(pt["life"]) >= float(pt["max_life"]):
			_particles.remove_at(i)

	_sync_shader_uniforms()
	_queue_redraw_all()


func _refresh_backdrop_art() -> void:
	if _backdrop == null:
		return
	var tier := level_tier(camp_level, CAMP_UPGRADES)
	var db := day_bucket(daylight, 0.56, 0.24, 0.26)
	var key := "%d_%d_%d_w%d" % [tier, db, season, current_wing]
	if key == _applied_art_key:
		return
	_applied_art_key = key
	_backdrop.texture = NeighborsArt.get_texture(tier, db, season, current_wing)


func _sync_shader_uniforms() -> void:
	if _backdrop_material == null:
		return
	var tier := float(level_tier(camp_level, CAMP_UPGRADES))
	_backdrop_material.set_shader_parameter("window_opening", Vector4(0, 0, 560, 230))
	_backdrop_material.set_shader_parameter("tier", tier)
	_backdrop_material.set_shader_parameter("motion_enabled", float(motion_enabled))
	_backdrop_material.set_shader_parameter("elapsed", elapsed if motion_enabled else 0.0)
	_backdrop_material.set_shader_parameter("focus_uv", _focus_uv)
	_backdrop_material.set_shader_parameter("selection_strength", 0.55 if not selected_id.is_empty() else 0.0)
	_backdrop_material.set_shader_parameter("hearth_flare", clampf(_kettle_flare * 0.65, 0.0, 1.0))


func _queue_redraw_all() -> void:
	if is_instance_valid(_back_overlay):
		_back_overlay.queue_redraw()
	if is_instance_valid(_front_overlay):
		_front_overlay.queue_redraw()


func _draw_back_overlay() -> void:
	if size.x < 40.0 or size.y < 40.0:
		return
	var ov := _back_overlay

	# 2b. Synced 12-occasion festival dressing across Teahouse Veranda eave & garden vista
	_draw_veranda_occasion_decor(ov)

	# 3. Interactive Wind Chime hanging from top-left eave (檐角风铃)
	var chime_r := _prop_screen_rect("wind_chime")
	var chime_top := Vector2(chime_r.get_center().x, chime_r.position.y + 4.0)
	var sway := (sin(elapsed * 7.5) * 9.0 * _chime_sway + sin(elapsed * 1.6) * 2.0) if motion_enabled else 0.0
	var bell_pos := chime_top + Vector2(sway * 0.45, 22.0)
	ov.draw_line(chime_top, bell_pos, Color("3b291c"), 2.0)
	var bell_col := Color("a8dce8") if hovered_prop != "wind_chime" else Color("d8f4fc")
	ov.draw_rect(Rect2(bell_pos.x - 6.0, bell_pos.y - 4.0, 12.0, 10.0), bell_col)
	ov.draw_rect(Rect2(bell_pos.x - 4.0, bell_pos.y - 2.0, 4.0, 4.0), Color(1, 1, 1, 0.65))
	var strip_pos := bell_pos + Vector2(sway, 18.0)
	ov.draw_line(bell_pos + Vector2(0, 6), strip_pos, Color("5a4434"), 1.5)
	ov.draw_rect(Rect2(strip_pos.x - 4.0, strip_pos.y, 8.0, 18.0), Color("e8d6b8"))
	ov.draw_rect(Rect2(strip_pos.x - 4.0, strip_pos.y, 8.0, 3.0), VERMILION)

	# 4. Warm stone lantern halo, hanging chochin glow, tsukubai water ripple & hearth kettle steam
	var lan_r := _prop_screen_rect("stone_lantern")
	var lan_lit := clampf(daylight.x * 1.2 + daylight.y * 0.6 + _lantern_flare, 0.0, 1.3)
	if lan_lit > 0.12 or hovered_prop == "stone_lantern":
		var a := maxf(lan_lit * 0.28, 0.22 if hovered_prop == "stone_lantern" else 0.0)
		ov.draw_circle(lan_r.get_center() + Vector2(0, 2), 26.0 + _lantern_flare * 10.0, Color(1.0, 0.80, 0.38, a))

	# Subtle warm glow around the hanging paper Chochin lantern at (336/560, 60/350)
	var cho_p := Vector2(size.x * (336.0 / 560.0), size.y * (60.0 / 350.0))
	var cho_a := clampf(0.10 + daylight.x * 0.28 + daylight.y * 0.16, 0.08, 0.34)
	ov.draw_circle(cho_p, 26.0, Color(1.0, 0.82, 0.44, cho_a))

	# Gentle animated water-drop ripple on the left garden Tsukubai water basin (186/560, 186/350)
	if motion_enabled and season != 3:
		var rip := fposmod(elapsed * 0.65, 1.0)
		var rp := Vector2(size.x * (186.0 / 560.0), size.y * (186.0 / 350.0))
		ov.draw_arc(rp, 2.0 + rip * 7.0, 0.0, TAU, 16, Color(0.84, 0.96, 0.98, (1.0 - rip) * 0.48), 1.0)

	var ket_r := _prop_screen_rect("tea_kettle")
	if motion_enabled:
		for s_i in range(3):
			var ph := fposmod(elapsed * 0.45 + float(s_i) * 0.33, 1.0)
			var sx := ket_r.get_center().x + sin(ph * 4.5 + float(s_i)) * 4.0
			var sy := ket_r.position.y + 8.0 - ph * (24.0 + _kettle_flare * 14.0)
			ov.draw_rect(Rect2(roundf(sx), roundf(sy), 3.0, 3.0), Color(0.98, 0.96, 0.90, sin(ph * PI) * (0.36 + _kettle_flare * 0.35)))

	# 5. Warm lantern-light tatami focus pools & wooden reserved-seat slips for locked Lv.6 / Lv.12 seats
	var font := Typography.CAPTION
	for id in _foot_points:
		var foot: Vector2 = _foot_points[id]
		var info: Dictionary = _npcs_by_id.get(id, CampNpcs.npc_of(id))
		var unlocked := bool(info.get("unlocked", CampNpcs.is_unlocked(id, camp_level)))
		if not unlocked:
			if font != null:
				var tag := GameText.npc_interactions("camp_neighbors_stage.draw_back_overlay.tag") % int(info.get("unlock_camp", 6))
				var tw := Typography.text_width(font, tag, 10)
				var tr := Rect2(floorf(foot.x - tw * 0.5 - 7.0), floorf(foot.y - 11.0), tw + 14.0, 17.0)
				ov.draw_rect(Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.06, 0.04, 0.02, 0.34))
				ov.draw_rect(tr, Color("473121e6"))
				ov.draw_rect(Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.92, 0.78, 0.52, 0.36))
				ov.draw_rect(Rect2(floorf(tr.position.x + tr.size.x * 0.5 - 1.5), tr.position.y + 1.0, 3.0, 1.5), GOLD)
				Typography.draw_text(ov, font, Vector2(tr.position.x + 7.0, tr.position.y + 12.0), tag, 10, Color("e8d6b8", 0.92))
			continue
		var sid := String(id)
		var is_sel := sid == selected_id
		var is_hov := sid == hovered_id
		if is_sel or is_hov:
			# Whisper-soft warm lantern-lit floor pool (zero sharp L-bracket reticles!)
			var glow_col := Color(0.98, 0.84, 0.52, 0.18 if is_sel else 0.10)
			ov.draw_circle(foot + Vector2(0.0, -4.0), 26.0 if is_sel else 20.0, glow_col)


func _draw_front_overlay() -> void:
	if size.x < 40.0 or size.y < 40.0:
		return
	var ov := _front_overlay
	var font := Typography.CAPTION

	# 1. Subtle floating Daily Wish icon bubbles, Shared Moment sparkles, & hover/selected walnut footplates
	for id in _foot_points:
		var info: Dictionary = _npcs_by_id.get(id, CampNpcs.npc_of(id))
		var unlocked := bool(info.get("unlocked", CampNpcs.is_unlocked(id, camp_level)))
		if not unlocked:
			continue
		var foot: Vector2 = _foot_points[id]
		var bob := sin(elapsed * 3.0 + float(id.hash() % 10)) * 2.5 if motion_enabled else 0.0
		var head_y := foot.y - (52.0 if id.begins_with("pet_") else 74.0)

		# Daily Wish, Story, Birthday, Keepsake & Favor whispers ONLY when the Lacquer Tea Table is closed (prioritize scarce personal beats over blanket festival dots!)
		if not drawer_open and not _has_bubble_for(id):
			if bool(info.get("is_birthday_today", false)) and not bool(info.get("birthday_done_today", false)):
				var mx := roundf(foot.x + 14.0)
				var my := roundf(head_y - 4.0 + bob * 0.6)
				ov.draw_circle(Vector2(mx, my), 4.5, Color("f58fa4", 0.94))
				ov.draw_circle(Vector2(mx, my), 1.8, Color("fae294"))
			elif bool(info.get("story_available", false)):
				var rx := roundf(foot.x + 14.0)
				var ry := roundf(head_y - 4.0 + bob * 0.5)
				ov.draw_rect(Rect2(rx - 3.5, ry - 2.5, 7.0, 5.0), Color("e8c468", 0.94))
				ov.draw_rect(Rect2(rx - 1.0, ry - 1.0, 2.0, 2.0), Color("b83c2c"))
			elif bool(info.get("keepsake_claimable", false)):
				var kx := roundf(foot.x + 14.0)
				var ky := roundf(head_y - 4.0 + bob * 0.5)
				ov.draw_rect(Rect2(kx - 3.5, ky - 3.0, 7.0, 6.0), Color("d9ad52", 0.94))
				ov.draw_rect(Rect2(kx - 1.5, ky - 1.0, 3.0, 2.0), Color("fff4d4"))
			elif bool(info.get("spouse_gift_ready", false)):
				var sgx := roundf(foot.x + 14.0)
				var sgy := roundf(head_y - 4.0 + bob * 0.5)
				ov.draw_circle(Vector2(sgx - 2.0, sgy), 2.8, Color("d44034", 0.94))
				ov.draw_circle(Vector2(sgx + 2.0, sgy), 2.8, Color("d44034", 0.94))
				ov.draw_circle(Vector2(sgx, sgy), 1.6, Color("fae294"))
			elif bool(info.get("wish_pending", false)):
				var bw := 22.0
				var bh := 20.0
				var bx := roundf(foot.x + 12.0)
				var by := roundf(head_y - 8.0 + bob * 0.6)
				ov.draw_rect(Rect2(bx + 1.0, by + 2.0, bw - 2.0, bh), Color(0.08, 0.05, 0.03, 0.16))
				ov.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), Color("f2e8d4d8"))
				ov.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), Color("f2e8d4d8"))
				ov.draw_rect(Rect2(bx + 3.0, by, bw - 6.0, 1.5), Color("c9a252", 0.80))
				var icon_tex := UIIcons.texture_at(String(info.get("wish_icon", "coin")), 14)
				if icon_tex != null:
					ov.draw_texture_rect(icon_tex, Rect2(bx + 4.0, by + 3.0, 14.0, 14.0), false)
			elif bool(info.get("favor_pending", false)):
				var fx := roundf(foot.x + 12.0)
				var fy := roundf(head_y - 6.0 + bob * 0.6)
				ov.draw_rect(Rect2(fx + 1.0, fy + 2.0, 18.0, 18.0), Color(0.08, 0.05, 0.03, 0.16))
				ov.draw_rect(Rect2(fx + 1.0, fy, 16.0, 18.0), Color("eae3d3d8"))
				ov.draw_rect(Rect2(fx, fy + 1.0, 18.0, 16.0), Color("eae3d3d8"))
				ov.draw_rect(Rect2(fx + 2.0, fy, 14.0, 2.0), Color("4a6480", 0.82))
				if font != null:
					Typography.draw_text(ov, font, Vector2(fx + 4.0, fy + 13.0), GameText.npc_interactions("camp_neighbors_stage.draw_front_overlay"), 10, Color("3c526b"))
			elif bool(info.get("is_spouse", false)):
				var sx := roundf(foot.x + 14.0)
				var sy := roundf(head_y - 4.0 + bob * 0.5)
				ov.draw_circle(Vector2(sx - 2.0, sy), 2.4, Color("c9382e", 0.90))
				ov.draw_circle(Vector2(sx + 2.0, sy), 2.4, Color("c9382e", 0.90))
				ov.draw_circle(Vector2(sx, sy), 1.3, Color("fae294"))

		# Restrained dark-walnut name footplate ONLY on hover or selection
		if (id == hovered_id or id == selected_id) and font != null:
			var nm := String(info.get("name", ""))
			var tw := Typography.text_width(font, nm, 11)
			var pw := tw + 14.0
			var ph := 18.0
			var pr := Rect2(roundf(foot.x - pw * 0.5), roundf(foot.y + 4.0), pw, ph)
			ov.draw_rect(Rect2(pr.position + Vector2(0, 2), pr.size), Color(0.05, 0.03, 0.02, 0.32))
			ov.draw_rect(pr, WOOD_DARK if id == selected_id else WOOD_DEEP)
			if id == selected_id:
				ov.draw_rect(Rect2(pr.position.x, pr.end.y - 2.0, pr.size.x, 2.0), GOLD)
			Typography.draw_text(ov, font, Vector2(pr.position.x + 7.0, pr.position.y + 13.0), nm, 11, IVORY)

	# 2. Interaction particles (hearts, sparks, steam, petals)
	for pt in _particles:
		var frac := clampf(float(pt.life) / maxf(0.05, float(pt.max_life)), 0.0, 1.0)
		var c: Color = pt.col
		c.a = (1.0 - frac) * 0.94
		var ppos := Vector2(pt.pos)
		var sz := float(pt.size)
		if bool(pt.get("heart", false)):
			ov.draw_rect(Rect2(roundf(ppos.x - sz), roundf(ppos.y - sz), sz, sz), c)
			ov.draw_rect(Rect2(roundf(ppos.x + sz * 0.2), roundf(ppos.y - sz), sz, sz), c)
			ov.draw_rect(Rect2(roundf(ppos.x - sz), roundf(ppos.y), sz * 2.2, sz), c)
			ov.draw_rect(Rect2(roundf(ppos.x - sz * 0.4), roundf(ppos.y + sz), sz, sz), c)
		else:
			ov.draw_rect(Rect2(roundf(ppos.x), roundf(ppos.y), sz, sz), c)

	# 3. Handcrafted stepped-pixel washi speech slips with pointer tail & miniature ink seal dot
	if font != null:
		for b in _bubbles:
			var life := float(b.get("life", 0.0))
			var max_life := maxf(0.1, float(b.get("max_life", 3.6)))
			var fade := 1.0 if not motion_enabled else (minf(1.0, (life + 0.16) * 6.0) * clampf((max_life - life) * 2.2, 0.0, 1.0))
			if fade <= 0.02:
				continue
			var nid := String(b.get("npc_id", ""))
			var foot: Vector2 = _foot_points.get(nid, size * 0.5)
			var txt := String(b.get("text", ""))
			var tw := Typography.text_width(font, txt, 12)
			var bw := tw + 26.0
			var bh := 26.0
			var max_x := size.x - (drawer_width + 24.0 if drawer_open else 16.0) - bw
			var bx := clampf(roundf(foot.x - bw * 0.5), 14.0, maxf(14.0, max_x))
			var by := clampf(roundf(foot.y - (88.0 if nid.begins_with("pet_") else 112.0)), 56.0, size.y - bh - 16.0)
			var paper_c := Color(0.96, 0.93, 0.85, 0.97 * fade)
			var sh_c := Color(0.08, 0.05, 0.03, 0.24 * fade)
			# Soft stepped-pixel AO shadow
			ov.draw_rect(Rect2(bx + 3.0, by + 3.0, bw - 4.0, bh), sh_c)
			ov.draw_rect(Rect2(bx + 1.0, by + 5.0, bw, bh - 4.0), sh_c)
			# Stepped-pixel handmade washi body + sunlit top lip
			ov.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper_c)
			ov.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper_c)
			ov.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, 1.5), Color(1.0, 0.99, 0.94, 0.72 * fade))
			ov.draw_rect(Rect2(bx + 2.0, by + bh - 2.0, bw - 4.0, 2.0), Color(0.76, 0.68, 0.54, 0.42 * fade))
			# Stepped speech pointer tail aimed cleanly toward speaker head
			var tail_x := clampf(roundf(foot.x), bx + 12.0, bx + bw - 12.0)
			ov.draw_rect(Rect2(tail_x - 3.0, by + bh, 6.0, 2.0), paper_c)
			ov.draw_rect(Rect2(tail_x - 1.5, by + bh + 2.0, 3.0, 2.0), paper_c)
			# Delicate 5x5 square vermilion/gold seal mark on the left margin
			var seal_c := Color(0.70, 0.24, 0.18, 0.94 * fade) if bool(b.get("heart", false)) else Color(0.78, 0.58, 0.26, 0.90 * fade)
			ov.draw_rect(Rect2(bx + 7.0, by + 10.0, 5.0, 5.0), seal_c)
			ov.draw_rect(Rect2(bx + 8.5, by + 11.5, 2.0, 2.0), Color(0.98, 0.94, 0.84, 0.80 * fade))
			Typography.draw_text(ov, font, Vector2(bx + 17.0, by + 17.5), txt, 12, Color(0.20, 0.16, 0.12, fade))

		# 4. Floating bond / reward popups
		for pop in _popups:
			var frac := clampf(float(pop.life) / maxf(0.1, float(pop.max_life)), 0.0, 1.0)
			var alpha := minf(1.0, frac * 6.0) * clampf((1.0 - frac) * 2.5, 0.0, 1.0)
			var ppos := Vector2(pop.pos) - Vector2(0.0, frac * 24.0)
			var txt := String(pop.text)
			var tw := Typography.text_width(font, txt, 12)
			var col := Color("f5745e") if bool(pop.get("negative", false)) else (GOLD_HI if bool(pop.get("special", false)) else Color("ffdfb0"))
			Typography.draw_text(ov, font, Vector2(ppos.x - tw * 0.5 + 1.0, ppos.y + 1.0), txt, 12, Color(0.10, 0.06, 0.03, 0.72 * alpha))
			Typography.draw_text(ov, font, Vector2(ppos.x - tw * 0.5, ppos.y), txt, 12, Color(col.r, col.g, col.b, alpha))

	# 5. Physical Sliding Shoji Door Hover Ajar Reveal + Gentle Pull-Handle Glow when adjacent wings have pending beats!
	if _shoji_trans_phase == 0 and not drawer_open:
		var pulse_sh := 0.72 + 0.28 * sin(elapsed * 2.6) if motion_enabled else 0.86
		var left_pending := false
		for lw in range(0, current_wing):
			if not wing_pending_kind(lw).is_empty():
				left_pending = true
				break
		if can_slide_left() and left_pending and _left_ajar < 0.15:
			var lsr := _shoji_rect("left")
			var lhp := Vector2(lsr.end.x - 16.0, lsr.get_center().y + 16.0)
			ov.draw_circle(lhp, 14.0, Color(0.98, 0.82, 0.44, 0.22 * pulse_sh))
			ov.draw_circle(lhp, 4.0, Color(0.98, 0.86, 0.54, 0.55 * pulse_sh))
		var right_pending := false
		for rw in range(current_wing + 1, WINGS.size()):
			if not wing_pending_kind(rw).is_empty():
				right_pending = true
				break
		if can_slide_right() and right_pending and _right_ajar < 0.15:
			var rsr := _shoji_rect("right")
			var rhp := Vector2(rsr.position.x + 16.0, rsr.get_center().y + 16.0)
			ov.draw_circle(rhp, 14.0, Color(0.98, 0.82, 0.44, 0.22 * pulse_sh))
			ov.draw_circle(rhp, 4.0, Color(0.98, 0.86, 0.54, 0.55 * pulse_sh))
	_draw_shoji_door_hover(ov, font, "left", _left_ajar)
	_draw_shoji_door_hover(ov, font, "right", _right_ajar)

	# 6. Dark-Walnut 3-Wing Navigation Slips + Cross-Wing Pending Gems + Celadon Tea Spirit Beads on upper roof beam
	_draw_top_beam_nav_and_tea(ov, font)

	# 7. Silky physical Kumiko Shoji slide-shut / slide-open room transition!
	if _shoji_trans_phase > 0 and _shoji_trans_t > 0.01:
		var ease_t := _shoji_trans_t * _shoji_trans_t * (3.0 - 2.0 * _shoji_trans_t)
		var half_w := ceilf(size.x * 0.5 * ease_t)
		var top_y := floorf(size.y * (46.0 / 350.0))
		var h := size.y - top_y
		var paper_c := Color("f0e6d0", 0.94) if daylight.x < 0.45 else Color("d4ba88", 0.94)
		var wood_c := Color("3b271a", 0.96)
		for side in range(2):
			var sx := 0.0 if side == 0 else (size.x - half_w)
			ov.draw_rect(Rect2(sx, top_y, half_w, h), paper_c)
			# Vertical wooden frame rails & kumiko grid lines
			var gx := sx + 24.0
			while gx < sx + half_w - 8.0:
				ov.draw_rect(Rect2(gx, top_y, 3.0, h), Color("5c3f29", 0.85))
				gx += 46.0
			var gy := top_y + 42.0
			while gy < size.y - 24.0:
				ov.draw_rect(Rect2(sx, gy, half_w, 3.0), Color("5c3f29", 0.80))
				gy += 54.0
			var edge_x := (sx + half_w - 8.0) if side == 0 else sx
			ov.draw_rect(Rect2(edge_x, top_y, 8.0, h), wood_c)


func _draw_shoji_door_hover(ov: Control, font: Font, side: String, ajar: float) -> void:
	if ajar <= 0.02 or _shoji_trans_phase > 0:
		return
	var is_left := side == "left"
	var target_w := (current_wing - 1) if is_left else (current_wing + 1)
	if target_w < 0 or target_w >= WINGS.size():
		return
	var sr := _shoji_rect(side)
	var gap := floorf(26.0 * ajar)
	var slit_x := (sr.end.x - gap - 6.0) if is_left else (sr.position.x + 6.0)
	var slit_r := Rect2(slit_x, sr.position.y + 8.0, gap, sr.size.y - 16.0)
	# Warm neighboring-room light spilling cleanly through the half-slid Shoji doorway!
	var glow_c := Color("f7e2af", 0.78 * ajar) if daylight.x < 0.45 else Color("f2bd66", 0.68 * ajar)
	ov.draw_rect(slit_r, Color("291b12", 0.78 * ajar))
	ov.draw_rect(Rect2(slit_r.position.x + 2.0, slit_r.position.y + 2.0, maxf(1.0, slit_r.size.x - 4.0), slit_r.size.y - 4.0), glow_c)
	# Sliding wooden door stile moving gently outward
	var stile_x := (slit_r.position.x - 10.0) if is_left else slit_r.end.x
	ov.draw_rect(Rect2(stile_x, sr.position.y + 6.0, 10.0, sr.size.y - 12.0), Color("432c1d", 0.96 * ajar))
	ov.draw_rect(Rect2(stile_x + (3.0 if is_left else 5.0), sr.position.y + 6.0, 2.0, sr.size.y - 12.0), Color("876040", 0.78 * ajar))

	# Restrained vertical Echizen washi room name slip ("竖排素雅室名签") floating right beside the open doorway!
	if font != null and ajar > 0.25:
		var lbl := String(WINGS[target_w].label)
		var slip_w := 24.0
		var slip_h := float(lbl.length()) * 16.0 + 18.0
		var sx := (slit_r.end.x + 10.0) if is_left else (slit_r.position.x - slip_w - 10.0)
		var sy := floorf(sr.position.y + (sr.size.y - slip_h) * 0.46)
		var a := clampf((ajar - 0.25) / 0.75, 0.0, 1.0)
		var paper := Color(0.95, 0.91, 0.82, 0.94 * a)
		ov.draw_rect(Rect2(sx + 2.0, sy + 2.0, slip_w - 2.0, slip_h), Color(0.05, 0.03, 0.01, 0.22 * a))
		ov.draw_rect(Rect2(sx + 2.0, sy, slip_w - 4.0, slip_h), paper)
		ov.draw_rect(Rect2(sx, sy + 2.0, slip_w, slip_h - 4.0), paper)
		ov.draw_rect(Rect2(sx + 4.0, sy + 2.0, slip_w - 8.0, 1.5), Color(0.70, 0.26, 0.19, 0.78 * a))
		for ci in range(lbl.length()):
			var ch := lbl.substr(ci, 1)
			var cw := Typography.text_width(font, ch, 12)
			Typography.draw_text(ov, font, Vector2(floorf(sx + (slip_w - cw) * 0.5), sy + 20.0 + float(ci) * 16.0), ch, 12, Color(0.20, 0.16, 0.12, a))


func _draw_top_beam_nav_and_tea(ov: Control, font: Font) -> void:
	if font == null or size.x < 360.0:
		return
	var last_r := Rect2()
	for wi in range(WINGS.size()):
		var tr := wing_tab_rect(wi)
		if tr.size.x <= 2.0:
			continue
		last_r = tr
		var active := wi == current_wing
		var hov := wi == _hovered_wing_tab
		var bg := Color("4b3220f0") if active else (Color("3f2a1ce6") if hov else Color("281a11cc"))
		ov.draw_rect(Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.05, 0.03, 0.02, 0.30))
		ov.draw_rect(Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, tr.size.y), bg)
		ov.draw_rect(Rect2(tr.position.x, tr.position.y + 2.0, tr.size.x, tr.size.y - 4.0), bg)
		if active:
			ov.draw_rect(Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.95, 0.82, 0.54, 0.55))
			ov.draw_rect(Rect2(tr.position.x + 4.0, tr.end.y - 2.0, tr.size.x - 8.0, 2.0), Color("e6c880", 0.92))
		elif hov:
			ov.draw_rect(Rect2(tr.position.x + 3.0, tr.position.y, tr.size.x - 6.0, 1.0), Color(0.90, 0.78, 0.54, 0.34))
		var lbl := String(WINGS[wi].label)
		var tw := Typography.text_width(font, lbl, 11)
		var txt_col := IVORY if active else (Color("efe1c4") if hov else Color("ccb898", 0.82))
		Typography.draw_text(ov, font, Vector2(floorf(tr.position.x + (tr.size.x - tw) * 0.5), floorf(tr.position.y + 17.0)), lbl, 11, txt_col)
		var pending := wing_pending_kind(wi)
		if not pending.is_empty():
			var gx := floorf(tr.end.x - 7.0)
			var gy := floorf(tr.position.y + 6.0)
			var gcol := Color("f58fa4") if pending == "birthday" else (Color("f5d26b") if pending == "story" else Color("8ec2d6"))
			ov.draw_circle(Vector2(gx, gy), 3.0, gcol)
			ov.draw_circle(Vector2(gx, gy), 1.2, Color("fff7e0"))

	if last_r.size.x <= 2.0:
		return
	# Celadon Tea Spirit Beads ("茶兴") permanently legible on the upper roof beam
	var sep_x := floorf(last_r.end.x + 12.0)
	var cy := floorf(last_r.get_center().y)
	ov.draw_rect(Rect2(sep_x, last_r.position.y + 4.0, 1.0, last_r.size.y - 8.0), Color(0.84, 0.72, 0.52, 0.28))
	var tea_lbl := GameText.npc_interactions("camp_neighbors_stage.top_beam.tea_label")
	var tea_x := sep_x + 10.0
	Typography.draw_text(ov, font, Vector2(tea_x, floorf(last_r.position.y + 17.0)), tea_lbl, 11, Color("d8c7a8", 0.90))
	var bx0 := floorf(tea_x + Typography.text_width(font, tea_lbl, 11) + 8.0)
	var beads := clampi(_tea_max, 1, 10)
	for bi in range(beads):
		var bx := bx0 + float(bi) * 10.0
		var filled := bi < _tea_remaining
		if filled:
			ov.draw_rect(Rect2(bx, cy - 3.5, 7.0, 7.0), Color("283e38"))
			ov.draw_rect(Rect2(bx + 1.0, cy - 2.5, 5.0, 5.0), Color("7cc4ae"))
			ov.draw_rect(Rect2(bx + 1.5, cy - 2.0, 2.0, 2.0), Color("daf7ee"))
		else:
			ov.draw_rect(Rect2(bx, cy - 3.5, 7.0, 7.0), Color(0.14, 0.10, 0.08, 0.85))
			ov.draw_rect(Rect2(bx + 1.0, cy - 2.5, 5.0, 5.0), Color(0.32, 0.25, 0.19, 0.55))
	var count_txt := "%d/%d" % [_tea_remaining, _tea_max]
	var cx_txt := bx0 + float(beads) * 10.0 + 4.0
	Typography.draw_text(ov, font, Vector2(cx_txt, floorf(last_r.position.y + 17.0)), count_txt, 11, Color("9ce0cb") if _tea_remaining > 0 else Color("a8947e", 0.75))


func _draw_veranda_occasion_decor(ov: Control) -> void:
	var occ := String(env_context.get("occasion", ""))
	if occ.is_empty():
		return
	var t := elapsed if motion_enabled else 0.35
	var dark := daylight.x
	var eave_y := floorf(size.y * 0.145)
	var x0 := floorf(size.x * 0.21)
	var x1 := floorf(size.x * 0.80)
	var sw := sin(t * 2.2) * 4.0 if motion_enabled else 0.0
	match occ:
		"new_year":
			# Braided Shimenawa along the upper beam with Shide placed clear of wing noren banners + floating gold confetti
			var rope_y := floorf(size.y * 0.132)
			ov.draw_rect(Rect2(x0, rope_y, x1 - x0, 5.0), Color("cfa855"))
			ov.draw_rect(Rect2(x0 + 4.0, rope_y + 1.0, x1 - x0 - 8.0, 1.5), Color("ecd080", 0.65))
			for frac in [0.10, 0.34, 0.50, 0.66, 0.90]:
				var sx := floorf(lerpf(x0, x1, float(frac)))
				ov.draw_rect(Rect2(sx, rope_y + 5.0, 5.0, 5.0), Color("faf4e6"))
				ov.draw_rect(Rect2(sx + 3.0, rope_y + 10.0, 5.0, 5.0), Color("faf4e6"))
				ov.draw_rect(Rect2(sx, rope_y + 15.0, 5.0, 5.0), Color("faf4e6"))
			for ci in range(14):
				var cyc := fposmod(t * 0.12 + float(ci) * 0.17, 1.0)
				var cx := lerpf(x0, x1, fposmod(float(ci) * 0.23, 1.0)) + sin(t * 1.8 + float(ci)) * 12.0
				var cy := lerpf(eave_y + 14.0, size.y * 0.48, cyc)
				ov.draw_rect(Rect2(roundf(cx), roundf(cy), 3.0, 3.0), Color(0.98, 0.84, 0.42, sin(cyc * PI) * 0.80) if ci % 2 == 0 else Color(0.90, 0.32, 0.26, sin(cyc * PI) * 0.80))
		"hanami":
			# Pink-ivory Hanami curtain valance + abundant garden sakura petals!
			var segs := 10
			var seg_w := (x1 - x0) / float(segs)
			for si in range(segs):
				ov.draw_rect(Rect2(x0 + float(si) * seg_w, eave_y, ceilf(seg_w), 12.0), Color("f5b6c4") if si % 2 == 0 else Color("fff0f4"))
				ov.draw_rect(Rect2(x0 + float(si) * seg_w, eave_y + 12.0, ceilf(seg_w), 2.0), Color("c95774"))
			for pi in range(22):
				var cyc := fposmod(t * (0.12 + float(pi % 3) * 0.03) + float(pi) * 0.13, 1.0)
				var px := lerpf(x0 - 20.0, x1 + 20.0, fposmod(float(pi) * 0.19 + cyc * 0.25, 1.0))
				var py := lerpf(eave_y + 16.0, size.y * 0.50, cyc)
				ov.draw_rect(Rect2(roundf(px), roundf(py), 4.0, 2.5), Color(0.98, 0.76, 0.84, sin(cyc * PI) * 0.85))
		"tanabata":
			# Hanging Fukinagashi streamers + bamboo wish slips across veranda eave
			var slips: Array[Color] = [Color("e65a50"), Color("f2cc5a"), Color("5ea6d9"), Color("f0a4b8"), Color("f7f2e4")]
			for fi in range(6):
				var fx := lerpf(x0 + 24.0, x1 - 24.0, float(fi) / 5.0)
				var c: Color = slips[fi % slips.size()]
				ov.draw_circle(Vector2(fx + 5.0, eave_y + 10.0), 12.0, Color(c.r, c.g, c.b, 0.18 + 0.22 * dark))
				ov.draw_rect(Rect2(fx, eave_y + 4.0, 10.0, 10.0), c)
				ov.draw_line(Vector2(fx + 2.0, eave_y + 14.0), Vector2(fx + 2.0 + sw, eave_y + 42.0), c, 2.0)
				ov.draw_line(Vector2(fx + 8.0, eave_y + 14.0), Vector2(fx + 8.0 + sw, eave_y + 38.0), slips[(fi + 2) % slips.size()], 2.0)
		"summer_matsuri", "new_years_eve":
			# Ribbed festival chochin lanterns across veranda eave + distant garden sky fireworks!
			var cols: Array[Color] = [Color("d94232"), Color("fff4de")] if occ == "summer_matsuri" else [Color("c93c2e"), Color("ffd466")]
			for li in range(7):
				var lx := lerpf(x0 + 18.0, x1 - 18.0, float(li) / 6.0)
				var c: Color = cols[li % 2]
				ov.draw_circle(Vector2(lx + 5.0, eave_y + 14.0), 16.0, Color(1.0, 0.74, 0.34, 0.18 + 0.28 * dark))
				ov.draw_rect(Rect2(lx, eave_y + 6.0, 10.0, 14.0), c)
				ov.draw_rect(Rect2(lx + 1.0, eave_y + 4.0, 8.0, 2.0), WOOD_DEEP)
				ov.draw_rect(Rect2(lx + 1.0, eave_y + 20.0, 8.0, 2.0), WOOD_DEEP)
			if dark >= 0.22:
				var fcols: Array[Color] = [Color("ff6654"), Color("ffd85e"), Color("6bcaff")]
				for bi in range(2):
					var cyc := fposmod(t * 0.36 + float(bi) * 0.48, 1.0) if motion_enabled else (0.45 + float(bi) * 0.18)
					var cx := size.x * (0.38 + float(bi) * 0.24)
					var cy := size.y * (0.28 + float(bi) * 0.05)
					var rad := cyc * 34.0
					var fade := (1.0 - cyc) * smoothstep(0.22, 0.58, dark)
					var fc: Color = fcols[bi % fcols.size()]
					for ray in range(10):
						var ang := TAU * float(ray) / 10.0
						ov.draw_rect(Rect2(roundf(cx + cos(ang) * rad), roundf(cy + sin(ang) * rad), 3.0, 3.0), Color(fc.r, fc.g, fc.b, fade))
		"mid_autumn":
			# Hanging gold palace lanterns with crimson tassels + drifting osmanthus petals (true moon renders via interior_window sky)
			for li in range(5):
				var lx := lerpf(x0 + 36.0, x1 - 36.0, float(li) / 4.0)
				ov.draw_circle(Vector2(lx + 5.0, eave_y + 14.0), 15.0, Color(1.0, 0.82, 0.40, 0.18 + 0.28 * dark))
				ov.draw_rect(Rect2(lx, eave_y + 6.0, 10.0, 12.0), Color("ffd86b"))
				ov.draw_rect(Rect2(lx + 4.0, eave_y + 18.0, 2.0, 7.0), VERMILION)
			for oi in range(16):
				var cyc := fposmod(t * 0.11 + float(oi) * 0.16, 1.0)
				var ox := lerpf(x0, x1, fposmod(float(oi) * 0.21 + cyc * 0.18, 1.0))
				var oy := lerpf(eave_y + 14.0, size.y * 0.50, cyc)
				ov.draw_rect(Rect2(roundf(ox), roundf(oy), 3.0, 3.0), Color(0.98, 0.82, 0.36, sin(cyc * PI) * 0.84))
		"halloween":
			# Corner cobwebs + hanging glowing ghost & pumpkin lanterns + violet wisps in garden!
			var web_c := Color(0.88, 0.86, 0.94, 0.40)
			ov.draw_line(Vector2(x0, eave_y), Vector2(x0 + 32.0, eave_y), web_c, 1.5)
			ov.draw_line(Vector2(x0, eave_y), Vector2(x0, eave_y + 32.0), web_c, 1.5)
			ov.draw_line(Vector2(x0, eave_y), Vector2(x0 + 24.0, eave_y + 24.0), web_c, 1.5)
			for pi in range(5):
				var px := lerpf(x0 + 36.0, x1 - 36.0, float(pi) / 4.0)
				ov.draw_circle(Vector2(px + 6.0, eave_y + 16.0), 15.0, Color(1.0, 0.56, 0.16, 0.22 + 0.30 * dark))
				ov.draw_rect(Rect2(px, eave_y + 10.0, 12.0, 10.0), Color("e06c1f"))
				ov.draw_rect(Rect2(px + 2.5, eave_y + 13.0, 2.0, 2.0), Color("ffe87a"))
				ov.draw_rect(Rect2(px + 7.5, eave_y + 13.0, 2.0, 2.0), Color("ffe87a"))
			for wi in range(6):
				var wx := lerpf(x0 + 20.0, x1 - 20.0, float(wi) / 5.0) + sin(t * 1.1 + float(wi) * 1.9) * 18.0
				var wy := size.y * (0.30 + 0.08 * cos(t * 1.3 + float(wi)))
				var wc := Color("b484ff") if wi % 2 == 0 else Color("ffaa42")
				ov.draw_circle(Vector2(wx, wy), 10.0, Color(wc.r, wc.g, wc.b, 0.24 + 0.22 * dark))
				ov.draw_rect(Rect2(roundf(wx), roundf(wy), 3.0, 3.0), wc)
		"christmas":
			# Lush evergreen pine garland with red holly bows & twinkling fairy lights along veranda beam!
			ov.draw_rect(Rect2(x0, eave_y + 2.0, x1 - x0, 8.0), Color("245436"))
			ov.draw_rect(Rect2(x0 + 4.0, eave_y + 4.0, x1 - x0 - 8.0, 3.0), Color("3c7a52"))
			for bi in range(9):
				var bx := lerpf(x0 + 16.0, x1 - 16.0, float(bi) / 8.0)
				var bc: Color = [Color("f25244"), Color("ffe078"), Color("5cd47c")][bi % 3]
				ov.draw_circle(Vector2(bx, eave_y + 10.0), 10.0, Color(bc.r, bc.g, bc.b, 0.22 + 0.26 * dark))
				ov.draw_rect(Rect2(bx - 2.5, eave_y + 8.0, 5.0, 5.0), bc)
				if bi % 2 == 0:
					ov.draw_rect(Rect2(bx - 3.0, eave_y + 1.0, 6.0, 4.0), Color("d94032"))
		"caravan_market":
			# Crisp colorful triangular pennants draped across veranda beam!
			var p_cols: Array[Color] = [Color("d95b43"), Color("e8b954"), Color("3c6e96"), Color("4f8c5c")]
			var px := x0 + 8.0
			var pi := 0
			while px < x1 - 18.0:
				ov.draw_colored_polygon(PackedVector2Array([
					Vector2(px, eave_y + 2.0), Vector2(px + 22.0, eave_y + 2.0), Vector2(px + 11.0 + sw * 0.4, eave_y + 18.0)
				]), p_cols[pi % p_cols.size()])
				px += 28.0
				pi += 1
		"lantern_night":
			# Floating golden sky lanterns rising cleanly in the garden vista sky!
			for li in range(8):
				var cyc := fposmod(t * (0.05 + float(li % 3) * 0.015) + float(li) * 0.13, 1.0)
				var lx := lerpf(x0 + 20.0, x1 - 20.0, float(li) / 7.0) + sin(t * 0.8 + float(li)) * 14.0
				var ly := lerpf(size.y * 0.44, eave_y + 14.0, cyc)
				var la := sin(cyc * PI) * (0.65 + 0.30 * dark)
				ov.draw_circle(Vector2(lx + 4.0, ly + 5.0), 14.0, Color(1.0, 0.68, 0.24, la * 0.24))
				ov.draw_rect(Rect2(roundf(lx), roundf(ly), 8.0, 10.0), Color(0.98, 0.64, 0.24, la))
				ov.draw_rect(Rect2(roundf(lx + 2.0), roundf(ly + 3.0), 4.0, 5.0), Color(1.0, 0.94, 0.72, la))
		"bonfire_feast":
			# Warm orange hearth glow + drifting embers across veranda garden!
			ov.draw_rect(Rect2(x0, eave_y + 12.0, x1 - x0, size.y * 0.36), Color(1.0, 0.56, 0.18, 0.06 + 0.08 * dark))
			for ei in range(14):
				var cyc := fposmod(t * 0.28 + float(ei) * 0.17, 1.0)
				var ex := lerpf(x0 + 16.0, x1 - 16.0, fposmod(float(ei) * 0.23, 1.0)) + sin(t * 2.2 + float(ei)) * 12.0
				var ey := lerpf(size.y * 0.48, eave_y + 14.0, cyc)
				ov.draw_rect(Rect2(roundf(ex), roundf(ey), 3.0, 3.0), Color(1.0, 0.74, 0.28, (1.0 - cyc) * 0.88))
		"starlight_watch":
			# Hanging blue star lanterns along the veranda beam (live stars & meteors render behind the eaves via interior_window)
			for li in range(5):
				var lx := lerpf(x0 + 34.0, x1 - 34.0, float(li) / 4.0)
				ov.draw_circle(Vector2(lx + 4.0, eave_y + 14.0), 14.0, Color(0.56, 0.84, 1.0, 0.20 + 0.26 * dark))
				ov.draw_rect(Rect2(lx, eave_y + 6.0, 8.0, 10.0), Color("88ccff"))


func _has_bubble_for(npc_id: String) -> bool:
	for b in _bubbles:
		if String(b.get("npc_id", "")) == npc_id:
			return true
	return false
