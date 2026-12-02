extends HBoxContainer
## Positive whole transaction quantities with optional thousand and million units.

signal quantity_changed(quantity: int)

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const UNITS: Array[int] = [1, 1_000, 1_000_000]
const MAX_QUANTITY := 1_000_000_000_000

var recessed := false
var _input: LineEdit
var _unit: OptionButton


func _ready() -> void:
	UI.set_spacing(self, 4)
	if recessed:
		alignment = BoxContainer.ALIGNMENT_CENTER
		var caption := Label.new()
		UI.set_copy(caption, GameText.interface("trade.quantity"))
		UI.set_ink(caption, Color("d3b994"))
		add_child(caption)
	_input = LineEdit.new()
	_input.name = "QuantityValue"
	_input.accessibility_name = GameText.interface("trade.quantity")
	_input.custom_minimum_size.x = 74
	_input.max_length = 17
	UI.set_copy(_input, "1")
	add_child(_input)
	_unit = OptionButton.new()
	_unit.name = "QuantityUnit"
	_unit.set_meta("ui_custom_audio", true)
	_unit.accessibility_name = GameText.interface("trade.quantity_unit")
	for label: String in ["1", "1k", "1m"]:
		_unit.add_item(label)
	add_child(_unit)
	if recessed:
		_apply_recessed_style()
	_input.text_changed.connect(func(_text: String): quantity_changed.emit(quantity()))
	_unit.item_selected.connect(func(_index: int): quantity_changed.emit(quantity()))


func _apply_recessed_style() -> void:
	_input.custom_minimum_size.x = 92
	_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var normal := UI.flat_box({"bg_color": Color("35261b"), "content_margin_left": 8.0,
		"content_margin_right": 8.0, "content_margin_top": 3.0, "content_margin_bottom": 3.0})
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("503821")
	var focus := UI.flat_box({"bg_color": Color.TRANSPARENT, "border_color": Color("d5ac68"),
		"border_width_bottom": 2, "draw_center": false})
	var chrome := Theme.new()
	chrome.set_font_size(&"font_size", &"Label", 13)
	for control: Control in [_input, _unit]:
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var control_type := StringName(control.get_class())
		chrome.set_font_size(&"font_size", control_type, 14)
		chrome.set_color(&"font_color", control_type, Color("efe0bf"))
		chrome.set_stylebox(&"normal", control_type, normal)
		chrome.set_stylebox(&"focus", control_type, focus)
	chrome.set_color(&"caret_color", &"LineEdit", Color("e6bc77"))
	for state: String in ["hover", "pressed"]:
		chrome.set_stylebox(StringName(state), &"OptionButton", hover)
		chrome.set_color(StringName("font_" + state + "_color"), &"OptionButton", Color("fff0cf"))
	chrome.set_stylebox(&"panel", &"PopupMenu", normal)
	chrome.set_stylebox(&"hover", &"PopupMenu", hover)
	chrome.set_color(&"font_color", &"PopupMenu", Color("efe0bf"))
	theme = chrome


func quantity() -> int:
	var raw := _input.text.strip_edges()
	var parts := raw.split(".")
	if parts.size() > 2 or not _digits(parts[0]) or parts[0].length() > 13:
		return 0
	var scale := UNITS[maxi(0, _unit.selected)]
	var whole := int(parts[0])
	if whole > int(MAX_QUANTITY / scale):
		return 0
	var result := whole * scale
	if parts.size() == 2:
		var fraction := parts[1]
		if not _digits(fraction) or fraction.length() > 6:
			return 0
		var divisor := int(pow(10, fraction.length()))
		var numerator := int(fraction) * scale
		if numerator % divisor != 0:
			return 0
		result += int(numerator / divisor)
	return result if result > 0 and result <= MAX_QUANTITY else 0


func set_quantity(value: int) -> void:
	if value > 0 and value != quantity():
		_unit.select(0)
		UI.set_copy(_input, str(value))


func _digits(value: String) -> bool:
	if value.is_empty():
		return false
	for character: String in value:
		if character < "0" or character > "9":
			return false
	return true
