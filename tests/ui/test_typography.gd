extends RefCounted
const Typography = preload("res://scripts/views/typography.gd")
const ThemeResource = preload("res://assets/ui/game_theme.tres")

func run(tree: SceneTree, check: Callable) -> void:
	var coverage := true
	var checked_fonts := {}
	for role in Typography.ROLES:
		var font: FontVariation = Typography.ROLES[role].font
		var latin: FontFile = font.base_font
		var chinese: FontFile = latin
		_check_sources(font, checked_fonts, check)
		check.call(latin.resource_path == "res://assets/fonts/runtime/noto_sans_sc.res" and font.fallbacks.is_empty(), "UI profile uses Noto for Chinese and Latin without retired pixel fallbacks: " + str(role))
		for character in "营地装备工坊死灵法师金币木材返回设置":
			coverage = coverage and latin.has_char(character.unicode_at(0))
		var latin_coverage := true
		for code in range(32, 127):
			latin_coverage = latin_coverage and latin.has_char(code)
		for character in "×÷−–—·…１２３Ｌｖ％":
			latin_coverage = latin_coverage and latin.has_char(character.unicode_at(0))
		check.call(latin_coverage, "readable UI font covers ASCII, UI punctuation and full-width labels: " + str(role))
		var weight_tag:=TextServerManager.get_primary_interface().name_to_tag("wght")
		var coordinates:=TextServerManager.get_primary_interface().font_get_variation_coordinates(font.get_rids()[0])
		var expected:=550.0 if role in [&"heading",&"display",&"section"] else 450.0
		check.call(is_equal_approx(float(coordinates.get(weight_tag,0)),expected),"rendered font RID uses the intended real weight: "+str(role))
		var native: int = Typography.ROLES[role].size
		var digit_width := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, native).x
		var tabular := digit_width > 0
		for digit in "123456789":
			tabular = tabular and is_equal_approx(font.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, native).x, digit_width)
		check.call(tabular, "numeric counters and timers use equal-width digits: " + str(role))
		check.call(is_equal_approx(font.get_height(native), latin.get_height(native)), "Latin, numbers and Chinese share the readable UI family's line metrics: " + str(role))
		# Exercise actual Chinese and Latin rasters; character coverage alone
		# cannot detect a font that produces blank glyphs.
		var size := Vector2i(native, 0)
		for pair in [[chinese, "营"], [latin, "8"]]:
			var raster: FontFile = pair[0]
			raster.render_range(0, size, pair[1].unicode_at(0), pair[1].unicode_at(0))
			var visible := false
			for index in raster.get_texture_count(0, size):
				visible = visible or raster.get_texture_image(0, size, index).get_used_rect().has_area()
			check.call(visible, "native-size font raster contains visible glyph pixels: %s / %s" % [role, pair[1]])
	check.call(coverage, "all six primary UI profiles cover Chinese game text without system fallback")
	var host := Control.new()
	host.theme = ThemeResource
	tree.root.add_child(host)
	for entry in [
		["DisplayLabel", &"display", false], ["HeadingLabel", &"heading", false],
		["SectionLabel", &"section", false], ["ValueLabel", &"section", false],
		["BodyLabel", &"body", false], ["CaptionLabel", &"caption", false],
		["PrimaryButton", &"action", true], ["TabButton", &"action", true],
		["CaptionQuietButton", &"caption", true],
	]:
		var control: Control = Button.new() if entry[2] else Label.new()
		control.theme_type_variation = entry[0]
		host.add_child(control)
		var spec: Dictionary = Typography.ROLES[entry[1]]
		var matches: bool = control.get_theme_font("font") == spec.font and control.get_theme_font_size("font_size") == spec.size
		if control is Label:
			matches = matches and control.get_theme_constant("line_spacing") == spec.line_spacing
		check.call(matches,
			"theme inheritance selects the matching optical master and native size: " + entry[0])
	# Overflow must have a visible track and a thumb with enough width to drag.
	for type in ["VScrollBar", "HScrollBar"]:
		var track: StyleBox = ThemeResource.get_stylebox("scroll", type)
		var thumb: StyleBox = ThemeResource.get_stylebox("grabber", type)
		var hover: StyleBox = ThemeResource.get_stylebox("grabber_highlight", type)
		check.call(track is StyleBoxFlat and track.get_minimum_size().x >= 10 and track.get_minimum_size().y >= 10 and thumb is StyleBoxFlat and thumb.bg_color != hover.bg_color, "overflow remains visible and has distinct drag feedback: " + type)
	host.free()

## Inspect the entire active graph, including any future base fonts/fallbacks.
## Report each resource once and identify a missing or mismatched source directly.
func _check_sources(font: Font, seen: Dictionary, check: Callable) -> void:
	if seen.has(font):
		return
	seen[font] = true
	if font is FontFile:
		var source := str(font.get_meta("source_file", ""))
		var exists := not source.is_empty() and FileAccess.file_exists(source)
		check.call(exists, "runtime font source exists: %s -> %s" % [font.resource_path, source])
		if exists:
			check.call(font.data == FileAccess.get_file_as_bytes(source), "runtime font preserves source TTF bytes: %s -> %s" % [font.resource_path, source])
	elif font is FontVariation:
		_check_sources(font.base_font, seen, check)
	for fallback in font.fallbacks:
		_check_sources(fallback, seen, check)
