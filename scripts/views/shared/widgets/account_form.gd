extends VBoxContainer
## First launch and the account page share one credential form. Secrets never enter preferences.
signal action(key: String, args: Dictionary)
signal finished
signal signed_in

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
var welcome := false
var identifier: LineEdit
var _password: LineEdit
var _hint: Label
var _notice: Label
var _actions: HBoxContainer
var _register: Button
var _login: Button
var _resume: Button
var _user := ""
var _revision := -1

func _ready() -> void:
	UI.set_spacing(self, 10)
	_hint = _label(Color("614b39"))
	UI.set_copy(_hint, _t("welcome_hint" if welcome else "session"))
	identifier = _field("username", 254)
	identifier.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_password = _field("password", 128)
	_password.secret = true
	_password.context_menu_enabled = false
	_password.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	identifier.text_submitted.connect(func(_value: String): _password.grab_focus())
	_password.text_submitted.connect(func(_value: String): _submit("login"))
	_actions = HBoxContainer.new()
	UI.set_spacing(_actions, 10)
	add_child(_actions)
	_register = _button("Register", "register", welcome, _submit.bind("register"))
	_login = _button("Login", "login", not welcome, _submit.bind("login"))
	_resume = _button("Resume", "download", true, _continue)
	_resume.hide()
	_notice = _label(Color("963d28"))
	_notice.custom_minimum_size.y = 24
	visibility_changed.connect(_clear_secret)

func _clear_secret() -> void:
	if not is_visible_in_tree():
		_password.clear()

func _t(key: String) -> String:
	var path := "race." + key
	return GameText.battle_ui(path)

func _label(ink: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.Typography.apply(label, &"body", 14)
	UI.set_ink(label, ink)
	add_child(label)
	return label

func _field(key: String, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = key
	field.placeholder_text = _t(key)
	field.max_length = limit
	field.custom_minimum_size.y = 42
	add_child(field)
	return field

func _button(id: String, key: String, primary: bool, callback: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 38
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	UI.set_copy(button, _t(key))
	if primary:
		UI.style_war_order_button(button, "vermilion", 12, 6)
	else:
		UI.style_cedar_slip_button(button, 10, 5)
	button.pressed.connect(callback)
	_actions.add_child(button)
	return button

func _submit(key: String) -> void:
	if _login.disabled or not _user.is_empty():
		return
	var user := identifier.text.strip_edges()
	if key == "register" or user.contains("@"):
		var parts := user.split("@")
		if parts.size() != 2 or parts[0].is_empty() or parts[1].find(".") <= 0 or user.ends_with(".") or user.contains(" "):
			UI.set_copy(_notice, _t("email"))
			identifier.grab_focus()
			return
	if user.length() < 3 or _password.text.length() < 10:
		UI.set_copy(_notice, _t("invalid_user"))
		return
	var secret := _password.text
	_password.clear()
	UI.set_copy(_notice, "")
	action.emit(key, {"username": user, "password": secret})

func _continue() -> void:
	if _revision < 0:
		action.emit("info", {})
	else:
		action.emit("restore_welcome", {"user": _user, "revision": _revision})

func set_busy(busy: bool) -> void:
	_login.disabled = busy
	_register.disabled = busy
	_resume.disabled = busy
	identifier.editable = not busy
	_password.editable = not busy

func present_welcome(data: Dictionary) -> void:
	_user = data.user
	_revision = int(data.revision)
	var message := str(data.message)
	if not _user.is_empty() and (_revision == 0 or message == "loaded"):
		finished.emit()
		return
	var logged := not _user.is_empty()
	identifier.visible = not logged
	_password.visible = not logged
	_register.visible = not logged
	_login.visible = not logged
	_resume.visible = logged and (_revision > 0 or not message.is_empty())
	if logged:
		signed_in.emit()
		var stamp := Time.get_datetime_string_from_unix_time(int(data.stamp), true)
		UI.set_copy(_hint, _t("resume_hint") % [_user, stamp] if _revision > 0 else _t("lookup"))
		UI.set_copy(_resume, _t("continue_cloud" if _revision > 0 else "refresh"))
	set_busy(message == "busy_wait")
	UI.set_copy(_notice, _t(message) if not message.is_empty() else "")
