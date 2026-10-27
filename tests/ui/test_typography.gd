extends RefCounted
const Typography = preload("res://scripts/views/typography.gd")
const ThemeResource = preload("res://assets/ui/game_theme.tres")

func run(tree: SceneTree, check: Callable) -> void:
	var coverage := true
	var packaged_sources_match := true
	for role in Typography.ROLES:
		var font: FontVariation = Typography.ROLES[role].font
		var latin: FontFile = font.base_font
		var chinese: FontFile = font.fallbacks[0]
		for packaged in [latin, chinese]:
			var source := str(packaged.get_meta("source_file", ""))
			packaged_sources_match = packaged_sources_match and not source.is_empty()
			if not source.is_empty():
				packaged_sources_match = packaged_sources_match and packaged.data == FileAccess.get_file_as_bytes(source)
		for character in "营地装备工坊死灵法师金币木材返回设置":
			coverage = coverage and chinese.has_char(character.unicode_at(0))
		var latin_coverage := true
		for code in range(32, 127):
			latin_coverage = latin_coverage and latin.has_char(code)
		for character in "×÷−–—·…１２３Ｌｖ％":
			latin_coverage = latin_coverage and latin.has_char(character.unicode_at(0))
		check.call(latin_coverage, "original Latin font covers ASCII, UI punctuation and full-width labels: " + str(role))
		var native: int = Typography.ROLES[role].size
		var digit_width := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, native).x
		var tabular := digit_width > 0
		for digit in "123456789":
			tabular = tabular and is_equal_approx(font.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, native).x, digit_width)
		check.call(tabular, "numeric counters and timers use equal-width digits: " + str(role))
		check.call(is_equal_approx(font.get_height(native), chinese.get_height(native)), "mixed Latin and Chinese retain the existing line height: " + str(role))
		# Exercise both actual rasters: fallback coverage alone missed a blank
		# monochrome Chinese master when its original hinting was disabled.
		var size := Vector2i(native, 0)
		for pair in [[chinese, "营"], [latin, "8"]]:
			var raster: FontFile = pair[0]
			raster.render_range(0, size, pair[1].unicode_at(0), pair[1].unicode_at(0))
			var visible := false
			for index in raster.get_texture_count(0, size):
				visible = visible or raster.get_texture_image(0, size, index).get_used_rect().has_area()
			check.call(visible, "native-size font raster contains visible glyph pixels: %s / %s" % [role, pair[1]])
	check.call(coverage, "all six Chinese fallbacks cover game text without system fallback")
	check.call(packaged_sources_match, "Latin and Chinese runtime fonts preserve their source TTF bytes without depending on import caches")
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
	host.free()
