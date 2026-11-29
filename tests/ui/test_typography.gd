extends RefCounted
const Typography = preload("res://scripts/views/shared/typography.gd")
const ThemeResource = preload("res://assets/ui/game_theme.tres")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")

func run(tree: SceneTree, check: Callable) -> void:
	var coverage := true
	var checked_fonts := {}
	var ts := TextServerManager.get_primary_interface()
	var weight_tag := ts.name_to_tag("wght")
	for role in Typography.ROLES:
		var is_serif: bool = role in [&"heading", &"display", &"section"]
		var font: FontVariation = Typography.ROLES[role].font
		var latin: FontFile = font.base_font
		_check_sources(font, checked_fonts, check)
		var expected_latin := "res://assets/fonts/runtime/crimson_pro.res" if is_serif else "res://assets/fonts/runtime/ibm_plex_sans.res"
		var expected_fallback := "res://assets/fonts/runtime/title_cjk.tres" if is_serif else "res://assets/fonts/runtime/body_cjk.tres"
		var expected_cjk_base := "res://assets/fonts/runtime/zhuzi_a_old_mincho_d.res" if is_serif else "res://assets/fonts/runtime/lxgw_wenkai.res"
		var fallback_ok: bool = font.fallbacks.size() == 1 and font.fallbacks[0] is FontVariation and font.fallbacks[0].resource_path == expected_fallback
		var chinese: FontFile = font.fallbacks[0].base_font if fallback_ok else null
		check.call(latin.resource_path == expected_latin and fallback_ok and chinese != null and chinese.resource_path == expected_cjk_base,
			"UI profile pairs dedicated numeral/Latin master with bundled Chinese font: " + str(role))
		if chinese != null:
			for character in "营地装备工坊死灵法师金币木材返回设置":
				coverage = coverage and chinese.has_char(character.unicode_at(0))
		else:
			coverage = false
		var latin_coverage := true
		for code in range(32, 127):
			latin_coverage = latin_coverage and latin.has_char(code)
		for character in "×÷−–—…１２３Ｌｖ％":
			latin_coverage = latin_coverage and (latin.has_char(character.unicode_at(0)) or (fallback_ok and (font.fallbacks[0] as Font).has_char(character.unicode_at(0))))
		check.call(latin_coverage, "readable UI font covers ASCII, UI punctuation and full-width labels: " + str(role))
		var latin_coords := ts.font_get_variation_coordinates(font.get_rids()[0])
		var expected_latin_w := 580.0 if is_serif else 480.0
		check.call(is_equal_approx(float(latin_coords.get(weight_tag, 0)), expected_latin_w),
			"rendered numeral/Latin RID uses the intended real weight: " + str(role))
		var native: int = Typography.ROLES[role].size
		var small_gap_ok := true
		for small_size in range(8, 13):
			var together := font.get_string_size("甲队待命", HORIZONTAL_ALIGNMENT_LEFT, -1, small_size).x
			var separated := font.get_string_size(CopyFormat.meta("甲队", "待命"), HORIZONTAL_ALIGNMENT_LEFT, -1, small_size).x
			small_gap_ok = small_gap_ok and separated - together >= 3.0
		check.call(small_gap_ok, "small copy spacing stays at least 3 canvas pixels: " + str(role))
		var native_gap := font.get_string_size(CopyFormat.META_SPACE, HORIZONTAL_ALIGNMENT_LEFT, -1, native).x
		var double_gap := font.get_string_size(CopyFormat.META_SPACE, HORIZONTAL_ALIGNMENT_LEFT, -1, native * 2).x
		check.call(double_gap > native_gap and absf(double_gap - native_gap * 2.0) <= 1.0,
			"copy spacing scales with the font size: " + str(role))
		var digit_width := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, native).x
		var tabular := digit_width > 0
		for digit in "123456789":
			tabular = tabular and is_equal_approx(font.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, native).x, digit_width)
		check.call(tabular, "numeric counters and timers use strict tabular digit metrics: " + str(role))
		var previous: FontVariation = font.duplicate()
		previous.fallbacks = [(font.fallbacks[0] as Font).fallbacks[0]]
		check.call(is_equal_approx(font.get_height(native), previous.get_height(native)),
			"the replacement CJK font keeps the shared profile line height: " + str(role))
		# Exercise actual Chinese and numeral rasters; character coverage alone
		# cannot detect a font that produces blank glyphs.
		var size := Vector2i(native, 0)
		for pair in [[chinese, "营"], [latin, "8"]]:
			var raster: FontFile = pair[0]
			if raster == null:
				check.call(false, "missing raster font for %s / %s" % [role, pair[1]])
				continue
			raster.render_range(0, size, pair[1].unicode_at(0), pair[1].unicode_at(0))
			var visible := false
			for index in raster.get_texture_count(0, size):
				visible = visible or raster.get_texture_image(0, size, index).get_used_rect().has_area()
			check.call(visible, "native-size font raster contains visible glyph pixels: %s / %s" % [role, pair[1]])
	var plaque: FontVariation = Typography.PLAQUE
	_check_sources(plaque, checked_fonts, check)
	var plaque_source: String = plaque.base_font.get_meta("source_file", "")
	check.call(plaque_source.ends_with("/ZKTKuangSKSJW.TTF") and plaque.has_char("壹".unicode_at(0)),
		"architectural plaques use the bundled ZiKuTang KuangShan KaiShu font")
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
