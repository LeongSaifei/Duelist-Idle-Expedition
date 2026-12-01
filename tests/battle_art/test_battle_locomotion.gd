extends SceneTree

const Battle = preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Examples = preload("res://scripts/battle_art/board_art_examples.gd")

var battle := Battle.new()
var fighter := {"id": "sword", "team": "red", "visual": "Humans/Samurai/Berserker",
	"position": Vector2(5, 5), "hp": 100, "max_hp": 100, "phase": "moving", "target_id": "target"}
var target := {"id": "target", "team": "blue", "visual": "Humans/Knight/Guardian",
	"position": Vector2(7, 5), "hp": 100, "max_hp": 100, "phase": "idle"}
var state := {"units": [fighter, target], "hits": [], "swings": {}}
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func move(by: Vector2) -> void:
	fighter.position += by
	battle.set_snapshot(state)
	battle._process(0.1)

func run() -> void:
	root.add_child(battle)
	battle.size = Vector2(1120, 700)
	state.map = Examples.expedition_map("pass").map
	battle.set_snapshot(state)
	var sprite: AnimatedSprite2D = battle._sprites.sword
	move(Vector2(-0.3, -0.3))
	check(sprite.flip_h and sprite.animation == &"run", "diagonal running faces travel despite opposite target")
	battle._step_dust.clear()
	move(Vector2(0.02, -0.4))
	check(sprite.flip_h and sprite.animation == &"idle" and battle._step_dust.is_empty(), "short vertical travel holds facing with quiet idle")
	move(Vector2(0.09, -0.3))
	check(sprite.animation == &"idle" and sprite.flip_h, "borderline drift stays vertical")
	move(Vector2(0, -0.4))
	check(sprite.animation == &"run" and sprite.frame == 0 and not sprite.is_playing(), "one cell enters the first authored support pose")
	var dust := battle._step_dust.size()
	for tick in 4:
		battle.set_snapshot(state)
	check(dust > 0 and battle._step_dust.size() == dust and sprite.frame == 0, "repeated snapshots preserve landing and stride")
	move(Vector2(0, -0.56))
	check(sprite.frame == 4, "accelerated travel advances to the other support pose")
	move(Vector2(0, 0.25))
	check(sprite.animation == &"idle", "vertical reversal starts a fresh short shift")
	move(Vector2(0.35, 0.4))
	check(sprite.animation == &"run" and sprite.is_playing() and not sprite.flip_h, "diagonal exit restores ordinary looping playback")
	move(Vector2.LEFT * 0.4)
	target.position = fighter.position + Vector2.DOWN
	state.swings.sword = 1
	battle.set_snapshot(state)
	check(sprite.flip_h and not battle._recoil.has("sword"), "vertical attack preserves facing and suppresses sideways lunge")
	target.position = fighter.position + Vector2.RIGHT
	move(Vector2.RIGHT * 0.2)
	check(sprite.flip_h and sprite.animation == &"attack1", "attack holds facing as the target crosses")
	fighter.hp = 0
	battle.set_snapshot(state)
	check(sprite.flip_h and sprite.animation == &"death", "death interrupts attack without flipping")
	for index in 40:
		battle._process(0.1)
	check(is_zero_approx(sprite.modulate.a), "the death pose fades after its animation and a brief hold")
	fighter.hp = 100
	move(Vector2.DOWN * 1.1)
	check(sprite.vertical_distance == 0.0, "revival drops old travel")
	move(Vector2.DOWN * 0.7)
	battle.size += Vector2(10, 0)
	battle._sync_sprites()
	check(sprite.vertical_distance == 0.0, "layout change resets travel")
	move(Vector2.DOWN * 2.5)
	check(sprite.vertical_distance == 0.0, "teleport resets travel")
	move(Vector2.UP * 0.6)
	battle._dragging_unit_id = "sword"
	battle._sync_sprites()
	battle._cancel_deploy_drag()
	move(Vector2.UP * 0.2)
	check(sprite.vertical_distance < 0.3, "deployment drag starts a new travel segment")
	state.wave = 2
	battle.set_snapshot(state)
	check(sprite.vertical_distance == 0.0, "wave change resets reused units")
	target.position = fighter.position + Vector2.RIGHT
	state.swings.sword = 2
	battle.set_snapshot(state)
	check(not sprite.flip_h and battle._recoil.sword.x > 0.0, "side attack turns at release and retains forward lunge")
	state.swings = {}

	for sample in [
		["Humans/Warlock/Evoker", &"walk"], ["Humans/Alchemist/Bapper", &"idle"],
		["Monsters/Clockwork/ShieldDrone", &"fly"], ["Monsters/Void/VoidLarva", &"crawl"],
		["Humans/Knight/Guardian", &"run"]
	]:
		fighter.visual = sample[0]
		battle.set_snapshot(state)
		battle.set_motion_enabled(false)
		move(Vector2.UP * 0.6)
		move(Vector2.UP * 0.6)
		sprite = battle._sprites.sword
		check(sprite.animation == sample[1] and battle._step_dust.is_empty(), "reduced motion and correct gait for " + fighter.visual)
		fighter.phase = "idle"
		battle.set_snapshot(state)
		check(sprite.animation == &"idle" and sprite.vertical_distance == 0.0, "stop clears travel for " + fighter.visual)
		fighter.phase = "moving"
	battle._water_cells = {Vector2i(4, 3): true}
	check(battle._grounded_position(Vector2(3.96, 3.4), Vector2.ZERO).is_equal_approx(Vector2(3.8, 3.4)),
		"ground contact stays inside the shoreline")
	check(battle._grounded_position(Vector2(4.2, 3.4), Vector2(5.2, 3.4)) == Vector2(5.2, 3.4),
		"interpolation over a wet corner falls back to the destination")
	for visual in Battle.UnitCanvas.Specs.SHORT_STEPS:
		var frames: SpriteFrames = battle._library.frames(visual)
		var action := &"run" if frames.has_animation(&"run") else &"run_fast"
		var count := frames.get_frame_count(action)
		for index in Battle.UnitCanvas.Specs.SHORT_STEPS[visual]:
			check(index >= 0 and index < count, "support frame exists for " + visual)
	battle.clear()
	battle.queue_free()
	await process_frame
	print("RESULT: %s checks, %s failures" % [checks, failures])
	quit(1 if failures else 0)
