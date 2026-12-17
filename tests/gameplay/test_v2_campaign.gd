extends SceneTree
## Exercise the real campaign through the runtime interface, without laboratory assets.
const Setup = preload("res://scripts/models/expedition/v2_setup.gd")
const Expedition = Setup.Expedition
const Sim = preload("res://scripts/battle_core/pve_v2/v2_sim.gd")
const Bridges = preload("res://scripts/contracts/map_crossings.gd")
const Model = preload("res://scripts/models/roster/five_class_model.gd")
const Provider = preload("res://scripts/models/expedition/expedition_provider.gd")

var checks := 0
var failures := 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var state := Setup.Five.fresh()
	var party := ["knight", "cleric", "mage", "s11", "ranger"]
	var roster := []
	for id in party:
		var m := Setup.Five.member(id, 10 if id == "s11" else 1)
		m.five = Setup.Five.profile(m, state.five_class)
		roster.append(m)
	for id in Setup.Five.book.heroes:
		var member := Setup.Five.member(id, 1)
		member.five = Setup.Five.profile(member, state.five_class)
		var solo := Setup.build(0, [id], [member], 1, {id: Vector2i.ZERO}, state.slots, {})
		check(solo.ok and solo.placements[0].hero_id == id, "individual identity")
		if member.archetype == "cleric":
			check(solo.placements[0].stats.heal_base == 12.0, "individual healing")
	var layouts := {}
	var waves := 0
	var enemies := 0
	var bridges := 0
	var fixed := 0
	for stage in Expedition.total_stages():
		var number := stage + 1
		var scale := 1.0
		if number in [1, 2, 5]:
			scale = 0.70
		elif number in [6, 7, 8, 9, 11, 12, 16, 17]:
			scale = 0.65
		elif number in [21, 26]:
			scale = 0.60
		var original_core := OS.get_environment("DUELIST_BATTLE_CORE")
		OS.set_environment("DUELIST_BATTLE_CORE", "legacy")
		var raw: Dictionary = Expedition.template_of(stage).waves[0].enemies[0]
		var expected := Expedition.encounter_stats(stage, 0, raw, 1.0)
		OS.set_environment("DUELIST_BATTLE_CORE", original_core)
		check(Expedition.wave_limit(stage) == 250.0, "legacy per-wave limit")
		expected.hp *= scale
		check(Expedition.encounter_stats(stage, 0, raw, 1.0) == expected, "v2 stage %d HP only" % number)
		var map := Expedition.map_of(stage)
		var cells := Expedition.resolve_placements(map, party, roster, state.slots)
		var setup := Setup.build(stage, party, roster, 1, cells, state.slots, {"mage": {"five_oil": true}})
		check(setup.ok, str(stage, setup.errors))
		if not setup.ok:
			break
		if number in [19, 20]:
			var average := 0.0
			for hero in roster:
				average += float(hero.level) / roster.size()
			var wave_index := 3 if number == 19 else 0
			var target := 2 if number == 19 else 0
			var enemy_row: Dictionary = Expedition.template_of(stage).waves[wave_index].enemies[target]
			var tuned := Expedition.encounter_stats(stage, wave_index, enemy_row, average, true)
			var untuned := Expedition.encounter_stats(stage, wave_index, enemy_row, average)
			check(tuned.damage != untuned.damage and is_equal_approx(setup.waves[wave_index].enemies[target].stats.damage, tuned.damage),
				"five-class damage override reaches v2 stage %d" % number)
		check(setup.rules.total_ticks == 36000 and setup.rules.timeout == 600, "whole-stage timer")
		var preview := Expedition.preview_deployment_snapshot(stage, party, roster, cells, state.slots)
		check(preview.wave_seconds == 600.0, "v2 deployment uses whole-stage timer")
		for j in setup.waves[0].enemies.size():
			var foe: Dictionary = setup.waves[0].enemies[j]
			var shown: Dictionary = preview.units[party.size() + j]
			check(shown.armor == foe.stats.armor and shown.damage == foe.stats.damage and shown.hp == foe.stats.hp and shown.class_id == foe.class_id and shown.visual == foe.visual, "enemy preview matches opening wave")
		layouts[map.id] = true
		var rails := Bridges.bridge_guardrail_rects(map)
		check(rails == Bridges.bridge_guardrail_rects(setup.map), "guardrails")
		bridges += int(not rails.is_empty())
		check(setup.map.terrain.size() == int(map.height) and setup.map.deployment == map.deployment, "map")
		var players: Array = setup.placements
		check(players[1].class_id == "priest" and players[1].stats.get("heal_base") == 12.0, "priest")
		check(players[2].stats.oil and players[3].stats.damage != players[4].stats.damage, "independent stats")
		for i in party.size():
			var p: Dictionary = roster[i].five
			var s: Dictionary = players[i].stats
			check(s.hp == p.hp and s.damage == p.atk and s.range == p.range and s.armor == p.def, "panel")
		var tiles: Array = Expedition.deployable_cells(map).fixed
		if not tiles.is_empty():
			fixed += 1
			check(not Expedition.is_cell_deployable(map, tiles[0], players[1].class_id).ok, "priest on F")
			check(players[2].fixed, "mage on F")
		for w in setup.waves.size():
			var sim := Sim.new()
			var errors := sim.start_wave(setup, w)
			check(errors.is_empty(), str(stage, w, errors))
			if errors.is_empty() and not rails.is_empty():
				for rail in rails:
					check(not sim._terrain.segment_clear(rail.get_center(), rail.get_center() + Vector2.ONE * 0.001), "rail interior")
				var knight: Dictionary = sim._units_by_id.p0
				var route: Dictionary = sim._terrain.route_to_attack(knight, sim._units_by_id.e00)
				check(route.reachable, "bridge route")
				var origin: Vector2 = knight.position
				for point: Vector2 in route.path:
					check(sim._terrain.segment_clear(origin, point), "route through rail")
					origin = point
			waves += 1
			for enemy in setup.waves[w].enemies:
				enemies += 1
				check(enemy.stats.armor == 3 * Expedition.region_of(stage) + (4 if enemy.is_boss else 0), "armor")
	print([layouts.size(), waves, enemies, bridges, fixed])
	check([layouts.size(), waves, enemies, bridges, fixed] == [13, 140, 390, 31, 13], "campaign coverage")
	_gear_recovery()
	_hero_kits()
	for sample in range(1, 11):
		var trial := effect_trial(sample)
		check(trial.ok, "effect %d %s" % [sample, trial.result])
	_progression()
	_fresh_party()
	_save_compatibility()
	_settlement()
	_deployment()
	_playback(party, roster, state.slots)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _progression() -> void:
	var model := Model.new()
	var state := Setup.Five.fresh()
	var left := ["rogue", "cleric", "knight", "ranger", "mage"]
	var right := ["s7", "s8", "s9", "s10", "s11"]
	state.roster.clear()
	for id in left + right:
		state.roster.append(Setup.Five.member(id, 1))
		state.five_class.members[id] = Setup.Five.development(1)
	model.state = state
	model.sync_profiles()
	var first := Provider.new(model, 0)
	var second := Provider.new(model, 1)
	first.stage_index = 0
	second.stage_index = 0
	var prior := {}
	for fire in range(1, 11):
		state.camp = fire
		state.five_class.buildings.fire = fire
		var cap: int = [3,3,4,4,5,5,5,5,5,5][fire - 1]
		var levels: int = [20,20,20,20,20,20,23,26,28,30][fire - 1]
		check(model.party_cap() == cap, "fire %d seats" % fire)
		for breaks in 3:
			check(Setup.Five.level_cap(fire, breaks) == mini(levels, 10 + 10 * breaks), "fire and breakthrough limits")
		state.party = left.slice(0, cap)
		state.party_b = right.slice(0, cap)
		var cells := first._saved_placements_for_stage()
		check(first._formation_gate(cells).ok and second._formation_gate(second._saved_placements_for_stage()).ok, "independent team caps")
		for id in prior:
			check(cells[id] == prior[id], "upgrading fire preserves deployment")
		if fire == 1:
			var old: Vector2i = cells.rogue
			cells.rogue = cells.knight
			cells.knight = old
		PartyRosterRules.set_formation_for_map(model, first._current_map_id(), cells)
		prior = cells
	state.party = ["rogue"]
	check(first.can_start(0).ok and first._formation_gate(first._saved_placements_for_stage()).ok, "one hero is sufficient")
	state.party_b = ["rogue"]
	check(not first.can_start(0).ok and not second.can_start(0).ok, "overlapping parties rejected")
	first.request_start()
	check(not first.run.active(), "cross-team duplicate cannot start")
	state.party_b = []
	state.party = ["rogue", "rogue"]
	check(not first.can_start(0).ok, "same hero cannot fill two seats")
	state.party = left.duplicate()
	state.camp = 1
	state.five_class.buildings.fire = 1
	model.restore_state(model.export_state())
	check(model.state.party == left, "restore keeps an over-cap five-class formation")
	var gate := first.can_start(0)
	check(not gate.ok and gate.reason.contains("5") and gate.reason.contains("3"), "size and cap shown")
	first.request_start()
	check(not first.run.active() and model.state.party == left, "over-cap start never trims party")
	model.state.party = ["rogue","cleric"]
	var dev: Dictionary = model.state.five_class.members.rogue
	dev.copies = 3
	dev.items.weapon = "test_weapon"
	model.state.five_class.inventory.test_weapon = {"slot":"weapon", "style":0, "q":0}
	model.sync_profiles()
	var profile: Dictionary = model.member_by_id("rogue").five
	var preview := Expedition.preview_deployment_snapshot(0, model.state.party, model.state.roster, {}, model.state.slots)
	first.request_start()
	check(first.run.active(), "under-cap start")
	if first.run.active():
		var unit: Dictionary = first.run._setup.placements[0].stats
		var priest: Dictionary = first.run._setup.placements[1].stats
		check(unit.hp == profile.hp and unit.armor == profile.def and unit.damage == profile.atk and unit.range == profile.range and unit.attack_interval == profile.interval, "exact panel stats")
		check(preview.units[0].armor == unit.armor and preview.units[0].damage == unit.damage, "preview matches input")
		check(priest.attack_interval == 1.5 and priest.heal_base == 12.0, "priest fixed interval and healing")
		var damage := float(unit.damage)
		dev.enhance.weapon = 2
		model.sync_profiles()
		check(first.run._setup.placements[0].stats.damage == damage, "live stats frozen")
		first.abort_run()
		first.request_start()
		check(first.run.active() and first.run._setup.placements[0].stats.damage == model.member_by_id("rogue").five.atk and first.run._setup.placements[0].stats.damage > damage, "next run samples new stats")
		first.abort_run()


func _save_compatibility() -> void:
	const Store = preload("res://scripts/services/save_store.gd")
	const Switch = preload("res://scripts/models/expedition/core_switch.gd")
	for version in range(5, Store.CURRENT_VERSION + 1):
		var fixture := FileAccess.get_file_as_string("res://tests/fixtures/saves/v%d.json" % version)
		var migrated := Store.validate(JSON.parse_string(fixture))
		check(not migrated.is_empty(), "migrate v%d" % version)
		if migrated.is_empty():
			continue
		var legacy := Model.new()
		legacy.restore_state(migrated)
		var old: Dictionary = legacy.state
		check(old.party == migrated.party and old.party_b == migrated.party_b and old.cleared == migrated.cleared, "v%d retains teams and clears" % version)
		var cells := Expedition.smart_default_placements(Expedition.map_of(0), old.party, old.roster, old.slots)
		var setup := Setup.build(0, old.party, old.roster, 1, cells, old.slots, {})
		check(setup.ok, "v%d can enter v2 without converting progression" % version)

	var overrides := ["DUELIST_BATTLE_TEST", "DUELIST_BATTLE_CORE"]
	var original := {}
	for key in overrides:
		if OS.has_environment(key):
			original[key] = OS.get_environment(key)
	OS.set_environment(overrides[0], "1")
	for mode in ["legacy", " Legacy ", "v2", ""]:
		OS.set_environment(overrides[1], mode)
		var path := Switch.save_path(Store.DEFAULT_PATH)
		check(path == ("user://battle_test_legacy.json" if mode in ["legacy", " Legacy "] else "user://battle_test_v2.json"), "isolated test save " + mode)
	OS.unset_environment(overrides[0])
	check(Switch.save_path(Store.DEFAULT_PATH) == Store.DEFAULT_PATH, "normal save path")
	for key in overrides:
		if original.has(key):
			OS.set_environment(key, original[key])
		else:
			OS.unset_environment(key)

	var model := Model.new()
	model.state.party = ["rogue"]
	model.state.party_b = ["cleric"]
	model.five_victory(0, 1, 0, true)
	model.five_victory(0, 1, 1, false)
	var f: Dictionary = model.state.five_class
	f.repeats = 5
	f.uses = [1, 2]
	model.dispatch(0, 0)
	model.dispatch(1, 1)
	var saved := model.export_state()
	var store := Store.new("user://campaign-roundtrip-%d.json" % Time.get_ticks_usec())
	check(store.write(saved) == OK, "persist split teams and completed stage")
	var loaded := Store.new(store.path).read()
	check(not loaded.is_empty(), "read campaign from disk")
	if loaded.is_empty():
		return
	var restored := Model.new()
	restored.restore_state(loaded)
	var state: Dictionary = restored.state
	check(state.party == saved.party and state.party_b == saved.party_b, "two parties survive disk roundtrip")
	check(state.cleared == saved.cleared and state.gold == saved.gold and state.wins == saved.wins, "loading never replays clear")
	check(state.five_class.uses == [1, 2] and state.five_class.repeat_wood_wins == f.repeat_wood_wins, "oil and daily quota survive")
	var idle_start := int(state.last_seen)
	var reserve: Dictionary = state.five_class.members.cleric.duplicate(true)
	var active_level := int(restored.member_by_id("rogue").level)
	var reserve_level := int(restored.member_by_id("cleric").level)
	check(state.five_class.assignments == [0, 1], "both assignments persist until offline settlement")
	restored.apply_offline(idle_start + 900)
	check(restored.member_by_id("rogue").level == active_level + 1 and state.five_class.members.rogue.xp == 0, "offline grants XP on cleared stage")
	check(state.five_class.assignments == [-1, -1] and state.five_class.members.cleric == reserve and restored.member_by_id("cleric").level == reserve_level, "offline closes both runs without XP on uncleared stage")
	check(state.cleared == saved.cleared and state.wins == saved.wins, "offline cannot award first clear")
	var after: Dictionary = state.five_class.members.duplicate(true)
	restored.apply_offline(idle_start + 900)
	check(state.five_class.members == after and restored.member_by_id("rogue").level == active_level + 1, "no repeated offline XP")
	var gold := int(state.gold)
	var reward := restored.five_victory(0, 1, 0, false)
	check(reward.gold == 0 and state.gold == gold and reward.get("oil_drop", false), "reloaded victory is sixth repeat, no first gold")
	DirAccess.remove_absolute(store.path)


func _settlement() -> void:
	var model := Model.new()
	model.state = Setup.Five.fresh()
	model.state.unlocked = 2
	var f: Dictionary = model.state.five_class
	f.uses[0] = 2
	var provider := Provider.new(model)
	provider.stage_index = 10
	provider.auto_repeat = false
	var expected := model.five_reward(2, 1, true)
	var win := {"result": "victory", "mutual": true, "wave": 2, "waves": 3, "elapsed": 25.0}
	provider._settle(win.duplicate())
	var receipt: Dictionary = provider._last_snap.settlement
	check(receipt.won and receipt.mutual and receipt.first_clear, "mutual victory grants first clear")
	check(receipt.gold == expected.gold and receipt.wood == 80 and model.state.wood == 80, "first clear credit")
	check(receipt.xp == expected.xp and receipt.xp > 0 and f.uses[0] == 1, "first XP and oil")
	f.repeats = 5
	provider._settle(win.duplicate())
	receipt = provider._last_snap.settlement
	check(not receipt.first_clear and receipt.gold == 0 and receipt.wood == 8 and model.state.wood == 88, "repeat income")
	check(receipt.oil_drop and f.oil == 1 and f.uses[0] == 0 and f.repeat_wood_wins == 1, "sixth repeat oil and daily quota")
	check(provider._last_snap.reward.wood == receipt.wood and not provider._last_snap.reward.first_clear, "repeat snapshot")
	f.uses[0] = 2
	var before := model.export_state().duplicate(true)
	for reason in ["timeout", "wipe"]:
		provider._settle({"result": "defeat", "defeat_reason": reason, "elapsed": 600.0})
		receipt = provider._last_snap.settlement
		check(not receipt.won and receipt.defeat_reason == reason and not receipt.auto, "defeat stops")
		check(receipt.wood == 0 and receipt.gold == 0 and receipt.xp == 0 and receipt.materials.is_empty() and provider._last_snap.reward.is_empty(), "no phantom payout")
		check(f.uses[0] == 2 and f.repeat_wood_wins == 1 and model.state.wood == before.wood and model.state.gold == before.gold and f.members == before.five_class.members, "loss preserves balances")


func _deployment() -> void:
	var model := Model.new()
	var state := Setup.Five.fresh()
	state.party = ["mage", "knight"]
	state.roster.clear()
	for id in state.party:
		var m := Setup.Five.member(id, 1)
		state.five_class.members[id] = Setup.Five.development(1)
		m.five = Setup.Five.profile(m, state.five_class)
		state.roster.append(m)
	model.state = state
	var provider := Provider.new(model)
	provider.stage_index = 0
	provider.request_deploy()
	check(provider.can_start(0, true).ok, "deployment")
	var before := provider._deploy_cells.duplicate()
	check(provider.deploy_bench_hero("mage", before.knight).ok and provider._deploy_cells.knight == before.mage, "swap")
	check(provider.toggle_deployment_fixed("mage").ok and not provider.toggle_deployment_fixed("knight").ok, "hold")
	provider.cancel_deployment()
	model.restore_state(model.export_state())
	provider.request_deploy()
	check(provider._fixed_for_stage().has("mage") and provider._deploy_cells.mage == before.knight, "restore")
	check(provider.recall_deployed_hero("mage").ok and not provider.can_start(0, true).ok, "partial")
	provider.confirm_deployment()
	check(provider._deploying and not provider.run.active(), "confirmation cannot refill")
	check(provider.quick_deploy_bench_hero("mage").ok and provider.can_start(0, true).ok, "redeploy")
	provider.confirm_deployment()
	check(provider.run.active(), "actual provider begin")
	provider.set_paused(true)
	provider.tick(0.2)
	check(provider.run.snapshot().elapsed == 0.0, "pause ignores prefetch")
	provider.set_paused(false)
	provider.set_playback_speed(2.0)
	for frame in 6:
		provider.tick(1.0 / 60.0)
	check(is_equal_approx(provider.run.snapshot().elapsed, 11.0 / 60.0), "2x consumes tick zero and 11 combat steps")
	check(provider.abort_run() and not model.expedition_cleared(Expedition.stage_id_at(0)), "no abort reward")
	for member: Dictionary in model.state.roster:
		member.five.hp = 10000
		member.five.atk = 500
	provider.request_start()
	var deadline := Time.get_ticks_msec() + 20000
	while provider.run.active() and Time.get_ticks_msec() < deadline:
		provider.tick(0.05)
		OS.delay_usec(1000)
	check(model.expedition_cleared(Expedition.stage_id_at(0)), "first clear recorded")
	var terminal := provider._last_snap.duplicate(true)
	check(terminal.settlement.first_clear and terminal.settlement.xp > 0 and terminal.reward.xp == terminal.settlement.xp, "real v2 payout")
	var balances: Dictionary = model.state.five_class.duplicate(true)
	provider._settle(terminal)
	check(model.state.five_class == balances, "duplicate terminal frame cannot pay twice")
	check(provider._repeat_clock > 0.0, "auto countdown")
	provider.tick(5.1)
	check(provider.run.active() and provider.stage_index == 1, "first clear advances")
	provider.run._play._status = "error"
	provider.run._play._append_error("injected playback fault")
	provider.tick(0.05)
	check(not provider.run.active() and not provider.run.finished() and provider._repeat_clock <= 0.0, "stop failed session")
	check(not model.expedition_cleared(Expedition.stage_id_at(1)), "no reward or legacy retry on failure")
	provider.request_deploy()
	check(provider._deploying, "team released")
	provider.cancel_deployment()

	for stage in Expedition.total_stages():
		var map := Expedition.map_of(stage)
		var tiles: Array = Expedition.deployable_cells(map).fixed
		if tiles.is_empty():
			continue
		provider.stage_index = stage
		provider._deploying = true
		provider._deploy_cells = Expedition.resolve_placements(map, state.party, state.roster, state.slots)
		var original := provider._deploy_cells.duplicate()
		check(not provider.move_deployment("mage", original.knight).ok and provider._deploy_cells == original, "atomic F swap")
		check(not provider.toggle_deployment_fixed("mage").ok, "cannot unfix F")
		provider.cancel_deployment()
		break

func _playback(party: Array, roster: Array, slots: Dictionary) -> void:
	var run := Expedition.new()
	for member: Dictionary in roster:
		member.five.hp = 10000
		member.five.atk = 500
	var stage := 0
	while Expedition.wave_count(stage) < 3:
		stage += 1
	check(run.begin(stage, party, roster, 42, {}, slots).is_empty(), "begin playback")
	var first := run.snapshot()
	check(first.get("core_v2", false) and first.wave_seconds == 600 and first.units.size() > party.size(), "initial frame")
	check(run.drain_codex_events().defeated.is_empty(), "prefill has no public kills")
	if not first.units.is_empty():
		first.units[0].hp = -1
		check(run.snapshot().units[0].hp > 0, "detached frame")
	var limit := Time.get_ticks_msec() + 20000
	var seen := {}
	var defeated := 0
	while run.active() and Time.get_ticks_msec() < limit:
		run.tick(2.0 / 60.0)
		var snap := run.snapshot()
		if not seen.has(snap.wave):
			check(snap.wave_seconds == 600.0 and snap.wave_elapsed == snap.elapsed, "wave change keeps cumulative time")
		seen[snap.wave] = true
		defeated += run.drain_codex_events().defeated.size()
		OS.delay_usec(1000)
	var final := run.snapshot()
	var kills := 0
	for stats: Dictionary in final.unit_stats.values():
		kills += stats.kills
	var count := 0
	for wave: Dictionary in Expedition.template_of(stage).waves:
		count += wave.enemies.size()
	print("Playback ", [stage, final.result, seen, final.elapsed, kills, defeated, count])
	check(run.finished() and final.result == "victory" and seen.size() == final.waves, "multi-wave finish")
	check(kills == count and defeated == count, "one kill and codex entry per enemy")
	check(run.begin(stage, party, roster, 43, {}, slots).is_empty(), "repeat playback")
	run.close()
	check(not run.active() and run.drain_codex_events().defeated.is_empty(), "abort discards future")

func _fresh_party() -> void:
	var model := Model.new()
	var provider := Provider.new(model)
	provider.stage_index = 0
	provider.request_start()
	check(provider.run.active(), "fresh five-class save can start")
	var deadline := Time.get_ticks_msec() + 30000
	var hostile_lock := false
	var healer_seen := false
	var healed := 0.0
	var damage := 0.0
	var deaths := 0
	var feedback := false
	while provider.run.active() and Time.get_ticks_msec() < deadline:
		provider.tick(1.0 / 30.0)
		var snap := provider.run.snapshot()
		for unit in snap.units:
			if unit.get("class_id") == "priest" and unit.team == "red":
				healer_seen = true
				var target := String(unit.get("target_id", ""))
				for candidate in snap.units:
					if candidate.id == target and candidate.team != unit.team:
						hostile_lock = true
		feedback = feedback or not snap.hits.is_empty()
		OS.delay_usec(1500)
	var final := provider.run.snapshot()
	for stats: Dictionary in final.unit_stats.values():
		if stats.hero_id == "cleric":
			check(stats.healing > 0 and stats.damage_dealt == 0, "cleric only heals, never damages enemies")
		healed += stats.healing
		damage += stats.damage_dealt
		deaths += stats.deaths
	check(healer_seen and not hostile_lock, "live priest never locks an enemy")
	print("Fresh ", [final.result, final.elapsed, healed, damage, deaths])
	check(provider.run.finished() and damage > 0 and feedback, "fresh party resolves with combat feedback")
	check(healed > 0 and provider.run.drain_revives().is_empty(), "priest heals without legacy revive")
	provider.run.close()


func _hero_kits() -> void:
	var state := Setup.Five.fresh()
	for variant in 5:
		var team := []
		var roster := []
		for job in ["knight", "rogue", "cleric", "ranger", "mage"]:
			var id: String = Setup.Five.book.roles[job].ids[variant]
			team.append(id)
			var member := Setup.Five.member(id, 22)
			state.five_class.members[id] = Setup.Five.development(22)
			member.five = Setup.Five.profile(member, state.five_class)
			roster.append(member)
		var cells := Expedition.resolve_placements(Expedition.map_of(19), team, roster, state.slots)
		var setup := Setup.build(19, team, roster, 42, cells, state.slots, {})
		var sim := Sim.new()
		check(sim.start_wave(setup, 0).is_empty(), "kit wave %d" % variant)
		var kits: RefCounted = sim.class_combat
		var units: Dictionary = sim._units_by_id
		for id in kits.profiles:
			var actor: Dictionary = units[id]
			actor.hp *= 0.3
			actor.energy = 100
			actor.position = units.e00.position
			kits.actors[id].skill_at = 0
			kits.actors[id].full_at = 0
			check(kits.passive(actor), "passive unlock " + kits.profiles[id].id)
		units.e00.target_id = "p0"
		kits.now = 240
		kits.advance()
		kits.finish_actions()
		var casts := {}
		for event in sim.drain_events():
			if event.type == "cast":
				casts[event.source_id + event.kind] = true
		for id in kits.profiles:
			check(casts.has(id + "tech"), "tech " + kits.profiles[id].id)
			check(casts.has(id + "ult") and units[id].energy == 0, "ult " + kits.profiles[id].id)
		check(not kits.hits.any(func(hit): return hit.source_id == "p2"), "support only")
		check(sim.start_wave(setup, 0).is_empty() and sim.class_combat.now == 0 and sim.class_combat.delayed.is_empty(), "kit reset")


func _gear_recovery() -> void:
	var state := Setup.Five.fresh()
	var party := ["knight", "rogue", "cleric", "ranger", "mage"]
	var roster := []
	var f: Dictionary = state.five_class
	f.buildings.tent = 3
	for id in party:
		var member := Setup.Five.member(id, 22)
		var d := Setup.Five.development(22)
		d.copies = 3
		f.members[id] = d
		for slot in Setup.Five.SLOTS:
			var style := 0
			if slot == "armor":
				style = int({"knight":2, "rogue":1}.get(id, 0))
			if slot == "trinket":
				style = 2 if id == "cleric" else 1
			d.items[slot] = Setup.Five.new_item(f, slot, style, 2, Setup.Five.job(id))
			d.enhance[slot] = 4
		member.five = Setup.Five.profile(member, f)
		roster.append(member)
	var cells := Expedition.resolve_placements(Expedition.map_of(19), party, roster, state.slots)
	var setup := Setup.build(19, party, roster, 42, cells, state.slots, {})
	var sim := Sim.new()
	check(sim.start_wave(setup, 0).is_empty(), "gear wave initializes")
	var units: Dictionary = sim._units_by_id
	var priest: Dictionary = units.p2
	var knight: Dictionary = units.p0
	var rogue: Dictionary = units.p1
	var guard: Dictionary = units.p3
	var foe: Dictionary = units.e00
	check(priest.aid_given_pct == 12 and knight.aid_received_pct == 10, "purple +4 outgoing and allied incoming")
	check(is_equal_approx(Setup.Priest.aid_multiplier(priest, knight), 1.232), "aid modifiers multiply")
	check(Setup.Priest.aid_multiplier(knight, knight) == 1.0, "no incoming bonus for self")
	knight.position = priest.position
	knight.hp -= 100
	priest.heal_base = 12
	sim._healers.heal_after_damage(sim, 0)
	check(knight.hp == knight.max_hp - 85, "single rounding after both multipliers")
	sim._healers.heal_after_damage(sim, 90)
	check(knight.hp == knight.max_hp - 72, "saturation uses actual healing")
	knight.hp = knight.max_hp - 0.5
	sim._healers.heal_after_damage(sim, 180)
	check(knight.hp == knight.max_hp and sim.drain_events().back().amount == 0.5, "only effective healing logged")
	var hit := {"source_id":foe.id, "amount":100.0, "kind":"melee"}
	guard.armor = 100
	check(is_equal_approx(sim._damage_amount(hit, guard), 35.0) and sim._damage_amount(hit, guard) == 50.0, "guard once after armor")
	rogue.armor = 0
	rogue.max_hp = 200.0
	rogue.hp = 200.0
	rogue.hp -= sim._damage_amount(hit, rogue)
	check(sim._regen_units.is_empty(), "exactly half is not below half")
	hit.amount = 10
	rogue.hp -= sim._damage_amount(hit, rogue)
	sim._resolve_recovery(119)
	check(rogue.hp == 90, "no early recovery")
	sim._resolve_recovery(120)
	check(rogue.hp == 98, "first recovery two seconds later")
	sim._resolve_recovery(240)
	check(rogue.hp == 106, "second recovery four seconds later")
	rogue.hp -= sim._damage_amount(hit, rogue)
	check(sim._regen_units.is_empty(), "low HP recovery only once per wave")
	knight.hp = 0
	sim._resolve_recovery(478)
	check(rogue.hp == 96, "no early tent heal")
	sim._resolve_recovery(479)
	sim._resolve_recovery(480)
	check(rogue.hp == 112 and knight.hp == 0, "tent heals lowest living ratio once")
	check(sim.start_wave(setup, 0).is_empty() and sim._units_by_id.p3.first_hit_guard and sim._units_by_id.p1.low_hp_regen and sim._tent_tick == 479, "new wave resets gear and tent")
	_buffer_equivalence(setup)


func _buffer_equivalence(setup: Dictionary) -> void:
	const Run = preload("res://scripts/battle_core/pve_v2/v2_run.gd")
	const Buffer = preload("res://scripts/battle_core/pve_v2/v2_buffer.gd")
	var direct := Run.new()
	direct.compact_playback = true
	check(direct.begin(setup).is_empty(), "direct run starts")
	var frames := []
	direct.pump(1201, frames)
	var kinds := {}
	for frame in frames:
		for event in frame.get("events", []):
			if event.type == "heal":
				kinds[event.kind] = true
	check(kinds.has("skill"), "hero healing reaches playback")
	# Isolate equipment from active healing, which can prevent the half-HP trigger.
	var gear_only := setup.duplicate(true)
	for placement in gear_only.placements:
		placement.stats.erase("kit_profile")
	var control := Run.new()
	control.compact_playback = true
	check(control.begin(gear_only).is_empty(), "gear control starts")
	var control_frames := []
	control.pump(1201, control_frames)
	var recovery := {}
	for frame in control_frames:
		for event in frame.get("events", []):
			if event.type == "heal":
				recovery[event.kind] = true
	check(recovery.has("priest_heal") and recovery.has("camp_tent") and recovery.has("armor_regen"), "battle emits all three recovery sources")
	var queue := Buffer.new()
	queue.compact_playback = true
	for delay in [0, 2000]:
		check(queue.begin(setup, {}, {"diagnostic_step_delay_usec":delay, "diagnostic_delay_every_ticks":3}).is_empty(), "buffer starts")
		queue.start()
		var cursor := 0
		var deadline := Time.get_ticks_msec() + 52000
		while cursor < frames.size() and Time.get_ticks_msec() < deadline:
			var packet := queue.try_pop()
			if packet.is_empty():
				if not queue.get_errors().is_empty():
					break
				OS.delay_usec(1000)
				continue
			if var_to_bytes(packet) != var_to_bytes(frames[cursor]):
				break
			cursor += 1
		queue.close()
		check(cursor == frames.size(), "buffer delay %d identical frames %d/%d" % [delay, cursor, frames.size()])


func _effect_setup() -> Dictionary:
	var model := Model.new()
	var state: Dictionary = model.state
	state.party = ["rogue", "knight", "cleric"]
	state.roster.append(Setup.Five.member("knight", 1))
	var f: Dictionary = state.five_class
	f.members.knight = Setup.Five.development(1)
	f.members.knight.guard = "rogue"
	f.members.rogue.items.trinket = Setup.Five.new_item(f, "trinket", 0, 2, "rogue")
	model.sync_profiles()
	var cells := Expedition.resolve_placements(Expedition.map_of(0), state.party, state.roster, state.slots)
	return Setup.build(0, state.party, state.roster, 62, cells, state.slots, {})


func effect_trial(number: int) -> Dictionary:
	var setup := _effect_setup()
	var sim := Sim.new()
	if number == 10:
		setup.placements[1].stats.abilities = [{"id":"cover", "target":"guard", "cooldown":120,
			"effects":[{"kind":"shield","amount":18,"duration":90}]}]
	var errors := sim.start_wave(setup, 0)
	if not errors.is_empty():
		return {"ok":false, "result":str(errors)}
	var a: Dictionary = sim._units_by_id.p0
	var b: Dictionary = sim._units_by_id.p1
	var foe: Dictionary = sim._units_by_id.e00
	var fx := sim.effects
	var ok := false
	var result := ""
	var hit := {"id":"hit", "effects":[{"kind":"damage","amount":40}]}
	a.armor = 0
	b.armor = 0
	foe.armor = 0
	match number:
		1:
			var ward := {"id":"ward","effects":[{"kind":"shield","amount":25,"duration":60}]}
			fx.cast(sim, b, a, ward)
			fx.cast(sim, foe, a, hit)
			result = "40 − 25 → HP −%d" % (a.max_hp - a.hp)
			ok = a.hp == a.max_hp - 15 and a.effects.is_empty()
		2:
			var buff := {"id":"buff","effects":[{"kind":"power","amount":0.2,"duration":5,"limit":2}]}
			for i in 3:
				sim._tick = i
				fx.cast(sim, a, a, buff)
			var peak := float(a.power_factor)
			sim._tick = 7
			fx.advance(sim, 7)
			result = "×1.00 → ×%.2f → ×%.2f" % [peak, a.power_factor]
			ok = is_equal_approx(peak, 1.4) and a.power_factor == 1
		3:
			var initial := float(a.energy)
			fx.gain(a, 500)
			var capped := float(a.energy)
			var ult := {"id":"ult","slot":"ult","effects":[{"kind":"damage","amount":1}]}
			fx.cast(sim, a, foe, ult)
			var spent := float(a.energy)
			for i in 60:
				fx.advance(sim, i)
			result = "%d → %d → %d → %.1f" % [initial, capped, spent, a.energy]
			ok = initial == 28 and capped == 100 and spent == 0 and is_equal_approx(a.energy, 2)
		4:
			hit.cooldown = 60
			var first := fx.cast(sim, a, foe, hit)
			sim._tick = 59
			var blocked := not fx.cast(sim, a, foe, hit)
			sim._tick = 60
			ok = first and blocked and fx.cast(sim, a, foe, hit)
			result = "0 / 59 / 60   %s / %s / %s" % [first, not blocked, a.cooldowns.hit == 120]
		5:
			a.phase = "windup"
			a.release_tick = 1
			fx.cast(sim, foe, a, {"id":"stop","effects":[{"kind":"stun","duration":2},{"kind":"silence","duration":4}]})
			var halted: bool = a.phase == "cooldown" and a.move_speed == 0 and not sim._unit_can_attack(a, foe)
			sim._tick = 2
			fx.advance(sim, 2)
			var muted := not fx.cast(sim, a, foe, hit)
			sim._tick = 4
			fx.advance(sim, 4)
			ok = halted and muted and a.move_speed == a.base_speed and fx.cast(sim, a, foe, hit)
			result = "Interrupt %s · Silence %s · Release %s" % [halted, muted, ok]
		6:
			var start: Vector2 = a.position
			fx.cast(sim, foe, a, {"id":"push","effects":[{"kind":"push","amount":100}]})
			var stop: Vector2 = a.position
			var distance := start.distance_to(stop)
			a.fixed = true
			fx.cast(sim, foe, a, {"id":"pull","effects":[{"kind":"pull","amount":1}]})
			ok = distance > 0 and distance < 100 and sim._terrain.segment_clear(start, stop) and a.position == stop
			result = "100 → %.3f · Fixed Δ %.1f" % [distance, stop.distance_to(a.position)]
		7:
			a.hp -= 30
			var before := float(a.hp)
			fx.cast(sim, foe, a, {"id":"burn","effects":[{"kind":"dot","amount":8,"duration":120,"period":60}]})
			fx.cast(sim, b, a, {"id":"restore","effects":[{"kind":"hot","amount":3,"duration":120,"period":60}]})
			for i in range(1, 122):
				sim._tick = i
				fx.advance(sim, i)
			result = "2 × (−8 + 3) → HP %.1f" % (a.hp - before)
			ok = a.hp == before - 10 and a.effects.is_empty()
		8:
			fx.cast(sim, foe, a, {"id":"root","effects":[{"kind":"root","duration":40}]})
			fx.cast(sim, b, a, {"id":"buff","effects":[{"kind":"power","duration":30,"amount":0.5},{"kind":"haste","duration":60,"removable":false,"amount":0.1}]})
			var count := int(a.effects.size())
			fx.cast(sim, b, a, {"id":"cleanse","effects":[{"kind":"cleanse"}]})
			var clean := int(a.effects.size())
			fx.cast(sim, foe, a, {"id":"dispel","effects":[{"kind":"dispel","count":3}]})
			result = "%d → %d → %d" % [count, clean, a.effects.size()]
			ok = count == 3 and clean == 2 and a.effects.size() == 1 and a.effects[0].kind == "haste"
		9:
			fx.cast(sim, b, b, {"id":"ward","effects":[{"kind":"shield","amount":6,"duration":60}]})
			fx.cast(sim, b, a, {"id":"guard","effects":[{"kind":"guard","amount":0.4,"duration":60}]})
			fx.cast(sim, foe, a, hit)
			result = "40 →  −%d / −%d" % [a.max_hp - a.hp, b.max_hp - b.hp]
			ok = a.hp == a.max_hp - 24 and b.hp == b.max_hp - 10
		10:
			const Run = preload("res://scripts/battle_core/pve_v2/v2_run.gd")
			const Buffer = preload("res://scripts/battle_core/pve_v2/v2_buffer.gd")
			var run := Run.new()
			run.compact_playback = true
			run.begin(setup)
			var frames := []
			run.pump(125, frames)
			var queue := Buffer.new()
			queue.compact_playback = true
			queue.begin(setup, {}, {"capacity_ticks":64,"prefill_ticks":8})
			queue.start()
			var cursor := 0
			var casts := 0
			var deadline := Time.get_ticks_msec() + 15000
			while cursor < frames.size() and Time.get_ticks_msec() < deadline:
				var packet := queue.try_pop()
				if packet.is_empty():
					if not queue.get_errors().is_empty():
						break
					OS.delay_usec(1000)
					continue
				if var_to_bytes(packet) != var_to_bytes(frames[cursor]):
					break
				for event in packet.get("events", []):
					if event.type == "cast" and event.target_id == "p0":
						casts += 1
				cursor += 1
			queue.close()
			ok = cursor == 125 and casts == 2
			result = "%d / 125 · Cast × %d" % [cursor, casts]
	return {"ok":ok, "result":result}
