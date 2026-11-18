@tool
extends Node2D
## Fixed-composition art reference; no gameplay terrain is inferred from illustration.
const CANVAS:=Vector2(1536,1024)
var elapsed:=0.0
var paused:=false
func _ready() -> void:
	if not Engine.is_editor_hint():
		get_viewport().transparent_bg=true
		get_window().title="武士空岛 · 2.5D 场景预览（空格暂停）"
		_fit()
		get_viewport().size_changed.connect(_fit)
func _fit() -> void:
	var available:=get_viewport_rect().size
	var factor:=minf(available.x/CANVAS.x,available.y/CANVAS.y)
	scale=Vector2.ONE*factor
	position=(available-CANVAS*factor)*.5
func _process(delta: float) -> void:
	if Engine.is_editor_hint():return
	if not paused:elapsed+=minf(delta,.1)
	$Arena.material.set_shader_parameter("clock_seconds",elapsed)
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:paused=not paused
