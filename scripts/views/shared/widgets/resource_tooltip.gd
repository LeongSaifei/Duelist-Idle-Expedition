extends Control
## Native tooltips with inline resource sprites and a plain-text tooltip property.
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const MARKUP := &"resource_tooltip_markup"


static func identify(owner: Control, key: String) -> void:
	if Glossary.is_known_resource(key):
		owner.tooltip_text = Glossary.resource_name(key)
		if owner.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			owner.mouse_filter = Control.MOUSE_FILTER_PASS


## Only positive gaps in known resources can create a popup.
static func set_shortages(owner: Control, shortages: Dictionary) -> void:
	var lines := PackedStringArray()
	for key in shortages:
		var id := str(key)
		var gap := int(shortages[key])
		if gap > 0 and Glossary.is_known_resource(id):
			lines.append(GameText.interface("resource_text.set_costs.hint") % [
				CopyFormat.amount_exact(gap), CopyFormat.resource_icon(id),
			])
	var body := "\n".join(lines)
	owner.tooltip_text = Glossary.resolve_copy(body)
	if body.is_empty():
		owner.remove_meta(MARKUP)
		return
	owner.set_meta(MARKUP, body)
	if owner.get_script() == null:
		owner.set_script(load("res://scripts/views/shared/widgets/resource_tooltip.gd"))


static func for_owner(owner: Control, plain: String) -> Control:
	var body := String(owner.get_meta(MARKUP, ""))
	if Glossary.resolve_copy(body).strip_edges() != plain:
		return null
	return _popup(owner, body)


static func _popup(owner: Control, body: String) -> Control:
	if not body.contains("[[icon:"):
		return null
	var line = load("res://scripts/views/shared/widgets/resource_text.gd").new()
	line.name = "InlineResourceTooltip"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_icon_surface(&"dark")
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	var font := owner.get_theme_font("font", &"TooltipLabel")
	var font_size := owner.get_theme_font_size("font_size", &"TooltipLabel")
	line.add_theme_color_override("default_color", owner.get_theme_color("font_color", &"TooltipLabel"))
	var apply_font := func():
		line.add_theme_font_override("normal_font", font)
		line.add_theme_font_size_override("normal_font_size", font_size)
		line.add_theme_constant_override("line_separation", owner.get_theme_constant("line_spacing", &"TooltipLabel"))
	apply_font.call()
	line.ready.connect(apply_font)
	line.set_description(_named_icons(body))
	return line


static func _named_icons(body: String) -> String:
	for key: String in Glossary.RESOURCE_ORDER:
		var icon := CopyFormat.resource_icon(key)
		body = body.replace(icon, icon + " " + Glossary.resource_name(key))
	return body


func _make_custom_tooltip(for_text: String) -> Control:
	return for_owner(self, for_text)
