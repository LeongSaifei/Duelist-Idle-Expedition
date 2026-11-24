extends RefCounted
## 养成面板的挂载点。
##
## 这两块是组员的新 UI 里没有的（他们删了工坊页、也没有天赋概念），
## 是我们这边"嫁接"上去的：天赋块插在旅团档案的属性行之后，材料栏挂在营地页顶部。
## 它们的挂载逻辑按"元数据/属性值"定位而不是按节点名，所以每次同步 main 之后
## 都可能悄悄挂空 —— 一旦挂空，玩家看到的就是"养成不见了"，而逻辑测试全绿。
## 所以这里按真实场景把它们钉住。

const Game = preload("res://scenes/ui/game_view.tscn")


func run(tree: SceneTree, check: Callable) -> void:
	var game := Game.instantiate()
	tree.root.add_child(game)
	await tree.process_frame

	var block: Node = game.talent_block
	check.call(block != null, "growth: the talent block is mounted at all")
	if block != null:
		check.call(game.pages.roster.is_ancestor_of(block),
			"growth: the talent block lives inside the roster page")
		var interval: Node = game.refs.stat_values.interval
		var rows: Node = game.refs.roster_browser.journal_view.content.get_node("Attributes")
		check.call(block.get_parent() == rows.get_parent(),
			"growth: the talent block shares the archive column with the attribute rows")
		check.call(block.get_index() == rows.get_index() + 1,
			"growth: the talent block follows the attribute rows and precedes the skill block")

	var strip: Node = game.forge_materials
	check.call(strip != null, "growth: the material strip is mounted at all")
	if strip != null:
		check.call(game.pages.camp.is_ancestor_of(strip),
			"growth: the material strip lives inside the camp page")

	# 装备只在居所的成员档案中管理，兵装建筑暂时没有独立页面。
	# 成就则在主分支合进来之后变成了独立的第六页（功绩阁），所以这里对总数只要求
	# "没有 forge、但有 achievements"，不再钉死 5 这个数字——页面增减是主分支的常态。
	check.call(not game.pages.has("forge") and game.pages.has("achievements"),
		"growth: the forge page is gone and equipment lives in the roster")
	var model = preload("res://scripts/models/game_model.gd").new()
	game.render(model.snapshot())
	game._navigate("roster")
	game._select_hero("knight")
	check.call(game.refs.window_title.text == "居所" and game.refs.gear_panel.visible,
		"residence owns member management and the selected member's equipment")
	check.call(game.nav.forge.disabled and game.nav.forge.focus_mode == Control.FOCUS_NONE and game.nav.forge.visible,
		"reserved smith building remains visible but cannot be clicked or focused")
	var selected: String=game.selected_hero
	var filter_index: int=game.roster_filter
	game._navigate("camp")
	game._navigate("forge")
	check.call(game.active_page == "camp" and game.selected_hero == selected and game.roster_filter == filter_index,
		"old equipment navigation cannot reopen residence or change its selection")
	game._return_to_camp()
	game.nav.forge.pressed.emit()
	check.call(not game.management_window.visible,
		"reserved smith entrance has no navigation callback even if its signal is emitted")
	model.state.camp = 8
	model.state.gold = 0
	model.state.wood = 0
	model.state.materials["iron"] = 0
	game.render(model.snapshot())
	game._navigate("camp")
	await tree.process_frame
	var page = game.pages.camp
	check.call(page.overview.get_node("Income/Gold/Amount").text == "+240" and game.refs.camp_upgrade.disabled, "camp overview: hourly income and expansion availability come from the model")
	var costs: HFlowContainer = page.expansion.get_node("Costs")
	var first_cost := costs.get_child(0)
	page.present(model.snapshot())
	check.call(costs.get_child_count() == 3 and costs.get_child(0) == first_cost and first_cost.tooltip_text.contains("现有 0"), "camp overview: unchanged costs keep stable controls and disclose exact shortages")
	check.call(not game.refs.has("history") and not page.has_node("Scroll/Content/JournalToggle"), "camp overview: retired journal is absent from saved and runtime UI")
	game.show_message("营地设计验证")
	check.call(game.events.back()=="营地设计验证", "camp overview: deleting the journal preserves ordinary notification delivery")
	var header: HBoxContainer = game.camp_dock.get_node("CampBadge")
	var badge = header.get_node("Level")
	game.set_save_status("保存失败", true)
	await tree.process_frame
	check.call(header.is_visible_in_tree() and badge.number.text == "8" and badge.stamp.text == "LV" and not header.is_ancestor_of(game.refs.toast), "camp level stays visible through activity and save feedback")
	var content: Rect2 = header.get_node("Caption").get_global_rect().merge(badge.get_global_rect())
	var left_inset: float = content.position.x - game.camp_dock.get_global_rect().position.x
	check.call(is_equal_approx(left_inset, 8.0) and absf(content.get_center().y - header.get_global_rect().get_center().y) <= 1, "camp caption has a small left margin and the level group stays vertically centered")
	model.state.camp = 12
	game.render(model.snapshot())
	check.call(badge.number.text == "12", "camp level stamp follows the model across a change to two digits")
	check.call(not costs.visible and game.refs.camp_upgrade.disabled and page.expansion.get_node("NextLevel").text == "本境已筑成", "camp overview: the region ceiling replaces costs with the actual progression gate")
	page.set_motion_enabled(false)
	var art = page.art
	check.call(not art.is_processing() and art.elapsed==0 and art.get_node("House").material.get_shader_parameter("elapsed")==0.0, "camp overview: reduced motion freezes building light, smoke and wind")
	var paths := {}
	var matching_windows := true
	for level in range(1,40):
		art.set_level(level)
		game.camp_dock.set_headquarters_level(level)
		var overview_tile: int = art.get_node("House").material.get_shader_parameter("window_tile")
		var dock_tile: int = game.camp_dock.get_node("Camp/ThatchHouse").material.get_shader_parameter("window_tile")
		matching_windows = matching_windows and overview_tile == level - 1 and dock_tile == overview_tile
		var texture: Texture2D = art.get_node("House").texture
		if texture != null: paths[texture.resource_path]=true
	check.call(paths.size()==39, "camp overview: every reachable camp level has its own original building artwork")
	check.call(matching_windows, "dock and overview select the matching window mask at every headquarters level")
	check.call(art.get_node("House").texture.get_size()==Vector2(512,448), "camp overview: all building upgrades use a fixed canvas and grounded baseline")

	game.queue_free()
	await tree.process_frame
