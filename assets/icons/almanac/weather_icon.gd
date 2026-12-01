@tool
extends RefCounted

const LunarIcons = preload("res://assets/icons/almanac/lunar_icons.gd")

var weather := 0
var night := false
var bright := false

const INK := Color("2e231b")
const GOLD := Color("d9a84a")
const GOLD_HI := Color("f3d886")
const MOON := Color("8ca0b5")
const MOON_HI := Color("d2dee8")
const CLOUD := Color("8aa1a0")
const CLOUD_HI := Color("cddad6")
const STORM := Color("556773")
const STORM_HI := Color("8295a3")
const RAIN := Color("4b8ca3")
const ICE := Color("76b5c2")
const ICE_HI := Color("d8f0f2")

static var _textures := {}
var _image: Image

static func has_icon(key: String) -> bool:
	if key == "teru_bozu_0":
		return true
	if key.begins_with("moon_phase_"):
		var phase := key.trim_prefix("moon_phase_")
		return phase.is_valid_int() and int(phase) in range(30)
	if key in ["season_0", "season_1", "season_2", "season_3"]:
		return true
	var number := key.trim_prefix("weather_")
	return key.begins_with("weather_") and number.is_valid_int() and int(number) in range(33)

static func icon_texture(key: String, surface: StringName, variant: StringName) -> Texture2D:
	if key == "teru_bozu_0" or key.begins_with("moon_phase_"):
		return icon_texture_at(key, 14 if key == "teru_bozu_0" else 12, surface, variant)
	if key.begins_with("season_"):
		return preload("res://assets/icons/almanac/season_emblem.gd").texture(int(key.trim_prefix("season_")))
	return texture_for(int(key.trim_prefix("weather_")), variant == &"night", surface not in [&"", &"light"])


static func icon_texture_at(key: String, size: int, surface: StringName, variant: StringName) -> Texture2D:
	if key == "teru_bozu_0":
		return LunarIcons.prayer(String(variant), size)
	var on_dark := surface not in [&"", &"light"]
	if key.begins_with("moon_phase_"):
		return LunarIcons.moon(int(key.trim_prefix("moon_phase_")), size, on_dark)
	if key.begins_with("season_"):
		return preload("res://assets/icons/almanac/season_emblem.gd").texture(int(key.trim_prefix("season_")), size)
	return texture_for(int(key.trim_prefix("weather_")), variant == &"night", on_dark, size)

static func texture_for(kind: int, at_night: bool, bright_ink: bool, size := 16) -> Texture2D:
	var key := Vector3i(kind, int(at_night) * 2 + int(bright_ink), size)
	if not _textures.has(key):
		var painter = new()
		painter.weather = kind
		painter.night = at_night
		painter.bright = bright_ink
		painter._image = Image.create(size, size, false, Image.FORMAT_RGBA8)
		painter._paint(size / 16.0, Vector2.ZERO)
		_textures[key] = ImageTexture.create_from_image(painter._image)
	return _textures[key]

static func clear_cache() -> void:
	_textures.clear()

static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)

func _px(x: int, y: int, w: int, h: int, col: Color, u: float, o: Vector2, raw := false) -> void:
	var start := Vector2i((o + Vector2(x, y) * u).round())
	var end := Vector2i((o + Vector2(x + w, y + h) * u).round())
	_image.fill_rect(Rect2i(start, (end - start).max(Vector2i.ONE)), col if raw else _ink(col))


func _ink(color: Color) -> Color:
	if not bright:
		return color
	if color == INK:
		return Color("522017")
	return color.lightened(0.55)

func _paint(u: float, o: Vector2) -> void:
	if u < 1.0 and weather in [2, 4, 5, 6, 7, 8, 10, 11, 15, 16, 20, 22, 23, 24, 26]:
		_paint_small_precipitation(u, o)
		return
	match weather:
		0:
			_sky_body(4, 4, true, u, o)
		1:
			_sky_body(1, 1, false, u, o)
			_cloud(3, 5, false, u, o)
		3:
			# Layered pixel light-mist bands
			for row in [[2, 3, 10], [4, 6, 10], [1, 9, 11], [3, 12, 10]]:
				_px(row[0], row[1], row[2], 2, INK, u, o)
				_px(row[0] + 1, row[1], row[2] - 2, 1, CLOUD_HI, u, o)
				_px(row[0] + 1, row[1] + 1, row[2] - 2, 1, CLOUD, u, o)
		13:
			# Dense Fog (浓雾): fuller layered cloud-bank veil spanning width
			for row in [[1, 2, 14], [2, 5, 13], [1, 8, 14], [2, 11, 13]]:
				_px(row[0], row[1], row[2], 3, INK, u, o)
				_px(row[0] + 1, row[1], row[2] - 2, 1, ICE_HI, u, o)
				_px(row[0] + 1, row[1] + 1, row[2] - 2, 1, CLOUD_HI, u, o)
				_px(row[0] + 1, row[1] + 2, row[2] - 2, 1, CLOUD, u, o)
		14:
			# Hoarfrost (寒霜): crisp 6-point crystalline frost star with distinct inner facets (avoid double-brightening on dark surfaces)
			var facet_dark := Color("5e8ca0") if bright else INK
			var facet_mid := Color("9bd6e8") if bright else ICE
			var facet_hi := Color("f2fbff") if bright else ICE_HI
			_px(7, 1, 2, 14, facet_dark, u, o, true)
			_px(1, 7, 14, 2, facet_dark, u, o, true)
			_px(7, 2, 2, 12, facet_hi, u, o, true)
			_px(2, 7, 12, 2, facet_hi, u, o, true)
			_px(4, 4, 8, 8, facet_mid, u, o, true)
			_px(5, 5, 6, 6, facet_dark, u, o, true)
			_px(6, 6, 4, 4, facet_hi, u, o, true)
			_px(7, 7, 2, 2, Color("ffffff"), u, o, true)
			for pt in [[3, 3], [12, 3], [3, 12], [12, 12], [6, 2], [9, 2], [6, 13], [9, 13], [2, 6], [13, 6], [2, 9], [13, 9]]:
				_px(pt[0], pt[1], 1, 1, facet_mid, u, o, true)
		15:
			# Sunshower (太阳雨 / 狐嫁雨): bright golden sun peeking above light cloud + sunlit drops
			_sky_body(1, 1, false, u, o)
			_cloud(3, 4, false, u, o)
			_drop(6, 12, u, o)
			_px(11, 12, 1, 2, GOLD_HI, u, o)
			_px(10, 13, 1, 1, GOLD, u, o)
		9:
			# Pixel swirling gale / typhoon
			_px(4, 2, 8, 2, STORM, u, o)
			_px(2, 4, 3, 2, STORM, u, o)
			_px(11, 4, 3, 2, STORM, u, o)
			_px(5, 5, 6, 2, STORM_HI, u, o)
			_px(3, 7, 3, 2, STORM_HI, u, o)
			_px(10, 7, 3, 2, STORM_HI, u, o)
			_px(7, 7, 2, 2, RAIN, u, o)
			_px(5, 9, 6, 2, STORM, u, o)
			_px(2, 10, 3, 2, STORM, u, o)
			_px(11, 10, 3, 2, STORM, u, o)
			_px(4, 12, 8, 2, STORM, u, o)
		12:
			# Overcast stacked pixel clouds
			_cloud(3, 1, false, u, o)
			_cloud(1, 5, true, u, o)
		17:
			# Rime (雾凇): frosted winter branch coated in bright pale-cyan ice crystals & hanging icicles
			var r_dark := Color("58859a") if bright else INK
			var r_mid := Color("94d4e8") if bright else ICE
			var r_hi := Color("f2fbff") if bright else ICE_HI
			# Angled dark twig spine
			_px(2, 11, 4, 2, r_dark, u, o, true)
			_px(5, 9, 4, 2, r_dark, u, o, true)
			_px(8, 7, 5, 2, r_dark, u, o, true)
			_px(6, 5, 2, 4, r_dark, u, o, true)
			# Sparkling frost rime puff along top of branches
			_px(2, 9, 5, 2, r_hi, u, o, true)
			_px(5, 7, 5, 2, r_hi, u, o, true)
			_px(8, 5, 6, 2, r_hi, u, o, true)
			_px(5, 3, 4, 2, r_hi, u, o, true)
			_px(3, 8, 3, 1, r_mid, u, o, true)
			_px(9, 4, 4, 1, r_mid, u, o, true)
			# Delicate crystal icicles hanging below twig
			_px(4, 13, 1, 2, r_mid, u, o, true)
			_px(8, 11, 1, 3, r_hi, u, o, true)
			_px(11, 9, 1, 3, r_mid, u, o, true)
		18:
			# Breezy / Clear Gale (晴风): sun/moon peeking above sweeping curled wind ribbons + drifting leaf
			_sky_body(1, 1, false, u, o)
			# Upper curling wind stream
			_px(4, 7, 8, 2, INK, u, o)
			_px(11, 5, 3, 3, INK, u, o)
			_px(5, 7, 7, 1, CLOUD_HI, u, o)
			_px(11, 6, 2, 1, CLOUD_HI, u, o)
			# Lower sweeping wind stream
			_px(2, 11, 10, 2, INK, u, o)
			_px(10, 12, 3, 2, INK, u, o)
			_px(3, 11, 9, 1, ICE_HI, u, o)
			_px(11, 13, 1, 1, CLOUD, u, o)
			# Tiny dancing breeze petal/leaf accent
			_px(13, 2, 2, 2, GOLD_HI, u, o)
		19:
			# Heatwave (酷暑): blazing radiant crimson-gold sun + shimmering heat waves below
			var hot := Color("d65a38")
			var hot_hi := Color("f5c85c")
			_px(7, 0, 2, 2, hot, u, o)
			_px(2, 5, 2, 2, hot, u, o)
			_px(12, 5, 2, 2, hot, u, o)
			_px(3, 2, 1, 1, hot, u, o)
			_px(12, 2, 1, 1, hot, u, o)
			_px(6, 2, 4, 7, INK, u, o)
			_px(4, 4, 8, 4, INK, u, o)
			_px(5, 3, 6, 5, hot, u, o)
			_px(6, 4, 4, 3, GOLD, u, o)
			_px(6, 4, 2, 2, hot_hi, u, o)
			# Shimmering wavy heat bars below
			_px(2, 11, 4, 1, hot, u, o)
			_px(6, 12, 4, 1, GOLD, u, o)
			_px(10, 11, 4, 1, hot, u, o)
			_px(3, 14, 4, 1, GOLD, u, o)
			_px(8, 13, 5, 1, hot, u, o)
		21:
			# Dust Haze (浮尘): veiled amber sun behind warm ochre sand-haze bands & wind motes
			var sand := Color("c49654")
			var sand_hi := Color("e6c88a")
			var sand_d := Color("8c6536")
			_px(5, 2, 6, 5, INK, u, o)
			_px(6, 3, 4, 3, sand_hi, u, o)
			_px(7, 3, 2, 2, GOLD_HI, u, o)
			for row in [[1, 7, 13], [3, 10, 12], [1, 13, 11]]:
				_px(row[0], row[1], row[2], 2, sand_d, u, o)
				_px(row[0] + 1, row[1], row[2] - 2, 1, sand_hi, u, o)
				_px(row[0] + 1, row[1] + 1, row[2] - 2, 1, sand, u, o)
			_px(13, 4, 1, 1, sand_hi, u, o)
			_px(2, 4, 1, 1, sand, u, o)
		25:
			# Sun Mist / Kasumi (晴岚): warm sunlit disc glowing above luminous peach-gold valley haze ribbons
			_sky_body(1, 1, false, u, o)
			var blush := Color("dfa08a")
			var blush_hi := Color("fae2cc")
			for row in [[3, 7, 11], [1, 10, 12], [3, 13, 10]]:
				_px(row[0], row[1], row[2], 2, INK, u, o)
				_px(row[0] + 1, row[1], row[2] - 2, 1, blush_hi, u, o)
				_px(row[0] + 1, row[1] + 1, row[2] - 2, 1, blush, u, o)
		27:
			# Sultry / Pre-Storm Muggy (暑闷): heavy stacked brooding copper-slate clouds + faint warm heat spark
			_cloud(3, 1, true, u, o)
			_cloud(1, 5, true, u, o)
			var amber := Color("e2984c")
			_px(3, 13, 4, 1, amber, u, o)
			_px(9, 14, 4, 1, GOLD_HI, u, o)
			_px(7, 12, 2, 2, GOLD_HI, u, o)
			_px(8, 13, 1, 2, amber, u, o)
		28:
			# Solar Eclipse (日食): black eclipsed disc ringed in blazing golden corona + diamond-ring bead
			var ec_core := Color("1a2034")
			_px(7, 1, 2, 2, GOLD_HI, u, o)
			_px(7, 13, 2, 2, GOLD, u, o)
			_px(1, 7, 2, 2, GOLD, u, o)
			_px(13, 7, 2, 2, GOLD_HI, u, o)
			_px(5, 3, 6, 10, GOLD, u, o)
			_px(3, 5, 10, 6, GOLD, u, o)
			_px(4, 4, 8, 8, GOLD_HI, u, o)
			_px(5, 5, 6, 6, ec_core, u, o, true)
			_px(6, 4, 4, 8, ec_core, u, o, true)
			_px(4, 6, 8, 4, ec_core, u, o, true)
			# Diamond-ring Baily bead on upper right
			_px(10, 4, 2, 2, Color("fff8dc"), u, o, true)
		29:
			# Meteor Storm (流星雨): three diagonal cascading golden & ice-white shooting stars
			var m_gold := GOLD_HI
			var m_ice := ICE_HI
			# Primary bright golden meteor
			_px(2, 2, 3, 1, GOLD, u, o)
			_px(4, 3, 3, 1, m_gold, u, o)
			_px(6, 4, 3, 1, m_gold, u, o)
			_px(8, 5, 3, 2, Color("fff8dc"), u, o, true)
			# Secondary silver-blue meteor
			_px(1, 8, 2, 1, ICE, u, o)
			_px(3, 9, 3, 1, m_ice, u, o)
			_px(5, 10, 2, 2, Color("f6fbff"), u, o, true)
			# Tertiary upper-right meteor
			_px(8, 1, 2, 1, GOLD, u, o)
			_px(10, 2, 2, 1, m_gold, u, o)
			_px(12, 3, 2, 2, Color("fff8dc"), u, o, true)
			# Sparkling star accent
			_px(11, 10, 1, 3, m_gold, u, o)
			_px(10, 11, 3, 1, m_gold, u, o)
		30:
			# Diamond Dust (钻石尘): luminous vertical solar sun-pillar + twin prism sundogs + sparkling ice stars
			_px(7, 1, 2, 14, ICE, u, o)
			_px(7, 2, 2, 12, ICE_HI, u, o)
			_px(6, 6, 4, 4, GOLD, u, o)
			_px(7, 7, 2, 2, Color("fffdf2"), u, o, true)
			# Twin parhelia sundogs
			_px(2, 7, 2, 2, GOLD_HI, u, o)
			_px(12, 7, 2, 2, GOLD_HI, u, o)
			# Floating diamond-crystal twinkles
			_px(3, 3, 1, 1, ICE_HI, u, o)
			_px(12, 3, 1, 1, ICE_HI, u, o)
			_px(3, 12, 1, 1, ICE_HI, u, o)
			_px(12, 12, 1, 1, ICE_HI, u, o)
		31:
			# Sakura Gale (花吹雪): curling rosy-pink blossom gust + swirling cherry petals
			var sak := Color("e47896")
			var sak_hi := Color("ffd6e2")
			var sak_d := Color("a84360")
			# Sweeping rosy breeze ribbons
			_px(2, 6, 9, 2, sak_d, u, o)
			_px(3, 6, 8, 1, sak_hi, u, o)
			_px(10, 4, 3, 3, sak_d, u, o)
			_px(11, 5, 1, 1, sak_hi, u, o)
			_px(3, 10, 10, 2, sak_d, u, o)
			_px(4, 10, 9, 1, sak, u, o)
			# Dancing sakura petals
			for pt in [[3, 2], [8, 2], [13, 8], [2, 13], [8, 13]]:
				_px(pt[0], pt[1], 2, 2, sak, u, o)
				_px(pt[0], pt[1], 1, 1, sak_hi, u, o)
		32:
			# Crimson Tempest (赤霞雷暴): deep crimson-violet supercell cloud + blazing crimson-gold bolt + slant rain
			var crim_d := Color("592234")
			var crim := Color("9e3448")
			var crim_hi := Color("d6687a")
			var bolt_hi := Color("ff9eb5")
			_px(5, 1, 5, 1, INK, u, o)
			_px(3, 2, 9, 1, INK, u, o)
			_px(2, 3, 12, 5, INK, u, o)
			_px(3, 8, 10, 1, INK, u, o)
			_px(5, 2, 5, 1, crim_hi, u, o)
			_px(4, 3, 8, 2, crim, u, o)
			_px(3, 4, 10, 4, crim_d, u, o)
			_px(4, 3, 6, 2, crim_hi, u, o)
			# Slant crimson rain + forked vivid bolt
			_px(4, 10, 1, 3, crim_hi, u, o)
			_px(3, 13, 1, 2, crim, u, o)
			_px(9, 9, 3, 2, bolt_hi, u, o)
			_px(8, 11, 4, 2, GOLD_HI, u, o)
			_px(10, 13, 2, 2, bolt_hi, u, o)
		_:
			var dark_cloud := not (weather in [2, 4, 23])
			_cloud(2, 1, dark_cloud, u, o)
			match weather:
				2:
					# Light rain (1 drop)
					_drop(7, 11, u, o)
				7:
					# Moderate rain (2 drops)
					_drop(5, 11, u, o)
					_drop(10, 11, u, o)
				6:
					# Heavy rain (3 drops)
					_drop(4, 11, u, o)
					_drop(8, 11, u, o)
					_drop(12, 11, u, o)
				5:
					# Thunderstorm (rain + bolt)
					_drop(4, 11, u, o)
					_bolt(9, 9, u, o)
				10:
					# Lightning
					_bolt(6, 9, u, o)
				4:
					# Light snow
					_flake(7, 11, u, o)
				11:
					# Heavy snow
					_flake(4, 11, u, o)
					_flake(10, 11, u, o)
				16:
					# Sleet (雨夹雪): raindrop + snowflake falling side by side
					_drop(4, 11, u, o)
					_flake(10, 11, u, o)
				20:
					# Freezing Rain (冻雨): icy-cyan rain needle + sparkling ice crystal diamond
					_drop(4, 11, u, o)
					_px(9, 10, 3, 1, ICE_HI, u, o)
					_px(8, 11, 5, 2, ICE, u, o)
					_px(10, 11, 1, 2, ICE_HI, u, o)
					_px(9, 13, 3, 1, ICE, u, o)
				22:
					# Blizzard (暴风雪): sweeping horizontal gale streaks + driven snowflakes
					_px(1, 10, 8, 1, ICE_HI, u, o)
					_px(3, 11, 7, 1, CLOUD_HI, u, o)
					_px(2, 13, 9, 1, ICE, u, o)
					_flake(11, 10, u, o)
					_px(2, 12, 2, 1, ICE_HI, u, o)
				23:
					# Misty Rain (烟雨): soft veil haze bar + fine twin silver-jade drizzle drops
					_px(2, 10, 12, 1, CLOUD_HI, u, o)
					_drop(4, 11, u, o)
					_drop(10, 11, u, o)
				24:
					# Graupel (霰雪): crisp pearl-white bouncing snow pellets
					for pt in [[3, 11], [7, 13], [11, 11]]:
						_px(pt[0], pt[1], 3, 2, INK, u, o)
						_px(pt[0], pt[1], 2, 2, Color("f6fbff"), u, o, true)
						_px(pt[0] + 1, pt[1] + 1, 1, 1, ICE, u, o)
				26:
					# Thundersnow (雷雪): snowflake + cold-lit lightning bolt!
					_flake(4, 11, u, o)
					_bolt(9, 9, u, o)
				8:
					# Hailstones
					for pt in [[4, 11], [8, 13], [11, 11]]:
						_px(pt[0], pt[1], 2, 2, ICE, u, o)
						_px(pt[0], pt[1], 1, 1, ICE_HI, u, o)

func _paint_small_precipitation(u: float, o: Vector2) -> void:
	if weather == 15:
		_sky_body(1, 0, false, u, o)
		_cloud(3, 2, false, u, o)
	else:
		_cloud(2, 0, weather not in [2, 4, 23], u, o)
	var size := _image.get_width()
	var center := size / 2
	var row := size - 4
	match weather:
		2, 5, 6, 7, 15, 16, 20, 23:
			var drops: Array = {2: [center], 5: [center - 3], 6: [center - 4, center, center + 4],
				7: [center - 2, center + 2], 15: [center - 2, center + 2], 16: [center - 3], 20: [center - 3], 23: [center - 2, center + 2]}[weather]
			for x: int in drops:
				_px(x, row, 1, 2, GOLD if weather == 15 and x > center else (ICE_HI if weather == 20 else RAIN), 1.0, o)
				_px(x - 1, row + 2, 2, 1, GOLD if weather == 15 and x > center else (ICE if weather == 20 else RAIN), 1.0, o)
		8, 24:
			for dx: int in [-3, 0, 3]:
				_px(center + dx - 1, row + (1 if dx == 0 else 0), 2, 2, Color("f6fbff") if weather == 24 else ICE, 1.0, o, weather == 24)
	if weather == 20:
		_px(center + 1, row, 2, 2, ICE_HI, 1.0, o)
		_px(center + 1, row + 2, 2, 1, ICE, 1.0, o)
	if weather in [4, 11, 16, 22, 26]:
		var flakes: Array = {4: [center], 11: [center - 3, center + 3], 16: [center + 2], 22: [center - 3, center + 2], 26: [center - 3]}[weather]
		for x: int in flakes:
			_px(x - 1, row + 1, 3, 1, ICE, 1.0, o)
			_px(x, row, 1, 3, ICE, 1.0, o)
			_px(x, row + 1, 1, 1, ICE_HI, 1.0, o)
	if weather in [5, 10, 26]:
		_bolt(10 if weather in [5, 26] else 6, 10, u, o)


func _sky_body(x: int, y: int, full: bool, u: float, o: Vector2) -> void:
	if night:
		if full:
			_px(x + 2, y, 4, 1, INK, u, o)
			_px(x + 1, y + 1, 3, 1, INK, u, o)
			_px(x, y + 2, 3, 4, INK, u, o)
			_px(x + 1, y + 6, 3, 1, INK, u, o)
			_px(x + 2, y + 7, 4, 1, INK, u, o)
			_px(x + 2, y + 1, 3, 1, MOON_HI, u, o)
			_px(x + 1, y + 2, 2, 4, MOON_HI, u, o)
			_px(x + 2, y + 6, 3, 1, MOON, u, o)
			_px(x + 1, y + 4, 2, 2, MOON, u, o)
			_px(x + 6, y + 2, 1, 1, GOLD_HI, u, o)
		else:
			_px(x + 2, y + 1, 3, 1, MOON_HI, u, o)
			_px(x + 1, y + 2, 2, 3, MOON_HI, u, o)
			_px(x + 2, y + 5, 3, 1, MOON, u, o)
		return
	if full:
		# Rays
		_px(x + 3, y - 3, 2, 2, GOLD, u, o)
		_px(x + 3, y + 9, 2, 2, GOLD, u, o)
		_px(x - 3, y + 3, 2, 2, GOLD, u, o)
		_px(x + 9, y + 3, 2, 2, GOLD, u, o)
		_px(x - 1, y - 1, 1, 1, GOLD, u, o)
		_px(x + 8, y - 1, 1, 1, GOLD, u, o)
		_px(x - 1, y + 8, 1, 1, GOLD, u, o)
		_px(x + 8, y + 8, 1, 1, GOLD, u, o)
		# Sun disc with crisp ink outline
		_px(x + 2, y, 4, 8, INK, u, o)
		_px(x, y + 2, 8, 4, INK, u, o)
		_px(x + 1, y + 1, 6, 6, GOLD, u, o)
		_px(x + 2, y + 2, 3, 2, GOLD_HI, u, o)
	else:
		_px(x + 3, y, 1, 1, GOLD, u, o)
		_px(x, y + 3, 1, 1, GOLD, u, o)
		_px(x + 6, y + 3, 1, 1, GOLD, u, o)
		_px(x + 2, y + 1, 3, 5, INK, u, o)
		_px(x + 1, y + 2, 5, 3, INK, u, o)
		_px(x + 2, y + 2, 3, 3, GOLD, u, o)
		_px(x + 2, y + 2, 2, 1, GOLD_HI, u, o)

func _cloud(x: int, y: int, stormy: bool, u: float, o: Vector2) -> void:
	var fill := STORM if stormy else CLOUD
	var hi := STORM_HI if stormy else CLOUD_HI
	# Pixel cloud outline
	_px(x + 3, y, 5, 1, INK, u, o)
	_px(x + 1, y + 1, 9, 1, INK, u, o)
	_px(x, y + 2, 12, 5, INK, u, o)
	_px(x + 1, y + 7, 10, 1, INK, u, o)
	# Interior fill + top highlight
	_px(x + 3, y + 1, 5, 1, hi, u, o)
	_px(x + 2, y + 2, 8, 2, hi, u, o)
	_px(x + 1, y + 3, 10, 4, fill, u, o)
	_px(x + 2, y + 2, 6, 2, hi, u, o)

func _drop(x: int, y: int, u: float, o: Vector2) -> void:
	_px(x + 1, y, 1, 2, RAIN, u, o)
	_px(x, y + 2, 2, 2, RAIN, u, o)
	_px(x, y + 2, 1, 1, ICE_HI, u, o)

func _bolt(x: int, y: int, u: float, o: Vector2) -> void:
	_px(x + 1, y, 3, 2, GOLD_HI, u, o)
	_px(x, y + 2, 4, 2, GOLD, u, o)
	_px(x + 2, y + 4, 2, 2, GOLD_HI, u, o)
	_px(x + 1, y + 5, 1, 2, GOLD, u, o)

func _flake(x: int, y: int, u: float, o: Vector2) -> void:
	_px(x + 1, y, 1, 5, ICE, u, o)
	_px(x - 1, y + 2, 5, 1, ICE, u, o)
	_px(x + 1, y + 2, 1, 1, ICE_HI, u, o)
