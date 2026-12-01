@tool
extends Control
## High-craft 2x NEAREST pixel portrait renderer for all 14 Camp Neighbors & Village Pets.
## Powered by CampNpcSprites (28x36 humans / 28x26 pets) with natural staggered eye blinking,
## gentle breathing, reaction flourishes, and clean silhouettes for unmet Codex entries.
## Shared by 「町街茶亭暖廊」, 「本阵庭院漫步邻里」 and 「图鉴 · 邻里卷」.

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const NpcSprites = preload("res://scripts/views/camp/neighbors/camp_npc_sprites.gd")

var npc_id := ""
var masked := false
var sleeping := false
var occasion := ""
var motion_enabled := true
var pixel_scale := 2.0
var flip_h := false
var elapsed := 0.0
var _react_timer := 0.0
var _react_hearts := false
var _blink_phase := 0.0
var _sparks: Array[Dictionary] = []
var _spec: Dictionary = {}


func set_sleeping(is_asleep: bool) -> void:
	if sleeping != is_asleep:
		sleeping = is_asleep
		queue_redraw()


func set_occasion(occ: String) -> void:
	if occasion != occ:
		occasion = occ
		queue_redraw()


func _ready() -> void:
	MotionGuard.bind(self, _sync_process, false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


func configure(id: String, is_masked := false, scale_override := -1.0) -> void:
	npc_id = id
	masked = is_masked
	if scale_override > 0.0:
		pixel_scale = scale_override
	_spec = CampNpcs.npc_of(id)
	_blink_phase = float(absi(id.hash()) % 37) * 0.13
	_sync_process()
	queue_redraw()


func set_facing(facing_dir: int) -> void:
	var next_flip := facing_dir < 0
	if flip_h != next_flip:
		flip_h = next_flip
		queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_react_timer = 0.0
		_sparks.clear()
	_sync_process()
	queue_redraw()


func trigger_reaction(is_heart := false) -> void:
	if not motion_enabled:
		queue_redraw()
		return
	_react_timer = 1.25
	_react_hearts = is_heart
	_sparks.clear()
	for i in 5:
		var ang := -PI * 0.85 + float(i) * (PI * 0.7 / 4.0)
		_sparks.append({
			"pos": Vector2(cos(ang) * 8.0, -28.0),
			"vel": Vector2(cos(ang) * 26.0, -28.0 - float(i % 2) * 10.0),
			"life": 0.0,
			"max_life": 0.92,
			"heart": is_heart and (i % 2 == 0),
		})
	_sync_process()
	queue_redraw()


func _sync_process() -> void:
	var active := motion_enabled and not masked and (not npc_id.is_empty())
	MotionGuard.sync(self, active)




func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	if _react_timer > 0.0:
		_react_timer = maxf(0.0, _react_timer - dt)
	if not _sparks.is_empty():
		var alive: Array[Dictionary] = []
		for s in _sparks:
			s.life = float(s.life) + dt
			if float(s.life) < float(s.max_life):
				s.pos = Vector2(s.pos) + Vector2(s.vel) * dt
				alive.append(s)
		_sparks = alive
	queue_redraw()


func get_loupe_texture() -> Texture2D:
	if npc_id.is_empty():
		return null
	return NpcSprites.get_texture(npc_id, _current_pose(), masked)


func _current_pose() -> String:
	if masked:
		return "idle_0"
	if _react_timer > 0.01:
		return "react"
	if sleeping:
		return "sleep"
	if not motion_enabled:
		return "idle_0"
	var blink_cycle := fposmod(elapsed + _blink_phase, 4.4)
	if blink_cycle < 0.14:
		return "blink"
	if fposmod(elapsed + _blink_phase * 0.5, 1.8) < 0.9:
		return "idle_0"
	return "idle_1"


func _draw() -> void:
	if _spec.is_empty() or size.x < 8.0 or size.y < 8.0:
		return
	var tex := NpcSprites.get_texture(npc_id, _current_pose(), masked)
	if tex == null:
		return
	var tex_sz := Vector2(tex.get_size())
	var s := pixel_scale
	if s <= 0.0:
		s = maxf(1.0, floorf(minf(size.x / tex_sz.x, size.y / tex_sz.y)))
	var draw_sz := tex_sz * s
	var foot_x := roundf(size.x * 0.5)
	var foot_y := roundf(size.y * 0.88)
	var dst := Rect2(roundf(foot_x - draw_sz.x * 0.5), roundf(foot_y - draw_sz.y + 2.0 * s), draw_sz.x, draw_sz.y)
	if flip_h:
		draw_set_transform(Vector2(foot_x * 2.0, 0.0), 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect(tex, dst, false)
	if flip_h:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Miniature festival headgear ornament when a camp festival is active & NPC is awake!
	if not masked and not sleeping and not occasion.is_empty():
		var is_pet := npc_id.begins_with("pet_")
		var head_y := dst.position.y + (6.0 * s if is_pet else 5.0 * s)
		match occasion:
			"christmas":
				# Cozy red-and-white Santa cap
				draw_rect(Rect2(foot_x - 4.0 * s, head_y - 1.0 * s, 8.0 * s, 1.5 * s), Color("f7f2e6"))
				draw_rect(Rect2(foot_x - 3.0 * s, head_y - 4.0 * s, 6.0 * s, 3.0 * s), Color("c43b2d"))
				draw_rect(Rect2(foot_x - 1.0 * s, head_y - 5.5 * s, 3.0 * s, 2.0 * s), Color("c43b2d"))
				draw_rect(Rect2(foot_x + 2.0 * s, head_y - 5.0 * s, 2.0 * s, 2.0 * s), Color("fffaf0"))
			"halloween":
				# Playful purple witch hat with gold buckle
				draw_rect(Rect2(foot_x - 5.0 * s, head_y - 1.0 * s, 10.0 * s, 1.5 * s), Color("36234a"))
				draw_rect(Rect2(foot_x - 3.0 * s, head_y - 4.5 * s, 6.0 * s, 3.5 * s), Color("4f336e"))
				draw_rect(Rect2(foot_x - 1.5 * s, head_y - 6.5 * s, 3.0 * s, 2.0 * s), Color("4f336e"))
				draw_rect(Rect2(foot_x - 2.5 * s, head_y - 2.0 * s, 5.0 * s, 1.0 * s), Color("f0b84a"))
			"hanami":
				# Pink sakura petal crown
				draw_rect(Rect2(foot_x - 4.0 * s, head_y - 1.5 * s, 8.0 * s, 1.5 * s), Color("f29db2"))
				draw_rect(Rect2(foot_x - 2.5 * s, head_y - 2.5 * s, 2.0 * s, 2.0 * s), Color("ffd4df"))
				draw_rect(Rect2(foot_x + 1.0 * s, head_y - 2.5 * s, 2.0 * s, 2.0 * s), Color("ffd4df"))
			"summer_matsuri":
				# Side-worn white & vermilion kitsune mask
				draw_rect(Rect2(foot_x + 1.0 * s, head_y - 3.0 * s, 4.0 * s, 3.5 * s), Color("faf4e6"))
				draw_rect(Rect2(foot_x + 1.5 * s, head_y - 4.0 * s, 1.0 * s, 1.0 * s), Color("d64538"))
				draw_rect(Rect2(foot_x + 3.5 * s, head_y - 4.0 * s, 1.0 * s, 1.0 * s), Color("d64538"))
				draw_rect(Rect2(foot_x + 2.0 * s, head_y - 1.5 * s, 2.0 * s, 1.0 * s), Color("d64538"))
			"mid_autumn":
				# Golden rabbit ears ornament
				draw_rect(Rect2(foot_x - 2.5 * s, head_y - 5.0 * s, 1.5 * s, 4.0 * s), Color("f7ecd4"))
				draw_rect(Rect2(foot_x + 1.0 * s, head_y - 5.0 * s, 1.5 * s, 4.0 * s), Color("f7ecd4"))
				draw_rect(Rect2(foot_x - 2.0 * s, head_y - 4.0 * s, 0.8 * s, 2.5 * s), Color("f0a0a8"))
				draw_rect(Rect2(foot_x + 1.4 * s, head_y - 4.0 * s, 0.8 * s, 2.5 * s), Color("f0a0a8"))
			"new_year", "new_years_eve", "tanabata", "lantern_night":
				# Festive golden star/ribbon hair ornament
				draw_rect(Rect2(foot_x - 3.5 * s, head_y - 1.5 * s, 7.0 * s, 1.2 * s), Color("d64538"))
				draw_rect(Rect2(foot_x - 1.0 * s, head_y - 2.5 * s, 2.0 * s, 2.0 * s), Color("fae294"))

	# Gentle rising pixel "z / Z" sleep drift when peacefully asleep at night!
	if not masked and sleeping and _react_timer <= 0.01:
		var base_z := Vector2(foot_x + 5.0 * s, dst.position.y + 4.0 * s)
		for i in range(2):
			var ph := fposmod((elapsed * 0.45 if motion_enabled else 0.35) + float(i) * 0.5, 1.0)
			var zx := roundf(base_z.x + sin(ph * 4.0) * 3.0 + float(i) * 4.0)
			var zy := roundf(base_z.y - ph * 14.0)
			var za := sin(ph * PI) * 0.88 if motion_enabled else 0.78
			var zcol := Color(0.84, 0.88, 0.98, za)
			var zs := 3.0 if i == 1 else 2.0
			draw_rect(Rect2(zx, zy, zs * 2.0, 1.5), zcol)
			draw_rect(Rect2(zx + zs * 0.8, zy + 1.5, 1.5, 1.5), zcol)
			draw_rect(Rect2(zx, zy + 3.0, zs * 2.0, 1.5), zcol)

	if not masked:
		for sp in _sparks:
			var frac := float(sp.life) / float(sp.max_life)
			var a := sin(PI * frac) * 0.92
			var pt := Vector2(foot_x, foot_y) + Vector2(sp.pos)
			var col := Color("db5742", a) if bool(sp.heart) else Color("f4d47c", a)
			var sz := maxf(2.0, roundf(s * 1.6))
			draw_rect(Rect2(roundf(pt.x), roundf(pt.y), sz, sz), col)
			if bool(sp.heart):
				draw_rect(Rect2(roundf(pt.x - sz * 0.5), roundf(pt.y - sz * 0.4), sz * 0.6, sz * 0.6), col)
				draw_rect(Rect2(roundf(pt.x + sz * 0.8), roundf(pt.y - sz * 0.4), sz * 0.6, sz * 0.6), col)
