extends SceneTree

const Battle := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Examples := preload("res://scripts/battle_art/board_art_examples.gd")
const Expedition := preload("res://scripts/models/expedition/expedition.gd")
const Names := preload("res://scripts/models/roster/character_names.gd")
const Art := preload("res://scripts/battle_art/projectile_art.gd")

var failures := 0
var clips := 0
var heard: Array[String] = []
var battle := Battle.new()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func combat_units() -> Dictionary:
	var units := {}
	for id: String in Names.records:
		var job: String = Names.records[id].get("job", "")
		var kind := Expedition.StatMapper.battle_class(job, id)
		if not job.is_empty():
			units[id] = attack_kind(kind)
	for stage in Expedition.total_stages():
		var map := Expedition.map_of(stage)
		for wave in Expedition.template_of(stage).waves:
			for enemy in wave.enemies:
				var kind := Expedition.enemy_class_id(stage, enemy)
				var id := Expedition.enemy_visual(stage, enemy.class_id, enemy.get("boss", false))
				var cell := Vector2i(int(enemy.cell[0]), int(enemy.cell[1]))
				var fixed := Expedition.terrain_at(map, cell) == "F"
				check(not fixed or Expedition.is_ranged_class(kind), id + " legal enemy platform")
				units[id] = attack_kind(kind)
	return units

func attack_kind(class_id: String) -> String:
	match class_id:
		"archer": return "arrow"
		"mage": return "fireball"
	return "melee"

func run() -> void:
	root.size = Vector2i(1120, 700)
	root.content_scale_size = root.size
	root.add_child(battle)
	battle.size = root.size
	battle.sfx_requested.connect(func(kind: String, _db: float, _side: int): heard.append(kind))
	check_live_shots()
	check_melee_contact_recipes()
	var units := combat_units()
	check(units.size() == Names.records.size() and Art.BasicAttacks.data.size() == units.size(), "complete expedition combat roster")
	check_official_bindings(units)
	var ranged := 0
	for id: String in units:
		check(Art.Catalog.data.has(id) == (units[id] != "melee"), id + " art matches attack kind")
		if units[id] == "melee":
			check(Battle.VfxCanvas.MeleeArt.data.has(id), id + " has a melee contact recipe")
			inspect_contact(id)
			continue
		ranged += 1
		await inspect_role(id, units[id])
	print("PROJECTILE_ART_RESULT roles=%d ranged=%d actions=%d failures=%d" % [units.size(), ranged, clips, failures])
	battle.clear()
	battle.queue_free()
	await process_frame
	quit(1 if failures else 0)

func check_melee_contact_recipes() -> void:
	var source := {"id":"source","visual":"Humans/Knight/Guardian","position":Vector2(3,3),
		"team":"red","hp":100,"max_hp":100,"release_index":2,"phase":"backswing","target_id":"target"}
	var target := {"id":"target","visual":"Humans/Knight/Bulwark","position":Vector2(3.74,3),
		"team":"blue","hp":80,"max_hp":100}
	var hits: Array[Dictionary] = []
	for index in [1, 2]:
		hits.append({"serial":index,"kind":"melee","source_id":"source","source_visual":source.visual,
			"target_id":"target","position":target.position,"release_index":index,"life":.24,"incoming":Vector2.RIGHT})
	battle.set_snapshot({"map":Examples.expedition_map("pass").map,"units":[source,target],"phase":"combat",
		"swings":{"source":2},"hits":hits,"projectiles":[]})
	check(battle._hit_marks.get(1, {}).get("melee_effect") == "thrust"
		and battle._hit_marks.get(2, {}).get("melee_effect") == "sweep", "batched melee contacts keep separate release poses")
	battle.clear()

func _test_roster() -> Array:
	# Explicitly recruit the slots used by the art fixtures. The starter save only owns three.
	var roster: Array = Expedition.Data.starting_state().roster
	for job in ["mage", "rogue", "warden"]:
		roster.append({"id": job, "archetype": job, "level": 1, "gear": 0, "spec": ""})
	return roster


func check_official_bindings(kinds: Dictionary) -> void:
	var expedition := Expedition.new()
	var roster := _test_roster()
	for id: String in Names.records:
		var job: String = Names.records[id].get("job", "")
		if job.is_empty():
			continue
		var slots := {job: {"visual": id, "archetype": job}}
		check(expedition.begin(0, [job], roster, 7, {}, slots).is_empty(), id + " can start official battle")
		for unit in expedition.snapshot().units:
			if unit.team == "red":
				check(unit.visual == id and attack_kind(unit.class_id) == kinds[id], id + " live player attack kind")
	for stage in Expedition.total_stages():
		check(expedition.begin(stage, ["knight"], roster, 7).is_empty(), "stage %d starts" % (stage + 1))
		expedition.close()
		for wave in Expedition.wave_count(stage):
			if wave > 0 and Expedition.CoreSwitch.enabled():
				# Start the actual v2 wave, not the legacy simulator under a stale playback frame.
				var sim := preload("res://scripts/battle_core/pve_v2/v2_sim.gd").new()
				var errors := sim.start_wave(expedition._setup, wave)
				check(errors.is_empty(), "stage %d wave %d starts" % [stage + 1, wave + 1])
				if not errors.is_empty():
					continue
				expedition._frame = sim.playback_snapshot()
				expedition._frame["wave_index"] = wave + 1
				expedition._frame["wave_active_time"] = 0.0
				expedition._frame["fade"] = 0.0
				expedition._frame["reason"] = ""
				expedition._install_wave()
			elif wave > 0:
				check(expedition._start_wave(wave, 7).is_empty(), "stage %d wave %d starts" % [stage + 1, wave + 1])
			for unit in expedition.snapshot().units:
				if unit.team == "blue":
					check(attack_kind(unit.class_id) == kinds.get(unit.visual), unit.visual + " live enemy attack kind")

func inspect_contact(id: String) -> void:
	battle.clear()
	var unit := {"id":"source","visual":id,"position":Vector2(3,3),"team":"red","hp":100,"max_hp":100,"target_id":"target"}
	var target := {"id":"target","visual":"Humans/Knight/Bulwark","position":Vector2(3.74,3),"team":"blue","hp":80,"max_hp":100}
	var state := {"map":Examples.expedition_map("pass").map,"units":[unit,target],"swings":{},"hits":[],"projectiles":[]}
	var actions: Dictionary = Art.BasicAttacks.data[id]
	var index := 0
	for action: String in actions:
		index += 1
		clips += 1
		unit.release_index = index - 1
		unit.phase = "windup"
		unit.windup_progress = 0.75
		battle.set_snapshot(state)
		var sprite: AnimatedSprite2D = battle._sprites.source
		var frame: int = actions[action]
		check(sprite.sprite_frames.has_animation(action) and frame < sprite.sprite_frames.get_frame_count(action), id + " valid contact frame")
		check(sprite.animation == StringName(action) and sprite.frame < frame and not sprite.is_playing(), id + " lead-in pose")
		unit.erase("windup_progress")
		unit.release_index = index
		unit.phase = "backswing"
		state.swings.source = index
		battle.set_snapshot(state)
		check(sprite.animation == StringName(action) and sprite.frame == frame and sprite.is_playing(), id + " exact contact pose")

func check_live_shots() -> void:
	var expedition := Expedition.new()
	var roster := _test_roster()
	var slots := {"cleric": {"visual": "Humans/Knight/Paladin"}}
	check(expedition.begin(0, ["cleric", "ranger", "mage"], roster, 7, {}, slots).is_empty(), "seeded expedition starts")
	var launches := {}
	var kinds := {}
	var paladin_prepared := false
	var paladin_hit := false
	for tick in 900:
		var misses := expedition.underflows()
		expedition.tick(1.0/60.0)
		if expedition.underflows() > misses:
			OS.delay_msec(2)
		var snapshot := expedition.snapshot()
		for unit in snapshot.units:
			if unit.id == "p0" and unit.has("windup_progress"):
				paladin_prepared = true
		for shot: Dictionary in snapshot.projectiles:
			var key := [snapshot.wave, shot.source_id, shot.get("release_index", 0)]
			check(int(key[2]) > 0 and not String(shot.get("source_visual", "")).is_empty(), "live shot exposes its release identity")
			check(shot.source_id != "p0", "paladin never launches a projectile")
			launches[key] = [shot.source_visual, shot.id]
		for hit: Dictionary in snapshot.hits:
			if hit.kind == "melee":
				if hit.source_id == "p0":
					paladin_hit = true
					check(paladin_prepared and snapshot.swings.has("p0"), "paladin damage follows the windup")
					check(hit.get("release_index", 0) > 0 and hit.get("source_visual") == "Humans/Knight/Paladin",
						"live melee contact carries its release identity")
				continue
			var key := [snapshot.wave, hit.source_id, hit.get("release_index", 0)]
			if launches.has(key):
				check([hit.get("source_visual"), hit.get("projectile_id")] == launches[key],
					"impact retains the launching visual and projectile ID")
				kinds[hit.kind] = true
		if kinds.size() == 2 and paladin_hit:
			break
	expedition.close()
	check(kinds.has("arrow") and kinds.has("fireball"), "both ranged mechanics carry release identity to impact")
	check(paladin_hit, "paladin reaches a target and deals contact damage")

func inspect_role(id: String, kind: String) -> void:
	battle.clear()
	var unit := {"id":"source","visual":id,"position":Vector2(3,3),"team":"red","hp":100,"max_hp":100,"target_id":"target"}
	var target := {"id":"target","visual":"Humans/Knight/Bulwark","position":Vector2(6,3),"team":"blue","hp":80,"max_hp":100}
	var state := {"map":Examples.expedition_map("pass").map, "units":[unit,target], "swings":{}, "hits":[], "projectiles":[]}
	battle.set_snapshot(state)
	var record: Dictionary = Art.Catalog.data[id]
	var seen := {}
	for index in range(1, 12):
		var action: StringName = battle._projectile_art.attack(id, index)
		if seen.has(action):
			break
		seen[action] = true
		clips += 1
		var contact := Art.contact_frame(id, action)
		var frames: SpriteFrames = battle._sprites.source.sprite_frames
		check(frames.has_animation(action) and contact > 0 and contact < frames.get_frame_count(action), id + " valid release frame")
		var shot := {"id":"proj_1","source_id":"source","source_visual":id,"release_index":index,
			"target_id":"target","kind":kind,"team":"red","position":Vector2(4.6,3),
			"launch_position":unit.position,"destination":target.position}
		var hit := shot.duplicate()
		hit.merge({"position":target.position,"serial":index,"life":.2,"duration":.3,"incoming":Vector2.RIGHT,
			"aoe_radius":1.0,"recipients":["target"]}, true)
		unit.release_index = index
		state.swings.source = index
		state.projectiles = [shot]
		state.hits = [hit]
		heard.clear()
		battle.set_snapshot(state)
		var art: Dictionary = battle._projectile_art.resolve(battle, shot)
		var spec: Dictionary = record.get("actions", {}).get(String(action), record)
		check(battle._sprites.source.animation == action, id + " release animation")
		check(battle._sprites.source.frame == contact, id + " exact launch pose")
		check(art.style == spec.style and art == battle._hit_marks[index].art, id + " matching flight and impact")
		check(art.trail == spec.trail and art.pigment == Color(spec.pigment) and is_equal_approx(art.accent, spec.accent),
			id + " resolves the release-specific trail and breakup")
		for phase in ["launch", "flight", "impact"]:
			if spec.has(phase):
				check(art.has(phase) and art[phase].bounds.has_area(), id + " visible " + phase + " " + spec[phase])
		check(heard.count(art.sound) == 1, id + " impact cue")
		if art.sound.begins_with("actor:"):
			var material: String = art.sound.get_slice(":", 2).trim_prefix("impact_")
			check(Art.Foley.TIMBRES.has(material), id + " procedural contact material")
		heard.clear()
		battle.set_snapshot(state)
		check(heard.is_empty(), id + " repeated snapshot is silent")
		var capture := OS.get_environment("DUELIST_PROJECTILE_CAPTURE")
		if not capture.is_empty():
			await RenderingServer.frame_post_draw
			var shot_image := root.get_texture().get_image()
			var area: Rect2 = battle._board_rect()
			var cell: Vector2 = battle._cell_size()
			var region := Rect2i(area.position + Vector2(2.35,1.5)*cell, Vector2(4.65,2.65)*cell)
			var name := id.get_file() if index == 1 else "%s-%s" % [id.get_file(), action]
			shot_image.get_region(region).save_png(capture.path_join(name + ".png"))
		if index > 1:
			shot.release_index = 1
			check(battle._projectile_art.resolve(battle,shot).style == record.style, id + " earlier shot keeps release style")
	for key in record.get("actions", {}):
		check(seen.has(StringName(key)), id + " reachable action " + key)
