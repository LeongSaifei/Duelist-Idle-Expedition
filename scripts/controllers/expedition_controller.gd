extends RefCounted
## Adapter for the existing UI signals. No stage, reward or battle rules live here.
##
## 多队之后这一层多了一件事：把"第几队"这个维度从 provider 的通道里带上带下。
## 每个队伍一个独立 provider 实例（信号签名保持单队时的样子），这里负责按队伍
## 分发到页面的 `set_*` 与底部的选中队伍。
const Module = preload("res://scripts/contracts/expedition_module.gd")
var providers: Array = []
var page: VBoxContainer
var status: Control

func _init(preparation_page: VBoxContainer, floating_status: Control) -> void:
	page = preparation_page
	status = floating_status


## 单队入口：保留给只接一队的旧调用点（测试、别的模块）。
func bind_provider(value: Module) -> void:
	bind_providers([value])


func bind_providers(list: Array) -> void:
	unbind_provider()
	if list.is_empty():
		return
	providers = list.duplicate()
	for i in providers.size():
		var provider: Module = providers[i]
		if provider == null:
			continue
		provider.preparation_changed.connect(_on_preparation.bind(i))
		provider.activity_changed.connect(_on_activity.bind(i))
		provider.activity_cleared.connect(_on_activity_cleared.bind(i))
		provider.availability_changed.connect(_on_availability.bind(i))
		provider.map_changed.connect(_on_map.bind(i))
		provider.battle_changed.connect(_on_battle.bind(i))
	page.stage_selection_requested.connect(_on_stage_selection)
	page.stage_location_requested.connect(_on_stage_location)
	page.team_selection_requested.connect(_on_team_selection)
	page.start_requested.connect(_on_start)
	page.abort_requested.connect(_on_abort)
	page.close_requested.connect(_on_close)
	page.settle_action_requested.connect(_on_settle_action)
	page.battle_pause_toggled.connect(_on_battle_pause_toggled)
	page.battle_speed_requested.connect(_on_battle_speed_requested)
	page.deployment_move_requested.connect(_on_deployment_move)
	page.deployment_bench_drop_requested.connect(_on_deployment_bench_drop)
	page.deployment_bench_quick_requested.connect(_on_deployment_bench_quick)
	page.deployment_recall_requested.connect(_on_deployment_recall)
	page.deployment_reset_requested.connect(_on_deployment_reset)
	page.deployment_confirm_requested.connect(_on_deployment_confirm)
	page.deployment_cancel_requested.connect(_on_deployment_cancel)
	page.battle_redeploy_requested.connect(_on_battle_redeploy)
	page.team_selected.connect(_on_team_selected)
	_refresh_each()
	var first: Module = providers[0]
	_on_availability(first.is_available(), 0)


func provider_at(index: int) -> Module:
	if index < 0 or index >= providers.size():
		return null
	return providers[index]


## 当前操作的那一队（底部选中的）。页面不持有 provider，只能问这一层。
func _active() -> Module:
	return provider_at(int(page.selected_team))


## 正在看的那一队；在地图上时退回选中队伍，避免"看地图时按撤退"没有对象。
func _viewing() -> Module:
	var index := int(page.viewing_team)
	if index < 0:
		index = int(page.selected_team)
	return provider_at(index)


func _refresh_each() -> void:
	for i in providers.size():
		var provider: Module = providers[i]
		if provider == null:
			continue
		_on_availability(provider.is_available(), i)
		if provider.is_available():
			var data: Dictionary = provider.preparation()
			page.set_preparation(str(data.stage), str(data.team), bool(data.valid), str(data.reason), i)
			var map_data: Dictionary = provider.map_presentation()
			page.set_map(map_data.get("texture"), map_data.get("locations", []), str(map_data.get("selected_id", "")), i)


func _on_preparation(stage_text: String, team_text: String, valid: bool, reason: String, team_index: int) -> void:
	page.set_preparation(stage_text, team_text, valid, reason, team_index)


func _on_activity(title: String, description: String, fraction: float, team_index: int) -> void:
	# 浮窗只有一行：只显示玩家正选中那一队的进度，另一队的变化在标签上提示。
	if team_index == int(page.selected_team):
		status.set_activity(title, description, fraction)


func _on_activity_cleared(team_index: int) -> void:
	if team_index == int(page.selected_team):
		status.clear_activity()


func _on_availability(available: bool, team_index: int) -> void:
	page.set_provider_available(available, team_index)
	if not available:
		page.set_battle({}, team_index)


func _on_map(texture: Texture2D, locations: Array, selected_id: String, team_index: int) -> void:
	page.set_map(texture, locations, selected_id, team_index)
	_sync_peer_maps(team_index)


## 一队开战/停战会改变另一队地图上"这一关还能不能点"（同关占用）。
## 而另一队的 provider 只在自己被操作时才推地图，所以这里顺手把它的地图也重推一次 ——
## 否则玩家切到二队会看到一队正在打的关还亮着，点下去才被拒。
## 只在 `_emit_map` 的几个时机触发（选关 / 开战 / 结算 / 重置），不是每帧。
func _sync_peer_maps(source: int) -> void:
	for i in providers.size():
		if i == source:
			continue
		var peer: Module = provider_at(i)
		if peer == null:
			continue
		var data: Dictionary = peer.map_presentation()
		page.set_map(data.get("texture"), data.get("locations", []), str(data.get("selected_id", "")), i)


func _on_battle(snapshot: Dictionary, team_index: int) -> void:
	page.set_battle(snapshot, team_index)


func _on_stage_selection() -> void:
	var provider := _active()
	if provider != null:
		provider.request_stage_selection()


func _on_stage_location(id: String) -> void:
	var provider := _active()
	if provider != null:
		provider.request_stage(id)


func _on_team_selection() -> void:
	var provider := _active()
	if provider != null:
		provider.request_team_selection()


func _on_start() -> void:
	var team_index := int(page.selected_team)
	var provider := _active()
	if provider == null:
		return
	provider.request_deploy()
	# 进入布阵（或测试 stub 直接开战）成功后把界面挪到这一队的战场。
	page.focus_team(team_index)


func _on_deployment_move(hero_id: String, cell: Vector2i) -> void:
	var provider := _viewing()
	if provider == null:
		return
	var res: Dictionary = provider.move_deployment(hero_id, cell)
	if not bool(res.get("ok", false)) and page.has_method("show_deployment_feedback"):
		var reason := String(res.get("reason", ""))
		if not reason.is_empty():
			page.show_deployment_feedback(reason)


func _on_deployment_bench_drop(hero_id: String, cell: Vector2i) -> void:
	var provider := _viewing()
	if provider == null:
		return
	var res: Dictionary = provider.deploy_bench_hero(hero_id, cell)
	if not bool(res.get("ok", false)) and page.has_method("show_deployment_feedback"):
		var reason := String(res.get("reason", ""))
		if not reason.is_empty():
			page.show_deployment_feedback(reason)


func _on_deployment_bench_quick(hero_id: String) -> void:
	var provider := _viewing()
	if provider == null:
		return
	var res: Dictionary = provider.quick_deploy_bench_hero(hero_id)
	if not bool(res.get("ok", false)) and page.has_method("show_deployment_feedback"):
		var reason := String(res.get("reason", ""))
		if not reason.is_empty():
			page.show_deployment_feedback(reason)


func _on_deployment_recall(hero_id: String) -> void:
	var provider := _viewing()
	if provider == null:
		return
	var res: Dictionary = provider.recall_deployed_hero(hero_id)
	if not bool(res.get("ok", false)) and page.has_method("show_deployment_feedback"):
		var reason := String(res.get("reason", ""))
		if not reason.is_empty():
			page.show_deployment_feedback(reason)


func _on_deployment_reset() -> void:
	var provider := _viewing()
	if provider != null:
		provider.reset_deployment()


func _on_deployment_confirm() -> void:
	var provider := _viewing()
	if provider != null:
		provider.confirm_deployment()


func _on_deployment_cancel() -> void:
	var provider := _viewing()
	if provider != null:
		provider.cancel_deployment()


func _on_battle_redeploy() -> void:
	var provider := _viewing()
	if provider != null:
		provider.redeploy_current()


func _on_abort() -> void:
	var provider := _viewing()
	if provider != null:
		provider.abort_run()


func _on_close() -> void:
	for provider in providers:
		if provider != null and not provider.abort_run():
			provider.return_to_map()


func _on_battle_pause_toggled() -> void:
	var provider := _viewing()
	if provider != null:
		provider.toggle_pause()


func _on_battle_speed_requested(speed: float) -> void:
	var provider := _viewing()
	if provider != null:
		provider.set_playback_speed(speed)

## 结算面板的操作。页面只发一个字符串，动作怎么落地由这一层决定，
## 免得页面知道 provider 有哪几个方法。
func _on_settle_action(action: String) -> void:
	var provider := _viewing()
	if provider == null:
		return
	match action:
		"team":
			# 去整备 = 离开结算面板。不先把倒计时掐掉，几秒后会在居所页后台又开一场，
			# 玩家回来发现"战报没了、体力一样的队伍打赢了一关"。
			var team := int(page.viewing_team)
			provider.return_to_map()
			if team >= 0:
				page._set_selected_team(team, true)
			page.team_selection_requested.emit()
		"retry":
			provider.settle_retry()
		"redeploy":
			provider.redeploy_current()
		"next":
			provider.settle_next()
		_:
			provider.settle_map()


func _on_team_selected(_team_index: int) -> void:
	# 切队伍时把浮窗换成那一队的进度：否则浮窗还停在上一条，看起来像卡住了。
	var provider := _active()
	if provider == null:
		return
	var data: Dictionary = provider.preparation()
	page.set_preparation(str(data.stage), str(data.team), bool(data.valid), str(data.reason), int(page.selected_team))


func reset_session() -> void:
	for i in providers.size():
		var provider: Module = providers[i]
		if provider == null:
			continue
		# The catalogue can stay identical across saves while the playable frontier moves.
		# Discard the old browsing camera before the provider publishes the new session.
		page.set_map(null, [], "", i)
		provider.reset_session()
		var map_data: Dictionary = provider.map_presentation()
		page.set_map(map_data.get("texture"), map_data.get("locations", []), str(map_data.get("selected_id", "")), i)
	page.reset_preparation()
	status.clear_activity()
	for i in providers.size():
		page.set_battle({}, i)


func unbind_provider() -> void:
	for i in providers.size():
		var provider: Module = providers[i]
		if provider == null:
			continue
		var pairs := [[provider.preparation_changed, _on_preparation],
			[provider.activity_changed, _on_activity],
			[provider.activity_cleared, _on_activity_cleared],
			[provider.availability_changed, _on_availability],
			[provider.map_changed, _on_map],
			[provider.battle_changed, _on_battle]]
		for pair in pairs:
			# 绑定过 .bind(i) 之后，可调用体已经不是方法本身，只能整条断开。
			for connection in pair[0].get_connections():
				if String(connection.callable.get_method()).begins_with(String(pair[1].get_method())):
					pair[0].disconnect(connection.callable)
	providers = []
	if page != null:
		for pair in [[page.stage_selection_requested, _on_stage_selection],
			[page.stage_location_requested, _on_stage_location],
			[page.team_selection_requested, _on_team_selection],
			[page.start_requested, _on_start], [page.abort_requested, _on_abort], [page.close_requested, _on_close],
			[page.settle_action_requested, _on_settle_action],
			[page.battle_pause_toggled, _on_battle_pause_toggled],
			[page.battle_speed_requested, _on_battle_speed_requested],
			[page.deployment_move_requested, _on_deployment_move],
			[page.deployment_bench_drop_requested, _on_deployment_bench_drop],
			[page.deployment_bench_quick_requested, _on_deployment_bench_quick],
			[page.deployment_recall_requested, _on_deployment_recall],
			[page.deployment_reset_requested, _on_deployment_reset],
			[page.deployment_confirm_requested, _on_deployment_confirm],
			[page.deployment_cancel_requested, _on_deployment_cancel],
			[page.battle_redeploy_requested, _on_battle_redeploy],
			[page.team_selected, _on_team_selected]]:
			if pair[0].is_connected(pair[1]):
				pair[0].disconnect(pair[1])
		page.set_provider_available(false)
	status.clear_activity()
	page.set_battle({})
