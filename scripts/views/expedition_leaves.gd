extends Node2D
## Per-region atmospheric weather & extreme climate particle layer:
## sakura, autumn wind-maples, night fireflies, EXTREME torrential rain + splashes,
## EXTREME bioluminescent spore clouds, EXTREME crystal sparkles, winter snow,
## EXTREME howling alpine blizzard, EXTREME volcanic ember/ash storms & burning fortress firestorm.
var view: Control

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 127.1 + salt * 311.7) * 43758.5453, 1.0)

func _draw() -> void:
	if view == null or view.background != null or view.locations.is_empty():
		return
	var w := view.size.x
	var h := view.size.y
	if w < 16.0 or h < 16.0:
		return
	var time: float = view._clock
	var compact := h < 210.0
	var count := 36 if compact else 260

	for idx in count:
		var r1 := _hash(idx, 1.0)
		var r2 := _hash(idx, 2.0)
		var r3 := _hash(idx, 3.0)
		var phase := float(idx)
		var base_x := fposmod(r1 * (w + 120.0) - view.scroll_offset * (0.14 + r2 * 0.28), w + 120.0) - 60.0
		var region: int = view.biomes.dominant(base_x + view.scroll_offset)
		var climate: String = str(view.biomes.region(region).get("climate", "sakura"))

		match climate:
			"rain":
				# EXTREME torrential monsoon downpour: 240 heavy slanted rain streaks + crisp storm contrast + rapid splashes!
				if idx >= 240:
					continue
				var near := (idx % 4 == 0)
				var mid := (idx % 4 == 1 or idx % 4 == 2)
				var speed := (1.55 if near else (1.15 if mid else 0.85)) + r2 * 0.55
				var age := fposmod(time * speed + r3, 1.0)
				var sx := fposmod(base_x - age * (205.0 if near else 140.0) - time * 34.0, w + 100.0) - 50.0
				var sy := age * (h + 64.0) - 32.0
				var len_y := 34.0 if near else (22.0 if mid else 14.0)
				var len_x := -11.5 if near else (-7.2 if mid else -4.2)
				var p0 := Vector2(sx, sy).round()
				var p1 := Vector2(sx + len_x, sy + len_y).round()
				if near:
					draw_line(p0 + Vector2(1, 0), p1 + Vector2(1, 0), Color(0.18, 0.28, 0.32, 0.36), 1.4)
				var col := Color(0.92, 0.99, 1.0, 0.82 if near else (0.56 if mid else 0.34))
				draw_line(p0, p1, col, 1.6 if near else 1.2)
				if idx % 3 == 0 and sy > h * 0.54 and sy < h * 0.96:
					var sp := fposmod(time * 3.4 + phase * 0.31, 1.0)
					if sp < 0.42:
						var splash_a := (1.0 - sp / 0.42) * 0.62
						draw_rect(Rect2(p1.x - 4.0, p1.y, 9.0, 1.0), Color(0.94, 0.99, 1.0, splash_a))
						draw_rect(Rect2(p1.x - 2.0, p1.y - 1.0, 5.0, 1.0), Color(0.98, 1.0, 1.0, splash_a * 0.80))

			"fireflies":
				# Enchanted night ruins: rich swarms of pulsing golden-lime fireflies!
				if idx >= 68:
					continue
				var drift_x := base_x + sin(time * (0.45 + r2 * 0.35) + phase * 1.9) * 32.0 + time * (4.5 * (r3 - 0.5))
				drift_x = fposmod(drift_x, w + 40.0) - 20.0
				var fy := h * (0.20 + r2 * 0.68) + cos(time * (0.55 + r1 * 0.3) + phase) * 16.0
				var pulse := 0.28 + 0.72 * pow(0.5 + 0.5 * sin(time * (1.8 + r3 * 1.6) + phase * 2.3), 1.4)
				var p := Vector2(drift_x, fy).round()
				var big := (idx % 4 == 0)
				draw_rect(Rect2(p - Vector2(5 if big else 4, 5 if big else 4), Vector2(11 if big else 9, 11 if big else 9)), Color(0.98, 0.88, 0.36, 0.22 * pulse))
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Color(1.0, 0.92, 0.48, 0.52 * pulse))
				draw_rect(Rect2(p, Vector2(2, 2)), Color(1.0, 0.99, 0.86, 0.98 * pulse))

			"spores":
				# EXTREME bioluminescent cavern miasma: dense rising emerald & toxic-gold spore clouds!
				if idx >= 116:
					continue
				var age := fposmod(time * (0.05 + r2 * 0.04) + r3, 1.0)
				var sx := fposmod(base_x + sin(age * 9.0 + phase) * 24.0, w + 40.0) - 20.0
				var sy := h * (1.04 - age * 0.94)
				var pulse := 0.50 + 0.50 * sin(time * 2.4 + phase * 1.7)
				var p := Vector2(sx, sy).round()
				var is_gold := (idx % 5 == 0)
				var big := (idx % 6 == 0)
				var halo := Color(0.98, 0.88, 0.42, 0.28 * pulse) if is_gold else Color(0.24, 0.98, 0.82, 0.30 * pulse)
				var core := Color(1.0, 0.96, 0.72, 0.95 * pulse) if is_gold else Color(0.76, 1.0, 0.94, 0.95 * pulse)
				if big:
					draw_rect(Rect2(p - Vector2(5, 5), Vector2(11, 11)), Color(halo.r, halo.g, halo.b, halo.a * 0.65))
					draw_rect(Rect2(p - Vector2(3, 3), Vector2(7, 7)), halo)
					draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), core)
				else:
					draw_rect(Rect2(p - Vector2(3, 3), Vector2(7, 7)), halo)
					draw_rect(Rect2(p, Vector2(2, 2)), core)

			"glints":
				# EXTREME crystal cavern resonance: prismatic starlight cross-glints & floating ice-cyan shards!
				if idx >= 104:
					continue
				var age := fposmod(time * (0.04 + r2 * 0.03) + r3, 1.0)
				var sx := fposmod(base_x + sin(time * 0.7 + phase) * 14.0, w + 40.0) - 20.0
				var sy := h * (0.10 + r2 * 0.80) - age * 36.0
				var spark := 0.25 + 0.75 * pow(0.5 + 0.5 * sin(time * (2.6 + r1 * 2.0) + phase * 3.1), 2.0)
				var p := Vector2(sx, sy).round()
				var violet := (idx % 5 == 0)
				var ray_col := Color(0.78, 0.66, 1.0, 0.72 * spark) if violet else Color(0.68, 0.92, 1.0, 0.72 * spark)
				if idx % 3 == 0:
					draw_rect(Rect2(p - Vector2(4, 0), Vector2(9, 1)), ray_col)
					draw_rect(Rect2(p - Vector2(0, 4), Vector2(1, 9)), ray_col)
					draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color(0.97, 0.99, 1.0, 0.98 * spark))
				else:
					draw_rect(Rect2(p - Vector2(1, 1), Vector2(4, 4)), Color(ray_col.r, ray_col.g, ray_col.b, 0.25 * spark))
					draw_rect(Rect2(p, Vector2(2, 2)), Color(0.84, 0.96, 1.0, 0.62 + 0.35 * spark))

			"snow":
				# Crisp layered winter snowfall across Frostwood
				if idx >= 104:
					continue
				var age := fposmod(time * (0.09 + r2 * 0.07) + r3, 1.0)
				var sx := fposmod(base_x + sin(age * 9.0 + phase) * 20.0 - time * 18.0, w + 40.0) - 20.0
				var sy := age * (h + 24.0) - 12.0
				var p := Vector2(sx, sy).round()
				var big := (idx % 3 == 0)
				var a := (0.92 if big else 0.72) * smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.92, 1.0, age))
				if big:
					draw_rect(Rect2(p + Vector2(1, 1), Vector2(3, 3)), Color(0.42, 0.52, 0.66, a * 0.36))
					draw_rect(Rect2(p - Vector2(1, 0), Vector2(4, 2)), Color(0.94, 0.98, 1.0, a * 0.78))
					draw_rect(Rect2(p, Vector2(2, 2)), Color(1.0, 1.0, 1.0, a))
				else:
					draw_rect(Rect2(p + Vector2(1, 1), Vector2(2, 2)), Color(0.45, 0.55, 0.68, a * 0.30))
					draw_rect(Rect2(p, Vector2(2, 2)), Color(0.97, 0.99, 1.0, a))

			"blizzard":
				# EXTREME howling alpine blizzard: 260 fierce slanted snow-squalls with icy-slate contrast shadows!
				var near := (idx % 5 == 0)
				var streak := (idx % 2 == 0)
				var speed := (0.38 if near else 0.26) + r2 * 0.20
				var age := fposmod(time * speed + r3, 1.0)
				var sx := fposmod(base_x - age * (520.0 if near else 380.0) + sin(age * 8.0 + phase) * 14.0, w + 120.0) - 60.0
				var sy := age * (h + 44.0) - 22.0
				var p := Vector2(sx, sy).round()
				if near:
					# Large fast-whipping foreground snow squall puff (reads vividly over both sky & white snow!)
					draw_rect(Rect2(p + Vector2(1, 2), Vector2(6, 4)), Color(0.32, 0.38, 0.56, 0.44))
					draw_rect(Rect2(p - Vector2(1, 0), Vector2(7, 3)), Color(0.94, 0.97, 1.0, 0.84))
					draw_rect(Rect2(p, Vector2(5, 3)), Color(1.0, 1.0, 1.0, 0.98))
				elif streak:
					# Fierce howling horizontal-diagonal snow-spray streak with subtle ice shadow
					var sl := 16.0 + r1 * 18.0
					var p1 := (p + Vector2(-sl, sl * 0.36)).round()
					draw_line(p + Vector2(0, 1), p1 + Vector2(0, 1), Color(0.34, 0.42, 0.60, 0.42), 1.6)
					draw_line(p, p1, Color(0.99, 0.98, 1.0, 0.90), 1.6)
				else:
					draw_rect(Rect2(p + Vector2(1, 1), Vector2(3, 3)), Color(0.30, 0.36, 0.54, 0.44))
					draw_rect(Rect2(p, Vector2(3, 3)), Color(1.0, 0.99, 1.0, 0.95))

			"embers", "fire_night":
				# EXTREME volcanic ash-rain & raging burning fortress firestorm!
				var is_night := (climate == "fire_night")
				var max_n := 190 if is_night else 152
				if idx >= max_n:
					continue
				var is_ash := (idx % 4 == 0)
				if is_ash:
					# Heavy drifting volcanic soot & charred ash flakes falling through heat
					var age := fposmod(time * (0.07 + r2 * 0.05) + r3, 1.0)
					var sx := fposmod(base_x + age * 110.0 + sin(age * 10.0 + phase) * 18.0, w + 60.0) - 30.0
					var sy := age * (h + 30.0) - 15.0
					var p := Vector2(sx, sy).round()
					var ash_col := Color(0.24, 0.20, 0.22, 0.72) if is_night else Color(0.76, 0.68, 0.64, 0.56)
					draw_rect(Rect2(p, Vector2(3, 2) if idx % 8 == 0 else Vector2(2, 2)), ash_col)
				else:
					# Fierce wind-whipped glowing ember sparks & fire-streaks rising from the inferno!
					var near := (idx % 5 == 1)
					var speed := (0.20 if is_night else 0.14) + r2 * 0.14
					var age := fposmod(time * speed + r3, 1.0)
					var sx := fposmod(base_x + sin(age * 9.0 + phase) * 26.0 + age * (145.0 if is_night else 85.0), w + 80.0) - 40.0
					var sy := h * (1.06 - age * 1.04)
					var p := Vector2(sx, sy).round()
					var fade := smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.74, 1.0, age))
					var flicker := 0.68 + 0.32 * sin(time * 11.0 + phase * 2.1)
					if near:
						# Sweeping wind-driven fire-spark streak
						draw_line(p, p + Vector2(-9, 6), Color(1.0, 0.42, 0.12, 0.55 * fade * flicker), 2.0)
						draw_rect(Rect2(p - Vector2(3, 3), Vector2(8, 8)), Color(1.0, 0.40, 0.12, 0.30 * fade * flicker))
						draw_rect(Rect2(p, Vector2(3, 2)), Color(1.0, 0.90, 0.46, 0.98 * fade * flicker))
					else:
						draw_rect(Rect2(p - Vector2(2, 2), Vector2(6, 6)), Color(0.98, 0.38, 0.12, 0.30 * fade * flicker))
						draw_rect(Rect2(p, Vector2(2, 2)), Color(1.0, 0.76, 0.24, 0.96 * fade * flicker))
						if is_night and idx % 3 == 1:
							draw_rect(Rect2(p, Vector2(1, 1)), Color(1.0, 0.98, 0.84, 0.98 * fade))

			"maple":
				# Vivid autumn highland wind carrying tumbling crimson & golden maple leaves!
				if idx >= 72:
					continue
				var age := fposmod(time * (0.08 + r2 * 0.05) + r3, 1.0)
				var sx := fposmod(base_x + age * 160.0 + sin(age * 11.0 + phase) * 24.0, w + 60.0) - 30.0
				var sy := age * (h + 24.0) - 12.0
				var p := Vector2(sx, sy).round()
				var flip := int(time * 3.5 + phase) % 2 == 0
				var col := Color(0.86, 0.26, 0.16, 0.90) if idx % 2 == 0 else Color(0.94, 0.62, 0.18, 0.88)
				draw_rect(Rect2(p, Vector2(5, 3) if flip else Vector2(3, 5)), col)
				draw_rect(Rect2(p + Vector2(1, 1), Vector2(1, 1)), Color(1.0, 0.88, 0.52, 0.92))

			_:
				# Default "sakura" (Ch0 Windwood): swirling spring sakura petals & sunlit pollen!
				if idx >= 64:
					continue
				var age := fposmod(time * (0.06 + r2 * 0.04) + r3, 1.0)
				var sx := fposmod(base_x + age * 105.0 + sin(age * 11.0 + phase) * 24.0, w + 40.0) - 20.0
				var sy := age * (h + 24.0) - 12.0
				var p := Vector2(sx, sy).round()
				var is_leaf := (idx % 4 == 0)
				var flip := int(time * 3.0 + phase) % 2 == 0
				if is_leaf:
					draw_rect(Rect2(p, Vector2(4, 2) if flip else Vector2(2, 4)), Color(0.36, 0.64, 0.38, 0.84))
				else:
					draw_rect(Rect2(p, Vector2(4, 3) if flip else Vector2(3, 3)), Color(0.96, 0.64, 0.74, 0.90))
					draw_rect(Rect2(p, Vector2(2, 1)), Color(1.0, 0.93, 0.95, 0.96))
