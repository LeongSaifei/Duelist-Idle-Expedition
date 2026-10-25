extends RefCounted
const Typography = preload("res://scripts/views/typography.gd")
const ThemeResource = preload("res://assets/ui/game_theme.tres")

func run(tree: SceneTree, check: Callable) -> void:
	var coverage := true
	var packaged_sources_match := true
	for role in Typography.ROLES:
		var font: FontVariation = Typography.ROLES[role].font
		var source := str(font.base_font.get_meta("source_file", ""))
		packaged_sources_match = packaged_sources_match and not source.is_empty()
		if not source.is_empty():
			packaged_sources_match = packaged_sources_match and font.base_font.data == FileAccess.get_file_as_bytes(source)
		for character in "营地装备工坊死灵法师金币木材返回设置":
			coverage = coverage and font.base_font.has_char(character.unicode_at(0))
		# Coverage alone misses the 18px master's blank monochrome raster when
		# hinting is disabled. Exercise the actual packaged glyph bitmap as well.
		var size := Vector2i(Typography.ROLES[role].size, 0)
		font.base_font.render_range(0, size, "营".unicode_at(0), "营".unicode_at(0))
		var visible := false
		for index in font.base_font.get_texture_count(0, size):
			visible = visible or font.base_font.get_texture_image(0, size, index).get_used_rect().has_area()
		check.call(visible, "native-size font raster contains visible Chinese pixels: " + str(role))
	check.call(coverage, "all six new font masters cover common game Chinese without system fallback")
	check.call(packaged_sources_match, "runtime fonts preserve the exact provided TTF bytes without depending on import caches")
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
