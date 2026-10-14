extends Control
const Data = preload("res://scripts/game_data.gd")
const Model = preload("res://scripts/game_model.gd")
const SaveStore = preload("res://scripts/save_store.gd")
const BattleView = preload("res://scripts/battle_view.gd")

const INK := Color("e5e8de")
const MUTED := Color("91a5a6")
const GOLD := Color("e9c481")
var model := Model.new()
var saves := SaveStore.new()
var battle: Control
var gold_label: Label
var wood_label: Label
var stage_label: Label
var status_label: Label
var camp_label: Label
var camp_income: Label
var camp_button: Button
var pause_button: Button
var speed_button: Button
var desktop_button: Button
var auto_button: CheckButton
var toast: Label
var save_label: Label
var history: RichTextLabel
var dashboard: HBoxContainer
var subtitle: Label
var footer: HBoxContainer
var cards := {}
var region_buttons: Array[Button] = []
var events: Array[String] = []
var compact := false
var normal_size := Vector2i(1280, 800)
var normal_position := Vector2i.ZERO
var save_clock := 0.0
var toast_clock := 0.0
var smoke := false
var failure_count := 0

func _ready() -> void:
	Engine.max_fps = 60
	smoke = OS.get_cmdline_user_args().has("--smoke-test")
	if smoke:
		saves = SaveStore.new("user://smoke_test_save.json")
	else:
		var restored := saves.read()
		if not restored.is_empty():
			model.state = restored
			var offline := model.apply_offline(int(Time.get_unix_time_from_system()))
			if offline.seconds >= 60:
				events.append("离线营地产出：+%d 金币 / +%d 木材（最多 8 小时）" % [offline.gold, offline.wood])
	model.begin_battle()
	_build_theme()
	_build_ui()
	model.changed.connect(_refresh)
	model.message.connect(_message)
	_refresh()
	get_tree().auto_accept_quit = false
	if DisplayServer.get_name() != "headless":
		get_window().min_size = Vector2i(1100, 740)
	if not saves.warning.is_empty():
		_message(saves.warning)
	elif events.size() > 0:
		_message(events.pop_back())
	else:
		_message("欢迎来到旅团。战斗会自动进行，试试升级成员或强化装备。")
	if smoke:
		call_deferred("_smoke_test")

func _build_theme() -> void:
	var game_theme := Theme.new()
	var chinese_font := SystemFont.new()
	chinese_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC", "sans-serif"])
	game_theme.default_font = chinese_font
	game_theme.default_font_size = 14
	game_theme.set_color("font_color", "Label", INK)
	game_theme.set_color("font_color", "Button", INK)
	game_theme.set_color("font_hover_color", "Button", Color("fff4d5"))
	game_theme.set_color("font_disabled_color", "Button", Color("63767a"))
	game_theme.set_stylebox("normal", "Button", _style("253c42", "3a5153", 6, 10, 7))
	game_theme.set_stylebox("hover", "Button", _style("385659", "83a69a", 6, 10, 7))
	game_theme.set_stylebox("pressed", "Button", _style("536956", "d8be88", 6, 10, 7))
	game_theme.set_stylebox("disabled", "Button", _style("1b2b32", "2e4247", 6, 10, 7))
	game_theme.set_stylebox("focus", "Button", _style("253c4200", "e9c481", 6, 10, 7))
	game_theme.set_stylebox("panel", "PanelContainer", _style("172b33", "30464a", 9, 14, 12))
	game_theme.set_color("font_color", "CheckButton", INK)
	game_theme.set_color("default_color", "RichTextLabel", MUTED)
	theme = game_theme

func _style(background: String, border: String, radius: int, horizontal: int, vertical: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(background)
	box.border_color = Color(border)
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	return box

func _label(value: String, font_size := 14, color := INK) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button

func _expand() -> Control:
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return space

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("0e1b23")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	root.add_child(header)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	header.add_child(brand)
	brand.add_child(_label("远征旅团", 27, GOLD))
	subtitle = _label("E X P E D I T I O N   G U I L D", 10, MUTED)
	brand.add_child(subtitle)
	header.add_child(_expand())
	gold_label = _label("", 19, GOLD)
	header.add_child(gold_label)
	wood_label = _label("", 19, Color("a5c895"))
	header.add_child(wood_label)
	var separator := VSeparator.new()
	header.add_child(separator)
	desktop_button = _button("桌面模式  ↘", _toggle_desktop)
	desktop_button.tooltip_text = "缩成置顶窗口，停靠在屏幕底部。Esc 返回完整窗口。"
	header.add_child(desktop_button)
	var save_button := _button("保存", func(): _save(true))
	save_button.name = "SaveButton"
	header.add_child(save_button)
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation", 10)
	root.add_child(route)
	stage_label = _label("", 16)
	route.add_child(stage_label)
	route.add_child(_expand())
	for i in range(Data.REGIONS.size()):
		var button := _button(Data.REGIONS[i].name, _select_region.bind(i))
		button.add_theme_font_size_override("font_size", 12)
		region_buttons.append(button)
		route.add_child(button)
	var view_panel := PanelContainer.new()
	view_panel.add_theme_stylebox_override("panel", _style("203d40", "4c6a65", 4, 3, 3))
	view_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view_panel.size_flags_stretch_ratio = 1.0
	root.add_child(view_panel)
	battle = BattleView.new()
	battle.name = "BattleView"
	battle.custom_minimum_size = Vector2(0, 210)
	battle.connect_model(model)
	view_panel.add_child(battle)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 12)
	root.add_child(toolbar)
	status_label = _label("", 14, Color("a5c895"))
	toolbar.add_child(status_label)
	toolbar.add_child(_expand())
	auto_button = CheckButton.new()
	auto_button.text = "自动推进"
	auto_button.tooltip_text = "关闭后重复挑战当前关卡；胜利后仍会自动继续战斗。"
	auto_button.button_pressed = model.state.auto_advance
	auto_button.toggled.connect(func(enabled): model.state.auto_advance = enabled)
	toolbar.add_child(auto_button)
	speed_button = _button("速度 ×1", _toggle_speed)
	toolbar.add_child(speed_button)
	pause_button = _button("暂停远征", _toggle_pause)
	toolbar.add_child(pause_button)
	dashboard = HBoxContainer.new()
	dashboard.add_theme_constant_override("separation", 12)
	root.add_child(dashboard)
	var squad_panel := PanelContainer.new()
	squad_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_panel.size_flags_stretch_ratio = 2.4
	dashboard.add_child(squad_panel)
	var squad := VBoxContainer.new()
	squad.add_theme_constant_override("separation", 10)
	squad_panel.add_child(squad)
	var squad_heading := HBoxContainer.new()
	squad.add_child(squad_heading)
	squad_heading.add_child(_label("旅团成员", 17, GOLD))
	squad_heading.add_child(_expand())
	squad_heading.add_child(_label("最多 4 人  ·  先上阵者优先承伤", 12, MUTED))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	squad.add_child(grid)
	for hero in Data.HEROES:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _style("1d333b", "344b50", 6, 10, 8))
		grid.add_child(card)
		var contents := VBoxContainer.new()
		contents.add_theme_constant_override("separation", 5)
		card.add_child(contents)
		var name_label := _label("", 15, Color(hero.color))
		name_label.tooltip_text = hero.role + "\n" + hero.skill + "：" + hero.detail
		contents.add_child(name_label)
		var stats_label := _label("", 11, MUTED)
		contents.add_child(stats_label)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 5)
		contents.add_child(actions)
		var level_button := _button("", _upgrade.bind(str(hero.id)))
		level_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		level_button.add_theme_font_size_override("font_size", 12)
		actions.add_child(level_button)
		var forge_button := _button("", _forge.bind(str(hero.id)))
		forge_button.add_theme_font_size_override("font_size", 12)
		actions.add_child(forge_button)
		var party_button := _button("", _party.bind(str(hero.id)))
		party_button.add_theme_font_size_override("font_size", 12)
		actions.add_child(party_button)
		cards[hero.id] = {"name": name_label, "stats": stats_label, "level": level_button, "forge": forge_button, "party": party_button}
	var camp_panel := PanelContainer.new()
	camp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_panel.size_flags_stretch_ratio = 1.0
	dashboard.add_child(camp_panel)
	var camp := VBoxContainer.new()
	camp.add_theme_constant_override("separation", 8)
	camp_panel.add_child(camp)
	camp_label = _label("", 17, GOLD)
	camp.add_child(camp_label)
	camp_income = _label("", 12, MUTED)
	camp.add_child(camp_income)
	camp_button = _button("", _camp_upgrade)
	camp.add_child(camp_button)
	camp.add_child(HSeparator.new())
	camp.add_child(_label("旅途手记", 13))
	history = RichTextLabel.new()
	history.custom_minimum_size = Vector2(0, 48)
	history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	history.add_theme_font_size_override("normal_font_size", 12)
	history.scroll_following = true
	camp.add_child(history)
	footer = HBoxContainer.new()
	root.add_child(footer)
	toast = _label("", 12, MUTED)
	toast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(toast)
	save_label = _label("本地自动存档  ·  原型 v0.1", 11, MUTED)
	footer.add_child(save_label)

func _process(delta: float) -> void:
	model.tick(delta)
	save_clock += delta
	toast_clock += delta
	if save_clock >= 10:
		save_clock = 0
		_save(false)
	if toast_clock > 12 and toast != null:
		toast.text = "营地持续产出资源  ·  离线收益上限 8 小时  ·  空格暂停 / Esc 返回完整窗口"

func _refresh() -> void:
	if gold_label == null:
		return
	gold_label.text = "金币  %s" % _number(int(model.state.gold))
	wood_label.text = "木材  %s" % _number(int(model.state.wood))
	stage_label.text = "%02d  /  %s     第 %d / 5 关" % [int(model.state.region) + 1, Data.REGIONS[int(model.state.region)].name, model.state.stage]
	status_label.text = ("●  " + model.status if model.running else "Ⅱ  远征已暂停") + "  ·  胜场 %d" % model.state.wins
	for i in range(region_buttons.size()):
		region_buttons[i].disabled = i > int(model.state.unlocked)
		region_buttons[i].text = ("◆ " if i == int(model.state.region) else "") + str(Data.REGIONS[i].name)
		region_buttons[i].tooltip_text = "返回本地区第 1 关" if i <= int(model.state.unlocked) else "击败前一地区第 5 关首领解锁"
	for hero in Data.HEROES:
		var id: String = hero.id
		var card: Dictionary = cards[id]
		var member: Dictionary = model.member_by_id(id)
		var owned := not member.is_empty()
		card.forge.visible = owned
		card.party.visible = owned
		if owned:
			var stats := Data.stats(member)
			card.name.text = "%s · %s  Lv.%d" % [hero.name, hero.job, member.level]
			card.stats.text = "生命 %d   攻击 %d   装备 +%d" % [stats.hp, stats.atk, member.gear]
			var level_cost := Data.level_cost(member)
			card.level.text = "升级 %d" % level_cost if int(member.level) < Data.MAX_LEVEL else "已满级"
			card.level.disabled = int(model.state.gold) < level_cost or int(member.level) >= Data.MAX_LEVEL
			card.level.tooltip_text = "消耗 %d 金币，增加生命、攻击和防御" % level_cost
			var forge_cost := Data.forge_cost(member)
			card.forge.text = "强化 %d" % forge_cost if int(member.gear) < Data.MAX_GEAR else "已满阶"
			card.forge.disabled = int(model.state.wood) < forge_cost or int(member.gear) >= Data.MAX_GEAR
			card.forge.tooltip_text = "消耗 %d 木材，增加生命、攻击和防御" % forge_cost
			var deployed: bool = model.state.party.has(id)
			card.party.text = "撤下" if deployed else "上阵"
			card.party.disabled = (deployed and model.state.party.size() <= 1) or (not deployed and model.state.party.size() >= 4)
			card.party.tooltip_text = "调整阵容会重新开始当前战斗，至少保留 1 名成员。"
		else:
			card.name.text = "%s · %s" % [hero.name, hero.job]
			card.stats.text = "%s  /  %s" % [hero.role, hero.skill]
			var cost := Data.recruit_cost(model.state.roster.size())
			card.level.text = "招募 · %d 金币" % cost
			card.level.disabled = int(model.state.gold) < cost
			card.level.tooltip_text = hero.detail
	camp_label.text = "旅团营地  Lv.%d" % model.state.camp
	camp_income.text = "每 5 秒  +%d 金币 / +%d 木材\n暂停战斗时，营地仍会继续生产。" % [int(model.state.camp) * 3, model.state.camp]
	camp_button.text = "扩建 · %d 金币 + %d 木材" % [int(model.state.camp) * 120, int(model.state.camp) * 20] if int(model.state.camp) < Data.MAX_CAMP else "营地已满级"
	camp_button.disabled = int(model.state.gold) < int(model.state.camp) * 120 or int(model.state.wood) < int(model.state.camp) * 20 or int(model.state.camp) >= Data.MAX_CAMP

func _number(value: int) -> String:
	if value >= 1000000:
		return "%.1fM" % (value / 1000000.0)
	if value >= 10000:
		return "%.1fk" % (value / 1000.0)
	return str(value)

func _upgrade(id: String) -> void:
	if model.member_by_id(id).is_empty():
		model.recruit(id)
	else:
		model.upgrade(id)

func _forge(id: String) -> void:
	model.forge(id)

func _party(id: String) -> void:
	model.toggle_party(id)

func _camp_upgrade() -> void:
	model.upgrade_camp()

func _select_region(index: int) -> void:
	model.select_region(index)

func _toggle_pause() -> void:
	model.running = not model.running
	pause_button.text = "继续远征" if not model.running else "暂停远征"
	_refresh()

func _toggle_speed() -> void:
	model.speed = 2 if model.speed == 1 else 1
	speed_button.text = "速度 ×%d" % model.speed

func _message(value: String) -> void:
	events.append(value)
	if events.size() > 20:
		events.pop_front()
	if history != null:
		history.text = "\n".join(events)
	if toast != null:
		toast.text = value
		toast_clock = 0

func _save(explicit: bool) -> void:
	var result := saves.write(model.state)
	if result != OK:
		save_label.text = "存档失败，请检查磁盘与权限"
		if explicit:
			_message(saves.warning if not saves.writable else "保存失败，错误码：%d" % result)
	elif explicit:
		_message("旅团进度已保存。下次回来可领取离线营地产出。")
	else:
		save_label.text = "已自动保存  ·  原型 v0.1"

func _toggle_desktop() -> void:
	compact = not compact
	battle.compact = compact
	Engine.max_fps = 30 if compact else 60
	dashboard.visible = not compact
	subtitle.visible = not compact
	footer.visible = not compact
	desktop_button.text = "展开旅团  ↗" if compact else "桌面模式  ↘"
	battle.custom_minimum_size.y = 155 if compact else 210
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if compact:
		normal_size = window.size
		normal_position = window.position
		window.min_size = Vector2i(1000, 320)
		window.content_scale_size = Vector2i(1280, 360)
		window.unresizable = true
		window.borderless = true
		window.always_on_top = true
		var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
		window.size = Vector2i(mini(1280, usable.size.x), mini(360, usable.size.y))
		window.position = usable.position + Vector2i((usable.size.x - window.size.x) / 2, usable.size.y - window.size.y)
	else:
		window.always_on_top = false
		window.borderless = false
		window.unresizable = false
		window.content_scale_size = Vector2i(1280, 800)
		window.min_size = Vector2i(1100, 740)
		window.size = normal_size
		window.position = normal_position

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and compact:
			_toggle_desktop()
		elif event.keycode == KEY_SPACE:
			_toggle_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save(false)
		get_tree().quit()

func _check(condition: bool, description: String) -> void:
	if not condition:
		failure_count += 1
		push_error("SMOKE FAILED: " + description)
	else:
		print("PASS: " + description)

func _smoke_test() -> void:
	# Use a dedicated save; these checks never load or modify the player's progress.
	model.running = false
	await get_tree().process_frame
	cards.knight.level.pressed.emit()
	_check(model.member_by_id("knight").level == 2, "upgrade button updates the model")
	cards.ranger.forge.pressed.emit()
	_check(model.member_by_id("ranger").gear == 1, "forge button updates equipment")
	model.state.gold = 1500
	model.state.wood = 100
	_refresh()
	cards.mage.level.pressed.emit()
	cards.mage.party.pressed.emit()
	_check(model.state.party.has("mage"), "recruit and deploy a fourth hero")
	camp_button.pressed.emit()
	_check(model.state.camp == 2, "camp upgrade button")
	speed_button.pressed.emit()
	_check(model.speed == 2, "battle speed button")
	pause_button.pressed.emit()
	_check(model.running, "resume button")
	for i in range(800):
		model.tick(0.05)
	_check(model.state.wins > 0, "automatic combat produces rewards")
	_save(true)
	_check(not saves.read().is_empty(), "save can be read back")
	model.running = false
	model.state.region = 0
	model.state.stage = 1
	model.begin_battle()
	model.running = true
	battle.popups.clear()
	battle.flash.clear()
	_refresh()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_capture("prototype-normal.png")
	_check_layout()
	desktop_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_check(compact and not dashboard.visible, "desktop mode hides management panels")
	_capture("prototype-desktop.png")
	_check_layout()
	desktop_button.pressed.emit()
	_check(not compact and dashboard.visible, "desktop mode restores management panels")
	print("UI_SMOKE_COMPLETE failures=%d" % failure_count)
	get_tree().quit(failure_count)

func _check_layout() -> void:
	var viewport_rect := get_viewport_rect()
	for button in find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			_check(viewport_rect.encloses(button.get_global_rect()), "visible button fits window: " + button.text)

func _capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var result := get_viewport().get_texture().get_image().save_png("res://artifacts/" + filename)
	_check(result == OK, "render screenshot " + filename)
