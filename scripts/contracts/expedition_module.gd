extends RefCounted
## PvE owner supplies selections, validation and combat. Defaults stay unavailable.
signal preparation_changed(stage: String, team: String, valid: bool, reason: String)
signal activity_changed(title: String, description: String, fraction: float)
signal activity_cleared
signal availability_changed(available: bool)
signal map_changed(texture: Texture2D, locations: Array, selected_id: String)
## 战斗快照：PvE 侧推送"可供渲染的一帧"，空字典表示当前没有战斗（回到地图）。
signal battle_changed(snapshot: Dictionary)
## 挂机标签栏：rows 是每个挂机位的一行摘要，active 是当前正在显示的位子下标。
## 位子可以有好几个，但**同一时刻只有一个摊在屏幕上**，其余折叠成标签。
signal squads_changed(rows: Array, active: int)

func is_available() -> bool:
	return false

func preparation() -> Dictionary:
	return {"stage": "尚未选择关卡", "team": "尚未选择队伍", "valid": false, "reason": "远征功能暂未开放。"}

func request_stage_selection() -> void:
	pass

## Locations: {id, label, position: Vector2 in 0..1, available, reason}.
func map_presentation() -> Dictionary:
	return {"texture": null, "locations": [], "selected_id": ""}

func request_stage(id: String) -> void:
	request_stage_selection()


## 同时能开几个挂机、每个位子现在什么样。默认实现：一个都没有。
func squads() -> Array:
	return []


## 切到第几个挂机位（只换"看哪一个"，不打断战斗）。
func select_squad(index: int) -> void:
	pass

func request_team_selection() -> void:
	pass

func request_start() -> void:
	pass

## 中止正在进行的远征并回到地图（不发奖励）。默认实现什么都不做，
## 返回 true 表示"确实停掉了一场正在运行的远征"。
func abort_run() -> bool:
	return false


## 结算面板上的三个出口。默认实现退回地图，免得别的模块接入时按钮点了没反应。
func settle_map() -> void:
	pass

func settle_retry() -> void:
	pass

func settle_next() -> void:
	pass

func reset_session() -> void:
	pass
