extends SceneTree

## Regression: wall/map shared faces must not become zero-width corridors.
## Covers all four orientations, exact detour length, attack queries and the
## reported normal 7x10 fixture for 600 ticks twice (independent border oracle).

const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
const Terrain = preload("res://scripts/battle_core/point_circle/terrain.gd")
var failures: Array = []
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)
func turn(p: Vector2, n: int) -> Vector2:
	for i in range(n): p = Vector2(5.0 - p.y, p.x)
	return p
func unit(p: Vector2) -> Dictionary:
	return {"position":p,"move_speed":1.5,"range":0.15,"hurt_shape":"circle","hurt_radius":0.3,"body_size":Vector2(0.6,0.6)}
func _initialize() -> void:
	for n in range(4):
		var rows: Array = [".....",".....",".....",".....","....."]
		for y in range(2,5):
			var c := turn(Vector2(2.5,y+0.5),n)
			var line: String = rows[int(c.y)]
			rows[int(c.y)] = line.substr(0,int(c.x))+"#"+line.substr(int(c.x)+1)
		var t = Terrain.new()
		t.configure({"width":5,"height":5,"terrain":rows})
		t.prepare_navigation([Vector2.ZERO])
		var a := turn(Vector2(1.5,4.5),n)
		var b := turn(Vector2(3.5,4.5),n)
		check(not t.position_clear(turn(Vector2(2.5,5),n)),"wall-backed border blocked/%d"%n)
		check(not t.segment_clear(turn(Vector2(1.5,5),n),turn(Vector2(3.5,5),n)),"no border bypass/%d"%n)
		check(t.segment_clear(turn(Vector2(0,0),n),turn(Vector2(5,0),n)),"open border legal/%d"%n)
		var route: Dictionary = t.route_to_point(unit(a),b)
		check(route.reachable and abs(route.distance-(2*sqrt(6.5)+1))<0.001,"point detours inland/%d: %s"%[n,str(route)])
		var attack: Dictionary = t.route_to_attack(unit(a),unit(b))
		check(attack.reachable and attack.distance>5.0,"attack detours inland/%d: %s"%[n,str(attack)])
		check(abs(t.distance_to_attack(unit(a),unit(b))-attack.distance)<0.001,"distance/path agreement/%d"%n)
		check(not t.route_to_point(unit(a),turn(Vector2(2.5,5),n)).reachable,"blocked border destination rejected/%d"%n)
		var previous := a
		for next in attack.path:
			check(t.segment_clear(previous,next),"attack segment safe/%d"%n)
			previous=next
		# Seal the same strip all the way to the opposite edge.
		for y in range(2):
			var c := turn(Vector2(2.5,y+0.5),n)
			var line: String = rows[int(c.y)]
			rows[int(c.y)] = line.substr(0,int(c.x))+"#"+line.substr(int(c.x)+1)
		t.configure({"width":5,"height":5,"terrain":rows})
		t.prepare_navigation([Vector2.ZERO])
		check(not t.route_to_point(unit(a),b).reachable,"sealed barrier unreachable/%d"%n)
	var first := fixture_run()
	var second := fixture_run()
	check(first == second,"normal 7x10 repeat determinism/600 ticks")
	var report := {"checks":checks,"failures":failures}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			FileAccess.open(arg.substr(6),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

# Independent grid-edge oracle: the map border over a wall cell is blocked.
# It deliberately does not call Terrain's clearance/visibility predicates.
func border_safe(a: Vector2, b: Vector2, map: Dictionary) -> bool:
	var w := float(map.width)
	var h := float(map.height)
	for p in [a,b]:
		if p.x < -0.00001 or p.y < -0.00001 or p.x > w+0.00001 or p.y > h+0.00001: return false
	for y in range(int(h)):
		for x in range(int(w)):
			if map.terrain[y][x] != "#": continue
			for n in range(4):
				var on_edge := false
				var aa := 0.0
				var bb := 0.0
				var lo := 0.0
				if n == 0 and y == int(h)-1:
					on_edge=abs(a.y-h)<0.00001 and abs(b.y-h)<0.00001
					aa=a.x; bb=b.x; lo=float(x)
				elif n == 1 and y == 0:
					on_edge=abs(a.y)<0.00001 and abs(b.y)<0.00001
					aa=a.x; bb=b.x; lo=float(x)
				elif n == 2 and x == 0:
					on_edge=abs(a.x)<0.00001 and abs(b.x)<0.00001
					aa=a.y; bb=b.y; lo=float(y)
				elif n == 3 and x == int(w)-1:
					on_edge=abs(a.x-w)<0.00001 and abs(b.x-w)<0.00001
					aa=a.y; bb=b.y; lo=float(y)
				if on_edge and max(aa,bb)>lo+0.00001 and min(aa,bb)<lo+1.0-0.00001: return false
	return true
func fixture_run() -> String:
	var cfg: Dictionary = Config.load_file("res://tools/battle_lab/fixtures/normal_7x10_6v10.json")
	check(cfg.errors.is_empty(),"normal fixture loads")
	var sim = Sim.new()
	check(sim.start(cfg.data.map,cfg.data.placements,cfg.data.classes,cfg.data.options).is_empty(),"normal fixture starts")
	var previous: Dictionary = {}
	for u in sim.snapshot().units: previous[u.id]=u.position
	var violations: Array = []
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	for tick in range(600):
		sim.step()
		var snapshot: Dictionary = sim.snapshot()
		for u in snapshot.units:
			if not border_safe(previous.get(u.id,u.position),u.position,cfg.data.map): violations.append([tick,u.id])
			previous[u.id]=u.position
		hash.update(var_to_bytes([snapshot,sim.drain_events()]))
	check(violations.is_empty(),"normal fixture 600 ticks no border bypass: %s"%str(violations))
	return hash.finish().hex_encode()
