extends SceneTree

const Battle := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Examples := preload("res://scripts/battle_art/board_art_examples.gd")
const Vfx := Battle.VfxCanvas
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error("FAIL: " + label)

func _test_strip_mask() -> void:
	var image := Image.create_empty(16, 8, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 8, 8), Color.WHITE)
	var strip := ImageTexture.create_from_image(image)
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = SpriteFrames.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/battle/shaders/actor.gdshader")
	mat.set_shader_parameter("source_density", 1.0)
	actor.material = mat
	for i in 2:
		var frame := AtlasTexture.new()
		frame.atlas = strip
		frame.region = Rect2(i * 8, 0, 8, 8)
		actor.sprite_frames.add_frame(&"default", frame)
	var shape := preload("res://scripts/battle_art/impact_silhouette.gd").new()
	var edge := shape.edge(actor, Vector2.ZERO, Vector2.RIGHT, 7.0)
	actor.frame = 1
	var empty := shape.edge(actor, Vector2.ZERO, Vector2.RIGHT, 7.0)
	check(edge.x == -4.0 and empty.x == -7.0 and shape.masks.size() == 1,
		"animation frames share one bitmap without sampling adjacent silhouettes")
	actor.free()


func run() -> void:
	_test_strip_mask()
	var battle := Battle.new()
	root.add_child(battle)
	battle.size = Vector2(1120,700)
	battle.set_snapshot({"phase":"deploy", "map":{}})
	check(battle._impact_surfaces.is_empty(), "a snapshot without a board skips surface sampling")
	var target := {"id":"a","visual":"Humans/Knight/Bulwark","hp":80,"max_hp":100,"team":"red","position":Vector2(3,3)}
	var source := {"id":"b","visual":"Monsters/Undead/Lich","hp":100,"team":"blue","position":Vector2(5,3)}
	var hit := {"serial":1,"kind":"melee","source_id":"b","target_id":"a","position":target.position,"life":.19,"incoming":Vector2.LEFT}
	var map: Dictionary = Examples.expedition_map("pass").map
	var state := {"wave":1,"map":map,"units":[target,source],"hits":[hit]}
	battle.set_snapshot(state)
	check(battle._combat_depth and battle._effects.materials.ground.get_shader_parameter("combat_depth"), "combat activates ground and actor separation")
	check(battle._foreground.get_index() > battle._actors.get_index() and battle._foreground.get_index() < battle._overlay.get_index(), "foreground sits between actors and combat labels")
	var foot: Vector2 = battle._sprites.a.position
	var height: float = battle._head_height("a")
	var cover := Rect2(foot - Vector2(3.0, height*.55),Vector2(6.0,5.0))
	check(Vfx._foreground_opacity(battle,cover,foot.y+4.0) < .25, "foreground yields to a body above its feet")
	battle._shake_offset = Vector2(2,-3)
	battle._apply_world_shake()
	check(battle._effects.position == battle._actors.position and battle._foreground.position == battle._overlay.position and battle._actors.position == battle._overlay.position, "board and action layers share world shake")
	battle._shake_offset = Vector2.ZERO
	battle._apply_world_shake()
	check(battle._impact_particles.size() == 1 and battle._impact_particles.front().count == 3, "light hit emits three sparks")
	check(battle._impact_particles.front().world == battle._hit_marks[1].contact, "spark and flash share contact")
	check(not battle._hitstop_active and is_zero_approx(battle._shake_amp), "light hit leaves camera stable")
	hit.life = .22
	battle.set_snapshot(state)
	check(battle._impact_particles.size() == 1, "same serial deduplicates even with increased life")
	var blast := {"serial":2,"kind":"fireball","source_id":"b","position":Vector2(4,3),"life":.4,"aoe_radius":1.1,"recipients":["a","b"],"heavy":true}
	state.hits = [blast]
	battle.set_snapshot(state)
	check(battle._impact_particles.size() == 2 and battle._impact_particles.back().count == 6, "one heavy burst for a multi-target blast")
	check(battle._hitstop_active and is_equal_approx(battle._impact_camera_cooldown,.18), "heavy hit cues the camera")
	check(battle._impact_particles.back().shape == "shard" and not battle._ground_impacts.back().ash, "frost lands with shards and no burn")
	blast = blast.duplicate()
	blast.serial = 3
	state.hits = [blast]
	battle.set_snapshot(state)
	check(battle._impact_particles.size() == 3 and battle._impact_camera_cooldown == .18, "cooldown permits local feedback")
	state.paused = true
	battle.set_snapshot(state)
	battle._process(.1)
	check(battle._impact_particles.back().age == 0.0 and battle._sprites.a.speed_scale == 0.0, "pause freezes particles and sprites")
	state.paused = false
	state.hits = []
	battle.set_snapshot(state)
	battle._process(.08)

	for surface in ["dust","wet","snow"]:
		battle._step_surface = surface
		var step_foot: Vector2 = battle._sprites.a.position
		Vfx.spawn_step(battle, surface, step_foot, Vector2.UP)
		var puff: Dictionary = battle._step_dust.back()
		check(puff.surface == surface and puff.color == Vfx.STEP_COLORS[surface], "surface appearance " + surface)
		check(puff.direction == Vector2.DOWN and (puff.world * battle._cell_size() + battle._board_rect().position).is_equal_approx(step_foot), "world space foot and travel direction")
	for i in 38:
		Vfx.spawn_step(battle, str(i), battle._sprites.a.position, Vector2.RIGHT)
	for i in 25:
		Vfx.spawn_impact(battle, blast, Vector2.ONE, Vector2.RIGHT, Color.WHITE)
	var groups := 0
	var particles := 0
	for queue: Array in [battle._step_dust,battle._impact_particles,battle._death_bursts]:
		groups += queue.size()
		for item in queue:
			particles += int(item.count)
	check(groups <= 24 and particles <= 96 and battle._step_dust.is_empty(), "heavy particles evict dust and respect both caps")
	battle.pan_by(Vector2(15,3))
	var manual_view: Vector2 = battle.view_pan
	state.wave = 2
	battle.set_snapshot(state)
	check(battle.view_pan.is_equal_approx(manual_view), "new wave preserves manual framing")
	check(battle._impact_particles.is_empty() and battle._step_dust.is_empty(), "wave replacement clears particles")
	source.hp = 0
	state.finished = true
	battle.set_snapshot(state)
	check(not battle._combat_depth, "settlement releases combat lighting")
	check(battle._finisher_rings.size() == 1 and not battle._hitstop_active, "final kill adds one ring and leaves death animation running")
	battle.set_motion_enabled(false)
	check(battle._death_bursts.is_empty() and battle._finisher_rings.is_empty() and is_zero_approx(battle._shake_amp), "reduced motion clears decoration immediately")
	battle.set_motion_enabled(true)
	battle.hide()
	Vfx.spawn_impact(battle, blast, Vector2.ONE, Vector2.RIGHT, Color.WHITE)
	check(battle._impact_particles.is_empty() and not battle.is_processing(), "hidden view stays quiet")
	battle.clear()
	battle.show()
	battle.camera_enabled = false
	_check_dynamic_lighting(battle, map)
	battle.clear()
	_check_impact_layers(battle, map)
	battle.clear()
	battle.queue_free()
	await process_frame
	print("BATTLE_EFFECTS_RESULT failures=",failures)
	quit(int(failures > 0))

# Freeze tracking for screen-space comparisons. Running combat commits lights and
# sprite uniforms on the presentation frame following snapshot submission.
func _submit_frame(battle: Battle, state: Dictionary) -> void:
	battle.set_snapshot(state)
	battle._process(0.0)


func _check_dynamic_lighting(battle: Battle, map: Dictionary) -> void:
	var caster := {"id":"caster","visual":"Monsters/Inferno/FireImp","hp":100,"max_hp":100,
		"team":"red","position":Vector2(3,3),"target_id":"victim","phase":"windup","windup_progress":.72}
	var victim := {"id":"victim","visual":"Humans/Knight/Bulwark","hp":80,"max_hp":100,
		"team":"blue","position":Vector2(5,3)}
	var nearby := {"id":"nearby","visual":"Humans/Knight/Guardian","hp":100,"max_hp":100,
		"team":"red","position":Vector2(5.38,3.26)}
	var state := {"wave":1,"map":map,"units":[caster,victim,nearby],"hits":[],"projectiles":[]}
	_submit_frame(battle, state)
	var lights := battle._combat_light
	check(lights.lights.size() == 1 and lights.lights[0].priority == 0, "held pose illuminates the stage before release")
	var held: Vector2 = lights.lights[0].point
	caster.phase = "backswing"
	caster.erase("windup_progress")
	caster.release_index = 1
	state.swings = {"caster":1}
	var projectile := {"id":"one","source_id":"caster","source_visual":caster.visual,
		"release_index":1,"team":"red","kind":"arrow","target_id":"victim",
		"position":Vector2(3.4,3),"launch_position":caster.position,"destination":victim.position}
	state.projectiles = [projectile]
	_submit_frame(battle, state)
	check(lights.lights.size() == 1 and lights.lights[0].priority == 1
		and lights.lights[0].point.distance_to(held) < .01, "flight begins at the same anchor as the held light")
	var ground: ShaderMaterial = battle._effects.materials.ground
	var sent_start: Vector4 = ground.get_shader_parameter("combat_light_positions")[0]
	battle._process(.022)
	var flight: Vector2 = lights.lights[0].point
	var sent_end: Vector4 = ground.get_shader_parameter("combat_light_positions")[0]
	check(sent_end.x > sent_start.x and is_equal_approx(sent_end.x, flight.x),
		"the terrain uniform follows the projectile even when emitter count stays fixed")
	_submit_frame(battle, state)
	check(lights.lights[0].point.is_equal_approx(flight) and flight.x > held.x,
		"repeated snapshots preserve the interpolation clock")
	state.projectiles = []
	var blast := {"serial":100,"kind":"fireball","source_id":"caster","source_visual":caster.visual,
		"release_index":1,"position":Vector2(4.8,3),"life":.50,"duration":.50,"aoe_radius":1.1,
		"recipients":["victim"],"heavy":true,"heavy_recipients":["victim"]}
	state.hits = [blast]
	_submit_frame(battle, state)
	var bystander: ShaderMaterial = battle._sprites.nearby.material
	check(lights.lights.size() == 1 and lights.lights[0].priority == 2 and lights.lights[0].point == blast.position,
		"flight hands off to one burst at the recorded impact")
	check(bystander.get_shader_parameter("combat_color_0").length() > .01 and not battle._reactions.has("nearby"),
		"bystander receives only light")
	check(battle._reactions.victim.heavy and battle._reactions.victim.direction.x > 0.0,
		"only the damaged actor recoils outward at the recorded intensity")
	state.paused = true
	_submit_frame(battle, state)
	var age: float = lights.bursts[100].age
	battle._process(.1)
	check(is_equal_approx(lights.bursts[100].age, age), "pause freezes the glow envelope")
	state.paused = false
	for serial in range(101, 110):
		var other := blast.duplicate()
		other.serial = serial
		state.hits.append(other)
	_submit_frame(battle, state)
	check(lights.lights.size() == 6 and battle._effects.materials.ground.get_shader_parameter("combat_light_count") == 6
		and battle._effects.materials.water.get_shader_parameter("combat_light_count") == 6, "ground and water share the capped emitter set")
	battle.set_motion_enabled(false)
	check(lights.lights.size() == 6 and battle._reactions.is_empty() and not battle._hitstop_active,
		"reduced motion keeps low light and removes recoil and hitstop")
	state.wave = 2
	state.hits = []
	_submit_frame(battle, state)
	check(lights.lights.is_empty() and lights.bursts.is_empty(), "wave transition drops bursts")
	battle.hide()
	check(not battle.is_processing() and battle._effects.materials.ground.get_shader_parameter("combat_light_count") == 0,
		"hidden view clears lighting and stops advancing it")
	state.hits = [blast]
	blast.serial = 900
	_submit_frame(battle, state)
	battle.show()
	_submit_frame(battle, state)
	check(battle._combat_light.bursts.is_empty() and battle._ground_impacts.is_empty()
		and battle._hit_marks[900].age >= blast.duration, "snapshots received while hidden never replay a burst")


func _check_impact_layers(battle: Battle, map: Dictionary) -> void:
	battle.set_motion_enabled(true)
	var source := {"id":"fist","visual":"Humans/Monk/IronFist","team":"red","hp":100,"position":Vector2(3,3)}
	var target := {"id":"target","visual":"Humans/Knight/Bulwark","team":"blue","hp":100,"max_hp":100,"position":Vector2(3.8,3)}
	var state := {"wave":1,"map":map,"units":[source,target],"hits":[],"swings":{},"playback_speed":2.0}
	_submit_frame(battle, state)
	var strike := {"serial":901,"kind":"melee","source_id":"fist","source_visual":source.visual,"release_index":1,
		"target_id":"target","position":target.position,"life":.26,"incoming":Vector2.RIGHT,"heavy":true,"weight":1.3}
	var stronger := strike.duplicate()
	stronger.merge({"serial":902,"weight":1.9,"incoming":Vector2.DOWN}, true)
	var popup := {"serial":1,"amount":40,"target_id":"target","position":target.position}
	state.hits = [stronger, strike]
	state.damage_popups = [popup]
	state.swings.fist = 1
	source.release_index = 1
	target.hp = 60
	_submit_frame(battle, state)
	check(battle._shake_direction == Vector2.DOWN and is_equal_approx(battle._hitstop_remaining,.009),
		"strongest contact determines the directional pulse and double speed shortens the pause")
	check(battle._health_trails.target.current == .6 and battle._popups.front().age < 0.0,
		"health changes on contact and the damage label follows")
	var actor: AnimatedSprite2D = battle._sprites.target
	var pose: Vector3 = actor.material.get_shader_parameter("reaction_pose")
	var foot: Vector2 = actor.position
	battle._process(.042)
	var follow_through: Vector3 = actor.material.get_shader_parameter("reaction_pose")
	check(follow_through.x > pose.x and follow_through.z < pose.z
		and actor.position == foot, "heavy fist compresses first and recoils around the same foot")
	var surfaces := Vfx.impact_surfaces({"visual_wet":{Vector2i(0,0):true}, "floor":[],
		"bridges":[{"cells":[Vector2i(1,0)],"style":"","horizontal":false}], "ferry":{"banks":[]}})
	battle._impact_surfaces = surfaces
	Vfx.spawn_ground_impact(battle, Vector2(.4,.5), Vector2.RIGHT, .3, true)
	Vfx.spawn_ground_impact(battle, Vector2(1.4,.5), Vector2.RIGHT, .3, false)
	var marks: Array = battle._ground_impacts
	check(marks[-2].surface == "water" and not marks[-2].ash and marks[-1].surface == "wood_vertical",
		"water suppresses scorch and wooden debris follows the bridge grain")
	battle.set_motion_enabled(false)
	check(marks.is_empty(), "reduced motion clears ground residues")
