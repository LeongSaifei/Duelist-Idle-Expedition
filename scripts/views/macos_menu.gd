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
	_add(app, "设置…", "settings", KEY_MASK_META | KEY_COMMA, 0)
	var main := NativeMenu.get_system_menu(NativeMenu.MAIN_MENU_ID)
	var game := NativeMenu.create_menu()
	_menus.append(game)
	NativeMenu.add_submenu_item(main, "旅团", game)
	for entry in [["显示营地", "show", KEY_MASK_META | KEY_0], ["旅团整备", "roster", KEY_MASK_META | KEY_1], ["远征地图", "expedition", KEY_MASK_META | KEY_2], ["异闻图鉴", "codex", KEY_MASK_META | KEY_3], ["旅途成就", "achievements", 0], ["保存进度", "save", KEY_MASK_META | KEY_S]]:
		_add(game, entry[0], entry[1], entry[2])
	var window := NativeMenu.get_system_menu(NativeMenu.WINDOW_MENU_ID)
	for entry in [["显示营地", "show"], ["切换悬浮窗", "compact"], ["隐藏营地", "hide"], ["重置窗口位置", "reset_windows"]]:
		_add(window, entry[0], entry[1])
	var dock := NativeMenu.get_system_menu(NativeMenu.DOCK_MENU_ID)
	_add(dock, "显示营地", "show")
	_add(dock, "设置…", "settings")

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
