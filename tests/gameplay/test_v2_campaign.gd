extends SceneTree
## Exercise the campaign and compare the exported teaching maps with their laboratory sources.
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
	_teaching_maps()
	_legacy_progression()
	_trial_income()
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
			check(solo.profiles.p0.id == id and solo.placements[0].stats.attack_interval == member.five.interval, "individual healing")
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
		expected.hp *= scale
		check(Expedition.encounter_stats(stage, 0, raw, 1.0) == expected, "v2 stage %d HP only" % number)
		var map := Expedition.map_of(stage)
		var cells := Expedition.resolve_placements(map, party, roster, state.slots)
		var setup := Setup.build(stage, party, roster, 1, cells, state.slots, {"mage": {"five_oil": true}})
		check(setup.ok, str(stage, setup.errors))
		if not setup.ok:
			break
		layouts[map.id] = true
		var rails := Bridges.bridge_guardrail_rects(map)
		check(rails == Bridges.bridge_guardrail_rects(setup.map), "guardrails")
		bridges += int(not rails.is_empty())
		check(setup.map.terrain.size() == int(map.height) and setup.map.deployment == map.deployment, "map")
		var players: Array = setup.placements
		check(players[1].class_id == "priest" and setup.profiles.p1.job == "cleric" and not players[1].stats.has("heal_base"), "priest")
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
	_progression_skills()
	_fresh_party()
	_deployment()
	_playback(party, roster, state.slots)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _teaching_maps() -> void:
	const Training := preload("res://scripts/models/expedition/training_battle.gd")
	const Publisher := preload("res://tools/battle_lab/pve_v2/publish_training.gd")
	var book := Training.catalogue()
	var lab := Publisher.build()
	check(book == JSON.parse_string(JSON.stringify(lab, "", true, true)), "rebuild teaching catalogue after editing lab data")
	check(book.lessons.size() == 21 and Expedition.total_stages() == 50, "independent lesson and campaign counts")
	var locations := Training.locations(book)
	check(locations.size() == book.lessons.size(), "one route marker per lesson")
	for i in book.lessons.size():
		var entry: Dictionary = locations[i]
		check(entry.id == book.lessons[i].id and entry.route_index == i and entry.available, "selectable route order")
		check(not entry.label.is_empty() and not entry.landmark_id.is_empty() and entry.duel == (i >= 16), "lesson landmarks")
		check(not entry.has("reward") and entry.waves == book.lessons[i].waves.size(), "practice has no campaign rewards")
		var battle := Training.new()
		battle.prepare(book, i, 1)
		var before := battle.presentation()
		check(before.phase == "deploy" and not battle.active() and not battle.launch(), "no auto-start or empty formation")
		check(before.map.visual.theme == book.lessons[i].theme and before.map.terrain == book.lessons[i].map.terrain, "art preserves terrain")
		check(battle.edit(Vector2i(-1,-1), "warrior", false) == "invalid", "reject outside cells")
		var cell: Vector2i = before.deploy_cells[0]
		check(battle.edit(cell, "archer", true) == "" and battle.presentation().units[0].fixed, "fixed archer")
		battle.edit(cell, "archer", true)
		check(battle.cells.is_empty(), "recall")
		for n in int(before.limit):
			var role: String = Training.HEROES.keys()[n % Training.HEROES.size()]
			check(battle.edit(before.deploy_cells[n], role, false) == "", "valid placement")
		if before.deploy_cells.size() > before.limit:
			check(battle.edit(before.deploy_cells[-1], "mage", false) == "full", "lesson unit limit")
		for wave in battle._setup.waves.size():
			battle.preview_wave = wave
			var sim := Sim.new()
			var errors := sim.start_wave(battle._setup, wave)
			check(errors.is_empty(), "training %d wave %d %s" % [i, wave, errors])
			if errors.is_empty():
				var actual: Array = sim.snapshot().units
				var preview: Array = battle.presentation().units
				check(actual.size() == preview.size(), "preview actor count")
				for unit: Dictionary in actual:
					var match_position := false
					for shown: Dictionary in preview:
						if shown.id == unit.id and shown.position == unit.position and shown.visual != "":
							match_position = true
					check(match_position, "lesson %d preview spawn for %s" % [i, unit.id])
		check(not battle.active() and battle.launch(), "start on explicit request")
		check(battle.presentation().reward.is_empty(), "practice has no reward")
		battle.close()
		check(not battle.active(), "release practice session")


func _legacy_progression() -> void:
	const Storage := preload("res://scripts/services/save_store.gd")
	const Controller := preload("res://scripts/controllers/game_controller.gd")
	const Preferences := preload("res://scripts/services/preferences_store.gd")
	var path := "user://legacy_progression_%d.json" % Time.get_ticks_usec()
	var prefs := Preferences.new(path + ".cfg")
	var storage := Storage.new(path)
	var old := Setup.Data.starting_state(413)
	old.gold = 315
	old.wood = 719
	old.roster[0].level = 24
	old.roster[0].gear = 6
	old.party_b = [old.roster[2].id]
	old.formations = {"field": {old.party[0]: [1, 2]}}
	old.forge.inscriptions = [{"uid": 1, "kind": "ironwall", "tier": 1, "owner": old.party_b[0]}]
	old.forge.next_uid = 2
	check(storage.write(old) == OK, "write pre-progression archive")
	var original := storage.read()
	var model := Model.new()
	var game := Controller.new(model, storage, prefs)
	storage.writable = false
	game.load_progress()
	check(not model.state.has("five_class"), "do not convert read-only archives")
	storage.writable = true
	game.load_progress()
	var s: Dictionary = model.state
	check(s.has("five_class") and storage.read().has("five_class"), "playable load enables progression")
	if not s.has("five_class"): return
	check(s.gold == 315 and s.wood == 719 and s.roster.size() == 3, "no new-game grants on migration")
	check(s.roster[0].level == 24 and s.five_class.members[s.party[0]].breaks == 1, "retain levels and earned breaks")
	check(s.five_class.members[s.party[0]].enhance.weapon == 4, "carry old equipment progression")
	check(s.formations.field[s.party[0]] == [1, 2] and s.forge.inscriptions[0].owner == s.party_b[0], "preserve assignments")
	for i in s.roster.size():
		check(s.slots[s.roster[i].id].visual == original.slots[original.roster[i].id].visual, "retain recruited portrait")
	var files := DirAccess.get_files_at("user://")
	var backup := ""
	for file: String in files:
		if file.begins_with(path.get_file() + Storage.PROGRESSION_PREFIX): backup = "user://" + file
	check(not backup.is_empty() and Storage.new(backup).read() == original, "recoverable pre-progression save")
	check(storage.latest_reset_backup().is_empty(), "migration does not replace reset history")
	check(storage.write(model.export_state()) == OK, "save migrated model")
	game.load_progress()
	check(model.state.five_class.inventory == s.five_class.inventory and model.state.party == s.party, "idempotent reload")
	var stale := Storage.new(path)
	var changed := model.export_state()
	changed.gold += 1
	check(storage.write(changed) == OK and stale.replace_with_backup(original, s, true) == ERR_BUSY, "respect concurrent saves")
	check(storage.read().gold == 316, "preserve newer session")
	for file: String in [path, path + ".bak", backup]:
		if not file.is_empty() and FileAccess.file_exists(file): DirAccess.remove_absolute(file)


func _trial_income() -> void:
	const Trial := preload("res://tools/expedition_trial.gd")
	var model := Model.new()
	model.state.created_at = 20000 * 86400
	var f: Dictionary = model.state.five_class
	var start := model.export_state()
	check(Trial.advance_extra(model, 0.05, 60, []) == 0 and model.export_state() == start, "normal play rejects trial time")
	model.use_camp_clock = true
	check(Trial.advance_extra(model, 0.05, -1, []) == 0 and model.export_state() == start, "trial rejects invalid speed")
	check(Trial.advance_extra(model, 0.05, 1, []) == 0 and model.export_state() == start, "reset has no backlog")
	for i in 16:
		Trial.advance_extra(model, 0.0625, 3600, [])
		model.tick(0.0625)
	check(model.state.game_seconds == start.game_seconds + 3600 and f.clock.seconds == 3600, "one accelerated second follows the camp and daily clocks")
	check(model.state.gold == 600 and model.state.wood == 120 and model.state.materials.dust == start.materials.dust + 2, "trial before first clear")
	check(model.state.cleared.is_empty() and model.member_by_id("rogue").level == 1, "trial never clears stages")
	model.five_victory(0,1,0,false)
	model.execute("five_gather","iron")
	f.clock.seconds = 36000.0
	f.clock.wins = [72,2]
	model.member_by_id("rogue").level = 20
	f.members.rogue.xp = 0
	model.sync_profiles()
	f.festival_until = int(model.progression_time()) + 90
	var reference := Model.new()
	reference.use_camp_clock = true
	reference.restore_state(model.export_state())
	for i in 3600: reference.tick(1.0)
	for i in 16:
		Trial.advance_extra(model, 0.0625, 3600, [])
		model.tick(0.0625)
	check(model.state.gold == reference.state.gold and model.state.wood == reference.state.wood
		and model.state.materials == reference.state.materials and f.members == reference.state.five_class.members,
		"trial matches 3600 normal steps, including diminished returns, XP and selected material")
	check(f.clock.wins == [72, 2] and f.festival_until == 0, "expire effects without resetting same-day wins")
	check(model.member_by_id("rogue").level == 20 and f.members.rogue.breaks == 0 and f.members.rogue.xp > 0,
		"trial banks experience without buying breakthroughs")
	model.state.game_seconds = Setup.Data.STARTING_DAY_SECONDS + 86399.0
	Trial.advance_extra(model, 0.05, 60, [])
	model.tick(0.05)
	check(f.clock.day == 20001 and f.clock.wins == [0, 0] and is_equal_approx(f.clock.seconds, 2.0), "cross midnight and renew daily limits")
	check(model.state.last_seen == start.last_seen, "simulation cannot move real offline timestamps")
	var provider := Provider.new(model)
	provider.stage_index = 0
	provider.request_start()
	check(Trial.effective_rate(3600, [provider]) == 10, "combat bounds the selected speed")
	var elapsed := float(provider.run.snapshot().elapsed)
	provider.paused = true
	Trial.advance_extra(model, 0.05, 10, [provider])
	check(provider.run.snapshot().elapsed == elapsed, "combat pause still applies")
	provider.paused = false
	Trial.advance_extra(model, 0.05, 10, [provider])
	check(provider.run.snapshot().elapsed > elapsed, "trial advances actual combat")
	provider.run.close()
	var storage := preload("res://scripts/services/save_store.gd").new("user://trial_clock_%d.json" % Time.get_ticks_usec())
	check(storage.write(model.export_state()) == OK, "accelerated state passes production save validation")
	var saved := storage.read()
	check(saved.has("five_class") and saved.five_class.members.rogue.xp == f.members.rogue.xp
		and absf(saved.game_seconds - model.state.game_seconds) < 0.000001, "trial calendar and XP survive reload")
	DirAccess.remove_absolute(storage.path)


func _progression_skills() -> void:
	# Durable targets let the real clock run past the energy and cooldown gates.
	for role: String in Setup.Five.book.roles:
		var state := Setup.Five.fresh()
		var party: Array = Setup.Five.book.roles[role].ids.duplicate()
		var roster := []
		for id: String in party:
			var member := Setup.Five.member(id, 85)
			var dev := Setup.Five.development(85)
			dev.tech = 5
			dev.ult = 5
			dev.paths = [1,2]
			state.five_class.members[id] = dev
			dev.items.trinket = Setup.Five.new_item(state.five_class,"trinket",0,2,role)
			member.five = Setup.Five.profile(member, state.five_class)
			roster.append(member)
		var cells := Expedition.resolve_placements(Expedition.map_of(0),party,roster,state.slots)
		var setup := Setup.build(0,party,roster,7,cells,state.slots,{})
		for enemy: Dictionary in setup.waves[0].enemies:
			enemy.stats.hp = 1000000.0
			enemy.stats.damage = 1.0
		var sim := Sim.new()
		check(sim.start_wave(setup,0).is_empty() and sim.class_combat != null, "v2 roster " + role)
		if sim.class_combat == null: continue
		for i in party.size():
			var key := "p%d" % i
			var actor: Dictionary = sim.class_combat.actors[key]
			check(actor.energy == Setup.Five.book.roles[role].energy[0] + 9, "trinket energy " + party[i])
			actor.energy = 100.0
			var unit: Dictionary = sim._units_by_id[key]
			unit.hp *= 0.35
		for tick in 900:
			if sim.get_status() != "running": break
			sim.step()
		for i in party.size():
			var key := "p%d" % i
			var actor: Dictionary = sim.class_combat.actors[key]
			check(actor.swings > 0 and actor.skill_at > 600, "basic and tech " + party[i])
			check(actor.energy < 100 or actor.full_at > 0, "ultimate used or waiting for condition " + party[i])
			check(sim.class_combat.profiles[key].id == party[i] and sim.class_combat.passive(sim._units_by_id[key]), "passive " + party[i])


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
	var healed := 0.0
	var damage := 0.0
	var deaths := 0
	var feedback := false
	while provider.run.active() and Time.get_ticks_msec() < deadline:
		provider.tick(1.0 / 30.0)
		var snap := provider.run.snapshot()
		feedback = feedback or not snap.hits.is_empty()
		OS.delay_usec(1500)
	var final := provider.run.snapshot()
	for stats: Dictionary in final.unit_stats.values():
		healed += stats.healing
		damage += stats.damage_dealt
		deaths += stats.deaths
	print("Fresh ", [final.result, final.elapsed, healed, damage, deaths])
	check(provider.run.finished() and damage > 0 and feedback, "fresh party resolves with combat feedback")
	check(healed > 0 and provider.run.drain_revives().is_empty(), "priest heals without legacy revive")
	provider.run.close()
