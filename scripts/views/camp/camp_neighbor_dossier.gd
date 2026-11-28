extends Control
## Rule-Breaking Bottom-Rising Japanese Lacquer Tea Table ("漆木茶案器物台") for the Teahouse Veranda!
## - Zero rectangular sidebar box & zero rectangular buttons!
## - Carved beveled dark-walnut horizontal tabletop (~836x156) rising from the bottom edge
## - Left tabletop: slightly angled handmade Washi Calling Card (1-char Hanko crest + 5 plum-blossom bond seals)
##   with a resting 3D miniature stab-bound Codex booklet (线装《邻里卷》)
## - Right tabletop: 3 to 5 free-shaped physical Japanese craft artifacts standing organically on the wood:
##     1. 朱漆印泥盒+圆木印 / 青瓷茶碗 (greet / poke)
##     2. 八角御神签筒 (free daily micro-game, shakes on hover!)
##     3. 打兔耳结菱形风吕敷包袱 (gift / Daily Wish with origami Noshi ribbon)
##     4. 靛绳和纸小卷轴 (conditional daily favor barter, unfurls on hover!)
##     5. 红绳悬垂五角实景绘马 (conditional weather/festival moment, sways like a real shrine plaque!)
## - Hovering any artifact floats a crisp handmade washi inspection slip directly above the object!

signal interact_requested(npc_id: String, verb: String)
signal codex_jump_requested(npc_id: String)
signal cycle_requested(direction: int)
signal close_requested

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Artifacts = preload("res://scripts/views/camp/camp_tea_artifacts.gd")
const ArtifactBtn = preload("res://scripts/views/camp/camp_tea_artifact_btn.gd")

const IVORY := Color("fbf1dc")
const WARM_SUB := Color("d6c1a0")
const INK := Color("34291f")
const MUTED := Color("73624e")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")
const SEAL := Color("b03f2c")
const SEAL_HI := Color("de5b45")
const INDIGO_HI := Color("7ba6d4")
const BAMBOO_HI := Color("a8cc93")
const CELADON_HI := Color("a2cfc0")

const CREST_GLYPHS := {
	"innkeeper_osuzu": "茶",
	"blacksmith_genzo": "锻",
	"storyteller_soan": "书",
	"shrine_kaede": "铃",
	"tea_maiden_hotaru": "花",
	"monk_genkai": "禅",
	"pet_mikan": "猫",
	"child_komame": "风",
	"pet_kohaku": "犬",
	"watchman_tetsuzo": "灯",
	"herbalist_chizuru": "药",
	"drummer_raizo": "鼓",
	"carpenter_tatsukichi": "木",
	"child_koume": "萤",
	"steward_kurobe": "账",
	"well_goro": "井",
	"neighbor_oharu": "织",
	"tea_elder_moku": "茗",
	"story_child_kanta": "谈",
	"forge_hand_shinta": "矿",
	"sparrer_kenji": "剑",
	"snow_worker_yohei": "锹",
	"snow_child_yuki": "雪",
	"leaf_woman_akine": "枫",
	"taiko_master_jin": "擂",
	"herb_grandma_sae": "草",
	"bellows_boy_toru": "炭",
	"arena_kid_ryota": "武",
	"market_woman_kayo": "市",
	"guard_toranosuke": "守",
	"lantern_ayane": "烛",
	"arena_master_gan": "拳",
	"wandering_monk_ku": "星",
	"banner_man_kage": "旗",
	"noble_lady_fuji": "藤",
	"festival_child_maru": "祭",
}

const BOND_LEVEL_LABELS := ["Lv.0", "Lv.1", "Lv.2", "Lv.3", "Lv.4", "Lv.5"]

var current_id := ""
var motion_enabled := true
var _crest_char := "茶"
var _bond_level := 0
var _bond_frac := 0.0
var _moment_key := ""
var _tea_rem := CampNpcs.TEA_SPIRIT_MAX
var _tea_max := CampNpcs.TEA_SPIRIT_MAX
var _beads_rect := Rect2()
var _beads_hovered := false
var _hovered_artifact: ArtifactBtn = null

var _table_bg: Control
var _crest_canvas: Control
var _name_label: Label
var _sub_label: Label
var _seals_canvas: Control
var _bond_title_label: Label
var _bond_rank_sub: Label
var _footer_hint: Label
var _beads_hit: Control

var _artifact_tray: HBoxContainer
var _greet_btn: ArtifactBtn
var _play_btn: ArtifactBtn
var _gift_btn: ArtifactBtn
var _favor_btn: ArtifactBtn
var _moment_btn: ArtifactBtn
var _toast_btn: ArtifactBtn
var _lesson_btn: ArtifactBtn
var _rumor_btn: ArtifactBtn
var _charm_btn: ArtifactBtn
var _keepsake_btn: ArtifactBtn
var _codex_btn: ArtifactBtn
var _hover_overlay: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			close_requested.emit()
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_requested.emit(-1)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_requested.emit(1)
			accept_event()


func _ready() -> void:
	# 1. Carved beveled Japanese Dark-Walnut Lacquer Tea Table ("漆木茶案") backdrop
	_table_bg = Control.new()
	_table_bg.name = "LacquerTabletop"
	_table_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_table_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table_bg.draw.connect(_draw_lacquer_tabletop)
	add_child(_table_bg)

	# 2. Left Zone: Handmade Washi Calling Card ("和纸名刺") resting on the walnut deck
	var card_box := Control.new()
	card_box.name = "WashiCallingCard"
	card_box.position = Vector2(26, 20)
	card_box.size = Vector2(236, 118)
	card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_box)

	var card_v := VBoxContainer.new()
	card_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_v.offset_left = 10
	card_v.offset_top = 8
	card_v.offset_right = -10
	card_v.offset_bottom = -8
	card_v.add_theme_constant_override("separation", 6)
	card_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_box.add_child(card_v)

	# Calling card header: 1-char Hanko crest + Name + Role
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_v.add_child(hdr)

	_crest_canvas = Control.new()
	_crest_canvas.name = "NeighborCrest"
	_crest_canvas.custom_minimum_size = Vector2(28, 28)
	_crest_canvas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_crest_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest_canvas.draw.connect(_draw_hanko_crest)
	hdr.add_child(_crest_canvas)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(title_col)

	_name_label = Label.new()
	_name_label.name = "NeighborName"
	Typography.apply(_name_label, &"heading")
	_name_label.add_theme_font_size_override("font_size", 18)
	_name_label.add_theme_color_override("font_color", INK)
	title_col.add_child(_name_label)

	_sub_label = Label.new()
	_sub_label.name = "NeighborRole"
	Typography.apply(_sub_label, &"caption")
	_sub_label.add_theme_font_size_override("font_size", 10)
	_sub_label.add_theme_color_override("font_color", MUTED)
	title_col.add_child(_sub_label)

	# 5 Plum-Blossom Lacquer Bond Seals row
	var seal_row := HBoxContainer.new()
	seal_row.add_theme_constant_override("separation", 4)
	seal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_v.add_child(seal_row)

	_seals_canvas = Control.new()
	_seals_canvas.name = "BondSeals"
	_seals_canvas.custom_minimum_size = Vector2(138, 26)
	_seals_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seals_canvas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seals_canvas.draw.connect(_draw_bond_seals)
	seal_row.add_child(_seals_canvas)

	var rank_col := VBoxContainer.new()
	rank_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rank_col.add_theme_constant_override("separation", -1)
	rank_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal_row.add_child(rank_col)

	_bond_title_label = Label.new()
	_bond_title_label.name = "BondTitle"
	_bond_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Typography.apply(_bond_title_label, &"heading")
	_bond_title_label.add_theme_font_size_override("font_size", 12)
	_bond_title_label.add_theme_color_override("font_color", SEAL)
	rank_col.add_child(_bond_title_label)

	_bond_rank_sub = Label.new()
	_bond_rank_sub.name = "BondRankSub"
	_bond_rank_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Typography.apply(_bond_rank_sub, &"caption")
	_bond_rank_sub.add_theme_font_size_override("font_size", 9)
	_bond_rank_sub.add_theme_color_override("font_color", MUTED)
	rank_col.add_child(_bond_rank_sub)

	# Quiet bottom warmth stamp on the washi calling card
	_footer_hint = Label.new()
	_footer_hint.name = "FooterHint"
	Typography.apply(_footer_hint, &"caption")
	_footer_hint.add_theme_font_size_override("font_size", 10)
	_footer_hint.add_theme_color_override("font_color", Color("85725c"))
	card_v.add_child(_footer_hint)

	# 2b. Miniature 3D Stab-Bound Codex Booklet resting right beside the Washi Calling Card (0-cost -> no slip!)
	_codex_btn = ArtifactBtn.new()
	_codex_btn.name = "OpenNeighborCodex"
	_codex_btn.position = Vector2(266, 40)
	_codex_btn.size = Vector2(72, 88)
	_codex_btn.configure_artifact("codex_book", "看档案", "", GOLD_HI, "打开图鉴看传记、喜好与信物", "normal", null, [])
	_codex_btn.hover_detail_changed.connect(_on_artifact_hover_changed)
	_codex_btn.pressed.connect(func():
		if not current_id.is_empty():
			codex_jump_requested.emit(current_id))
	add_child(_codex_btn)

	# 3. Right Tabletop Zone: Free-Shaped Physical Artifacts Resting on the Dark-Walnut Lacquer Deck!
	_artifact_tray = HBoxContainer.new()
	_artifact_tray.name = "ArtifactTray"
	_artifact_tray.position = Vector2(342, 24)
	_artifact_tray.size = Vector2(490, 114)
	_artifact_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	_artifact_tray.add_theme_constant_override("separation", 8)
	add_child(_artifact_tray)

	_greet_btn = _make_artifact_slot("GreetAction", Vector2(78, 108))
	_greet_btn.pressed.connect(func():
		if not current_id.is_empty():
			_greet_btn.trigger_pulse()
			var verb := "wake" if _greet_btn.artifact_kind == "wake_bell" else "greet"
			interact_requested.emit(current_id, verb))
	_artifact_tray.add_child(_greet_btn)

	_play_btn = _make_artifact_slot("PlayAction", Vector2(76, 108))
	_play_btn.pressed.connect(func():
		if not current_id.is_empty():
			_play_btn.trigger_pulse()
			interact_requested.emit(current_id, "play"))
	_artifact_tray.add_child(_play_btn)

	_gift_btn = _make_artifact_slot("GiftAction", Vector2(82, 108))
	_gift_btn.pressed.connect(func():
		if not current_id.is_empty():
			_gift_btn.trigger_pulse()
			interact_requested.emit(current_id, "gift"))
	_artifact_tray.add_child(_gift_btn)

	_favor_btn = _make_artifact_slot("FavorAction", Vector2(76, 108))
	_favor_btn.pressed.connect(func():
		if not current_id.is_empty():
			_favor_btn.trigger_pulse()
			interact_requested.emit(current_id, "favor"))
	_favor_btn.hide()
	_artifact_tray.add_child(_favor_btn)

	_moment_btn = _make_artifact_slot("MomentAction", Vector2(80, 108))
	_moment_btn.pressed.connect(func():
		if not current_id.is_empty() and not _moment_key.is_empty():
			_moment_btn.trigger_pulse()
			interact_requested.emit(current_id, "moment:" + _moment_key))
	_moment_btn.hide()
	_artifact_tray.add_child(_moment_btn)

	_toast_btn = _make_artifact_slot("ToastAction", Vector2(76, 108))
	_toast_btn.pressed.connect(func():
		if not current_id.is_empty():
			_toast_btn.trigger_pulse()
			interact_requested.emit(current_id, "toast"))
	_toast_btn.hide()
	_artifact_tray.add_child(_toast_btn)

	_lesson_btn = _make_artifact_slot("LessonAction", Vector2(76, 108))
	_lesson_btn.pressed.connect(func():
		if not current_id.is_empty():
			_lesson_btn.trigger_pulse()
			interact_requested.emit(current_id, "lesson"))
	_lesson_btn.hide()
	_artifact_tray.add_child(_lesson_btn)

	_rumor_btn = _make_artifact_slot("RumorAction", Vector2(76, 108))
	_rumor_btn.pressed.connect(func():
		if not current_id.is_empty():
			_rumor_btn.trigger_pulse()
			interact_requested.emit(current_id, "rumor"))
	_rumor_btn.hide()
	_artifact_tray.add_child(_rumor_btn)

	_charm_btn = _make_artifact_slot("CharmAction", Vector2(76, 108))
	_charm_btn.pressed.connect(func():
		if not current_id.is_empty():
			_charm_btn.trigger_pulse()
			interact_requested.emit(current_id, "charm"))
	_charm_btn.hide()
	_artifact_tray.add_child(_charm_btn)

	_keepsake_btn = _make_artifact_slot("KeepsakeAction", Vector2(82, 108))
	_keepsake_btn.pressed.connect(func():
		if not current_id.is_empty():
			_keepsake_btn.trigger_pulse()
			interact_requested.emit(current_id, "keepsake"))
	_keepsake_btn.hide()
	_artifact_tray.add_child(_keepsake_btn)

	# 4. Tea-Spirit 6 celadon beads hover hotspot inlaid along the top-right walnut rim (no redundant × close pin!)
	_beads_hit = Control.new()
	_beads_hit.name = "TeaSpiritBeads"
	_beads_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_beads_hit.mouse_entered.connect(func():
		_beads_hovered = true
		if is_instance_valid(_hover_overlay):
			_hover_overlay.queue_redraw())
	_beads_hit.mouse_exited.connect(func():
		_beads_hovered = false
		if is_instance_valid(_hover_overlay):
			_hover_overlay.queue_redraw())
	add_child(_beads_hit)

	# 5. Floating Minimalist Washi Cost Chip Overlay (renders cleanly above the hovered artifact!)
	_hover_overlay = Control.new()
	_hover_overlay.name = "ArtifactHoverOverlay"
	_hover_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hover_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_overlay.z_index = 10
	_hover_overlay.draw.connect(_draw_hover_slip)
	add_child(_hover_overlay)

	resized.connect(_layout_table_zones)
	_layout_table_zones()


func _make_artifact_slot(node_name: String, min_sz: Vector2) -> ArtifactBtn:
	var btn := ArtifactBtn.new()
	btn.name = node_name
	btn.custom_minimum_size = min_sz
	btn.pixel_scale = 1.75
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.hover_detail_changed.connect(_on_artifact_hover_changed)
	return btn


func _all_tray_buttons() -> Array[ArtifactBtn]:
	return [_greet_btn, _play_btn, _gift_btn, _favor_btn, _moment_btn, _toast_btn, _lesson_btn, _rumor_btn, _charm_btn, _keepsake_btn]


func _layout_table_zones() -> void:
	if size.x < 300.0:
		return
	if _artifact_tray != null:
		var vis_count := 0
		for b in _all_tray_buttons():
			if b != null and b.visible:
				vis_count += 1
		var sep := 24 if vis_count <= 3 else (14 if vis_count == 4 else (8 if vis_count == 5 else 4))
		_artifact_tray.add_theme_constant_override("separation", sep)
		_artifact_tray.position = Vector2(342.0, 28.0)
		_artifact_tray.size = Vector2(maxf(200.0, size.x - 366.0), 110.0)
	if is_instance_valid(_table_bg):
		_table_bg.queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for b in _all_tray_buttons():
		if b != null:
			b.set_motion_enabled(enabled)
	if _codex_btn != null:
		_codex_btn.set_motion_enabled(enabled)


func set_hovered_artifact_for_preview(btn: ArtifactBtn) -> void:
	_hovered_artifact = btn
	_beads_hovered = false
	if is_instance_valid(_hover_overlay):
		_hover_overlay.queue_redraw()


func _on_artifact_hover_changed(btn: Button, active: bool) -> void:
	if active:
		_hovered_artifact = btn as ArtifactBtn
	elif _hovered_artifact == btn:
		_hovered_artifact = null
	if is_instance_valid(_hover_overlay):
		_hover_overlay.queue_redraw()


func _costs_affordable(costs: Array) -> bool:
	for raw in costs:
		if raw is Dictionary and not bool(raw.get("affordable", true)):
			return false
	return true


func present_neighbor(full_snapshot: Dictionary, npc_id: String, env := {}, new_daylight := Vector3.ZERO) -> void:
	current_id = npc_id
	var data: Dictionary = full_snapshot.get("camp_npcs", {})
	var by_id: Dictionary = data.get("by_id", {})
	var info: Dictionary = by_id.get(npc_id, {})
	if info.is_empty():
		return
	_tea_max = int(data.get("tea_spirit_max", CampNpcs.TEA_SPIRIT_MAX))
	_tea_rem = int(data.get("tea_spirit_remaining", _tea_max))

	_crest_char = String(CREST_GLYPHS.get(npc_id, "茶"))
	_crest_canvas.queue_redraw()

	_name_label.text = String(info.get("name", ""))
	_sub_label.text = String(info.get("title", ""))

	var pts := int(info.get("bond", 0))
	_bond_level = clampi(int(info.get("bond_level", 0)), 0, 5)
	var fl := int(info.get("bond_floor", 0))
	var nxt := int(info.get("bond_next", 20))
	var is_max := bool(info.get("bond_max", false))
	_bond_frac = 1.0 if is_max else clampf(float(pts - fl) / float(maxi(1, nxt - fl)), 0.0, 1.0)
	_bond_title_label.text = "Lv.%d %s" % [_bond_level, String(info.get("bond_title", "初见"))]
	_bond_rank_sub.text = ""
	_bond_rank_sub.hide()
	_seals_canvas.tooltip_text = ""
	_seals_canvas.queue_redraw()

	# Hide optional extra slots before curating
	for b in [_favor_btn, _moment_btn, _toast_btn, _lesson_btn, _rumor_btn, _charm_btn, _keepsake_btn]:
		b.hide()

	var sched := CampNpcs.current_schedule_for(npc_id, env, new_daylight)
	var asleep := bool(sched.get("sleeping", false)) and not bool(info.get("woken_today", false))

	if asleep:
		_play_btn.hide()
		_gift_btn.hide()
		_greet_btn.show()
		_greet_btn.disabled = false
		var wake_costs := CampNpcs.action_cost_items(npc_id, "wake", full_snapshot)
		var wake_ui := CampNpcs.action_plain_ui(npc_id, "wake", full_snapshot, "veranda", env)
		_greet_btn.configure_artifact("wake_bell", String(wake_ui.caption), "", SEAL_HI, String(wake_ui.detail), "normal", null, wake_costs)
	else:
		_play_btn.show()
		_gift_btn.show()
		_greet_btn.show()

		# 1. Greet Artifact: Cinnabar Inkpad + Round Hanko Seal -> Celadon Teacup (free repeat poke!)
		var greeted_today := bool(info.get("greeted_today", false))
		var greet_costs := CampNpcs.action_cost_items(npc_id, "greet", full_snapshot)
		var greet_ui := CampNpcs.action_plain_ui(npc_id, "greet", full_snapshot, "veranda", env)
		if greeted_today:
			_greet_btn.disabled = false
			_greet_btn.configure_artifact("teacup_poke", String(greet_ui.caption), "", BAMBOO_HI, String(greet_ui.detail), "normal", null, [])
		else:
			_greet_btn.disabled = not _costs_affordable(greet_costs)
			_greet_btn.configure_artifact("seal_hanko", String(greet_ui.caption), "", SEAL_HI, String(greet_ui.detail), "normal", null, greet_costs, "", greet_ui.get("reward_amounts", {}))

		# 2. Play Artifact: Octagonal Cedar Omikuji Cylinder
		var played_today := bool(info.get("played_today", false))
		var play_costs := CampNpcs.action_cost_items(npc_id, "play", full_snapshot)
		var play_ui := CampNpcs.action_plain_ui(npc_id, "play", full_snapshot, "veranda", env)
		if played_today:
			_play_btn.disabled = true
			_play_btn.configure_artifact("omikuji_box", String(play_ui.caption), "", MUTED, String(play_ui.detail), "disabled", null, [])
		else:
			_play_btn.disabled = not _costs_affordable(play_costs)
			_play_btn.configure_artifact("omikuji_box", String(play_ui.caption), "", BAMBOO_HI, String(play_ui.detail), "normal", null, play_costs, String(play_ui.get("reward", "")))

		# 3. Gift Artifact: Knotted Diamond Furoshiki Cloth Parcel (brocade + Noshi tag signifies Wish!)
		var gifted_today := bool(info.get("gifted_today", false))
		var wish_pending := bool(info.get("wish_pending", false))
		var gift_costs := CampNpcs.action_cost_items(npc_id, "gift", full_snapshot)
		var wish_icon_key := String(info.get("wish_icon", "coin"))
		var gift_ui := CampNpcs.action_plain_ui(npc_id, "gift", full_snapshot, "veranda", env)
		if gifted_today:
			_gift_btn.disabled = true
			_gift_btn.configure_artifact("furoshiki_bundle", String(gift_ui.caption), "", MUTED, String(gift_ui.detail), "disabled", null, [])
		else:
			_gift_btn.disabled = not _costs_affordable(gift_costs)
			_gift_btn.configure_artifact(
				"furoshiki_bundle", String(gift_ui.caption), "", GOLD_HI if wish_pending else WARM_SUB, String(gift_ui.detail),
				"wish" if wish_pending else "normal", UI.icon(wish_icon_key), gift_costs, "", gift_ui.get("reward_amounts", {})
			)

		# 4. Curated 2 Extra Verbs on the Lacquer Tea Table (reserving slots for keepsake_box & omamori_charm!)
		var can_claim_keepsake := bool(info.get("keepsake_claimable", false))
		var can_offer_charm := _bond_level >= CampNpcs.CHARM_BOND_LEVEL and not bool(data.get("charm_claimed_today", false))
		var reserved := (1 if can_claim_keepsake else 0) + (1 if can_offer_charm else 0)
		var max_ex := maxi(0, 2 - reserved)
		var has_favor := bool(info.get("has_favor", false))
		var moment := CampNpcs.active_moment_for(npc_id, env)
		var has_moment := not moment.is_empty()
		_moment_key = String(moment.get("key", "")) if has_moment else ""
		var extras: Array[String] = []
		if max_ex > 0:
			extras = CampNpcs.curated_extra_verbs(npc_id, has_favor, has_moment, max_ex, _bond_level)

		if can_claim_keepsake:
			_keepsake_btn.show()
			_keepsake_btn.disabled = false
			var kui := CampNpcs.action_plain_ui(npc_id, "keepsake", full_snapshot, "veranda", env)
			_keepsake_btn.configure_artifact("keepsake_box", String(kui.caption), "", GOLD_HI, String(kui.detail), "normal", null, [], String(kui.get("reward", "")))

		if can_offer_charm:
			var cspec := CampNpcs.charm_spec_of(npc_id)
			var ccosts := CampNpcs.action_cost_items(npc_id, "charm", full_snapshot)
			var cui := CampNpcs.action_plain_ui(npc_id, "charm", full_snapshot, "veranda", env)
			var pal := "%s|%s" % [String(cspec.get("palette_main", "b53e2e")), String(cspec.get("palette_trim", "f4d47c"))]
			_charm_btn.show()
			_charm_btn.disabled = not _costs_affordable(ccosts)
			_charm_btn.configure_artifact("omamori_charm", String(cui.caption), "", GOLD_HI, String(cui.detail), pal, null, ccosts, String(cui.get("reward", "")))

		for ev_name in extras:
			match ev_name:
				"favor":
					_favor_btn.show()
					var favor_done := bool(info.get("favor_done_today", false))
					var fcosts := CampNpcs.action_cost_items(npc_id, "favor", full_snapshot)
					var fui := CampNpcs.action_plain_ui(npc_id, "favor", full_snapshot, "veranda", env)
					if favor_done:
						_favor_btn.disabled = true
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", MUTED, String(fui.detail), "disabled", null, [])
					else:
						_favor_btn.disabled = not _costs_affordable(fcosts)
						_favor_btn.configure_artifact("favor_scroll", String(fui.caption), "", INDIGO_HI, String(fui.detail), "normal", null, fcosts, "", fui.get("reward_amounts", {}))
				"moment":
					_moment_btn.show()
					var ema_v := String(moment.get("ema_variant", _moment_key))
					var moment_done := bool(info.get("moment_done_today", false))
					var mcosts := CampNpcs.action_cost_items(npc_id, "moment", full_snapshot)
					var mui := CampNpcs.action_plain_ui(npc_id, "moment", full_snapshot, "veranda", env)
					if moment_done:
						_moment_btn.disabled = true
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", MUTED, String(mui.detail), "disabled", null, [])
					else:
						_moment_btn.disabled = not _costs_affordable(mcosts)
						_moment_btn.configure_artifact("ema_plaque", String(mui.caption), "", GOLD_HI, String(mui.detail), ema_v, null, mcosts, String(mui.get("reward", "")))
				"toast":
					_toast_btn.show()
					var tdone := bool(info.get("toasted_today", false))
					var tcosts := CampNpcs.action_cost_items(npc_id, "toast", full_snapshot)
					var tui := CampNpcs.action_plain_ui(npc_id, "toast", full_snapshot, "veranda", env)
					if tdone:
						_toast_btn.disabled = true
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", MUTED, String(tui.detail), "disabled", null, [])
					else:
						_toast_btn.disabled = not _costs_affordable(tcosts)
						_toast_btn.configure_artifact("sake_cup", String(tui.caption), "", SEAL_HI, String(tui.detail), "normal", null, tcosts, String(tui.get("reward", "")))
				"lesson":
					_lesson_btn.show()
					var ldone := bool(info.get("lesson_done_today", false))
					var lcosts := CampNpcs.action_cost_items(npc_id, "lesson", full_snapshot)
					var lui := CampNpcs.action_plain_ui(npc_id, "lesson", full_snapshot, "veranda", env)
					if ldone:
						_lesson_btn.disabled = true
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", MUTED, String(lui.detail), "disabled", null, [])
					else:
						_lesson_btn.disabled = not _costs_affordable(lcosts)
						_lesson_btn.configure_artifact("craft_lesson", String(lui.caption), "", INDIGO_HI, String(lui.detail), "normal", null, lcosts, String(lui.get("reward", "")))
				"rumor":
					_rumor_btn.show()
					var rdone := bool(info.get("rumor_done_today", false)) or int(data.get("rumors_remaining", CampNpcs.RUMOR_DAILY_CAP)) <= 0
					var rcosts := CampNpcs.action_cost_items(npc_id, "rumor", full_snapshot)
					var rui := CampNpcs.action_plain_ui(npc_id, "rumor", full_snapshot, "veranda", env)
					if rdone:
						_rumor_btn.disabled = true
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", MUTED, String(rui.detail), "disabled", null, [])
					else:
						_rumor_btn.disabled = not _costs_affordable(rcosts)
						_rumor_btn.configure_artifact("rumor_fan", String(rui.caption), "", GOLD_HI, String(rui.detail), "normal", null, rcosts)

	# Quiet single-line whereabouts stamp on the calling card (no verbose multi-line tooltip essay!)
	var v_lbl := String(sched.get("venue_label", "茶亭"))
	var v_act := String(sched.get("activity", "营地闲步"))
	_footer_hint.text = ("%s · 休息中" % v_lbl) if asleep else ("在%s · %s" % [v_lbl, v_act])
	_footer_hint.tooltip_text = ""

	_layout_table_zones()
	if is_instance_valid(_hover_overlay):
		_hover_overlay.queue_redraw()


func _can_afford(snap: Dictionary, cost: Dictionary) -> bool:
	var mats: Dictionary = snap.get("materials", {})
	var row_amounts := {}
	for mrow in snap.get("material_rows", []):
		if mrow is Dictionary:
			row_amounts[String(mrow.get("id", ""))] = int(mrow.get("amount", 0))
	for k in cost:
		var need := int(cost[k])
		if need <= 0:
			continue
		var ks := String(k)
		var have := 0
		if ks == "gold":
			have = int(snap.get("gold", 0))
		elif ks == "wood":
			have = int(snap.get("wood", 0))
		else:
			have = int(row_amounts.get(ks, int(mats.get(ks, 0))))
		if have < need:
			return false
	return true


func _draw_lacquer_tabletop() -> void:
	# Understated Matte Dark-Walnut Lacquer Tea Table ("素面胡桃木漆案") — quiet, airy, museum-clean!
	var s := _table_bg.size
	if s.x < 100.0 or s.y < 60.0:
		return
	var bevel := 16.0
	var sh_poly := PackedVector2Array([
		Vector2(bevel + 2.0, 14.0),
		Vector2(s.x - bevel - 2.0, 14.0),
		Vector2(s.x, s.y + 3.0),
		Vector2(0.0, s.y + 3.0),
	])
	_table_bg.draw_colored_polygon(sh_poly, Color(0.04, 0.02, 0.01, 0.30))

	# Front vertical walnut skirt (clean dark edge, no clunky leg blocks)
	_table_bg.draw_rect(Rect2(4.0, s.y - 10.0, s.x - 8.0, 10.0), Color("21150e"))
	# Matte perspective dark-walnut tabletop plane
	var top_poly := PackedVector2Array([
		Vector2(bevel, 10.0),
		Vector2(s.x - bevel, 10.0),
		Vector2(s.x - 2.0, s.y - 9.0),
		Vector2(2.0, s.y - 9.0),
	])
	_table_bg.draw_colored_polygon(top_poly, Color("322116ee"))
	# Whisper-thin top sunlit bevel lip
	_table_bg.draw_rect(Rect2(bevel + 2.0, 10.0, s.x - bevel * 2.0 - 4.0, 1.5), Color(0.92, 0.80, 0.58, 0.24))

	# Calm recessed matte tea runner under artifacts (zero crimson brocade hems or stripes!)
	var mat_r := Rect2(344.0, 34.0, maxf(180.0, s.x - 368.0), 94.0)
	_table_bg.draw_rect(mat_r, Color(0.14, 0.09, 0.06, 0.28))

	# 6 understated matte celadon Tea-Spirit beads along top-right walnut rim
	_beads_rect = Artifacts.draw_tea_spirit_beads(_table_bg, s.x - 34.0, 22.0, _tea_rem, _tea_max)
	if is_instance_valid(_beads_hit):
		_beads_hit.position = _beads_rect.position
		_beads_hit.size = _beads_rect.size

	# Quiet Echizen Washi Calling Card ("越前素和纸名刺") — zero brass paperweight, flecks, or deckle clutter!
	var cr := Rect2(26.0, 20.0, 236.0, 114.0)
	_table_bg.draw_rect(Rect2(cr.position + Vector2(2.0, 3.0), cr.size), Color(0.05, 0.02, 0.01, 0.26))
	_table_bg.draw_rect(Rect2(cr.position.x + 2.0, cr.position.y, cr.size.x - 4.0, cr.size.y), Color("f2e8d4"))
	_table_bg.draw_rect(Rect2(cr.position.x, cr.position.y + 2.0, cr.size.x, cr.size.y - 4.0), Color("f2e8d4"))
	_table_bg.draw_rect(Rect2(cr.position.x + 2.0, cr.position.y, cr.size.x - 4.0, 1.5), Color("fbf5e8"))
	_table_bg.draw_rect(Rect2(cr.position.x + 2.0, cr.end.y - 1.5, cr.size.x - 4.0, 1.5), Color("d6c9ae", 0.70))


func _draw_hover_slip() -> void:
	var font := Typography.CAPTION
	if font == null:
		return
	if _beads_hovered:
		var txt := "今日互动次数（茶兴） · 余 %d/%d" % [_tea_rem, _tea_max]
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var bw := tw + 18.0
		var bh := 22.0
		var cx := _beads_rect.position.x + _beads_rect.size.x * 0.5
		var bx := clampf(floorf(cx - bw * 0.5), 16.0, maxf(16.0, size.x - bw - 16.0))
		var by := -20.0
		var paper := Color("f7f0df")
		_hover_overlay.draw_rect(Rect2(bx + 2.0, by + 3.0, bw - 2.0, bh), Color(0.06, 0.03, 0.01, 0.28))
		_hover_overlay.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper)
		_hover_overlay.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper)
		_hover_overlay.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, 2.0), CELADON_HI)
		_hover_overlay.draw_string(font, Vector2(bx + 9.0, by + 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
		return
	if _hovered_artifact == null or not is_instance_valid(_hovered_artifact) or not _hovered_artifact.visible:
		return
	if _hovered_artifact.detail_text.is_empty() and _hovered_artifact.cost_items.is_empty():
		return
	var target_cx := _hovered_artifact.global_position.x - global_position.x + _hovered_artifact.size.x * 0.5
	Artifacts.draw_action_slip(
		_hover_overlay,
		target_cx,
		-20.0,
		12.0,
		size.x - 12.0,
		_hovered_artifact.detail_text,
		_hovered_artifact.cost_items,
		font,
		Callable(UI, "resource_icon"),
		_hovered_artifact.reward_text,
		_hovered_artifact.reward_amounts
	)


func _draw_hanko_crest() -> void:
	var s := _crest_canvas.size
	var r := Rect2(1.0, 1.0, s.x - 2.0, s.y - 2.0)
	_crest_canvas.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, r.size.y), SEAL)
	_crest_canvas.draw_rect(Rect2(r.position.x, r.position.y + 2.0, r.size.x, r.size.y - 4.0), SEAL)
	var in_col := Color("f7e8ca", 0.56)
	_crest_canvas.draw_rect(Rect2(r.position.x + 3.0, r.position.y + 3.0, r.size.x - 6.0, 1.0), in_col)
	_crest_canvas.draw_rect(Rect2(r.position.x + 3.0, r.end.y - 4.0, r.size.x - 6.0, 1.0), in_col)
	_crest_canvas.draw_rect(Rect2(r.position.x + 3.0, r.position.y + 3.0, 1.0, r.size.y - 6.0), in_col)
	_crest_canvas.draw_rect(Rect2(r.end.x - 4.0, r.position.y + 3.0, 1.0, r.size.y - 6.0), in_col)
	var font := Typography.HEADING
	if font != null:
		var tw := font.get_string_size(_crest_char, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_crest_canvas.draw_string(font, Vector2(floorf(s.x * 0.5 - tw * 0.5), floorf(s.y * 0.5 + 5.0)), _crest_char, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, IVORY)


func _draw_bond_seals() -> void:
	var s := _seals_canvas.size
	if s.x < 90.0 or s.y < 18.0:
		return
	var cy := floorf(s.y * 0.5)
	var step := minf(26.0, (s.x - 22.0) / 4.0)
	var start_x := 11.0
	_seals_canvas.draw_line(Vector2(start_x, cy), Vector2(start_x + step * 4.0, cy), Color(0.58, 0.47, 0.34, 0.30), 1.5)
	for i in range(5):
		var cx := floorf(start_x + float(i) * step)
		var lvl_idx := i + 1
		var center := Vector2(cx, cy)
		if _bond_level >= lvl_idx:
			for p in range(5):
				var ang := -PI * 0.5 + float(p) * (TAU / 5.0)
				_seals_canvas.draw_circle(center + Vector2(cos(ang), sin(ang)) * 4.4, 3.4, SEAL)
			_seals_canvas.draw_circle(center, 3.8, SEAL)
			_seals_canvas.draw_circle(center, 1.8, Color("f7dc8e"))
		elif _bond_level == i and _bond_frac > 0.01:
			for p in range(5):
				var ang := -PI * 0.5 + float(p) * (TAU / 5.0)
				_seals_canvas.draw_circle(center + Vector2(cos(ang), sin(ang)) * 3.8, 2.6, Color("ddd0b6"))
			_seals_canvas.draw_circle(center, 5.6, Color("e6dac0"))
			_seals_canvas.draw_arc(center, 6.6, -PI * 0.5, -PI * 0.5 + TAU * _bond_frac, 20, Color("c78028"), 2.2)
			_seals_canvas.draw_circle(center, 2.0, Color("b88b48"))
		else:
			for p in range(5):
				var ang := -PI * 0.5 + float(p) * (TAU / 5.0)
				_seals_canvas.draw_circle(center + Vector2(cos(ang), sin(ang)) * 3.6, 2.5, Color("e0d4bc"))
			_seals_canvas.draw_circle(center, 1.8, Color("c6b89e"))
