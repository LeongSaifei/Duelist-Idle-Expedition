extends VBoxContainer
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")

const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
## 案头演武对阵沙盘：与远征兵法沙盘一脉相承的实木对阵棋盘。
## 左侧按真实 5 席战阵陈列我方实机像素棋子，右侧保留虚席待战沙面与朱泥方印；
## 底部细木槽单次呈现编队摘要、战力与「管理阵容 →」，零重复、零滚动。

signal npc_interact_requested(npc_id: String, verb: String)
signal npc_codex_requested(npc_id: String)
signal npc_veranda_requested(npc_id: String)
signal online_requested(action: String, args: Dictionary)
signal settings_requested
const RacePanel = preload("res://scripts/views/expedition/race_panel.gd")
var race: RacePanel
var _account_from_settings := false

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Library = preload("res://scripts/views/shared/characters/character_library.gd")
const PixelActor = preload("res://scripts/views/shared/characters/pixel_actor.gd")
const VenueNeighbors = preload("res://scripts/views/camp/neighbors/camp_venue_neighbors.gd")
const WALNUT_TEX = preload("res://assets/ui/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/textures/washi_paper.png")

## 对应 Expedition.SLOTS = [(0,2), (1,2), (0,4), (1,4), (0,3)] 的左半场沙盘相对落位 (0..1)。
const FORMATION_ANCHORS := [
	Vector2(0.30, 0.36),
	Vector2(0.72, 0.34),
	Vector2(0.30, 0.72),
	Vector2(0.72, 0.70),
	Vector2(0.50, 0.54),
]

var _library := Library.new(true)
var _motion_enabled := true
var _stage_panel: Control
var _deck_row: Control
var dojo_neighbors: VenueNeighbors
var _stats_label: Label
var _empty_hint: Label
var _last_signature := ""


class SparringBoardStage extends Control:
	## 物理实木演武沙盘画布：胡桃木纹外框 + 真和纸青绿浮雕沙面 + 案角青铜香炉青烟 + 演武朱砂界线与「虚席待战」战旗。
	var _clock := 0.0
	var _redraw_clock := MotionGuard.RedrawClock.new()
	var motion_enabled := true:
		set(value):
			motion_enabled = value
			_sync_playback()
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		MotionGuard.bind(self, _sync_playback)

	func _sync_playback() -> void:
		set_process(motion_enabled and MotionGuard.visible(self))

	func _process(delta: float) -> void:
		_clock += delta
		if _redraw_clock.step(delta):
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 64.0 or h < 64.0:
			return

		# 1. 全出血通透暖金和纸演武沙盘（彻底去掉 12px 沉重深黑外框与暗边阴影）
		var inner := Rect2(0.0, 0.0, w, h)
		draw_rect(inner, Color("eae0c8"))
		draw_texture_rect(WASHI_TEX, inner, true, Color(0.96, 0.91, 0.79, 0.38))

		# 柔和阶梯等高砂纹 + 上沿淡青绿山水浮雕水墨云山（与远征青绿舆图一脉相承）
		var cx := inner.position.x + inner.size.x * 0.5
		var cy := inner.position.y + inner.size.y * 0.52
		var band_colors := [Color("efe6d1", 0.78), Color("f4ecda", 0.76), Color("ebe0c9", 0.68)]
		for i in band_colors.size():
			var inset_x := 36.0 + float(i) * 38.0
			var inset_y := 26.0 + float(i) * 28.0
			var r := Rect2(inner.position + Vector2(inset_x, inset_y), inner.size - Vector2(inset_x * 2.0, inset_y * 2.0))
			if r.size.x > 40.0 and r.size.y > 40.0:
				draw_rect(r, band_colors[i])

		# 上角极淡青绿远山水印（轻克制，绝不抢人物）
		var mtn := PackedVector2Array([
			Vector2(inner.position.x + 12.0, inner.position.y + 84.0),
			Vector2(inner.position.x + 118.0, inner.position.y + 42.0),
			Vector2(inner.position.x + 224.0, inner.position.y + 68.0),
			Vector2(inner.position.x + 332.0, inner.position.y + 34.0),
			Vector2(inner.position.x + 448.0, inner.position.y + 84.0),
		])
		draw_colored_polygon(mtn, Color("7fa08c", 0.09))
		var mtn_r := PackedVector2Array([
			Vector2(inner.end.x - 420.0, inner.position.y + 84.0),
			Vector2(inner.end.x - 300.0, inner.position.y + 40.0),
			Vector2(inner.end.x - 190.0, inner.position.y + 66.0),
			Vector2(inner.end.x - 86.0, inner.position.y + 36.0),
			Vector2(inner.end.x - 12.0, inner.position.y + 84.0),
		])
		draw_colored_polygon(mtn_r, Color("7f9ea8", 0.09))

		# 极淡横纵像素格栅（模拟木案砂盘刻度，绝不抢眼）
		var grid_step := 28.0
		var gx := inner.position.x + grid_step
		while gx < inner.end.x - 10.0:
			draw_rect(Rect2(roundf(gx), inner.position.y + 8.0, 1.0, inner.size.y - 16.0), Color("c9b99c", 0.24))
			gx += grid_step
		var gy := inner.position.y + grid_step
		while gy < inner.end.y - 10.0:
			draw_rect(Rect2(inner.position.x + 8.0, roundf(gy), inner.size.x - 16.0, 1.0), Color("c9b99c", 0.20))
			gy += grid_step

		# 3. 演武场左右分界：朱砂虚线 + 中央铜钉罗盘纹
		var line_x := roundf(cx)
		var dash_y := inner.position.y + 26.0
		while dash_y < inner.end.y - 26.0:
			if absf(dash_y - cy) > 22.0:
				draw_rect(Rect2(line_x - 1.0, roundf(dash_y), 2.0, 10.0), Color("a74938", 0.46))
			dash_y += 18.0
		# 中央铜钉演武圆环（像素化八角框）
		draw_rect(Rect2(line_x - 12.0, roundf(cy) - 12.0, 24.0, 24.0), Color("d5c6a8", 0.9))
		draw_rect(Rect2(line_x - 9.0, roundf(cy) - 9.0, 18.0, 18.0), Color("efe7d5"))
		draw_rect(Rect2(line_x - 3.0, roundf(cy) - 3.0, 6.0, 6.0), Color("a74938", 0.85))
		draw_rect(Rect2(line_x - 1.0, roundf(cy) - 1.0, 2.0, 2.0), Color("f6e4bc"))

		# 4. 左侧「我方军阵」淡墨阵位刻纹（五席棋座凹印 + 极淡篆序，空位亦一目了然）
		var left_rect := Rect2(inner.position.x + 24.0, inner.position.y + 58.0, inner.size.x * 0.5 - 42.0, inner.size.y - 82.0)
		var slot_font := UI.Typography.CAPTION
		for i in FORMATION_ANCHORS.size():
			var anchor_pt: Vector2 = FORMATION_ANCHORS[i]
			var pt: Vector2 = left_rect.position + left_rect.size * anchor_pt
			var px := roundf(pt.x)
			var py := roundf(pt.y + 24.0)
			# 砂盘八角浅刻席位（中间微小朱砂定位点 + 极淡席号，放棋后会被实木底座自然覆盖）
			draw_rect(Rect2(px - 20.0, py - 3.0, 40.0, 6.0), Color("c8b79a", 0.55))
			draw_rect(Rect2(px - 16.0, py - 2.0, 32.0, 4.0), Color("dfd2b8", 0.78))
			draw_rect(Rect2(px - 2.0, py - 1.0, 4.0, 2.0), Color("a74938", 0.34))
			var num: String = preload("res://scripts/views/expedition/expedition_page_specs.gd").SLOT_NUMERALS[i] if i < preload("res://scripts/views/expedition/expedition_page_specs.gd").SLOT_NUMERALS.size() else str(i + 1)
			UI.Typography.draw_text(self, slot_font, Vector2(px - 5.0, py + 15.0), num, 10, Color("9a886c", 0.65))

		# 5. 右侧「虚席待战」：精绘像素战旗 + 木质棋座 + 朱泥方印
		var rx := roundf(inner.position.x + inner.size.x * 0.75)
		var ry := roundf(cy + 14.0)
		# 右侧砂面同心扫纹（枯山水演武砂）
		for ring in range(1, 5):
			var rw := float(ring) * 34.0
			var rh := float(ring) * 18.0
			draw_rect(Rect2(rx - rw, ry - rh, rw * 2.0, 1.0), Color("cab99a", 0.36))
			draw_rect(Rect2(rx - rw, ry + rh, rw * 2.0, 1.0), Color("cab99a", 0.36))
		# 战旗木座阴影 + 桧木底座
		draw_rect(Rect2(rx - 28.0, ry + 18.0, 56.0, 10.0), Color(0.18, 0.13, 0.08, 0.22))
		draw_rect(Rect2(rx - 24.0, ry + 12.0, 48.0, 10.0), Color("684d37"))
		draw_rect(Rect2(rx - 22.0, ry + 12.0, 44.0, 4.0), Color("967452"))
		draw_rect(Rect2(rx - 20.0, ry + 12.0, 40.0, 1.0), Color("c4a47a"))
		# 旗杆 + 铜矛头
		draw_rect(Rect2(rx - 2.0, ry - 78.0, 4.0, 92.0), Color("463222"))
		draw_rect(Rect2(rx - 1.0, ry - 78.0, 1.0, 92.0), Color("7a5d42"))
		draw_rect(Rect2(rx - 3.0, ry - 84.0, 6.0, 6.0), Color("cfa969"))
		draw_rect(Rect2(rx - 1.0, ry - 88.0, 2.0, 4.0), Color("f2d89f"))
		# 横杆 + 朱红燕尾战旗 + 两侧金丝流苏
		draw_rect(Rect2(rx - 24.0, ry - 70.0, 48.0, 4.0), Color("4d3827"))
		draw_rect(Rect2(rx - 22.0, ry - 70.0, 44.0, 1.0), Color("bc965e"))
		draw_rect(Rect2(rx - 22.0, ry - 66.0, 2.0, 10.0), Color("cfa969"))
		draw_rect(Rect2(rx + 20.0, ry - 66.0, 2.0, 10.0), Color("cfa969"))
		var banner := PackedVector2Array([
			Vector2(rx - 18.0, ry - 66.0),
			Vector2(rx + 18.0, ry - 66.0),
			Vector2(rx + 18.0, ry - 6.0),
			Vector2(rx, ry - 16.0),
			Vector2(rx - 18.0, ry - 6.0),
		])
		draw_colored_polygon(banner, Color("9d3b2c"))
		draw_rect(Rect2(rx - 16.0, ry - 64.0, 4.0, 50.0), Color("ba5140"))
		draw_rect(Rect2(rx + 12.0, ry - 64.0, 4.0, 50.0), Color("7d2d21"))
		# 旗面金菱家纹
		var crest := PackedVector2Array([
			Vector2(rx, ry - 52.0),
			Vector2(rx + 9.0, ry - 41.0),
			Vector2(rx, ry - 30.0),
			Vector2(rx - 9.0, ry - 41.0),
		])
		draw_colored_polygon(crest, Color("e8cd97"))
		draw_rect(Rect2(rx - 2.0, ry - 43.0, 4.0, 4.0), Color("9d3b2c"))

		# 6. 右下案角三足青铜香炉与微动青烟（武家军帐实感）
		var bx := roundf(inner.end.x - 46.0)
		var by := roundf(inner.end.y - 28.0)
		# 桌影与三足青铜器身
		draw_rect(Rect2(bx - 16.0, by + 9.0, 32.0, 6.0), Color(0.16, 0.11, 0.07, 0.22))
		draw_rect(Rect2(bx - 10.0, by + 6.0, 3.0, 5.0), Color("3c453f"))
		draw_rect(Rect2(bx - 1.0, by + 7.0, 3.0, 5.0), Color("3c453f"))
		draw_rect(Rect2(bx + 7.0, by + 6.0, 3.0, 5.0), Color("3c453f"))
		draw_rect(Rect2(bx - 12.0, by - 2.0, 24.0, 9.0), Color("4c5951"))
		draw_rect(Rect2(bx - 15.0, by - 4.0, 30.0, 4.0), Color("67786d"))
		draw_rect(Rect2(bx - 16.0, by - 7.0, 3.0, 5.0), Color("67786d"))
		draw_rect(Rect2(bx + 13.0, by - 7.0, 3.0, 5.0), Color("67786d"))
		# 铜金炉沿与微红炭火
		draw_rect(Rect2(bx - 10.0, by - 5.0, 20.0, 2.0), Color("cfa969"))
		draw_rect(Rect2(bx - 5.0, by - 6.0, 10.0, 2.0), Color("d96a42", 0.90))
		draw_rect(Rect2(bx - 2.0, by - 7.0, 4.0, 2.0), Color("f5cb78", 0.85))
		for s in 6:
			var t := fmod(_clock * 0.42 + float(s) * 0.166, 1.0)
			var sy := by - 9.0 - t * 46.0
			var sx := bx + sin(t * 5.6 + float(s) * 1.1) * (3.5 + t * 5.5)
			var a := (1.0 - t) * 0.46
			var w_px := 4.0 if t < 0.55 else 3.0
			draw_rect(Rect2(roundf(sx - w_px * 0.5), roundf(sy), w_px, 2.0), Color("889890", a))


class CinnabarStamp extends Control:
	## 轻克制无框案头落款（像素丸朱印 + 淡墨「演武筹备」，告别生硬红框方印）
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(74, 24)

	func _draw() -> void:
		var cy := roundf(size.y * 0.5)
		var cx := 8.0
		var cinnabar := Color("b43726", 0.90)
		draw_rect(Rect2(cx - 3.0, cy - 1.0, 7.0, 3.0), cinnabar)
		draw_rect(Rect2(cx - 1.0, cy - 3.0, 3.0, 7.0), cinnabar)
		draw_rect(Rect2(cx - 2.0, cy - 2.0, 5.0, 5.0), cinnabar)
		draw_rect(Rect2(cx, cy, 1.0, 1.0), Color("f6ead0", 0.92))
		var font := UI.Typography.HEADING
		UI.Typography.draw_text(self, font, Vector2(18.0, cy + 4.5), GameText.battle_ui("pvp_page.draw"), 12, Color("6c5740", 0.88))


class WarriorPlinth extends Control:
	## 单个上阵武将木棋：桧木底座 + 活态像素立绘 + 精简等级铜牌（悬停微浮起挥刃致意 + 属性签，点击直达阵容管理）
	signal clicked
	var actor: PixelActor
	var slot_index := 0
	var level := 1
	var hovered := false
	var motion_enabled := true
	var _last_salute_msec := 0

	func _init(library: Library, visual_id: String, hero_level: int, index: int, motion: bool, tip: String = "") -> void:
		slot_index = index
		level = hero_level
		motion_enabled = motion
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(96, 98)
		size = Vector2(96, 98)

		actor = PixelActor.new()
		actor.position = Vector2(4, 0)
		actor.size = Vector2(88, 76)
		actor.custom_minimum_size = Vector2(88, 76)
		actor.max_display_size = Vector2(56, 52)
		actor.focus_idle_camera = true
		actor.preserve_relative_size = false
		actor.scale_step = 0.25
		actor.ground_ratio = 0.92
		actor.set_visual(library, visual_id)
		actor.set_motion_enabled(motion_enabled)
		add_child(actor)
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))

	func _on_hover(enter: bool) -> void:
		hovered = enter
		actor.position.y = -3.0 if enter else 0.0
		if enter and motion_enabled and actor != null and actor.actor != null and actor.actor.sprite_frames != null:
			var now := Time.get_ticks_msec()
			if now - _last_salute_msec > 900 and actor.actor.sprite_frames.has_animation(&"attack1"):
				_last_salute_msec = now
				actor.actor.play(&"attack1")
				var timer := get_tree().create_timer(0.42)
				timer.timeout.connect(func():
					if is_instance_valid(self) and is_instance_valid(actor) and actor.actor != null and actor.actor.sprite_frames != null and actor.actor.sprite_frames.has_animation(&"idle"):
						actor.actor.play(&"idle"))
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			clicked.emit()
			accept_event()

	func _draw() -> void:
		var cx := roundf(size.x * 0.5)
		var base_y := 69.0
		# 砂盘落影（悬停微缩淡化体现浮起）
		draw_rect(Rect2(cx - (24.0 if hovered else 26.0), base_y + 6.0, 48.0 if hovered else 52.0, 7.0), Color(0.18, 0.13, 0.08, 0.16 if hovered else 0.24))
		# 桧木棋座（与远征地标木棋同源，悬停鎏金提亮）
		draw_rect(Rect2(cx - 23.0, base_y, 46.0, 9.0), Color("705239") if hovered else Color("674c36"))
		draw_rect(Rect2(cx - 21.0, base_y, 42.0, 4.0), Color("c49c5d") if hovered else Color("9a7854"))
		draw_rect(Rect2(cx - 19.0, base_y, 38.0, 1.0), Color("f5da9d") if hovered else Color("cba97f"))
		# 朱砂阵位刻点
		draw_rect(Rect2(cx - 2.0, base_y + 4.0, 4.0, 2.0), Color("d14e3a") if hovered else Color("b84836"))
		# 极简「壹 · Lv.X」铜字（绝不重复名字）
		var num: String = preload("res://scripts/views/expedition/expedition_page_specs.gd").SLOT_NUMERALS[slot_index] if slot_index < preload("res://scripts/views/expedition/expedition_page_specs.gd").SLOT_NUMERALS.size() else str(slot_index + 1)
		var tag := CopyFormat.meta(num, CopyFormat.level(level))
		var font := UI.Typography.CAPTION
		var tw := UI.Typography.text_width(font, tag, 11)
		var pill_w := roundf(tw + 12.0)
		var pill_x := roundf(cx - pill_w * 0.5)
		draw_rect(Rect2(pill_x, base_y + 12.0, pill_w, 17.0), Color("4f3a29", 0.94) if hovered else Color("3c2d21", 0.88))
		UI.Typography.draw_text(self, font, Vector2(pill_x + 6.0, base_y + 24.0), tag, 11, Color("fff6df") if hovered else Color("f6ebd4"))


func _ready() -> void:
	_build_board()


func _build_board() -> void:
	var content := find_child("VBoxContainer", true, false) as VBoxContainer
	var rail_panel := find_child("RailPanel", true, false) as PanelContainer
	if content == null or rail_panel == null:
		return

	# 1. 上方全幅实木演武沙盘（占满窗口上方，零滚动）
	_stage_panel = SparringBoardStage.new()
	_stage_panel.custom_minimum_size = Vector2(0, 500)
	content.add_child(_stage_panel)
	content.move_child(_stage_panel, 0)

	# 左上清雅和纸木牌（与远征轻浮章牌一脉相承，视觉零压迫）
	var plaque := PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.position = Vector2(26, 22)
	var plaque_box := UI.flat_box({
		"bg_color": Color("f4ecd9", 0.93),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 5,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.14, 0.10, 0.06, 0.18),
		"content_margin_left": 12.0,
		"content_margin_right": 14.0,
		"content_margin_top": 6.0,
		"content_margin_bottom": 6.0,
	})
	UI.set_panel_style(plaque, plaque_box)
	plaque.draw.connect(func():
		plaque.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, plaque.size), true, Color(0.96, 0.92, 0.80, 0.36)))
	var plaque_row := HBoxContainer.new()
	UI.set_spacing(plaque_row, 8)
	var dot := ColorRect.new()
	dot.color = Color("b23c2b")
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque_row.add_child(dot)
	var title_lbl := Label.new()
	UI.set_copy(title_lbl, GameText.battle_ui("pvp_page.build_board.title_lbl_text"))
	UI.Typography.apply(title_lbl, &"heading", 15)
	UI.set_ink(title_lbl, Color("322419"))
	plaque_row.add_child(title_lbl)
	plaque.add_child(plaque_row)
	_stage_panel.add_child(plaque)

	# 右侧阵营简标（单次出现「虚席待战」）+ 朱泥方印
	var right_tag := Label.new()
	right_tag.name = "ChallengeCaption"
	UI.set_copy(right_tag, GameText.battle_ui("pvp_page.build_board.right_tag_text"))
	UI.Typography.apply(right_tag, &"heading", 14)
	UI.set_ink(right_tag, Color("6b5640"))
	right_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_stage_panel.add_child(right_tag)

	var stamp := CinnabarStamp.new()
	stamp.name = "PrepSeal"
	_stage_panel.add_child(stamp)

	# 左侧战阵棋子容器（按真实五席坐标排布）
	_deck_row = Control.new()
	_deck_row.name = "FormationLayer"
	_deck_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_panel.add_child(_deck_row)

	# 道场沙盘底沿巡步助威邻里（严格避开左侧 5 席战阵、右侧战旗与右下角青铜香炉！）
	dojo_neighbors = VenueNeighbors.new()
	dojo_neighbors.name = "DojoNeighbors"
	dojo_neighbors.configure_venue("dojo", [
		{"x_min": 0.14, "x_max": 0.28, "y": 0.935, "speed": 18.0, "phase": 0.8},
		{"x_min": 0.34, "x_max": 0.45, "y": 0.940, "speed": 22.0, "phase": 2.0},
		{"x_min": 0.56, "x_max": 0.72, "y": 0.935, "speed": 19.0, "phase": 3.2},
	], false, 2.0)
	dojo_neighbors.npc_interact_requested.connect(func(npc_id: String, verb: String):
		npc_interact_requested.emit(npc_id, verb))
	dojo_neighbors.codex_jump_requested.connect(func(npc_id: String):
		npc_codex_requested.emit(npc_id))
	dojo_neighbors.veranda_jump_requested.connect(func(npc_id: String):
		npc_veranda_requested.emit(npc_id))
	_stage_panel.add_child(dojo_neighbors)

	_empty_hint = Label.new()
	UI.set_copy(_empty_hint, GameText.battle_ui("pvp_page.build_board.empty_hint_text"))
	_empty_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.Typography.apply(_empty_hint, &"heading", 15)
	UI.set_ink(_empty_hint, Color("7a654d"))
	_empty_hint.visible = false
	_deck_row.add_child(_empty_hint)

	_stage_panel.resized.connect(_layout_board_children)

	# 2. 温润浅桧和纸底槽（与演武沙盘明亮低疲劳基调浑然一体，告别沉重黑木底栏）
	rail_panel.custom_minimum_size = Vector2(0, 72)
	var rail_box := UI.flat_box({
		"bg_color": Color("ece2cb"),
		"content_margin_left": 20.0,
		"content_margin_right": 20.0,
		"content_margin_top": 10.0,
		"content_margin_bottom": 10.0,
	})
	UI.set_panel_style(rail_panel, rail_box)
	rail_panel.draw.connect(func():
		rail_panel.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, rail_panel.size), true, Color(0.96, 0.92, 0.80, 0.36))
		rail_panel.draw_rect(Rect2(0, 0, rail_panel.size.x, 1), Color("c4b28e", 0.75))
		rail_panel.draw_rect(Rect2(0, 1, rail_panel.size.x, 1), Color(1.0, 0.99, 0.94, 0.55)))

	var rail_row := rail_panel.find_child("RailRow", true, false) as HBoxContainer
	var party_label := rail_panel.find_child("PvpParty", true, false) as Label
	if party_label != null:
		UI.Typography.apply(party_label, &"body", 12)
		UI.set_ink(party_label, Color("36281c"))

	_stats_label = Label.new()
	UI.Typography.apply(_stats_label, &"caption")
	UI.set_ink(_stats_label, Color("7d5b2e"))
	_stats_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats_label.visible = false
	if rail_row != null:
		var open := Button.new()
		open.name = "OnlineRace"
		UI.set_copy(open, GameText.battle_ui("race.open"))
		UI.style_war_order_button(open, "vermilion", 18, 7)
		open.custom_minimum_size = Vector2(142, 42)
		open.pressed.connect(open_online)
		rail_row.add_child(open)
		rail_row.add_child(_stats_label)
		var nav_btn := rail_row.find_child("NavigateButton", true, false) as Button
		if nav_btn != null:
			rail_row.move_child(_stats_label, nav_btn.get_index())
			UI.set_copy(nav_btn, GameText.battle_ui("pvp_page.build_board.nav_btn_text"))
			nav_btn.theme_type_variation = &"PrimaryButton"
			nav_btn.custom_minimum_size = Vector2(124, 42)
			nav_btn.add_theme_font_size_override("font_size", 14)
			nav_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			UI.button_icon(nav_btn, "party", 18)
			UI.style_war_order_button(nav_btn, "cedar", 20.0, 7.0)

	_layout_board_children.call_deferred()


func _layout_board_children() -> void:
	if _stage_panel == null or _deck_row == null:
		return
	var s := _stage_panel.size
	if s.x < 64.0 or s.y < 64.0:
		return
	var inner := Rect2(0.0, 0.0, s.x, s.y)
	var left_rect := Rect2(inner.position.x + 24.0, inner.position.y + 58.0, inner.size.x * 0.5 - 42.0, inner.size.y - 82.0)
	_deck_row.position = left_rect.position
	_deck_row.size = left_rect.size
	_empty_hint.position = Vector2.ZERO
	_empty_hint.size = left_rect.size

	for child in _deck_row.get_children():
		if child is WarriorPlinth:
			var piece := child as WarriorPlinth
			var anchor: Vector2 = FORMATION_ANCHORS[piece.slot_index] if piece.slot_index < FORMATION_ANCHORS.size() else Vector2(0.5, 0.5)
			var target := left_rect.size * anchor
			piece.position = Vector2(roundf(target.x - piece.size.x * 0.5), roundf(target.y - piece.size.y * 0.52))

	var caption := _stage_panel.find_child("ChallengeCaption", false, false) as Label
	if caption != null:
		var rx := inner.position.x + inner.size.x * 0.75
		var cy := inner.position.y + inner.size.y * 0.52
		caption.position = Vector2(roundf(rx - 60.0), roundf(cy + 52.0))
		caption.size = Vector2(120.0, 22.0)

	var stamp := _stage_panel.find_child("PrepSeal", false, false) as Control
	if stamp != null:
		stamp.position = Vector2(roundf(inner.end.x - 94.0), roundf(inner.position.y + 18.0))


func present(projection: Dictionary) -> void:
	if _deck_row == null:
		return
	var party: Array = projection.get("party", [])
	var members: Dictionary = projection.get("members", {})
	var cost := int(projection.get("party_cost", 0))
	var budget := int(projection.get("party_budget", 0))
	var limit := int(projection.get("party_limit", party.size()))
	var sig := JSON.stringify([party, limit, cost, budget])
	var member_sig := []
	var total_hp := 0
	var total_atk := 0
	for id in party:
		var data: Dictionary = members.get(id, {})
		var member: Dictionary = data.get("member", {})
		var stats: Dictionary = data.get("stats", {})
		member_sig.append([id, int(member.get("level", 1)), str(data.get("hero", {}).get("visual_id", "")), int(stats.get("hp", 0)), int(stats.get("atk", 0))])
		total_hp += int(stats.get("hp", 0))
		total_atk += int(stats.get("atk", 0))
	sig += JSON.stringify(member_sig)
	if sig == _last_signature:
		return
	_last_signature = sig

	if _stats_label != null:
		var parts: PackedStringArray = []
		if budget > 0:
			parts.append(GameText.battle_ui("expedition_formation.set_budget.cost_label_text") % [cost, budget])
		if not party.is_empty() and total_hp > 0:
			parts.append(GameText.battle_ui("pvp_page.present") % total_hp)
			parts.append(GameText.battle_ui("pvp_page.present_2") % total_atk)
		UI.set_copy(_stats_label, CopyFormat.join_meta(parts))
		_stats_label.visible = not parts.is_empty()

	for child in _deck_row.get_children():
		if child != _empty_hint:
			child.queue_free()

	_empty_hint.visible = party.is_empty()
	var nav_btn := find_child("NavigateButton", true, false) as Button
	if not party.is_empty():
		for i in mini(party.size(), FORMATION_ANCHORS.size()):
			var id := str(party[i])
			var data: Dictionary = members.get(id, {})
			if data.is_empty():
				continue
			var hero: Dictionary = data.get("hero", {})
			var member: Dictionary = data.get("member", {})
			var stats: Dictionary = data.get("stats", {})
			var tip := GameText.battle_ui("pvp_page.present.tip") % [
				str(hero.get("name", id)),
				str(hero.get("job", "")),
				int(member.get("level", 1)),
				int(stats.get("hp", 0)),
				int(stats.get("atk", 0)),
			]
			var piece := WarriorPlinth.new(_library, str(hero.get("visual_id", "")), int(member.get("level", 1)), i, _motion_enabled, tip)
			if nav_btn != null:
				piece.clicked.connect(func(): nav_btn.pressed.emit())
			_deck_row.add_child(piece)

	_layout_board_children.call_deferred()


func trigger_manage() -> bool:
	var nav_btn := find_child("NavigateButton", true, false) as Button
	if nav_btn != null and nav_btn.visible and not nav_btn.disabled:
		nav_btn.pressed.emit()
		return true
	return false


func present_npcs(full_snapshot: Dictionary) -> void:
	if dojo_neighbors != null:
		dojo_neighbors.present(full_snapshot)


func apply_environment_context(env: Dictionary) -> void:
	set_npc_environment(env.daylight, env.npc_env)


func set_npc_environment(daylight: Vector3, env: Dictionary) -> void:
	if dojo_neighbors != null:
		dojo_neighbors.set_environment(daylight, env)


func apply_npc_feedback(result: Dictionary) -> void:
	if dojo_neighbors != null and visible:
		dojo_neighbors.apply_venue_feedback(result)


func open_online(from_settings := false) -> void:
	if race == null:
		race = RacePanel.new()
		race.name = "RacePanel"
		race.hide()
		race.action.connect(online_requested.emit)
		race.back.connect(_close_online)
		add_child(race)
		race.visibility_changed.connect(_sync_online)
		race.set_motion_enabled(_motion_enabled)
	_account_from_settings = from_settings
	race.set_back_destination(from_settings)
	$ScrollContainer.hide()
	race.show()

func _sync_online() -> void:
	online_requested.emit("open" if race.is_visible_in_tree() else "hide", {})
	if not race.is_visible_in_tree() and _account_from_settings:
		_account_from_settings = false
		race.hide()
		$ScrollContainer.show()

func _close_online() -> void:
	if race.stop_replay():
		return
	var to_settings := _account_from_settings
	_account_from_settings = false
	race.hide()
	$ScrollContainer.show()
	if to_settings:
		settings_requested.emit()

func present_online(data: Dictionary) -> void:
	if race != null:
		race.present(data)

func present_race_frame(snapshot: Dictionary) -> void:
	if race != null and race.is_visible_in_tree():
		race.present_frame(snapshot)

func handle_escape() -> bool:
	if race != null and race.visible:
		_close_online()
		return true
	if dojo_neighbors != null and visible and dojo_neighbors.handle_escape():
		return true
	return false


func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled
	if race != null:
		race.set_motion_enabled(enabled)
	if _stage_panel is SparringBoardStage:
		(_stage_panel as SparringBoardStage).motion_enabled = enabled
	if dojo_neighbors != null:
		dojo_neighbors.set_motion_enabled(enabled)
	if _deck_row == null:
		return
	for child in _deck_row.get_children():
		if child is WarriorPlinth:
			(child as WarriorPlinth).motion_enabled = enabled
			if child.actor != null:
				child.actor.set_motion_enabled(enabled)


func snapshot_domains() -> Array[String]:
	return ["common", "roster", "neighbors", "bag"]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	present(snapshot)
	present_npcs(snapshot)
	var names: Array[String] = []
	for id in snapshot.party:
		names.append(str(snapshot.members[id].hero.name))
	var label: Label = get_node("ScrollContainer/VBoxContainer/RailPanel/RailRow/PvpParty")
	if names.is_empty():
		UI.set_copy(label, CopyCatalog.HELP["party_empty_status_fmt"] % snapshot.party_limit)
	else:
		UI.set_copy(label, GameText.battle_ui("pvp_page.present_snapshot.label_text") % [snapshot.party.size(), snapshot.party_limit, " / ".join(names)])


func handle_shortcut(event: InputEventKey, viewport: Viewport) -> bool:
	if race != null and race.visible:
		return false
	var focus_owner := viewport.gui_get_focus_owner()
	var kc := event.keycode
	if (kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_KP_ENTER) and not (focus_owner is BaseButton):
		if has_method("trigger_manage") and trigger_manage():
			return true
	return false
