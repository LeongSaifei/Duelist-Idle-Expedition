@tool
extends Control
## Crisp NEAREST-neighbor integer-scale pixel portrait renderer for Camp NPCs & village pets.
## Shared by 「邻里茶话」 (CampNpcPanel) and 「异闻图鉴 · 邻里卷」 (CodexCard / CodexPage)
## so every townsfolk & pet matches their living sprite on the desktop CampDock strip.

const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

const INK := Color("1f1713")
const SKIN := Color("f2cfa8")
const SKIN_WARM := Color("ecc297")
const WHITE := Color("f2ecde")
const SILVER_HAIR := Color("dde1e6")
const VERMILION := Color("b53e2e")
const VERMILION_HI := Color("db5742")
const BROWN := Color("735238")
const BROWN_HI := Color("99704e")
const OCHRE := Color("c79246")
const GOLD := Color("f4d47c")
const IRON := Color("9fb0bd")
const STRAW := Color("c9a25e")
const CELADON := Color("5b8f88")
const GINGER := Color("d9823b")
const GINGER_DARK := Color("a85922")
const SHIBA := Color("cf8d48")
const SHIBA_CREAM := Color("f5e5c8")
const SILHOUETTE := Color(0.11, 0.10, 0.09, 0.90)

var npc_id := ""
var masked := false
var motion_enabled := true
var pixel_scale := 4.0
var elapsed := 0.0
var _react_timer := 0.0
var _react_hearts := false
var _sparks: Array[Dictionary] = []
var _spec: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


func configure(id: String, is_masked := false, scale_override := -1.0) -> void:
	npc_id = id
	masked = is_masked
	if scale_override > 0.0:
		pixel_scale = scale_override
	_spec = CampNpcs.npc_of(id)
	_sync_process()
	queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_react_timer = 0.0
		_sparks.clear()
	_sync_process()
	queue_redraw()


func trigger_reaction(is_heart := false) -> void:
	if not motion_enabled:
		queue_redraw()
		return
	_react_timer = 1.25
	_react_hearts = is_heart
	_sparks.clear()
	for i in 5:
		var ang := -PI * 0.85 + float(i) * (PI * 0.7 / 4.0)
		_sparks.append({
			"pos": Vector2(cos(ang) * 4.0, -14.0),
			"vel": Vector2(cos(ang) * 14.0, -16.0 - float(i % 2) * 6.0),
			"life": 0.0,
			"max_life": 0.95,
			"heart": is_heart and (i % 2 == 0),
		})
	_sync_process()
	queue_redraw()


func _sync_process() -> void:
	var active := is_inside_tree() and is_visible_in_tree() and motion_enabled and not masked and (not npc_id.is_empty())
	set_process(active)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_process()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	if _react_timer > 0.0:
		_react_timer = maxf(0.0, _react_timer - dt)
	if not _sparks.is_empty():
		var alive: Array[Dictionary] = []
		for s in _sparks:
			s.life = float(s.life) + dt
			if float(s.life) < float(s.max_life):
				s.pos = Vector2(s.pos) + Vector2(s.vel) * dt
				alive.append(s)
		_sparks = alive
	queue_redraw()


func _px(foot: Vector2, s: float, x: float, y: float, w: float, h: float, col: Color) -> void:
	var draw_col := SILHOUETTE if masked else col
	draw_rect(Rect2(roundf(foot.x + x * s), roundf(foot.y + y * s), maxf(1.0, roundf(w * s)), maxf(1.0, roundf(h * s))), draw_col)


func _draw() -> void:
	if _spec.is_empty() or size.x < 8.0 or size.y < 8.0:
		return
	var s := pixel_scale
	if s <= 0.0:
		s = maxf(2.0, floorf(minf(size.x / 20.0, size.y / 22.0)))
	var foot := Vector2(roundf(size.x * 0.5), roundf(size.y * 0.84))
	var arch := String(_spec.get("archetype", "man"))
	var reacting := _react_timer > 0.01

	# Soft grounded shadow
	draw_rect(Rect2(roundf(foot.x - 4.0 * s), roundf(foot.y - 0.6 * s), roundf(8.0 * s), roundf(1.4 * s)), Color(0.10, 0.08, 0.05, 0.24))

	if arch == "pet_cat":
		_draw_cat(foot, s, reacting)
	elif arch == "pet_dog":
		_draw_dog(foot, s, reacting)
	else:
		_draw_human(foot, s, arch, reacting)

	if not masked:
		for sp in _sparks:
			var frac := float(sp.life) / float(sp.max_life)
			var a := sin(PI * frac) * 0.92
			var pt := foot + Vector2(sp.pos) * (s * 0.35)
			var col := Color("db5742", a) if bool(sp.heart) else Color("f4d47c", a)
			draw_rect(Rect2(roundf(pt.x), roundf(pt.y), roundf(s * 0.8), roundf(s * 0.8)), col)
			if bool(sp.heart):
				draw_rect(Rect2(roundf(pt.x - s * 0.4), roundf(pt.y - s * 0.3), roundf(s * 0.5), roundf(s * 0.5)), col)
				draw_rect(Rect2(roundf(pt.x + s * 0.6), roundf(pt.y - s * 0.3), roundf(s * 0.5), roundf(s * 0.5)), col)


func _draw_cat(foot: Vector2, s: float, reacting: bool) -> void:
	var bob := -0.4 if (reacting and sin(elapsed * 12.0) > 0.0) else 0.0
	var by := -4.5 + bob
	var flick := sin(elapsed * (8.0 if reacting else 2.2)) * 0.6
	# Plump ginger body + tabby stripes
	_px(foot, s, -3.5, by, 7.0, 3.8, INK)
	_px(foot, s, -2.5, by + 0.6, 5.0, 2.6, GINGER)
	_px(foot, s, -1.2, by + 0.6, 1.0, 1.6, GINGER_DARK)
	_px(foot, s, 0.6, by + 0.6, 1.0, 1.6, GINGER_DARK)
	# Paws
	_px(foot, s, -2.8, -1.2, 1.4, 1.2, SHIBA_CREAM)
	_px(foot, s, 1.4, -1.2, 1.4, 1.2, SHIBA_CREAM)
	# Head + ears
	var hy := by - (2.4 if reacting else 1.8)
	_px(foot, s, 0.5, hy, 4.0, 3.5, INK)
	_px(foot, s, 1.1, hy + 0.6, 2.8, 2.3, GINGER)
	_px(foot, s, 0.8, hy - 1.2, 1.2, 1.3, GINGER)
	_px(foot, s, 3.1, hy - 1.2, 1.2, 1.3, GINGER)
	_px(foot, s, 1.7, hy + 1.8, 1.8, 1.0, SHIBA_CREAM)
	if not masked:
		_px(foot, s, 1.8, hy + 1.2, 0.6, 0.6, INK)
		_px(foot, s, 3.0, hy + 1.2, 0.6, 0.6, INK)
	# Upright cream-tipped tail
	_px(foot, s, -4.4, by - 2.2 + flick, 1.4, 3.6, GINGER)
	_px(foot, s, -4.4, by - 2.8 + flick, 1.4, 1.1, SHIBA_CREAM)


func _draw_dog(foot: Vector2, s: float, reacting: bool) -> void:
	var hop := -absf(sin(elapsed * (11.0 if reacting else 4.2))) * (1.8 if reacting else 0.45)
	var by := -5.5 + hop
	var wag := sin(elapsed * (15.0 if reacting else 5.5)) * 0.7
	# Legs
	_px(foot, s, -3.0, -2.2 + hop, 1.3, 2.2, INK)
	_px(foot, s, 1.5, -2.2 + hop, 1.3, 2.2, INK)
	# Body + cream belly + vermilion neckerchief
	_px(foot, s, -4.0, by, 8.0, 3.8, INK)
	_px(foot, s, -3.0, by + 0.6, 6.0, 2.2, SHIBA)
	_px(foot, s, -2.4, by + 2.1, 4.8, 1.0, SHIBA_CREAM)
	_px(foot, s, 1.4, by + 0.5, 1.4, 2.8, VERMILION_HI)
	_px(foot, s, 1.8, by + 2.8, 0.9, 0.9, GOLD)
	# Perky head + ears + dark nose
	var hy := by - 2.6
	_px(foot, s, 1.4, hy, 4.2, 3.6, INK)
	_px(foot, s, 2.0, hy + 0.6, 3.0, 2.4, SHIBA)
	_px(foot, s, 2.3, hy + 1.8, 2.4, 1.2, SHIBA_CREAM)
	_px(foot, s, 1.7, hy - 1.4, 1.2, 1.5, SHIBA)
	_px(foot, s, 3.9, hy - 1.4, 1.2, 1.5, SHIBA)
	if not masked:
		_px(foot, s, 3.2, hy + 1.2, 0.6, 0.6, INK)
		_px(foot, s, 4.6, hy + 1.6, 0.9, 0.8, INK)
	# Curled fluffy wagging tail
	_px(foot, s, -4.8 + wag * 0.4, by - 2.0, 2.2, 2.4, SHIBA)
	_px(foot, s, -4.4 + wag * 0.4, by - 1.6, 1.3, 1.1, SHIBA_CREAM)


func _draw_human(foot: Vector2, s: float, arch: String, reacting: bool) -> void:
	var is_child := arch == "child"
	var is_woman := arch == "woman"
	var is_elder := arch == "elder"
	var garment := String(_spec.get("garment", "happi"))
	var tunic := Color(String(_spec.get("tunic", "334c6b")))
	var accent := Color(String(_spec.get("accent", "f2ecde")))
	var hat := String(_spec.get("hat", ""))
	var skin := SKIN_WARM if is_child else SKIN
	var breathe := -0.35 if (motion_enabled and sin(elapsed * 3.0) > 0.35) else 0.0
	var hop := -absf(sin(elapsed * 10.0)) * 1.6 if (reacting and is_child) else 0.0
	var nod := 0.5 if (reacting and not is_child and sin(elapsed * 8.0) > 0.0) else 0.0

	var by := 0.0
	var hy := 0.0
	if is_child:
		_px(foot, s, -1.6, -2.0 + hop, 1.4, 2.0, INK)
		_px(foot, s, 0.4, -2.0 + hop, 1.4, 2.0, INK)
		by = -6.2 + breathe + hop
		_px(foot, s, -2.6, by, 5.2, 4.4, INK)
		_px(foot, s, -2.0, by + 0.8, 4.0, 2.0, WHITE)
		_px(foot, s, -1.3, by + 0.7, 2.6, 2.9, tunic)
		_px(foot, s, -1.6, by + 2.6, 3.2, 0.9, accent)
		hy = by - 3.6
		_px(foot, s, -2.0, hy, 4.0, 4.0, INK)
		_px(foot, s, -1.1, hy + 0.9, 2.2, 2.2, skin)
		if not masked:
			_px(foot, s, 0.3, hy + 1.5, 0.7, 0.7, INK)
		# Cheerful spinning pinwheel
		_px(foot, s, 2.8, by - 1.5, 0.8, 4.0, BROWN_HI)
		_px(foot, s, 1.9, by - 3.2, 2.6, 2.6, VERMILION_HI if int(elapsed * 6.0) % 2 == 0 else GOLD)
		_px(foot, s, 2.8, by - 2.3, 0.8, 0.8, WHITE)
	elif is_woman:
		_px(foot, s, -1.5, -2.0, 1.4, 2.0, INK)
		_px(foot, s, 0.2, -2.0, 1.4, 2.0, INK)
		by = -8.6 + breathe + nod
		if garment == "miko":
			_px(foot, s, -2.6, by, 5.2, 3.5, INK)
			_px(foot, s, -3.2, by + 3.0, 6.4, 3.8, INK)
			_px(foot, s, -1.8, by + 0.8, 3.6, 2.4, WHITE)
			_px(foot, s, -2.4, by + 3.0, 4.8, 2.8, VERMILION)
			_px(foot, s, -2.0, by + 2.8, 4.0, 0.9, VERMILION_HI)
		elif garment == "furisode":
			_px(foot, s, -3.5, by + 0.9, 7.0, 4.0, INK)
			_px(foot, s, -3.0, by + 3.0, 6.0, 3.6, INK)
			_px(foot, s, -2.5, by + 1.2, 5.0, 3.0, tunic)
			_px(foot, s, -2.0, by + 3.0, 4.0, 2.6, tunic)
			_px(foot, s, -2.2, by + 2.8, 4.4, 1.2, accent)
			_px(foot, s, -3.2, by + 2.2, 1.8, 2.0, accent)
		elif garment == "kappogi":
			_px(foot, s, -2.6, by, 5.2, 3.5, INK)
			_px(foot, s, -3.0, by + 3.0, 6.0, 3.6, INK)
			_px(foot, s, -1.6, by + 0.9, 3.2, 2.5, tunic)
			_px(foot, s, -2.0, by + 3.0, 4.0, 2.6, tunic)
			_px(foot, s, -1.5, by + 1.2, 3.0, 3.4, WHITE)
		else:
			_px(foot, s, -2.6, by, 5.2, 3.5, INK)
			_px(foot, s, -3.0, by + 3.0, 6.0, 3.6, INK)
			_px(foot, s, -1.6, by + 0.9, 3.2, 2.5, tunic)
			_px(foot, s, -2.0, by + 3.0, 4.0, 2.6, tunic)
			_px(foot, s, -2.0, by + 3.0, 4.0, 1.0, accent)
		hy = by - 4.1
		_px(foot, s, -2.2, hy, 4.5, 4.5, INK)
		_px(foot, s, -1.2, hy + 0.9, 2.6, 2.6, skin)
		if not masked:
			_px(foot, s, 0.4, hy + 1.8, 0.8, 0.8, INK)
	else:
		_px(foot, s, -2.0, -3.0, 1.9, 3.0, INK)
		_px(foot, s, 0.2, -3.0, 1.9, 3.0, INK)
		by = -9.0 + breathe + nod
		if garment == "apron":
			_px(foot, s, -3.0, by, 6.0, 6.0, INK)
			_px(foot, s, -2.0, by + 0.9, 4.0, 4.0, tunic)
			_px(foot, s, -1.5, by + 2.2, 3.0, 3.5, accent)
			# Smith hammer
			var raise := -1.8 if (reacting and sin(elapsed * 10.0) > 0.0) else 0.0
			_px(foot, s, 3.0, by + 0.4 + raise, 0.9, 3.6, BROWN_HI)
			_px(foot, s, 2.4, by - 0.8 + raise, 2.8, 1.6, IRON)
		elif garment == "ronin_cloak":
			_px(foot, s, -3.5, by, 7.0, 6.2, INK)
			_px(foot, s, -2.5, by + 0.8, 5.0, 4.5, tunic)
			_px(foot, s, -2.8, by + 0.8, 5.6, 2.2, tunic.darkened(0.22))
			_px(foot, s, -0.5, by + 2.0, 1.2, 1.0, accent)
			# Watchman warm lantern
			_px(foot, s, 3.4, by + 1.8, 2.4, 3.2, INK)
			_px(foot, s, 3.8, by + 2.4, 1.6, 2.0, GOLD)
		elif garment == "monk_robe":
			_px(foot, s, -3.0, by, 6.0, 6.4, INK)
			_px(foot, s, -2.0, by + 0.8, 4.0, 4.8, tunic)
			_px(foot, s, -1.8, by + 1.2, 1.5, 1.5, accent)
			_px(foot, s, -0.2, by + 2.6, 1.8, 1.5, accent)
			_px(foot, s, 3.3, by + 1.5, 0.9, 7.5, BROWN_HI)
		elif garment == "haori_elder":
			_px(foot, s, -3.2, by, 6.4, 6.0, INK)
			_px(foot, s, -2.2, by + 0.9, 4.4, 4.2, tunic)
			_px(foot, s, -0.8, by + 0.9, 1.6, 4.2, WHITE)
			_px(foot, s, -1.2, by + 2.8, 2.4, 0.9, OCHRE)
			_px(foot, s, 3.2, by + 1.2, 2.4, 2.0, WHITE)
			_px(foot, s, 3.6, by + 1.6, 1.6, 0.9, VERMILION_HI)
		else:
			_px(foot, s, -3.0, by, 6.0, 6.0, INK)
			_px(foot, s, -2.0, by + 0.9, 4.0, 4.0, tunic)
			_px(foot, s, -2.0, by + 3.0, 4.0, 1.0, accent)
		hy = by - 4.1
		_px(foot, s, -2.5, hy, 5.0, 4.8, INK)
		_px(foot, s, -1.5, hy + 0.9, 3.0, 3.0, skin)
		if not masked:
			_px(foot, s, 0.5, hy + 1.8, 0.8, 0.8, INK)
		if is_elder:
			_px(foot, s, -1.6, hy, 3.2, 1.0, SILVER_HAIR)

	if reacting:
		var wave := -1.0 if sin(elapsed * 13.0) > 0.0 else 0.0
		_px(foot, s, 2.4, by - 1.2 + wave, 1.4, 2.2, skin)

	# Headwear / hairpiece
	match hat:
		"kasa":
			_px(foot, s, -4.2, hy, 8.4, 1.8, INK)
			_px(foot, s, -3.2, hy - 1.0, 6.4, 1.8, STRAW)
			_px(foot, s, -1.1, hy - 2.0, 2.2, 1.1, STRAW)
		"headband":
			_px(foot, s, -2.0, hy + 0.9, 4.0, 0.9, WHITE)
		"bun":
			_px(foot, s, -1.2, hy - 1.5, 2.6, 1.9, INK)
		"hairpin":
			_px(foot, s, -1.2, hy - 1.5, 2.6, 1.9, INK)
			_px(foot, s, -1.8, hy - 1.0, 1.6, 0.9, GOLD)
			_px(foot, s, 1.0, hy - 1.5, 1.4, 1.4, VERMILION_HI)
		"ribbon":
			_px(foot, s, -1.5, hy - 1.0, 3.0, 1.4, INK)
			_px(foot, s, -2.3, hy, 1.4, 2.2, VERMILION_HI)
		"elder_beard":
			_px(foot, s, 0.4, hy + 3.0, 2.0, 2.0, SILVER_HAIR)
			_px(foot, s, -1.6, hy - 1.0, 3.2, 1.4, SILVER_HAIR)
		"elder_bun":
			_px(foot, s, -1.2, hy - 1.5, 2.6, 1.5, SILVER_HAIR)
		"child_bob":
			_px(foot, s, -2.0, hy, 4.0, 1.4, INK)
