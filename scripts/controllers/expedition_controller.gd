extends RefCounted
## Adapter for the existing UI signals. No stage, reward or battle rules live here.
const Module = preload("res://scripts/contracts/expedition_module.gd")
var provider: Module
var page: VBoxContainer
var status: Control

func _init(preparation_page: VBoxContainer, floating_status: Control) -> void:
	page = preparation_page
	status = floating_status

func bind_provider(value: Module) -> void:
	unbind_provider()
	if value == null:
		return
	provider = value
	page.stage_selection_requested.connect(provider.request_stage_selection)
	page.stage_location_requested.connect(provider.request_stage)
	page.team_selection_requested.connect(provider.request_team_selection)
	page.start_requested.connect(provider.request_start)
	page.abort_requested.connect(provider.abort_run)
	page.settle_action_requested.connect(_on_settle_action)
	page.battle_pause_toggled.connect(provider.toggle_pause)
	page.battle_speed_requested.connect(provider.set_playback_speed)
	provider.preparation_changed.connect(page.set_preparation)
	provider.activity_changed.connect(status.set_activity)
	provider.activity_cleared.connect(status.clear_activity)
	provider.availability_changed.connect(_availability_changed)
	provider.map_changed.connect(page.set_map)
	provider.battle_changed.connect(page.set_battle)
	_availability_changed(provider.is_available())

## 结算面板的操作。页面只发一个字符串，动作怎么落地由这一层决定，
## 免得页面知道 provider 有哪几个方法。
func _on_settle_action(action: String) -> void:
	if provider == null:
		return
	match action:
		"team":
			page.team_selection_requested.emit()
		"retry":
			provider.settle_retry()
		"next":
			provider.settle_next()
		_:
			provider.settle_map()


func _availability_changed(available: bool) -> void:
	page.set_provider_available(available)

	if available:
		var data: Dictionary = provider.preparation()
		page.set_preparation(data.stage, data.team, data.valid, data.reason)
		var map_data: Dictionary = provider.map_presentation()
		page.set_map(map_data.get("texture"), map_data.get("locations", []), str(map_data.get("selected_id", "")))
	else:
		status.clear_activity()
		page.set_battle({})

func reset_session() -> void:
	if provider != null:
		# The catalogue can stay identical across saves while the playable frontier moves.
		# Discard the old browsing camera before the provider publishes the new session.
		page.set_map(null, [], "")
		provider.reset_session()
		var map_data: Dictionary = provider.map_presentation()
		page.set_map(map_data.get("texture"), map_data.get("locations", []), str(map_data.get("selected_id", "")))
	page.reset_preparation()
	status.clear_activity()
	page.set_battle({})

func unbind_provider() -> void:
	if provider != null:
		for pair in [[page.stage_selection_requested, provider.request_stage_selection],
			[page.stage_location_requested, provider.request_stage], [provider.map_changed, page.set_map],
			[provider.battle_changed, page.set_battle],
			[page.team_selection_requested, provider.request_team_selection], [page.start_requested, provider.request_start],
			[page.abort_requested, provider.abort_run],
			[page.settle_action_requested, _on_settle_action],
			[page.battle_pause_toggled, provider.toggle_pause],
			[page.battle_speed_requested, provider.set_playback_speed],
			[provider.preparation_changed, page.set_preparation], [provider.activity_changed, status.set_activity],
			[provider.activity_cleared, status.clear_activity], [provider.availability_changed, _availability_changed]]:
			if pair[0].is_connected(pair[1]):
				pair[0].disconnect(pair[1])
	provider = null
	page.set_provider_available(false)
	status.clear_activity()
	page.set_battle({})
