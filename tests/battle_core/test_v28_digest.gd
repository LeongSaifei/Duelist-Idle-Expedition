extends SceneTree
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
const EXPECTED := "9bf8e0aa583920d2663f14a7484b297ba8a6f5fd66bbd951010d01de3719aacc"
func _initialize() -> void:
	var cfg: Dictionary = Config.load_file("res://tests/fixtures/point_circle/hardest_8v12.json")
	if not cfg.errors.is_empty(): push_error(str(cfg.errors)); quit(1); return
	var sim = Sim.new()
	var errors: Array = sim.start(cfg.data.map, cfg.data.placements, cfg.data.classes, cfg.data.options)
	if not errors.is_empty(): push_error(str(errors)); quit(1); return
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256)
	var times: Array = []
	for _i in range(600):
		var began := Time.get_ticks_usec(); sim.step(); times.append(Time.get_ticks_usec()-began)
		hash.update(var_to_bytes([sim.snapshot(),sim.drain_events()]))
	var digest := hash.finish().hex_encode()
	var result := {"ticks":600,"digest":digest,"expected":EXPECTED,"passed":digest==EXPECTED,"step_us":times,"godot":Engine.get_version_info()}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):FileAccess.open(arg.substr(6),FileAccess.WRITE).store_string(JSON.stringify(result))
	if digest != EXPECTED:push_error("V28_DIGEST_MISMATCH "+digest);quit(1);return
	print("V28_RELOCATION_DIGEST_OK ",digest);quit(0)
