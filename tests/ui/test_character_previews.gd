extends RefCounted
const Library = preload("res://scripts/views/character_library.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const Card = preload("res://scripts/views/character_card.gd")

func run(tree: SceneTree, check: Callable) -> void:
	var library := Library.new()
	check.call(library.roles("Humans").size() == 17 and library.roles("Monsters").size() == 9, "preview catalog contains 17 humans and 9 enemies")
	var grid := GridContainer.new()
	tree.root.add_child(grid)
	var card := Card.new()
	card.preview.preserve_relative_size = false
	card.preview.set_visual(library, "Humans/Assassin/Assassin")
	grid.add_child(card)
	await tree.process_frame
	await tree.process_frame
	check.call(card.preview.size.x > 40 and card.preview.size.y > 60 and is_equal_approx(card.preview.actor.scale.x, 1.0), "card layout sizes its thumbnail after container placement")
	card.custom_minimum_size = Vector2(120, 180)
	await tree.process_frame
	await tree.process_frame
	check.call(card.preview.actor.position.x == floorf(card.preview.size.x / 2) and is_equal_approx(card.preview.actor.scale.x, 2.0), "thumbnail follows later card resizing")
	await tree.create_timer(0.18).timeout
	check.call(card.preview.actor.is_playing() and (card.preview.actor.frame > 0 or card.preview.actor.frame_progress > 0), "card thumbnail starts idle playback on entering the scene")
	grid.queue_free()
	var preview := PixelActor.new()
	check.call(preview.preserve_relative_size, "character previews preserve source proportions by default")
	preview.preserve_relative_size = false
	tree.root.add_child(preview)
	for category in ["Humans", "Monsters"]:
		var valid := true
		for role in library.roles(category):
			preview.set_visual(library, role.id)
			valid = valid and preview.actor.sprite_frames != null and preview.actor.animation == "idle"
			for extent in [Vector2(58, 69), Vector2(144, 88), Vector2(280, 216)]:
				preview.size = extent
				preview.arrange()
				var factor := preview.actor.scale.x
				var rect := Rect2(preview.actor.position + (preview.actor.offset + preview.visible_bounds.position) * factor, preview.visible_bounds.size * factor)
				valid = valid and Rect2(Vector2.ZERO, extent).encloses(rect)
				valid = valid and (is_equal_approx(factor, roundf(factor)) or is_equal_approx(1.0 / factor, roundf(1.0 / factor)))
		check.call(valid, category + " previews fit thumbnails and portraits using pixel steps")
	# Generated bosses and high-density artwork must not shrink other portraits.
	var complete_library := Library.new(true)
	for category in Library.CATEGORIES:
		var fits := true
		var readable := true
		for role in complete_library.roles(category):
			preview.set_visual(complete_library, role.id)
			for extent in [Vector2(54, 48), Vector2(180, 84), Vector2(330, 300)]:
				preview.size = extent
				preview.arrange()
				var drawn := preview.visible_bounds.size * preview.actor.scale
				var origin := preview.actor.position + (preview.actor.offset + preview.visible_bounds.position) * preview.actor.scale
				fits = fits and Rect2(Vector2.ZERO, extent).encloses(Rect2(origin, drawn))
				var room: Vector2 = extent - Vector2(8, 8)
				readable = readable and maxf(drawn.x / room.x, drawn.y / room.y) >= 0.49
		check.call(fits and readable, category + " complete catalog fills individual previews without clipping, including generated artwork")
	card = Card.new()
	grid = GridContainer.new()
	tree.root.add_child(grid)
	grid.add_child(card)
	card.status.text = "未解锁"
	card.preview.set_visual(complete_library, "Humans/Knight/Bulwark")
	await tree.process_frame
	await tree.process_frame
	check.call(card.preview.position.y >= card.status.position.y + card.status.size.y and card.preview.get_rect().end.y <= card.caption.position.y, "enlarged thumbnails reserve separate areas for status and name")
	grid.queue_free()
	preview.preserve_relative_size = true
	preview.max_display_size = Vector2(192, 224)
	for extent in [Vector2(58, 69), Vector2(144, 232), Vector2(280, 248)]:
		preview.size = extent
		var common_scale := -1.0
		var common_baseline := -1.0
		var consistent := true
		for role in library.roles("Humans"):
			preview.set_visual(library, role.id)
			var factor := preview.actor.scale.x
			if common_scale < 0:
				common_scale = factor
				common_baseline = preview.actor.position.y
			var art := Rect2(preview.actor.position + (preview.actor.offset + preview.visible_bounds.position) * factor, preview.visible_bounds.size * factor)
			consistent = consistent and is_equal_approx(factor, common_scale) and is_equal_approx(preview.actor.position.y, common_baseline)
			consistent = consistent and Rect2(Vector2.ZERO, extent).encloses(art)
		check.call(consistent, "portrait selection preserves source size ratios and foot baseline without clipping at %s" % extent)
	preview.set_visual(library, "Humans/Warlock/Necromancer")
	var necromancer_height := preview.visible_bounds.size.y * preview.actor.scale.y
	check.call(is_equal_approx(preview.actor.scale.x, 2.0) and necromancer_height == 208.0, "large necromancer portrait has room for two-times pixel enlargement")
	preview.set_visual(library, "Humans/Knight/Bulwark")
	var knight_height := preview.visible_bounds.size.y * preview.actor.scale.y
	check.call(is_equal_approx(necromancer_height / knight_height, 104.0 / 38.0), "tall necromancer remains proportionally larger than the small knight")
	# 战场体型：**不是**保留原画比例，而是把每个单位归一到"这张贴图该占的格数"。
	# 这条以前断言的是"同一把人类标尺 + pixel_density 换算"，等于让**原画画多大**
	# 直接决定体型：FungalGiant 的设计高度是人类最高的 0.66 倍、首领再乘 1.3，
	# 于是怪物在屏幕上比玩家高一倍多。玩家操控的只是一个人，靠天赋/强化/突破变强，
	# 怪物没有理由比他大一圈 —— 所以现在体型只由 FIGURE_CELLS × 贴图系数决定。
	var battle := preload("res://scripts/views/expedition_battle.gd").new()
	tree.root.add_child(battle)
	var units := [
		{"id": "small", "visual": "Humans/Knight/Bulwark", "team": "red"},
		{"id": "tall", "visual": "Humans/Warlock/Necromancer", "team": "red"},
		{"id": "dense", "visual": "Monsters/Swamp/FungalGiant", "team": "blue"},
	]
	var place := func(unit: Dictionary):
		var sprite: AnimatedSprite2D = battle._make_sprite(unit)
		battle.add_child(sprite)
		battle._place(sprite, unit, Vector2(48, 48))
		battle._sprites[String(unit.id)] = sprite
		return battle.unit_height(String(unit.id))
	var reference: float = place.call(units[0])
	check.call(is_equal_approx(place.call(units[1]), reference),
		"battle gives humanoids one body height whatever their source art is: " + String(units[1].visual))
	# 同一张贴图只能有一种显示大小：boss 标记不能改变体型（用户口径）。
	var boss := {"id": "boss", "visual": "Monsters/Swamp/FungalGiant", "team": "blue", "boss": true}
	var same_art_mob := {"id": "same", "visual": "Monsters/Swamp/FungalGiant", "team": "blue"}
	var giant_height: float = place.call(same_art_mob)
	check.call(is_equal_approx(place.call(boss), giant_height),
		"the same enemy art keeps exactly one size, boss flag or not")
	# 体型是素材属性：巨人本来就是巨人，比普通人类高一头，但不能高出一倍。
	check.call(giant_height > reference * 1.15 and giant_height < reference * 1.45,
		"a giant's art stays within a head of a humanoid (%.2fx)" % (giant_height / maxf(1.0, reference)))
	# 战场是 2.5D 的平面伪装：格子必须**正方形**，且顶部留一条不带格线的空带给背景板。
	# 以前格子跟着控件拉伸，面板一宽就变成扁格子，人物像被地平线压扁了。
	battle.size = Vector2(1000, 600)
	var square_cell: Vector2 = battle._cell_size()
	var grid_area: Rect2 = battle._grid_area()
	var board_origin: Vector2 = battle._map_origin()
	check.call(is_equal_approx(square_cell.x, square_cell.y),
		"battle cells are square whatever the panel aspect is (%.1f x %.1f)" % [square_cell.x, square_cell.y])
	check.call(is_equal_approx(grid_area.position.y, 600.0 * battle.TOP_RESERVE),
		"the battle field keeps the top 20%% of its height free for a scenery backdrop")
	var board := Rect2(board_origin, Vector2(square_cell.x * float(battle._cols), square_cell.y * float(battle._rows)))
	check.call(grid_area.encloses(board) and is_equal_approx(board_origin.x, (1000.0 - board.size.x) * 0.5),
		"the square board stays inside the reserved area and is centred horizontally")
	# 换个瘦高的面板，格子还是正方形：边长只由"能塞下的最大公共边长"决定。
	battle.size = Vector2(420, 900)
	var tall_cell: Vector2 = battle._cell_size()
	check.call(is_equal_approx(tall_cell.x, tall_cell.y) and tall_cell.x < square_cell.x,
		"a narrow panel shrinks the square board instead of stretching it")
	battle.queue_free()
	# 血条要"一眼看清"：填充色必须够亮够饱和，槽底必须够暗。
	var bar := preload("res://scripts/views/expedition_battle.gd").new()
	tree.root.add_child(bar)
	var fills := {"ally": bar.BAR_ALLY, "enemy": bar.BAR_ENEMY,
		"mid": bar.BAR_MID, "low": bar.BAR_LOW}
	for key in fills.keys():
		var color: Color = fills[key]
		check.call(color.s >= 0.7 and color.v >= 0.85,
			"battle health bar keeps the %s fill bright and saturated (s %.2f / v %.2f)" % [key, color.s, color.v])
	check.call(bar.BAR_BACK.v <= 0.15, "battle health bar keeps a near-black trough so the bright fill reads")
	check.call(bar.bar_fill("red", 1.0) == bar.BAR_ALLY and bar.bar_fill("blue", 1.0) == bar.BAR_ENEMY,
		"battle colours each side's bar by team at full health")
	check.call(bar.bar_fill("red", 0.2) == bar.BAR_LOW and bar.bar_fill("blue", 0.4) == bar.BAR_MID,
		"battle overrides the bar colour when health runs low")
	bar.queue_free()
	preview.preserve_relative_size = false
	check.call(preview.actor.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and preview.mouse_filter == Control.MOUSE_FILTER_IGNORE, "pixel preview disables smoothing and passes card clicks through")
	preview.set_visual(library, "Humans/Assassin/Assassin")
	preview.play_action("death")
	preview.actor.speed_scale = 100
	await tree.create_timer(0.1).timeout
	check.call(not preview.actor.is_playing() and preview.actor.frame == preview.actor.sprite_frames.get_frame_count("death") - 1, "one-shot preview stops at its final frame")
	preview.hide()
	preview.show()
	check.call(not preview.actor.is_playing(), "showing a completed one-shot does not replay it")
	preview.play_action("idle")
	preview.set_motion_enabled(false)
	var frame := preview.actor.frame
	await tree.create_timer(0.1).timeout
	check.call(not preview.actor.is_playing() and frame == preview.actor.frame, "reduce motion holds portrait frames")
	preview.set_motion_enabled(true)
	check.call(preview.actor.is_playing(), "portrait idle resumes after reduced motion")
	preview.hide()
	check.call(not preview.actor.is_playing(), "hidden portraits pause playback")
	preview.queue_free()
	await tree.process_frame
