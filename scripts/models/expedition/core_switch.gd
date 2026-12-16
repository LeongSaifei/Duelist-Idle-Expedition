extends RefCounted
## Development override, sampled when a run starts. Never switch a live run.
static func enabled() -> bool:
	return OS.get_environment("DUELIST_BATTLE_CORE").strip_edges().to_lower() != "legacy"
