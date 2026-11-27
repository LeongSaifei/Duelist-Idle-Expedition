extends Control
## 万屋商铺主页面（1120 × 700 和风万屋室内实景舞台 + 悬檐木额 + 三大差异化拟物工位）。
## - 日替特惠摊：绀青暖帘檐 + 绯红毛毡长案 + 四品漆座并列 + 红绳折价木札 + 手摇招财福铃
## - 常备百货架：双层厚杉木实木多宝格（行军补给六品 / 邻里风物四品）+ 层板前缘钉挂和纸价牌 + 竹筹案台
## - 回收寄售柜：绀青账台布 + 鉴物木盘 + 实时倾角黄铜天平 + 大福帐单收据 + 一键清冗余珍玩
## 左侧始终流畅推镜留出掌柜阿铃与实时昼夜窗景，营造「掌柜在旁、案台在前」的沉浸町家氛围。

const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const ResourceText = preload("res://scripts/views/resource_text.gd")
const CraftButtons = preload("res://scripts/views/camp_craft_buttons.gd")
const ForgeButtons = preload("res://scripts/views/forge_craft_buttons.gd")
const ShopStage = preload("res://scripts/views/shop_stage.gd")
const QuickMenu = preload("res://scripts/views/camp_npc_quick_menu.gd")

const WALNUT_TEX: Texture2D = preload("res://assets/ui/samurai/textures/walnut_grain.png")

signal shop_action_requested(action: String, payload: String)
signal bag_requested()
signal camp_requested()
signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal sound_requested(kind: String)

const DRAWER_W := 696.0
const STATION_ORDER := ["daily", "staples", "sell"]
const ALL_STATIONS := ["daily", "staples", "sell", "caravan"]
const STATION_META := {
	"daily": {"tab": "特惠", "title": "每日特惠", "sub": "每日换新 · 折价补货"},
	"staples": {"tab": "百货", "title": "常备百货", "sub": "补给与邻里礼盒"},
	"sell": {"tab": "寄售", "title": "物品寄售", "sub": "珍玩与多余物资换金"},
	"caravan": {"tab": "行商", "title": "行商特惠", "sub": "今日限量 3 笔"},
}

var stage: ShopStage
var active_station := ""
var motion_enabled := true
var _embedded_in_camp := false

var _snapshot: Dictionary = {}
var _shop: Dictionary = {}
var _camp_hub: Dictionary = {}
var _caravan_active := false
var _drawer_t := 0.0
var _drawer_tween: Tween

var _sel_daily_slot := 0
var _sel_caravan_idx := 0
var _sel_staple_id := ""
var _staple_qty := 1
var _sel_sell_key := ""
var _sell_qty := 1
var _primary_cb: Callable = Callable()

# Chrome & Workstation Nodes
var top_left_row: HBoxContainer
var back_to_camp_btn: Button
var nameplate: PanelContainer
var eave_bar: HBoxContainer
var eave_buttons: Dictionary = {}
var veranda_bar: PanelContainer
var veranda_gold_lbl: Label
var veranda_perk_lbl: Label
var caravan_veranda_btn: Button
var drawer: PanelContainer
var drawer_box: PanelContainer
var drawer_title: Label
var drawer_sub: Label
var drawer_gold_lbl: Label
var body_host: VBoxContainer
var ledge_cost: Label
var primary_seal_btn: Button
var secondary_slot: HBoxContainer
var stamp_fx: ShopCraftChrome.HankoStampFx

# Proprietor Contextual QuickMenu ("阿铃 · 万屋掌柜", unified with CampNpcQuickMenu)
var quick_menu: QuickMenu
var _daylight := Vector3.ZERO
var _env: Dictionary = {}


func _ready() -> void:
	clip_contents = true
	_build_ui()
	resized.connect(_sync_drawer_geometry)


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

	# 1. Top-Left Return-to-Camp Pass ("‹ 庭院") + Quiet Carved Cedar Nameplate (hidden when embedded in CampPage!)
	top_left_row = HBoxContainer.new()
	top_left_row.name = "TopLeftChrome"
	top_left_row.position = Vector2(20, 16)
	top_left_row.add_theme_constant_override("separation", 8)
	add_child(top_left_row)

	back_to_camp_btn = Button.new()
	back_to_camp_btn.name = "BackToCampButton"
	back_to_camp_btn.text = "‹ 庭院"
	back_to_camp_btn.tooltip_text = "返回本阵庭院"
	back_to_camp_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_to_camp_btn.focus_mode = Control.FOCUS_NONE
	CraftButtons.style_return_pass(back_to_camp_btn)
	back_to_camp_btn.pressed.connect(func():
		sound_requested.emit("wood")
		camp_requested.emit())
	top_left_row.add_child(back_to_camp_btn)

	nameplate = PanelContainer.new()
	nameplate.name = "ShopNameplate"
	var np_sb := StyleBoxFlat.new()
	np_sb.bg_color = Color(0.16, 0.11, 0.08, 0.88)
	np_sb.shadow_color = Color(0.05, 0.03, 0.02, 0.38)
	np_sb.shadow_size = 7
	np_sb.shadow_offset = Vector2(0, 2)
	np_sb.content_margin_left = 10
	np_sb.content_margin_right = 14
	np_sb.content_margin_top = 6
	np_sb.content_margin_bottom = 6
	nameplate.add_theme_stylebox_override("panel", np_sb)
	nameplate.draw.connect(func():
		var s := nameplate.size
		nameplate.draw_rect(Rect2(2, 0, s.x - 4, 1.0), Color("c49c54", 0.50))
		nameplate.draw_circle(Vector2(s.x - 6, s.y * 0.5), 1.6, Color("d4b068", 0.72)))
	var nph := HBoxContainer.new()
	nph.add_theme_constant_override("separation", 8)
	var acc := ColorRect.new()
	acc.custom_minimum_size = Vector2(3, 18)
	acc.color = UI.SEAL
	nph.add_child(acc)
	var npl := Label.new()
	npl.text = "万屋商铺"
	Typography.apply(npl, &"heading")
	npl.add_theme_font_size_override("font_size", 15)
	npl.add_theme_color_override("font_color", Color("f4ead5"))
	nph.add_child(npl)
	nameplate.add_child(nph)
	top_left_row.add_child(nameplate)

	# 2. Top Hanging Eave Wooden Plaques (visible ONLY when a merchant workstation is open)
	eave_bar = HBoxContainer.new()
	eave_bar.name = "StationEaveBar"
	eave_bar.visible = false
	eave_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	eave_bar.offset_left = 380
	eave_bar.offset_right = -24
	eave_bar.offset_top = 12
	eave_bar.offset_bottom = 48
	eave_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	eave_bar.add_theme_constant_override("separation", 12)
	eave_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key: String in ALL_STATIONS:
		var btn := Button.new()
		btn.name = "ShopStation_" + key
		btn.text = String((STATION_META[key] as Dictionary).tab)
		btn.custom_minimum_size = Vector2(68, 32)
		btn.visible = key != "caravan"
		btn.set_meta("ui_custom_audio", true)
		CraftButtons.style_eave_tag(btn, false)
		btn.draw.connect(func():
			var bs := btn.size
			# Twin hemp suspension cords hanging from top ceiling eave beam
			btn.draw_line(Vector2(14.0, -12.0), Vector2(14.0, 3.0), Color("d4c09b", 0.78), 1.5)
			btn.draw_line(Vector2(bs.x - 14.0, -12.0), Vector2(bs.x - 14.0, 3.0), Color("d4c09b", 0.78), 1.5)
			btn.draw_circle(Vector2(14.0, 4.0), 1.8, Color("c49c54", 0.85))
			btn.draw_circle(Vector2(bs.x - 14.0, 4.0), 1.8, Color("c49c54", 0.85)))
		var skey := key
		btn.pressed.connect(func():
			if active_station == skey:
				close_drawer()
			else:
				open_station(skey))
		eave_buttons[key] = btn
		eave_bar.add_child(btn)
	add_child(eave_bar)

	# 3. Bottom Veranda Bar (visible ONLY in panoramic interior view)
	veranda_bar = PanelContainer.new()
	veranda_bar.name = "VerandaDock"
	veranda_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	veranda_bar.offset_left = 28
	veranda_bar.offset_right = -28
	veranda_bar.offset_top = -54
	veranda_bar.offset_bottom = -14
	var vb_sb := StyleBoxFlat.new()
	vb_sb.bg_color = Color(0.16, 0.11, 0.08, 0.90)
	vb_sb.shadow_color = Color(0.04, 0.02, 0.01, 0.42)
	vb_sb.shadow_size = 8
	vb_sb.shadow_offset = Vector2(0, 3)
	vb_sb.content_margin_left = 16
	vb_sb.content_margin_right = 16
	vb_sb.content_margin_top = 6
	vb_sb.content_margin_bottom = 6
	veranda_bar.add_theme_stylebox_override("panel", vb_sb)
	veranda_bar.draw.connect(func():
		var s := veranda_bar.size
		veranda_bar.draw_rect(Rect2(6, 0, s.x - 12, 1.0), Color("c49c54", 0.42)))
	var vh_row := HBoxContainer.new()
	vh_row.add_theme_constant_override("separation", 14)
	veranda_bar.add_child(vh_row)

	vh_row.add_child(UI.icon_rect("gold", 16, &"dark"))

	veranda_gold_lbl = Label.new()
	veranda_gold_lbl.text = "0"
	veranda_gold_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	veranda_gold_lbl.tooltip_text = "持有金币：0"
	Typography.apply(veranda_gold_lbl, &"heading")
	veranda_gold_lbl.add_theme_font_size_override("font_size", 14)
	veranda_gold_lbl.add_theme_color_override("font_color", Color("f4d793"))
	vh_row.add_child(veranda_gold_lbl)

	veranda_perk_lbl = Label.new()
	veranda_perk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	veranda_perk_lbl.text = ""
	Typography.apply(veranda_perk_lbl, &"caption")
	veranda_perk_lbl.add_theme_font_size_override("font_size", 12)
	veranda_perk_lbl.add_theme_color_override("font_color", Color("d8c5a7"))
	vh_row.add_child(veranda_perk_lbl)

	caravan_veranda_btn = Button.new()
	caravan_veranda_btn.name = "VerandaCaravanButton"
	caravan_veranda_btn.text = "行商 ›"
	caravan_veranda_btn.visible = false
	caravan_veranda_btn.custom_minimum_size = Vector2(72, 26)
	caravan_veranda_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_wood_redirect(caravan_veranda_btn)
	caravan_veranda_btn.pressed.connect(func():
		open_station("caravan"))
	vh_row.add_child(caravan_veranda_btn)

	var bag_btn := Button.new()
	bag_btn.name = "VerandaBagButton"
	bag_btn.text = "行囊 ›"
	bag_btn.custom_minimum_size = Vector2(72, 26)
	bag_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_wood_redirect(bag_btn)
	bag_btn.pressed.connect(func():
		sound_requested.emit("chest_latch")
		bag_requested.emit())
	vh_row.add_child(bag_btn)
	add_child(veranda_bar)

	# 4. Wide Bespoke Skeuomorphic Merchant Workstation Container (696px)
	drawer_box = PanelContainer.new()
	drawer_box.name = "MerchantFolio"
	drawer_box.visible = false
	drawer = drawer_box
	drawer_box.add_theme_stylebox_override("panel", UI.padded_ornament("362418f8", "8c6645", 14.0, 12.0, "panel", false, "wood_drawer"))
	drawer_box.draw.connect(func():
		var s := drawer_box.size
		if s.x > 16.0 and s.y > 16.0:
			drawer_box.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, s), true, Color(1.0, 0.95, 0.88, 0.24))
			# Top sunlit cedar bevel & antique brass corner pins
			drawer_box.draw_rect(Rect2(4, 0, s.x - 8, 1.5), Color("d6b272", 0.52))
			for pt in [Vector2(8, 8), Vector2(s.x - 8, 8), Vector2(8, s.y - 8), Vector2(s.x - 8, s.y - 8)]:
				drawer_box.draw_rect(Rect2(pt - Vector2(2, 2), Vector2(4, 4)), Color("c49c54", 0.72)))
	add_child(drawer_box)

	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", 8)
	drawer_box.add_child(dcol)

	# Workstation Wooden Header Bar (Title + Subtitle + Live Gold Purse + Close)
	var top_hdr := HBoxContainer.new()
	top_hdr.add_theme_constant_override("separation", 10)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 1)
	drawer_title = Label.new()
	Typography.apply(drawer_title, &"heading")
	drawer_title.add_theme_font_size_override("font_size", 17)
	drawer_title.add_theme_color_override("font_color", Color("f7ecd6"))
	title_col.add_child(drawer_title)
	drawer_sub = Label.new()
	Typography.apply(drawer_sub, &"caption")
	drawer_sub.add_theme_font_size_override("font_size", 11)
	drawer_sub.add_theme_color_override("font_color", Color("cbb798"))
	title_col.add_child(drawer_sub)
	top_hdr.add_child(title_col)

	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 5)
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse.add_child(UI.icon_rect("gold", 15, &"dark"))
	drawer_gold_lbl = Label.new()
	drawer_gold_lbl.text = "0"
	Typography.apply(drawer_gold_lbl, &"heading")
	drawer_gold_lbl.add_theme_font_size_override("font_size", 14)
	drawer_gold_lbl.add_theme_color_override("font_color", Color("f4d793"))
	purse.add_child(drawer_gold_lbl)
	top_hdr.add_child(purse)

	var close_btn := Button.new()
	close_btn.text = "×"
	CraftButtons.style_quiet_close(close_btn)
	close_btn.pressed.connect(close_drawer)
	top_hdr.add_child(close_btn)
	dcol.add_child(top_hdr)

	# Station-Specific Physical Fixture Host (Daily Noren+Felt / Staples Cedar Shelves / Sell Indigo Scale)
	body_host = VBoxContainer.new()
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.add_theme_constant_override("separation", 8)
	dcol.add_child(body_host)

	# Bottom Checkout Walnut Ledge (Cost summary + Centered Hanko Seal + Contextual Secondary Tool)
	var ledge := VBoxContainer.new()
	ledge.add_theme_constant_override("separation", 5)
	dcol.add_child(ledge)

	ledge_cost = Label.new()
	ledge_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ledge_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(ledge_cost, &"caption")
	ledge_cost.add_theme_font_size_override("font_size", 11)
	ledge_cost.add_theme_color_override("font_color", Color("e8d6b7"))
	ledge.add_child(ledge_cost)

	var seal_row := HBoxContainer.new()
	seal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seal_row.add_theme_constant_override("separation", 12)
	ledge.add_child(seal_row)

	primary_seal_btn = Button.new()
	primary_seal_btn.name = "PrimarySeal"
	primary_seal_btn.custom_minimum_size = Vector2(204, 38)
	ForgeButtons.style_forge_seal(primary_seal_btn)
	primary_seal_btn.pressed.connect(func():
		if _primary_cb.is_valid():
			_primary_cb.call())
	seal_row.add_child(primary_seal_btn)

	secondary_slot = HBoxContainer.new()
	secondary_slot.add_theme_constant_override("separation", 6)
	seal_row.add_child(secondary_slot)

	# Instant Vermilion Hanko Stamp Overlay inside Workstation
	stamp_fx = ShopCraftChrome.HankoStampFx.new()
	stamp_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	drawer_box.add_child(stamp_fx)

	# 5. Proprietor Contextual QuickMenu (reuses canonical CampNpcQuickMenu)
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


## ── 公共接口 ───────────────────────────────────────────────────────────────────
func set_embedded_in_camp(embedded: bool) -> void:
	_embedded_in_camp = embedded
	if top_left_row != null:
		top_left_row.visible = not embedded
	if eave_bar != null:
		if embedded:
			eave_bar.offset_left = 104
			eave_bar.offset_right = -304
		else:
			eave_bar.offset_left = 380
			eave_bar.offset_right = -24


func _active_stations() -> Array[String]:
	var out: Array[String] = ["daily", "staples", "sell"]
	if _caravan_active:
		out.append("caravan")
	return out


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
		close_drawer()
	if stage != null:
		stage.apply_snapshot(_shop)
	_refresh_chrome()
	if not active_station.is_empty():
		_rebuild_folio()
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _osuzu_perk_badge())


func open_station(key: String) -> void:
	if not STATION_META.has(key):
		return
	if key == "caravan" and not _caravan_active:
		return
	_close_osuzu_card()
	active_station = key
	sound_requested.emit("paper")
	_sync_eave_tags()
	_rebuild_folio()
	_set_drawer_open(true)
	if stage != null:
		stage.set_drawer_focus("daily" if key == "caravan" else key, DRAWER_W)


func close_drawer() -> void:
	if active_station.is_empty():
		return
	active_station = ""
	sound_requested.emit("wood")
	_sync_eave_tags()
	_set_drawer_open(false)
	if stage != null:
		stage.set_drawer_focus("", DRAWER_W)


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
	if stamp_fx != null:
		stamp_fx.motion_enabled = enabled
	if quick_menu != null:
		quick_menu.set_motion_enabled(enabled)
	if not active_station.is_empty():
		_rebuild_folio()


func set_environment(dl: Vector3, s_idx := -1, mp := -1.0) -> void:
	_daylight = dl
	if stage != null:
		stage.set_environment(dl, s_idx, mp)


func set_npc_environment(dl: Vector3, env: Dictionary, s_idx := -1) -> void:
	_daylight = dl
	_env = env.duplicate()
	if s_idx >= 0 and stage != null:
		stage.set_environment(dl, s_idx, -1.0)
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _osuzu_perk_badge())


func apply_npc_feedback(result: Dictionary) -> void:
	if String(result.get("npc_id", "")) != BagShop.PROPRIETOR_NPC_ID:
		return
	var verb := String(result.get("verb", "greet"))
	var line := String(result.get("custom_line", result.get("line", "")))
	if line.is_empty():
		line = CampNpcs.feedback_line(result, _env)
	var delta := int(result.get("bond_delta", 0))
	var rew := String(result.get("reward_text", ""))
	var tag := String(result.get("play_tag", ""))
	var pop := ""
	if delta != 0:
		pop = "+%d 情谊" % delta if delta > 0 else "%d 情谊" % delta
		if delta > 0:
			if not rew.is_empty():
				pop += " · " + rew
			elif not tag.is_empty():
				pop = tag + " · " + pop
	if stage != null:
		stage.show_proprietor_bubble(line, delta > 0, pop, delta < 0)
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_snapshot, _env, _daylight, _osuzu_perk_badge())


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var win := get_window()
	if win != null and not win.visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if not _embedded_in_camp:
				if ke.keycode == KEY_Q:
					step_station(-1)
					get_viewport().set_input_as_handled()
					return
				elif ke.keycode == KEY_E:
					step_station(1)
					get_viewport().set_input_as_handled()
					return
			if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
				if not active_station.is_empty() and primary_seal_btn != null and not primary_seal_btn.disabled and _primary_cb.is_valid():
					_primary_cb.call()
					get_viewport().set_input_as_handled()


func _refresh_chrome() -> void:
	var gold := int(_shop.get("gold", _snapshot.get("gold", 0)))
	var gold_str := ResourceText.compact_amount(gold)
	if veranda_gold_lbl != null:
		veranda_gold_lbl.text = gold_str
		veranda_gold_lbl.tooltip_text = "持有金币：%s" % ResourceText._exact_amount(gold)
	if drawer_gold_lbl != null:
		drawer_gold_lbl.text = gold_str
	var prop: Dictionary = _shop.get("proprietor", {})
	var lv := int(prop.get("bond_level", 0))
	var b_disc := int(prop.get("buy_discount_pct", 0))
	var s_bon := int(prop.get("sell_bonus_pct", 0))
	if veranda_perk_lbl != null:
		if lv > 0:
			veranda_perk_lbl.text = "第 %d 日 · 阿铃 Lv.%d（购 −%d%% / 售 +%d%%）" % [
				int(_shop.get("day", 1)), lv, b_disc, s_bon]
		else:
			veranda_perk_lbl.text = "第 %d 日" % int(_shop.get("day", 1))
	_sync_eave_tags()


func _sync_eave_tags() -> void:
	if eave_bar != null:
		eave_bar.visible = not active_station.is_empty()
	if veranda_bar != null:
		veranda_bar.visible = active_station.is_empty()
	if caravan_veranda_btn != null:
		caravan_veranda_btn.visible = _caravan_active
	for key: String in eave_buttons:
		var btn: Control = eave_buttons[key]
		if key == "caravan":
			btn.visible = _caravan_active
		CraftButtons.style_eave_tag(btn, key == active_station)
		btn.queue_redraw()


func _set_drawer_open(open: bool) -> void:
	if _drawer_tween != null:
		_drawer_tween.kill()
		_drawer_tween = null
	var target := 1.0 if open else 0.0
	if open:
		drawer_box.visible = true
	if motion_enabled and is_inside_tree():
		_drawer_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_drawer_tween.tween_method(_apply_drawer_t, _drawer_t, target, 0.22)
		_drawer_tween.finished.connect(func():
			_drawer_tween = null
			_apply_drawer_t(target)
			if not open:
				drawer_box.visible = false)
	else:
		_apply_drawer_t(target)
		drawer_box.visible = open


func _apply_drawer_t(t: float) -> void:
	_drawer_t = clampf(t, 0.0, 1.0)
	_sync_drawer_geometry()


func _sync_drawer_geometry() -> void:
	if drawer_box == null:
		return
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	var w := minf(DRAWER_W, vw - 390.0)
	drawer_box.custom_minimum_size.x = w
	drawer_box.reset_size()
	var min_h := drawer_box.get_combined_minimum_size().y
	var h := clampf(roundf(min_h + 4.0), 340.0, vh - 72.0)
	var x := roundf(lerpf(vw + 24.0, vw - w - 18.0, _drawer_t))
	var y := roundf(clampf((vh - h) * 0.5 + 18.0, 56.0, maxf(56.0, vh - h - 16.0)))
	drawer_box.size = Vector2(w, h)
	drawer_box.position = Vector2(x, y)
	drawer_box.modulate.a = clampf(_drawer_t * 1.25, 0.0, 1.0)


func _rebuild_folio() -> void:
	if body_host == null or active_station.is_empty():
		return
	for child in body_host.get_children():
		body_host.remove_child(child)
		child.queue_free()
	for child in secondary_slot.get_children():
		secondary_slot.remove_child(child)
		child.queue_free()
	_primary_cb = Callable()

	var meta: Dictionary = STATION_META.get(active_station, {})
	drawer_title.text = String(meta.get("title", "万屋商铺"))
	var prop: Dictionary = _shop.get("proprietor", {})
	var lv := int(prop.get("bond_level", 0))
	var perk := ""
	if lv > 0:
		perk = "  ·  阿铃 Lv.%d（购 −%d%% / 售 +%d%%）" % [lv, int(prop.get("buy_discount_pct", 0)), int(prop.get("sell_bonus_pct", 0))]
	drawer_sub.text = String(meta.get("sub", "")) + perk

	match active_station:
		"daily":
			_fill_daily_stall()
		"staples":
			_fill_staples_shelves()
		"sell":
			_fill_sell_counter()
		"caravan":
			_fill_caravan_stall()
	call_deferred("_sync_drawer_geometry")


func _configure_seal(label: String, enabled: bool, cost_text: String, reason: String, cb: Callable) -> void:
	primary_seal_btn.text = label
	primary_seal_btn.disabled = not enabled
	_primary_cb = cb if enabled else Callable()
	if not enabled and not reason.is_empty():
		ledge_cost.text = "%s · %s" % [cost_text, reason] if not cost_text.is_empty() else reason
		ledge_cost.add_theme_color_override("font_color", Color("f2cb8c"))
	else:
		ledge_cost.text = cost_text
		ledge_cost.add_theme_color_override("font_color", Color("e8d6b7"))
	ledge_cost.visible = not ledge_cost.text.is_empty()


## ── 1. 日替特惠摊：绀青暖帘檐 + 绯红毛毡长案 + 四漆座并列 + 手摇招财福铃 ─────────
func _fill_daily_stall() -> void:
	var offers: Array = _shop.get("daily", [])
	if offers.is_empty():
		return
	_sel_daily_slot = clampi(_sel_daily_slot, 0, offers.size() - 1)

	# Bespoke Crimson-Felt Merchant Stall Backdrop with Indigo Noren Valance overhead
	var stall_panel := PanelContainer.new()
	var st_sb := StyleBoxFlat.new()
	st_sb.bg_color = Color("6b221c") # Rich Japanese crimson felt (緋毛氈)
	st_sb.shadow_color = Color(0.05, 0.02, 0.01, 0.42)
	st_sb.shadow_size = 6
	st_sb.shadow_offset = Vector2(0, 3)
	st_sb.content_margin_left = 10
	st_sb.content_margin_right = 10
	st_sb.content_margin_top = 4
	st_sb.content_margin_bottom = 14
	stall_panel.add_theme_stylebox_override("panel", st_sb)
	stall_panel.draw.connect(func():
		var s := stall_panel.size
		# Subtle woven crimson felt vertical grain + gold brocade lower table runner trim
		stall_panel.draw_rect(Rect2(0.0, 0.0, s.x, 52.0), Color("3c1f16"))
		stall_panel.draw_rect(Rect2(0.0, 52.0, s.x, 4.0), Color("d4ad60", 0.55))
		stall_panel.draw_rect(Rect2(0.0, s.y - 7.0, s.x, 7.0), Color("4f1713"))
		stall_panel.draw_rect(Rect2(6.0, s.y - 9.0, s.x - 12.0, 2.0), Color("d6af61", 0.72)))
	body_host.add_child(stall_panel)

	var stall_col := VBoxContainer.new()
	stall_col.add_theme_constant_override("separation", 6)
	stall_panel.add_child(stall_col)

	# Overhead Bamboo Pole + 5 Breathing Indigo Aizome Noren Flaps
	var noren := ShopCraftChrome.NorenValance.new()
	noren.motion_enabled = motion_enabled
	stall_col.add_child(noren)

	# 4 Daily Deals Side-by-Side on Lacquered Pedestals with Hanging Cedar Discount Tags
	var row_box := HBoxContainer.new()
	row_box.alignment = BoxContainer.ALIGNMENT_CENTER
	row_box.add_theme_constant_override("separation", 8)
	stall_col.add_child(row_box)

	for i in offers.size():
		var row: Dictionary = offers[i]
		var tile := ShopCraftChrome.DailyPedestalTile.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.item_name = String(row.name)
		tile.season_tag = String(row.get("season_tag", ""))
		tile.icon_tex = UI.Icons.item(String(row.icon_id))
		tile.price = int(row.price)
		tile.orig_price = int(row.orig_price)
		tile.discount_pct = int(row.discount_pct)
		tile.remaining = int(row.remaining)
		tile.stock = int(row.stock)
		tile.rarity = String(row.get("rarity", "common"))
		tile.is_selected = (i == _sel_daily_slot)
		tile.motion_enabled = motion_enabled
		var sidx := i
		tile.pressed.connect(func():
			_sel_daily_slot = sidx
			sound_requested.emit("abacus_clack")
			_rebuild_folio())
		row_box.add_child(tile)

	# Selected Item Hand-Copied Washi Appraisal Strip
	var cur: Dictionary = offers[_sel_daily_slot]
	var strip := _make_washi_strip()
	body_host.add_child(strip)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	strip.add_child(sh)
	sh.add_child(UI.icon_rect(String(cur.icon_id), 36))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	var hl := Label.new()
	hl.text = "%s  ·  限购 %d/%d 件" % [String(cur.name), int(cur.remaining), int(cur.stock)]
	Typography.apply(hl, &"heading")
	hl.add_theme_font_size_override("font_size", 13)
	hl.add_theme_color_override("font_color", UI.INK)
	tv.add_child(hl)
	var dl := Label.new()
	dl.text = String(cur.desc)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(dl, &"body")
	dl.add_theme_font_size_override("font_size", 12)
	dl.add_theme_color_override("font_color", UI.MUTED)
	tv.add_child(dl)
	sh.add_child(tv)

	var act: Dictionary = cur.action
	var prop: Dictionary = _shop.get("proprietor", {})
	var disc_note := ("（含阿铃 −%d%%）" % int(prop.get("buy_discount_pct", 0))) if int(prop.get("buy_discount_pct", 0)) > 0 else ""
	var cost_txt := "特惠价：金币 %d（原 %d）%s" % [int(cur.price), int(cur.orig_price), disc_note]
	var slot_i := _sel_daily_slot
	_configure_seal("购入特惠 · %d金" % int(cur.price), bool(act.ok), cost_txt, String(act.reason), func():
		sound_requested.emit("seal")
		stamp_fx.trigger("成")
		stage.trigger_fx("daily", true)
		shop_action_requested.emit("shop_buy_daily", str(slot_i)))

	# Bespoke Brass Suzu Bell Button ("招来新货")
	var restock: Dictionary = _shop.get("restock", {})
	var bell_btn := ShopCraftChrome.LuckyBellButton.new()
	bell_btn.motion_enabled = motion_enabled
	bell_btn.disabled = not bool(restock.get("ok", false))
	bell_btn.cost_text = "%d金 · 今日 %d/%d" % [int(restock.get("cost", 0)), int(restock.get("used", 0)), int(restock.get("max", 5))]
	bell_btn.tooltip_text = String(restock.get("reason", "")) if bell_btn.disabled else CopyCatalog.SHOP["restock_tip"]
	bell_btn.pressed.connect(func():
		bell_btn.ring()
		sound_requested.emit("lucky_bell")
		stamp_fx.trigger("新")
		stage.trigger_fx("daily", false)
		shop_action_requested.emit("shop_restock", ""))
	secondary_slot.add_child(bell_btn)


## ── 2. 常备百货架：双层厚杉木实木多宝格（行军补给六品 + 邻里风物四品）──────────────
func _fill_staples_shelves() -> void:
	var staples: Array = _shop.get("staples", [])
	if staples.is_empty():
		return
	var sel_row: Dictionary = {}
	var supplies: Array[Dictionary] = []
	var gifts: Array[Dictionary] = []
	for r_raw in staples:
		var r: Dictionary = r_raw
		if String(r.id) == _sel_staple_id:
			sel_row = r
		if String(r.get("category", "")) == "gifts":
			gifts.append(r)
		else:
			supplies.append(r)
	if sel_row.is_empty():
		sel_row = staples[0]
		_sel_staple_id = String(sel_row.id)

	# Two-tier Real Cedar Shelf Cabinet (scrollable when 3 bays: 5 Supplies + 5 Craft/Orders + 4 Gifts)
	var shelf_scroll := ScrollContainer.new()
	shelf_scroll.custom_minimum_size = Vector2(0, 344)
	shelf_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_host.add_child(shelf_scroll)

	var shelf_stack := VBoxContainer.new()
	shelf_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_stack.add_theme_constant_override("separation", 8)
	shelf_scroll.add_child(shelf_stack)

	var sup_a: Array[Dictionary] = supplies.slice(0, mini(5, supplies.size()))
	var sup_b: Array[Dictionary] = supplies.slice(5) if supplies.size() > 5 else []

	var upper_bay := ShopCraftChrome.CedarShelfBay.new("行军补给 · %d品" % sup_a.size())
	shelf_stack.add_child(upper_bay)
	for r: Dictionary in sup_a:
		var tile := _make_shelf_tile(r, 114.0)
		upper_bay.items_box.add_child(tile)

	if not sup_b.is_empty():
		var mid_bay := ShopCraftChrome.CedarShelfBay.new("营地秘器 · %d品" % sup_b.size())
		shelf_stack.add_child(mid_bay)
		for r: Dictionary in sup_b:
			var tile := _make_shelf_tile(r, 114.0)
			mid_bay.items_box.add_child(tile)

	var lower_bay := ShopCraftChrome.CedarShelfBay.new("邻里风物 · %d品" % gifts.size())
	shelf_stack.add_child(lower_bay)
	for r: Dictionary in gifts:
		var tile := _make_shelf_tile(r, 134.0)
		lower_bay.items_box.add_child(tile)

	# Integrated Walnut & Washi Checkout Slip with Bamboo Batch Tallies (×1 / ×5)
	var strip := _make_washi_strip()
	body_host.add_child(strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	strip.add_child(row)

	row.add_child(UI.icon_rect(String(sel_row.icon_id), 36))

	var desc_col := VBoxContainer.new()
	desc_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_col.add_theme_constant_override("separation", 2)
	var nm := Label.new()
	nm.text = "%s  ·  单价 %d 金  ·  已持 %d" % [String(sel_row.name), int(sel_row.price), int(sel_row.owned)]
	Typography.apply(nm, &"heading")
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", UI.INK)
	desc_col.add_child(nm)
	var dl := Label.new()
	dl.text = String(sel_row.desc)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(dl, &"body")
	dl.add_theme_font_size_override("font_size", 11)
	dl.add_theme_color_override("font_color", UI.MUTED)
	desc_col.add_child(dl)
	row.add_child(desc_col)

	# Bamboo Tally Selector (×1 / ×5) right on the checkout strip
	var tally_col := VBoxContainer.new()
	tally_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tally_col.add_theme_constant_override("separation", 3)
	var tl := Label.new()
	tl.text = "竹筹选份"
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(tl, &"caption")
	tl.add_theme_font_size_override("font_size", 10)
	tl.add_theme_color_override("font_color", UI.MUTED)
	tally_col.add_child(tl)
	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 5)
	for bv in [1, 5]:
		var nb := Button.new()
		nb.text = "×%d" % int(bv)
		ForgeButtons.style_bamboo_notch(nb, _staple_qty == int(bv))
		var qv := int(bv)
		nb.pressed.connect(func():
			_staple_qty = qv
			sound_requested.emit("abacus_clack")
			_rebuild_folio())
		b_row.add_child(nb)
	tally_col.add_child(b_row)
	row.add_child(tally_col)

	var total := int(sel_row.price) * _staple_qty
	var have_gold := int(_shop.get("gold", 0))
	var ok := bool(sel_row.unlocked) and have_gold >= total and (int(sel_row.owned) + _staple_qty <= BagShop.MAX_STACK)
	var reason := ""
	if not bool(sel_row.unlocked):
		reason = "营火 Lv.%d 进货" % int(sel_row.camp)
	elif have_gold < total:
		reason = "还差 %d 金币" % (total - have_gold)
	var sid := String(sel_row.id)
	var sq := _staple_qty
	_configure_seal("购入 %s ×%d" % [String(sel_row.name).left(4), sq], ok, "应付金币 %d" % total, reason, func():
		sound_requested.emit("seal")
		stamp_fx.trigger("成")
		stage.trigger_fx("staples", true)
		shop_action_requested.emit("shop_buy_staple", "%s@%d" % [sid, sq]))


func _make_shelf_tile(r: Dictionary, min_w: float) -> ShopCraftChrome.ShelfGoodsTile:
	var rid := String(r.id)
	var tile := ShopCraftChrome.ShelfGoodsTile.new()
	tile.custom_minimum_size = Vector2(min_w, 134)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.item_name = String(r.name)
	tile.icon_tex = UI.Icons.item(String(r.icon_id))
	tile.price = int(r.price)
	tile.owned = int(r.owned)
	tile.unlocked = bool(r.unlocked)
	tile.camp_req = int(r.camp)
	tile.rarity = String(r.get("rarity", "common"))
	tile.is_selected = (rid == _sel_staple_id)
	tile.motion_enabled = motion_enabled
	tile.pressed.connect(func():
		_sel_staple_id = rid
		sound_requested.emit("abacus_clack")
		_rebuild_folio())
	return tile


## ── 3. 回收寄售柜：绀青账台布 + 鉴物木盘 + 实时倾角黄铜天平 + 大福帐单 ────────────
func _fill_sell_counter() -> void:
	var rows: Array = _shop.get("sell_rows", [])
	if rows.is_empty():
		var empty_strip := _make_washi_strip()
		body_host.add_child(empty_strip)
		var em := Label.new()
		em.text = "暂无可售物品 · 秘银不可售"
		em.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(em, &"body")
		em.add_theme_color_override("font_color", UI.MUTED)
		empty_strip.add_child(em)
		_configure_seal("暂无可售器物", false, "", "", Callable())
		return

	var sel_row: Dictionary = {}
	for r_raw in rows:
		var r: Dictionary = r_raw
		if String(r.key) == _sel_sell_key:
			sel_row = r
			break
	if sel_row.is_empty():
		sel_row = rows[0]
		_sel_sell_key = String(sel_row.key)

	var max_q := int(sel_row.qty)
	_sell_qty = clampi(_sell_qty, 1, max_q)
	var payout := int(sel_row.unit_price) * _sell_qty

	# Indigo Ledger Cloth Countertop Container
	var desk := PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color("1f2e42") # Indigo merchant appraisal cloth (绀青账台布)
	dsb.shadow_color = Color(0.04, 0.06, 0.09, 0.44)
	dsb.shadow_size = 6
	dsb.shadow_offset = Vector2(0, 3)
	dsb.content_margin_left = 10
	dsb.content_margin_right = 10
	dsb.content_margin_top = 10
	dsb.content_margin_bottom = 10
	desk.add_theme_stylebox_override("panel", dsb)
	desk.draw.connect(func():
		var s := desk.size
		desk.draw_rect(Rect2(4, 0, s.x - 8, 1.5), Color("d6b272", 0.45))
		desk.draw_rect(Rect2(4, s.y - 1.5, s.x - 8, 1.5), Color("d6b272", 0.35)))
	body_host.add_child(desk)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	desk.add_child(split)

	# Left: Wooden Appraisal Tray (鉴物木盘, 392px)
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color("261b13")
	tsb.content_margin_left = 8
	tsb.content_margin_right = 8
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	tray.add_theme_stylebox_override("panel", tsb)
	split.add_child(tray)

	var tray_col := VBoxContainer.new()
	tray_col.add_theme_constant_override("separation", 6)
	tray.add_child(tray_col)

	var tray_hdr := Label.new()
	tray_hdr.text = CopyCatalog.SHOP["sell_tray_hint"]
	Typography.apply(tray_hdr, &"caption")
	tray_hdr.add_theme_font_size_override("font_size", 11)
	tray_hdr.add_theme_color_override("font_color", Color("d8c3a0"))
	tray_col.add_child(tray_hdr)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(372, 274)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray_col.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)

	for r_raw in rows:
		var r: Dictionary = r_raw
		var rkey := String(r.key)
		var is_sel := (rkey == _sel_sell_key)
		var cell := ShopCraftChrome.PaulowniaCubbyCell.new()
		cell.custom_minimum_size = Vector2(114, 92)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.item_name = String(r.name).get_slice(" ·", 0)
		cell.price_badge = "+%d" % int(r.unit_price)
		cell.icon_tex = UI.Icons.item(String(r.icon_id))
		cell.qty = int(r.qty)
		cell.rarity = String(r.get("rarity", "common"))
		cell.is_selected = is_sel
		cell.motion_enabled = motion_enabled
		cell.pressed.connect(func():
			_sel_sell_key = rkey
			_sell_qty = 1
			sound_requested.emit("abacus_clack")
			_rebuild_folio())
		grid.add_child(cell)

	# Right: Live Brass Balance Scale + Daifukucho Washi Appraisal Receipt (252px)
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(252, 0)
	right_col.add_theme_constant_override("separation", 8)
	split.add_child(right_col)

	var scale := ShopCraftChrome.BrassBalanceScale.new()
	scale.motion_enabled = motion_enabled
	scale.set_appraisal(UI.Icons.item(String(sel_row.icon_id)), payout)
	right_col.add_child(scale)

	# Ruled Washi Daifukucho Receipt Slip (大福帐估价单) with subtle bottom-right vermilion "大福" stamp
	var receipt := _make_washi_strip()
	receipt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	receipt.draw.connect(func():
		var rs := receipt.size
		if rs.x > 80.0 and rs.y > 90.0:
			var sr := Rect2(rs.x - 42.0, rs.y - 42.0, 28.0, 28.0)
			receipt.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.08))
			receipt.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.34), false, 1.4)
			var fh: Font = Typography.HEADING
			if fh != null:
				receipt.draw_string(fh, Vector2(sr.position.x + 7.5, sr.position.y + 12.5), "大", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.74, 0.22, 0.16, 0.42))
				receipt.draw_string(fh, Vector2(sr.position.x + 7.5, sr.position.y + 23.5), "福", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.74, 0.22, 0.16, 0.42)))
	right_col.add_child(receipt)
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 6)
	receipt.add_child(rcol)

	var r_title := Label.new()
	r_title.text = "大福帐 · 估价单"
	Typography.apply(r_title, &"caption")
	r_title.add_theme_font_size_override("font_size", 10)
	r_title.add_theme_color_override("font_color", UI.SEAL)
	rcol.add_child(r_title)

	var r_name := Label.new()
	r_name.text = String(sel_row.name)
	r_name.clip_text = true
	Typography.apply(r_name, &"heading")
	r_name.add_theme_font_size_override("font_size", 14)
	r_name.add_theme_color_override("font_color", UI.INK)
	rcol.add_child(r_name)

	rcol.add_child(_rule())

	var prop: Dictionary = _shop.get("proprietor", {})
	var bonus_pct := int(prop.get("sell_bonus_pct", 0))
	var r_meta := Label.new()
	r_meta.text = "持有：%d 件\n单价：%d 金%s" % [
		max_q, int(sel_row.unit_price),
		("（阿铃 +%d%%）" % bonus_pct) if bonus_pct > 0 else ""]
	Typography.apply(r_meta, &"caption")
	r_meta.add_theme_font_size_override("font_size", 11)
	r_meta.add_theme_color_override("font_color", UI.MUTED)
	rcol.add_child(r_meta)

	if max_q > 1:
		var qrow := HBoxContainer.new()
		qrow.add_theme_constant_override("separation", 5)
		var opts: Array[int] = [1]
		if max_q >= 5:
			opts.append(5)
		if max_q > 1 and not opts.has(max_q):
			opts.append(max_q)
		for qv: int in opts:
			var nb := Button.new()
			nb.text = ("全售(%d)" % qv) if (qv == max_q and qv != 1 and qv != 5) else ("×%d" % qv)
			ForgeButtons.style_bamboo_notch(nb, _sell_qty == qv)
			var pick := qv
			nb.pressed.connect(func():
				_sell_qty = pick
				sound_requested.emit("abacus_clack")
				_rebuild_folio())
			qrow.add_child(nb)
		rcol.add_child(qrow)

	var bonus_note := ("（含阿铃 +%d%%）" % bonus_pct) if bonus_pct > 0 else ""
	var kind := String(sel_row.kind)
	var rid := String(sel_row.id)
	var ruid := int(sel_row.get("uid", 0))
	var sq := _sell_qty
	_configure_seal("寄售换金 · +%d" % payout, true, "实收金币 +%d（单价 %d%s）" % [payout, int(sel_row.unit_price), bonus_note], "", func():
		sound_requested.emit("seal")
		stamp_fx.trigger("售")
		stage.trigger_fx("sell", true)
		if kind == "item":
			shop_action_requested.emit("shop_sell_item", "%s@%d" % [rid, sq])
		elif kind == "material":
			shop_action_requested.emit("shop_sell_material", "%s@%d" % [rid, sq])
		elif kind == "inscription":
			shop_action_requested.emit("shop_sell_inscription", str(ruid)))

	var dup_cnt := int(_shop.get("dup_curio_count", 0))
	var dup_gold := int(_shop.get("dup_curio_gold", 0))
	if dup_cnt > 0:
		var dup_btn := Button.new()
		dup_btn.text = "清冗余珍玩 +%d" % dup_gold
		dup_btn.tooltip_text = CopyCatalog.SHOP["sell_duplicates_fmt"] % dup_cnt
		ForgeButtons.style_quiet_salvage(dup_btn, false)
		dup_btn.pressed.connect(func():
			sound_requested.emit("seal")
			stamp_fx.trigger("售")
			stage.trigger_fx("sell", true)
			shop_action_requested.emit("shop_sell_curios_all", ""))
		secondary_slot.add_child(dup_btn)


## ── 4. 行商特惠摊（仅行商集市日出现）：三笔限量急料 / 优率易货 / 珍品 ───────────────
func _fill_caravan_stall() -> void:
	var offers: Array = _camp_hub.get("caravan_offers", [])
	if offers.is_empty():
		_configure_seal("今日未开市", false, "", "静候下季行商入营", Callable())
		return
	_sel_caravan_idx = clampi(_sel_caravan_idx, 0, offers.size() - 1)

	var cards_row := HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 10)
	body_host.add_child(cards_row)

	for i in offers.size():
		var raw: Dictionary = offers[i]
		var oid := String(raw.get("id", ""))
		var bought := bool(raw.get("bought", false))
		var selected := (i == _sel_caravan_idx)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("f8efd9") if selected else (Color("e3d8c2a8") if bought else Color("ede2ca"))
		sb.set_border_width_all(0)
		sb.set_corner_radius_all(3)
		sb.shadow_size = 5 if selected else 2
		sb.shadow_offset = Vector2(0, 2)
		sb.shadow_color = Color(0.08, 0.05, 0.02, 0.34 if selected else 0.18)
		sb.content_margin_left = 10.0
		sb.content_margin_right = 10.0
		sb.content_margin_top = 10.0
		sb.content_margin_bottom = 10.0
		card.add_theme_stylebox_override("panel", sb)
		var sel_flag := selected
		card.draw.connect(func():
			if sel_flag:
				card.draw_rect(Rect2(2.0, 0.0, card.size.x - 4.0, 2.0), UI.SEAL))
		var pick_i := i
		card.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
				_sel_caravan_idx = pick_i
				sound_requested.emit("abacus_clack")
				_rebuild_folio())
		cards_row.add_child(card)

		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 4)
		card.add_child(col)

		var tag_l := Label.new()
		tag_l.text = "已成交" if bought else ("特料" if oid == "supply" else ("易货" if oid == "barter" else "珍品"))
		Typography.apply(tag_l, &"caption")
		tag_l.add_theme_font_size_override("font_size", 11)
		tag_l.add_theme_color_override("font_color", UI.MUTED if bought else UI.SEAL)
		col.add_child(tag_l)

		var title_l := Label.new()
		title_l.text = String(raw.get("title", ""))
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Typography.apply(title_l, &"heading")
		title_l.add_theme_font_size_override("font_size", 13)
		title_l.add_theme_color_override("font_color", UI.MUTED if bought else UI.INK)
		col.add_child(title_l)

		var rew_l := Label.new()
		rew_l.text = "+%s" % String(raw.get("reward_text", ""))
		Typography.apply(rew_l, &"caption")
		rew_l.add_theme_font_size_override("font_size", 12)
		rew_l.add_theme_color_override("font_color", UI.MUTED if bought else UI.GREEN)
		col.add_child(rew_l)

		var cost_l := Label.new()
		cost_l.text = String(raw.get("cost_text", ""))
		Typography.apply(cost_l, &"caption")
		cost_l.add_theme_font_size_override("font_size", 11)
		cost_l.add_theme_color_override("font_color", UI.MUTED)
		col.add_child(cost_l)

	var cur: Dictionary = offers[_sel_caravan_idx]
	var cur_id := String(cur.get("id", ""))
	var cur_bought := bool(cur.get("bought", false))
	var act: Dictionary = cur.get("action", {})
	var can_buy := (not cur_bought) and bool(act.get("ok", false))
	var strip := _make_washi_strip()
	body_host.add_child(strip)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 3)
	strip.add_child(sv)
	var sh := Label.new()
	sh.text = "%s · +%s" % [String(cur.get("title", "")), String(cur.get("reward_text", ""))]
	Typography.apply(sh, &"heading")
	sh.add_theme_font_size_override("font_size", 13)
	sh.add_theme_color_override("font_color", UI.INK)
	sv.add_child(sh)
	var sd := Label.new()
	sd.text = String(cur.get("subtitle", "行商每笔当日限购 1 次。"))
	sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(sd, &"body")
	sd.add_theme_font_size_override("font_size", 12)
	sd.add_theme_color_override("font_color", UI.MUTED)
	sv.add_child(sd)

	var bought_n := (_camp_hub.get("caravan_bought", []) as Array).size()
	var btn_txt := "已售罄" if cur_bought else ("兑换 · %s" % String(cur.get("cost_text", "")) if cur_id == "barter" else "购买 · %s" % String(cur.get("cost_text", "")))
	var cost_line := "今日限购 %d / %d" % [bought_n, offers.size()]
	_configure_seal(btn_txt, can_buy, cost_line, String(act.get("reason", "")), func():
		sound_requested.emit("seal")
		stamp_fx.trigger("成")
		stage.trigger_fx("daily", true)
		shop_action_requested.emit("camp_caravan_buy", cur_id))


func _make_washi_strip() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.padded_ornament("f4ecd9", "d8caa9", 12.0, 9.0, "panel", false, "washi_inlay"))
	p.draw.connect(func():
		var s := p.size
		if s.x > 16.0 and s.y > 16.0:
			UI.draw_washi_grain(p, Rect2(Vector2.ZERO, s), 0.22, Color(1.0, 0.98, 0.92)))
	return p


## ── 阿铃掌柜漆木小茶托（复用 CampNpcQuickMenu）───────────────────────────────────
func _osuzu_perk_badge() -> String:
	var prop: Dictionary = _shop.get("proprietor", {})
	var b_disc := int(prop.get("buy_discount_pct", 0))
	var s_bon := int(prop.get("sell_bonus_pct", 0))
	if b_disc > 0 or s_bon > 0:
		return "购−%d%% 售+%d%%" % [b_disc, s_bon]
	return "升情谊享折"


func _open_osuzu_card() -> void:
	if quick_menu == null:
		return
	if not active_station.is_empty():
		close_drawer()
	sound_requested.emit("wood")
	var anchor: Vector2 = stage.proprietor_anchor_pos() if stage != null else Vector2(532.0, 360.0)
	if stage != null:
		stage.set_quick_menu_open(true)
	quick_menu.open_near(anchor, _snapshot, BagShop.PROPRIETOR_NPC_ID, "shop", _env, _daylight, _osuzu_perk_badge())


func _close_osuzu_card() -> void:
	if quick_menu != null:
		quick_menu.close_menu()
	if stage != null:
		stage.set_quick_menu_open(false)


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 1)
	r.color = Color(0.56, 0.45, 0.31, 0.28)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
