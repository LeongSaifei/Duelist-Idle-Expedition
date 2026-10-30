extends SceneTree
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
const EXPECTED := "9bf8e0aa583920d2663f14a7484b297ba8a6f5fd66bbd951010d01de3719aacc"
const EXPECTED_PROTOCOL := "86a9a25f4638aa5331f0b80c4a127e42c629f4ac0249037a9d4623b53d7d6c9e"
func _initialize() -> void:
	var cfg: Dictionary = Config.load_file("res://tests/fixtures/point_circle/hardest_8v12.json")
	if not cfg.errors.is_empty(): push_error(str(cfg.errors)); quit(1); return
	var sim = Sim.new()
	var errors: Array = sim.start(cfg.data.map, cfg.data.placements, cfg.data.classes, cfg.data.options)
	if not errors.is_empty(): push_error(str(errors)); quit(1); return
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256)
	var protocol_hash := HashingContext.new(); protocol_hash.start(HashingContext.HASH_SHA256)
	var times: Array = []
	for _i in range(600):
		var began := Time.get_ticks_usec(); sim.step(); times.append(Time.get_ticks_usec()-began)
		var snapshot: Dictionary = sim.snapshot()
		var events: Array = sim.drain_events()
		protocol_hash.update(var_to_bytes([snapshot, events]))
		# The achievement protocol added this field; the original v28 oracle still
		# checks every pre-existing state/event value, without changing its digest.
		snapshot.erase("draw_reason")
		for event in events:
			if event.get("type") == "result":
				event.erase("draw_reason")
		hash.update(var_to_bytes([snapshot, events]))
	var digest := hash.finish().hex_encode()
	var protocol_digest := protocol_hash.finish().hex_encode()
	var reasons_ok := _check_draw_reason(0.0, "timeout") and _check_draw_reason(10.0, "wipe")
	var passed := digest == EXPECTED and protocol_digest == EXPECTED_PROTOCOL and reasons_ok
	var result := {"ticks":600,"digest":digest,"expected":EXPECTED,"protocol_digest":protocol_digest,"expected_protocol":EXPECTED_PROTOCOL,"passed":passed,"step_us":times,"godot":Engine.get_version_info()}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):FileAccess.open(arg.substr(6),FileAccess.WRITE).store_string(JSON.stringify(result))
	if digest != EXPECTED:push_error("V28_DIGEST_MISMATCH "+digest);quit(1);return
	if protocol_digest != EXPECTED_PROTOCOL:push_error("V28_PROTOCOL_DIGEST_MISMATCH "+protocol_digest);quit(1);return
	if not reasons_ok:quit(1);return
	print("V28_RELOCATION_DIGEST_OK ",digest);quit(0)


func _check_draw_reason(damage: float, expected: String) -> bool:
	var map := {"id": "draw_protocol", "name": "Draw protocol", "width": 4, "height": 1,
		"deployment": ["1002"], "terrain": ["...."]}
	var placements := [{"id": "red", "team": "red", "class_id": "warrior", "position": Vector2(0.5, 0.5)},
		{"id": "blue", "team": "blue", "class_id": "warrior", "position": Vector2(3.5, 0.5)}]
	var definitions: Dictionary = Config.classes()
	definitions.warrior.merge({"hp": 1.0, "damage": damage, "range": 5.0, "windup": 0.0}, true)
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {"timeout": 0.05})
	if not errors.is_empty():
		push_error("DRAW_PROTOCOL_CONFIG: " + str(errors))
		return false
	for _tick in range(10):
		sim.step()
	var results := 0
	for event in sim.drain_events():
		if event.get("type") == "result":
			results += 1
			if event.get("result") != "draw" or event.get("draw_reason") != expected:
				push_error("DRAW_PROTOCOL_EVENT: " + str(event))
				return false
	if results != 1 or sim.get_result() != "draw" or sim.get_draw_reason() != expected or sim.snapshot().get("draw_reason") != expected:
		push_error("DRAW_PROTOCOL_STATE: " + expected)
		return false
	sim.start(map, placements, definitions, {"timeout": 0.05})
	if sim.get_draw_reason() != "" or sim.snapshot().get("draw_reason") != "":
		push_error("DRAW_PROTOCOL_RESET")
		return false
	return true
