extends Node
## Own only our menu items; leave macOS Services, Hide and Quit intact.
signal action_requested(action: String)
var _items: Array[Dictionary] = []
var _menus: Array[RID] = []

func _ready() -> void:
	if OS.get_name() != "macOS" or DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return
	if not NativeMenu.has_feature(NativeMenu.FEATURE_GLOBAL_MENU):
		return
	var app := NativeMenu.get_system_menu(NativeMenu.APPLICATION_MENU_ID)
	_add(app, GameText.interface("macos_menu.ready"), "settings", KEY_MASK_META | KEY_COMMA, 0)
	var main := NativeMenu.get_system_menu(NativeMenu.MAIN_MENU_ID)
	var game := NativeMenu.create_menu()
	_menus.append(game)
	NativeMenu.add_submenu_item(main, GameText.interface("macos_menu.ready_2"), game)
	for entry in [[GameText.interface("macos_menu.ready_3"), "show", KEY_MASK_META | KEY_0], [GameText.interface("macos_menu.ready_4"), "roster", KEY_MASK_META | KEY_1], [GameText.interface("macos_menu.ready_5"), "expedition", KEY_MASK_META | KEY_2], [GameText.interface("macos_menu.ready_6"), "codex", KEY_MASK_META | KEY_3], [GameText.interface("macos_menu.ready_7"), "achievements", 0], [GameText.interface("macos_menu.ready_8"), "save", KEY_MASK_META | KEY_S]]:
		_add(game, entry[0], entry[1], entry[2])
	var window := NativeMenu.get_system_menu(NativeMenu.WINDOW_MENU_ID)
	for entry in [[GameText.interface("macos_menu.ready_3"), "show"], [GameText.interface("macos_menu.ready_9"), "compact"], [GameText.interface("macos_menu.ready_10"), "hide"], [GameText.interface("macos_menu.ready_11"), "reset_windows"]]:
		_add(window, entry[0], entry[1])
	var dock := NativeMenu.get_system_menu(NativeMenu.DOCK_MENU_ID)
	_add(dock, GameText.interface("macos_menu.ready_3"), "show")
	_add(dock, GameText.interface("macos_menu.ready"), "settings")

func _add(menu: RID, label: String, action: String, accelerator := 0, index := -1) -> void:
	var tag := "expedition_guild:" + action
	NativeMenu.add_item(menu, label, _activate, Callable(), tag, accelerator, index)
	_items.append({"menu": menu, "tag": tag})

func _activate(tag: Variant) -> void:
	# Defer native callbacks so quitting cannot free a menu while it is closing.
	action_requested.emit.call_deferred(String(tag).trim_prefix("expedition_guild:"))

func _exit_tree() -> void:
	for entry in _items:
		var index := NativeMenu.find_item_index_with_tag(entry.menu, entry.tag)
		if index >= 0:
			NativeMenu.remove_item(entry.menu, index)
	for menu in _menus:
		var main := NativeMenu.get_system_menu(NativeMenu.MAIN_MENU_ID)
		var index := NativeMenu.find_item_index_with_submenu(main, menu)
		if index >= 0:
			NativeMenu.remove_item(main, index)
		NativeMenu.free_menu(menu)
