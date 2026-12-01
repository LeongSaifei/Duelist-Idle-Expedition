extends SceneTree
## Capture actual core snapshots through the expedition renderer, at a fixed island framing.
const Battle=preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Sim=preload("res://scripts/battle_core/point_circle/sim.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const Config=preload("res://scripts/battle_core/point_circle/config.gd")
const Maps:="res://tests/fixtures/point_circle/crossing_maps.json"
const Out:="res://.local/artifacts/crossings/"
const Skins:=["Humans/Knight/Bulwark","Humans/Ranger/Marksman","Humans/Knight/Paladin"]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var lighting := "--lighting" in OS.get_cmdline_user_args()
	var expansion := "--catalog-layouts" in OS.get_cmdline_user_args()
	var maps: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Maps))
	var ids: Array=["complex","wide","bend","double","dry"]
	if expansion or lighting:
		maps=JSON.parse_string(FileAccess.get_file_as_string("res://data/expedition/layouts.json")).maps
		ids=maps.keys()
	if lighting: ids=["layout_oxbow"]
	var output := Out+"lighting/" if lighting else Out
	DirAccess.make_dir_recursive_absolute(output)
	root.size=Vector2i(1100,770)
	root.content_scale_size=root.size
	root.transparent=false
	root.transparent_bg=false
	var battle:=Battle.new()
	root.add_child(battle)
	battle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle.set_motion_enabled(false)
	for id in ids:
		var doc:=Config.normalize({"format":Config.FORMAT,"map":maps[id],"placements":[],"classes":Config.classes(),"options":Config.default_options()})
		if not doc.errors.is_empty():
			push_error(str(doc.errors));quit(1);return
		var map: Dictionary=doc.data.map
		var fixed_y:=4 if id!="bend" else 6
		var fighters: Array=[
			{"id":"swordsman","team":"red","class_id":"warrior","position":Vector2(1.5,2.5)},
			{"id":"watch","team":"red","class_id":"archer","position":Vector2(2.5,fixed_y+.5)},
			{"id":"guard","team":"blue","class_id":"warrior","position":Vector2(map.width-1.5,1.5)}]
		var sim:=Sim.new()
		var errors:=sim.start(map,fighters)
		if not errors.is_empty():push_error(str(errors));quit(1);return
		for tick in 60:sim.step()
		var snapshot:=sim.snapshot()
		for unit in snapshot.units:
			unit.visual=Skins[["swordsman","watch","guard"].find(unit.id)]
		var selections: Array=[]
		if lighting:
			for recipe in Library.theme_ids():
				for profile in Library.LIGHT_LABELS:
					selections.append({"theme":recipe,"seed":4281,"effects":{"profile":profile}})
		elif expansion:
			var recipes := ["art_salt_pan","art_shingle_inlet","art_obsidian_flow","art_hay_meadow"] if id=="layout_oxbow" else ["art_shingle_inlet"]
			for recipe in recipes:
				selections.append({"theme":recipe,"seed":4281})
		else:
			for recipe in (Library.theme_ids() if id=="complex" else ["art_summer_grove"]):
				selections.append({"theme":recipe})
		var combat_zoom:=0.0
		var combat_pan:=Vector2.ZERO
		for selection in selections:
			var theme := Library.selected_recipe(selection)
			snapshot.map=Library.with_appearance(map,selection,true)
			battle.set_snapshot(snapshot)
			battle.view_zoom=1.30
			battle.view_pan=Vector2(0,-32)
			battle._refresh_camera()
			battle.set_process(false)
			for sprite in battle._sprites.values():sprite.speed_scale=0.0
			battle._effects.set_time(4.0)
			if lighting:
				if not await capture(output+theme+"-"+selection.effects.profile+".png"):quit(1);return
				continue
			if not await capture(Out+str(id)+"-"+str(theme)+".png"):quit(1);return
			if id in ["complex","layout_oxbow"]:
				if combat_zoom==0:
					battle.reset_camera()
					combat_zoom=battle.view_zoom
					combat_pan=battle.view_pan
				battle.view_zoom=combat_zoom
				battle.view_pan=combat_pan
				battle._refresh_camera()
				if not await capture(Out+"combat-"+str(theme)+".png"):quit(1);return
	battle.free()
	quit()

func capture(path: String) -> bool:
	for frame in 4:await process_frame
	RenderingServer.force_draw(false)
	var ok:=root.get_texture().get_image().save_png(path)==OK
	if ok:print("Captured ",path)
	return ok
