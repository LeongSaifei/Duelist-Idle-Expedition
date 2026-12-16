extends Label
## Opt-in tester overlay. Sample only on the UI thread; never walk worker state.
const WINDOW := 600
var costs: Array[int] = []
var index := 0
var refresh_us := 0
var over := 0
var total := 0
var peak := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(12, 48)
	add_theme_font_size_override("font_size", 15)
	add_theme_color_override("font_color", Color("e6fff7"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.02, 0.06, 0.11, 0.94)
	panel.set_content_margin_all(10)
	panel.set_corner_radius_all(6)
	add_theme_stylebox_override("normal",panel)
	hide()
	reset_samples()

func reset_samples() -> void:
	costs.clear()
	index = 0
	refresh_us = 0
	over = 0
	total = 0
	peak = 0
	text = "F3  ·  PvE v2 性能监控  |  等待战斗帧"

func record(advance_us: int, snapshot_us: int, event_us: int, board_us: int, session, force := false) -> void:
	var cost := advance_us + snapshot_us
	if costs.size() < WINDOW:
		costs.append(cost)
	else:
		costs[index] = cost
	index = (index + 1) % WINDOW
	total += 1
	peak = maxi(peak,cost)
	if cost > 5000:
		over += 1
	var now := Time.get_ticks_usec()
	if now < refresh_us and not force:
		return
	refresh_us = now + 250000
	var sorted := costs.duplicate()
	sorted.sort()
	var p99: float = sorted[ceili(sorted.size()*0.99)-1] / 1000.0
	var diag: Dictionary = session.diagnostics()
	var buf: Dictionary = diag.get("buffer",{})
	text = "F3  ·  PvE v2   |   %d FPS   |   第 %d 波\n" % [Engine.get_frames_per_second(),diag.get("wave_index",0)]
	text += "核心 %.3f ms   推进 %.3f   快照 %.3f\n" % [cost/1000.0,advance_us/1000.0,snapshot_us/1000.0]
	text += "近 %d 帧 P99 %.3f ms   峰值 %.3f ms\n" % [costs.size(),p99,peak/1000.0]
	text += "超 5 ms  %d / %d   缓冲 %d / %d   欠载 %d\n" % [over,total,buf.get("buffered",0),buf.get("capacity",0),diag.get("underflow_count",0)]
	text += "事件 %.3f ms   棋盘提交 %.3f ms   不含绘制" % [event_us/1000.0,board_us/1000.0]
