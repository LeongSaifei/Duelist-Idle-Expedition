extends Node2D
## Unified 100% pixel-native roadside micro-scenery & animated campfires matching all 10 ukiyo-e biomes.
## Replaces legacy high-res roadside.png / scenery.png sprites cleanly.
var view: Control
var foreground := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _draw_pixel_campfire(at: Vector2, time: float) -> void:
	var p := at.round()
	var flick := sin(time * 8.2 + at.x * 0.1)
	var tall := 1.0 if flick > 0.15 else 0.0
	# Soft warm ground bounce around the fire
	draw_rect(Rect2(p + Vector2(-10, -2), Vector2(21, 5)), Color(1.0, 0.68, 0.24, 0.16 + 0.06 * absf(flick)))
	draw_rect(Rect2(p + Vector2(-6, -1), Vector2(13, 3)), Color(0.24, 0.16, 0.10, 0.42))
	# Crossed pixel logs
	draw_rect(Rect2(p + Vector2(-5, -2), Vector2(10, 2)), Color("5c3d26"))
	draw_rect(Rect2(p + Vector2(-4, -3), Vector2(8, 2)), Color("7a5234"))
	draw_rect(Rect2(p + Vector2(-3, -1), Vector2(6, 1)), Color("3d2616"))
	# 3-layer pixel flame (ember red -> gold -> bright core)
	draw_rect(Rect2(p + Vector2(-3, -6 - tall), Vector2(6, 4 + tall)), Color("d95428"))
	draw_rect(Rect2(p + Vector2(-2, -8 - tall), Vector2(4, 5 + tall)), Color("f59b32"))
	draw_rect(Rect2(p + Vector2(-1, -7), Vector2(2, 4)), Color("fff0a6"))
	if flick > 0.25:
		draw_rect(Rect2(p + Vector2(0, -10), Vector2(1, 2)), Color("ffca52"))
	# Gentle rising pixel smoke motes
	for puff in range(3):
		var age := fmod(time * 0.28 + float(puff) * 0.33, 1.0)
		var dx := roundf(sin(age * 4.2 + float(puff) * 1.9) * 3.0 + age * 5.0)
		var dy := roundf(-11.0 - age * 20.0)
		var a := (1.0 - age) * 0.22
		draw_rect(Rect2(p + Vector2(dx - 1, dy), Vector2(3, 2)), Color(0.82, 0.80, 0.76, a))

func _draw_biome_waymarker(at: Vector2, reg: int, time: float, variant: int) -> void:
	var p := at.round()
	# Contact shadow
	draw_rect(Rect2(p + Vector2(-5, 0), Vector2(11, 2)), Color(0.08, 0.07, 0.08, 0.24))
	match reg:
		0:
			# 风林：袖珍石灯笼 + 落樱草丛
			draw_rect(Rect2(p + Vector2(-3, -2), Vector2(7, 2)), Color("7f7b70"))
			draw_rect(Rect2(p + Vector2(-1, -8), Vector2(3, 6)), Color("9e988a"))
			draw_rect(Rect2(p + Vector2(-2, -12), Vector2(5, 4)), Color("8f8a7c"))
			draw_rect(Rect2(p + Vector2(-1, -11), Vector2(3, 2)), Color("f6d482"))
			draw_rect(Rect2(p + Vector2(-4, -14), Vector2(9, 2)), Color("6d6a5f"))
			draw_rect(Rect2(p + Vector2(-1, -15), Vector2(3, 1)), Color("8f8a7c"))
			draw_rect(Rect2(p + Vector2(5, -2), Vector2(2, 2)), Color("f2a5b6"))
		1:
			# 秋原：古道木桩 + 摇曳芒草
			var sway := roundf(sin(time * 2.2 + at.x * 0.05))
			draw_rect(Rect2(p + Vector2(-2, -11), Vector2(3, 11)), Color("6e4b2e"))
			draw_rect(Rect2(p + Vector2(-1, -11), Vector2(1, 11)), Color("966942"))
			draw_rect(Rect2(p + Vector2(-3, -12), Vector2(5, 2)), Color("523620"))
			draw_rect(Rect2(p + Vector2(3, -5), Vector2(1, 5)), Color("9e8850"))
			draw_rect(Rect2(p + Vector2(3 + sway, -8), Vector2(2, 3)), Color("e6cfa0"))
		2:
			# 古迹：月夜暖光石灯笼
			var glow := 0.82 + 0.18 * sin(time * 3.4 + at.x * 0.08)
			draw_rect(Rect2(p + Vector2(-8, -17), Vector2(17, 13)), Color(1.0, 0.78, 0.34, 0.15 * glow))
			draw_rect(Rect2(p + Vector2(-3, -2), Vector2(7, 2)), Color("556178"))
			draw_rect(Rect2(p + Vector2(-1, -9), Vector2(3, 7)), Color("6c7992"))
			draw_rect(Rect2(p + Vector2(-2, -13), Vector2(5, 4)), Color("556178"))
			draw_rect(Rect2(p + Vector2(-1, -12), Vector2(3, 2)), Color(1.0, 0.88, 0.48, glow))
			draw_rect(Rect2(p + Vector2(-4, -15), Vector2(9, 2)), Color("3f4a60"))
			draw_rect(Rect2(p + Vector2(-1, -16), Vector2(3, 1)), Color("6c7992"))
		3:
			# 苇泽：细长摇曳像素芦苇簇
			var sway := roundf(sin(time * 2.8 + at.x * 0.06))
			for dx in [-3, 0, 3]:
				var h := 11 if dx == 0 else 8
				draw_rect(Rect2(p + Vector2(dx, -h), Vector2(1, h)), Color("3b5949"))
				draw_rect(Rect2(p + Vector2(dx + sway, -h - 3), Vector2(2, 3)), Color("cbb686"))
		4:
			# 菌窟：荧光青蘑菇簇
			var glow := 0.78 + 0.22 * sin(time * 2.5 + at.x * 0.07)
			draw_rect(Rect2(p + Vector2(-7, -12), Vector2(15, 11)), Color(0.32, 0.94, 0.80, 0.16 * glow))
			draw_rect(Rect2(p + Vector2(-1, -5), Vector2(2, 5)), Color("d4e2d8"))
			draw_rect(Rect2(p + Vector2(-4, -9), Vector2(8, 4)), Color("369e8a"))
			draw_rect(Rect2(p + Vector2(-3, -10), Vector2(6, 2)), Color("6eead0"))
			draw_rect(Rect2(p + Vector2(4, -3), Vector2(1, 3)), Color("d4e2d8"))
			draw_rect(Rect2(p + Vector2(3, -5), Vector2(3, 2)), Color("55d2b8"))
		5:
			# 晶洞：淡青水晶簇
			var glow := 0.78 + 0.22 * sin(time * 3.1 + at.x * 0.09)
			draw_rect(Rect2(p + Vector2(-7, -13), Vector2(15, 12)), Color(0.50, 0.84, 1.0, 0.16 * glow))
			draw_rect(Rect2(p + Vector2(-1, -11), Vector2(3, 11)), Color("4e9ad8"))
			draw_rect(Rect2(p + Vector2(0, -12), Vector2(1, 10)), Color("b8ebff"))
			draw_rect(Rect2(p + Vector2(-4, -7), Vector2(2, 7)), Color("3c7eb8"))
			draw_rect(Rect2(p + Vector2(3, -8), Vector2(2, 8)), Color("68b8ec"))
		6, 7:
			# 霜林 / 雪岭：朱顶雪路木桩
			draw_rect(Rect2(p + Vector2(-2, -11), Vector2(3, 11)), Color("5c4230"))
			draw_rect(Rect2(p + Vector2(-2, -13), Vector2(3, 2)), Color("c43e2e"))
			draw_rect(Rect2(p + Vector2(-2, -14), Vector2(3, 1)), Color("f4f8fc"))
			draw_rect(Rect2(p + Vector2(-4, -1), Vector2(8, 2)), Color("eaf2f8"))
		_:
			# 玄岩 / 灰烬：铁篝火架（带跳动火苗）
			var flick := 1.0 if sin(time * 7.5 + at.x * 0.1) > 0.0 else 0.0
			draw_rect(Rect2(p + Vector2(-8, -16), Vector2(17, 13)), Color(1.0, 0.56, 0.18, 0.16))
			draw_rect(Rect2(p + Vector2(-2, -8), Vector2(4, 8)), Color("383234"))
			draw_rect(Rect2(p + Vector2(-4, -10), Vector2(8, 3)), Color("4a4142"))
			draw_rect(Rect2(p + Vector2(-2, -13 - flick), Vector2(4, 3 + flick)), Color("eb6428"))
			draw_rect(Rect2(p + Vector2(-1, -13), Vector2(2, 2)), Color("ffd970"))

func _draw_ground() -> void:
	var time: float = view._clock
	for marker in view.markers:
		var index := int(marker.get_meta("route_index", 0))
		# Place one delicate biome-native pixel waymarker midway beside alternating stages,
		# well clear of the landmark's footprint so stage icons always breathe cleanly.
		if index % 2 == 0:
			continue
		var at: Vector2 = marker.position + marker.foot()
		var reg: int = view.biomes.dominant(marker.world_x)
		_draw_biome_waymarker(at + Vector2(82.0, 2.0), reg, time, index)

func _draw_air() -> void:
	var time: float = view._clock
	for marker in view.markers:
		if marker.landmark_kind() != "camp" or not bool(marker.entry.get("available", false)):
			continue
		var at: Vector2 = marker.position + marker.foot() + Vector2(68.0, 1.0)
		_draw_pixel_campfire(at, time)

func _draw() -> void:
	if not is_instance_valid(view) or view.locations.is_empty() or view.background != null:
		return
	if foreground:
		_draw_air()
	else:
		_draw_ground()
