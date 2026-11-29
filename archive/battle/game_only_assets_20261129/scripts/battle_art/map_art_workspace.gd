extends Control
## F6 entry: art-only workspace; the source files own all map geometry.
func _ready() -> void:
	var window:=get_window()
	window.title=GameText.battle_ui("map_art_workspace.ready.window_title")
	window.transparent=false;window.transparent_bg=false;window.borderless=false;window.unfocusable=false
	window.always_on_top=false;window.mode=Window.MODE_WINDOWED
	window.gui_embed_subwindows=true
	window.unresizable=false;window.min_size=Vector2i(920,560)
	window.size=Vector2i(1280,800);window.content_scale_size=Vector2i(1120,700)
	window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var editor:=preload("res://tools/battle_lab/ui/map_theme_editor.gd").new()
	add_child(editor)
	get_tree().auto_accept_quit=false
	window.close_requested.connect(editor.request_close)
	editor.close_requested.connect(func():get_tree().quit())
