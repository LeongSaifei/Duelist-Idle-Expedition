extends VBoxContainer
## 数值编辑器（**仅测试期**，正式版连同 settings 里的入口一起删掉）。
##
## 它只是 `scripts/models/tuning.gd` 的一张脸：一个输入框对应一个参数，
## 回车（或点别处）就写回去，写回那一刻全游戏立刻按新值算 —— 不用重启、不用改代码。
##
## 设计上刻意做得"笨"：
## - 每行显示的是**当前真实值**，不是上一次输入的内容；
## - 打不进去的数字不写，改成高亮并退回真实值（不静默写 0）；
## - 改过的项前面有个 `*`，一眼看出"这一版跟默认哪里不一样"。
##
## 为什么不做成滑条：调参时更常见的动作是"输入一个准确数字"，而不是拖着找手感。
## 滑条留在以后做手感微调时再加。

signal changed

const Tuning = preload("res://scripts/models/tuning.gd")
const UI = preload("res://scripts/views/ui_theme.gd")

const LABEL_WIDTH := 260
const FIELD_WIDTH := 96

var _search: LineEdit
var _status: Label
var _list: VBoxContainer
## key → 输入框。刷新时按 key 回填，不依赖节点顺序。
var _fields: Dictionary = {}
## key → 行容器。搜索时整行显隐。
var _lines: Dictionary = {}
## 分组标题：group → Label。搜索时把没有命中的组标题也藏掉。
var _headings: Dictionary = {}


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_build_toolbar()
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	add_child(_list)
	_build_rows()
	refresh()


func _build_toolbar() -> void:
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	add_child(tools)
	_search = LineEdit.new()
	_search.placeholder_text = "搜索参数（名字或 key）"
	_search.custom_minimum_size = Vector2(220, 28)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text): _apply_filter())
	tools.add_child(_search)
	tools.add_child(_button("恢复默认", _reset_all))
	tools.add_child(_button("保存", _save))
	tools.add_child(_button("载入", _load))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", UI.MUTED)
	add_child(_status)


func _build_rows() -> void:
	var current_group := ""
	for row in Tuning.rows():
		var group := String(row.group)
		if group != current_group:
			if not current_group.is_empty():
				# 组间留一口气：77 行堆在一起时，分组标题是唯一能停眼的地方。
				var gap := Control.new()
				gap.custom_minimum_size.y = 8
				_list.add_child(gap)
			current_group = group
			var heading := Label.new()
			heading.text = group
			heading.add_theme_font_size_override("font_size", 13)
			heading.add_theme_color_override("font_color", UI.ORANGE)
			_list.add_child(heading)
			_headings[group] = heading
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		_list.add_child(line)
		var name := Label.new()
		name.custom_minimum_size.x = LABEL_WIDTH
		name.clip_text = true
		name.add_theme_font_size_override("font_size", 12)
		name.add_theme_color_override("font_color", UI.INK)
		line.add_child(name)
		var field := LineEdit.new()
		field.custom_minimum_size = Vector2(FIELD_WIDTH, 24)
		field.add_theme_font_size_override("font_size", 12)
		line.add_child(field)
		var hint := Label.new()
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.clip_text = true
		hint.add_theme_font_size_override("font_size", 11)
		hint.add_theme_color_override("font_color", UI.MUTED)
		line.add_child(hint)

		var key := String(row.key)
		_fields[key] = field
		_lines[key] = line
		name.set_meta("range_text", "范围 %s 至 %s" % [Tuning.format_value(row, row.min),
			Tuning.format_value(row, row.max)])
		line.set_meta("hint_text", String(row.hint) if not String(row.hint).is_empty() else key)
		line.set_meta("search_text", ("%s %s %s" % [String(row.label), key, group]).to_lower())
		_apply_row_text(row)
		field.text_submitted.connect(func(_text): _commit(key))
		field.focus_exited.connect(func(): _commit(key))


## 把一行的显示回填成当前真实值：名字带改动标记、输入框带当前值、后面跟一行范围。
func _apply_row_text(row: Dictionary) -> void:
	var key := String(row.key)
	var field: LineEdit = _fields.get(key)
	var line: HBoxContainer = _lines.get(key)
	if field == null or line == null:
		return
	var name: Label = line.get_child(0)
	var hint: Label = line.get_child(2)
	var overridden := Tuning.is_overridden(key)
	name.text = ("* " if overridden else "  ") + String(row.label)
	name.add_theme_color_override("font_color", UI.ORANGE if overridden else UI.INK)
	var value: Variant = row.get.call()
	field.text = Tuning.format_value(row, value)
	hint.text = "%s ｜ %s" % [String(line.get_meta("hint_text")), String(name.get_meta("range_text"))]


## 提交一个输入框。非法输入不写值 —— 高亮一下、退回真实值，比静默写个 0 强。
func _commit(key: String) -> void:
	var row := Tuning.entry(key)
	var field: LineEdit = _fields.get(key)
	if row.is_empty() or field == null:
		return
	var parsed: Variant = Tuning.parse_text(row, field.text)
	if parsed == null:
		field.add_theme_color_override("font_color", UI.ORANGE)
		field.text = Tuning.format_value(row, row.get.call())
		return
	field.add_theme_color_override("font_color", UI.INK)
	var applied: Variant = Tuning.set_value(key, parsed)
	field.text = Tuning.format_value(row, applied if applied != null else row.get.call())
	_apply_row_text(row)
	_apply_filter()
	changed.emit()


func refresh() -> void:
	for row in Tuning.rows():
		_apply_row_text(row)
	_apply_filter()


func _reset_all() -> void:
	Tuning.reset_all()
	refresh()
	_status.text = "已全部恢复默认（覆盖表清空）。"
	changed.emit()


func _save() -> void:
	var ok := Tuning.save_to()
	_status.text = ("已保存 %d 项改动到 %s" % [Tuning.overridden_count(),
		Tuning.loaded_state().path]) if ok else "保存失败：写不了 user://tuning.json"


func _load() -> void:
	var applied := Tuning.load_from()
	refresh()
	_status.text = ("已载入 %d 项改动。" % applied) if applied > 0 else "没有可载入的覆盖值（文件不存在，或里面没有有效项）。"
	if applied > 0:
		changed.emit()


func _apply_filter() -> void:
	var needle := _search.text.strip_edges().to_lower() if _search != null else ""
	var visible_per_group := {}
	for row in Tuning.rows():
		var key := String(row.key)
		var line: Control = _lines.get(key)
		if line == null:
			continue
		var hit := needle.is_empty() or String(line.get_meta("search_text")).contains(needle)
		line.visible = hit
		if hit:
			visible_per_group[String(row.group)] = true
	for group in _headings.keys():
		(_headings[group] as Control).visible = bool(visible_per_group.get(group, false))
	_status.text = "%d 项 · 已改 %d 项 · 文件 %s" % [Tuning.rows().size(), Tuning.overridden_count(),
		Tuning.loaded_state().path]


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 28
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button
