extends SceneTree
## 图鉴 3.0「博物标本木匣 × 贴裱图版」原生 1120×700 实窗截图巡检脚本（隔离内存模型，绝不读写玩家存档）。
const Game = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Provider = preload("res://scripts/models/expedition/expedition_provider.gd")
const Controller = preload("res://scripts/controllers/expedition_controller.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")

const OUT_DIR := "res://.local/artifacts/codex-preview"

func _initialize() -> void:
	call_deferred("_run")


func _settle(frames := 8) -> void:
	for i in frames:
		await process_frame


func _capture_window(window: Window, filename: String) -> void:
	await _settle(6)
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(OUT_DIR.path_join(filename))
		print("SAVED: ", OUT_DIR.path_join(filename), " ", image.get_size())


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var game := Game.instantiate()
	root.add_child(game)
	var model := Model.new()
	model.record_codex_defeat([
		"Monsters/Swamp/Infiltrator",
		"Monsters/Undead/Scout",
		"Monsters/Void/Colossus",
		"Monsters/Swamp/FungalGiant",
	])
	model.record_codex_defeat(["Monsters/Swamp/Infiltrator", "Monsters/Swamp/Infiltrator", "Monsters/Swamp/FungalGiant"])
	model.record_codex_encounter(["Monsters/Void/VoidMage", "Monsters/Swamp/Basilisk"])
	model.state.cleared = [Expedition.stage_id_at(0), Expedition.stage_id_at(1)]
	game.render(model.snapshot())
	game.refs.motion.set_pressed(true)
	await _settle(10)

	await _capture_window(game.get_window(), "01-camp-dock-three-tabs.png")
	var standard_size := Vector2i(2240, 1400)

	game._navigate("codex")
	game.management_window.size = standard_size
	await _capture_window(game.management_window, "02-codex-monsters-gallery.png")

	game.codex_page.open_entry("monsters", "Monsters/Swamp/FungalGiant")
	await _capture_window(game.management_window, "03-codex-monster-drawer-boss.png")

	# Codex 9.0 Showcase 1: Pullable translucent washi margin slip slid open over right page
	game.codex_page.detail_margin_slip.set_open(true, false)
	await _capture_window(game.management_window, "15-codex-v9-margin-slip.png")
	game.codex_page.detail_margin_slip.set_open(false, false)

	# Codex 9.0 Showcase 2: Brass magnifying loupe picked up and inspecting the Boss at 4x NEAREST
	game.codex_page.interactive_layer.set_loupe_active(true, false)
	var stage_ctr: Vector2 = game.codex_page.stage_frame.get_global_rect().get_center() - game.codex_page.global_position
	game.codex_page.interactive_layer.set_loupe_position(stage_ctr + Vector2(12.0, -8.0))
	await _capture_window(game.management_window, "16-codex-v9-brass-loupe.png")
	game.codex_page.interactive_layer.set_loupe_active(false, false)

	# Codex 9.0 Showcase 3: Desk andon lantern toggled off (crisp shoji window daylight)
	game.codex_page.interactive_layer.toggle_lantern(false)
	await _capture_window(game.management_window, "17-codex-v9-window-daylight.png")
	game.codex_page.interactive_layer.toggle_lantern(false)

	game.codex_page.open_entry("monsters", "Monsters/Undead/Banshee")
	game.codex_page.rubbing_overlay.trigger_rub_burst(Vector2(180.0, 110.0), false)
	await _capture_window(game.management_window, "04-codex-monster-drawer-unseen.png")

	game.codex_page.close_detail()
	game.codex_page._select_volume("humans", true)
	await _capture_window(game.management_window, "05-codex-humans-gallery.png")

	game.codex_page.open_entry("humans", "Humans/Knight/Bulwark")
	await _capture_window(game.management_window, "06-codex-human-drawer.png")

	model.execute("npc_interact", "pet_mikan@talk")
	model.execute("npc_interact", "innkeeper_osuzu@talk")
	game.render(model.snapshot())
	game.codex_page.open_entry("neighbors", "pet_mikan")
	await _capture_window(game.management_window, "09-codex-neighbors-spread.png")

	game.climate_chronicle = {
		"phenomena": ["rainbow", "fireflies", "full_moon", "morning_mist", "first_snow"],
		"spells": ["sakura_blizzard", "plum_rain", "winter_blizzard"],
		"terms": ["立春", "清明", "立夏", "夏至", "秋分", "霜降", "立冬", "冬至"],
		"occasions": ["new_year", "hanami", "mid_autumn", "caravan_market"],
	}
	game.codex_page.set_climate_chronicle(game.climate_chronicle)
	game.codex_page.set_current_climate({"solar_term_name": "立春", "spell_id": "sakura_blizzard", "occasion_id": ""}, ["rainbow"])
	game.codex_page.open_almanac_chronicle("phenomena")
	await _capture_window(game.management_window, "08-codex-almanac-chronicle.png")

	# 8b. 岁时卷 · 二十四节气（左页春夏秋冬 4×6 圆形物候像素章零滚动 + 右页立春当令时令景窗）
	game.codex_page.almanac_spread.select_category("terms", false)
	await _capture_window(game.management_window, "10-codex-almanac-solar-terms.png")

	# 8b2. 岁时卷 · 季候锋面（左页 5 条多日锋面演变长牌 + 右页樱吹雪当令景窗）
	game.codex_page.almanac_spread.select_category("spells", false)
	await _capture_window(game.management_window, "13-codex-almanac-spells.png")

	# 8b3. 岁时卷 · 岁时节庆（左页 8 传统节庆 + 4 营地事件分层展印 + 右页中秋夜空景窗）
	game.codex_page.almanac_spread.select_category("occasions", false)
	game.codex_page.almanac_spread.select_entry("occasions:mid_autumn", false)
	await _capture_window(game.management_window, "14-codex-almanac-occasions.png")

	# 8c. 地志卷 · 十大远征地域名所图会（展示踏破全彩泥金 / 初抵淡彩 / 未至墨拓三阶工艺 + 五关珠轨 + 栖息魔物直跳）
	var region_cleared: Array[String] = []
	for si in 12:
		region_cleared.append(Expedition.stage_id_at(si))
	model.state.cleared = region_cleared
	game.render(model.snapshot())
	game.codex_page._select_volume("regions", false)
	game.codex_page.regions_spread.select_region(0, false)
	await _capture_window(game.management_window, "11-codex-regions-spread.png")

	# 8d. 器物卷 · 百物器用图录（展示持有 / 曾得 / 未拥三阶工艺 + 32x32 2x/3x 像素器物 + 床之间花台）
	var item_pres := model.snapshot()
	item_pres["wood"] = 186
	item_pres["iron"] = 24
	item_pres["metals"] = 3
	item_pres["bag"] = {
		"slots": [
			{"kind": "material", "id": "wood", "qty": 186, "sell_unit": 2},
			{"kind": "material", "id": "iron", "qty": 24, "sell_unit": 7},
			{"kind": "material", "id": "metal", "qty": 3, "sell_unit": 0},
			{"kind": "item", "id": "sandglass", "qty": 2, "sell_unit": 58},
			{"kind": "item", "id": "fortune_omamori", "qty": 3, "sell_unit": 54},
			{"kind": "item", "id": "uji_tea_box", "qty": 4, "sell_unit": 32},
			{"kind": "item", "id": "celadon_censer", "qty": 1, "sell_unit": 105},
			{"kind": "item", "id": "sakura_branch_fan", "qty": 1, "sell_unit": 168},
			{"kind": "inscription", "id": "ironwall", "tier": 2, "owner_name": "铁卫"},
			{"kind": "oil", "id": "whetstone", "qty": 3},
		],
		"discovered": ["timber_bundle", "sandglass", "fortune_omamori", "uji_tea_box", "wagashi_box", "celadon_censer", "sakura_branch_fan"],
		"seasonal_discovered_ids": ["sakura_mochi", "sakura_branch_fan"],
	}
	game.codex_page.render(item_pres)
	game.codex_page.set_item_jumps({"bag": true, "shop": true, "forge": true, "expedition": true})
	game.codex_page.open_item_codex("item:sakura_branch_fan")
	await _capture_window(game.management_window, "12-codex-items-spread.png")

	var provider := Provider.new(model)
	var controller := Controller.new(game.expedition, game.floating_status)
	controller.bind_provider(provider)
	game._navigate("expedition")
	game.management_window.size = standard_size
	provider.request_stage(Expedition.stage_id_at(4))
	await _capture_window(game.management_window, "07-expedition-war-letter-codex.png")
	controller.unbind_provider()

	game.queue_free()
	await _settle(2)
	quit(0)
