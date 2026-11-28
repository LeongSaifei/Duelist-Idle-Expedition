extends RefCounted
## Renders impacts, damage labels, spells and battle transitions.


const Specs = preload("res://scripts/views/expedition/expedition_battle_specs.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const ARRIVAL_LIFE = Specs.ARRIVAL_LIFE
const BAR_BACK = Specs.BAR_BACK
const Hurt = preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const POPUP_STAGGER = Specs.POPUP_STAGGER
const POPUP_Y_STAGGER = Specs.POPUP_Y_STAGGER
const MAX_POPUPS = Specs.MAX_POPUPS
const SWING_ANGLES := {
	"Humans/Knight/Bulwark": {&"attack1":.68,&"attack2":-.65,&"attack3":.98},
	"Humans/Assassin/Assassin": {&"attack1":-.70,&"attack2":.86},
	"Humans/Knight/Commander": {&"attack1":-.52,&"attack2":0.0},
	"Humans/Assassin/ShadowBlade": {&"attack1":0.0,&"attack2":-.63},
	"Monsters/Undead/DreadKnight": {&"attack1":.79,&"attack2":.24},
	"Monsters/Inferno/PitLord": {&"attack":.72}
}


static func _add_shake(host: Control, strength: float) -> void:
	if not host._motion_enabled:
		return
	host._shake_amp = minf(5.5, maxf(host._shake_amp, strength))


static func _trigger_hitstop(host: Control, seconds: float) -> void:
	if not host._motion_enabled or host.snapshot.get("finished", false):
		return
	host._hitstop_remaining = maxf(host._hitstop_remaining, seconds)
	_set_hitstop_pause(host, true)


static func _set_hitstop_pause(host: Control, paused: bool) -> void:
	if host._hitstop_active == paused:
		return
	host._hitstop_active = paused
	for sprite: AnimatedSprite2D in host._sprites.values():
		if is_instance_valid(sprite):
			sprite.speed_scale = 0.0 if paused else 1.0


static func _spawn_slash_arc(host: Control, target_id: String, world_pos: Vector2, incoming: Vector2, cut: Vector2, cool: bool) -> void:
	if not host._motion_enabled:
		return
	host._slash_arcs.append({
		"target_id": target_id,
		"world": world_pos,
		"incoming": incoming,
		"cut": cut,
		"cool": cool,
		"age": 0.0,
		"duration": 0.22,
	})
	if host._slash_arcs.size() > 14:
		host._slash_arcs.remove_at(0)


static func _spawn_scorch(host: Control, world_pos: Vector2, radius: float) -> void:
	if not host._motion_enabled:
		return
	host._scorch_marks.append({
		"world": world_pos,
		"radius": maxf(0.55, radius),
		"age": 0.0,
		"duration": 2.6,
	})
	if host._scorch_marks.size() > 8:
		host._scorch_marks.remove_at(0)


static func _ingest_damage_popups(host: Control, value: Dictionary) -> void:
	if not value.get("settlement", {}).is_empty():
		host._popups.clear()
		return
	var raw: Array = value.get("damage_popups", [])
	if raw.is_empty():
		return
	var unit_by_id: Dictionary = {}
	for unit in value.get("units", []):
		if unit is Dictionary:
			unit_by_id[host._unit_key(unit)] = unit
	var active_on_target: Dictionary = {}
	for existing in host._popups:
		var tid  := String(existing.get("target_id", ""))
		active_on_target[tid] = int(active_on_target.get(tid, 0)) + 1
	for item in raw:
		if not item is Dictionary:
			continue
		var serial  := int(item.get("serial", 0))
		if serial <= 0 or host._popup_seen.has(serial):
			continue
		host._popup_seen[serial] = true
		if host._popup_seen.size() > 160:
			var keys  = host._popup_seen.keys()
			for k in keys.slice(0, 60):
				host._popup_seen.erase(k)
		var target_id  := String(item.get("target_id", ""))
		var target_unit: Dictionary = unit_by_id.get(target_id, {})
		var amount  := float(item.get("amount", 0.0))
		if amount < 0.5:
			continue
		var max_hp  := maxf(1.0, float(target_unit.get("max_hp", 100.0)))
		var kind  := String(item.get("kind", "melee"))
		var lethal  := bool(item.get("lethal", false))
		var is_boss  := bool(target_unit.get("boss", false))
		var heavy  := lethal or kind == "fireball" or amount >= max_hp * 0.24 or (is_boss and amount >= max_hp * 0.055)
		var ally_hit  := String(target_unit.get("team", "")) == "red"
		if heavy and kind != "fireball":
			host._play_combat_sound("heavy_hit", -18.0)
		if not host._motion_enabled:
			continue
		if heavy:
			_add_shake(host, 2.8 if kind == "fireball" else 2.2)
			_trigger_hitstop(host, 0.032)
			if host._sprites.has(target_id):
				var inc: Vector2 = host._sprites[target_id].get_meta("impact_direction", Vector2.RIGHT)
				host._recoil[target_id] = inc * 9.0
		# Merge rapid light hits on the same target within 0.18s to keep the battlefield visually clean!
		if not heavy and not lethal:
			var merged  := false
			for existing in host._popups:
				if String(existing.get("target_id", "")) == target_id and not bool(existing.get("heavy", false)) and not bool(existing.get("lethal", false)) and float(existing.get("age", 1.0)) < 0.18:
					existing["amount"] = int(existing.get("amount", 0)) + maxi(1, roundi(amount))
					existing["age"] = 0.0
					merged = true
					break
			if merged:
				continue
		var world_pos: Vector2 = target_unit.get("position", item.get("position", Vector2.ZERO))
		var slot_idx  := int(active_on_target.get(target_id, 0))
		active_on_target[target_id] = slot_idx + 1
		var lane  := (serial + slot_idx) % POPUP_STAGGER.size()
		var drift_x: float = POPUP_STAGGER[lane]
		var drift_y: float = POPUP_Y_STAGGER[slot_idx % POPUP_Y_STAGGER.size()]
		for existing in host._popups:
			if String(existing.get("target_id", "")) == target_id and float(existing.get("age", 1.0)) < 0.28:
				if absf(float(existing.get("drift_x", 0.0)) - drift_x) < 28.0 and absf(float(existing.get("drift_y", 0.0)) - drift_y) < 16.0:
					drift_y -= 17.0
					drift_x += 16.0 if drift_x >= 0.0 else -16.0
		host._popups.append({
			"target_id": target_id,
			"world": world_pos,
			"amount": maxi(1, roundi(amount)),
			"heavy": heavy,
			"lethal": lethal,
			"kind": kind,
			"ally_hit": ally_hit,
			"age": 0.0,
			"duration": 0.72 if lethal else (0.56 if heavy else 0.42),
			"drift_x": drift_x,
			"drift_y": drift_y,
		})
		if host._popups.size() > MAX_POPUPS:
			host._popups.remove_at(0)


static func _spawn_death_burst(host: Control, unit: Dictionary) -> void:
	if not host._motion_enabled:
		return
	var is_boss  := bool(unit.get("boss", false))
	var pos: Vector2 = unit.get("position", Vector2.ZERO)
	var id  = host._unit_key(unit)
	host._death_bursts.append({
		"world": pos,
		"age": 0.0,
		"duration": 0.46 if is_boss else 0.36,
		"boss": is_boss,
		"team": String(unit.get("team", "blue")),
		"seed": abs(id.hash()) % 997,
	})
	_add_shake(host, 4.8 if is_boss else 2.0)
	_trigger_hitstop(host, 0.044 if is_boss else 0.028)
	# Finisher dramatic shockwave ring & brief visual micro-slowmo when a boss or the final enemy falls!
	var team  := String(unit.get("team", "blue"))
	if team == "blue":
		var enemies_left  := 0
		for u in host.snapshot.get("units", []):
			if u is Dictionary and String(u.get("team", "")) == "blue" and float(u.get("hp", 0.0)) > 0.0:
				enemies_left += 1
		if is_boss or enemies_left == 0:
			host._finisher_rings.append({
				"world": pos,
				"age": 0.0,
				"duration": 0.56 if is_boss else 0.42,
				"boss": is_boss,
			})
			host._finisher_flash = 0.12 if is_boss else 0.07
			if not host.snapshot.get("finished", false):
				host._finisher_slowmo = 0.14


static func _draw_projectiles(host: Control, canvas: CanvasItem,cell: Vector2) -> void:
	for projectile in host.snapshot.get("projectiles",[]):
		if not projectile is Dictionary:continue
		var position: Vector2=projectile.get("position",Vector2.ZERO)
		var destination: Vector2=projectile.get("destination",position)
		var from :=position*cell-Vector2(0,cell.y*.32)
		var to :=destination*cell-Vector2(0,cell.y*.32)
		var step: Vector2=(to-from).normalized() if to.distance_to(from)>.001 else Vector2.RIGHT
		if String(projectile.get("kind","arrow"))=="fireball":
			var ground  := position * cell
			var remaining  := position.distance_to(destination)
			var origin: Vector2 = projectile.get("launch_position", destination)
			var travel  := origin.distance_to(destination)
			var source  := str(projectile.get("source_id", ""))
			var release_height  := maxf(cell.y * .32, host._head_height(source) - host.unit_height(source) * .38)
			var airborne  := clampf(remaining / maxf(.01, travel), 0., 1.) if travel > .01 else smoothstep(0., 1., remaining)
			var lift  := release_height * airborne
			var slope  := release_height
			if host._motion_enabled:
				lift += cell.y * .24 * sin(PI * airborne)
				slope += cell.y * .24 * PI * cos(PI * airborne)
			var head  := ground - Vector2.DOWN * lift
			var tangent  := (step + Vector2.DOWN * slope / maxf(cell.x, travel * cell.x)).normalized()
			var radius  := clampf(cell.x * .075, 2.4, 6.0)
			if host._motion_enabled and not tangent.is_zero_approx():
				_impact_stroke(host, canvas, head - tangent * radius * 4.8, head, radius * .85, Color("b75a36", .78))
				_impact_stroke(host, canvas, head - tangent * radius * 2.9, head, radius * .57, Color("f8bb66"))
			canvas.draw_circle(head, radius, Color("ce793f"))
			canvas.draw_circle(head + tangent * radius * .2, radius * .65, Color("fff0c2"))
		else:
			var target :=str(projectile.get("target_id",""))
			for unit in host.snapshot.get("units",[]):
				if host._unit_key(unit)!=target:continue
				var aim: Vector2=unit.position
				var flight :=aim-position
				if not flight.is_zero_approx():
					step=flight.normalized()
					var fraction :=Hurt.swept_hit_fraction(position,aim,unit)
					var remaining :=flight.length()*cell.x*(fraction if is_finite(fraction) else 1.)
					var contact =_body_contact(host, target,aim*cell,step,cell,remaining<cell.x*1.15)
					var launch: Vector2=projectile.get("launch_position",position)
					var flown :=launch.distance_to(position)*cell.x
					var source :=str(projectile.get("source_id",""))
					var height =host._head_height(source)
					if height>0.:from=position*cell-Vector2(0,height-host.unit_height(source)*.37)
					var weight :=flown/maxf(.001,flown+remaining) if projectile.has("launch_position") else 1.-smoothstep(.15,1.15,remaining/cell.x)
					from=from.lerp(contact-step*remaining,weight)
				break
			var length  := maxf(6.0, cell.x * .31)
			var tail  := from - step * length
			var normal  := step.orthogonal()
			var shaft  := Color("f1d9a7") if String(projectile.get("team", "red")) == "red" else Color("c5dce5")
			canvas.draw_line(tail, from, Color("473c35"), 2.6, true)
			canvas.draw_line(tail, from, shaft, 1.1, true)
			canvas.draw_colored_polygon(PackedVector2Array([from + step * 2, from - step * length * .26 + normal * 2,
				from - step * length * .26 - normal * 2]), shaft)
			for side in [-1, 1]:
				canvas.draw_line(tail + step * 3.0, tail + normal * side * 2.0, shaft, 1.2, true)


static func _hit_key(host: Control, hit: Dictionary) -> Variant:
	if hit.has("serial"):return hit.serial
	return [hit.get("kind","melee"),hit.get("source_id",""),hit.get("target_id",""),hit.get("position",Vector2.ZERO)]


static func _swing_tangent(host: Control, source: AnimatedSprite2D, incoming: Vector2) -> Vector2:
	if source == null:
		return incoming
	var angles: Dictionary = SWING_ANGLES.get(source.get_meta("visual", ""), {})
	if not angles.has(source.animation):
		return incoming
	# The frame mirrors horizontally even when two fighters approach diagonally.
	var tangent  := Vector2.from_angle(float(angles[source.animation]))
	if source.flip_h:
		tangent.x = -tangent.x
	return tangent


static func _body_contact(host: Control, target: String, foot: Vector2, incoming: Vector2, cell: Vector2, sample_frame: bool=true) -> Vector2:
	var sprite: AnimatedSprite2D=host._sprites.get(target)
	var height :=cell.y*.62
	var width :=height*.54
	var head :=height
	if sprite!=null:
		var bounds: Rect2=host._figure_bounds.get(sprite.get_meta("visual"),Rect2())
		head=host._head_height(target)
		height=clampf(bounds.size.y*sprite.scale.y,1.0,maxf(1.0,host.unit_height(target)*1.25))
		width=clampf(bounds.size.x*sprite.scale.x*.62,height*.30,height*1.35)
		foot=sprite.position-host._board_rect().position
	var center :=foot+Vector2(0,-head+height*.52)
	var radii :=Vector2(maxf(1.,width*.5),maxf(1.,height*.31))
	var reach :=1./maxf(.0001,(incoming/radii).length())
	if sprite!=null and sample_frame:
		var origin =host._board_rect().position
		return host._impact_silhouette.edge(sprite,origin+center,incoming,reach*1.14)-origin
	return center-incoming*reach


static func _hit_direction(host: Control, hit: Dictionary) -> Vector2:
	var incoming: Vector2=hit.get("incoming",Vector2.ZERO)
	if not incoming.is_zero_approx():return incoming.normalized()
	var source  := String(hit.get("source_id", ""))
	if host._sprite_targets.has(source):
		var contact: Vector2 = hit.get("position", Vector2.ZERO)
		var point  = host._board_rect().position + contact * host._cell_size()
		var delta: Vector2 = point - host._sprite_targets[source]
		if delta.length_squared() > .01:
			return delta.normalized()
	var actor: AnimatedSprite2D=host._sprites.get(source)
	return Vector2.LEFT if actor!=null and actor.flip_h else Vector2.RIGHT


## A stepped pixel slash stroke aligned to integer screen coordinates.
static func _impact_stroke(host: Control, canvas: CanvasItem, start: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var s  := start.round()
	var t  := tip.round()
	var dir  := t - s
	if dir.length_squared() < 0.01:
		canvas.draw_rect(Rect2(s, Vector2(2, 2)), color)
		return
	var normal  := (dir.normalized().orthogonal() * maxf(1.0, roundf(width))).round()
	var shoulder  := s.lerp(t, .28).round()
	canvas.draw_colored_polygon(PackedVector2Array([s, (shoulder + normal).round(), t, (shoulder - normal).round()]), color)


static func _spell_remaining(host: Control, hit: Dictionary) -> float:
	var duration  := float(hit.get("duration", host.snapshot.get("hit_life", .26)))
	return clampf((float(hit.life) - host._snapshot_age) / maxf(.01, duration), 0., 1.)


static func _draw_spell_ground(host: Control, cell: Vector2) -> void:
	var origin  = host._board_rect().position
	for hit in host.snapshot.get("hits", []):
		if not hit is Dictionary or hit.get("kind") != "fireball":
			continue
		var fade  = _spell_remaining(host, hit)
		if fade <= 0.0:
			continue
		var center: Vector2 = origin + hit.position * cell
		var reach  := maxf(0., float(hit.get("aoe_radius", 0.0))) * cell.x
		var pixel  := clampf(roundf(cell.x / 45.), 1., 3.)
		var age  = 1.0 - fade
		var spread  := 1.0 - pow(1.0 - minf(age / .58, 1.), 2.) if host._motion_enabled else 1.0
		var radius  := reach * lerpf(.16, 1.0, spread)
		var heat  = fade * (.68 if not host._motion_enabled else 1.0)
		# Broken fire-front with a charred outer lip. Open spaces preserve terrain detail.
		if radius > pixel:
			for i in 7:
				var start  := i * TAU / 7. + .10
				var end  = start + (.67 if i % 2 == 0 else .49) * (1.0 - age * .36)
				host.draw_arc(center, radius, start, end, 8, Color("583c35", heat * .83), pixel * 2.8)
				host.draw_arc(center, radius, start, end, 8, Color("edaa61", heat), pixel * 1.45)
				host.draw_arc(center, radius, start, lerpf(start, end, .36), 4, Color("fff0bd", heat), pixel)
		# Three short streaks travel inside the front, then break into cooling embers.
		if host._motion_enabled and reach > pixel * 4.0:
			for angle: float in [.48, 2.81, 4.37]:
				var ray  := Vector2.from_angle(angle)
				var tip  := center + ray * radius * .88
				var tail  := tip - ray * minf(radius * .42, pixel * (1.2 + 5.0 * fade))
				_impact_stroke(host, host, tail, tip, pixel * .92, Color("e38b4d", heat))
		var coal  = pixel * (1.8 + fade * 1.4)
		host.draw_polyline(PackedVector2Array([center + Vector2(-coal*2.,coal*.45), center,
			center + Vector2(coal*1.85,-coal*.6)]),Color("553b33",fade),pixel*2.)
		host.draw_rect(Rect2((center-Vector2(coal, pixel)).round(),Vector2(coal*2., pixel*2.)),Color("efab69",fade))
		host.draw_rect(Rect2(center.round(),Vector2(pixel,pixel)),Color("fff2c6",fade))


static func _draw_hits(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	var life  := maxf(.01, float(host.snapshot.get("hit_life", .26)))
	for hit in host.snapshot.get("hits", []):
		if not hit is Dictionary:continue
		var ratio  := clampf((float(hit.get("life", 0.0)) - host._snapshot_age) / life, 0.0, 1.0)
		if ratio <= 0.0:continue
		var age  := 1.0 - ratio
		var target  := String(hit.get("target_id", ""))
		var center: Vector2 = hit.get("position", Vector2.ZERO) * cell
		var kind  := String(hit.get("kind", "melee"))
		if kind == "fireball":continue
		var mark: Dictionary=host._hit_marks.get(_hit_key(host, hit),{})
		if mark.is_empty():continue
		var direction: Vector2=mark.incoming
		center=_body_contact(host, target,center,direction,cell)
		var ivory  := Color("fff1cc", ratio)
		if not host._motion_enabled:
			var r  := clampf(roundf(cell.x * .05), 2.0, 4.0)
			var c  := center.round()
			canvas.draw_rect(Rect2(c - Vector2(r, 1), Vector2(r * 2.0 + 1.0, 2.0)), ivory)
			canvas.draw_rect(Rect2(c - Vector2(1, r), Vector2(2.0, r * 2.0 + 1.0)), ivory)
			continue
		var unit_size =host.unit_height(target)
		var span :=clampf(unit_size*.46,cell.x*.18,cell.x*.52) if unit_size>0 else cell.x*.32
		var metal :=Color("d4e7e9" if mark.cool else "ffe6b5",ratio)
		var dark :=Color("384a56" if mark.cool else "604333",ratio*.94)
		var pixel :=maxf(1.,roundf(cell.x/42.))
		if kind=="melee":
			var cut: Vector2=mark.cut
			# A short entry stroke points back to the attacker's side. The blade
			# then travels through the contact; its tail lifts away on recovery.
			var sweep :=smoothstep(.05,.86,age)
			var tip :=center+cut*span*(sweep*.90+.10)
			var tail :=center+cut*span*(sweep-.74)
			_impact_stroke(host, canvas,tail,tip,pixel*1.65,dark)
			_impact_stroke(host, canvas,tail,tip,pixel*.93,metal)
			if age<.32:
				_impact_stroke(host, canvas,center-direction*span*.57,center,pixel*.85,metal)
		else:
			# Leave a few pixels of shaft at the entry side before it disappears.
			var notch :=center+direction*pixel
			_impact_stroke(host, canvas,notch-direction*span*(.54-.30*age),notch,pixel*1.05,dark)
			_impact_stroke(host, canvas,notch-direction*span*(.52-.30*age),notch,pixel*.57,metal)
		if age<.38:
			canvas.draw_rect(Rect2(center.round()-Vector2.ONE*pixel,Vector2.ONE*pixel*2.),ivory)
		for angle in [-.66,.84]:
			var chip :=(-direction).rotated(angle)
			var root :=center+chip*span*(.05+.47*age)
			_impact_stroke(host, canvas,root,root+chip*span*(.23-.13*age),pixel*.78,metal)


static func _draw_combat_overlay(host: Control, canvas: CanvasItem) -> void:
	if host.snapshot.is_empty():return
	var cell =host._cell_size()
	canvas.draw_set_transform(host._board_rect().position)
	if not host.snapshot.get("finished", false):
		_draw_projectiles(host, canvas,cell)
	_draw_hits(host, canvas,cell)
	_draw_slash_arcs(host, canvas, cell)
	var placed: Array=[]
	var units_with_bars: Array=[]
	for unit in host.snapshot.get("units",[]):
		if not unit is Dictionary or float(unit.get("hp",0.0))<=0.0:continue
		if host._show_health_bar(unit):
			units_with_bars.append(unit)
		else:
			var at =(host._head_anchor(unit,cell)-Vector2(2,4)).round()
			host._draw_faction_seal(canvas,at,str(unit.get("team","red")))
	# Quiet markers stay at their own heads. Only visible bars compete for space.
	units_with_bars.sort_custom(func(a,b):return host._unit_key(a)<host._unit_key(b))
	for unit in units_with_bars:
		var bar =host._place_bar(unit,cell,placed)
		var anchor =host._head_anchor(unit,cell).round()
		if anchor.y-bar.end.y>4.0:
			canvas.draw_rect(Rect2(Vector2(anchor.x,bar.end.y),Vector2(1,anchor.y-bar.end.y)),Color(BAR_BACK,.32))
		host._draw_health_bar(canvas,unit,bar)
		# Anchor each ember to its own allocated lane, even at identical foot positions.
		var id  = host._unit_key(unit)
		if host._spell_targets.has(id):
			var heat  = _spell_remaining(host, host._spell_targets[id])
			if heat > 0.0:
				var end  := Vector2(bar.end.x + 1., bar.position.y - 1.)
				canvas.draw_rect(Rect2(end,Vector2(4,4)),Color("644136",heat))
				canvas.draw_rect(Rect2(end + Vector2(1,-1),Vector2(2,4)),Color("efa35d",heat))
				canvas.draw_rect(Rect2(end + Vector2(2,-2),Vector2(1,2)),Color("ffe4a4",heat))
	_draw_death_bursts(host, canvas, cell)
	_draw_finisher_rings(host, canvas, cell)
	_draw_damage_popups(host, canvas, cell)
	if host.is_deploying():
		host._draw_deployment_overlay(canvas, cell)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_vignette(host, canvas)


static func _draw_scorch_marks(host: Control, cell: Vector2) -> void:
	if not host._motion_enabled or host._scorch_marks.is_empty():
		return
	var origin  = host._board_rect().position
	var px  := maxf(2.0, roundf(cell.x / 24.0))
	for mark in host._scorch_marks:
		var t  := clampf(float(mark.get("age", 0.0)) / maxf(0.01, float(mark.get("duration", 2.6))), 0.0, 1.0)
		var fade  := 1.0 - smoothstep(0.45, 1.0, t)
		if fade <= 0.01:
			continue
		var center: Vector2 = (origin + (mark.get("world", Vector2.ZERO) as Vector2) * cell).round()
		var rx  := roundf(float(mark.get("radius", 0.8)) * cell.x * 0.56)
		var ry  := roundf(rx * 0.42)
		# Organic 3-tier stepped pixel cinder scorch (lets stone masonry breathe through without looking boxy!).
		var outer_col  := Color("1e1510", 0.22 * fade)
		var mid_col  := Color("17100c", 0.28 * fade)
		var core_col  := Color("120c09", 0.34 * fade)
		var sx1  := roundf(rx * 0.32)
		var sy1  := roundf(ry * 0.35)
		host.draw_rect(Rect2(center.x - rx + sx1, center.y - ry, (rx - sx1) * 2.0, ry * 2.0), outer_col)
		host.draw_rect(Rect2(center.x - rx, center.y - ry + sy1, rx * 2.0, (ry - sy1) * 2.0), outer_col)
		var mrx  := roundf(rx * 0.72)
		var mry  := roundf(ry * 0.70)
		host.draw_rect(Rect2(center.x - mrx + px, center.y - mry, (mrx - px) * 2.0, mry * 2.0), mid_col)
		host.draw_rect(Rect2(center.x - mrx, center.y - mry + px, mrx * 2.0, (mry - px) * 2.0), mid_col)
		var crx  := roundf(rx * 0.42)
		var cry  := roundf(ry * 0.40)
		host.draw_rect(Rect2(center.x - crx, center.y - cry, crx * 2.0, cry * 2.0), core_col)
		if t < 0.48:
			var ember_fade  := (1.0 - t / 0.48) * 0.88
			for k in 5:
				var a  := float(k) * 1.26 + 0.35
				var ep  := (center + Vector2(cos(a) * rx * 0.52, sin(a) * ry * 0.52 - t * 14.0)).round()
				host.draw_rect(Rect2(ep, Vector2(px, px)), Color("f6b45c", ember_fade))


static func _draw_step_dust(host: Control, cell: Vector2) -> void:
	if not host._motion_enabled or host._step_dust.is_empty():
		return
	var origin  = host._board_rect().position
	for puff in host._step_dust:
		var t  := clampf(float(puff.get("age", 0.0)) / maxf(0.01, float(puff.get("duration", 0.30))), 0.0, 1.0)
		var fade  := (1.0 - t) * 0.58
		if fade <= 0.02:
			continue
		var foot: Vector2 = origin + (puff.get("world", Vector2.ZERO) as Vector2) * cell
		var back  := -float(puff.get("facing", 1.0))
		var p1  := (foot + Vector2(back * (4.0 + t * 8.0), -2.0 - t * 5.0)).round()
		var p2  := (foot + Vector2(back * (7.0 + t * 11.0), -1.0 - t * 3.0)).round()
		host.draw_rect(Rect2(p1, Vector2(3, 2)), Color("c5b79c", fade))
		host.draw_rect(Rect2(p2, Vector2(2, 2)), Color("9c8f78", fade * 0.85))


static func _draw_slash_arcs(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled or host._slash_arcs.is_empty():
		return
	var board_origin  = host._board_rect().position
	var px  := maxf(2.0, roundf(cell.x / 26.0))
	for arc in host._slash_arcs:
		var t  := clampf(float(arc.get("age", 0.0)) / maxf(0.01, float(arc.get("duration", 0.22))), 0.0, 1.0)
		var fade  := 1.0 - smoothstep(0.28, 1.0, t)
		if fade <= 0.02:
			continue
		var target_id  := String(arc.get("target_id", ""))
		var center: Vector2
		if host._sprites.has(target_id):
			center = (host._sprites[target_id] as AnimatedSprite2D).position - board_origin - Vector2(0.0, host.unit_height(target_id) * 0.48)
		else:
			center = (arc.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.42)
		var incoming: Vector2 = arc.get("incoming", Vector2.RIGHT)
		var cool  := bool(arc.get("cool", false))
		var radius  := clampf(cell.x * (0.34 + 0.14 * t), 14.0, 36.0)
		var base_angle  := incoming.angle()
		var sweep  := lerpf(-1.05, 1.05, minf(1.0, t * 1.45))
		var start_a  := base_angle - 1.05
		var end_a  := base_angle + sweep
		var rim_col  := Color("dcf0f5", fade * 0.96) if cool else Color("fff5d1", fade * 0.98)
		var core_col  := Color("6fa4b8", fade * 0.88) if cool else Color("efa94f", fade * 0.92)
		var shadow_col  := Color("241a13", fade * 0.70)
		# Crisp integer-pixel stepped blade arc (100% harmonious with pixel sprites and masonry!).
		var steps  := 10
		for i in range(steps + 1):
			var u  := float(i) / float(steps)
			var a  := lerpf(start_a, end_a, u)
			var pt  := (center + Vector2.from_angle(a) * radius).round()
			var thick  := px * (1.45 if u > 0.45 else 0.95)
			canvas.draw_rect(Rect2(pt + Vector2(0, 1), Vector2(thick + 1.0, thick + 1.0)), shadow_col)
			canvas.draw_rect(Rect2(pt, Vector2(thick, thick)), core_col)
			if u > 0.38:
				var tip_pt  := (center + Vector2.from_angle(a) * (radius + px * 0.55)).round()
				canvas.draw_rect(Rect2(tip_pt, Vector2(px, px)), rim_col)
		# 4 kinetic 2x2 steel sparks flying off the blade contact
		for k in 4:
			var sa  := base_angle + (float(k) - 1.5) * 0.52
			var sp  := (center + Vector2.from_angle(sa) * (radius * 0.45 + t * 24.0)).round()
			canvas.draw_rect(Rect2(sp, Vector2(2, 2)), rim_col)


static func _draw_death_bursts(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled or host._death_bursts.is_empty():
		return
	var pixel  := maxf(2.0, roundf(cell.x / 24.0))
	for burst in host._death_bursts:
		var age  := float(burst.get("age", 0.0))
		var dur  := maxf(0.01, float(burst.get("duration", 0.36)))
		var t  := clampf(age / dur, 0.0, 1.0)
		var fade  := 1.0 - smoothstep(0.35, 1.0, t)
		if fade <= 0.01:
			continue
		var origin: Vector2 = (burst.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.28)
		var is_boss  := bool(burst.get("boss", false))
		var count  := 12 if is_boss else 7
		var seed_val  := int(burst.get("seed", 13))
		var ember  := Color("f5cc74", fade) if is_boss else (Color("c85c44", fade) if String(burst.get("team", "blue")) == "red" else Color("85a9bd", fade))
		for i in count:
			var angle  := (float(i) / float(count)) * TAU + float((seed_val + i * 31) % 19) * 0.06
			var speed  := (24.0 + float((seed_val + i * 17) % 14)) * (1.45 if is_boss else 0.95)
			var vx  := cos(angle) * speed
			var vy  := sin(angle) * speed * 0.72 - 18.0
			var p  := origin + Vector2(vx * t, vy * t + 36.0 * t * t)
			var col  := ember if i % 3 == 0 else (Color("2c221b", fade * 0.92) if i % 2 == 0 else Color("8b7964", fade * 0.85))
			var sz  := pixel * (1.3 if is_boss and i % 3 == 0 else 1.0)
			canvas.draw_rect(Rect2(p.round(), Vector2(sz, sz)), col)


static func _draw_finisher_rings(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled or host._finisher_rings.is_empty():
		return
	var px  := maxf(2.0, roundf(cell.x / 24.0))
	for ring in host._finisher_rings:
		var t  := clampf(float(ring.get("age", 0.0)) / maxf(0.01, float(ring.get("duration", 0.45))), 0.0, 1.0)
		var fade  := 1.0 - smoothstep(0.25, 1.0, t)
		if fade <= 0.02:
			continue
		var is_boss  := bool(ring.get("boss", false))
		var center: Vector2 = ((ring.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.36)).round()
		var max_r  := cell.x * (1.75 if is_boss else 1.15)
		var r  := lerpf(6.0, max_r, 1.0 - pow(1.0 - t, 3.0))
		# Stepped pixel shockwave ring + 8 crisp pixel impact darts
		var count  := 20 if is_boss else 14
		for k in count:
			var a  := float(k) * (TAU / float(count))
			var pt  := (center + Vector2.from_angle(a) * r).round()
			var inner  := (center + Vector2.from_angle(a) * (r * 0.86)).round()
			canvas.draw_rect(Rect2(pt, Vector2(px + 1.0, px + 1.0)), Color("c84a34", fade * 0.82))
			canvas.draw_rect(Rect2(inner, Vector2(px, px)), Color("ffe8a6", fade * 0.94))
		if t < 0.48:
			var ray_fade  := (1.0 - t / 0.48) * 0.88
			for k in 8:
				var a  := float(k) * (TAU / 8.0) + 0.25
				var dir  := Vector2.from_angle(a)
				var p0  := (center + dir * (r * 0.34)).round()
				var p1  := (center + dir * (r * 1.16)).round()
				_impact_stroke(host, canvas, p0, p1, px * 0.65, Color("fff3cc", ray_fade))


static func _draw_damage_popups(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled or host._popups.is_empty():
		return
	var board_origin  = host._board_rect().position
	var font  := UI.Typography.ACTION
	var bold_font  := UI.Typography.HEADING
	var items: Array[Dictionary] = []
	for p in host._popups:
		var age  := float(p.get("age", 0.0))
		var dur  := maxf(0.01, float(p.get("duration", 0.56)))
		var t  := clampf(age / dur, 0.0, 1.0)
		var alpha  := 1.0 - smoothstep(0.58, 1.0, t)
		if alpha <= 0.02:
			continue
		var target_id  := String(p.get("target_id", ""))
		var base_pos: Vector2
		if host._sprites.has(target_id):
			base_pos = (host._sprites[target_id] as AnimatedSprite2D).position - board_origin - Vector2(0.0, maxf(20.0, host._head_height(target_id) + 8.0))
		else:
			base_pos = (p.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.72)
		var lethal  := bool(p.get("lethal", false))
		var heavy  := bool(p.get("heavy", false)) or lethal
		var ally_hit  := bool(p.get("ally_hit", false))
		var rise  := (1.0 - pow(1.0 - t, 3.0)) * (36.0 if lethal else (30.0 if heavy else 22.0))
		var drift_x  := float(p.get("drift_x", 0.0)) * (0.55 + 0.45 * t)
		var drift_y  := float(p.get("drift_y", 0.0))
		var amt  := int(p.get("amount", 1))
		var text  := ("-%d" % amt) if ally_hit else str(amt)
		var punch  := roundi((4.5 if lethal else 3.5) * maxf(0.0, 1.0 - t / 0.16)) if heavy else 0
		var fsize  := (16 + punch) if lethal else ((14 + punch) if heavy else 11)
		var used_font  := bold_font if (heavy or lethal) else font
		var tw  := used_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var badge_w  := 16.0 if (lethal and not ally_hit) else 0.0
		var box_w  := tw + badge_w + 4.0
		var box_h  := float(fsize) + 4.0
		var at  := (base_pos + Vector2(drift_x - (tw + badge_w) * 0.5, -rise + drift_y)).round()
		var priority  := (300 if lethal else (200 if heavy else 100)) + roundi((1.0 - t) * 50.0)
		items.append({
			"at": at,
			"tw": tw,
			"box_w": box_w,
			"box_h": box_h,
			"text": text,
			"fsize": fsize,
			"font": used_font,
			"heavy": heavy,
			"lethal": lethal,
			"ally_hit": ally_hit,
			"t": t,
			"alpha": alpha,
			"priority": priority,
		})
	# 全局屏幕空间防重叠排布：按优先级（终结击杀 > 重击 > 普通）依次定锚，碰撞者向斜上方让位，彻底消除重叠堆字
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.priority) > int(b.priority))
	var placed: Array[Rect2] = []
	for item in items:
		var at: Vector2 = item.at
		var bw: float = item.box_w
		var bh: float = item.box_h
		var rect  := Rect2(at.x - 2.0, at.y - bh + 2.0, bw + 4.0, bh + 2.0)
		for _step in 6:
			var hit_other  := false
			for other in placed:
				if rect.intersects(other):
					hit_other = true
					# 优先向上方让出整行高度；若横向贴近中心则轻推半格错峰
					var nudge_x  := 0.0
					if absf(rect.get_center().x - other.get_center().x) < bw * 0.45:
						nudge_x = 12.0 if (rect.get_center().x >= other.get_center().x) else -12.0
					at = Vector2(at.x + nudge_x, minf(at.y, other.position.y - 3.0)).round()
					rect = Rect2(at.x - 2.0, at.y - bh + 2.0, bw + 4.0, bh + 2.0)
					break
			if not hit_other:
				break
		placed.append(rect)
		item["at"] = at

	# 低优先级先画、终结击杀与重击最后浮于最上层
	for i in range(items.size() - 1, -1, -1):
		var item: Dictionary = items[i]
		var at: Vector2 = item.at
		var tw: float = item.tw
		var text: String = item.text
		var fsize: int = item.fsize
		var used_font: Font = item.font
		var heavy: bool = item.heavy
		var lethal: bool = item.lethal
		var ally_hit: bool = item.ally_hit
		var t: float = item.t
		var alpha: float = item.alpha
		var vis_a  := alpha if (heavy or lethal) else alpha * 0.88
		var fill: Color
		if ally_hit:
			fill = Color("ff9d82", vis_a) if heavy else Color("f3947a", vis_a)
		elif lethal:
			fill = Color("fff0a8", vis_a)
		elif heavy:
			fill = Color("ffe484", vis_a)
		else:
			fill = Color("fff7e3", vis_a)
		var shadow  := Color("201610", vis_a * 0.94)
		# 重击/击杀瞬时两侧 2x2 像素星芒
		if heavy and t < 0.26:
			var spark_a  := (1.0 - t / 0.26) * alpha
			var spread  := roundf(4.0 + t * 24.0)
			var spark_col  := Color("ffcb78", spark_a) if lethal else Color("fff2bd", spark_a)
			canvas.draw_rect(Rect2(at + Vector2(-spread, -float(fsize) * 0.62), Vector2(2, 2)), spark_col)
			canvas.draw_rect(Rect2(at + Vector2(tw + spread - 2.0, -float(fsize) * 0.36), Vector2(2, 2)), Color("f2a858", spark_a))
		canvas.draw_string(used_font, at + Vector2(1, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at + Vector2(-1, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at + Vector2(0, -1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fill)
		# 对敌终结击杀：数字右侧落一枚克制朱砂像素小印「破」
		if lethal and not ally_hit:
			var bx  := roundf(at.x + tw + 3.0)
			var by  := roundf(at.y - 12.0)
			canvas.draw_rect(Rect2(bx, by + 1.0, 13.0, 13.0), Color("1f140d", vis_a * 0.45))
			canvas.draw_rect(Rect2(bx, by, 13.0, 13.0), Color("b83c2b", vis_a * 0.94))
			canvas.draw_rect(Rect2(bx + 1.0, by + 1.0, 11.0, 1.0), Color("f4d79e", vis_a * 0.45))
			canvas.draw_string(bold_font, Vector2(bx + 2.0, by + 10.5), GameText.battle_ui("expedition_battle_vfx.draw_damage_popups"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fff5dc", vis_a))


static func _draw_vignette(host: Control, canvas: CanvasItem) -> void:
	var w  := host.size.x
	var h  := host.size.y
	if w < 100.0 or h < 100.0:
		return
	# 移除四周生硬黑框暗角，保持浮世绘战场边缘通透；仅保留首领/终结击破瞬时的柔金脉冲。
	if host._motion_enabled and host._finisher_flash > 0.0:
		var fa  := clampf(host._finisher_flash / 0.12, 0.0, 1.0) * 0.18
		canvas.draw_rect(Rect2(0.0, 0.0, w, 14.0), Color("ffe69a", fa))
		canvas.draw_rect(Rect2(0.0, h - 14.0, w, 14.0), Color("ffe69a", fa))
		canvas.draw_rect(Rect2(0.0, 14.0, 14.0, h - 28.0), Color("ffe69a", fa * 0.8))
		canvas.draw_rect(Rect2(w - 14.0, 14.0, 14.0, h - 28.0), Color("ffe69a", fa * 0.8))


static func _draw_arrivals(host: Control, cell: Vector2) -> void:
	if host._arrival_remaining <= 0.0:return
	var fade  = host._arrival_remaining / ARRIVAL_LIFE
	var age  = 1.0 - fade
	var board  = host._board_rect()
	for mark in host._arrival_marks:
		var foot  = board.position + mark * cell
		var scale  := cell.x / 48.0
		if host._arrival_surface == "wet":
			host.draw_set_transform(foot, 0, Vector2(1, .38) * scale)
			host.draw_arc(Vector2.ZERO, 4 + age * 12, .15, PI * .92, 8, Color("acbcb0", fade * .75), 1.8)
			host.draw_arc(Vector2.ZERO, 3 + age * 9, PI * 1.14, PI * 1.85, 7, Color("475d59", fade * .85), 1.6)
		else:
			host.draw_set_transform(foot, 0, Vector2.ONE * scale)
			var color  := Color("d9e2df") if host._arrival_surface == "snow" else Color("988772")
			for i in 4:
				var drift  := Vector2((i - 1.5) * (3.0 + 4.0 * age), -sin(age * PI) * (i % 2 + 1) * 2)
				host.draw_rect(Rect2(drift.round(), Vector2(3,2)), Color(color, fade * .82))
	host.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_wave_pause(host: Control, cell: Vector2) -> void:
	if not bool(host.snapshot.get("wave_pause", false)):
		return
	var board  = host._board_rect()
	var pulse  := (0.5 + 0.5 * sin(host._art_clock * 5.0)) if host._motion_enabled else 0.5
	var rim_w  := clampf(roundf(cell.x * 0.56), 14.0, 34.0)
	var rim_h  := clampf(roundf(cell.y * 0.16), 4.0, 9.0)
	var rise  := roundf(pulse * 4.0)
	for unit in host.snapshot.get("units", []):
		if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		if String(unit.get("team", "")) != "red":
			continue
		var foot  = (board.position + host._unit_center(unit, cell)).round()
		host.draw_rect(Rect2(foot - Vector2(rim_w * 0.5, rim_h * 0.5), Vector2(rim_w, rim_h)), Color(0.45, 0.76, 0.54, 0.24 + 0.14 * pulse))
		var cross_at  = foot - Vector2(0.0, roundf(cell.y * 0.45) + rise)
		host.draw_rect(Rect2(cross_at + Vector2(-2, -1), Vector2(5, 2)), Color("9ee2aa", 0.85))
		host.draw_rect(Rect2(cross_at + Vector2(-1, -2), Vector2(2, 5)), Color("9ee2aa", 0.85))
