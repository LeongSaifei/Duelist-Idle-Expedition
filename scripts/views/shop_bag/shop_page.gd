extends Control
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## 商铺主页面（1120 × 700 和风商铺室内实景舞台 + 镜头推近全画幅实景特写案台）。
## - 全景态：左特惠暖帘摊 / 中掌柜铃子与黄铜天平 / 右杉木多宝格 / 集市日左侧行商货车
## - 推近态：废除右侧 696px 深木表单与顶部文字切换条，直接推入实景特写案台，支持实物拖拽、器物轻点、
##   滚轮调份数、挂铜钱招财福铃补货、屏幕左右相邻实景器物直切与巴掌大手抄和纸便签。

const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const CraftButtons = preload("res://scripts/views/camp/halls/camp_craft_buttons.gd")
const ShopStage = preload("res://scripts/views/shop_bag/shop_stage.gd")
const ShopCloseupStage = preload("res://scripts/views/shop_bag/shop_closeup_stage.gd")
const QuickMenu = preload("res://scripts/views/camp/neighbors/camp_npc_quick_menu.gd")

signal shop_action_requested(action: String, payload: String)
signal camp_requested()
signal bag_requested()
signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal sound_requested(kind: String)

const STATION_ORDER := ["daily", "staples", "sell"]
const ALL_STATIONS := ["daily", "staples", "sell", "caravan"]
static var STATION_META: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/shop_bag_ui.json").data["shop_page.station_meta"])

var stage: ShopStage
var closeup_stage: ShopCloseupStage
var drawer: Control
var active_station := ""
var motion_enabled := true
var _embedded_in_camp := false

var _snapshot: Dictionary = {}
var _shop: Dictionary = {}
var _camp_hub: Dictionary = {}
var _caravan_active := false
var _drawer_t := 0.0
var _drawer_tween: Tween

# Chrome & Proprietor QuickMenu Nodes
var top_left_row: HBoxContainer
var back_to_camp_btn: Button
var nameplate: PanelContainer
var quick_menu: QuickMenu
var _daylight := Vector3.ZERO
var _env: Dictionary = {}


func _ready() -> void:
	clip_contents = true
	_build_ui()


func _build_ui() -> void:
	stage = ShopStage.new()
	stage.name = "ShopStage"
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.station_clicked.connect(func(k: String): open_station(k))
	stage.proprietor_clicked.connect(_open_osuzu_card)
	stage.empty_clicked.connect(func():
		if quick_menu != null and quick_menu.is_open:
			_close_osuzu_card()
		elif not active_station.is_empty():
			close_drawer())
	add_child(stage)

	# Full-bleed physical close-up tabletop stage (replaces old MerchantFolio & StationEaveBar)
	closeup_stage = ShopCloseupStage.new()
	closeup_stage.name = "ShopCloseupStage"
	closeup_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	closeup_stage.visible = false
	closeup_stage.shop_action_requested.connect(_on_closeup_shop_action)
	closeup_stage.station_switch_requested.connect(func(k: String): open_station(k))
	closeup_stage.close_requested.connect(close_drawer)
	closeup_stage.proprietor_clicked.connect(_open_osuzu_card)
	closeup_stage.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	add_child(closeup_stage)
	drawer = closeup_stage

	# Top-Left Return-to-Camp Pass ("‹ 庭院") + Quiet Carved Cedar Nameplate (hidden when embedded in CampPage)
	top_left_row = HBoxContainer.new()
	top_left_row.name = "TopLeftChrome"
	top_left_row.position = Vector2(20, 16)
	UI.set_spacing(top_left_row, 8)
	add_child(top_left_row)

	back_to_camp_btn = Button.new()
	back_to_camp_btn.name = "BackToCampButton"
	UI.set_copy(back_to_camp_btn, GameText.shop_bag_ui("shop_page.build_ui.back_to_camp_btn_text"))
	back_to_camp_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_to_camp_btn.focus_mode = Control.FOCUS_NONE
	back_to_camp_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_return_pass(back_to_camp_btn)
	back_to_camp_btn.pressed.connect(func():
		sound_requested.emit("wood")
		camp_requested.emit())
	top_left_row.add_child(back_to_camp_btn)
	var bag_button := Button.new()
	bag_button.name = "OpenBag"
	top_left_row.add_child(bag_button)
	UI.set_copy(bag_button, GameText.shop_bag_ui("shop_page.open_bag"))
	UI.style_cedar_slip_button(bag_button, 9, 4)
	bag_button.pressed.connect(bag_requested.emit)

	nameplate = PanelContainer.new()
	nameplate.name = "ShopNameplate"
	var np_sb := UI.flat_box({
		"bg_color": Color(0.16, 0.11, 0.08, 0.88),
		"shadow_color": Color(0.05, 0.03, 0.02, 0.38),
		"shadow_size": 7,
		"shadow_offset": Vector2(0, 2),
		"content_margin_left": 10,
		"content_margin_right": 14,
		"content_margin_top": 6,
		"content_margin_bottom": 6,
	})
	UI.set_panel_style(nameplate, np_sb)
	nameplate.draw.connect(func():
		var s := nameplate.size
		nameplate.draw_rect(Rect2(2, 0, s.x - 4, 1.0), Color("c49c54", 0.50))
		nameplate.draw_circle(Vector2(s.x - 6, s.y * 0.5), 1.6, Color("d4b068", 0.72)))
	var nph := HBoxContainer.new()
	UI.set_spacing(nph, 8)
	var acc := ColorRect.new()
	acc.custom_minimum_size = Vector2(3, 18)
	acc.color = UI.SEAL
	nph.add_child(acc)
	var npl := Label.new()
	UI.set_copy(npl, GameText.shop_bag_ui("shop_page.build_ui.npl_text"))
	Typography.apply(npl, &"heading", 15)
	UI.set_ink(npl, Color("f4ead5"))
	nph.add_child(npl)
	nameplate.add_child(nph)
	top_left_row.add_child(nameplate)

	# Proprietor Contextual QuickMenu (reuses canonical CampNpcQuickMenu)
	_build_osuzu_menu()


func _build_osuzu_menu() -> void:
	quick_menu = QuickMenu.new()
	quick_menu.name = "ShopNpcQuickMenu"
	quick_menu.interact_requested.connect(func(nid: String, verb: String):
		sound_requested.emit("seal" if verb == "gift" else "wood")
		npc_interact_requested.emit(nid, verb))
	quick_menu.codex_jump_requested.connect(func(nid: String):
		npc_codex_requested.emit(nid))
	quick_menu.closed.connect(func():
		if stage != null:
			stage.set_quick_menu_open(false))
	add_child(quick_menu)


func _on_closeup_shop_action(action: String, payload: String) -> void:
	if stage != null:
		if action == "shop_restock":
			stage.trigger_fx("daily", false)
			stage.trigger_osuzu_mood("bell")
		elif action.begins_with("shop_sell"):
			stage.trigger_fx("sell", true)
			stage.trigger_osuzu_mood("happy")
		elif action == "shop_buy_staple":
			stage.trigger_fx("staples", true)
			stage.trigger_osuzu_mood("happy")
		else:
			stage.trigger_fx("daily", true)
			stage.trigger_osuzu_mood("happy")
	shop_action_requested.emit(action, payload)


## ── 公共接口 ───────────────────────────────────────────────────────────────────
func set_embedded_in_camp(embedded: bool) -> void:
	_embedded_in_camp = embedded
	if top_left_row != null:
		top_left_row.visible = not embedded
	if closeup_stage != null:
		closeup_stage.set_embedded_in_camp(embedded)


func _active_stations() -> Array[String]:
	var out: Array[String] = ["daily", "staples", "sell"]
	if _caravan_active:
		out.append("caravan")
	return out


func get_active_station() -> String:
	return active_station


func close_station(instant := false) -> void:
	close_drawer(instant)


func is_station_open() -> bool:
	return is_drawer_open()


func get_npc_environment() -> Dictionary:
	return _env.duplicate()


func has_caravan_station() -> bool:
	return _caravan_active


func get_caravan_offer_count() -> int:
	return (_camp_hub.get("caravan_offers", []) as Array).size() if _caravan_active else 0


func render(snapshot: Dictionary) -> void:
	present(snapshot)


func present(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_shop = snapshot.get("shop", {})
	_camp_hub = snapshot.get("camp_hub", {})
	_caravan_active = bool(_camp_hub.get("caravan_active", false))
	if active_station == "caravan" and not _caravan_active:
		close_drawer(true)
	if stage != null:
		stage.apply_snapshot(_shop, _caravan_active)
	if closeup_stage != null and not active_station.is_empty():
		closeup_stage.refresh(_snapshot, _caravan_active)
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _osuzu_perk_badge())


func open_station(key: String) -> void:
	if not STATION_META.has(key):
		return
	if key == "caravan" and not _caravan_active:
		return
	_close_osuzu_card()
	var was_open := not active_station.is_empty()
	active_station = key
	sound_requested.emit("wood" if was_open else "paper")
	if stage != null:
		stage.set_drawer_focus(key)
	if closeup_stage != null:
		closeup_stage.open_station(key, _snapshot, _caravan_active)
	_set_drawer_open(true)


func close_drawer(instant := false) -> void:
	if active_station.is_empty():
		return
	active_station = ""
	sound_requested.emit("wood")
	if stage != null:
		stage.set_drawer_focus("")
	_set_drawer_open(false, instant)


func step_station(dir: int) -> bool:
	if quick_menu != null and quick_menu.is_open:
		return false
	var list := _active_stations()
	if active_station.is_empty():
		open_station(list[0] if dir >= 0 else list[list.size() - 1])
		return true
	var idx := list.find(active_station)
	if idx < 0:
		idx = 0
	open_station(list[posmod(idx + dir, list.size())])
	return true


func handle_escape() -> bool:
	if quick_menu != null and quick_menu.handle_escape():
		return true
	if closeup_stage != null and closeup_stage.is_dragging():
		closeup_stage.cancel_drag()
		return true
	if not active_station.is_empty():
		close_drawer()
		return true
	return false


func is_drawer_open() -> bool:
	return not active_station.is_empty()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if stage != null:
		stage.set_motion_enabled(enabled)
	if closeup_stage != null:
		closeup_stage.set_motion_enabled(enabled)
	if quick_menu != null:
		quick_menu.set_motion_enabled(enabled)


func set_environment(dl: Vector3, s_idx := -1, mp := -1.0) -> void:
	_daylight = dl
	if stage != null:
		stage.set_environment(dl, s_idx, mp)
	if closeup_stage != null:
		closeup_stage.set_environment(dl)


func set_npc_environment(dl: Vector3, env: Dictionary, s_idx := -1) -> void:
	_daylight = dl
	_env = env.duplicate()
	if s_idx >= 0 and stage != null:
		stage.set_environment(dl, s_idx, -1.0)
	if closeup_stage != null:
		closeup_stage.set_environment(dl)
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _osuzu_perk_badge())


func apply_npc_feedback(result: Dictionary) -> void:
	if String(result.get("npc_id", "")) != GameCatalogView.SHOP_PROPRIETOR_NPC_ID:
		return
	var line := String(result.get("custom_line", result.get("line", "")))
	if line.is_empty():
		line = GameCatalogView.neighbor_feedback_line(result, _env)
	var delta := int(result.get("bond_delta", 0))
	var rew := String(result.get("reward_text", ""))
	var tag := String(result.get("play_tag", ""))
	var pop := ""
	if delta != 0:
		pop = GameText.shop_bag_ui("shop_page.apply_npc_feedback.pop") if delta > 0 else GameText.shop_bag_ui("shop_page.apply_npc_feedback.pop_2")
		if delta > 0:
			if not rew.is_empty():
				pop = CopyFormat.meta(pop, rew)
			elif not tag.is_empty():
				pop = CopyFormat.meta(tag, pop)
	if stage != null:
		stage.show_proprietor_bubble(line, delta > 0, pop, delta < 0)
	if closeup_stage != null and closeup_stage.visible:
		closeup_stage.show_osuzu_speech(line, delta > 0)
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _osuzu_perk_badge())


func _unhandled_input(event: InputEvent) -> void:
	PageContract.route_standalone_shortcut(self, event)


func _set_drawer_open(open: bool, instant := false) -> void:
	if _drawer_tween != null:
		_drawer_tween.kill()
		_drawer_tween = null
	var target := 1.0 if open else 0.0
	if open and closeup_stage != null:
		closeup_stage.visible = true
	if motion_enabled and not instant and is_inside_tree():
		_drawer_tween = TweenSlots.restart_tween(self, &"drawer_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_drawer_tween.tween_method(_apply_drawer_t, _drawer_t, target, 0.22)
		_drawer_tween.finished.connect(func():
			_drawer_tween = null
			_apply_drawer_t(target)
			if not open and closeup_stage != null:
				closeup_stage.close_stage())
	else:
		_apply_drawer_t(target)
		if not open and closeup_stage != null:
			closeup_stage.close_stage()


func _apply_drawer_t(t: float) -> void:
	_drawer_t = clampf(t, 0.0, 1.0)
	if closeup_stage != null:
		closeup_stage.set_open_progress(_drawer_t)


## ── 铃子掌柜漆木小茶托（复用 CampNpcQuickMenu）───────────────────────────────────
func _osuzu_perk_badge() -> String:
	var prop: Dictionary = _shop.get("proprietor", {})
	var b_disc := int(prop.get("buy_discount_pct", 0))
	var s_bon := int(prop.get("sell_bonus_pct", 0))
	if b_disc > 0 or s_bon > 0:
		return GameText.shop_bag_ui("shop_page.osuzu_perk_badge") % [b_disc, s_bon]
	return GameText.shop_bag_ui("shop_page.osuzu_perk_badge_2")


func _open_osuzu_card() -> void:
	if quick_menu == null:
		return
	var anchor: Vector2
	if not active_station.is_empty() and closeup_stage != null:
		anchor = closeup_stage.osuzu_anchor_pos()
	else:
		anchor = stage.proprietor_anchor_pos() if stage != null else Vector2(532.0, 360.0)
	sound_requested.emit("wood")
	if stage != null:
		stage.set_quick_menu_open(true)
	quick_menu.open_near(anchor, _snapshot, GameCatalogView.SHOP_PROPRIETOR_NPC_ID, "shop", _env, _daylight, _osuzu_perk_badge())


func _close_osuzu_card() -> void:
	if quick_menu != null:
		quick_menu.close_menu()
	if stage != null:
		stage.set_quick_menu_open(false)


func snapshot_domains() -> Array[String]:
	return ["common", "shop", "neighbors", "bag", "hub"]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	render(snapshot)


func handle_shortcut(event: InputEventKey, viewport: Viewport) -> bool:
	var focus_owner := viewport.gui_get_focus_owner()
	var kc := event.keycode
	var step := InputActions.tab_step(event)
	if not _embedded_in_camp and step != 0:
		step_station(step)
		return true
	if kc in [KEY_ENTER, KEY_KP_ENTER] and not (focus_owner is BaseButton):
		if not active_station.is_empty() and closeup_stage != null and closeup_stage.can_execute_primary():
			closeup_stage.execute_primary()
			return true
	return false
