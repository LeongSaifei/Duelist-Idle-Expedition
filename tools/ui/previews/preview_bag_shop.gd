extends SceneTree
## Isolated visual capture tool for Backpack ("行囊"), Yorozuya Shop ("商铺"), and 32x32 Pixel Item Icons.
## Captures 9 real screenshots into .local/artifacts/bag-shop/ without touching player saves.

const MainScene = preload("res://scenes/main.tscn")
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")

class PreviewShell extends "res://scripts/main.gd":
	func _run_smoke() -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames := 5) -> void:
	for _i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw


func _snap(win: Window, path: String) -> void:
	win.grab_focus()
	for _attempt in range(16):
		await RenderingServer.frame_post_draw
		var img: Image = win.get_texture().get_image()
		if img != null and not img.is_empty():
			img.save_png(path)
			return
		await create_timer(0.04).timeout


func _run() -> void:
	var folder := ProjectSettings.globalize_path("res://.local/artifacts/bag-shop/")
	DirAccess.make_dir_recursive_absolute(folder)

	var app: Control = MainScene.instantiate()
	app.set_script(PreviewShell)
	root.add_child(app)
	await _settle(6)

	var ctrl = app.controller
	ctrl.saves.path = "user://preview_bag_shop_isolated.json"
	ctrl.preferences.path = "user://preview_bag_shop_prefs.cfg"

	# Populate rich mid-game inventory, curios, forged gear, oils, and Osuzu bond Lv.3
	var m = ctrl.model
	m.state.camp = 8
	m.state.gold = 14800
	m.state.wood = 320
	m.state.metals = 2
	for k: String in ["iron", "hide", "dust", "ash", "amber"]:
		m.state.materials[k] = 120
	m.state.npc_bonds["entries"][BagShop.PROPRIETOR_NPC_ID] = {"met": true, "bond": 140}
	BagShop.add_item(m.state, "timber_bundle", 4)
	BagShop.add_item(m.state, "sandglass", 3)
	BagShop.add_item(m.state, "fortune_omamori", 2)
	BagShop.add_item(m.state, "artisan_crate", 2)
	BagShop.add_item(m.state, "reroll_talisman", 2)
	BagShop.add_item(m.state, "swift_edict", 1)
	BagShop.add_item(m.state, "uji_tea_box", 3)
	BagShop.add_item(m.state, "wagashi_box", 2)
	BagShop.add_item(m.state, "whetstone_gift", 2)
	BagShop.add_item(m.state, "carved_inu", 1)
	BagShop.add_item(m.state, "celadon_censer", 3)
	BagShop.add_item(m.state, "makie_inro", 2)
	BagShop.add_item(m.state, "brocade_tea_jar", 2)
	BagShop.add_item(m.state, "amber_netsuke", 1)
	BagShop.add_item(m.state, "ancient_mirror", 1)
	BagShop.add_item(m.state, "gold_leaf_fan", 2)
	m.execute("bag_use", "fortune_omamori")
	m.execute("forge_craft_inscription", "ironwall")
	m.execute("forge_craft_inscription", "ember")
	m.execute("forge_equip_inscription", "1@knight")
	m.execute("forge_brew_oil", "whetstone")
	m.execute("forge_brew_oil", "vermilion")

	var ui = app.view
	ui.pages.shop.set_motion_enabled(false)
	ui.pages.bag.set_motion_enabled(false)
	ui.render(m.snapshot())
	await _settle()

	# 1. Desktop CampDock showing top bar "行囊 · 图鉴 · 战斗" + town "商铺" building
	await _snap(root, folder + "01_camp_dock_entries.png")

	# 2. BagPage All Items (Paulownia cubby chest + Washi appraisal slip)
	ui._navigate("bag")
	ui.pages.bag._select_category("all")
	ui.pages.bag.selected_key = "item:sandglass"
	ui.pages.bag._rebuild_grid()
	ui.pages.bag._rebuild_detail()
	await _settle(6)
	await _snap(ui.management_window, folder + "02_bag_all_items.png")

	# 3. BagPage Gifts tab (1-click neighbor slips with artisan highlight)
	ui.pages.bag._select_category("gifts")
	ui.pages.bag.selected_key = "item:whetstone_gift"
	ui.pages.bag._rebuild_grid()
	ui.pages.bag._rebuild_detail()
	await _settle()
	await _snap(ui.management_window, folder + "03_bag_gift_picker.png")

	# 4. BagPage Gear & Oils tab (direct 1-click inscription equip & battle oil pour)
	ui.pages.bag._select_category("gear")
	ui.pages.bag.selected_key = "oil:whetstone"
	ui.pages.bag._rebuild_grid()
	ui.pages.bag._rebuild_detail()
	await _settle()
	await _snap(ui.management_window, folder + "04_bag_gear_oils.png")

	# 5. ShopPage Daytime Panoramic Interior (Camp Lv.8 w/ live sky windows + Maneki-neko + Osuzu)
	ui._navigate("shop")
	ui.pages.shop.set_environment(Vector3(0.05, 0.08, 0.2), 0, 0.5)
	await _settle(6)
	await _snap(ui.management_window, folder + "05_shop_panorama_day.png")

	# 6. ShopPage Moonlit Evening Interior (warm glowing paper chochin lanterns + moon)
	ui.pages.shop.set_environment(Vector3(0.88, 0.12, 0.85), 2, 0.5)
	await _settle()
	await _snap(ui.management_window, folder + "06_shop_panorama_night.png")

	# Restore crisp daytime lighting for merchant folios
	ui.pages.shop.set_environment(Vector3(0.05, 0.08, 0.2), 0, 0.5)

	# 7. ShopPage Daily Bargain Stall folio
	ui.pages.shop.open_station("daily")
	await _settle()
	await _snap(ui.management_window, folder + "07_shop_daily_stall.png")

	# 8. ShopPage Permanent Staples folio
	ui.pages.shop.open_station("staples")
	await _settle()
	await _snap(ui.management_window, folder + "08_shop_staples.png")

	# 9. ShopPage Consignment Sell Counter folio (curios + batch clear duplicates)
	ui.pages.shop.open_station("sell")
	await _settle()
	await _snap(ui.management_window, folder + "09_shop_sell_counter.png")

	# 10. ShopPage Proprietor Osuzu Visit Card
	ui.pages.shop.close_drawer()
	ui.pages.shop._open_osuzu_card()
	await _settle()
	await _snap(ui.management_window, folder + "10_shop_osuzu_visit.png")
	ui.pages.shop._close_osuzu_card()

	DirAccess.remove_absolute("user://preview_bag_shop_isolated.json")
	DirAccess.remove_absolute("user://preview_bag_shop_prefs.cfg")
	print("BAG_SHOP_PREVIEW_COMPLETE")
	quit()
