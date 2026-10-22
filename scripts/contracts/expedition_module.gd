extends RefCounted
## PvE owner supplies selections, validation and combat. Defaults stay unavailable.
signal preparation_changed(stage: String, team: String, valid: bool, reason: String)
signal activity_changed(title: String, description: String, fraction: float)
signal activity_cleared
signal availability_changed(available: bool)

func is_available() -> bool:
	return false

func preparation() -> Dictionary:
	return {"stage": "尚未选择关卡", "team": "尚未选择队伍", "valid": false, "reason": "远征功能暂未开放。"}

func request_stage_selection() -> void:
	pass

func request_team_selection() -> void:
	pass

func request_start() -> void:
	pass

func reset_session() -> void:
	pass
