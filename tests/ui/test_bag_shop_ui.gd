extends RefCounted
## 行囊与商铺界面回归测试：
## 34 枚 32×32 像素物品图集 + bag/shop 通用图标、CampDock 顶栏「行囊」与街景「商铺」入口、
## 零 OptionButton、行囊分类切换与二段寄售、商铺三工位/顶沿吊签互斥/铃子浮卡、Esc 逐层收回与减动效同步。

const GameScene = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Controller = preload("res://scripts/controllers/game_controller.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")


class MemorySaves extends RefCounted:
	var warning := ""
	var writable := true
	var data := {}
	func read() -> Dictionary: return {}
	func write(state: Dictionary) -> Error:
		data = state.duplicate(true)
		return OK
	func latest_reset_backup() -> String: return ""


class MemoryPrefs extends RefCounted:
	func read() -> Dictionary: return {}
	func write(_v: Dictionary) -> Error: return OK


func _count_option_buttons(node: Node) -> int:
	var n := 1 if node is OptionButton else 0
	for child in node.get_children():
		n += _count_option_buttons(child)
	return n


func run(tree: SceneTree, check: Callable) -> void:
	# 1. 全套图标完整性校验（通用 bag/shop SVG + 42 枚 32×32 像素物品图集，含 8 件四时风物）
	check.call(UI.icon("bag") != null and UI.icon("shop") != null, "bag_shop ui: universal bag and shop SVG icons resolve")
	var all_icons_ok := true
	for icon_id: String in ItemIcons.SLOTS.keys():
		var tex := ItemIcons.texture(icon_id)
		if tex == null or tex.get_width() != 32 or tex.get_height() != 32:
			all_icons_ok = false
	check.call(all_icons_ok and ItemIcons.SLOTS.size() >= 46, "bag_shop ui: all 46 bespoke 32x32 pixel item icons (incl. 4 linkage & 8 seasonal) resolve cleanly")

	var model := Model.new()
	model.state.camp = 6
	model.state.gold = 12000
	model.state.wood = 200
	for mk: String in ["iron", "hide", "dust", "ash", "amber"]:
		model.state.materials[mk] = 80
	BagShop.add_item(model.state, "sandglass", 2)
	BagShop.add_item(model.state, "uji_tea_box", 2)
	BagShop.add_item(model.state, "recruit_invite", 1)
	BagShop.add_item(model.state, "celadon_censer", 3)
	BagShop.add_item(model.state, "sakura_mochi", 2)
	BagShop.add_item(model.state, "sakura_branch_fan", 1)
	model.execute("forge_craft_inscription", "ironwall")
	model.execute("forge_brew_oil", "whetstone")

	var ctrl := Controller.new(model, MemorySaves.new(), MemoryPrefs.new())
	var ui: Control = GameScene.instantiate()
	tree.root.add_child(ui)
	ctrl.attach_view(ui, false)
	await tree.process_frame

	# 2. CampDock 5 建筑对称格局 + 本阵庭院内「商铺」与檐廊「商铺」入口
	check.call(ui.nav.has("bag") and ui.nav.bag.visible, "bag_shop ui: CampDock top bar exposes Bag entry")
	check.call(not ui.camp_dock.has_node("Shop") and ui.camp_dock.has_node("Forge/Plaque/Content/Caption") and ui.camp_dock.get_node("Forge/Plaque/Content/Caption").text == "锻造坊",
		"bag_shop ui: CampDock keeps clean symmetrical 5-building skyline without standalone Shop shed")
	check.call(ui.pages.camp._hotspot_buttons.has("shop") and ui.pages.camp.shop_panel == ui.pages.shop,
		"bag_shop ui: CampPage courtyard mounts permanent Shop stall hotspot and embeds ShopPage as unified 5th sub-room")
	check.call(ui.pages.has("bag") and ui.pages.has("shop"), "bag_shop ui: BagPage and ShopPage are mounted")

	# 3. 行囊页面测试：分类切换、零 OptionButton、二段快捷寄售
	ui._navigate("bag")
	await tree.process_frame
	check.call(ui.active_page == "bag" and ui.pages.bag.visible, "bag_shop ui: navigates to BagPage")
	check.call(ui.pages.bag.find_child("GoItemCodexButton", true, false) == null
		and ui.pages.bag.find_child("GoShopButton", true, false) != null,
		"bag_shop ui: header links to the shop")
	check.call(_count_option_buttons(ui.pages.bag) == 0, "bag_shop ui: zero OptionButton controls in BagPage")
	check.call(ui.pages.bag.grid_container.get_child_count() > 6, "bag_shop ui: BagPage renders cubby grid with items")
	ui.pages.bag.step_category(1)
	await tree.process_frame
	check.call(ui.pages.bag.active_category == "materials", "bag_shop ui: Q/E category stepping switches bag tab")
	check.call(ui.pages.bag.cat_buttons["materials"].text == BagShop.CATEGORY_LABELS["materials"],
		"bag_shop ui: category labels omit counts")
	ui.pages.bag._select_category("curios")
	await tree.process_frame
	check.call(ui.pages.bag.quick_sell_btn.visible and ui.pages.bag.quick_sell_btn.icon != null
		and ui.pages.bag.quick_sell_btn.icon_alignment == HORIZONTAL_ALIGNMENT_RIGHT,
		"bag_shop ui: quick-sell quote places the gold icon after the amount")
	ui.pages.bag.quick_sell_btn.pressed.emit()
	await tree.process_frame
	check.call(ui.pages.bag.quick_sell_btn.text.begins_with("确认寄售") and ui.pages.bag.quick_sell_btn.text.ends_with("×1")
		and ui.pages.bag.quick_sell_btn.icon == null,
		"bag_shop ui: quick-sell confirmation shows one item without a quote icon")
	check.call(ui.pages.bag.handle_escape(), "bag_shop ui: Escape disarms quick-sell confirmation first")

	# 4. 商铺页面测试：统一本阵第5子厅嵌入、全景/吊签互斥、三工位切换、铃子浮卡与减动效
	ui._navigate("shop")
	await tree.process_frame
	check.call(ui.active_page == "camp" and ui.pages.camp.active_drawer == "shop" and ui.pages.shop.visible, "bag_shop ui: navigates to ShopPage as unified 5th Camp sub-room")
	check.call(not ui.pages.shop.is_drawer_open(), "bag_shop ui: ShopPage enters panoramic interior by default")
	check.call(ui.pages.shop.get_node_or_null("VerandaDock") == null and not ui.pages.shop.eave_bar.visible,
		"bag_shop ui: ordinary panoramic shop has no bottom bar or station plaques")

	var shop_stage = ui.pages.shop.stage
	for st_key: String in ["daily", "staples", "sell"]:
		var hotspot: Rect2 = shop_stage._to_screen_rect(shop_stage.HOTSPOTS[st_key].rect)
		var motion := InputEventMouseMotion.new()
		motion.position = hotspot.get_center()
		if st_key == "sell":
			motion.position.y = hotspot.end.y - 4.0
		shop_stage._gui_input(motion)
		await tree.process_frame
		var slip: Rect2 = shop_stage._hover_slip.get_rect()
		check.call(shop_stage._hover_slip.visible and shop_stage._hover_lbl.text == shop_stage.HOTSPOTS[st_key].label
			and absf(slip.end.y - (hotspot.position.y - 8.0)) <= 1.0
			and absf(slip.get_center().x - hotspot.get_center().x) <= 1.0,
			"bag_shop ui: hover slip prefers above and stays centered on " + st_key)
	shop_stage.mouse_exited.emit()
	check.call(not shop_stage._hover_slip.visible, "bag_shop ui: leaving the shop stage hides the hover slip")

	for st_key: String in ["daily", "staples", "sell"]:
		ui.pages.shop.open_station(st_key)
		await tree.process_frame
		check.call(ui.pages.shop.active_station == st_key and ui.pages.shop.drawer.visible,
			"bag_shop ui: opens merchant folio for " + st_key)
		check.call(ui.pages.shop.eave_bar.visible and ui.pages.shop.get_node_or_null("VerandaDock") == null,
			"bag_shop ui: active shop station shows top plaques without a bottom bar for " + st_key)
		check.call(_count_option_buttons(ui.pages.shop) == 0,
			"bag_shop ui: zero OptionButton controls in ShopPage " + st_key)

	var shop_page = ui.pages.shop
	BagShop.add_item(model.state, "timber_bundle", BagShop.MAX_STACK - 1)
	shop_page.present(model.snapshot())
	shop_page._sel_staple_id = "timber_bundle"
	shop_page._staple_qty = 5
	shop_page.open_station("staples")
	var offer_description := shop_page.body_host.find_child("OfferDescription", true, false) as RichTextLabel
	check.call(offer_description != null
		and str(offer_description.get("source_text")).contains("[[icon:wood]]")
		and offer_description.get_parsed_text().contains(str(BagShop.wood_bundle_amount(int(model.state.camp)))),
		"bag_shop ui: timber bundle renders the wood icon and the current camp's exact payout")
	var bulk_quote := model.availability("shop_buy_staple", "timber_bundle@5")
	check.call(not bulk_quote.ok and not String(bulk_quote.reason).is_empty()
		and shop_page.primary_seal_btn.disabled
		and shop_page.ledge_cost.source_text.contains(String(bulk_quote.reason))
		and shop_page.seal_caption.source_text.ends_with("[[icon:gold]] %d" % int(bulk_quote.gold_cost)),
		"bag_shop ui: a bulk purchase above capacity explains the block and keeps its price icon")
	await tree.process_frame
	await tree.process_frame
	var scroll: ScrollContainer = shop_page._staples_scroll
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	var shelf_offset := scroll.scroll_vertical
	shop_page._staple_qty = 1
	shop_page._rebuild_folio()
	await tree.process_frame
	await tree.process_frame
	check.call(shelf_offset > 0 and shop_page._staples_scroll.scroll_vertical == shelf_offset,
		"bag_shop ui: rebuilding a selected shelf offer preserves the scroll position")
	check.call(not shop_page.primary_seal_btn.disabled and not shop_page.ledge_cost.visible
		and shop_page.seal_caption.source_text.ends_with("[[icon:gold]] %d" % int(model.availability("shop_buy_staple", "timber_bundle@1").gold_cost)),
		"bag_shop ui: reducing the order to fit the remaining space enables checkout")
	BagShop.remove_item(model.state, "timber_bundle", BagShop.MAX_STACK - 1)

	check.call(ui.pages.shop.handle_escape() and not ui.pages.shop.is_drawer_open(),
		"bag_shop ui: Escape closes active merchant folio")

	var market_snapshot: Dictionary = model.snapshot()
	market_snapshot["camp_hub"]["caravan_active"] = true
	ui.pages.shop.present(market_snapshot)
	var caravan_button: Button = ui.pages.shop.eave_buttons["caravan"]
	var cart: Rect2 = shop_stage._to_screen_rect(shop_stage.CART_RECT)
	var merchant_point := cart.position + cart.size * Vector2(0.17, 0.55)
	var cargo_point := cart.position + cart.size * Vector2(0.72, 0.63)
	check.call(not caravan_button.is_visible_in_tree() and shop_stage._hit_test(merchant_point) == "caravan"
		and shop_stage._hit_test(cargo_point) == "caravan", "bag_shop ui: both merchant and cart open the market stall")
	var cart_click := InputEventMouseButton.new()
	cart_click.position = cargo_point
	cart_click.button_index = MOUSE_BUTTON_LEFT
	cart_click.pressed = true
	shop_stage._gui_input(cart_click)
	check.call(ui.pages.shop.active_station == "caravan" and caravan_button.is_visible_in_tree(),
		"bag_shop ui: cart opens caravan folio with its station switcher")
	ui.pages.shop.present(model.snapshot())
	check.call(not ui.pages.shop.eave_bar.visible and not ui.pages.shop.is_drawer_open()
		and shop_stage._hit_test(shop_stage._to_screen_rect(shop_stage.CART_RECT).get_center()).is_empty(),
		"bag_shop ui: ending market day closes the folio and removes the cart hotspot")

	ui.pages.shop._open_osuzu_card()
	await tree.process_frame
	check.call(ui.pages.shop.quick_menu.is_open and ui.pages.shop.quick_menu.current_npc_id == "innkeeper_osuzu" and ui.pages.shop.quick_menu.current_venue_id == "shop",
		"bag_shop ui: Osuzu opens unified CampNpcQuickMenu for shop venue")
	check.call(not ui.pages.shop.quick_menu.perk_badge_text.is_empty(),
		"bag_shop ui: Osuzu QuickMenu displays shop perk badge")
	check.call(ui.pages.shop.stage.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and ui.pages.shop.stage._overlay.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"bag_shop ui: ShopStage & overlay use crisp TEXTURE_FILTER_NEAREST")
	ui.pages.shop.quick_menu.interact_requested.emit("innkeeper_osuzu", "venue:shop")
	await tree.process_frame
	check.call(not ui.pages.shop.stage.current_bubble_text().is_empty(),
		"bag_shop ui: Osuzu shop interaction renders overhead speech bubble")
	check.call(ui.pages.shop.handle_escape() and not ui.pages.shop.quick_menu.is_open,
		"bag_shop ui: Escape closes Osuzu QuickMenu cleanly")

	ui.pages.shop.set_motion_enabled(false)
	check.call(not ui.pages.shop.stage.motion_enabled, "bag_shop ui: reduced motion disables shop stage animation")

	# 5. 行囊「信物」分页：生效总加成摘要 + 拜访挚友直达本阵暖廊
	var nb_k := CampNpcs.ensure_state(model.state)
	nb_k.entries["blacksmith_genzo"] = {"met": true, "bond": 300}
	model.execute("npc_interact", "blacksmith_genzo@keepsake")
	model.execute("bag_equip_keepsake", "ks_blacksmith_genzo")
	ui._navigate("bag")
	await tree.process_frame
	ui.pages.bag._select_category("keepsakes")
	await tree.process_frame
	check.call(ui.pages.bag.keepsake_bonus_lbl.visible and ui.pages.bag.keepsake_bonus_lbl.text.contains("强化省金"),
		"bag_shop ui: BagPage keepsakes bar displays live active keepsake bonus summary")
	var visit_btn := ui.pages.bag.washi_body.find_child("VisitKeepsakeFriendBtn", true, false) as Button
	check.call(visit_btn != null and visit_btn.visible,
		"bag_shop ui: BagPage keepsake appraisal slip exposes quiet Visit Friend button")
	if visit_btn != null:
		visit_btn.pressed.emit()
		await tree.process_frame
	check.call(ui.active_page == "camp" and ui.pages.camp.active_drawer == "neighbors",
		"bag_shop ui: clicking Visit Friend jumps directly from BagPage keepsake to CampPage Veranda")

	# 6. 床之间珍玩陈设条、珍藏锁、未阅点与全游 5 处静默就地联动校验
	BagShop.add_item(model.state, "brocade_tea_jar", 1)
	BagShop.add_item(model.state, "temper_sand", 2)
	BagShop.add_item(model.state, "reroll_talisman", 2)
	BagShop.add_item(model.state, "recruit_invite", 2)
	BagShop.add_item(model.state, "war_drum_order", 2)
	model.changed.emit()
	await tree.process_frame

	ui._navigate("bag")
	await tree.process_frame
	ui.pages.bag.select_item_by_id("brocade_tea_jar", "curios")
	await tree.process_frame
	check.call(ui.pages.bag.curio_display_bar.visible, "bag_shop ui: Tokonoma CurioDisplayStrip is visible in curios tab")
	check.call(not BagShop.is_item_unseen(model.state, "brocade_tea_jar"), "bag_shop ui: select_item_by_id clears unseen dot")
	ui.pages.bag.primary_seal_btn.pressed.emit()
	await tree.process_frame
	check.call(BagShop.is_curio_displayed(model.state, "brocade_tea_jar") and not ui.pages.bag.quick_sell_btn.visible,
		"bag_shop ui: PrimarySeal displays curio in Tokonoma and protects single copy from quick-sell")
	ui.pages.bag.lock_item_btn.pressed.emit()
	await tree.process_frame
	check.call(BagShop.is_item_locked(model.state, "brocade_tea_jar") and ui.pages.bag.lock_item_btn.text == "已锁",
		"bag_shop ui: lock button toggles item lock cleanly")

	# 6a-ext. 俯视旅人案几沉浸交互校验：GPU 光影联动、翻角折笺、旅灯三档彩蛋、拖拽陈设与减动效
	var bag_p = ui.pages.bag
	bag_p.apply_environment_context({
		"daylight": Vector3(0.0, 0.25, 0.85),
		"season": 2,
		"rain_rate": 0.6,
		"snow_rate": 0.0,
		"weather_category": "rain",
		"weather_label": "小雨",
	})
	check.call(bag_p.desk_mat != null and float(bag_p.desk_mat.get_shader_parameter("night_weight")) > 0.8
		and float(bag_p.desk_mat.get_shader_parameter("rain_weight")) > 0.5,
		"bag_shop ui: BagPage desk lighting shader tracks live camp night & rain atmosphere")
	var lv0: int = bag_p.lamp_prop.lamp_level
	bag_p.lamp_prop.pressed.emit()
	check.call(bag_p.lamp_prop.lamp_level == (lv0 + 1) % 3,
		"bag_shop ui: tapping traveler oil lamp cycles wick brightness cleanly")
	check.call(bag_p.flip_slip != null and not bag_p.flip_slip.is_back and bag_p.flip_slip.has_back_content,
		"bag_shop ui: appraisal slip starts on concise front face with flip-corner provenance available")
	bag_p.set_motion_enabled(false)
	bag_p.flip_slip.toggle_flip()
	check.call(bag_p.flip_slip.is_back and bag_p.washi_back.get_child_count() >= 2,
		"bag_shop ui: flipping washi slip reveals provenance & appraisal rows on back face")
	check.call(bag_p.handle_escape() and not bag_p.flip_slip.is_back,
		"bag_shop ui: Escape turns flipped washi slip cleanly back to front face")
	# Physical drag-to-Tokonoma check (dragging celadon_censer onto curio_display_bar displays it)
	bag_p.select_item_by_id("celadon_censer", "curios")
	await tree.process_frame
	var censer_slot: Dictionary = bag_p._find_selected()
	bag_p._begin_drag(censer_slot, Vector2(200, 200))
	var rack_drop: Vector2 = bag_p._to_local(bag_p.curio_display_bar.get_global_rect().get_center())
	bag_p._finish_drag(rack_drop)
	await tree.process_frame
	check.call(BagShop.is_curio_displayed(model.state, "celadon_censer"),
		"bag_shop ui: dragging a curio onto the miniature Tokonoma alcove displays it directly")
	# Curio set hierarchy check: active set seal sits on Tokonoma top beam, bonus strip stays pure numeric, partner cubby shows gold diamond
	check.call(bag_p.curio_display_bar.active_set_names.has("茶席清赏")
		and not bag_p.curio_bonus_lbl.text.contains("茶席清赏")
		and bag_p.curio_bonus_lbl.text.contains("营地产出"),
		"bag_shop ui: active curio set plaque is separated from pure numeric Tokonoma bonus strip")
	var partner_marked := false
	var self_not_partner := true
	for c in bag_p.grid_container.get_children():
		if String(c.get("item_name")) == "锦纹茶罐" and bool(c.get("is_set_partner")):
			partner_marked = true
		if String(c.get("item_name")) == "青瓷香炉" and bool(c.get("is_set_partner")):
			self_not_partner = false
	check.call(partner_marked and self_not_partner,
		"bag_shop ui: selecting a curio subtly marks its set partner cubby without marking itself")
	var back_labels := []
	for lbl in bag_p.washi_back.find_children("*", "Label", true, false):
		back_labels.append((lbl as Label).text)
	var back_joined := "\n".join(back_labels)
	check.call(back_joined.contains("茶席清赏") and back_joined.contains("锦纹茶罐") and back_joined.contains("共鸣"),
		"bag_shop ui: back-face curio set block separates set title, member tags and pure resonance effect")
	# Physical Tokonoma diorama: seasonal scroll sync + two-step click (focus -> second click removes)
	bag_p.apply_environment_context({"season": 2, "daylight": Vector3(0.0, 0.3, 0.6), "rain_rate": 0.4})
	check.call(bag_p.curio_display_bar.season == 2 and bag_p.curio_display_bar.entries.size() >= 2,
		"bag_shop ui: Tokonoma diorama syncs live season & renders placed curio pedestals")
	bag_p.select_item_by_id("brocade_tea_jar", "curios")
	await tree.process_frame
	bag_p.curio_display_bar.curio_focused.emit("celadon_censer")
	await tree.process_frame
	check.call(bag_p.selected_key == "item:celadon_censer" and BagShop.is_curio_displayed(model.state, "celadon_censer"),
		"bag_shop ui: first tap on Tokonoma curio focuses it on fukusa without removing")
	bag_p.curio_display_bar.curio_remove_requested.emit("celadon_censer")
	await tree.process_frame
	check.call(not BagShop.is_curio_displayed(model.state, "celadon_censer"),
		"bag_shop ui: second tap or drag-off removes focused curio from Tokonoma")
	# Physical Keepsake Obi diorama: reduced motion freezes pendulum sway cleanly
	bag_p._select_category("keepsakes")
	await tree.process_frame
	bag_p.set_motion_enabled(true)
	bag_p.keepsake_equip_bar.impulse_slot(0, 2.0)
	bag_p.set_motion_enabled(false)
	check.call(not bag_p.keepsake_equip_bar.motion_enabled and absf(float(bag_p.keepsake_equip_bar._angles[0])) < 0.001,
		"bag_shop ui: reduced motion freezes Keepsake Obi cord pendulum sway cleanly")
	bag_p._select_category("curios")
	bag_p.set_motion_enabled(true)
	# Unified interface, FlipCornerButton accessibility, accurate hover whisper, mid-drag tick resilience & reset_session
	check.call(bag_p.flip_slip.flip_corner_btn != null and bag_p.flip_slip.flip_corner_btn.visible and bag_p.flip_slip.flip_corner_btn.focus_mode == Control.FOCUS_ALL,
		"bag_shop ui: FlipCornerButton sits unobstructed above ScrollContainer with keyboard focus")
	bag_p.select_item_by_id("brocade_tea_jar", "curios")
	await tree.process_frame
	check.call(bag_p.appraisal_mat.hover_action_hint == bag_p.primary_seal_btn.text and bag_p.appraisal_mat.hover_action_hint != "轻放启封",
		"bag_shop ui: AppraisalMatProp hover whisper matches exact curio primary seal action")
	# Mid-drag background camp tick preserves lifted state cleanly
	var drag_slot: Dictionary = bag_p._find_selected()
	bag_p._begin_drag(drag_slot, Vector2(260, 260))
	bag_p.present(model.snapshot())
	var lifted_found := false
	for c in bag_p.grid_container.get_children():
		if bool(c.get("is_lifted")):
			lifted_found = true
	check.call(lifted_found and bag_p._dragging,
		"bag_shop ui: background snapshot refresh mid-drag preserves lifted cubby state")
	bag_p._cancel_drag()
	# Drag-out from Tokonoma alcove lifts ghost & removes when released outside alcove
	bag_p._begin_diorama_drag_out("curio", "brocade_tea_jar", UIIcons.texture_at(ItemIcons.id_for("brocade_tea_jar"), 48), bag_p.curio_display_bar.get_global_rect().get_center())
	check.call(bag_p.drag_ghost.active and bag_p.curio_display_bar.lifted_id == "brocade_tea_jar",
		"bag_shop ui: dragging curio off Tokonoma shows BagDragGhost and dims pedestal")
	bag_p._finish_diorama_drag_out(Vector2(100, 300))
	await tree.process_frame
	check.call(not BagShop.is_curio_displayed(model.state, "brocade_tea_jar") and not bag_p.drag_ghost.active,
		"bag_shop ui: dropping dragged-out curio outside Tokonoma removes it cleanly")
	# Re-display brocade_tea_jar and verify reset_session() cleans transient bag state
	bag_p.flip_slip.toggle_flip()
	bag_p.reset_session()
	check.call(bag_p.active_category == "all" and not bag_p.flip_slip.is_back and bag_p._sell_armed_key.is_empty(),
		"bag_shop ui: reset_session clears flipped slip, category & transient state cleanly")
	bag_p.finish_session_reset(model.snapshot())
	var UiAudioScript = load("res://scripts/views/shared/ui_audio.gd")
	var new_cues_ok := true
	for cue in ["porcelain_tap", "silk_rustle", "sand_pour", "incense_ignite", "pouch_cinch", "lamp_wick"]:
		if not (UiAudioScript.KNOWN_KINDS as Array).has(cue) or not (UiAudioScript.SHOP_VOLUME_DB as Dictionary).has(cue):
			new_cues_ok = false
	check.call(new_cues_ok, "bag_shop ui: all 6 new material/ritual procedural foley cues are registered cleanly")

	# 6b. 远征符令挂札
	ui._navigate("expedition")
	check.call(ui.expedition.charm_prep_button != null and ui.expedition.charm_prep_button.visible,
		"bag_shop ui: Expedition prep bar reveals quiet TeamCharmButton when owning war_drum_order")

	# 6c. 居所天赋洗练符就地入口
	ui._navigate("roster")
	await tree.process_frame
	check.call(ui.talent_talisman_btn != null and ui.talent_talisman_btn.visible,
		"bag_shop ui: Residence talent block reveals quiet TalentTalismanButton when owning reroll_talisman")

	# 6d. 锻造坊刀铭省料砂条
	ui._open_forge_station("inscriptions")
	await tree.process_frame
	var temper_btn := ui.pages.forge.body_host.find_child("SprinkleTemperSandButton", true, false) as Button
	check.call(temper_btn != null and temper_btn.visible,
		"bag_shop ui: Forge inscriptions station reveals quiet SprinkleTemperSandButton when owning temper_sand")
	if temper_btn != null:
		temper_btn.pressed.emit()
		await tree.process_frame
	check.call(int(model.state.inventory.charms.temper_ready) == 1,
		"bag_shop ui: clicking Forge SprinkleTemperSandButton activates temper_ready")

	# 6e. 本阵招贤馆招贤帖入口
	ui._navigate("camp")
	ui.pages.camp.open_drawer("visitors", true)
	await tree.process_frame
	check.call(ui.pages.camp.invite_tea_btn != null and ui.pages.camp.invite_tea_btn.visible,
		"bag_shop ui: Camp Visitors hall reveals quiet RecruitInviteButton when owning recruit_invite")

	# 6f. 商铺铃子小茶托行囊赠盒入口
	ui._navigate("shop")
	await tree.process_frame
	ui.pages.shop._open_osuzu_card()
	await tree.process_frame
	check.call(ui.pages.shop.quick_menu._bag_gift_btn != null and ui.pages.shop.quick_menu._bag_gift_btn.visible,
		"bag_shop ui: CampNpcQuickMenu reveals quiet QuickBagGiftAction when owning neighbor gift boxes")
	var osz_b0 := int(CampNpcs.entry_row(model.state, "innkeeper_osuzu").get("bond", 0))
	ui.pages.shop.quick_menu.interact_requested.emit("innkeeper_osuzu", "bag_gift:uji_tea_box")
	await tree.process_frame
	check.call(int(CampNpcs.entry_row(model.state, "innkeeper_osuzu").get("bond", 0)) > osz_b0,
		"bag_shop ui: bag_gift dispatch from CampNpcQuickMenu gifts Uji Tea Box directly")

	ctrl.dispose()
	ui.queue_free()
	await tree.process_frame
