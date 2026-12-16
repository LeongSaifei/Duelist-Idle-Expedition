extends RefCounted
## Development override, sampled when a run starts. Never switch a live run.
static func enabled() -> bool:
	return OS.get_environment("DUELIST_BATTLE_CORE").strip_edges().to_lower() != "legacy"


static func save_path(default_path: String) -> String:
	if OS.get_environment("DUELIST_BATTLE_TEST") != "1":
		return default_path
	return "user://battle_test_v2.json" if enabled() else "user://battle_test_legacy.json"
