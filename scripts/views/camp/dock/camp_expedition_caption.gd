extends Control
## Keeps the expedition button's hit area and accessible caption while animating its glyphs.

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")

var _button: Button
var _letters: Array[Label] = []
var _playing := false
var _bounce: Tween


func setup(button: Button) -> void:
	_button = button
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for glyph in button.text:
		var letter := Label.new()
		UI.set_copy(letter, glyph)
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.add_theme_font_override("font", button.get_theme_font("font"))
		UI.apply_sky_ink(letter, button.get_theme_color("font_color"), button.get_theme_font_size("font_size"), 0.38, 0.78)
		add_child(letter)
		_letters.append(letter)
	for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_outline_color"]:
		button.add_theme_color_override(color_key, Color.TRANSPARENT)
	button.draw.connect(_sync_ink)
	button.add_child(self)
	if not Engine.is_editor_hint():
		MotionGuard.bind(self, _sync_bounce)


func arrange() -> void:
	var x := 0.0
	for letter in _letters:
		var width := letter.get_minimum_size().x
		letter.position.x = x
		letter.size = Vector2(width, _button.size.y)
		x += width
	size = Vector2(x, _button.size.y)


## Keep the existing animated glyphs and hit target when the destination changes.
func set_destination(caption: String) -> void:
	if _button.text == caption:
		return
	UI.set_copy(_button, caption)
	_button.accessibility_name = caption
	for i in _letters.size():
		UI.set_copy(_letters[i], caption.substr(i) if i == _letters.size() - 1 else caption.substr(i, 1))
	arrange()


func right_edge() -> float:
	return _button.position.x + position.x + size.x


func set_playing(value: bool) -> void:
	_playing = value
	_sync_bounce()


func _sync_ink() -> void:
	var ink := Color("f4ead6")
	match _button.get_draw_mode():
		BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
			ink = Color("ffe7b5")
		BaseButton.DRAW_HOVER:
			ink = Color("fff9ec")
		_:
			if _button.has_focus():
				ink = Color("fff9ec")
	for letter in _letters:
		UI.set_ink(letter, ink)


func _sync_bounce() -> void:
	var animate := _playing and MotionGuard.visible(self)
	if _bounce != null:
		if animate:
			return
		TweenSlots.kill_tween(self, &"bounce")
		_bounce = null
	for letter in _letters:
		letter.position.y = 0.0
	if not animate or _letters.is_empty():
		return
	_bounce = TweenSlots.restart_tween(self, &"bounce").set_loops().set_parallel(true)
	for i in _letters.size():
		var letter := _letters[i]
		var delay := float(i) * 0.12
		_bounce.tween_property(letter, "position:y", -2.0, 0.15).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_bounce.tween_property(letter, "position:y", 0.0, 0.19).from(-2.0).set_delay(delay + 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_bounce.chain().tween_interval(0.73)
