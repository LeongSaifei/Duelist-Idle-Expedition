extends Control
## Simple samurai sprites share a 32px grid and integer-only display scaling.
const UI = preload("res://scripts/views/ui_theme.gd")
const DESIGNS := {
	"first_party": ["party", 1, "91aaa5"], "full_roster": ["party", 3, "c5aa76"],
	"level_5": ["upgrade", 1, "91aaa5"], "level_10": ["member", 2, "ab5748"],
	"level_20": ["weapon", 3, "c5aa76"], "break_first": ["metal", 2, "91aaa5"],
	"spec_first": ["skill", 1, "ab5748"], "spec_all": ["book", 3, "91aaa5"],
	"gear_5": ["weapon", 1, "91aaa5"], "gear_10": ["forge", 3, "ab5748"],
	"camp_5": ["camp", 1, "ab5748"], "camp_10": ["home", 2, "c5aa76"],
	"camp_20": ["camp", 3, "c5aa76"], "gold_10000": ["coin", 2, "c5aa76"],
	"all_level_10": ["party", 2, "ab5748"]
}
const ARTWORK := {
	"first_party": preload("res://assets/ui/icons/source/achievements/first_party.png"),
	"full_roster": preload("res://assets/ui/icons/source/achievements/full_roster.png"),
	"level_5": preload("res://assets/ui/icons/source/achievements/level_5.png"),
	"level_10": preload("res://assets/ui/icons/source/achievements/level_10.png"),
	"level_20": preload("res://assets/ui/icons/source/achievements/level_20.png"),
	"break_first": preload("res://assets/ui/icons/source/achievements/break_first.png"),
	"spec_first": preload("res://assets/ui/icons/source/achievements/spec_first.png"),
	"spec_all": preload("res://assets/ui/icons/source/achievements/spec_all.png"),
	"gear_5": preload("res://assets/ui/icons/source/achievements/gear_5.png"),
	"gear_10": preload("res://assets/ui/icons/source/achievements/gear_10.png"),
	"camp_5": preload("res://assets/ui/icons/source/achievements/camp_5.png"),
	"camp_10": preload("res://assets/ui/icons/source/achievements/camp_10.png"),
	"camp_20": preload("res://assets/ui/icons/source/achievements/camp_20.png"),
	"gold_10000": preload("res://assets/ui/icons/source/achievements/gold_10000.png"),
	"all_level_10": preload("res://assets/ui/icons/source/achievements/all_level_10.png"),
}
var achievement_id := "first_party"
var unlocked := false
var motion_enabled := true
var phase := 0.0
var burst := 0.0
var watched_window: Window

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(64, 64)
	visibility_changed.connect(_sync_playback)
	_attach_window()

func _enter_tree() -> void:
	call_deferred("_attach_window")

func _attach_window() -> void:
	if not is_inside_tree():
		return
	if watched_window != get_window():
		if is_instance_valid(watched_window) and watched_window.visibility_changed.is_connected(_sync_playback):
			watched_window.visibility_changed.disconnect(_sync_playback)
		watched_window = get_window()
		watched_window.visibility_changed.connect(_sync_playback)
	_sync_playback()

func _exit_tree() -> void:
	if is_instance_valid(watched_window) and watched_window.visibility_changed.is_connected(_sync_playback):
		watched_window.visibility_changed.disconnect(_sync_playback)
	watched_window = null

func configure(id: String, done: bool) -> void:
	if achievement_id != id:
		phase = float(DESIGNS.keys().find(id)) * 0.37
	achievement_id = id
	unlocked = done
	_sync_playback()

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		burst = 0.0
	_sync_playback()

func celebrate() -> void:
	burst = 1.0 if motion_enabled else 0.0
	_sync_playback()

func _sync_playback() -> void:
	set_process(is_inside_tree() and is_visible_in_tree() and get_window().visible and motion_enabled and (unlocked or burst > 0))
	queue_redraw()

func _process(delta: float) -> void:
	phase += delta
	burst = maxf(0.0, burst - delta / 0.85)
	queue_redraw()

func _draw() -> void:
	var design: Array = DESIGNS.get(achievement_id, DESIGNS.first_party)
	var center := size / 2.0
	var radius := minf(size.x, size.y) * 0.43
	var accent := Color(str(design[2])) if unlocked else Color("a79d88")
	var time := phase if motion_enabled and unlocked else 0.0
	var lift := roundf(sin(time * 2.0))
	var artwork: Texture2D = ARTWORK.get(achievement_id, ARTWORK.first_party)
	var destination := artwork_rect()
	destination.position.y -= lift
	draw_texture_rect(artwork, destination, false,
		Color.WHITE if unlocked else Color(0.58, 0.58, 0.58, 0.82))
	if not unlocked:
		draw_texture_rect(UI.icon("lock"), Rect2(center + Vector2(16, 14), Vector2(12, 12)), false)
	if burst > 0:
		for index in 6:
			var direction := Vector2.from_angle(TAU * index / 6)
			var distance := radius * (1.0 + (1.0 - burst) * 0.25)
			draw_line(center + direction * distance, center + direction * (distance + 3 * burst), Color(accent, burst), 1, false)


func artwork_rect() -> Rect2:
	var factor := maxi(1, floori(minf(size.x, size.y) / 32.0))
	var extent := Vector2.ONE * (32 * factor)
	return Rect2(((size - extent) / 2.0).floor(), extent)
