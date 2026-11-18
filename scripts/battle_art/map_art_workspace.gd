extends Control
## F6 entry: art-only workspace; the source files own all map geometry.
func _ready() -> void:
	var window:=get_window()
	window.title="关卡美术编辑器 · 主题与季节"
	window.transparent=false;window.transparent_bg=false;window.borderless=false;window.unfocusable=false
	window.always_on_top=false;window.mode=Window.MODE_WINDOWED
	window.gui_embed_subwindows=true
	window.size=Vector2i(1440,960);window.content_scale_size=Vector2i(1440,960)
	window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var editor:=preload("res://tools/battle_lab/ui/map_theme_editor.gd").new()
	add_child(editor)
	editor.back_requested.connect(func():get_tree().quit())
	editor.open_level("r1_s1")
