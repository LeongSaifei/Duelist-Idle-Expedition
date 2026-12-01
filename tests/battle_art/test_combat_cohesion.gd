extends SceneTree
## Verifies cross-system combat cohesion across lighting, directional hit-flash,
## sparse-role procedural motion, hitstop-to-slowmo handoff, SFX mix hierarchy,
## continuous bridge footsteps, and BGM busy-mix observation.

const Battle := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const UiAudio := preload("res://scripts/views/shared/audio/ui_audio.gd")
const ArtLibrary := preload("res://scripts/battle_art/board_art_library.gd")

var checks := 0
var failures := 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _initialize() -> void:
	call_deferred("_run")


func _make_bridge_map() -> Dictionary:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/expedition/layouts.json"))
	var m: Dictionary = raw.maps["pass"].duplicate(true)
	m["id"] = "pass"
	m["name"] = "pass"
	m["width"] = int(m.width)
	m["height"] = int(m.height)
	return ArtLibrary.with_appearance(m, ArtLibrary.preset("art_spring_shrine"), true)


func _run() -> void:
	var battle := Battle.new()
	battle.size = Vector2(1120, 700)
	root.add_child(battle)
	await process_frame

	var map := _make_bridge_map()
	var emitted: Array[Dictionary] = []
	battle.sfx_requested.connect(func(kind: String, db: float, side: int):
		emitted.append({"kind": kind, "db": db, "side": side}))

	# 1. Held light stays lit during movement (L1) & sparse-role procedural bob/tilt (A1)
	var pyro := {"id": "pyro", "team": "red", "visual": "Humans/Warlock/Pyromancer", "class_id": "mage",
		"phase": "moving", "hp": 100.0, "max_hp": 100.0, "position": Vector2(2.2, 2.4)}
	var mage := {"id": "voidm", "team": "blue", "visual": "Monsters/Void/VoidMage", "class_id": "mage",
		"phase": "moving", "hp": 100.0, "max_hp": 100.0, "position": Vector2(7.8, 2.4)}
	var knight := {"id": "knight", "team": "red", "visual": "Humans/Knight/Guardian", "class_id": "tank",
		"phase": "moving", "hp": 100.0, "max_hp": 100.0, "position": Vector2(3.8, 2.45)}
	var state := {"wave": 1, "stage_id": "cohesion_1", "phase": "combat", "finished": false, "map": map,
		"units": [pyro, mage, knight], "hits": [], "projectiles": [], "swings": {}, "swing_ticks": {}}
	battle.set_snapshot(state)

	# Advance movement on all three units
	pyro.position = Vector2(2.65, 2.4)
	mage.position = Vector2(7.35, 2.4)
	knight.position = Vector2(4.45, 2.45)
	emitted.clear()
	battle.set_snapshot(state)
	check(battle._combat_light.lights.size() >= 1, "held light remains active while moving (no walking blackout)")
	var void_sprite: AnimatedSprite2D = battle._sprites["voidm"]
	check(void_sprite.sparse_move and not is_zero_approx(void_sprite.rotation),
		"frame-sparse VoidMage gets procedural stride tilt while moving")
	var bridge_steps := emitted.filter(func(e): return str(e.kind).begins_with("step_"))
	check(not bridge_steps.is_empty(), "continuous bridge movement emits surface footstep audio")

	# Reduced motion clears sparse tilt
	battle.set_motion_enabled(false)
	battle.set_snapshot(state)
	check(is_zero_approx(void_sprite.rotation), "reduced motion zeroes procedural stride tilt")
	battle.set_motion_enabled(true)

	# 2. Melee elemental/heavy light burst (L3) + directional impact_from (L4) + Audio Mix Hierarchy (S1)
	emitted.clear()
	state.swings = {"knight": 1}
	state.swing_ticks = {"knight": 10}
	knight.phase = "backswing"
	knight.release_index = 1
	state.hits = [
		{"serial": 501, "kind": "melee", "source_id": "knight", "source_visual": "Humans/Knight/Guardian",
			"target_id": "voidm", "position": mage.position, "life": 0.25, "heavy": true,
			"release_index": 1, "release_tick": 10, "weight": 1.2}
	]
	battle.set_snapshot(state)
	check(battle._combat_light.bursts.has(501), "heavy melee strike spawns dynamic combat light burst")
	var imp_from: Vector2 = void_sprite.material.get_shader_parameter("impact_from")
	check(imp_from.length() > 0.5 and imp_from.x < 0.0, "directional impact_from points toward attacker side")
	var rel_cues := emitted.filter(func(e): return str(e.kind).begins_with("actor:") and not str(e.kind).contains(":impact_"))
	var hit_cues := emitted.filter(func(e): return str(e.kind) in ["heavy_hit", "boss_impact", "blade_hit", "armor_hit"] or str(e.kind).contains(":impact_"))
	check(not rel_cues.is_empty() and not hit_cues.is_empty(), "both release and impact cues fire")
	if not rel_cues.is_empty() and not hit_cues.is_empty():
		check(float(hit_cues[0].db) > float(rel_cues[0].db),
			"impact cue (%.1f dB) sits clearly above release cue (%.1f dB)" % [float(hit_cues[0].db), float(rel_cues[0].db)])

	# 3. Sparse-role procedural death collapse (A2) + hitstop preserving finisher slowmo (A3)
	mage.hp = 0.0
	mage.phase = "dead"
	state.hits = []
	battle.set_snapshot(state)
	check(void_sprite.has_meta("sparse_fall_dir"), "death-frame-sparse VoidMage stores collapse direction")
	battle._finisher_slowmo = 0.14
	battle._trigger_hitstop(0.03)
	check(battle._hitstop_active and void_sprite.speed_scale == 0.0, "hitstop freezes sprites")
	battle._set_hitstop_pause(false)
	check(is_equal_approx(battle._sprites["knight"].speed_scale, 0.30),
		"ending hitstop hands off smoothly to finisher slowmo (0.30) instead of snapping to 1.0")
	battle._finisher_slowmo = 0.0
	battle._fade["voidm"] = 0.35
	battle._apply_tint()
	var fall_pose: Vector3 = void_sprite.material.get_shader_parameter("reaction_pose")
	check(absf(fall_pose.x) > 0.10 and fall_pose.z > 0.08,
		"sparse-death collapse leans & squashes smoothly via reaction_pose: %s" % str(fall_pose))

	# 4. Melee boss with custom foley does not double-emit boss_windup on release (S1)
	var boss_unit := {"id": "boss1", "team": "blue", "visual": "Monsters/Inferno/PitLord", "class_id": "tank",
		"boss": true, "phase": "idle", "hp": 500.0, "max_hp": 500.0, "position": Vector2(6.5, 4.5)}
	state.units = [knight, boss_unit]
	state.swings = {}
	battle.set_snapshot(state)
	emitted.clear()
	state.swings = {"boss1": 1}
	state.swing_ticks = {"boss1": 25}
	boss_unit.phase = "backswing"
	battle.set_snapshot(state)
	var windup_on_release := emitted.filter(func(e): return str(e.kind) == "boss_windup")
	var boss_foley := emitted.filter(func(e): return str(e.kind).begins_with("actor:"))
	check(windup_on_release.is_empty() and not boss_foley.is_empty(),
		"melee boss plays its dedicated character foley without stacking duplicate boss_windup")

	# 5. Custom actor:*:impact_* cues register in UiAudio.battle_mix_busy() (S2)
	var audio := UiAudio.new()
	root.add_child(audio)
	await process_frame
	var foley_cue := preload("res://scripts/views/shared/audio/character_foley.gd").cue("Humans/Warlock/Pyromancer", "impact_fire")
	for s in [-1, 0, 1, -1]:
		audio.play(foley_cue, -18.0, AudioService.BUS_SFX, s)
	check(not foley_cue.is_empty() and audio.battle_mix_busy(),
		"actor:*:impact_* impacts activate battle_mix_busy() for dynamic BGM thinning (%s)" % foley_cue)
	audio.queue_free()

	battle.clear()
	battle.queue_free()
	await process_frame
	print("COMBAT_COHESION_TEST_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
