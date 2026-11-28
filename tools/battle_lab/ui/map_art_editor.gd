extends "res://tools/battle_lab/ui/map_editor.gd"
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const ArtLayout=preload("res://scripts/battle_art/board_art_layout.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
var _history: Array[Dictionary]=[]
var _redo_history: Array[Dictionary]=[]
var _seed_control: SpinBox
var _theme_control: OptionButton
var _perimeter_control: CheckButton
var _edge_style_control: OptionButton
var _effect_controls: Dictionary={}
var _palette: OptionButton
var _bridge_direction: OptionButton
var _bridge_style: OptionButton
var _bridge_span: SpinBox
var _restoring:=false

func _build_ui() -> void:
	super._build_ui()
	# Keep developer tools readable without inheriting the game's pixel font.
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	theme.default_font = system_font
	var sidebar: VBoxContainer=_brush_buttons.wall.get_parent().get_parent()
	sidebar.get_child(2).visible=false
	_brush_buttons.wall.text="河流 · 不可通行"
	_brush_buttons.ground.text="陆地"
	_brush_buttons.red.text="我方部署"
	_brush_buttons.blue.text="敌方部署"
	sidebar.add_child(_section_label("地面、装饰与局部锁定"))
	_palette=OptionButton.new()
	for kind in Art.MATERIALS:_palette.add_item({"stone":"灰石板","slate":"青灰板岩","cedar":"老桧木地板","karesansui":"枯山水白砂","sandstone":"暖砂石","broken":"破损泥土地","reclaimed":"苔藓侵蚀石","earth":"泥地","moss":"苔藓地"}[kind]);_palette.set_item_metadata(_palette.item_count-1,"material:"+kind)
	for name in Art.DECORATIONS:
		if name=="none":continue
		_palette.add_item({"reeds":"芦苇","mossy_rocks":"苔石","root_stump":"树桩","shrub":"灌木","maple_leaves":"枫叶","abandoned_spear":"弃矛","stone_lantern":"石灯笼","war_banner":"战旗"}[name]);_palette.set_item_metadata(_palette.item_count-1,"decoration:"+name)
	for name in Art.PERIMETER_PROPS:
		_palette.add_item("外围 · "+{"pine":"松树","maple":"枫树","sakura":"樱树","bamboo":"竹丛","snow_pine":"雪松","stone_basin":"手水钵","wall":"断墙","gate":"神社门","boulder":"苔石","shrub":"灌木","banner_fence":"战旗栅栏","steps":"石阶","shrine_precinct":"神社石塔","jinmaku_camp":"阵幕枪架","yagura_gate":"瞭望橹关卡","none":"留白"}.get(name,Art.Library.catalog().get("perimeter_props",{}).get(name,name)))
		_palette.set_item_metadata(_palette.item_count-1,"perimeter:"+name)
	_board.perimeter_clicked.connect(_on_perimeter_clicked)
	sidebar.add_child(_palette)
	_art_button(sidebar,"使用选中美术笔刷",func():_select_art(_palette.get_item_metadata(_palette.selected)))
	var row:=HBoxContainer.new();sidebar.add_child(row)
	_art_button(row,"锁定格",func():_select_art("lock"))
	_art_button(row,"解锁格",func():_select_art("unlock"))
	_art_button(row,"清除美术",func():_select_art("clear"))
	sidebar.add_child(_label("手绘材质与装饰默认锁定。清除桥梁会恢复其覆盖格为河流。",12,COL_MUTED,true))
	sidebar.add_child(_section_label("桥梁：明确改变通行规则"))
	var bridge_row:=HBoxContainer.new();sidebar.add_child(bridge_row)
	_bridge_direction=OptionButton.new();_bridge_direction.add_item("横桥");_bridge_direction.add_item("竖桥");bridge_row.add_child(_bridge_direction)
	_bridge_style=OptionButton.new();_bridge_style.add_item("石桥");_bridge_style.add_item("木桥");bridge_row.add_child(_bridge_style)
	_bridge_span=SpinBox.new();_bridge_span.min_value=1;_bridge_span.max_value=4;_bridge_span.value=1;_bridge_span.prefix="格数 ";bridge_row.add_child(_bridge_span)
	_art_button(sidebar,"使用桥梁笔刷",func():_select_art("bridge:%s:%s:%d"%["horizontal" if _bridge_direction.selected==0 else "vertical","stone" if _bridge_style.selected==0 else "wood",int(_bridge_span.value)]))
	sidebar.add_child(_label("从点击格向右/下跨河；只接受连续河流格。桥下保留水面，覆盖格改为可通行且禁止部署。",12,COL_MUTED,true))
	var workspace: VBoxContainer=_header_label.get_parent()
	var toolbar:=HBoxContainer.new();workspace.add_child(toolbar);workspace.move_child(toolbar,1)
	var views:=OptionButton.new()
	for title in ["美术与部署","纯美术","逻辑格"]:views.add_item(title)
	views.item_selected.connect(func(index):_board.art_mode=["overlay","art","logic"][index];_board.queue_redraw())
	_board.art_mode="overlay"
	toolbar.add_child(views)
	_theme_control=OptionButton.new()
	for id in Art.THEMES:_theme_control.add_item(Art.Library.recipe(id).get("name",id))
	_theme_control.item_selected.connect(func(index):_change_setting("theme",Art.THEMES[index]))
	toolbar.add_child(_theme_control)
	_edge_style_control=OptionButton.new()
	_edge_style_control.add_item("悬浮空岛");_edge_style_control.add_item("石庭地面")
	_edge_style_control.item_selected.connect(func(index):_change_setting("edge_style",Art.EDGE_STYLES[index]))
	toolbar.add_child(_edge_style_control)
	_perimeter_control=CheckButton.new();_perimeter_control.text="外围";_perimeter_control.button_pressed=true
	_style_button(_perimeter_control,false,true)
	_perimeter_control.toggled.connect(func(value):_change_setting("perimeter",value))
	toolbar.add_child(_perimeter_control)
	_seed_control=SpinBox.new();_seed_control.min_value=-2147483647;_seed_control.max_value=2147483647;_seed_control.prefix="种子 ";_seed_control.custom_minimum_size.x=150
	_seed_control.value_changed.connect(func(value):
		if not _syncing_ui:_change_setting("seed",int(value)))
	toolbar.add_child(_seed_control)
	_art_button(toolbar,"重新生成",regenerate)
	_art_button(toolbar,"适应窗口",func():_board.reset_camera())
	var actions:=HBoxContainer.new();workspace.add_child(actions);workspace.move_child(actions,2)
	_art_button(actions,"撤销",undo_edit);_art_button(actions,"重做",redo_edit)
	_art_button(actions,"2.5D 场景预览",_open_isometric_reference)
	var presets:=OptionButton.new()
	for title in ["15×10 弯河","10×8 断续河","6×5 无河","24×6 狭长","6×24 竖长","16×12 水池","远征 · 营地外道","远征 · 碎石隘口"]:presets.add_item(title)
	actions.add_child(presets)
	_art_button(actions,"载入示例（替换草稿）",func():
		var sizes:=[Vector2i(15,10),Vector2i(10,8),Vector2i(6,5),Vector2i(24,6),Vector2i(6,24),Vector2i(16,12)]
		var kinds:=["bends","segments","none","bends","segments","pool"]
		var before:=data.duplicate(true)
		var document: Dictionary=Examples.document(sizes[presets.selected].x,sizes[presets.selected].y,kinds[presets.selected]) if presets.selected<6 else Examples.expedition_map("camp_road" if presets.selected==6 else "pass")
		data=_sanitize_draft(document)
		_remember(before);_sync_controls();_refresh_board();_refresh_validation();_board.reset_camera())
	workspace.add_child(_label("滚轮缩放 · 中键拖动画布 · 右键恢复地面 · 部署色仅作提示，战斗时淡出",12,COL_MUTED))
	workspace.move_child(workspace.get_child(workspace.get_child_count()-1),3)
	var fx_row:=HBoxContainer.new();workspace.add_child(fx_row);workspace.move_child(fx_row,3)
	var profiles:=OptionButton.new()
	for title in ["清晨光照","白昼光照","暮色光照","月夜光照"]:profiles.add_item(title)
	profiles.item_selected.connect(func(index):_change_effect(Art.LIGHT_PROFILES[index],"profile"))
	fx_row.add_child(profiles);_effect_controls.profile=profiles
	for spec in [["enabled","光影"],["motion","动态"]]:
		var toggle:=CheckButton.new();toggle.text=spec[1];toggle.button_pressed=true;_style_button(toggle,false,true)
		toggle.toggled.connect(_change_effect.bind(spec[0]))
		fx_row.add_child(toggle);_effect_controls[spec[0]]=toggle
	for spec in [["strength","光度 "],["wind","风 "],["fog","雾 "]]:
		var spin:=SpinBox.new();spin.min_value=0;spin.max_value=1;spin.step=.05;spin.prefix=spec[1];spin.custom_minimum_size.x=105
		spin.value_changed.connect(_change_effect.bind(spec[0]))
		fx_row.add_child(spin);_effect_controls[spec[0]]=spin
	_polish_inputs(self)

func _change_effect(value: Variant,name: String) -> void:
	if _syncing_ui or data.is_empty():return
	var before:=data.duplicate(true)
	var art:=Art.settings(data.map)
	art.effects[name]=value;data.map.visual=art
	_remember(before);_refresh_board();_refresh_validation()

func _polish_inputs(node: Node) -> void:
	if node is Label:
		if node.text=="本地地图编辑器":node.text="地图美术编辑器"
		if node.text=="图例":node.visible=false
		if node.text.contains("部署笔可覆盖障碍格"):node.text="右键恢复陆地；部署笔刷只允许陆地。向下滚动可使用桥梁和装饰。"
	if node is HBoxContainer and node.get_child_count()>0 and node.get_child(0) is ColorRect:node.visible=false
	if node is SpinBox:_style_line_edit(node.get_line_edit())
	if node is OptionButton:
		var style:=StyleBoxFlat.new();style.bg_color=COL_PANEL;style.border_color=COL_BORDER
		style.set_border_width_all(1);style.set_corner_radius_all(4)
		style.content_margin_left=9;style.content_margin_right=22;style.content_margin_top=6;style.content_margin_bottom=6
		for state in ["normal","hover","pressed","focus"]:node.add_theme_stylebox_override(state,style)
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:node.add_theme_color_override(state,COL_TEXT)
		node.get_popup().add_theme_stylebox_override("panel",style)
		node.get_popup().add_theme_color_override("font_color",COL_TEXT)
	for child in node.get_children():_polish_inputs(child)

func _art_button(parent: Node,title: String,callback: Callable) -> void:
	var button:=Button.new();button.text=title;_style_button(button,false,true)
	button.pressed.connect(callback);parent.add_child(button)

func _select_art(brush: String) -> void:
	_brush=brush
	for button in _brush_buttons.values():button.set_pressed_no_signal(false)
	_set_status("已选择美术笔刷。左键绘制，手绘区域会保留到显式清除。",COL_GOOD)
	if brush.begins_with("perimeter:"):_set_status("外围笔刷：点击棋盘外的对应边段固定物件，重新生成时保留；外围留白可隐藏该段物件。",COL_GOOD)

func _on_perimeter_clicked(side: String,index: int,button: int) -> void:
	if not _brush.begins_with("perimeter:") and _brush!="clear":return
	if button!=MOUSE_BUTTON_LEFT:return
	var before:=data.duplicate(true)
	var art:=Art.settings(data.map)
	var name:="%s:%d"%[side,index]
	if _brush=="clear":art.rim_overrides.erase(name)
	else:art.rim_overrides[name]=_brush.trim_prefix("perimeter:")
	data.map.visual=art
	_remember(before);_refresh_board();_refresh_validation()
	_set_status("外围物件已固定；重新生成保留手动布置，清除美术可恢复自动分布。",COL_GOOD)

func _sync_controls() -> void:
	super._sync_controls()
	if _seed_control==null:return
	_syncing_ui=true
	var art:=Art.settings(data.get("map",{}))
	_seed_control.set_value_no_signal(int(art.seed))
	_theme_control.select(Art.THEMES.find(art.theme))
	_edge_style_control.select(Art.EDGE_STYLES.find(art.edge_style))
	_perimeter_control.set_pressed_no_signal(bool(art.perimeter))
	for name in _effect_controls:
		var control: Control=_effect_controls[name]
		if name=="profile":control.select(Art.LIGHT_PROFILES.find(art.effects.profile))
		elif control is CheckButton:control.set_pressed_no_signal(bool(art.effects[name]))
		elif control is SpinBox:control.set_value_no_signal(float(art.effects[name]))
	_syncing_ui=false

func _change_setting(name: String,value: Variant) -> void:
	if _syncing_ui or data.is_empty():return
	var before:=data.duplicate(true)
	var art:=Art.settings(data.map);art[name]=value;data.map.visual=art
	_remember(before);_refresh_board();_refresh_validation()

func regenerate() -> void:
	if data.is_empty():return
	var before:=data.duplicate(true)
	var art:=Art.settings(data.map);art.seed=(int(art.seed)+1)%2147483647
	for name in art.cells.keys():
		if not art.cells[name].get("locked",false):art.cells.erase(name)
	data.map.visual=art
	_remember(before);_sync_controls();_refresh_board();_refresh_validation()

func _remember(before: Dictionary) -> void:
	if _restoring or before==data:return
	_history.append(before)
	if _history.size()>40:_history.pop_front()
	_redo_history.clear()

func undo_edit() -> void:
	if _history.is_empty():return
	_redo_history.append(data.duplicate(true));data=_history.pop_back()
	_painting=false;_sync_controls();_refresh_board();_refresh_validation()

func redo_edit() -> void:
	if _redo_history.is_empty():return
	_history.append(data.duplicate(true));data=_redo_history.pop_back()
	_painting=false;_sync_controls();_refresh_board();_refresh_validation()

func _paint_cells(cells: Array,brush: String,dragging: bool) -> void:
	var before:=data.duplicate(true)
	super._paint_cells(cells,brush,dragging)
	_remember(before)
	if not BRUSH_ORDER.has(brush) and before!=data:_set_status("美术草稿已更新；手绘材质和装饰会保留到显式清除。",COL_GOOD)

func _new_blank_map() -> void:
	var before:=data.duplicate(true)
	super._new_blank_map()
	_remember(before)

func load_document(path: String) -> Array[String]:
	var before:=data.duplicate(true)
	var errors:=super.load_document(path)
	if errors.is_empty():_remember(before)
	return errors

# This is the terrain-authoring tool. The appearance-only subclass disables these edits.
func _remove_source_crossings(keep: Callable) -> bool:
	if not data.map.has("crossings"):return false
	var entries: Array=data.map.crossings
	var retained: Array=[]
	for entry in entries:
		var cells:=ArtLayout.Crossings.cells_of(entry)
		if keep.call(cells):
			retained.append(entry)
		elif entry.kind=="bridge":
			for c in cells:
				if Art.terrain(data.map,c)!="":
					Art.set_terrain(data.map,c,"#")
					_remove_placements_at(c,"all")
	if retained.size()==entries.size():return false
	data.map.crossings=retained
	return true

func resize_map(width: int,height: int) -> Array[String]:
	var before:=data.duplicate(true)
	var errors:=super.resize_map(width,height)
	if errors.is_empty() and not data.is_empty():
		_remove_source_crossings(func(cells):return cells.all(func(c):return Rect2i(0,0,width,height).has_point(c)))
		Art.trim(data.map)
		for y in int(data.map.height):
			for x in int(data.map.width):
				if Art.terrain(data.map,Vector2i(x,y))=="#":_remove_placements_at(Vector2i(x,y),"all")
		_remember(before);_refresh_board();_refresh_validation()
	return errors

func _remove_bridge(cell: Vector2i) -> bool:
	var changed:=_remove_source_crossings(func(cells):return not cells.has(cell))
	if not data.map.has("visual"):return changed
	var art:=Art.settings(data.map)
	var kept:=[]
	for bridge in art.bridges:
		if cell in Art.bridge_cells(bridge):
			for covered in Art.bridge_cells(bridge):
				Art.set_terrain(data.map,covered,"#")
				_remove_placements_at(covered,"all")
			changed=true
		else:kept.append(bridge)
	if changed:art.bridges=kept;data.map.visual=art
	return changed

func _apply_brush(cell: Vector2i,brush: String) -> bool:
	if data.is_empty() or Art.terrain(data.map,cell).is_empty():return false
	if BRUSH_ORDER.has(brush):
		var bridge_removed:=false
		if brush in ["wall","ground","fixed"]:bridge_removed=_remove_bridge(cell)
		if brush in ["red","blue"] and Art.terrain(data.map,cell)=="#":return false
		var changed:=super._apply_brush(cell,brush)
		if brush=="wall" and data.map.has("visual"):
			var item: Dictionary=data.map.visual.get("cells",{}).get(Art.key(cell),{})
			item.erase("decoration")
		return changed or bridge_removed
	var art:=Art.settings(data.map)
	var before:=data.duplicate(true)
	if brush.begins_with("bridge:"):
		var parts:=brush.split(":")
		if parts.size()!=4:return false
		var bridge:={"cell":[cell.x,cell.y],"direction":parts[1],"style":parts[2],"span":int(parts[3])}
		if not parts[1] in ["horizontal","vertical"] or not parts[2] in ["stone","wood"] or int(parts[3])<1 or int(parts[3])>4:return false
		for covered in Art.bridge_cells(bridge):
			if Art.terrain(data.map,covered)!="#":
				_last_blocked=true;_set_status("桥梁需要从点击格向右或向下覆盖连续河流，格数应在地图范围内。",COL_WARN)
				return false
		for covered in Art.bridge_cells(bridge):
			Art.set_terrain(data.map,covered,".")
			_remove_placements_at(covered,"all")
			var row: String=data.map.deployment[covered.y]
			data.map.deployment[covered.y]=_set_char(row,covered.x,"0")
			var item: Dictionary=art.cells.get(Art.key(covered),{})
			item.erase("decoration")
		if data.map.has("crossings"):
			data.map.crossings.append({"kind":"bridge","direction":bridge.direction,"cell":bridge.cell,"span":bridge.span})
		art.bridges.append(bridge);data.map.visual=art
		return true
	var name:=Art.key(cell)
	var item: Dictionary=art.cells.get(name,{}).duplicate(true)
	if brush=="clear":
		_remove_bridge(cell)
		art=Art.settings(data.map);art.cells.erase(name)
	elif brush=="lock":
		item.material=ArtLayout.material(data.map,cell)
		item.variant=item.get("variant",ArtLayout.noise(cell.x,cell.y,int(art.seed))%(8 if item.material=="stone" else 4))
		item.locked=true;art.cells[name]=item
	elif brush=="unlock":item.locked=false;art.cells[name]=item
	elif brush.begins_with("material:"):
		var material:=brush.trim_prefix("material:")
		if not material in Art.MATERIALS:return false
		item.material=material;item.variant=ArtLayout.noise(cell.x,cell.y,int(art.seed))%(8 if material=="stone" else 4)
		item.locked=true;art.cells[name]=item
	elif brush.begins_with("decoration:"):
		var decoration:=brush.trim_prefix("decoration:")
		if not decoration in Art.DECORATIONS or Art.terrain(data.map,cell)=="#":return false
		item.material=ArtLayout.material(data.map,cell)
		item.variant=item.get("variant",ArtLayout.noise(cell.x,cell.y,int(art.seed))%(8 if item.material=="stone" else 4))
		item.decoration=decoration;item.locked=true;art.cells[name]=item
	else:return false
	data.map.visual=art
	return before!=data

func _open_isometric_reference() -> void:
	if not ResourceLoader.exists("res://scenes/dev/previews/samurai_floating_island.tscn"):
		return
	var window:=Window.new()
	window.size=Vector2i(1152,768)
	window.title="武士空岛 · 2.5D 美术预览"
	window.close_requested.connect(window.queue_free)
	add_child(window)
	window.add_child(load("res://scenes/dev/previews/samurai_floating_island.tscn").instantiate())
	window.popup_centered()
