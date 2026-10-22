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
	page.team_selection_requested.connect(provider.request_team_selection)
	page.start_requested.connect(provider.request_start)
	provider.preparation_changed.connect(page.set_preparation)
	provider.activity_changed.connect(status.set_activity)
	provider.activity_cleared.connect(status.clear_activity)
	provider.availability_changed.connect(_availability_changed)
	_availability_changed(provider.is_available())

func _availability_changed(available: bool) -> void:
	page.set_provider_available(available)
	if available:
		var data: Dictionary = provider.preparation()
		page.set_preparation(data.stage, data.team, data.valid, data.reason)
	else:
		status.clear_activity()

func reset_session() -> void:
	if provider != null:
		provider.reset_session()
	page.reset_preparation()
	status.clear_activity()

func unbind_provider() -> void:
	if provider != null:
		for pair in [[page.stage_selection_requested, provider.request_stage_selection],
			[page.team_selection_requested, provider.request_team_selection], [page.start_requested, provider.request_start],
			[provider.preparation_changed, page.set_preparation], [provider.activity_changed, status.set_activity],
			[provider.activity_cleared, status.clear_activity], [provider.availability_changed, _availability_changed]]:
			if pair[0].is_connected(pair[1]):
				pair[0].disconnect(pair[1])
	provider = null
	page.set_provider_available(false)
	status.clear_activity()
