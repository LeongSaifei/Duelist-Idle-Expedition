extends SceneTree
## Native drag/click separation and bounded rendering of a long route.
const Map=preload("res://scripts/views/expedition/world/expedition_map.gd")
const UI=preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Model=preload("res://scripts/models/game_model.gd")
const Provider=preload("res://scripts/models/expedition/expedition_provider.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
var checks:=0
var failures:=0
var native:=DisplayServer.get_name()!="headless"
func _initialize() -> void:run.call_deferred()
func check(value: bool,message: String) -> void:
	checks+=1
	if value:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func frames(n:=3) -> void:
	for i in n:await process_frame
func mouse(at: Vector2,index: int,down: bool,shift:=false) -> void:
	var event:=InputEventMouseButton.new();event.position=at;event.window_id=root.get_window_id()
	event.button_index=index;event.pressed=down;event.shift_pressed=shift
	root.push_input(event,true)
func move(at: Vector2,held:=false) -> void:
	var event:=InputEventMouseMotion.new();event.position=at;event.window_id=root.get_window_id()
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(event,true)
func point(at: Vector2) -> void:
	root.grab_focus();await create_timer(.12).timeout
	root.warp_mouse(at);await create_timer(.08).timeout;move(at);await frames(2)
func run() -> void:
	var previous_mouse:=DisplayServer.mouse_get_position() if native else Vector2i.ZERO
	root.unfocusable=false;root.size=Vector2i(1000,640);root.content_scale_size=Vector2i(1000,640)
	var map:=Map.new();map.theme=UI.create();map.position=Vector2(32,40);map.size=Vector2(800,450)
	var empty:=Label.new();empty.name="EmptyState";map.add_child(empty);root.add_child(map)
	map.set_available(true)
	var model:=Model.new();var provider:=Provider.new(model)
	var catalogue:=provider.map_presentation()
	check(catalogue.locations.size()==Expedition.total_stages() and catalogue.locations.size()>5,"provider supplies the complete real catalogue instead of a five-stage slice")
	check(not catalogue.locations[5].available,"future chapter retains the game's existing regional unlock requirement")
	model.grant_expedition_reward(0,0,0,0,5)
	check(model.state.unlocked==1 and provider.map_presentation().locations[5].available,"winning an expedition duel opens the next chapter of the continuous route")
	model.state.cleared=[]
	for i in range(5):model.state.cleared.append(Expedition.stage_id_at(i))
	provider.request_stage(Expedition.stage_id_at(4));provider.request_stage_selection()
	check(provider.stage_index==5,"continue advances across a cleared chapter boundary")
	var entries: Array=[]
	for i in range(5000):
		entries.append({"id":"trail-%d"%i,"label":"山径 %d"%(i+1),"route_index":i,"stage":i+1,
			"landmark_kind":["outpost","pass","supply","camp","duel"][i%5],"available":true,"region_name":"长途山径","region_index":0})
	map.set_map(null,entries,"trail-2500");await frames(6)
	check(map.locations.size()==5000 and map.max_scroll()>800000,"five thousand stages extend one horizontal route without a layout cap")
	check(map.markers.size()<=11 and map._spares.size()<=4,"only the viewport segment owns buttons, independent of total stage count")
	var selected:=map.marker_for("trail-2500")
	check(selected!=null and selected.selected and absf(selected.position.x+selected.foot().x-map.size.x*.5)<2,"a distant selected stage opens at the viewport center")
	var offset:=map.scroll_offset;var identity:=selected.get_instance_id()
	map.set_map(null,entries,"trail-2500");await frames()
	check(map.scroll_offset==offset and map.marker_for("trail-2500").get_instance_id()==identity,"ordinary data refresh preserves scroll and the active button identity")
	var count:=map.get_child_count()
	for i in range(0,5000,113):map.ensure_location_visible("trail-%d"%i,true)
	await frames()
	check(map.get_child_count()<=count+6 and map.markers.size()<=11,"visiting many distant segments reuses a bounded pool of controls")
	map.ensure_location_visible("trail-4999",true);await frames()
	check(map.marker_for("trail-4999")!=null and map.marker_for("trail-4999").landmark_kind()=="duel","the far end retains its actual ID and requested landmark art")
	map.set_scroll_offset(-1000);check(map.scroll_offset==0,"left overscroll clamps at the route entrance")
	map.set_scroll_offset(1e9);check(map.scroll_offset==map.max_scroll(),"right overscroll clamps at the current catalogue end")
	map.ensure_location_visible("trail-2200",true);offset=map.scroll_offset
	var expanded:=entries.duplicate(true)
	for i in range(5000,5050):expanded.append({"id":"trail-%d"%i,"label":"远山","route_index":i,"available":true,"landmark_kind":"pass"})
	map.set_map(null,expanded,"trail-2500");await frames()
	check(map.locations.size()==5050 and map.scroll_offset==offset,"appending stages extends the right end without moving the player's current view")
	map.set_map(null,entries,"");map.set_scroll_offset(1800)
	map.set_map(null,expanded,"")
	check(map.scroll_offset==1800,"an unselected browsing view also stays put when the catalogue grows")
	map.size=Vector2(520,300);await frames()
	check(map.marker_size()==Vector2(128,146) and map.scroll_offset<=map.max_scroll(),"resizing keeps the larger camp-style landmark scale and valid camera bounds")
	for height in [104,116,200]:
		map.size=Vector2(800,height);await frames()
		var landmarks_fit:=true
		for i in range(8):
			map.ensure_location_visible("trail-%d"%i,true)
			var compact_marker:=map.marker_for("trail-%d"%i)
			landmarks_fit=landmarks_fit and compact_marker!=null and compact_marker.position.y>=0 and compact_marker.get_rect().end.y<=map.size.y
		check(landmarks_fit,"all route folds keep complete landmarks inside a compact map of height %d"%height)
	map.size=Vector2(800,450);await frames()
	map.set_motion_enabled(false);var clock:=map._clock;await create_timer(.1).timeout
	check(map._clock==clock,"reduced motion freezes atmospheric animation while route navigation remains available")
	var shuffled: Array=[entries[3],entries[0],entries[2],entries[1]]
	map.set_map(null,shuffled,"")
	check(map.locations.map(func(entry):return entry.id)==["trail-0","trail-1","trail-2","trail-3"],"route order follows data indices when appended records arrive out of order")
	map.set_map(null,[{"id":"plain-a","label":"山口","available":true},{"id":"plain-b","label":"渡口","available":true}],"")
	check(map.scrolling_route and map.route_point(1).x>map.route_point(0).x,"plain destination records automatically lay out a route without manual coordinates")
	map.set_map(null,expanded,"trail-2500");await frames()
	var selections: Array=[];map.location_requested.connect(func(id):selections.append(id))
	if native:
		var blank:=map.global_position+Vector2(400,55)
		map.set_scroll_offset(1000);await point(blank)
		mouse(blank,MOUSE_BUTTON_LEFT,true)
		for i in range(1,6):
			move(blank-Vector2(i*24,0),true);await frames(1)
		mouse(blank-Vector2(120,0),MOUSE_BUTTON_LEFT,false);await frames()
		check(absf(map.scroll_offset-1120)<1 and selections.is_empty(),"real left-button drag moves the route and never selects a stage")
		map.ensure_location_visible("trail-100",true);await frames()
		var marker: Button=map.marker_for("trail-100")
		var at:=marker.get_global_rect().get_center();await point(at)
		offset=map.scroll_offset;mouse(at,MOUSE_BUTTON_LEFT,true)
		for i in range(1,6):move(at-Vector2(i*20,0),true);await frames(1)
		mouse(at-Vector2(100,0),MOUSE_BUTTON_LEFT,false);await frames()
		check(absf(map.scroll_offset-offset-100)<1 and selections.is_empty(),"drag beginning on a landmark suppresses its release click")
		check(not map._pointer_down and map.markers.all(func(m):return not m.interaction_held),"releasing a drag clears both route and button press states")
		map.ensure_location_visible("trail-4001",true);await frames()
		marker=map.marker_for("trail-4001");at=marker.get_global_rect().get_center();await point(at)
		mouse(at,MOUSE_BUTTON_LEFT,true);move(at+Vector2(3,1),true);mouse(at+Vector2(3,1),MOUSE_BUTTON_LEFT,false);await frames()
		check(selections==["trail-4001"],"small pointer jitter remains a single click on the correct recycled landmark ID")
		selections.clear()
		map.ensure_location_visible("trail-100",true);await frames()
		marker=map.marker_for("trail-100");at=marker.get_global_rect().get_center();await point(at)
		mouse(at,MOUSE_BUTTON_LEFT,true)
		var removed:=expanded.filter(func(entry):return entry.id!="trail-100")
		map.set_map(null,removed,"trail-2500");await frames(1)
		mouse(at,MOUSE_BUTTON_LEFT,false);await frames()
		check(selections.is_empty(),"removing a held stage cancels its press before a pooled control can receive a new ID")
		await point(blank)
		offset=map.scroll_offset;mouse(blank,MOUSE_BUTTON_MIDDLE,true);move(blank+Vector2(84,0),true);mouse(blank+Vector2(84,0),MOUSE_BUTTON_MIDDLE,false);await frames()
		check(absf(map.scroll_offset-offset+84)<1 and selections.is_empty(),"middle-button drag also moves the route without a selection")
		await point(blank);offset=map.scroll_offset
		mouse(blank,MOUSE_BUTTON_WHEEL_DOWN,true,true);await frames()
		check(absf(map.scroll_offset-offset-map.STEP*.6)<1,"Shift and mouse wheel navigate horizontally")
		var pan:=InputEventPanGesture.new();pan.position=blank;pan.delta=Vector2(2,.1);pan.window_id=root.get_window_id()
		offset=map.scroll_offset;root.push_input(pan,true);await frames()
		check(absf(map.scroll_offset-offset-76)<1,"horizontal trackpad gesture moves the long route")
		map.grab_focus();var key:=InputEventKey.new();key.keycode=KEY_END;key.pressed=true;key.window_id=root.get_window_id()
		root.push_input(key);await frames()
		check(map.scroll_offset==map.max_scroll(),"End key reaches the latest registered destination")
		map.grab_focus();key=key.duplicate();key.keycode=KEY_HOME;root.push_input(key);await frames()
		check(map.scroll_offset==0,"Home key returns to the route entrance")
	else:print("SKIP native drag/trackpad checks in headless; catalogue, pool and keyboard preparation are tested separately")
	map.free();await process_frame
	if native:DisplayServer.warp_mouse(previous_mouse)
	print("SCROLL_RESULT input=%s checks=%d failures=%d"%["native_mouse" if native else "headless",checks,failures]);quit(1 if failures else 0)
