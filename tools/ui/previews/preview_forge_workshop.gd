extends SceneTree
## Isolated visual capture tool for the redesigned Japanese Craft Forge Workshop ("锻造坊").
## Captures 9 real screenshots into .local/artifacts/forge-workshop/ without touching player saves.

const MainScene = preload("res://scenes/main.tscn")
const Data = preload("res://scripts/models/game_data.gd")
const ForgeWorkshop = preload("res://scripts/models/workshop/forge_workshop.gd")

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
	win.always_on_top = true
	win.show()
	win.grab_focus()
	for _attempt in range(16):
		await RenderingServer.frame_post_draw
		var img: Image = win.get_texture().get_image()
		if img != null and not img.is_empty():
			img.save_png(path)
			return
		await create_timer(0.04).timeout


func _run() -> void:
	var folder := ProjectSettings.globalize_path("res://.local/artifacts/forge-workshop/")
	DirAccess.make_dir_recursive_absolute(folder)

	var app: Control = MainScene.instantiate()
	app.set_script(PreviewShell)
	root.add_child(app)
	await _settle(6)

	var ctrl = app.controller
	ctrl.saves.path = "user://preview_forge_workshop_isolated.json"
	ctrl.preferences.path = "user://preview_forge_workshop_prefs.cfg"

	# Populate rich mid-game workshop state (Camp Lv.8, 3 forged inscriptions, 3 doctrines, brewed oils, Genzo bond Lv.3)
	var m = ctrl.model
	m.state.camp = 8
	m.state.gold = 9500
	m.state.wood = 280
	for k in ["iron", "hide", "dust", "ash", "amber"]:
		m.state.materials[k] = 160
	m.state.npc_bonds["entries"][ForgeWorkshop.GENZO_NPC_ID] = {"met": true, "bond": 140}
	m.execute("forge_craft_inscription", "ironwall")
	m.execute("forge_craft_inscription", "farshot")
	m.execute("forge_craft_inscription", "gale")
	m.execute("forge_equip_inscription", "1@knight")
	m.execute("forge_equip_inscription", "2@ranger")
	m.execute("forge_research", "tempering")
	m.execute("forge_research", "smelting")
	m.execute("forge_research", "smelting")
	m.execute("forge_brew_oil", "whetstone")
	m.execute("forge_brew_oil", "ironwax")
	m.execute("forge_brew_oil", "vermilion")
	m.execute("forge_apply_oil", "whetstone@0")

	var ui = app.view
	ui._navigate("forge")
	ui.pages.forge.set_motion_enabled(false)
	ui.render(m.snapshot())
	await _settle()

	# 1. Pure panoramic daylight smithy (Camp Lv.8 with sacred Shimenawa + real Genzo sprite)
	RenderingServer.global_shader_parameter_set("camp_daylight", Vector4(0.05, 0.08, 0.20, 0.0))
	ui.pages.forge.set_environment(Vector3(0.05, 0.08, 0.2), 0, 0.5)
	ui.management_window.grab_focus()
	await create_timer(0.35).timeout
	await _settle(8)
	await _snap(ui.management_window, folder + "01_forge_panorama_day.png")

	# 2. Moonlit evening smithy (roaring Tatara firelight & warm Chochin lantern glow)
	RenderingServer.global_shader_parameter_set("camp_daylight", Vector4(0.90, 0.10, 0.85, 0.0))
	ui.pages.forge.set_environment(Vector3(0.90, 0.10, 0.85), 2, 0.48)
	await _settle()
	await _snap(ui.management_window, folder + "02_forge_panorama_night.png")

	# Restore crisp daytime lighting for craft folios
	RenderingServer.global_shader_parameter_set("camp_daylight", Vector4(0.05, 0.08, 0.20, 0.0))
	ui.pages.forge.set_environment(Vector3(0.05, 0.08, 0.2), 0, 0.5)

	# 3. Inscriptions Rack tab (medallion grid + 3 rivets + 1-click hero name slips + single Temper seal)
	ui.pages.forge.open_station("inscriptions")
	ui.pages.forge._ins_tab = 0
	ui.pages.forge._rebuild_folio()
	await _settle()
	await _snap(ui.management_window, folder + "03_forge_inscriptions_rack.png")

	# 4. Inscriptions Craft tab (6-pattern catalog + 3-stage Tier I/II/III growth showcase + Quench Weather tag)
	m.camp_calendar_context["weather"] = 2
	m.camp_calendar_context["quench_weather"] = true
	ui.render(m.snapshot())
	ui.pages.forge._ins_tab = 1
	ui.pages.forge._rebuild_folio()
	await _settle()
	await _snap(ui.management_window, folder + "04_forge_inscriptions_craft.png")
	m.camp_calendar_context["weather"] = 0
	m.camp_calendar_context["quench_weather"] = false
	ui.render(m.snapshot())

	# 5. Smelter folio (Left Crucible <-> Right Ingot Mold + single 6-cell cedar tray + bamboo notches)
	ui.pages.forge.open_station("smelt")
	await _settle()
	await _snap(ui.management_window, folder + "05_forge_smelt.png")

	# 6. Doctrines folio (4 carved slips with 5 brass rivets + single Research seal)
	ui.pages.forge.open_station("doctrines")
	await _settle()
	await _snap(ui.management_window, folder + "06_forge_doctrines.png")

	# 7. Oils folio (4 bespoke glazed ceramic flasks + crimson/indigo dual-team war banners + single Brew seal)
	ui.pages.forge.open_station("oils")
	await _settle()
	await _snap(ui.management_window, folder + "07_forge_oils.png")

	# 8. Genzo neighbor interaction popover
	ui.pages.forge.close_drawer()
	ui.pages.forge._open_genzo_card()
	await _settle()
	await _snap(ui.management_window, folder + "08_forge_genzo_visit.png")
	ui.pages.forge._close_genzo_card()

	# 9. Expedition map showing integrated TeamOilButton inside TeamPickerPill
	ui._navigate("expedition")
	await _settle()
	await _snap(ui.management_window, folder + "09_expedition_oil_pill.png")

	# 10. 50-Hero Late-Game Armory Nameplate Wall ("兵阁悬札名牌墙")
	ui._navigate("forge")
	ui.pages.forge.open_station("inscriptions")
	ui.pages.forge._ins_tab = 0
	ui.pages.forge._rebuild_folio()
	var demo_targets: Array = []
	var jobs := ["knight", "ranger", "cleric", "mage", "rogue", "warden"]
	var titles := ["重卫", "弓侍", "祈师", "术师", "暗忍", "统帅"]
	var visuals: Array[String] = Data.all_human_visuals()
	for i in range(50):
		var j_id: String = jobs[i % jobs.size()]
		var v_id: String = visuals[i % visuals.size()] if not visuals.is_empty() else ""
		var ins_lbl := "铁壁铭Ⅰ" if i == 0 else ("穿云铭Ⅰ" if i == 3 else ("炎纹铭Ⅱ" if i == 11 else ("疾风铭Ⅰ" if i == 14 else "")))
		var ins_kind := "ironwall" if i == 0 else ("farshot" if i == 3 else ("ember" if i == 11 else ("gale" if i == 14 else "")))
		demo_targets.append({
			"id": "knight" if i == 0 else ("demo_%02d" % i),
			"name": "%s%02d" % [titles[i % 6], i + 1],
			"job": j_id,
			"visual_id": v_id,
			"level": 12 + (i % 38),
			"gear": 6,
			"team": 0 if i < 5 else (1 if i < 10 else -1),
			"locked": i == 7,
			"inscription_uid": 1 if i == 0 else (2 if not ins_lbl.is_empty() else 0),
			"inscription_kind": ins_kind,
			"inscription_label": ins_lbl,
		})
	ui.pages.forge.anvil_table.set_equip_targets_preview(demo_targets)
	ui.pages.forge.anvil_table.open_roster_book()
	await _settle()
	await _snap(ui.management_window, folder + "10_forge_inscriptions_50heroes_book.png")
	ui.pages.forge.anvil_table.close_roster_book()

	DirAccess.remove_absolute("user://preview_forge_workshop_isolated.json")
	DirAccess.remove_absolute("user://preview_forge_workshop_prefs.cfg")
	print("FORGE_CRAFT_PREVIEW_COMPLETE")
	quit()
