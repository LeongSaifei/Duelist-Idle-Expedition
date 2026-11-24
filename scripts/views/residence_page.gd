extends VBoxContainer

@onready var roster = $Roster
@onready var monsters = $Monsters
@onready var tabs: HBoxContainer = $Tabs
@onready var people_tab: Button = $Tabs/People
@onready var monster_tab: Button = $Tabs/Monsters

func _ready() -> void:
	people_tab.pressed.connect(show_monsters.bind(false, true))
	monster_tab.pressed.connect(show_monsters.bind(true, true))
	show_monsters(false)

func show_monsters(enabled: bool, focus_tab := false) -> void:
	var browser = monsters if enabled else roster
	var heading: HBoxContainer = browser.index_view.heading.get_parent()
	if tabs.get_parent() != heading:
		tabs.reparent(heading, false)
		heading.move_child(tabs, 0)
	roster.visible = not enabled
	monsters.visible = enabled
	people_tab.set_pressed_no_signal(not enabled)
	monster_tab.set_pressed_no_signal(enabled)
	if focus_tab and is_visible_in_tree():
		var active := monster_tab if enabled else people_tab
		active.grab_focus.call_deferred()
