extends RefCounted
## Renders and animates units, health bars, shadows and defeat poses.


const Specs = preload("res://scripts/views/expedition/expedition_battle_specs.gd")
const RED_TINT := Color(1.0, 0.97, 0.91)
const BLUE_TINT := Color(0.91, 0.96, 1.0)
const BAR_ALLY = Specs.BAR_ALLY
const BAR_ENEMY = Specs.BAR_ENEMY
const BAR_MID = Specs.BAR_MID
const BAR_LOW = Specs.BAR_LOW
const BAR_BACK = Specs.BAR_BACK
const ActorShader = preload("res://assets/battle/shaders/actor.gdshader")
const ATTACK_CANDIDATES = Specs.ATTACK_CANDIDATES
const FLASH_LIFE = Specs.FLASH_LIFE
const FIGURE_CELLS = Specs.FIGURE_CELLS
const AUTHORED_BODY_RULER = Specs.AUTHORED_BODY_RULER
const VISUAL_CELLS_DEFAULT = Specs.VISUAL_CELLS_DEFAULT
const BOSS_FRAME = Specs.BOSS_FRAME
const ATTACK_MIN_HOLD = Specs.ATTACK_MIN_HOLD


static func _set_actor_light(host: Control, ambient: Vector3, frost: float, key: Vector3, elevation: float) -> void:
	host._scene_ambient = ambient
	host._frost_edge = frost
	host._actor_key = key
	host._light_elevation = elevation
	for sprite: AnimatedSprite2D in host._sprites.values():
		_light_actor_material(host, sprite.material)


static func _light_actor_material(host: Control, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("scene_ambient", host._scene_ambient)
	mat.set_shader_parameter("frost_edge", host._frost_edge)
	mat.set_shader_parameter("actor_key", host._actor_key)


static func _apply_tint(host: Control) -> void:
	for id in host._sprites:
		var sprite: AnimatedSprite2D=host._sprites[id]
		var tint: Color=host._tints.get(id,Color.WHITE)
		tint.a=clampf(float(host._fade.get(id,1.0)),0.0,1.0)
		if host._motion_enabled and host._fall_occluders.has(id):
			var duration: float = host._fall_occluders[id]
			var soften  := smoothstep(0., .10, host._final_age) * (1. - smoothstep(duration, duration + .32, host._final_age))
			tint.a *= 1.0 - .62 * soften
		sprite.modulate=tint
		if sprite.material is ShaderMaterial:
			var flash  := clampf(float(host._flash.get(id, 0.0)) / FLASH_LIFE, 0.0, 1.0)
			sprite.material.set_shader_parameter("hit_flash", flash if host._motion_enabled else flash * .35)
			var heat  = host._spell_remaining(host._spell_targets[id]) if host._spell_targets.has(id) else 0.0
			sprite.material.set_shader_parameter("ember_rim", heat * (.45 if not host._motion_enabled else 1.0))
			var direction: Vector2 = sprite.get_meta("impact_direction", Vector2.ZERO)
			# Rotate about the planted foot, leaving pathfinding and camera coordinates intact.
			sprite.rotation = direction.x * sin((1.0 - flash) * PI * 1.6) * flash * .24 if host._motion_enabled else 0.0


static func _sync_sprites(host: Control) -> void:
	var board: Rect2 = host._board_rect()
	var previous: Rect2 = host._sprite_board_rect
	# Keep the displayed pose on the board during translation so only unit movement is interpolated.
	var camera_delta := board.position - previous.position if previous.has_area() and previous.size.is_equal_approx(board.size) else Vector2.ZERO
	host._sprite_board_rect = board
	var cell  = host._cell_size()
	var seen  := {}
	for unit in host.snapshot.get("units", []):
		if not unit is Dictionary:
			continue
		var id  := String(unit.get("id", ""))
		if id.is_empty():
			continue
		seen[id] = true
		var sprite: AnimatedSprite2D = host._sprites.get(id)
		if sprite!=null and String(sprite.get_meta("visual",""))!=String(unit.get("visual","")):
			sprite.queue_free();sprite=null
			for cache in [host._sprites,host._actions,host._tints,host._finished,host._combo,host._swing_seen,host._flash,host._fade,host._was_dead,host._attack_hold,host._figures,host._sprite_targets,host._health_trails]:cache.erase(id)
		if sprite == null:
			sprite = _make_sprite(host, unit)
			if sprite == null:
				continue
			host._sprites[id] = sprite
			if is_instance_valid(host._actors):host._actors.add_child(sprite)
			else:host.add_child(sprite)
		elif id != host._dragging_unit_id:
			sprite.position += camera_delta
		_place(host, sprite, unit, cell)
		_play(host, sprite, id, unit)
	for id in host._sprites.keys():
		if seen.has(id):
			continue
		var stale: AnimatedSprite2D = host._sprites[id]
		stale.queue_free()
		host._sprites.erase(id)
		host._actions.erase(id)
		host._tints.erase(id)
		host._finished.erase(id)
		host._combo.erase(id)
		host._swing_seen.erase(id)
		host._flash.erase(id)
		host._fade.erase(id)
		host._was_dead.erase(id)
		host._attack_hold.erase(id)
		host._figures.erase(id);host._sprite_targets.erase(id);host._health_trails.erase(id)


static func _make_sprite(host: Control, unit: Dictionary) -> AnimatedSprite2D:
	var visual  := String(unit.get("visual", ""))
	var frames  = host._library.frames(visual) if not visual.is_empty() else null
	if frames == null:
		return null
	var sprite  := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.set_meta("visual",visual)
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shader :=ShaderMaterial.new();shader.shader=ActorShader;sprite.material=shader
	_light_actor_material(host, shader)
	shader.set_shader_parameter("source_density",host._library.pixel_density(visual))
	sprite.animation_finished.connect(host._mark_finished.bind(_unit_key(host, unit), sprite))
	sprite.light_mask=0
	# 敌方整体压一点冷色，红蓝阵营一眼分得开（不改原图资源）。
	var tint  := BLUE_TINT if String(unit.get("team", "red")) == "blue" else RED_TINT
	sprite.modulate = tint
	host._tints[String(unit.get("id", ""))] = tint
	return sprite


static func _place(host: Control, sprite: AnimatedSprite2D, unit: Dictionary, cell: Vector2) -> void:
	var id =_unit_key(host, unit)
	var position: Vector2=unit.get("position",Vector2.ZERO)
	var target =host._board_rect().position+position*cell
	var resized: bool=not is_equal_approx(float(sprite.get_meta("cell_size",0.0)),cell.y)
	var first_pose  = not host._sprite_targets.has(id)
	if id == host._dragging_unit_id:
		sprite.position = host._drag_screen_pos - Vector2(0.0, 8.0)
	elif first_pose or resized or sprite.position.distance_to(target)>cell.y*2.0:
		sprite.position=target
	host._sprite_targets[id]=target
	sprite.set_meta("cell_size",cell.y)
	var visual :=String(unit.get("visual",""))
	var frames :=sprite.sprite_frames
	var action: StringName=&"idle" if frames.has_animation(&"idle") else StringName(frames.get_animation_names()[0])
	var texture :=frames.get_frame_texture(action,0) if frames.get_frame_count(action)>0 else null
	var canvas_size :=texture.get_size() if texture!=null else Vector2.ONE
	if not host._figure_bounds.has(visual):host._figure_bounds[visual]=host._library.bounds(visual,action)
	var bounds: Rect2=host._figure_bounds[visual]
	if not bounds.has_area():bounds=Rect2(Vector2.ZERO,canvas_size)
	# 全战场统一同像素密度原画标尺：所有人类与魔物共享同一逻辑像素缩放倍率，
	# 像素颗粒粗细全局一致，真实保留原图高矮差与体型对比。
	var density =host._library.pixel_density(visual)
	var factor =(cell.y*FIGURE_CELLS/AUTHORED_BODY_RULER)/density
	var figure :=maxf(1.0,bounds.size.y)
	var anchor :=Vector2(bounds.get_center().x,bounds.end.y)
	var definition: Dictionary=host._library.entries.get(visual,{})
	var authored_height :=float(definition.get("logical_body_height",0.0))
	var authored_pivot: Array=definition.get("logical_pivot",[])
	if authored_pivot.size()==2:
		anchor=Vector2(float(authored_pivot[0]),float(authored_pivot[1]))*density
	if authored_height>0.0:
		figure=authored_height*density
	sprite.scale=Vector2.ONE*factor
	host._figures[id]=figure
	sprite.set_meta("head_height",maxf(0.0,anchor.y-bounds.position.y)*factor)
	# Death clears the simulation target. Keep the facing of the blow that landed.
	if first_pose or float(unit.get("hp", 1.0)) > 0.0:
		sprite.flip_h=String(unit.get("team","red"))=="blue"
		var facing_target :=String(unit.get("target_id",""))
		if host._sprite_targets.has(facing_target):
			var difference: float=(host._sprite_targets[facing_target] as Vector2).x-target.x
			if absf(difference)>cell.x*.08:sprite.flip_h=difference<0.0
	# Idle art defines the grounded pivot; action canvases keep their authored motion.
	# Mirroring the anchor as well as the texture avoids horizontal foot sliding.
	if sprite.flip_h:anchor.x=canvas_size.x-anchor.x
	var base_off  := canvas_size * 0.5 - anchor
	sprite.set_meta("base_offset", base_off)
	var rec: Vector2 = host._recoil.get(id, Vector2.ZERO)
	if host._motion_enabled and not rec.is_zero_approx():
		var inv_scale  := Vector2(1.0 / maxf(0.01, absf(sprite.scale.x)), 1.0 / maxf(0.01, absf(sprite.scale.y)))
		sprite.offset = base_off + rec * inv_scale
	else:
		sprite.offset = base_off
	sprite.z_index=0
	if float(unit.get("hp",1.0))>0.0 and host._was_dead.has(id):
		host._was_dead.erase(id);host._fade.erase(id);host._combo.erase(id);host._attack_hold.erase(id)


static func unit_height(host: Control, id: String) -> float:
	var sprite: AnimatedSprite2D = host._sprites.get(id)
	if sprite == null:
		return 0.0
	return float(host._figures.get(id, 0.0)) * sprite.scale.y


static func _head_height(host: Control, id: String) -> float:
	var sprite: AnimatedSprite2D=host._sprites.get(id)
	return float(sprite.get_meta("head_height",unit_height(host, id))) if sprite!=null else unit_height(host, id)


static func visual_cells(host: Control, visual: String) -> float:
	var definition: Dictionary=host._library.entries.get(visual,{})
	var authored :=float(definition.get("logical_body_height",0.0))
	if authored>0.0:return authored/AUTHORED_BODY_RULER
	var density =host._library.pixel_density(visual)
	if not host._figure_bounds.has(visual):
		var act =host._library.default_action(visual)
		if act!=&"":host._figure_bounds[visual]=host._library.bounds(visual,act)
	var bounds: Rect2=host._figure_bounds.get(visual,Rect2())
	if bounds.has_area():return (bounds.size.y/density)/AUTHORED_BODY_RULER
	return VISUAL_CELLS_DEFAULT


static func bar_fill(host: Control, team: String, ratio: float) -> Color:
	if ratio <= 0.25:
		return BAR_LOW
	if ratio <= 0.5:
		return BAR_MID
	return BAR_ALLY if team == "red" else BAR_ENEMY


static func _play(host: Control, sprite: AnimatedSprite2D, id: String, unit: Dictionary) -> void:
	var phase  := String(unit.get("phase", "idle"))
	var hp  := float(unit.get("hp", 0.0))
	var dying  := hp <= 0.0 or phase == "dead"
	if dying:
		if not host._was_dead.has(id) and host._sprites.has(id):
			host._spawn_death_burst(unit)
		host._was_dead[id] = true
		_play_once(host, sprite, id, _first_animation(host, sprite, [&"death", &"fall", &"idle"]))
		# 少数怪物（比如虚空法师）只有 attack/idle 两套动作，没有死亡帧。
		# 让它原地淡出，总比死了还站着像活人强。
		var has_landing_pose  := sprite.animation == &"death" or (sprite.animation == &"fall" and not sprite.sprite_frames.get_animation_loop(&"fall"))
		if not has_landing_pose and not host._fade.has(id):
			host._fade[id] = 1.0
		return
	# 出招：认出手流水号，不看 phase。
	var swing  := int(host._swings.get(id, 0))
	if swing > int(host._swing_seen.get(id, 0)):
		host._swing_seen[id] = swing
		var swing_anim  = _attack_animation(host, sprite, id)
		host._actions[id] = swing_anim
		host._finished.erase(id)
		host._attack_hold[id] = _animation_span(host, sprite, swing_anim)
		if host._motion_enabled:
			# Crisp forward attack lunge along facing direction (snaps back in _process).
			var dir_x  := -1.0 if sprite.flip_h else 1.0
			host._recoil[id] = Vector2(dir_x * (7.5 if bool(unit.get("boss", false)) else 5.5), -1.0)
		if sprite.material is ShaderMaterial:
			sprite.material.set_shader_parameter("ordinary_swing", 1.0 if swing_anim in ATTACK_CANDIDATES and not unit.get("boss", false) else 0.0)
		sprite.play(swing_anim)
		sprite.set_frame_and_progress(0, 0.0)
		return
	# 这一刀还没演完就别切走：美术的攻击动作最长 1.6 秒（虚空巨像），
	# 内核的出手节奏不可能等它，但观感上必须让动作走完，否则永远是残影。
	if float(host._attack_hold.get(id, 0.0)) > 0.0:
		return
	var wanted  := &"idle"
	if phase == "moving" and not host.snapshot.get("finished", false):
		wanted = _first_animation(host, sprite, [&"run", &"walk", &"runfast", &"move", &"float", &"hover", &"fly", &"crawl", &"slither", &"idle"])
		if host._motion_enabled and not host._step_cooldown.has(id) and host._step_dust.size() < 24:
			host._step_cooldown[id] = 0.24
			host._step_dust.append({
				"world": unit.get("position", Vector2.ZERO),
				"facing": -1.0 if sprite.flip_h else 1.0,
				"age": 0.0,
				"duration": 0.30,
			})
	else:
		wanted = _first_animation(host, sprite, [&"idle", &"run", &"walk"])
	_play_once(host, sprite, id, wanted)


## 这个动作播完要多久。0 帧或帧率标成 0 的资源直接兜到最小占位时间。
static func _animation_span(host: Control, sprite: AnimatedSprite2D, name: StringName) -> float:
	var frames  := sprite.sprite_frames
	if not frames.has_animation(name):
		return ATTACK_MIN_HOLD
	var speed  := maxf(0.01, frames.get_animation_speed(name))
	return maxf(ATTACK_MIN_HOLD, float(frames.get_frame_count(name)) / speed)


static func _play_once(host: Control, sprite: AnimatedSprite2D, id: String, wanted: StringName) -> void:
	if String(host._actions.get(id, "")) == String(wanted):
		# 同一个动作：循环动作接着放，一次性动作已经停住了就别再重启。
		if sprite.is_playing() or host._finished.has(id):
			return
	host._actions[id] = wanted
	host._finished.erase(id)
	if sprite.material is ShaderMaterial:
		sprite.material.set_shader_parameter("ordinary_swing", 0.0)
	sprite.play(wanted)


## 这一次出招播哪一套。只有一套攻击动作的角色永远播它自己；
## 有 attack1/2/3 的角色按出手次数轮换，连续攻击才不会每刀都一样。
static func _attack_animation(host: Control, sprite: AnimatedSprite2D, id: String) -> StringName:
	var pool: Array[StringName] = []
	for candidate in ATTACK_CANDIDATES:
		if sprite.sprite_frames.has_animation(candidate):
			pool.append(candidate)
	var special: StringName = host.CharacterFoley.offensive_animation(sprite.get_meta("visual", ""))
	if special != &"" and sprite.sprite_frames.has_animation(special) and not pool.has(special):
		pool.append(special)
	if pool.is_empty():
		return _first_animation(host, sprite, [&"idle"])
	if pool.size() == 1:
		return pool[0]
	var combo  := int(host._combo.get(id, 0)) + 1
	host._combo[id] = combo
	return pool[(combo - 1) % pool.size()]


static func _mark_finished(host: Control, id: String, sprite: AnimatedSprite2D) -> void:
	if host._sprites.get(id) == sprite and String(host._actions.get(id, "")) == String(sprite.animation):
		host._finished[id] = true


static func mark_final_falls(host: Control) -> float:
	host._final_falls.clear()
	host._final_age = 0.0
	var longest  := 0.0
	for id in host._was_dead:
		var sprite: AnimatedSprite2D = host._sprites[id]
		var seconds  := float(host._fade.get(id, 0.0)) / 1.8
		if sprite.animation in [&"death", &"fall"] and sprite.is_playing() and not sprite.sprite_frames.get_animation_loop(sprite.animation):
			var frames  := sprite.sprite_frames
			var remaining  := -sprite.frame_progress * frames.get_frame_duration(sprite.animation, sprite.frame)
			for frame in range(sprite.frame, frames.get_frame_count(sprite.animation)):
				remaining += frames.get_frame_duration(sprite.animation, frame)
			var fps  := absf(sprite.get_playing_speed()) * frames.get_animation_speed(sprite.animation)
			if fps > 0.0:
				seconds = remaining / fps
		if seconds > .01:
			host._final_falls[id] = seconds
			longest = maxf(seconds, longest)
	host._final_emphasis_end = longest + .32
	host._fall_occluders.clear()
	for fallen_id in host._final_falls:
		var fallen: AnimatedSprite2D = host._sprites[fallen_id]
		var body  = _fall_body_rect(host, fallen_id)
		for id in host._sprites:
			if host._final_falls.has(id):
				continue
			var other: AnimatedSprite2D = host._sprites[id]
			if other.position.y < fallen.position.y or (is_equal_approx(other.position.y, fallen.position.y) and other.get_index() < fallen.get_index()):
				continue
			var overlap  = body.intersection(_fall_body_rect(host, id)).get_area()
			if overlap > body.get_area() * .10:
				host._fall_occluders[id] = maxf(host._fall_occluders.get(id, 0.0), host._final_falls[fallen_id])
	return longest


static func _fall_body_rect(host: Control, id: String) -> Rect2:
	var sprite: AnimatedSprite2D = host._sprites[id]
	var bounds: Rect2 = host._figure_bounds[sprite.get_meta("visual")]
	var height  := maxf(1., bounds.size.y * sprite.scale.y)
	var width  := clampf(bounds.size.x * sprite.scale.x, height * .33, height * 1.25)
	return Rect2(sprite.position - Vector2(width * .5, _head_height(host, id)), Vector2(width, height))


static func _draw_final_falls(host: Control, cell: Vector2) -> void:
	if not host._motion_enabled:
		return
	for id in host._final_falls:
		var phase  = host._final_age / float(host._final_falls[id])
		if phase >= 1.0 or not host._sprites.has(id):
			continue
		var sprite: AnimatedSprite2D = host._sprites[id]
		var radius  := clampf(unit_height(host, id) * .40, cell.x * .20, cell.x * .47)
		var fade  := (1.0 - smoothstep(.45, 1.0, phase)) * .85
		# Two short lit edges at the feet guide the eye without covering the body.
		host.draw_set_transform(sprite.position, 0., Vector2(1., .40))
		for angle: float in [.24, 2.14]:
			host.draw_arc(Vector2.ZERO, radius, angle, angle+.76, 6, Color("413a34", fade), 3.2, true)
			host.draw_arc(Vector2.ZERO, radius, angle, angle+.76, 6, Color("ead3a4", fade), 1.5, true)
	host.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _first_animation(host: Control, sprite: AnimatedSprite2D, candidates: Array) -> StringName:
	for name in candidates:
		if sprite.sprite_frames.has_animation(name):
			return name
	return sprite.sprite_frames.get_animation_names()[0] if sprite.sprite_frames.get_animation_names().size() > 0 else &"idle"


static func _unit_center(host: Control, unit: Dictionary, cell: Vector2) -> Vector2:
	var id =_unit_key(host, unit)
	if host._sprites.has(id):return (host._sprites[id] as AnimatedSprite2D).position-host._board_rect().position
	return (unit.get("position",Vector2.ZERO) as Vector2)*cell


static func _draw_unit_shadows(host: Control, cell: Vector2) -> void:
	var origin =host._board_rect().position
	for unit in host.snapshot.get("units",[]):
		if not unit is Dictionary:continue
		var id =_unit_key(host, unit)
		var opacity :=float(host._fade.get(id,1.0))
		if float(unit.get("hp",1.0))<=0.0:opacity*=.45
		var sprite: AnimatedSprite2D = host._sprites.get(id)
		var foot =sprite.position if sprite!=null else origin+(unit.get("position",Vector2.ZERO) as Vector2)*cell
		var radius :=cell.x*.24
		var contact :=1.0
		if sprite != null:
			var bounds: Rect2=host._figure_bounds.get(sprite.get_meta("visual"),Rect2())
			var height: float=unit_height(host, id)
			radius=clampf(bounds.size.x*sprite.scale.x*.48,cell.x*.10,minf(height*.49,cell.x*.55))
			var hover :=maxf(0.,_head_height(host, id)-bounds.size.y*sprite.scale.y)
			contact=1.-.68*smoothstep(.015,.26,hover/cell.y)
			# Project the displayed frame about its grounded pivot, including recoil and facing.
			var frame :=sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
			if frame!=null and host._actor_key.length_squared()>.0001:
				var cast :=clampf(.31/sqrt(host._light_elevation),.24,.50)
				var projection :=Transform2D(Vector2.RIGHT,Vector2(-cast,-cast*.51),foot)
				var pose :=Transform2D(sprite.rotation,sprite.scale,0.,Vector2.ZERO)
				host.draw_set_transform_matrix(projection*pose)
				var extent :=frame.get_size()
				var facing :=Vector2(-1 if sprite.flip_h else 1,1)
				var frame_rect :=Rect2(sprite.offset-extent*.5,extent*facing)
				host.draw_texture_rect(frame,frame_rect,false,Color(.085,.10,.13,minf(.31,host._actor_key.length()*.87)*opacity))
		# A short, dense contact at the boot and a softer ambient shadow on the ground.
		for i in 3:
			var spread :=1.-float(i)*.26
			host.draw_set_transform(foot+Vector2(radius*.10,cell.y*.022),0.,Vector2(radius*spread,maxf(1.,radius*.29)*spread))
			host.draw_circle(Vector2.ZERO,1.,Color(.09,.105,.12,(.075+i*.065)*opacity*contact))

	host.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_unit_rings(host: Control, cell: Vector2) -> void:
	var origin  = host._board_rect().position
	var px  := maxf(2.0, roundf(cell.x / 28.0))
	var pulse  := (0.5 + 0.5 * sin(host._art_clock * 3.6)) if host._motion_enabled else 0.5
	for unit in host.snapshot.get("units", []):
		if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		var id  = _unit_key(host, unit)
		var is_boss  := bool(unit.get("boss", false))
		var is_pinned  = (id == host._pinned_unit_id)
		var is_focus  = (id == host._focused_unit_id or id == host._hovered_unit_id or is_pinned)
		if not is_boss and not is_focus:
			continue
		var sprite: AnimatedSprite2D = host._sprites.get(id)
		var foot  = (sprite.position if sprite != null else origin + (unit.get("position", Vector2.ZERO) as Vector2) * cell).round()
		if is_boss:
			var ratio  := clampf(float(unit.get("hp", 0.0)) / maxf(1.0, float(unit.get("max_hp", 1.0))), 0.0, 1.0)
			var enraged  := ratio <= 0.30
			var rx  := clampf(roundf(cell.x * 0.64), 20.0, 48.0)
			var ry  := roundf(rx * 0.36)
			var ring_col  := Color("d95b3c", 0.54 + 0.22 * pulse) if enraged else Color("d1a552", 0.44 + 0.18 * pulse)
			var dim_col  := Color("2b1b12", 0.45)
			# Crisp stepped pixel octagonal boss aura ring around the boss's feet.
			for k in 12:
				var a  = float(k) * (TAU / 12.0) + (host._art_clock * 0.45 if host._motion_enabled else 0.0)
				var pt  = (foot + Vector2(cos(a) * rx, sin(a) * ry)).round()
				host.draw_rect(Rect2(pt + Vector2(0, 1), Vector2(px + 1.0, px)), dim_col)
				host.draw_rect(Rect2(pt, Vector2(px + (1.0 if k % 3 == 0 else 0.0), px)), ring_col)
		if is_focus:
			var team  := str(unit.get("team", "red"))
			var rx  := clampf(roundf(cell.x * (0.58 if is_boss else 0.40)), 14.0, 42.0)
			var ry  := roundf(rx * 0.38)
			var hi_col  := Color("f5d784", 0.88) if team == "red" else Color("9cd2e6", 0.86)
			for k in 10:
				var a  := float(k) * (TAU / 10.0)
				var pt  = (foot + Vector2(cos(a) * rx, sin(a) * ry)).round()
				host.draw_rect(Rect2(pt, Vector2(px, px)), hi_col)


static func _draw_health_bar(host: Control, canvas: CanvasItem, unit: Dictionary, bar: Rect2) -> void:
	var trail: Dictionary = host._health_trails[_unit_key(host, unit)]
	var ratio: float = trail.current
	var boss  := bool(unit.get("boss",false))
	var stressed  := boss or ratio<=.25 or float(trail.hit_time)>0.0
	var height  := bar.size.y if stressed else 1.0
	var ink  := Rect2(bar.position+Vector2(0,bar.size.y-height),Vector2(bar.size.x,height))
	var team  := str(unit.get("team","red"))
	var color  = bar_fill(host, team,ratio)
	var filled  := clampi(roundi(ink.size.x*ratio),1,int(ink.size.x))
	var echo  := clampi(roundi(ink.size.x*float(trail.echo)),filled,int(ink.size.x))

	canvas.draw_rect(Rect2(ink.position+Vector2.DOWN,ink.size),Color(BAR_BACK,.69))
	canvas.draw_rect(ink,Color(BAR_BACK,.83 if stressed else .58))
	if echo>filled:
		canvas.draw_rect(Rect2(ink.position+Vector2(filled,0),Vector2(echo-filled,height)),Color("c9b791"))
	canvas.draw_rect(Rect2(ink.position,Vector2(filled,height)),Color(color,1.0 if stressed else .88))
	if ratio<=.25:
		# A warm leading pixel keeps even the last sliver legible on dark ground.
		canvas.draw_rect(Rect2(ink.position+Vector2(filled-1,0),Vector2.ONE),Color("e19a7e"))
	if boss:
		# Gilt terminals remain legible even when only a sliver of HP survives.
		for x: float in [ink.position.x-2.0,ink.end.x+1.0]:
			canvas.draw_rect(Rect2(Vector2(x,ink.position.y-1),Vector2(1,height+2)),BOSS_FRAME)
		var cx  := roundf(ink.get_center().x)
		var cy  := ink.position.y - 4.0
		canvas.draw_rect(Rect2(Vector2(cx - 3.0, cy), Vector2(7, 3)), Color("2e231b", 0.78))
		canvas.draw_rect(Rect2(Vector2(cx - 2.0, cy + 1.0), Vector2(5, 1)), Color("f2cb72"))
		for dx in [-2.0, 0.0, 2.0]:
			canvas.draw_rect(Rect2(Vector2(cx + dx, cy), Vector2(1, 1)), Color("fff1c6"))
	if stressed or ratio<=.5:
		# The faction notch belongs to the stroke, leaving the foot silhouette clear.
		var seal :=BAR_ALLY if team=="red" else BAR_ENEMY
		var tip :=ink.position+Vector2(-2,height-1)
		canvas.draw_rect(Rect2(tip,Vector2(2,1)),seal)
		if team!="red":canvas.draw_rect(Rect2(tip+Vector2(1,-1),Vector2.ONE),seal)


static func _show_health_bar(host: Control, unit: Dictionary) -> bool:
	return (bool(unit.get("boss",false))
		or float(unit.get("hp",0.0)) < float(unit.get("max_hp",1.0))
		or float(host._health_trails.get(_unit_key(host, unit),{}).get("hit_time",0.0)) > 0.0)


static func _draw_faction_seal(host: Control, canvas: CanvasItem, at: Vector2, team: String) -> void:
	var tint :=Color(BAR_ALLY if team=="red" else BAR_ENEMY,.78)
	var ink :=Color(BAR_BACK,.44)
	if team=="red":
		canvas.draw_rect(Rect2(at,Vector2(4,4)),ink)
		canvas.draw_rect(Rect2(at+Vector2.ONE,Vector2(2,2)),tint)
	else:
		canvas.draw_colored_polygon(PackedVector2Array([at,at+Vector2(5,2),at+Vector2(0,5)]),ink)
		canvas.draw_line(at+Vector2(1,2),at+Vector2(3,2),tint,2)


static func _unit_key(host: Control, unit: Dictionary) -> String:
	return String(unit.get("id",""))


static func _head_anchor(host: Control, unit: Dictionary,cell: Vector2) -> Vector2:
	var figure =_head_height(host, _unit_key(host, unit))
	if figure<=0.0:figure=cell.y*FIGURE_CELLS*visual_cells(host, str(unit.get("visual","")))
	return _unit_center(host, unit,cell)-Vector2(0,figure+clampf(cell.y*.075,5.0,7.0))


static func _place_bar(host: Control, unit: Dictionary,cell: Vector2,placed: Array) -> Rect2:
	var visual :=String(unit.get("visual",""))
	var small =visual_cells(host, visual)<.6
	var boss :=bool(unit.get("boss",false))
	var width :=clampf(cell.x*(.72 if boss else (.28 if small else .47)),24.0 if boss else (11.0 if small else 16.0),50.0 if boss else 35.0)
	var height :=3.0 if boss else 2.0
	var head =_head_anchor(host, unit,cell)-Vector2(width*.5,height)
	var result :=Rect2(head.round(),Vector2(width,height).round())
	for level in range(placed.size()+1):
		var next_bottom :=result.end.y
		for other: Rect2 in placed:
			# Include the faction notch, boss terminals and one pixel of clear space.
			if other.grow_individual(5,3,5,3).intersects(result):
				next_bottom=minf(next_bottom,other.position.y-3)
		if next_bottom==result.end.y:break
		result.position.y=next_bottom-result.size.y
	placed.append(result)
	return result
