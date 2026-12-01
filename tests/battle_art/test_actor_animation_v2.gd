extends SceneTree
## Regression suite for Character Animation System V2 (Phase 1 + Phase 2 Core).

const Battle := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Examples := preload("res://scripts/battle_art/board_art_examples.gd")
const MotionContract := preload("res://scripts/contracts/character_motion_contract.gd")
const ActorMotion := preload("res://scripts/views/expedition/battle/expedition_actor_motion.gd")
const Library := preload("res://scripts/views/shared/characters/character_library.gd")
const PixelActor := preload("res://scripts/views/shared/characters/pixel_actor.gd")
const Expedition := preload("res://scripts/models/expedition/expedition.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func run() -> void:
	var lib := Library.new(true)
	_test_motion_contract(lib)
	_test_expedition_gear_metadata()
	_test_pixel_actor_desync(lib)

	var battle := Battle.new()
	root.add_child(battle)
	battle.size = Vector2(1120, 700)
	var map: Dictionary = Examples.expedition_map("pass").map
	_test_hit_stagger_and_priority(battle, map)
	battle.clear()
	_test_dormant_guard_and_dash_clips(battle, map)
	battle.clear()
	_test_inertia_turn_windup_and_reduced_motion(battle, map)
	battle.clear()
	_test_afterimage_cap_gear_tiers_and_boss_budget(battle, map)
	battle.clear()
	battle.queue_free()
	await process_frame
	print("ANIMATION_V2_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_motion_contract(lib: Library) -> void:
	var errs := MotionContract.validate(lib)
	check(errs.is_empty(), "character_motion.json validates cleanly for all 100 roles: " + str(errs))
	var roles := MotionContract.roles()
	check(roles.size() == 100, "character_motion.json covers all 100 active roles (got %d)" % roles.size())
	var hit_n := 0
	var guard_n := 0
	var dash_n := 0
	var skill_n := 0
	for vid: String in roles.keys():
		if MotionContract.hit_clip(vid) != &"":
			hit_n += 1
		if MotionContract.guard_clip(vid) != &"":
			guard_n += 1
		if MotionContract.dash_clip(vid) != &"":
			dash_n += 1
		if MotionContract.skill_clip(vid) != &"":
			skill_n += 1
	check(hit_n == 95, "95/100 roles map a valid hit clip (got %d)" % hit_n)
	check(guard_n == 5, "5 tank/shield roles map a valid guard clip (got %d)" % guard_n)
	check(dash_n == 16, "16 agile/dash roles map a valid dash clip (got %d)" % dash_n)
	check(skill_n >= 50, "50+ signature skill clips cataloged (got %d)" % skill_n)
	# Phase 3 Option C v6 flagship verification (10 Region Bosses + 10 Core Humans)
	var v6_count := 0
	for vid: String in roles.keys():
		var rec: Dictionary = roles[vid]
		if not rec.has("v6"):
			continue
		v6_count += 1
		var v6: Dictionary = rec["v6"]
		var exp_frames := int(v6.get("attack_frames", 0))
		var contacts: Dictionary = v6.get("contacts", {})
		var frames: SpriteFrames = lib.frames(vid)
		check(exp_frames in [8, 10], "v6 flagship %s uses 8f or 10f budget (got %d)" % [vid, exp_frames])
		check(contacts.size() >= 2, "v6 flagship %s has >= 2 alternating combo attacks" % vid)
		for act_name: String in contacts.keys():
			var sn := StringName(act_name)
			var cf := int(contacts[act_name])
			check(frames != null and frames.has_animation(sn) and frames.get_frame_count(sn) == exp_frames and cf > 0 and cf < exp_frames,
				"v6 flagship %s:%s has %df and valid contact_frame=%d" % [vid, act_name, exp_frames, cf])
	check(v6_count == 74, "all 74 [NEW] roles carry validated Option C v6 metadata (got %d)" % v6_count)
	var fallback := MotionContract.profile("Unknown/Fake/Role")
	check(String(fallback.get("archetype", "")) == "caster_ranged", "unknown role falls back safely")


func _test_expedition_gear_metadata() -> void:
	var roster := [
		{"id": "knight", "archetype": "knight", "level": 5, "gear": 10},
		{"id": "ranger", "archetype": "ranger", "level": 3, "gear": 4},
	]
	var party := ["knight", "ranger"]
	var deploy := Expedition.preview_deployment_snapshot(0, party, roster, {})
	var found_gear := {}
	for u in deploy.get("units", []):
		if u is Dictionary and String(u.get("team", "")) == "red":
			found_gear[String(u.get("hero_id", ""))] = int(u.get("gear_level", -1))
	check(int(found_gear.get("knight", -1)) == 10 and int(found_gear.get("ranger", -1)) == 4,
		"preview_deployment_snapshot exposes presentation gear_level")
	var exp := Expedition.new()
	var start_errs := exp.begin(0, party, roster, 42)
	check(start_errs.is_empty(), "expedition begins cleanly with gear metadata")
	var snap := exp.snapshot()
	var live_gear := {}
	for u in snap.get("units", []):
		if u is Dictionary and String(u.get("team", "")) == "red":
			live_gear[String(u.get("hero_id", ""))] = int(u.get("gear_level", -1))
	check(int(live_gear.get("knight", -1)) == 10 and int(live_gear.get("ranger", -1)) == 4,
		"live expedition snapshot exposes presentation gear_level")


func _test_pixel_actor_desync(lib: Library) -> void:
	var seen_frames := {}
	var visuals := [
		"Humans/Samurai/SwordSaint", "Humans/Knight/Guardian", "Humans/Assassin/Shinobi",
		"Humans/Warlock/Pyromancer", "Humans/Monk/IronFist", "Humans/Ranger/Marksman",
	]
	for i in visuals.size():
		var pa := PixelActor.new()
		pa.phase_salt = "slot_%d" % i
		pa.set_visual(lib, visuals[i])
		seen_frames[pa.actor.frame] = true
		pa.queue_free()
	check(seen_frames.size() >= 2, "shared PixelActor deterministically desyncs idle starting frames across cast")


func _test_hit_stagger_and_priority(battle: Battle, map: Dictionary) -> void:
	var ally := {"id": "p0", "team": "red", "visual": "Humans/Samurai/SwordSaint", "hp": 100.0, "max_hp": 100.0, "position": Vector2(3.0, 3.0), "phase": "idle"}
	var enemy := {"id": "e0", "team": "blue", "visual": "Monsters/Undead/DreadKnight", "hp": 100.0, "max_hp": 100.0, "position": Vector2(4.0, 3.0), "phase": "idle"}
	var state := {"wave": 1, "map": map, "units": [ally, enemy], "hits": [], "swings": {}}
	battle.set_snapshot(state)
	var sprite: AnimatedSprite2D = battle._sprites["p0"]
	# Fresh hit on idle unit triggers hit clip
	state.hits = [{"serial": 1, "kind": "melee", "source_id": "e0", "target_id": "p0", "position": ally.position, "life": 0.24, "incoming": Vector2.LEFT, "heavy": false}]
	battle.set_snapshot(state)
	check(sprite.animation == &"hit" and battle._actor_motion.stagger_hold.has("p0"), "hit triggers authored hit stagger clip")
	check(battle._actor_motion.stagger_cooldown.has("p0"), "hit records per-unit stagger cooldown")
	# Advance past hold duration but inside cooldown
	state.hits = []
	battle.set_snapshot(state)
	battle._process(0.20)
	battle.set_snapshot(state)
	check(not battle._actor_motion.stagger_hold.has("p0") and sprite.animation == &"idle", "stagger ends cleanly back to idle")
	# Immediate second hit inside 0.42s cooldown is ignored (anti-jitter)
	state.hits = [{"serial": 2, "kind": "melee", "source_id": "e0", "target_id": "p0", "position": ally.position, "life": 0.24, "incoming": Vector2.LEFT, "heavy": false}]
	battle.set_snapshot(state)
	check(not battle._actor_motion.stagger_hold.has("p0"), "rapid repeat hit inside cooldown does not jitter stagger")
	# Clear cooldown, then verify windup priority is never interrupted by hit
	battle._process(0.50)
	ally["windup_progress"] = 0.72
	ally["phase"] = "windup"
	state.hits = [{"serial": 3, "kind": "melee", "source_id": "e0", "target_id": "p0", "position": ally.position, "life": 0.24, "incoming": Vector2.LEFT, "heavy": true}]
	battle.set_snapshot(state)
	check(not battle._actor_motion.stagger_hold.has("p0") and sprite.animation != &"hit", "windup is never interrupted by hit stagger")
	# Verify active attack hold is never interrupted by hit
	ally.erase("windup_progress")
	ally["phase"] = "backswing"
	ally["release_index"] = 1
	state.swings = {"p0": 1}
	state.hits = []
	battle.set_snapshot(state)
	state.hits = [{"serial": 4, "kind": "melee", "source_id": "e0", "target_id": "p0", "position": ally.position, "life": 0.24, "incoming": Vector2.LEFT, "heavy": true}]
	battle.set_snapshot(state)
	check(not battle._actor_motion.stagger_hold.has("p0") and sprite.animation != &"hit", "active attack follow-through is never interrupted by hit")


func _test_dormant_guard_and_dash_clips(battle: Battle, map: Dictionary) -> void:
	var guard_cases := [
		["Humans/Knight/Guardian", &"block"],
		["Humans/Monk/IronFist", &"parry"],
		["Monsters/Abyssal/CrabBrute", &"shell_guard"],
		["Monsters/Clockwork/ShieldDrone", &"shield"],
	]
	for i in guard_cases.size():
		var visual: String = guard_cases[i][0]
		var expected: StringName = guard_cases[i][1]
		var defender := {"id": "g%d" % i, "team": "red", "visual": visual, "hp": 100.0, "max_hp": 100.0, "position": Vector2(3.0, 3.0), "phase": "idle"}
		var attacker := {"id": "a%d" % i, "team": "blue", "visual": "Humans/Samurai/Ronin", "hp": 100.0, "max_hp": 100.0, "position": Vector2(4.0, 3.0), "phase": "idle"}
		var state := {"wave": i + 1, "map": map, "units": [defender, attacker], "hits": [], "swings": {}}
		battle.set_snapshot(state)
		state.hits = [{"serial": 10 + i, "kind": "melee", "source_id": attacker.id, "target_id": defender.id, "position": defender.position, "life": 0.24, "incoming": Vector2.LEFT, "heavy": false}]
		battle.set_snapshot(state)
		var sp: AnimatedSprite2D = battle._sprites[defender.id]
		check(sp.animation == expected and not battle._actor_motion.guard_arcs.is_empty(),
			"dormant guard clip %s activates for %s" % [String(expected), visual])

	# Engage dash clips
	var dash_cases := [
		["Humans/Samurai/Ronin", &"dash"],
		["Humans/Monk/TigerClaw", &"pounce"],
		["Humans/Assassin/Nightstalker", &"shadowstep"],
		["Monsters/Abyssal/DeepseaHunter", &"waterdash"],
	]
	for i in dash_cases.size():
		var visual: String = dash_cases[i][0]
		var expected: StringName = dash_cases[i][1]
		var runner := {"id": "d%d" % i, "team": "red", "visual": visual, "hp": 100.0, "max_hp": 100.0, "position": Vector2(2.0, 3.0), "phase": "moving", "target_id": "t%d" % i}
		var target := {"id": "t%d" % i, "team": "blue", "visual": "Humans/Knight/Bulwark", "hp": 100.0, "max_hp": 100.0, "position": Vector2(6.0, 3.0), "phase": "idle"}
		var state := {"wave": 20 + i, "map": map, "units": [runner, target], "hits": [], "swings": {}}
		battle.set_snapshot(state)
		runner.position += Vector2(0.45, 0.0)
		battle.set_snapshot(state)
		var sp: AnimatedSprite2D = battle._sprites[runner.id]
		check(sp.animation == expected and battle._actor_motion.dash_hold.has(runner.id),
			"dormant engage dash clip %s activates for %s" % [String(expected), visual])
		check(not battle._actor_motion.afterimages.is_empty(),
			"engage dash spawns afterimage ghost trail for %s" % visual)


func _test_inertia_turn_windup_and_reduced_motion(battle: Battle, map: Dictionary) -> void:
	var runner := {"id": "r0", "team": "red", "visual": "Humans/Samurai/Berserker", "hp": 100.0, "max_hp": 100.0, "position": Vector2(3.0, 3.0), "phase": "moving", "target_id": "e0"}
	var target := {"id": "e0", "team": "blue", "visual": "Monsters/Inferno/PitLord", "boss": true, "hp": 500.0, "max_hp": 500.0, "position": Vector2(6.0, 3.0), "phase": "windup", "windup_progress": 0.86}
	var state := {"wave": 1, "map": map, "units": [runner, target], "hits": [], "swings": {}}
	battle.set_snapshot(state)
	var sp: AnimatedSprite2D = battle._sprites["r0"]
	var mat := sp.material as ShaderMaterial
	# Start horizontal acceleration
	runner.position += Vector2(0.35, 0.0)
	battle.set_snapshot(state)
	battle._process(0.04)
	var start_pose: Vector3 = mat.get_shader_parameter("motion_pose")
	check(absf(start_pose.x) > 0.01, "start acceleration drives forward lean in motion_pose")
	# Turn around triggers turn_squeeze < 1.0
	runner.position += Vector2(-0.35, 0.0)
	battle.set_snapshot(state)
	battle._process(0.025)
	var squeeze := float(mat.get_shader_parameter("turn_squeeze"))
	check(squeeze < 0.99, "turn-around flip drives elastic turn_squeeze (got %.3f)" % squeeze)
	# Stop triggers brake squash
	runner.phase = "idle"
	battle.set_snapshot(state)
	battle._process(0.04)
	var brake_pose: Vector3 = mat.get_shader_parameter("motion_pose")
	check(brake_pose.z > 0.01, "braking drives deceleration squash in motion_pose.z (got %.3f)" % brake_pose.z)
	# Boss windup anticipation
	var boss_mat := (battle._sprites["e0"] as AnimatedSprite2D).material as ShaderMaterial
	var boss_pose: Vector3 = boss_mat.get_shader_parameter("motion_pose")
	check(boss_pose.z > 0.02, "boss windup anticipation drives crouch pose (got %.3f)" % boss_pose.z)
	# Reduced motion immediately zeroes everything
	battle.set_motion_enabled(false)
	var rm_pose: Vector3 = mat.get_shader_parameter("motion_pose")
	var rm_squeeze := float(mat.get_shader_parameter("turn_squeeze"))
	check(rm_pose == Vector3.ZERO and is_equal_approx(rm_squeeze, 1.0),
		"reduced motion zeroes motion_pose and resets turn_squeeze to 1.0")
	check(battle._actor_motion.afterimages.is_empty() and battle._actor_motion.gear_glints.is_empty()
		and battle._actor_motion.stagger_hold.is_empty() and battle._actor_motion.dash_hold.is_empty(),
		"reduced motion clears all afterimages, glints, and override clips")
	battle.set_motion_enabled(true)


func _test_afterimage_cap_gear_tiers_and_boss_budget(battle: Battle, map: Dictionary) -> void:
	var u0 := {"id": "p0", "team": "red", "visual": "Humans/Samurai/SwordSaint", "gear_level": 0, "hp": 100.0, "max_hp": 100.0, "position": Vector2(2.0, 3.0), "phase": "idle"}
	var u4 := {"id": "p1", "team": "red", "visual": "Humans/Knight/Bulwark", "gear_level": 4, "hp": 100.0, "max_hp": 100.0, "position": Vector2(2.5, 4.0), "phase": "idle"}
	var u10 := {"id": "p2", "team": "red", "visual": "Humans/Knight/Paladin", "gear_level": 10, "hp": 100.0, "max_hp": 100.0, "position": Vector2(3.0, 5.0), "phase": "idle"}
	var boss := {"id": "b0", "team": "blue", "visual": "Monsters/Void/VoidBehemoth", "boss": true, "hp": 600.0, "max_hp": 600.0, "position": Vector2(6.5, 4.0), "phase": "idle"}
	var state := {"wave": 1, "map": map, "units": [u0, u4, u10, boss], "hits": [], "swings": {}}
	battle.set_snapshot(state)
	# Verify Boss aura & +10 weapon shimmer consume ZERO _combat_light emitter slots
	check(battle._combat_light.lights.is_empty(), "boss aura and gear shimmer consume zero _combat_light emitter slots")
	# +0 gear swing spawns no gear_glints
	state.swings = {"p0": 1}
	battle.set_snapshot(state)
	check(battle._actor_motion.gear_glints.is_empty(), "gear_level 0 swing emits no forged gear glints")
	check(not battle._actor_motion.afterimages.is_empty(), "SwordSaint swing emits blade afterimages")
	# +4 gear swing emits 3 tempered glints
	state.swings = {"p0": 1, "p1": 1}
	battle.set_snapshot(state)
	check(battle._actor_motion.gear_glints.size() == 1 and int(battle._actor_motion.gear_glints[0].count) == 3,
		"gear_level 4 swing emits 3 tempered glint sparks")
	# +10 gear swing emits 5 gold-jade glints AND gold-ink afterimage
	state.swings = {"p0": 1, "p1": 1, "p2": 1}
	battle.set_snapshot(state)
	check(battle._actor_motion.gear_glints.size() == 2 and int(battle._actor_motion.gear_glints[1].count) == 5,
		"gear_level 10 swing emits 5 forged glint sparks")
	var has_gold_ghost := false
	for g: Dictionary in battle._actor_motion.afterimages:
		if bool(g.get("gear_gold", false)):
			has_gold_ghost = true
			break
	check(has_gold_ghost, "gear_level 10 swing adds gold-ink forged afterimage accent")
	# Stress-test afterimage cap <= 18
	for s in range(2, 26):
		state.swings = {"p0": s, "p2": s}
		battle.set_snapshot(state)
	check(battle._actor_motion.afterimages.size() <= ActorMotion.MAX_AFTERIMAGES,
		"afterimage queue strictly obeys cap <= %d (got %d)" % [ActorMotion.MAX_AFTERIMAGES, battle._actor_motion.afterimages.size()])
