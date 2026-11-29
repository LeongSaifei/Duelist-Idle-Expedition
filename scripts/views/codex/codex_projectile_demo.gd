extends Control
## Plays one preview shot inside the clipped specimen stage.

signal hit_sound(cue: String)

const Art := preload("res://scripts/battle_art/projectile_art.gd")
const PixelActor := preload("res://scripts/views/shared/pixel_actor.gd")
const Library := preload("res://scripts/views/shared/character_library.gd")
const FLIGHT_SECONDS := 0.29
const IMPACT_SECONDS := 0.28
const SPECIAL_SHOTS := {
	"Humans/Assassin/Shinobi": {"shurikenthrow": {"style": "shuriken", "flight": "Shuriken"}},
	"Humans/Knight/Inquisitor": {"silence_cast": {"style": "seal", "impact": "SilenceSeal"}},
	"Monsters/Abyssal/DrownedCaptain": {"ghost_anchor": {"style": "anchor",
		"flight": "GhostAnchor:ghost_anchor_move", "impact": "GhostAnchor:ghost_anchor_impact"}},
	"Monsters/Inferno/PitLord": {"rain_of_fire": {"style": "meteor",
		"flight": "Meteor", "impact": "MeteorImpact"}},
	"Monsters/Inferno/FlameDancer": {"whippull": {"style": "fire_lash", "flight": "FireWhip"}},
}

var _art: Art
var _figure: PixelActor
var _shot: Dictionary = {}
var _release_frame := 0
var _age := -1.0
var _direction := Vector2.RIGHT
var _origin := Vector2.ZERO
var _impact := Vector2.ZERO
var _enabled := false
var _reduced_motion := false


func bind_figure(figure: PixelActor, library: Library) -> void:
	_figure = figure
	_art = Art.new(library)
	figure.actor.frame_changed.connect(_on_figure_frame)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


func play(visual: String, action: StringName) -> void:
	clear_shot()
	var special: Dictionary = SPECIAL_SHOTS.get(visual, {}).get(String(action), {})
	if not special.is_empty():
		_shot = _art.prepare_art(visual, special)
		_release_frame = 2
	elif Art.BasicAttacks.data.get(visual, {}).has(String(action)):
		_shot = _art.art_for_action(visual, action)
		_release_frame = Art.contact_frame(visual, action)
	if not _shot.is_empty():
		_on_figure_frame()


func clear_shot() -> void:
	_shot = {}
	_age = -1.0
	set_process(false)
	queue_redraw()


func set_playback(active: bool, paused: bool, reduced_motion: bool) -> void:
	if not active:
		clear_shot()
	_enabled = active and not paused
	_reduced_motion = reduced_motion
	_on_figure_frame()
	if _enabled and reduced_motion and _age >= 0.0:
		_age = FLIGHT_SECONDS
		queue_redraw()
	set_process(_enabled and not reduced_motion and _age >= 0.0)


func finish_windup() -> void:
	if _enabled and not _shot.is_empty() and _age < 0.0:
		_launch()


func _on_figure_frame() -> void:
	if _enabled and not _shot.is_empty() and _age < 0.0:
		if _reduced_motion or _figure.actor.frame >= _release_frame:
			_launch()


func _launch() -> void:
	var actor := _figure.actor
	_direction = Vector2.LEFT if actor.flip_h else Vector2.RIGHT
	var idle := _figure.library.default_action(_figure.visual_id)
	var bounds := _figure.library.bounds(_figure.visual_id, idle)
	var foot := actor.position
	var lift := bounds.size.y * actor.scale.y
	var start_x := clampf(foot.x + _direction.x * bounds.size.x * actor.scale.x * 0.42, 14.0, size.x - 14.0)
	_origin = Vector2(start_x, clampf(foot.y - lift * 0.53, 24.0, size.y - 22.0))
	var end_y := foot.y - 9.0 if _shot.style == "trap" else _origin.y
	_impact = Vector2(size.x - 8.0 if _direction.x > 0.0 else 8.0, end_y)
	_age = FLIGHT_SECONDS if _reduced_motion else 0.0
	set_process(not _reduced_motion)
	queue_redraw()


func _process(delta: float) -> void:
	var before := _age
	_age += delta
	if before < FLIGHT_SECONDS and _age >= FLIGHT_SECONDS:
		hit_sound.emit(_shot.sound)
	if _age >= FLIGHT_SECONDS + IMPACT_SECONDS:
		clear_shot()
		return
	queue_redraw()


func _draw() -> void:
	if _age < 0.0 or _shot.is_empty():
		return
	if _age < FLIGHT_SECONDS:
		var progress := _age / FLIGHT_SECONDS
		var head := _origin.lerp(_impact, progress)
		if _shot.style in ["bomb", "shell", "trap", "poison", "meteor"]:
			head.y -= 20.0 * sin(PI * progress)
		Art.draw_flight(self, _shot, head, _direction, 49.0, _age, Vector2.ZERO)
		return
	var fade := 1.0 - clampf((_age - FLIGHT_SECONDS) / IMPACT_SECONDS, 0.0, 1.0)
	var tint := Color(_shot.color, fade)
	var ink := Color("#46372b", fade * 0.82)
	var flare := _impact - _direction * 4.0
	draw_circle(flare, 5.0, ink)
	draw_line(flare + Vector2(0, -11), flare + Vector2(0, 11), ink, 2.0)
	for spread in [-1.0, 0.0, 1.0]:
		var spark := flare - _direction * (8.0 + 12.0 * (1.0 - fade)) + Vector2(0.0, spread * 9.0)
		var streak := flare.lerp(spark, 0.25)
		draw_line(streak, spark, ink, 3.0)
		draw_line(streak, spark, tint.lightened(0.28), 1.4)
	Art.draw_impact(self, _shot, flare, 17.0, fade, not _reduced_motion, Vector2.ZERO)
	draw_circle(flare, 2.5, Color("#fff0d0", fade))
