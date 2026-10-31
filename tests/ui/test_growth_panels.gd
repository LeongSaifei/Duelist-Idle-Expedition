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

	# 页面表要承认工坊已经并进旅团的兵装栏，否则 _navigate("forge") 会找不到页面。
	# 成就则在主分支合进来之后变成了独立的第六页（功绩阁），所以这里对总数只要求
	# "没有 forge、但有 achievements"，不再钉死 5 这个数字——页面增减是主分支的常态。
	check.call(not game.pages.has("forge") and game.pages.has("achievements"),
		"growth: the forge page is gone and equipment lives in the roster")
	var model = preload("res://scripts/models/game_model.gd").new()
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
	check.call(not game.refs.history.visible, "camp overview: the long activity journal starts folded")
	game.show_message("营地设计验证")
	page.get_node("Scroll/Content/JournalToggle").pressed.emit()
	check.call(game.refs.history.visible and game.refs.history.text.contains("营地设计验证"), "camp overview: folding the journal never discards recorded events")
	model.state.camp = 12
	game.render(model.snapshot())
	check.call(not costs.visible and game.refs.camp_upgrade.disabled and page.expansion.get_node("NextLevel").text == "本境已筑成", "camp overview: the region ceiling replaces costs with the actual progression gate")
	page.set_motion_enabled(false)
	check.call(page.get_node("Scroll/Content/Top/Overview/Body/Art/House").texture.pause, "camp overview: reduced motion freezes the illustration's private animation")

	game.queue_free()
	await tree.process_frame
