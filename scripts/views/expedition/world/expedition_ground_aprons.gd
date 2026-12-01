extends Node2D
## Subtle pixel-native ground pebbles & biome accents anchoring each stage plinth without clutter.
var view: Control
var front := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _draw() -> void:
	if not is_instance_valid(view) or view.background != null or view.locations.is_empty():
		return
	for marker in view.markers:
		var idx := int(marker.get_meta("route_index", 0))
		var reg: int = view.biomes.dominant(marker.world_x)
		var night := float(view.biomes.region(reg).get("night", 0.0))
		var at: Vector2 = (marker.position + marker.foot()).round()
		var pebble := Color("6e6250", 0.52)
		var accent := Color("d6a0a8", 0.65)
		match reg:
			0:
				pebble = Color("6b6250", 0.48)
				accent = Color("f2a8b8", 0.72)
			1:
				pebble = Color("7b5e3e", 0.50)
				accent = Color("d97a38", 0.68)
			2:
				pebble = Color("43516c", 0.55)
				accent = Color("869db8", 0.50)
			3:
				pebble = Color("4a5d54", 0.52)
				accent = Color("6f8d78", 0.60)
			4:
				pebble = Color("344d4c", 0.56)
				accent = Color("62d9c2", 0.68)
			5:
				pebble = Color("364a66", 0.56)
				accent = Color("7ec8f4", 0.72)
			6, 7:
				pebble = Color("8fa2b4", 0.50)
				accent = Color("f0f6fc", 0.75)
			8, 9:
				pebble = Color("3c3334", 0.60)
				accent = Color("ee823c", 0.68)
		if night > 0.5:
			pebble = pebble.darkened(0.18)
		if front:
			# Delicate 2px pixel stone/petal flecks tucked beside the front-right of the plinth
			var p := at + Vector2(36.0 if idx % 2 == 0 else -40.0, 4.0)
			draw_rect(Rect2(p, Vector2(4, 2)), pebble)
			draw_rect(Rect2(p + Vector2(6, 1), Vector2(2, 2)), accent)
		else:
			# Subtle rear-left pixel grass/stone tuft behind the plinth
			var p := at + Vector2(-42.0 if idx % 2 == 0 else 38.0, 0.0)
			draw_rect(Rect2(p, Vector2(5, 2)), pebble)
			draw_rect(Rect2(p + Vector2(2, -2), Vector2(2, 2)), accent)
