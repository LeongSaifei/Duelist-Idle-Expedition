class_name InputActions
extends RefCounted
## Canonical semantic input action table and rebinding API backed by Godot's InputMap.
## Eliminates scattered raw KEY_* checks for global navigation, modal/drawer escape, and page stepping.

const NAV_BACK := &"nav_back"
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
const SHOW_HELP := &"show_help"

const NAV_PAGE_ACTIONS: Array[StringName] = [
	&"nav_page_1",
	&"nav_page_2",
	&"nav_page_3",
	&"nav_page_4",
	&"nav_page_5",
	&"nav_page_6",
	&"nav_page_7",
	&"nav_page_8",
	&"nav_page_9",
]

const DEFAULT_BINDINGS := {
	&"nav_back": [KEY_ESCAPE],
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
	&"show_help": [KEY_F1],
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
	ensure_registered()
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return false
		if InputMap.event_is_action(key_ev, action_name, true):
			return true
		# Also match keycode directly for synthetic unit-test InputEventKey objects without physical_keycode.
		for bound in InputMap.action_get_events(action_name):
			if bound is InputEventKey and (bound as InputEventKey).keycode == key_ev.keycode:
				return true
	return false


static func matched_page_index(event: InputEvent) -> int:
	for idx in NAV_PAGE_ACTIONS.size():
		if matches(event, NAV_PAGE_ACTIONS[idx]):
			return idx
	return -1


static func _apply_keys(action_name: StringName, keycodes: Array) -> void:
	for kc in keycodes:
		var ev := InputEventKey.new()
		ev.keycode = int(kc)
		ev.physical_keycode = int(kc)
		InputMap.action_add_event(action_name, ev)
