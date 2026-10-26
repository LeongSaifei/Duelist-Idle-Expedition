extends Control
## Original procedural pixel art: no third-party sprites or game assets.
const Typography = preload("res://scripts/views/typography.gd")
const Data = preload("res://scripts/models/game_data.gd")
var model: RefCounted
var time := 0.0
var popups: Array = []
var flash := {}
var compact := false
var reduce_motion := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func connect_model(value: RefCounted) -> void:
	model = value
	model.hit.connect(_on_hit)

func _on_hit(side: String, index: int, amount: int, special: bool) -> void:
	popups.append({"side": side, "index": index, "amount": amount, "special": special, "life": 0.9})
	flash[side + str(index)] = 0.16

func _process(delta: float) -> void:
	if not reduce_motion:
		time += delta
	for item in popups:
		item.life -= delta
	popups = popups.filter(func(p): return p.life > 0)
	for key in flash.keys():
		flash[key] -= delta
		if flash[key] <= 0:
			flash.erase(key)
	queue_redraw()

func _rect(x: float, y: float, w: float, h: float, color: String) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), w, h), Color(color))

func _poly(points: Array, color: String) -> void:
	draw_colored_polygon(PackedVector2Array(points), Color(color))

func _text(pos: Vector2, value: String, color := "e9e7d5", font_size := 14) -> void:
	var spec: Dictionary = Typography.ROLES[Typography.role_for_size(font_size)]
	draw_string(spec.font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, spec.size, Color(color))

func _draw() -> void:
	if model == null or size.x < 1 or size.y < 1:
		return
	var w := size.x
	var h := size.y
	var ground := h * (0.56 if compact else 0.70)
	var region := int(model.state.region)
	var skies := ["8bb5b3", "c6b19b", "7d89a5"]
	var far_colors := ["6b9192", "9f9285", "646b89"]
	var near_colors := ["446f72", "847867", "494f6d"]
	draw_rect(Rect2(Vector2.ZERO, size), Color(skies[region]))
	_rect(0, ground * 0.7, w, h, ["abc2aa", "c9b495", "8e91ab"][region])
	draw_circle(Vector2(w * 0.70, h * 0.23), 29, Color("f0d5a0"))
	_rect(w * 0.7 - 37, h * 0.23 + 7, 74, 5, skies[region])
	for i in range(7):
		var cx := fposmod(i * 213.0 - time * 2.0, w + 170) - 85
		_cloud(cx, 24 + (i % 3) * 25)
	for i in range(8):
		var x := i * w / 6 - 90
		_poly([Vector2(x, ground), Vector2(x + 120, h * (0.19 + 0.07 * (i % 3))), Vector2(x + 280, ground)], far_colors[region])
	for i in range(10):
		var x := i * 150.0 - 25
		_poly([Vector2(x, ground + 20), Vector2(x + 75, h * (0.40 + 0.06 * (i % 2))), Vector2(x + 165, ground + 20)], near_colors[region])
	for i in range(15):
		_tree(Vector2(i * 99 + 15, ground + 3), 0.5 + (i % 3) * 0.15, near_colors[region], "385957")
	_rect(0, ground, w, h - ground, ["56745b", "9a845f", "54576d"][region])
	_rect(0, ground + 4, w, 7, ["7c996c", "bca373", "787990"][region])
	_rect(0, ground + 30, w, 39, ["b8a580", "c4ac84", "9b93a0"][region])
	_rect(0, ground + 65, w, 4, "776f58")
	for i in range(70):
		var x := float((i * 97 + 33) % maxi(1, int(w)))
		var y := ground + 34 + (i * 11 % 31)
		_rect(x, y, 7 + i % 6, 2, ["a28f6b", "b29974", "847b91"][region])
	for i in range(50):
		var x := float((i * 131 + 47) % maxi(1, int(w)))
		var y := ground + 77 + (i * 19 % maxi(1, int(h - ground - 75)))
		_rect(x, y, 3, 5, ["89a472", "c3a46f", "7e8298"][region])
		_rect(x + 4, y + 2, 3, 3, ["89a472", "c3a46f", "7e8298"][region])
	_camp(Vector2(45, ground + 28))
	for i in range(model.allies.size()):
		var unit: Dictionary = model.allies[i]
		var pos := _unit_position("allies", i)
		if unit.health > 0:
			pos.y += sin(time * 3 + i) * 2
		_human(pos, str(unit.id), unit.health <= 0, flash.has("allies" + str(i)))
		_health_bar(pos + Vector2(-23, 13), float(unit.health) / unit.hp, 46, "9fca89")
		_text(pos + Vector2(-22, 39), Data.hero(unit.id).job, "f7efda", 13)
	for i in range(model.enemies.size()):
		var unit: Dictionary = model.enemies[i]
		var pos := _unit_position("enemies", i)
		if unit.health > 0:
			pos.y += sin(time * 2.5 + i) * 3
		_enemy(pos, unit.id == "boss", region, unit.health <= 0, flash.has("enemies" + str(i)))
		_health_bar(pos + Vector2(-25, 13), float(unit.health) / unit.hp, 50, "e4a084")
	for popup in popups:
		var pos := _unit_position(popup.side, popup.index) + Vector2(-15, -66 - (1.0 - popup.life) * 40)
		var color := "c8f5ae" if popup.amount <= 0 else ("ffe09a" if popup.special else "ffffff")
		_text(pos, ("+" if popup.amount <= 0 else "−") + str(absi(popup.amount)), color, 23 if popup.special else 18)
	# Small foreground details anchor the scene without external textures.
	for i in range(8):
		var x := i * 171 + 50
		_rect(x, h - 11, 11, 5, "40584a")
		_rect(x + 3, h - 16, 6, 5, "6c8770")
	_text(Vector2(23, 30), "旅团营地", "203b3c", 15)
	_text(Vector2(23, 50), "CAMP  /  LV.%02d" % int(model.state.camp), "365759", 11)
	var label: String = Data.REGIONS[region].boss if model.enemies.size() == 1 else Data.REGIONS[region].enemy
	_text(Vector2(w - 200, 31), label, "243940", 15)
	if not model.running:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.1, 0.13, 0.28))
		_text(Vector2(w * 0.5 - 70, h * 0.43), "远征已暂停", "fff0cf", 26)

func _unit_position(side: String, index: int) -> Vector2:
	var w := size.x
	var y := size.y * (0.56 if compact else 0.70) + 36
	if side == "allies":
		return Vector2(w * 0.52 - index * w * 0.067, y - (index % 2) * 9)
	return Vector2(w * 0.72 + index * w * 0.077, y - (index % 2) * 8)

func _cloud(x: float, y: float) -> void:
	_rect(x, y, 63, 8, "d8ddc7")
	_rect(x + 16, y - 9, 33, 10, "d8ddc7")

func _tree(pos: Vector2, scale_factor: float, color: String, dark: String) -> void:
	draw_set_transform(pos, 0, Vector2.ONE * scale_factor)
	_rect(-4, -58, 8, 65, "605d4a")
	_poly([Vector2(-32, -25), Vector2(0, -110), Vector2(32, -25)], dark)
	_poly([Vector2(-26, -45), Vector2(0, -117), Vector2(26, -45)], color)
	draw_set_transform(Vector2.ZERO)

func _camp(pos: Vector2) -> void:
	draw_set_transform(pos, 0, Vector2.ONE * (0.8 if compact else 1.0))
	_rect(1, -58, 114, 61, "7d6851")
	_rect(7, -52, 100, 53, "ad9770")
	_rect(22, -49, 8, 49, "716047")
	_rect(87, -49, 8, 49, "716047")
	_poly([Vector2(-12, -55), Vector2(54, -108), Vector2(127, -55)], "304e51")
	_poly([Vector2(-15, -63), Vector2(54, -116), Vector2(130, -63)], "456f6b")
	_rect(5, -65, 110, 6, "639181")
	_rect(47, -38, 24, 40, "423f36")
	_rect(12, -33, 22, 21, "f2c57a")
	_rect(19, -33, 4, 21, "7d6851")
	_rect(13, -26, 21, 3, "7d6851")
	_rect(94, -93, 11, 27, "8e8068")
	_rect(115, -29, 26, 30, "866547")
	_rect(115, -23, 26, 4, "b59a6e")
	_rect(116, -10, 26, 3, "b59a6e")
	_rect(150, -75, 4, 75, "675c47")
	_poly([Vector2(154, -74), Vector2(182, -66), Vector2(154, -51)], "d2aa67")
	for i in range(3):
		var height := fposmod(time * 11 + i * 15, 50)
		draw_rect(Rect2(95 + sin(time + i) * 5, -100 - height, 9 + i * 3, 7), Color(0.88, 0.88, 0.80, 0.3 * (1 - height / 50)))
	draw_set_transform(Vector2.ZERO)

func _human(pos: Vector2, id: String, dead: bool, highlight: bool) -> void:
	var tint := Color(Data.hero(id).color)
	if dead:
		tint = Color("606b6d")
	if highlight:
		tint = Color("fff1d5")
	draw_set_transform(pos, 0, Vector2(2, 2))
	draw_ellipse_shadow(Vector2(0, 2), 15)
	if dead:
		_rect(-10, -7, 20, 6, "616968")
	else:
		_rect(-8, -15, 6, 15, "263944")
		_rect(3, -15, 6, 15, "263944")
		_rect(-10, -2, 8, 3, "353c39")
		_rect(3, -2, 9, 3, "353c39")
		draw_rect(Rect2(-10, -27, 19, 18), tint.darkened(0.2))
		draw_rect(Rect2(-7, -27, 14, 14), tint)
		_rect(-8, -36, 16, 12, "e3ba8c")
		_rect(-9, -39, 17, 7, "594b43")
		_rect(3, -32, 3, 3, "283b40")
		_rect(-9, -12, 19, 3, "b58f60")
		if id in ["knight", "warden"]:
			draw_rect(Rect2(-10, -41, 20, 8), tint.lightened(0.2))
			_rect(13, -33, 3, 28, "dfded0")
			_rect(9, -10, 11, 3, "d3b375")
			draw_rect(Rect2(-16, -23, 11, 16), tint.darkened(0.25))
			_rect(-12, -21, 3, 12, "dfd0a3")
		elif id == "ranger":
			draw_rect(Rect2(-11, -41, 20, 7), tint)
			_rect(-15, -35, 25, 4, "6c945c")
			draw_arc(Vector2(10, -19), 14, -1.3, 1.3, 8, Color("d9b57b"), 2)
			draw_line(Vector2(14, -33), Vector2(14, -6), Color("ebe0ba"))
		elif id in ["cleric", "mage"]:
			draw_rect(Rect2(-10, -17, 20, 15), tint.darkened(0.1))
			_rect(14, -36, 3, 37, "8b6d50")
			_rect(11, -40, 9, 9, "e6dba0" if id == "cleric" else "d1b9ee")
			if id == "mage":
				_poly([Vector2(-12, -37), Vector2(-2, -54), Vector2(9, -37)], "8574a7")
				_rect(-15, -39, 26, 4, "9b85bd")
		else:
			draw_rect(Rect2(-10, -41, 19, 9), tint.darkened(0.3))
			_rect(12, -21, 4, 16, "d5dfdf")
	draw_set_transform(Vector2.ZERO)

func draw_ellipse_shadow(pos: Vector2, radius: float) -> void:
	draw_rect(Rect2(pos.x - radius, pos.y - 2, radius * 2, 5), Color(0.12, 0.2, 0.22, 0.3))

func _enemy(pos: Vector2, boss: bool, region: int, dead: bool, highlight: bool) -> void:
	draw_set_transform(pos, 0, Vector2.ONE * (3 if boss else 2))
	draw_ellipse_shadow(Vector2(0, 2), 17)
	var color: String = ["85ae79", "c39d71", "9b92b8"][region]
	if highlight:
		color = "fff0d0"
	if dead:
		_rect(-12, -4, 26, 4, "707665")
	elif boss:
		_rect(-14, -35, 28, 35, "716f58")
		_rect(-18, -39, 36, 25, color)
		_rect(-25, -29, 9, 23, "65755a")
		_rect(17, -29, 9, 23, "65755a")
		_rect(-10, -6, 8, 11, "555e50")
		_rect(4, -6, 8, 11, "555e50")
		_rect(-11, -29, 7, 5, "f4d58b")
		_rect(5, -29, 7, 5, "f4d58b")
		_rect(-7, -18, 14, 4, "455854")
		_rect(-14, -49, 6, 12, "697c59")
		_rect(7, -49, 6, 12, "697c59")
	else:
		_rect(-16, -17, 32, 16, color)
		_rect(-12, -25, 23, 12, color)
		_rect(-6, -29, 10, 5, color)
		_rect(-17, -5, 35, 5, "5c7e65" if region == 0 else "766c79")
		_rect(-8, -18, 4, 5, "263e43")
		_rect(5, -18, 4, 5, "263e43")
		_rect(-9, -22, 4, 3, "d8e5bc")
		_rect(-2, -9, 6, 2, "49634e")
	draw_set_transform(Vector2.ZERO)

func _health_bar(pos: Vector2, ratio: float, width: float, color: String) -> void:
	draw_rect(Rect2(pos - Vector2(2, 2), Vector2(width + 4, 7)), Color("253e40"))
	draw_rect(Rect2(pos, Vector2(width * clampf(ratio, 0, 1), 3)), Color(color))
