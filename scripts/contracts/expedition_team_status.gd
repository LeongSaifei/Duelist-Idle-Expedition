extends RefCounted
## Shared display state for a team's battle snapshot.

const Glossary = preload("res://scripts/contracts/glossary.gd")

enum Kind { IDLE, STAGE, FAILED }


static func kind(snapshot: Dictionary) -> Kind:
	if snapshot.is_empty() or snapshot.get("phase", "") == "deploy":
		return Kind.IDLE
	var settlement: Dictionary = snapshot.get("settlement", {})
	if not settlement.is_empty():
		if not bool(settlement.get("won", false)):
			return Kind.FAILED
		return Kind.STAGE if bool(settlement.get("auto", false)) else Kind.IDLE
	return Kind.STAGE if not bool(snapshot.get("finished", false)) else Kind.IDLE


static func label(snapshot: Dictionary) -> String:
	match kind(snapshot):
		Kind.STAGE:
			return String(snapshot.get("stage_name", GameText.battle_ui("expedition_provider.stage_name")))
		Kind.FAILED:
			return Glossary.team_status("defeated")
	return Glossary.team_status("idle")


static func is_fighting(snapshot: Dictionary) -> bool:
	return kind(snapshot) == Kind.STAGE and not snapshot.has("settlement")
