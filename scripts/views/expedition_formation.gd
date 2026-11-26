extends PanelContainer
## 轻浮单层和纸编队盘：与异闻图鉴同源的像素栖境角色卡 + 极简费用微筹刻度。
## 自然物理拖拽逻辑：拖入下方槽位即入阵/替换，下方席位拖出至空白处自动离阵；同时保留点选/双击/右键快捷操作。
const UI = preload("res://scripts/views/ui_theme.gd")
const Library = preload("res://scripts/views/character_library.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")

class Portrait extends "res://scripts/views/character_card.gd":
	static var _shared_library: Library
	var name_strip_height := 0.0
	var habitat_rect := TextureRect.new()

	func _init() -> void:
		super()
		habitat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		habitat_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		habitat_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		habitat_rect.stretch_mode = TextureRect.STRETCH_SCALE
		habitat_rect.visible = false
		surface.add_child(habitat_rect)
		surface.move_child(habitat_rect, preview.get_index())

	func set_cover(id: String) -> bool:
		cover.texture = null
		cover.hide()
		cover_id = id
		if id.is_empty():
			habitat_rect.texture = null
			habitat_rect.hide()
			preview.visual_id = ""
			preview.actor.sprite_frames = null
			preview.actor.hide()
			preview.hide()
			return false
		if _shared_library == null:
			_shared_library = Library.new(true)
		var group := id.get_slice("/", 1)
		var is_human := not id.begins_with("Monsters/")
		habitat_rect.texture = Habitat.card_texture(group, is_human, false, false)
		habitat_rect.show()
		# Exact CodexCard actor framing (ground_ratio = 0.84, scale_step = 0.25) so heroes look identical to Codex!
		preview.focus_idle_camera = true
		preview.preserve_relative_size = false
		preview.scale_step = 0.25
		preview.ground_ratio = 0.84
		preview.set_visual(_shared_library, id)
		preview.modulate = Color.WHITE
		preview.show()
		return preview.actor.sprite_frames != null

	func _arrange() -> void:
		super._arrange()
		var portrait_area := Vector2(size.x, size.y - name_strip_height)
		var width := maxf(1.0, minf(portrait_area.x - 10, (portrait_area.y - 10) * COVER_ASPECT))
		cover.size = Vector2(width, width / COVER_ASPECT)
		cover.position = (portrait_area - cover.size) / 2
		cover.hide()
		habitat_rect.position = cover.position
		habitat_rect.size = cover.size
		habitat_rect.visible = not member_id.is_empty() and habitat_rect.texture != null
		preview.position = cover.position
		preview.size = cover.size
		preview.visible = not member_id.is_empty() and preview.actor.sprite_frames != null
		if preview.visible:
			preview.arrange()
		drag_preview_size = cover.size
		art_material.set_shader_parameter("extent", cover.size)
		caption.visible = member_id.is_empty()
		if caption.visible:
			caption.position = Vector2.ZERO
			caption.size = size
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status.hide()
		level_badge.hide()

class ShelfPortrait extends Portrait:
	const NAME_HEIGHT := 26.0
	signal double_clicked(id: String)
	signal hover_changed(id: String, entered: bool)
	signal right_clicked(id: String)
	signal drag_began(id: String)
	signal drag_finished
	var seat_index := -1
	var selected_glow := false
	var job_text := ""
	var _badge_overlay: Control

	func _init() -> void:
		super()
		name_strip_height = NAME_HEIGHT
		_apply_card_tone()
		Typography.apply(caption, &"heading")
		caption.add_theme_font_size_override("font_size", 11)
		caption.add_theme_color_override("font_color", Color("2d2116"))

		# Unified translucent warm-ink level badge matching bottom deployment slots.
		var ink := StyleBoxFlat.new()
		ink.bg_color = Color("2e2217", 0.78)
		ink.corner_radius_bottom_right = 2
		ink.content_margin_left = 4
		ink.content_margin_right = 4
		ink.content_margin_top = 1
		ink.content_margin_bottom = 1
		status.add_theme_stylebox_override("normal", ink)
		var letters := LabelSettings.new()
		letters.font = Typography.ACTION
		letters.font_size = 8
		letters.font_color = Color("f6e8cb")
		status.label_settings = letters
		status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING

		_badge_overlay = Control.new()
		_badge_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_badge_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_badge_overlay.draw.connect(_draw_seat_overlay)
		add_child(_badge_overlay)
		mouse_entered.connect(func():
			preview.set_motion_enabled(motion_enabled)
			hover_changed.emit(member_id, true))
		mouse_exited.connect(func():
			preview.set_motion_enabled(false)
			hover_changed.emit(member_id, false))

	func _apply_card_tone() -> void:
		var deployed := seat_index >= 0
		var tally := StyleBoxFlat.new()
		tally.bg_color = Color("efe6d3") if deployed else Color("fbf5e7")
		tally.set_border_width_all(0)
		tally.set_corner_radius_all(3)
		tally.shadow_size = 2 if deployed else 4
		tally.shadow_offset = Vector2(0, 1 if deployed else 2)
		tally.shadow_color = Color(0.16, 0.12, 0.08, 0.12 if deployed else 0.18)
		var tally_hover := tally.duplicate() as StyleBoxFlat
		tally_hover.bg_color = Color("fffaf0")
		var tally_sel := tally.duplicate() as StyleBoxFlat
		tally_sel.bg_color = Color("fcf0d5")
		paper.add_theme_stylebox_override("panel", tally)
		add_theme_stylebox_override("normal", tally)
		add_theme_stylebox_override("hover", tally_hover)
		add_theme_stylebox_override("pressed", tally_sel)
		add_theme_stylebox_override("hover_pressed", tally_sel)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
				if not member_id.is_empty():
					double_clicked.emit(member_id)
					accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				if not member_id.is_empty() and seat_index >= 0:
					right_clicked.emit(member_id)
					accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			drag_finished.emit()

	func _draw_seat_overlay() -> void:
		if _badge_overlay == null:
			return
		var s := _badge_overlay.size
		if s.x < 16.0 or s.y < 16.0:
			return
		# Subtle top catchlight & soft bottom depth — zero wireframe borders or divider lines.
		_badge_overlay.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.94, 0.68))
		_badge_overlay.draw_rect(Rect2(2.0, s.y - 1.5, s.x - 4.0, 1.5), Color(0.24, 0.18, 0.11, 0.14))

		if selected_glow:
			# Soft warm gold underline + top glint when selected via click/keyboard.
			_badge_overlay.draw_rect(Rect2(4.0, 0.0, s.x - 8.0, 2.0), Color("d99d3b"))
			_badge_overlay.draw_rect(Rect2(4.0, s.y - 2.0, s.x - 8.0, 2.0), Color("d99d3b"))
		if seat_index >= 0:
			# Restrained 7x7 pixel cinnabar round seal (丸朱印) at upper-right of portrait — zero giant red box!
			var cx := roundf(cover.position.x + cover.size.x - 6.0)
			var cy := roundf(cover.position.y + 6.0)
			var halo := Color("f7efda", 0.92)
			_badge_overlay.draw_rect(Rect2(cx - 4.0, cy - 2.0, 9.0, 5.0), halo)
			_badge_overlay.draw_rect(Rect2(cx - 2.0, cy - 4.0, 5.0, 9.0), halo)
			_badge_overlay.draw_rect(Rect2(cx - 3.0, cy - 3.0, 7.0, 7.0), halo)
			var cinnabar := Color("b43726", 0.94)
			_badge_overlay.draw_rect(Rect2(cx - 3.0, cy - 1.0, 7.0, 3.0), cinnabar)
			_badge_overlay.draw_rect(Rect2(cx - 1.0, cy - 3.0, 3.0, 7.0), cinnabar)
			_badge_overlay.draw_rect(Rect2(cx - 2.0, cy - 2.0, 5.0, 5.0), cinnabar)
			_badge_overlay.draw_rect(Rect2(cx, cy, 1.0, 1.0), Color("f6ead0", 0.92))

	func set_seat_index(idx: int) -> void:
		seat_index = idx
		_apply_card_tone()
		if _badge_overlay != null:
			_badge_overlay.queue_redraw()

	func set_selected_glow(active: bool) -> void:
		selected_glow = active
		if _badge_overlay != null:
			_badge_overlay.queue_redraw()

	func fit_slot(slot_size: Vector2) -> void:
		# Sleek light card proportions keeping exact cover.size == bottom slot cover.size while fitting 6 cards in one row.
		var w := maxf(76.0, slot_size.x + 14.0)
		var h := maxf(96.0, slot_size.y + NAME_HEIGHT)
		custom_minimum_size = Vector2(w, h)

	func _get_drag_data(at: Vector2) -> Variant:
		var data: Variant = super._get_drag_data(at)
		if data is Dictionary and preview.actor.sprite_frames != null:
			var frame_tex := preview.actor.sprite_frames.get_frame_texture(preview.action, preview.actor.frame)
			if frame_tex != null:
				var image := TextureRect.new()
				image.texture = frame_tex
				image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				image.custom_minimum_size = drag_preview_size
				set_drag_preview(image)
			drag_began.emit(member_id)
		return data

	func _arrange() -> void:
		super._arrange()
		caption.show()
		var name_y := maxf(cover.position.y + cover.size.y + 2.0, size.y - NAME_HEIGHT + 2.0)
		caption.position = Vector2(3, name_y)
		caption.size = Vector2(maxf(1, size.x - 6), 20.0)
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status.visible = not status.text.is_empty()
		status.position = cover.position - Vector2.ONE
		status.reset_size()
		# Calm still frame at rest, wakes softly on hover (matching CodexCard!).
		preview.set_motion_enabled(motion_enabled and is_hovered())


class CostTallyMeter extends Control:
	## 极简费用微筹条（8 枚细金筹，轻克制）
	var used := 0
	var total := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(54, 10)

	func set_values(u: int, t: int) -> void:
		used = u
		total = t
		visible = t > 0
		queue_redraw()

	func _draw() -> void:
		if total <= 0:
			return
		var pips := 8
		var fill_pips := clampi(int(round(float(used) / float(total) * float(pips))), 0, pips)
		var over := used > total
		var pip_w := 5.0
		var gap := 2.0
		var cy := floorf((size.y - 4.0) * 0.5)
		for i in pips:
			var px := float(i) * (pip_w + gap)
			if i < fill_pips:
				draw_rect(Rect2(px, cy, pip_w, 4.0), Color("b83c2a") if over else Color("bf9042"))
				draw_rect(Rect2(px, cy, pip_w, 1.0), Color("f29b86") if over else Color("edd086"))
			else:
				draw_rect(Rect2(px, cy + 1.0, pip_w, 2.0), Color("cec0a4", 0.85))


const GAP := 8
signal quick_toggle_requested(id: String)
signal reserve_hovered(id: String, entered: bool)
signal selection_changed(id: String)
signal quick_remove_requested(id: String)
signal drag_active_changed(active: bool)
var anchor_button: Button
var slots: GridContainer
var header_row := HBoxContainer.new()
var header_hint := Label.new()
var cost_meter := CostTallyMeter.new()
var cost_label := Label.new()
var felt_tray := PanelContainer.new()
var grid := GridContainer.new()
var portrait_size := Vector2(62, 74)
var selected_id := ""
var motion_enabled := true
var _open_tween: Tween
var _deployed_ids: Array = []

func _ready() -> void:
	# Weightless single-layer antique-washi floating card sheet (轻浮单层和纸将牌盘) — zero double-nested boxes or brass brackets!
	var tray := StyleBoxFlat.new()
	tray.bg_color = Color("f5eedc", 0.95)
	tray.set_border_width_all(0)
	tray.set_corner_radius_all(4)
	tray.shadow_size = 10
	tray.shadow_offset = Vector2(0, 3)
	tray.shadow_color = Color(0.14, 0.10, 0.06, 0.20)
	tray.content_margin_left = 12.0
	tray.content_margin_right = 12.0
	tray.content_margin_top = 10.0
	tray.content_margin_bottom = 12.0
	add_theme_stylebox_override("panel", tray)
	draw.connect(_draw_chest_ornaments)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	header_row.add_theme_constant_override("separation", 8)
	body.add_child(header_row)

	header_hint.text = "备战名录"
	UI.Typography.apply(header_hint, &"heading")
	header_hint.add_theme_font_size_override("font_size", 12)
	header_hint.add_theme_color_override("font_color", Color("4d3b29"))
	header_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header_hint)

	cost_label.text = ""
	UI.Typography.apply(cost_label, &"caption")
	cost_label.add_theme_font_size_override("font_size", 11)
	cost_label.add_theme_color_override("font_color", Color("73593a"))
	cost_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(cost_label)

	# Transparent single-layer container (no nested box-inside-a-box pit!).
	felt_tray.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	body.add_child(felt_tray)

	felt_tray.add_child(grid)
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	hide()
	set_process(false)

func _draw_chest_ornaments() -> void:
	var s := size
	if s.x < 32.0 or s.y < 32.0:
		return
	draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.36))
	# Quiet sunlit top edge + soft underside lip — zero corner brackets or hard stripes.
	draw_rect(Rect2(4.0, 0.0, s.x - 8.0, 1.0), Color(1.0, 0.99, 0.94, 0.78))
	draw_rect(Rect2(4.0, s.y - 2.0, s.x - 8.0, 2.0), Color(0.24, 0.18, 0.11, 0.14))

func set_budget(cost: int, budget: int) -> void:
	cost_label.visible = budget > 0
	if budget > 0:
		cost_label.text = "费用 %d/%d" % [cost, budget]
		cost_label.add_theme_color_override("font_color", Color("b83c2a") if cost > budget else Color("73593a"))

func present(owned: Array, deployed: Array) -> void:
	_deployed_ids = deployed.duplicate()
	while grid.get_child_count() > owned.size():
		grid.get_child(-1).free()
	for i in owned.size():
		var card: ShelfPortrait
		if i == grid.get_child_count():
			card = ShelfPortrait.new()
			card.fit_slot(portrait_size)
			card.owned = true
			card.set_meta("ui_allow_caption_trim", true)
			grid.add_child(card)
			card.set_motion_enabled(motion_enabled)
			card.pressed.connect(_select.bind(card))
			card.double_clicked.connect(func(id): quick_toggle_requested.emit(id))
			card.hover_changed.connect(_on_card_hover)
			card.right_clicked.connect(func(id): quick_remove_requested.emit(id))
			card.drag_began.connect(func(_id): drag_active_changed.emit(true))
			card.drag_finished.connect(func(): drag_active_changed.emit(false))
		else:
			card = grid.get_child(i)
		var entry: Dictionary = owned[i]
		card.member_id = entry.id
		card.job_text = str(entry.get("job", ""))
		card.cover.texture = null
		card.set_cover(entry.visual)
		card.caption.text = entry.name
		# 已经被**另一队**带走的人：打上队伍角标并直接禁用。
		# 以前他和待命的人长得一模一样，点下去才被模型拒（"该成员已在一队"），
		# 玩家只能一个个试过去 —— 给空队编队时根本看不出谁真的能用。
		var busy := String(entry.get("busy", ""))
		card.disabled = not busy.is_empty()
		card.status.text = busy if not busy.is_empty() else "%d级" % entry.level
		var slot := deployed.find(entry.id)
		card.set_seat_index(slot)
		var where := "已在第 %d 席 · 拖至其他席位换位，或从下方拖出空白处离阵" % (slot + 1) if slot >= 0 else "待命 · 拖入下方席位即可上阵"
		if not busy.is_empty():
			where = "已在%s · 先从那一队移出" % busy
		card.tooltip_text = "%s · %d级%s\n%s" % [entry.name, entry.level, entry.job, where]
		card.accessibility_name = card.tooltip_text.replace("\n", "，")
		card._arrange()
	grid.columns = maxi(1, owned.size())
	clear_selection()

func _on_card_hover(id: String, entered: bool) -> void:
	if not id.is_empty() and not _deployed_ids.has(id):
		reserve_hovered.emit(id, entered)
	elif not entered:
		reserve_hovered.emit("", false)

func set_portrait_size(value: Vector2) -> void:
	if value == portrait_size: return
	portrait_size = value
	for card in grid.get_children():
		card.fit_slot(value)

func open(button: Button, slot_grid: GridContainer) -> void:
	anchor_button = button
	slots = slot_grid
	clear_selection()
	show()
	_position_shelf()
	if _open_tween != null:
		_open_tween.kill()
		_open_tween = null
	if motion_enabled and is_visible_in_tree():
		modulate.a = 0.0
		_open_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.14)
	else:
		modulate.a = 1.0
	set_process(true)

func close() -> void:
	if _open_tween != null:
		_open_tween.kill()
		_open_tween = null
	modulate.a = 1.0
	reserve_hovered.emit("", false)
	drag_active_changed.emit(false)
	hide()
	set_process(false)
	clear_selection()

func clear_selection() -> void:
	var had := not selected_id.is_empty()
	selected_id = ""
	for card in grid.get_children():
		card.set_pressed_no_signal(false)
		if card is ShelfPortrait:
			(card as ShelfPortrait).set_selected_glow(false)
	if had:
		selection_changed.emit("")

func _select(card: Portrait) -> void:
	var select := selected_id != card.member_id
	clear_selection()
	if select:
		selected_id = card.member_id
		card.set_pressed_no_signal(true)
		if card is ShelfPortrait:
			(card as ShelfPortrait).set_selected_glow(true)
		selection_changed.emit(selected_id)

func set_motion_enabled(value: bool) -> void:
	motion_enabled = value
	for card in grid.get_children():
		card.set_motion_enabled(value)

func _process(_delta: float) -> void:
	_position_shelf()

func _position_shelf() -> void:
	if not visible or anchor_button == null or slots == null: return
	var parent_control := get_parent() as Control
	if parent_control == null: return
	var wanted := get_combined_minimum_size()
	var left := anchor_button.get_global_rect().position.x - parent_control.global_position.x
	var bottom := minf(anchor_button.get_global_rect().position.y, slots.get_global_rect().position.y) - parent_control.global_position.y - 10.0
	var max_x := maxf(8.0, parent_control.size.x - wanted.x - 12.0)
	position = Vector2(clampf(left, 12.0, max_x), maxf(12.0, bottom - wanted.y))
	size = wanted
