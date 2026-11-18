extends "res://tools/battle_lab/ui/map_art_editor.gd"
## Primary appearance workspace. Source geometry and combat rules are immutable.
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
const Pve=preload("res://scripts/pve/pve_level.gd")
var level_id := ""
var assignment_path := Library.ASSIGNMENTS
var _source_map: Dictionary={}
var _saved_visual: Dictionary={}
var _selectors: Dictionary={}
var _level_picker: OptionButton
var _map_description: Label
var _brush_picker: OptionButton
var _pending_level := ""
var _switch_dialog: ConfirmationDialog
var _level_rows: Array=[]
var _appearance_panel: VBoxContainer
var _motion_toggle: CheckButton
var _external_documents: Dictionary={}

func _build_ui() -> void:
	theme=Theme.new();theme.default_font_size=14
	var font:=SystemFont.new()
	font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC","sans-serif"])
	theme.default_font=font
	for type in ["Label","Button","CheckButton","OptionButton","SpinBox"]:theme.set_color("font_color",type,COL_TEXT)
	var background:=ColorRect.new();background.color=COL_BG;background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(background);background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new();add_child(margin);margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,14)
	var columns:=HBoxContainer.new();columns.add_theme_constant_override("separation",14);margin.add_child(columns)
	var panel:=_make_panel(COL_PANEL,COL_BORDER);panel.custom_minimum_size.x=306;columns.add_child(panel)
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;panel.add_child(scroll)
	var controls:=VBoxContainer.new();controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL;controls.add_theme_constant_override("separation",8);scroll.add_child(controls)
	controls.add_child(_label("关卡美术",22))
	controls.add_child(_label("只编辑外观 · 地图规格来自源文件",12,COL_MUTED))
	_level_picker=OptionButton.new();_level_picker.name="LevelPicker"
	_level_rows=available_levels()
	for entry in _level_rows:
		_level_picker.add_item(entry.label);_level_picker.set_item_metadata(_level_picker.item_count-1,entry.id)
	_level_picker.item_selected.connect(func(index):_request_level(str(_level_picker.get_item_metadata(index))))
	controls.add_child(_level_picker)
	_art_button(controls,"载入地图文件…",_on_load_pressed)
	_map_description=_label("",12,COL_MUTED,true);controls.add_child(_map_description)
	controls.add_child(HSeparator.new())
	_picker(controls,"主题方案","theme",Art.THEMES,Library.catalog().themes)
	_picker(controls,"季节","season",Art.SEASONS,Library.catalog().seasons)
	_picker(controls,"光照","profile",Art.LIGHT_PROFILES,{"morning":"清晨","day":"白昼","dusk":"黄昏","night":"月夜"})
	_picker(controls,"远景","background",Art.BACKGROUNDS,Library.catalog().backgrounds)
	_picker(controls,"地面风格","floor_style",Art.FLOOR_STYLES,Library.catalog().floor_styles)
	_picker(controls,"外围景组","dressing",Art.DRESSINGS,Library.catalog().dressings)
	_picker(controls,"飘落物","weather",Art.WEATHER,Library.catalog().weather)
	_picker(controls,"岛缘","edge_style",Art.EDGE_STYLES,{"floating":"悬浮空岛","garden":"平地石庭"})
	for spec in [["decor_density","景物密度"],["fog","薄雾"],["wind","风力"]]:
		var row:=HBoxContainer.new();controls.add_child(row)
		var label:=_label(spec[1],13,COL_MUTED);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(label)
		var spin:=SpinBox.new();spin.min_value=0;spin.max_value=1;spin.step=.05;spin.custom_minimum_size.x=100;row.add_child(spin)
		spin.value_changed.connect(_option_changed.bind(str(spec[0])));_selectors[spec[0]]=spin
	_motion_toggle=CheckButton.new();_motion_toggle.text="动态水面、风与飘落物";_style_button(_motion_toggle,false,true)
	_motion_toggle.toggled.connect(_option_changed.bind("motion"));controls.add_child(_motion_toggle)
	controls.add_child(HSeparator.new())
	controls.add_child(_label("局部美术",16))
	_brush_picker=OptionButton.new()
	for kind in Art.MATERIALS:
		_brush_picker.add_item("地面 · "+{"stone":"灰石","slate":"青板岩","cedar":"杉木","karesansui":"砂庭","sandstone":"砂石","broken":"旧地","reclaimed":"苔石","earth":"泥地","moss":"苔地"}[kind]);_brush_picker.set_item_metadata(_brush_picker.item_count-1,"material:"+kind)
	for prop in Art.PERIMETER_PROPS:
		var old_labels: Dictionary={"pine":"松","maple":"枫","sakura":"樱树","bamboo":"竹丛","snow_pine":"雪松","stone_basin":"手水钵","wall":"断墙","gate":"鸟居","boulder":"岩石","shrub":"灌木","banner_fence":"旗栅","steps":"石阶","shrine_precinct":"石塔","jinmaku_camp":"阵幕","yagura_gate":"瞭望橹","none":"留白"}
		var caption: String=old_labels.get(prop,Library.catalog().get("perimeter_props",{}).get(prop,prop))
		_brush_picker.add_item("外围 · "+caption);_brush_picker.set_item_metadata(_brush_picker.item_count-1,"perimeter:"+prop)
	for decor in Art.DECORATIONS:
		_brush_picker.add_item("格内 · "+{"none":"清除装饰","reeds":"芦苇","mossy_rocks":"苔石","root_stump":"树桩","shrub":"灌木","maple_leaves":"枫叶","abandoned_spear":"弃矛","stone_lantern":"石灯","war_banner":"战旗"}[decor]);_brush_picker.set_item_metadata(_brush_picker.item_count-1,"decoration:"+decor)
	_brush_picker.add_item("恢复自动美术");_brush_picker.set_item_metadata(_brush_picker.item_count-1,"clear")
	_brush_picker.item_selected.connect(func(index):_select_art(str(_brush_picker.get_item_metadata(index))))
	controls.add_child(_brush_picker)
	controls.add_child(_label("左键绘制外观；右键恢复自动外观。\n河流、部署位、桥梁通行与尺寸保持源文件定义。",12,COL_MUTED,true))
	_art_button(controls,"换一组自动变化",regenerate)
	var stage:=VBoxContainer.new();stage.size_flags_horizontal=Control.SIZE_EXPAND_FILL;stage.size_flags_vertical=Control.SIZE_EXPAND_FILL;columns.add_child(stage)
	var top:=HBoxContainer.new();stage.add_child(top)
	_header_label=_label("",15);_header_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(_header_label)
	_art_button(top,"撤销",undo_edit);_art_button(top,"重做",redo_edit);_art_button(top,"适应窗口",func():_board.reset_camera())
	var views:=OptionButton.new()
	for title in ["美术预览","叠加逻辑格"]:views.add_item(title)
	views.item_selected.connect(func(index):_board.art_mode="art" if index==0 else "overlay";_board.queue_redraw());top.add_child(views)
	_board=BoardScript.new();_board.name="AppearancePreview";_board.art_mode="art";_board.size_flags_vertical=Control.SIZE_EXPAND_FILL;stage.add_child(_board)
	_board.cell_clicked.connect(_on_board_cell_clicked);_board.perimeter_clicked.connect(_on_perimeter_clicked)
	var bottom:=HBoxContainer.new();stage.add_child(bottom)
	_error_count_label=_label("",12,COL_GOOD);bottom.add_child(_error_count_label)
	var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bottom.add_child(spacer)
	_art_button(bottom,"导出外观…",_on_save_pressed)
	_art_button(bottom,"保存到此关卡",save_to_level)
	_art_button(bottom,"返回",_on_back_pressed)
	_messages=RichTextLabel.new();_messages.custom_minimum_size.y=44;_messages.add_theme_font_size_override("normal_font_size",12);stage.add_child(_messages)
	_build_dialogs();_save_dialog.title="导出关卡美术配置";_save_dialog.current_file="appearance.json"
	_switch_dialog=ConfirmationDialog.new();_switch_dialog.dialog_text="切换地图会丢弃未保存的外观修改。";_switch_dialog.confirmed.connect(func():open_level(_pending_level));_switch_dialog.canceled.connect(_sync_controls);add_child(_switch_dialog)
	_polish_inputs(self)
	_brush=str(_brush_picker.get_item_metadata(0))

func _picker(parent: Node,title: String,key: String,values: Array,labels: Dictionary) -> void:
	var row:=HBoxContainer.new();parent.add_child(row)
	var label:=_label(title,13,COL_MUTED);label.custom_minimum_size.x=76;row.add_child(label)
	var choice:=OptionButton.new();choice.name=key.to_pascal_case()+"Picker";choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for value in values:
		var text = labels.get(value,value)
		choice.add_item(str(text.get("name",value)) if text is Dictionary else str(text));choice.set_item_metadata(choice.item_count-1,value)
	choice.item_selected.connect(func(index):_option_changed(choice.get_item_metadata(index),key))
	row.add_child(choice);_selectors[key]=choice

static func available_levels() -> Array:
	var rows:=[]
	for level in Expedition.stage_list():rows.append({"id":level.id,"label":"%s · %s"%[level.region_name,level.name],"index":level.index})
	var directory:=DirAccess.open("res://data/pve/levels")
	if directory:
		for file in directory.get_files():
			if file.ends_with(".json"):
				var path: String="res://data/pve/levels/"+file
				var level = JSON.parse_string(FileAccess.get_file_as_string(path))
				if level is Dictionary and Pve.validate(level).is_empty():rows.append({"id":level.id,"label":"样例 · "+str(level.name),"path":path})
	return rows

func _request_level(id: String) -> void:
	if has_unsaved_changes():_pending_level=id;_switch_dialog.popup_centered();_sync_controls()
	else:open_level(id)

func open_level(id: String) -> Array[String]:
	if _external_documents.has(id):
		var document: Dictionary=_external_documents[id].duplicate(true)
		document.map=Library.apply_to_map(document.map,id,assignment_path)
		open_document(document);level_id=id;_sync_controls();return []
	for entry in available_levels():
		if entry.id!=id:continue
		if entry.has("path"):return load_document(entry.path)
		var map_data:=Library.apply_to_map(Expedition.map_of(int(entry.index)),id,assignment_path)
		open_document({"format":Config.FORMAT,"map":map_data,"classes":Config.classes(),"placements":[],"options":Config.default_options()})
		level_id=id;_sync_controls();return []
	return ["未知关卡："+id]

func _sanitize_draft(source: Dictionary) -> Dictionary:
	if source.is_empty():return Examples.expedition_map("pass")
	# Never reshape, pad or repair the source map in an appearance editor.
	var draft:=source.duplicate(true)
	if not draft.has("classes"):draft.classes=Config.classes()
	if not draft.has("placements"):draft.placements=[]
	if not draft.has("options"):draft.options=Config.default_options()
	if not draft.has("format"):draft.format=Config.FORMAT
	return draft

func open_document(document: Dictionary) -> void:
	_source_map=document.get("map",{}).duplicate(true);_source_map.erase("visual")
	level_id=str(document.get("level_id",document.get("map",{}).get("id","external_map")))
	_saved_visual=Art.settings(document.get("map",{}))
	_history.clear();_redo_history.clear()
	super.open_document(document)
	_set_status("源地图已载入。尺寸与通行规则已锁定，保存只写入关卡外观。",COL_GOOD)

func _remember(before: Dictionary) -> void:
	super._remember(before)
	_sync_controls()

func validate_document() -> Array[String]:
	var errors: Array[String]=super.validate_document()
	if not _source_map.is_empty():
		var geometry: Dictionary=data.get("map",{}).duplicate(true);geometry.erase("visual")
		if geometry!=_source_map:errors.append("美术编辑器不能修改源地图规格或通行规则")
	return errors

func resize_map(_width: int,_height: int) -> Array[String]:return ["地图尺寸由源文件定义，美术编辑器只编辑外观"]
func _new_blank_map() -> void:pass
func _on_name_changed(_new_text: String) -> void:pass

func _apply_brush(cell: Vector2i,brush: String) -> bool:
	if BRUSH_ORDER.has(brush) or brush.begins_with("bridge:"):return false
	return super._apply_brush(cell,brush)

func _remove_bridge(_cell: Vector2i) -> bool:return false

func _on_board_cell_clicked(cell: Vector2i,button: int) -> void:
	if button not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	_active_brush="clear" if button==MOUSE_BUTTON_RIGHT else _brush
	_painting=true;_last_cell=cell;_paint_cells([cell],_active_brush,false)

func _on_perimeter_clicked(side: String,index: int,button: int) -> void:
	if button==MOUSE_BUTTON_RIGHT:
		var retained:=_brush;_brush="clear"
		super._on_perimeter_clicked(side,index,MOUSE_BUTTON_LEFT);_brush=retained
	else:super._on_perimeter_clicked(side,index,button)

func _option_changed(value: Variant,key: String) -> void:
	if _syncing_ui or data.is_empty():return
	var before:=data.duplicate(true);var art:=Art.settings(data.map)
	if key=="theme":
		var preset:=Library.preset(str(value));var fx: Dictionary=art.effects.duplicate(true);fx.merge(preset.get("effects",{}),true)
		art.merge(preset,true);art.effects=fx
	elif key in ["profile","fog","wind","motion"]:art.effects[key]=value
	else:art[key]=value
	data.map.visual=art
	_remember(before);_sync_controls();_refresh_board();_refresh_validation()

func _sync_controls() -> void:
	if _selectors.is_empty() or data.is_empty():return
	_syncing_ui=true
	var art:=Art.settings(data.map)
	for key in _selectors:
		var value = art.effects[key] if key in ["profile","fog","wind"] else art[key]
		var control: Control=_selectors[key]
		if control is OptionButton:
			for i in control.item_count:
				if control.get_item_metadata(i)==value:control.select(i);break
		else:control.set_value_no_signal(float(value))
	_motion_toggle.set_pressed_no_signal(bool(art.effects.motion))
	var selected:=-1
	for i in _level_picker.item_count:
		if _level_picker.get_item_metadata(i)==level_id:selected=i;break
	_level_picker.select(selected)
	_map_description.text="%s\n%d × %d 格 · 规格已锁定"%[str(data.map.get("name",level_id)),int(data.map.width),int(data.map.height)]
	_header_label.text="%s · %s"%[Library.recipe(str(art.theme)).get("name",art.theme),"未保存" if has_unsaved_changes() else "已载入"]
	_syncing_ui=false

func has_unsaved_changes() -> bool:return not data.is_empty() and Art.settings(data.map)!=_saved_visual

func save_to_level() -> Array[String]:
	var errors:=validate_document()
	if errors.is_empty():errors=Library.save_assignment(level_id,Art.normalized(data.map),assignment_path)
	if errors.is_empty():_saved_visual=Art.settings(data.map);_set_status("已保存此关卡外观。源地图文件未修改；重新进入关卡使用新主题。",COL_GOOD);_sync_controls()
	else:_set_status(errors[0],COL_BAD)
	return errors

func save_document(path: String) -> Array[String]:
	var errors:=validate_document()
	if not errors.is_empty():return errors
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return ["无法导出外观文件"]
	file.store_string(JSON.stringify({"version":1,"level_id":level_id,"visual":Art.normalized(data.map)},"  ",false,true)+"\n");file.close()
	_set_status("已导出外观配置；不包含或改写地图尺寸与规则。",COL_GOOD)
	return []

func _on_load_selected(path: String) -> void:
	var errors:=load_document(path)
	if not errors.is_empty():_set_status(errors[0],COL_BAD);_show_issue_errors(errors)

func _on_save_selected(path: String) -> void:
	var errors:=save_document(path)
	if not errors.is_empty():_set_status(errors[0],COL_BAD);_show_issue_errors(errors)

func load_document(path: String) -> Array[String]:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not parsed is Dictionary:return ["无法读取地图或外观 JSON"]
	if parsed.has("level_id") and parsed.has("visual"):
		if parsed.get("version",0)!=1 or not parsed.visual is Dictionary:return ["外观文件版本或内容无效"]
		if str(parsed.level_id)!=level_id:return ["外观文件属于其他关卡，请先选择对应关卡"]
		var map_data: Dictionary=data.map.duplicate(true);map_data.visual=parsed.visual
		var errors:=Art.validate(map_data)
		if not errors.is_empty():return errors
		var before:=data.duplicate(true);data.map=map_data;_remember(before);_sync_controls();_refresh_board();_refresh_validation();return []
	var document: Dictionary
	var id: String
	if parsed.has("schema_version"):
		var errors:=Pve.validate(parsed)
		if not errors.is_empty():return errors
		id=str(parsed.id)
		document={"format":Config.FORMAT,"map":Pve.map_for(parsed)}
	elif parsed.has("map"):
		document=parsed;id=str(parsed.map.get("id",parsed.get("id",path.get_file().get_basename())))
	else:
		id=str(parsed.get("id",path.get_file().get_basename()));document={"format":Config.FORMAT,"map":parsed}
	document=_sanitize_draft(document)
	document.map=Library.apply_to_map(document.map,id,assignment_path)
	var errors:=Documents.validate_document(document)
	if not errors.is_empty():return errors
	var known:=false
	for entry in _level_rows:
		if entry.id==id:known=true
	if not known:
		_external_documents[id]=document.duplicate(true)
		var listed:=false
		for i in _level_picker.item_count:
			if _level_picker.get_item_metadata(i)==id:listed=true
		if not listed:
			_level_picker.add_item("外部 · "+str(document.map.get("name",id)))
			_level_picker.set_item_metadata(_level_picker.item_count-1,id)
	open_document(document);level_id=id;_sync_controls();return []
