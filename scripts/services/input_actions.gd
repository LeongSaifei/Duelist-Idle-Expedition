class_name InputActions
extends RefCounted
## Canonical semantic input action table and rebinding API backed by Godot's InputMap.
## Eliminates scattered raw KEY_* checks for global navigation, modal/drawer escape, and page stepping.

const NAV_BACK := &"nav_back"
const NAV_CONFIRM := &"nav_confirm"
const NAV_TAB_PREV := &"nav_tab_prev"
const NAV_TAB_NEXT := &"nav_tab_next"
const NAV_LEFT := &"nav_left"
const NAV_RIGHT := &"nav_right"
const NAV_UP := &"nav_up"
const NAV_DOWN := &"nav_down"
const NAV_BAG := &"nav_bag"
const NAV_SHOP := &"nav_shop"
const BATTLE_PAUSE := &"battle_pause"
const TOGGLE_MUTE := &"toggle_mute"

const PAGE_BY_ACTION := {
	&"nav_page_1": "expedition",
	&"nav_page_2": "roster",
	&"nav_page_3": "camp",
	&"nav_page_4": "pvp",
	&"nav_page_5": "settings",
	&"nav_page_6": "achievements",
	&"nav_page_7": "almanac",
	&"nav_page_8": "codex",
	&"nav_page_9": "forge",
	&"nav_shop": "shop",
	&"nav_bag": "bag",
}

const DEFAULT_BINDINGS := {
	&"nav_back": [KEY_ESCAPE],
	&"nav_confirm": [KEY_ENTER, KEY_KP_ENTER],
	&"nav_tab_prev": [KEY_Q],
	&"nav_tab_next": [KEY_E],
	&"nav_left": [KEY_LEFT, KEY_A],
	&"nav_right": [KEY_RIGHT, KEY_D],
	&"nav_up": [KEY_UP, KEY_W],
	&"nav_down": [KEY_DOWN, KEY_S],
	&"nav_bag": [KEY_B],
	&"nav_shop": [KEY_0],
	&"nav_page_1": [KEY_1],
	&"nav_page_2": [KEY_2],
	&"nav_page_3": [KEY_3],
	&"nav_page_4": [KEY_4],
	&"nav_page_5": [KEY_5],
	&"nav_page_6": [KEY_6],
	&"nav_page_7": [KEY_7],
	&"nav_page_8": [KEY_8],
	&"nav_page_9": [KEY_9],
	&"battle_pause": [KEY_SPACE],
	&"toggle_mute": [KEY_M],
}

const DEFAULT_JOYPAD_BINDINGS := {
	&"nav_back": [JOY_BUTTON_B],
	&"nav_confirm": [JOY_BUTTON_A],
	&"nav_tab_prev": [JOY_BUTTON_LEFT_SHOULDER],
	&"nav_tab_next": [JOY_BUTTON_RIGHT_SHOULDER],
	&"nav_left": [JOY_BUTTON_DPAD_LEFT],
	&"nav_right": [JOY_BUTTON_DPAD_RIGHT],
	&"nav_up": [JOY_BUTTON_DPAD_UP],
	&"nav_down": [JOY_BUTTON_DPAD_DOWN],
	&"battle_pause": [JOY_BUTTON_START],
}

static var _custom_overrides: Dictionary = {}


static func ensure_registered() -> void:
	for action_name: StringName in DEFAULT_BINDINGS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var keys: Array = _custom_overrides.get(String(action_name), DEFAULT_BINDINGS[action_name])
			_apply_keys(action_name, keys)


static func rebind(action_name: StringName, keycodes: Array) -> bool:
	if not DEFAULT_BINDINGS.has(action_name) or keycodes.is_empty():
		return false
	ensure_registered()
	var normalized: Array[int] = []
	for k in keycodes:
		normalized.append(int(k))
	_custom_overrides[String(action_name)] = normalized
	InputMap.action_erase_events(action_name)
	_apply_keys(action_name, normalized)
	return true


static func reset_to_defaults() -> void:
	_custom_overrides.clear()
	for action_name: StringName in DEFAULT_BINDINGS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		InputMap.action_erase_events(action_name)
		_apply_keys(action_name, DEFAULT_BINDINGS[action_name])


static func export_overrides() -> Dictionary:
	return _custom_overrides.duplicate(true)


static func apply_overrides(overrides: Dictionary) -> void:
	reset_to_defaults()
	for raw_name in overrides.keys():
		var action_name := StringName(str(raw_name))
		var val: Variant = overrides[raw_name]
		if val is Array and not val.is_empty():
			rebind(action_name, val)


static func matches(event: InputEvent, action_name: StringName) -> bool:
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return false
	elif event is InputEventJoypadButton:
		if not event.pressed:
			return false
	else:
		return false
	if not InputMap.has_action(action_name):
		ensure_registered()
	return InputMap.event_is_action(event, action_name, true)


## Signed page-local tab movement. The almanac uses Shift to browse a season.
static func tab_step(event: InputEventKey, allow_shift := false) -> int:
	var key := event
	if allow_shift and event.shift_pressed:
		key = event.duplicate()
		key.shift_pressed = false
	if matches(key, NAV_TAB_PREV):
		return -1
	if matches(key, NAV_TAB_NEXT):
		return 1
	return 0


static func matched_page(event: InputEvent) -> String:
	for action: StringName in PAGE_BY_ACTION:
		if matches(event, action):
			return PAGE_BY_ACTION[action]
	return ""


static func _apply_keys(action_name: StringName, keycodes: Array) -> void:
	for kc in keycodes:
		var ev := InputEventKey.new()
		ev.keycode = int(kc)
		InputMap.action_add_event(action_name, ev)
	var joy_buttons: Array = DEFAULT_JOYPAD_BINDINGS.get(action_name, [])
	for jb in joy_buttons:
		var jev := InputEventJoypadButton.new()
		jev.button_index = int(jb) as JoyButton
		InputMap.action_add_event(action_name, jev)


static func display_label(action_name: StringName) -> String:
	ensure_registered()
	var events := InputMap.action_get_events(action_name)
	if events.is_empty():
		var fallback: Array = DEFAULT_BINDINGS.get(action_name, [])
		return _format_keycode(int(fallback[0])) if not fallback.is_empty() else ""
	for ev in events:
		if ev is InputEventKey:
			return _format_keycode(int(ev.keycode))
	return ""


static func _format_keycode(kc: int) -> String:
	match kc:
		KEY_ESCAPE: return "Esc"
		KEY_SPACE: return "Space"
		KEY_ENTER, KEY_KP_ENTER: return "Enter"
		KEY_TAB: return "Tab"
		KEY_BACKSPACE: return "Bksp"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
	return OS.get_keycode_string(kc)
