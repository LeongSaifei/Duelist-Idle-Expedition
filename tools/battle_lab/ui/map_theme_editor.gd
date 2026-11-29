extends Control
## Assign a recipe and its lighting to one formal expedition stage.
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const StageFiles=preload("res://scripts/models/expedition_stage_files.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
const Board=preload("res://tools/battle_lab/ui/board.gd")
const UI=preload("res://scripts/views/shared/ui_theme.gd")

signal close_requested
var assignment_path:=Library.ASSIGNMENTS
var level_id: String
var _source_map: Dictionary
var _source_revision: String
var _saved_skin: Dictionary
var _draft: Dictionary
var _stages:=Expedition.stage_list()

var _level_picker: OptionButton
var _recipe_picker: OptionButton
var _light_picker: OptionButton
var _status: Label
var _layout_label: Label
var _restore: Button
var _save: Button
var _board: Board
var _switch_dialog: ConfirmationDialog
var _pending_level: String
var _fit_zoom:=1.0
var _fit_pan:=Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme=UI.create()
	var paper:=ColorRect.new()
	paper.color=UI.BG
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,16)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	margin.add_child(column)
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",18)
	column.add_child(bar)
	var title:=Label.new()
	title.text="关卡美术"
	title.add_theme_font_size_override("font_size",23)
	bar.add_child(title)
	_level_picker=_picker(bar,"关卡",120)
	for stage in _stages:
		_level_picker.add_item(stage.name)
		_level_picker.set_item_metadata(_level_picker.item_count-1,stage.id)
	_level_picker.item_selected.connect(func(i):_request_level(_level_picker.get_item_metadata(i)))
	_recipe_picker=_picker(bar,"美术方案",226)
	for recipe in Library.theme_ids():
		_recipe_picker.add_item(recipe)
	_recipe_picker.item_selected.connect(func(i):select_recipe(_recipe_picker.get_item_text(i)))
	_light_picker=_picker(bar,"光照",90)
	for profile in Art.LIGHT_PROFILES:
		_light_picker.add_item(Library.LIGHT_LABELS[profile])
	_light_picker.item_selected.connect(func(i):select_light(Art.LIGHT_PROFILES[i]))
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_restore=Button.new()
	_restore.text="还原"
	_restore.tooltip_text="恢复本关已保存的样式"
	_restore.pressed.connect(restore_saved)
	bar.add_child(_restore)
	_save=Button.new()
	_save.text="保存样式"
	UI.primary(_save)
	_save.pressed.connect(save_to_level)
	bar.add_child(_save)

	_board=Board.new()
	_board.art_mode="art"
	_board.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(_board)
	_board.resized.connect(_reset_camera)
	var foot:=HBoxContainer.new()
	foot.add_theme_constant_override("separation",14)
	column.add_child(foot)
	_layout_label=Label.new()
	_layout_label.add_theme_color_override("font_color",UI.MUTED)
	foot.add_child(_layout_label)
	_status=Label.new()
	_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	foot.add_child(_status)
	var camera:=Button.new()
	camera.text="全岛视角"
	camera.tooltip_text="滚轮缩放 · 中键平移 · 点击复位"
	camera.pressed.connect(_reset_camera)
	foot.add_child(camera)

	_switch_dialog=ConfirmationDialog.new()
	_switch_dialog.title="样式尚未保存"
	_switch_dialog.ok_button_text="放弃修改"
	_switch_dialog.cancel_button_text="继续编辑"
	_switch_dialog.confirmed.connect(_leave_draft)
	add_child(_switch_dialog)
	open_level(_stages[0].id)

func _picker(row: Container,caption: String,min_width: int) -> OptionButton:
	var group:=VBoxContainer.new()
	group.add_theme_constant_override("separation",3)
	row.add_child(group)
	var label:=Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",13)
	label.add_theme_color_override("font_color",UI.MUTED)
	group.add_child(label)
	var choice:=OptionButton.new()
	choice.custom_minimum_size.x=min_width
	choice.get_popup().max_size=Vector2i(4096,420)
	group.add_child(choice)
	return choice

func open_level(id: String) -> bool:
	for i in _stages.size():
		if _stages[i].id!=id:continue
		var map:=Expedition.map_of(i)
		if map.is_empty():return false
		level_id=id
		var source := Library.assignment_file(id, assignment_path)
		_source_revision = FileAccess.get_sha256(source) if FileAccess.file_exists(source) else "missing"
		if source != assignment_path:
			var record := StageFiles.read(source)
			var board: Dictionary = Expedition.MAPS.get(record.get("board", ""), {})
			if board.is_empty():
				return false
			_source_map = Library.with_appearance(board, record.art)
		else:
			_source_map = Library.apply_to_map(map, id, assignment_path)
		_saved_skin=Library.appearance_only(_source_map.get("visual",{}))
		_saved_skin.theme=Library.selected_recipe(_saved_skin)
		_level_picker.select(i)
		_layout_label.text="%s   ·   %s   ·   %d × %d"%[level_id,_source_map.id,_source_map.width,_source_map.height]
		_draft=_saved_skin.duplicate(true)
		_refresh()
		_reset_camera()
		return true
	return false

func _base_skin(recipe: String) -> Dictionary:
	if recipe==_saved_skin.theme:return _saved_skin.duplicate(true)
	var skin:={"theme":recipe}
	if _saved_skin.has("seed"):skin.seed=_saved_skin.seed
	return skin

func select_recipe(recipe: String) -> void:
	if recipe==_draft.theme or recipe not in Library.theme_ids():return
	var refit:=_in_full_view()
	_draft=_base_skin(recipe)
	_refresh()
	if refit:_reset_camera()

func select_light(profile: String) -> void:
	if profile not in Art.LIGHT_PROFILES:return
	_draft=_base_skin(_draft.theme)
	var current: Dictionary=_draft.get("effects",{}).duplicate(true)
	var default_light: String=Library.recipe(_draft.theme).effects.profile
	if profile!=current.get("profile",default_light):
		if profile==default_light:current.erase("profile")
		else:current.profile=profile
		if current.is_empty():_draft.erase("effects")
		else:_draft.effects=current
	_refresh()

func preview_map() -> Dictionary:
	return Library.with_appearance(_source_map,_draft,true)

func _reset_camera() -> void:
	_board.fit_art_camera()
	_fit_zoom=_board.zoom
	_fit_pan=_board.pan

func _in_full_view() -> bool:
	return is_equal_approx(_board.zoom,_fit_zoom) and _board.pan.is_equal_approx(_fit_pan)

func restore_saved() -> void:
	var refit: bool=_draft.get("theme")!=_saved_skin.theme and _in_full_view()
	_draft=_saved_skin.duplicate(true)
	_refresh()
	if refit:_reset_camera()

func has_unsaved_changes() -> bool:
	return _draft!=_saved_skin

func _refresh() -> void:
	var map:=preview_map()
	var style:=Art.settings(map)
	_recipe_picker.select(Library.theme_ids().find(style.theme))
	_light_picker.select(Art.LIGHT_PROFILES.find(style.effects.profile))
	_board.set_view(map,{},[],false,"")
	var dirty:=has_unsaved_changes()
	_restore.disabled=not dirty
	_save.disabled=not dirty
	_status.text="有未保存的修改" if dirty else "已保存"
	_status.add_theme_color_override("font_color",UI.ORANGE if dirty else UI.MUTED)

func save_to_level() -> Array[String]:
	if not has_unsaved_changes():return []
	var errors:=Art.validate(preview_map())
	if errors.is_empty():errors=Library.save_assignment(level_id,_draft,assignment_path,_source_revision)
	if errors.is_empty():
		_source_revision = FileAccess.get_sha256(Library.assignment_file(level_id, assignment_path))
		_saved_skin=_draft.duplicate(true)
		_refresh()
	else:
		_status.text=errors[0]
		_status.add_theme_color_override("font_color",UI.ORANGE)
	return errors

func _request_level(id: String) -> void:
	if id==level_id:return
	if not has_unsaved_changes():
		open_level(id)
		return
	for i in _level_picker.item_count:
		if _level_picker.get_item_metadata(i)==level_id:_level_picker.select(i);break
	_pending_level=id
	_switch_dialog.dialog_text="放弃本关的修改并切换关卡？"
	_switch_dialog.popup_centered()

func request_close() -> void:
	if not has_unsaved_changes():
		close_requested.emit()
		return
	_pending_level=""
	_switch_dialog.dialog_text="放弃本关的修改并关闭编辑器？"
	_switch_dialog.popup_centered()

func _leave_draft() -> void:
	if _pending_level.is_empty():close_requested.emit()
	else:open_level(_pending_level)
