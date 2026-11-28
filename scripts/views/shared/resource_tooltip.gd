extends Control
## Native tooltips with inline resource sprites and a plain-text tooltip property.
const Glossary = preload("res://scripts/contracts/glossary.gd")
const MARKUP := &"resource_tooltip_markup"


static func assign(owner: Control, template: String) -> void:
	var body := Glossary.resolve_copy(template, true)
	owner.tooltip_text = Glossary.resolve_copy(body)
	if not body.contains("[[icon:"):
		owner.remove_meta(MARKUP)
		return
	if owner.get_script() == null:
		owner.set_script(load("res://scripts/views/shared/resource_tooltip.gd"))
	owner.set_meta(MARKUP, body)


static var _cost_name_pattern := _make_cost_name_pattern()


static func _make_cost_name_pattern() -> RegEx:
	var names := PackedStringArray()
	for id in Glossary.RESOURCE_ORDER:
		names.append("\\Q" + Glossary.resource_name(id).replace("\\E", "\\E\\\\E\\Q") + "\\E")
	var options := "(?:" + "|".join(names) + ")"
	return RegEx.create_from_string("(?<=\\d\\s)" + options + "|" + options + "(?=\\s*[+−]?\\d)")


## For existing prices and shortages already formatted with resource names.
static func mark_amounts(plain: String) -> String:
	var body := plain
	var matches := _cost_name_pattern.search_all(plain)
	for index in range(matches.size() - 1, -1, -1):
		var term := matches[index]
		var id: String = Glossary.RESOURCES.find_key(term.get_string())
		body = body.substr(0, term.get_start()) + "[[icon:%s]]" % id + body.substr(term.get_end())
	return body


static func for_owner(owner: Control, plain: String) -> Control:
	var body := String(owner.get_meta(MARKUP, ""))
	if Glossary.resolve_copy(body).strip_edges() != plain:
		return null
	return popup(owner, body)


static func popup(owner: Control, body: String) -> Control:
	if not body.contains("[[icon:"):
		return null
	var line = load("res://scripts/views/shared/resource_text.gd").new()
	line.name = "InlineResourceTooltip"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_icon_surface(&"dark")
	line.icon_extent = 14
	var font := owner.get_theme_font("font", &"TooltipLabel")
	var font_size := owner.get_theme_font_size("font_size", &"TooltipLabel")
	var width := 1.0
	for text_line in Glossary.resolve_copy(body).split("\n"):
		width = maxf(width, font.get_string_size(text_line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	line.custom_minimum_size.x = minf(380.0, ceilf(width) + 8.0)
	line.add_theme_color_override("default_color", owner.get_theme_color("font_color", &"TooltipLabel"))
	line.ready.connect(func():
		line.add_theme_font_override("normal_font", font)
		line.add_theme_font_size_override("normal_font_size", font_size)
		line.add_theme_constant_override("line_separation", owner.get_theme_constant("line_spacing", &"TooltipLabel"))
	)
	line.set_description(body)
	return line


func _make_custom_tooltip(for_text: String) -> Control:
	return for_owner(self, for_text)
