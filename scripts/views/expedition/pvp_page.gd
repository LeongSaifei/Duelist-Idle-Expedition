extends Control
## The dojo is the race lobby. Never bind the local expedition party to a match.
signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal npc_veranda_requested(npc_id: String)
signal online_requested(action: String, args: Dictionary)
signal settings_requested

const RacePanel = preload("res://scripts/views/expedition/race_panel.gd")
const VenueNeighbors = preload("res://scripts/views/camp/neighbors/camp_venue_neighbors.gd")
var race: RacePanel
var dojo_neighbors: VenueNeighbors
var _motion_enabled := true
var _online_visible := false


func _ready() -> void:
	dojo_neighbors = VenueNeighbors.new()
	dojo_neighbors.name = "DojoNeighbors"
	dojo_neighbors.configure_venue("dojo", [
		{"x_min": 0.055, "x_max": 0.14, "y": 0.951, "speed": 18.0, "phase": 0.8},
		{"x_min": 0.205, "x_max": 0.31, "y": 0.951, "speed": 22.0, "phase": 2.0},
		{"x_min": 0.38, "x_max": 0.49, "y": 0.951, "speed": 19.0, "phase": 3.2},
	], false, 2.0)
	dojo_neighbors.npc_interact_requested.connect(npc_interact_requested.emit)
	dojo_neighbors.codex_jump_requested.connect(npc_codex_requested.emit)
	dojo_neighbors.veranda_jump_requested.connect(npc_veranda_requested.emit)
	add_child(dojo_neighbors)
	visibility_changed.connect(_sync_online)
	get_window().visibility_changed.connect(_sync_online)
	_sync_online()


func _sync_online() -> void:
	if not is_inside_tree():
		return
	var showing := is_visible_in_tree() and get_window().visible
	if showing == _online_visible:
		return
	_online_visible = showing
	if showing and race == null:
		race = RacePanel.new()
		race.name = "RacePanel"
		race.action.connect(online_requested.emit)
		race.settings_requested.connect(settings_requested.emit)
		race.lobby_visible.connect(dojo_neighbors.set_visible)
		add_child(race)
		move_child(race, 0)
		race.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		race.set_motion_enabled(_motion_enabled)
	online_requested.emit("open" if showing else "hide", {})


func present_online(data: Dictionary) -> void:
	if _online_visible and race != null and data.has("catalog"):
		race.present(data)


func present_race_frame(snapshot: Dictionary) -> void:
	if _online_visible and race != null:
		race.present_frame(snapshot)


func handle_escape() -> bool:
	if dojo_neighbors.visible and dojo_neighbors.handle_escape():
		return true
	return race != null and race.handle_back()


func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled
	if race != null:
		race.set_motion_enabled(enabled)
	dojo_neighbors.set_motion_enabled(enabled)


func snapshot_domains() -> Array[String]:
	return ["common", "neighbors", "bag"]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	dojo_neighbors.present(snapshot)


func apply_environment_context(env: Dictionary) -> void:
	dojo_neighbors.set_environment(env.daylight, env.npc_env)


func apply_npc_feedback(result: Dictionary) -> void:
	if dojo_neighbors.is_visible_in_tree():
		dojo_neighbors.apply_venue_feedback(result)
