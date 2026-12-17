extends RefCounted
## Simulation stepping for CampVillagers (residents, commuters, pets, watchman, and ambient particles).

const Calendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const WHITE = CampVillagersSpecs.WHITE
const EMBER = CampVillagersSpecs.EMBER
const GOLD = CampVillagersSpecs.GOLD
const SAKURA = CampVillagersSpecs.SAKURA
const SNOW_WHITE = CampVillagersSpecs.SNOW_WHITE
const SKY_TUNIC = CampVillagersSpecs.SKY_TUNIC
const RAINBOW_SPARK_COLORS = CampVillagersSpecs.RAINBOW_SPARK_COLORS


static func set_npc_highlights(host: Control, birthdays: Array, stories: Array, spouse: String) -> void:
	host.birthday_npc_ids.clear()
	for v in birthdays:
		host.birthday_npc_ids.append(String(v))
	host.story_npc_ids.clear()
	for v in stories:
		host.story_npc_ids.append(String(v))
	host.spouse_npc_id = spouse
	host.spouse_id = spouse
	host.queue_redraw()


static func set_npc_status_sets(host: Control, wishes: Array, favors: Array, close_friends: Array, ungreeted: Array, new_spouse_id := "") -> void:
	host.wish_npc_ids.clear()
	for v in wishes:
		host.wish_npc_ids.append(String(v))
	host.favor_npc_ids.clear()
	for v in favors:
		host.favor_npc_ids.append(String(v))
	host.close_friend_ids.clear()
	for v in close_friends:
		host.close_friend_ids.append(String(v))
	host.ungreeted_npc_ids.clear()
	for v in ungreeted:
		host.ungreeted_npc_ids.append(String(v))
	host.spouse_id = new_spouse_id
	host.spouse_npc_id = new_spouse_id
	host.queue_redraw()


static func sync_npc_status_from_snapshot(host: Control, snapshot: Dictionary) -> void:
	var npcs_snap: Dictionary = snapshot.get("camp_npcs", {}) if snapshot.get("camp_npcs") is Dictionary else {}
	var wish_ids: Array = npcs_snap.get("wish_ids", [])
	var favor_ids: Array = []
	var close_ids: Array = []
	var ungreet_ids: Array = []
	var by_id: Dictionary = npcs_snap.get("by_id", {}) if npcs_snap.get("by_id") is Dictionary else {}
	for nid in by_id:
		var info: Dictionary = by_id[nid]
		if not bool(info.get("unlocked", false)):
			continue
		if bool(info.get("favor_available", false)) and not bool(info.get("favor_done_today", false)):
			favor_ids.append(String(nid))
		if int(info.get("bond_level", 0)) >= 3:
			close_ids.append(String(nid))
		if not bool(info.get("greeted_today", false)):
			ungreet_ids.append(String(nid))
	set_npc_status_sets(host, wish_ids, favor_ids, close_ids, ungreet_ids, String(npcs_snap.get("spouse_id", "")))


static func set_fishing_companion(host: Control, active: bool, pond_pos: Vector2) -> bool:
	host.fishing_companion_active = active and not String(host.spouse_npc_id).is_empty()
	host.fishing_pond_pos = pond_pos
	if host.fishing_companion_active:
		for r in host.residents:
			if CampNpcs.role_to_npc_id(String(r.get("role", ""))) == String(host.spouse_npc_id):
				r["state"] = "spouse_fish"
				if float(r.get("alpha", 0.0)) < 0.2:
					r["alpha"] = 0.2
				host.queue_redraw()
				return true
	host.queue_redraw()
	return false


static func step_hover_probe(host: Control, dt: float) -> void:
	for r in host.residents:
		r["hover_react"] = maxf(0.0, float(r.get("hover_react", 0.0)) - dt)
		r["hover_cd"] = maxf(0.0, float(r.get("hover_cd", 0.0)) - dt)
	for c in host.commuters:
		c["hover_react"] = maxf(0.0, float(c.get("hover_react", 0.0)) - dt)
		c["hover_cd"] = maxf(0.0, float(c.get("hover_cd", 0.0)) - dt)
	for pet in host.pets:
		pet["hover_react"] = maxf(0.0, float(pet.get("hover_react", 0.0)) - dt)
		pet["hover_cd"] = maxf(0.0, float(pet.get("hover_cd", 0.0)) - dt)
	if not host.motion_enabled or not host.is_visible_in_tree():
		return
	var mp: Vector2 = host.get_local_mouse_position()
	if Rect2(Vector2.ZERO, host.size).has_point(mp) and mp.distance_to(host._last_mouse_pos) >= 2.0:
		host._last_mouse_pos = mp
		host.trigger_hover_probe(mp)


static func step_residents(host: Control, dt: float) -> void:
	var mode: String = host.weather_mode()
	var phase: String = host.time_phase()
	var phenom: String = host.active_phenomenon()
	var hurry_base := 58.0 if mode == "severe" else 44.0
	var calm_social = mode in ["clear", "fog"] and phase == "day" and phenom.is_empty()

	# Periodic cozy neighbor social visit trigger (1 stroller at a time on calm days)
	if calm_social and host.residents.size() >= 3:
		host._social_clock -= dt
		if host._social_clock <= 0.0:
			host._social_clock = host._rng.randf_range(16.0, 26.0)
			try_start_social_visit(host)

	for r in host.residents:
		if float(r.get("arrival_glow", 0.0)) > 0.0:
			r["arrival_glow"] = maxf(0.0, float(r.get("arrival_glow", 0.0)) - dt)
		var allow: bool = host._resident_allowed_out(r, mode, phase, phenom)
		r.uses_parasol = allow and host._resident_wants_parasol(r)
		var st := String(r.state)
		var door: Vector2 = host._facility_door(String(r.facility))
		var arch := String(r.get("archetype", "man"))
		var arch_mult := 0.72 if arch == "elder" else (1.18 if arch == "child" else 1.0)
		if not allow and st != "inside" and st != "spouse_fish":
			st = "hurry_home"
			r.state = st
			r.erase("visit_target")
		if st == "spouse_fish":
			var is_sp: bool = (not String(host.spouse_npc_id).is_empty()) and CampNpcs.role_to_npc_id(String(r.get("role", ""))) == String(host.spouse_npc_id)
			if not host.fishing_companion_active or not is_sp or host.fishing_pond_pos.x <= 0.0:
				r.state = "exit_to_work"
			else:
				var pond_spot := Vector2(maxf(12.0, host.fishing_pond_pos.x - 16.0), host.fishing_pond_pos.y)
				var pos := Vector2(r.pos)
				r.alpha = move_toward(float(r.alpha), 1.0, dt * 3.0)
				if pos.distance_to(pond_spot) > 2.5:
					r.facing = 1 if pond_spot.x >= pos.x else -1
					pos.x = move_toward(pos.x, pond_spot.x, 34.0 * dt)
					pos.y = move_toward(pos.y, pond_spot.y, 20.0 * dt)
					r.pos = pos
				else:
					r.pos = pond_spot
					r.facing = 1
					if fmod(host.elapsed + float(r.phase), 4.2) < dt:
						host._spawn_hover_sparkle(pos - Vector2(0.0, 14.0), "pet")
		elif st == "inside":
			r.alpha = 0.0
			r.pos = door
			if allow:
				r.state = "exit_to_work"
				r.alpha = 0.05
		elif st == "hurry_home":
			var pos := Vector2(r.pos)
			var dx = door.x - pos.x
			r.facing = 1 if dx >= 0.0 else -1
			pos.x = move_toward(pos.x, door.x, hurry_base * arch_mult * dt)
			pos.y = move_toward(pos.y, door.y, 26.0 * dt)
			r.pos = pos
			if absf(door.x - pos.x) <= 3.5:
				r.alpha = move_toward(float(r.alpha), 0.0, dt * 3.4)
				if float(r.alpha) <= 0.02:
					r.alpha = 0.0
					r.pos = door
					r.state = "inside"
		elif st == "exit_to_work":
			var target := Vector2(r.base_pos)
			var pos := Vector2(r.pos)
			var dx = target.x - pos.x
			r.facing = 1 if dx >= 0.0 else -1
			pos.x = move_toward(pos.x, target.x, 28.0 * arch_mult * dt)
			pos.y = move_toward(pos.y, target.y, 20.0 * dt)
			r.pos = pos
			r.alpha = move_toward(float(r.alpha), 1.0, dt * 2.4)
			if pos.distance_to(target) <= 2.0 and float(r.alpha) >= 0.98:
				r.pos = target
				r.alpha = 1.0
				r.state = host._target_resident_phenomenon_state(r, phenom)
		elif st == "social_walk" or st == "social_chat" or st == "social_return":
			if not calm_social:
				r.state = "exit_to_work"
				r.erase("visit_target")
			elif st == "social_walk":
				var target := Vector2(r.get("visit_target", r.base_pos))
				var pos := Vector2(r.pos)
				r.facing = 1 if target.x >= pos.x else -1
				pos.x = move_toward(pos.x, target.x, 20.0 * arch_mult * dt)
				pos.y = move_toward(pos.y, target.y, 12.0 * dt)
				r.pos = pos
				if pos.distance_to(target) <= 2.5:
					r.state = "social_chat"
					r["visit_timer"] = host._rng.randf_range(3.8, 5.6)
					host._spawn_hover_sparkle(pos - Vector2(0.0, 14.0), "child")
			elif st == "social_chat":
				r["visit_timer"] = float(r.get("visit_timer", 0.0)) - dt
				if float(r.visit_timer) <= 0.0:
					r.state = "social_return"
			else:
				var home := Vector2(r.base_pos)
				var pos := Vector2(r.pos)
				r.facing = 1 if home.x >= pos.x else -1
				pos.x = move_toward(pos.x, home.x, 22.0 * arch_mult * dt)
				pos.y = move_toward(pos.y, home.y, 14.0 * dt)
				r.pos = pos
				if pos.distance_to(home) <= 2.0:
					r.pos = home
					r.state = host._target_resident_phenomenon_state(r, phenom)
					r.erase("visit_target")
		else:
			r.alpha = 1.0
			var base_p := Vector2(r.base_pos)
			# Playful children occasionally scamper gently near their play spot on clear days
			var role_s := String(r.get("role", ""))
			if calm_social and (role_s == "play_child_a" or role_s == "play_child_b"):
				var sway = sin(host.elapsed * 1.35 + float(r.phase)) * 9.0
				r.pos = Vector2(base_p.x + sway, base_p.y)
				r.facing = 1 if cos(host.elapsed * 1.35 + float(r.phase)) >= 0.0 else -1
			else:
				r.pos = base_p
			r.state = host._target_resident_phenomenon_state(r, phenom)


static func try_start_social_visit(host: Control) -> void:
	var visitors: Array[Dictionary] = []
	for r in host.residents:
		var st := String(r.get("state", "inside"))
		if st in ["social_walk", "social_chat", "social_return"]:
			return # Keep at most 1 strolling visit at a time so the town stays serene
		if st == "work" and float(r.get("alpha", 0.0)) >= 0.95:
			var role := String(r.get("role", ""))
			if role in ["innkeeper", "storyteller_elder", "chatter_a", "tea_maiden", "shrine_keeper", "carpenter"]:
				visitors.append(r)
	if visitors.is_empty():
		return
	var mover: Dictionary = visitors[host._rng.randi_range(0, visitors.size() - 1)]
	var mpos := Vector2(mover.base_pos)
	var peers: Array[Dictionary] = []
	for other in host.residents:
		if other == mover or String(other.get("state", "inside")) != "work":
			continue
		var d := mpos.distance_to(Vector2(other.base_pos))
		if d >= 22.0 and d <= 125.0:
			peers.append(other)
	if peers.is_empty():
		return
	var peer: Dictionary = peers[host._rng.randi_range(0, peers.size() - 1)]
	var ppos := Vector2(peer.base_pos)
	var side := -10.0 if mpos.x <= ppos.x else 10.0
	mover["visit_target"] = Vector2(ppos.x + side, ppos.y)
	mover["state"] = "social_walk"


static func step_commuters(host: Control, dt: float) -> void:
	var keys: Array[String] = host._door_keys()
	if keys.size() < 2:
		return
	var mode: String = host.weather_mode()
	var phase: String = host.time_phase()
	var phenom: String = host.active_phenomenon()
	var hurry_mult := 2.05 if mode == "severe" else 1.72
	for c in host.commuters:
		var allow: bool = host._commuter_allowed_out(c, mode, phase, phenom)
		var state := String(c.state)
		var dest_k := String(c.dest)
		var origin_k := String(c.origin)
		var arch := String(c.get("archetype", "man"))
		if not host.anchors.has(dest_k) or not host.anchors.has(origin_k):
			continue
		if not allow and state != "inside" and state != "enter_door" and state != "hurry_home":
			var near_k: String = host._nearest_door_key(float(c.x))
			if not near_k.is_empty():
				c.dest = near_k
				dest_k = near_k
			c.state = "hurry_home"
			state = "hurry_home"
			c.uses_umbrella = false
			c.uses_parasol = false
		var door_in: Vector2 = host.anchors[dest_k].door
		var door_out: Vector2 = host.anchors[origin_k].door
		var road_y = float(host.anchors[dest_k].ground_y) + float(c.lane)
		if state == "inside":
			c.alpha = 0.0
			if not allow:
				continue
			c.timer = float(c.timer) - dt
			if float(c.timer) <= 0.0:
				c.origin = dest_k
				var role := String(c.get("commuter_role", "porter"))
				var pool: Array[String] = keys
				if role == "cart_wood" or role == "cart_ore":
					var supply_pool: Array[String] = []
					for sk in ["camp", "forge", "roster"]:
						if keys.has(sk):
							supply_pool.append(sk)
					if supply_pool.size() >= 2:
						pool = supply_pool
				var next_k = pool[host._rng.randi() % pool.size()]
				if next_k == dest_k:
					next_k = pool[(pool.find(dest_k) + 1 + host._rng.randi() % (pool.size() - 1)) % pool.size()]
				c.dest = next_k
				c.x = door_in.x
				c.y = float(host.anchors[dest_k].ground_y) - 2.0
				c.facing = 1 if float(host.anchors[next_k].door.x) >= door_in.x else -1
				c.state = "exit_door"
				c.timer = 0.55
				c.uses_umbrella = host._commuter_wants_umbrella(c, mode)
				c.uses_parasol = not bool(c.uses_umbrella) and host._commuter_wants_parasol(c)
				if arch == "man":
					if dest_k == "forge":
						c.cargo = "ore"
					elif dest_k == "camp":
						c.cargo = "crate" if host._rng.randf() < 0.5 else "logs"
					elif dest_k == "achievements":
						c.cargo = "scroll"
					else:
						c.cargo = "none" if host._rng.randf() < 0.55 else "crate"
				else:
					c.cargo = "none"
		elif state == "exit_door":
			c.timer = float(c.timer) - dt
			var p := clampf(1.0 - float(c.timer) / 0.55, 0.0, 1.0)
			c.alpha = p
			c.x = door_out.x + float(c.facing) * p * 5.0
			c.y = lerpf(float(host.anchors[origin_k].ground_y) - 2.0, road_y, p)
			if float(c.timer) <= 0.0:
				c.alpha = 1.0
				c.state = "walk"
		elif state == "enter_door":
			c.timer = float(c.timer) - dt
			var p := clampf(1.0 - float(c.timer) / 0.42, 0.0, 1.0)
			c.alpha = 1.0 - p
			c.x = lerpf(float(c.x), door_in.x, minf(1.0, dt * 10.0))
			c.y = lerpf(road_y, float(host.anchors[dest_k].ground_y) - 2.0, p)
			if float(c.timer) <= 0.0:
				c.alpha = 0.0
				c.state = "inside"
				c.timer = host._rng.randf_range(1.6, 3.8)
		elif state == "hurry_home":
			c.alpha = 1.0
			c.y = lerpf(float(c.y), road_y, minf(1.0, dt * 8.0))
			var dx = door_in.x - float(c.x)
			if absf(dx) <= 4.5:
				c.state = "enter_door"
				c.timer = 0.36
			else:
				var dir := 1.0 if dx > 0.0 else -1.0
				c.facing = int(dir)
				c.x = float(c.x) + dir * float(c.speed) * hurry_mult * dt
		elif state in ["admire", "awe_blood_moon"]:
			c.alpha = 1.0
			c.uses_umbrella = host._commuter_wants_umbrella(c, mode)
			c.uses_parasol = not bool(c.uses_umbrella) and host._commuter_wants_parasol(c)
			c.timer = float(c.timer) - dt
			if phenom == "rainbow":
				c.facing = 1
			if phenom.is_empty() or float(c.timer) <= 0.0:
				c.state = "walk"
		elif state == "chase_fireflies":
			c.alpha = 1.0
			c.timer = float(c.timer) - dt
			var sway_v = sin(host.elapsed * 2.1 + float(c.phase)) * 22.0
			c.facing = 1 if sway_v >= 0.0 else -1
			var min_x = float(host.anchors[keys[0]].door.x)
			var max_x = float(host.anchors[keys[-1]].door.x)
			c.x = clampf(float(c.x) + sway_v * dt, min_x + 8.0, max_x - 8.0)
			if phenom != "fireflies" or float(c.timer) <= 0.0:
				c.state = "walk"
		elif state == "pause":
			c.timer = float(c.timer) - dt
			c.alpha = 1.0
			if float(c.timer) <= 0.0:
				c.state = "walk"
		else:
			c.alpha = 1.0
			c.uses_umbrella = host._commuter_wants_umbrella(c, mode)
			c.uses_parasol = not bool(c.uses_umbrella) and host._commuter_wants_parasol(c)
			c.y = lerpf(float(c.y), road_y, minf(1.0, dt * 6.0))
			var dx = door_in.x - float(c.x)
			if absf(dx) <= 4.0:
				c.state = "enter_door"
				c.timer = 0.42
			else:
				var dir := 1.0 if dx > 0.0 else -1.0
				c.facing = int(dir)
				var pace := 1.0
				if mode == "light_snow":
					pace *= 0.80 if arch != "child" else 1.05
				elif mode == "moderate_rain":
					pace *= 1.18
				elif mode == "fog":
					pace *= 0.82
				elif phase == "evening":
					pace *= 0.86
				if absf(host.wind) > 0.25:
					pace *= clampf(1.0 + host.wind * dir * 0.24, 0.72, 1.15)
				if host.temperature >= 29.0 and not bool(c.uses_parasol) and arch != "child":
					pace *= 0.88
				if host.wetness >= 0.35 and mode == "clear" and arch != "child":
					pace *= 0.92
				if String(c.commuter_role).begins_with("cart_"):
					pace *= 0.82
				c.x = float(c.x) + dir * float(c.speed) * pace * dt
				if host._commuter_reacts_to_phenomenon(c, phenom) and host._rng.randf() < dt * 0.45:
					c.state = "chase_fireflies" if (phenom == "fireflies" and arch == "child") else ("awe_blood_moon" if phenom == "blood_moon" else "admire")
					c.timer = host._rng.randf_range(2.6, 5.2)
					if phenom == "rainbow":
						c.facing = 1
				elif mode in ["clear", "fog"] and host._rng.randf() < dt * (0.24 if arch == "elder" else 0.11):
					c.state = "pause"
					c.timer = host._rng.randf_range(1.2, 2.5) if arch == "elder" else host._rng.randf_range(0.8, 1.8)


static func step_pets(host: Control, dt: float) -> void:
	var mode: String = host.weather_mode()
	var phase: String = host.time_phase()
	var phenom: String = host.active_phenomenon()
	for pet in host.pets:
		var allow: bool = host._pet_allowed_out(pet, mode, phase, phenom)
		var st := String(pet.state)
		var door: Vector2 = host._facility_door(String(pet.facility))
		var base := Vector2(pet.base_pos)
		if not allow and st != "inside":
			st = "hurry_home"
			pet.state = st
		if st == "inside":
			pet.alpha = 0.0
			pet.pos = door
			if allow:
				pet.state = "exit_door"
				pet.alpha = 0.05
		elif st == "hurry_home":
			var pos := Vector2(pet.pos)
			pet.facing = 1 if door.x >= pos.x else -1
			pos.x = move_toward(pos.x, door.x, 52.0 * dt)
			pos.y = move_toward(pos.y, door.y, 26.0 * dt)
			pet.pos = pos
			if absf(door.x - pos.x) <= 4.0:
				pet.alpha = move_toward(float(pet.alpha), 0.0, dt * 3.6)
				if float(pet.alpha) <= 0.02:
					pet.alpha = 0.0
					pet.pos = door
					pet.state = "inside"
		elif st == "exit_door":
			var pos := Vector2(pet.pos)
			pet.facing = 1 if base.x >= pos.x else -1
			pos.x = move_toward(pos.x, base.x, 26.0 * dt)
			pos.y = move_toward(pos.y, base.y, 18.0 * dt)
			pet.pos = pos
			pet.alpha = move_toward(float(pet.alpha), 1.0, dt * 2.5)
			if pos.distance_to(base) <= 2.0 and float(pet.alpha) >= 0.98:
				pet.pos = base
				pet.alpha = 1.0
				pet.state = "nap" if String(pet.kind) == "cat" else "trot"
		else:
			pet.alpha = 1.0
			var kind := String(pet.kind)
			if kind == "cat":
				# Ginger cat naps gently, prowls under eaves, or playfully pounces at spring petals/fireflies!
				var chase_air = (host.season == 0 and mode == "clear") or phenom == "fireflies"
				var prowl = sin(host.elapsed * 0.48 + float(pet.phase))
				if chase_air and absf(sin(host.elapsed * 0.9 + float(pet.phase))) > 0.88:
					pet.pos = Vector2(base.x + prowl * 7.0, base.y - absf(sin(host.elapsed * 7.5)) * 2.5)
					pet.facing = 1 if prowl >= 0.0 else -1
					pet.state = "prowl"
				elif absf(prowl) > 0.72 and float(pet.get("hover_react", 0.0)) <= 0.0:
					var nx: float = base.x + float(prowl) * 5.0
					pet.facing = 1 if nx >= float(Vector2(pet.pos).x) else -1
					pet.pos = Vector2(nx, base.y)
					pet.state = "prowl"
				else:
					pet.pos = Vector2(Vector2(pet.pos).x, base.y)
					pet.state = "nap"
			else:
				# Shiba Inu trots playfully around the children
				var sway: float = sin(float(host.elapsed) * 1.15 + float(pet.phase)) * 14.0
				var target_x: float = base.x + sway
				pet.facing = 1 if cos(host.elapsed * 1.15 + float(pet.phase)) >= 0.0 else -1
				pet.pos = Vector2(target_x, base.y)
				pet.state = "trot"


static func step_watchman(host: Control, dt: float) -> void:
	if host.watchman.is_empty():
		return
	var keys: Array[String] = host._door_keys()
	if keys.size() < 2:
		return
	var mode: String = host.weather_mode()
	var phase: String = host.time_phase()
	var phenom: String = host.active_phenomenon()
	var allow: bool = host._watchman_allowed_out(mode, phase)
	var min_x = float(host.anchors[keys[0]].door.x)
	var max_x = float(host.anchors[keys[-1]].door.x)
	var st = String(host.watchman.state)
	if not allow and st != "inside":
		st = "hurry_home"
		host.watchman.state = st
	if st == "inside":
		host.watchman.alpha = 0.0
		if allow:
			host.watchman.state = "patrol"
			host.watchman.x = float(host.anchors[keys[0]].door.x)
			host.watchman.facing = 1
	elif st == "hurry_home":
		var near_k: String = host._nearest_door_key(float(host.watchman.x))
		var target_x = float(host.anchors[near_k].door.x) if not near_k.is_empty() else min_x
		var dx = target_x - float(host.watchman.x)
		host.watchman.facing = 1 if dx >= 0.0 else -1
		host.watchman.x = move_toward(float(host.watchman.x), target_x, 48.0 * dt)
		if absf(target_x - float(host.watchman.x)) <= 4.0:
			host.watchman.alpha = move_toward(float(host.watchman.alpha), 0.0, dt * 3.0)
			if float(host.watchman.alpha) <= 0.02:
				host.watchman.alpha = 0.0
				host.watchman.state = "inside"
	elif st == "clap_pause":
		host.watchman.alpha = move_toward(float(host.watchman.alpha), 1.0, dt * 2.0)
		host.watchman.timer = float(host.watchman.timer) - dt
		host.watchman.clap_phase = float(host.watchman.clap_phase) + dt * (8.5 if phenom == "blood_moon" else 5.0)
		if float(host.watchman.timer) <= 0.0:
			host.watchman.state = "patrol"
	elif st in ["admire", "awe_blood_moon"]:
		host.watchman.alpha = move_toward(float(host.watchman.alpha), 1.0, dt * 2.0)
		host.watchman.timer = float(host.watchman.timer) - dt
		host.watchman.clap_phase = float(host.watchman.clap_phase) + dt * (7.0 if st == "awe_blood_moon" else 0.0)
		if float(host.watchman.timer) <= 0.0 or not (phenom in ["meteors", "blood_moon", "full_moon"]):
			host.watchman.state = "patrol"
	else:
		host.watchman.alpha = move_toward(float(host.watchman.alpha), 1.0, dt * 1.8)
		host.watchman.x = float(host.watchman.x) + float(host.watchman.facing) * float(host.watchman.speed) * dt
		if float(host.watchman.x) >= max_x:
			host.watchman.facing = -1
		elif float(host.watchman.x) <= min_x:
			host.watchman.facing = 1
		if phenom in ["meteors", "blood_moon"] and host._rng.randf() < dt * 0.25:
			host.watchman.state = "awe_blood_moon" if phenom == "blood_moon" else "admire"
			host.watchman.timer = 2.4
			host.watchman.clap_phase = 0.0
		elif host._rng.randf() < dt * (0.28 if phenom == "blood_moon" else 0.16):
			host.watchman.state = "clap_pause"
			host.watchman.timer = 1.4
			host.watchman.clap_phase = 0.0


static func is_resident_working(host: Control, role_name: String) -> bool:
	for r in host.residents:
		if String(r.role) == role_name:
			return String(r.state) == "work" and float(r.alpha) > 0.8
	return false


static func step_particles(host: Control, dt: float) -> void:
	var sched = Calendar.night_schedule(host.minute, 0.5)
	var hearth_on := float(sched.forge_hearth)
	var cold_boost = 1.0 + clampf((8.0 - host.temperature) / 14.0, 0.0, 1.0) * 0.95 + host.snow_depth * 0.5
	var w_mode: String = host.weather_mode()
	var phenom: String = host.active_phenomenon()

	if host.anchors.has("forge") and host.anchors.forge.has("chimney"):
		var rate = (0.65 + 3.0 * hearth_on) * cold_boost
		if host._rng.randf() < dt * rate:
			var ch: Vector2 = host.anchors.forge.chimney
			host.particles.append({
				"kind": "smoke",
				"pos": ch + Vector2(host._rng.randf_range(-2.0, 2.0), 0.0),
				"vel": Vector2(host.wind * 12.0 + host._rng.randf_range(-2.0, 4.0), -host._rng.randf_range(8.5, 14.5)),
				"life": 0.0, "max_life": host._rng.randf_range(1.2, 2.2),
				"size": host._rng.randf_range(2.0, 3.6 + cold_boost * 0.5),
			})
	if host.anchors.has("camp") and host.anchors.camp.has("chimney"):
		var hq_fire := 0.25 if String(sched.phase) == "late_night" else 1.0
		var hq_rate = (1.0 + (1.5 if host.season == 3 or host.temperature < 6.0 else 0.35)) * hq_fire
		if host._rng.randf() < dt * hq_rate:
			var ch: Vector2 = host.anchors.camp.chimney
			host.particles.append({
				"kind": "hq_smoke",
				"pos": ch + Vector2(host._rng.randf_range(-1.5, 1.5), 0.0),
				"vel": Vector2(host.wind * 10.0 + host._rng.randf_range(-1.5, 2.5), -host._rng.randf_range(7.0, 11.5)),
				"life": 0.0, "max_life": host._rng.randf_range(1.3, 2.2),
				"size": host._rng.randf_range(2.0, 3.2 + (0.8 if host.season == 3 else 0.0)),
			})
	if host.camp_level >= 12 and host.anchors.has("roster") and host.anchors.roster.has("steam"):
		if host._rng.randf() < dt * 2.0 * cold_boost:
			var st_pt: Vector2 = host.anchors.roster.steam
			host.particles.append({
				"kind": "steam",
				"pos": st_pt + Vector2(host._rng.randf_range(-3.0, 3.0), 0.0),
				"vel": Vector2(host.wind * 6.0 + host._rng.randf_range(-1.5, 1.5), -host._rng.randf_range(6.0, 10.0)),
				"life": 0.0, "max_life": host._rng.randf_range(0.9, 1.6),
				"size": 2.5,
			})

	if is_resident_working(host, "blacksmith") and host.anchors.has("forge") and host.anchors.forge.has("anvil"):
		if floori(host.elapsed * 2.4) > floori((host.elapsed - dt) * 2.4):
			var anv: Vector2 = host.anchors.forge.anvil + Vector2(-4.0, -7.0)
			for _s in range(4):
				host.particles.append({
					"kind": "spark", "pos": anv,
					"vel": Vector2(host._rng.randf_range(-22.0, 16.0), -host._rng.randf_range(16.0, 30.0)),
					"life": 0.0, "max_life": host._rng.randf_range(0.28, 0.48), "size": 1.5,
				})
	if is_resident_working(host, "fighter_a") and host.anchors.has("pvp") and host.anchors.pvp.has("stage_cx"):
		if floori(host.elapsed * 1.45) > floori((host.elapsed - dt) * 1.45):
			var clash = Vector2(float(host.anchors.pvp.stage_cx), float(host.anchors.pvp.stage_y) - 9.0)
			for _c in range(3):
				host.particles.append({
					"kind": "clash", "pos": clash,
					"vel": Vector2(host._rng.randf_range(-16.0, 16.0), -host._rng.randf_range(10.0, 20.0)),
					"life": 0.0, "max_life": 0.25, "size": 1.5,
				})

	if is_resident_working(host, "snow_shoveler") and host.anchors.has("camp"):
		if floori(host.elapsed * 1.3) > floori((host.elapsed - dt) * 1.3):
			var sp = Vector2(float(host.anchors.camp.door.x) + 27.0, float(host.anchors.camp.ground_y) - 3.0)
			for _n in range(3):
				host.particles.append({
					"kind": "snow_puff", "pos": sp,
					"vel": Vector2(host._rng.randf_range(6.0, 18.0), -host._rng.randf_range(10.0, 20.0)),
					"life": 0.0, "max_life": 0.36, "size": 1.5,
				})
	if is_resident_working(host, "snow_child") and host.anchors.has("camp"):
		if floori(host.elapsed * 0.9) > floori((host.elapsed - dt) * 0.9):
			var sc = Vector2(float(host.anchors.camp.door.x) - 21.0, float(host.anchors.camp.ground_y) - 5.0)
			host.particles.append({
				"kind": "snow_puff", "pos": sc,
				"vel": Vector2(host._rng.randf_range(10.0, 20.0), -host._rng.randf_range(14.0, 22.0)),
				"life": 0.0, "max_life": 0.42, "size": 2.0,
			})
	if host.season == 2 and is_resident_working(host, "leaf_sweeper") and host.anchors.has("camp"):
		if floori(host.elapsed * 1.5) > floori((host.elapsed - dt) * 1.5):
			var lp = Vector2(float(host.anchors.camp.door.x) + 19.0, float(host.anchors.camp.ground_y) - 2.0)
			for _l in range(3):
				host.particles.append({
					"kind": "autumn_leaf", "pos": lp,
					"vel": Vector2(host._rng.randf_range(-16.0, -5.0) + host.wind * 8.0, -host._rng.randf_range(8.0, 17.0)),
					"life": 0.0, "max_life": 0.45, "size": 1.5,
				})

	if host.wetness >= 0.22 and w_mode == "clear":
		if floori(host.elapsed * 2.2) > floori((host.elapsed - dt) * 2.2):
			for c in host.commuters:
				if String(c.archetype) == "child" and String(c.state) == "walk" and float(c.alpha) > 0.7:
					for _w in range(2):
						host.particles.append({
							"kind": "splash",
							"pos": Vector2(float(c.x), float(c.y) - 1.0),
							"vel": Vector2(host._rng.randf_range(-12.0, 12.0), -host._rng.randf_range(12.0, 20.0)),
							"life": 0.0, "max_life": 0.30, "size": 1.5,
						})
					break

	if (host.temperature <= 2.0 or host.weather_id == 14) and w_mode != "severe":
		if floori(host.elapsed * 0.9) > floori((host.elapsed - dt) * 0.9):
			for c in host.commuters:
				if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.6:
					var head_off := 7.0 if String(c.archetype) == "child" else 9.0
					host.particles.append({
						"kind": "breath_puff",
						"pos": Vector2(float(c.x) + float(c.get("facing", 1.0)) * 2.5, float(c.y) - head_off),
						"vel": Vector2(float(c.get("facing", 1.0)) * 4.0 + host.wind * 6.0, -7.0),
						"life": 0.0, "max_life": 0.72, "size": 1.6,
					})
					break

	if host.has_phenomenon("fireflies") and host.size.x > 40.0 and host.size.y > 40.0:
		if host._rng.randf() < dt * 3.8:
			var gy = host.size.y - 26.0
			if host.anchors.has("camp"):
				gy = float(host.anchors.camp.ground_y)
			host.particles.append({
				"kind": "firefly",
				"pos": Vector2(host._rng.randf_range(24.0, maxf(48.0, host.size.x - 24.0)), gy - host._rng.randf_range(6.0, 34.0)),
				"vel": Vector2(host._rng.randf_range(-8.0, 8.0) + host.wind * 5.0, host._rng.randf_range(-4.0, 4.0)),
				"life": 0.0, "max_life": host._rng.randf_range(1.6, 2.8), "size": 2.0,
				"phase": host._rng.randf_range(0.0, TAU),
			})

	if not phenom.is_empty():
		var sparkle_freq := 1.8 if phenom == "rainbow" else 1.0
		if floori(host.elapsed * sparkle_freq) > floori((host.elapsed - dt) * sparkle_freq):
			var reactors: Array[Vector2] = []
			for r in host.residents:
				if String(r.state) in ["admire", "chase_fireflies", "awe_blood_moon"] and float(r.alpha) > 0.6:
					var h_off := 11.0 if String(r.archetype) == "child" else 15.0
					reactors.append(Vector2(r.pos) - Vector2(0.0, h_off))
			for c in host.commuters:
				if String(c.state) in ["admire", "chase_fireflies", "awe_blood_moon"] and float(c.alpha) > 0.6:
					var h_off := 11.0 if String(c.archetype) == "child" else 15.0
					reactors.append(Vector2(float(c.x), float(c.y) - h_off))
			if not reactors.is_empty():
				var chosen = reactors[host._rng.randi() % reactors.size()]
				var w_col := GOLD
				if phenom == "rainbow":
					w_col = RAINBOW_SPARK_COLORS[host._rng.randi() % RAINBOW_SPARK_COLORS.size()]
				elif phenom == "blood_moon":
					w_col = Color("e85d4a")
				elif phenom == "fireflies":
					w_col = Color("d9f482")
				elif phenom == "meteors":
					w_col = Color("cfe4ff")
				host.particles.append({
					"kind": "wonder_sparkle",
					"pos": chosen,
					"vel": Vector2(host._rng.randf_range(-2.5, 2.5), -7.0),
					"life": 0.0, "max_life": 0.95, "size": 2.0, "col": w_col,
				})

	var alive: Array[Dictionary] = []
	for p in host.particles:
		p.life = float(p.life) + dt
		if float(p.life) < float(p.max_life):
			var k := String(p.kind)
			if k == "firefly":
				var ph = float(p.get("phase", 0.0)) + host.elapsed * 3.0
				p.pos = Vector2(p.pos) + (Vector2(p.vel) + Vector2(sin(ph) * 6.0, cos(ph * 1.3) * 5.0)) * dt
			else:
				p.pos = Vector2(p.pos) + Vector2(p.vel) * dt
				if k in ["spark", "snow_puff", "autumn_leaf", "splash"]:
					p.vel = Vector2(p.vel) + Vector2(0.0, 42.0 if k == "autumn_leaf" else 62.0) * dt
			alive.append(p)
	host.particles = alive
