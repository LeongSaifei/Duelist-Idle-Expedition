extends RefCounted
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const ThemeResource = preload("res://assets/ui/game_theme.tres")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")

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
		var inline_gap := Typography.inline_gap(native)
		var field_gap := Typography.field_gap(native)
		var tokens := Typography.text_width(font, "攻击", native) + Typography.text_width(font, "12.5K", native)
		var mixed := Typography.text_width(font, "攻击12.5K", native)
		var separated := Typography.text_width(font, CopyFormat.meta("攻击", "12.5K"), native)
		var paragraph := TextParagraph.new()
		Typography.shape_copy(paragraph, CopyFormat.meta("攻击", "12.5K"), font, native)
		check.call(inline_gap >= 3 and field_gap >= inline_gap + 2
			and is_equal_approx(mixed - tokens, float(inline_gap))
			and is_equal_approx(separated - tokens, float(field_gap))
			and is_equal_approx(paragraph.get_non_wrapped_size().x, separated),
			"mixed copy and parallel fields share exact paragraph and canvas spacing: " + str(role))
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
	var caption := Label.new()
	caption.theme_type_variation = &"CaptionLabel"
	host.add_child(caption)
	UI.set_copy(caption, "30秒")
	var caption_copy: Control = caption.get_meta(&"_level_copy")
	check.call(caption_copy._ink(&"font_shadow_color").a == 0.0, "formatted caption inherits the transparent default shadow")
	var rich := RichTextLabel.new()
	host.add_child(rich)
	rich.add_theme_font_size_override("normal_font_size", 14)
	rich.size = Vector2(320, 40)
	Typography.add_copy_runs(rich, "[[icon:gold]]12.5K" + CopyFormat.META_SPACE + "按Esc返回")
	check.call(rich.get_parsed_text().replace(Typography.KEEP_TOGETHER, "") == "  12.5K" + CopyFormat.META_SPACE + "按 Esc 返回",
		"rich copy inserts a small gap after an icon and at script boundaries")
	var rich_font := rich.get_theme_font("normal_font")
	var rich_width := 14 + Typography.inline_gap(14) + Typography.text_width(
		rich_font, CopyFormat.meta("12.5K", "按Esc返回"), 14)
	check.call(absf(rich.get_content_width() - rich_width) <= 1.0,
		"rich icons and text use the same measured boundary widths")
	var single_line_rt := RichTextLabel.new()
	single_line_rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	host.add_child(single_line_rt)
	Typography.apply(single_line_rt, &"heading", 13)
	check.call(single_line_rt.get_theme_constant("line_separation") == 0,
		"single-line rich text clears trailing line_separation for optical vertical centering")
	single_line_rt.free()
	var wrap := TextParagraph.new()
	wrap.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	wrap.width = Typography.text_width(rich_font, "Alpha12", 14) + Typography.field_gap(14)
	Typography.shape_copy(wrap, CopyFormat.meta("Alpha12", "Alpha12"), rich_font, 14)
	check.call(wrap.get_line_count() == 2, "a field separator can wrap at the line edge")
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
			var source_bytes := FileAccess.get_file_as_bytes(source)
			if bool(font.get_meta("subsetted", false)):
				check.call(font.data.size() > 1024 and font.data.size() < source_bytes.size() and font.has_char("营".unicode_at(0)),
					"subsetted runtime font shrinks source TTF and retains game CJK glyphs: %s -> %s" % [font.resource_path, source])
			else:
				check.call(font.data == source_bytes, "runtime font preserves source TTF bytes: %s -> %s" % [font.resource_path, source])
	elif font is FontVariation:
		_check_sources(font.base_font, seen, check)
	for fallback in font.fallbacks:
		_check_sources(fallback, seen, check)
