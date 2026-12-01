extends SceneTree
## Render all ten art-only regions through the production map component.
const Gallery=preload("res://scenes/dev/previews/expedition_art_gallery.tscn")
const OUT="res://.local/artifacts/expedition-50/"
func _initialize() -> void:run.call_deferred()
func settle(count:=5) -> void:
	for i in count:await process_frame
	await RenderingServer.frame_post_draw
func run() -> void:
	Engine.max_fps=60
	root.size=Vector2i(1920,1080);root.content_scale_size=Vector2i(1000,562)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var gallery:=Gallery.instantiate();root.add_child(gallery)
	root.warp_mouse(Vector2(2,2));await settle(12)
	var map=gallery.map_view
	assert(map.locations.size()==50)
	var unique: Dictionary={}
	for index in 50:
		map.ensure_location_visible(str(gallery.entries[index].id),true)
		var marker: Button=map.marker_for(str(gallery.entries[index].id))
		unique[marker.landmark_id()]=true
		assert(int(marker.entry.region_index)==index/5)
	assert(unique.size()==50,"All fifty art slots must resolve to independent landmarks")
	for index in [15,24,34,49]:
		var id: String=gallery.entries[index].id
		map.ensure_location_visible(id,true);await settle(4)
		var marker: Button=map.marker_for(id)
		var at:=marker.get_global_rect().get_center()
		var motion:=InputEventMouseMotion.new();motion.position=at;root.push_input(motion,true)
		for down in [true,false]:
			var event:=InputEventMouseButton.new();event.position=at;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
			root.push_input(event,true)
		await settle(4)
		assert(gallery.selection==id,"Pointer selection must reach the later art-only landmarks")
	for region in 10:
		gallery.show_region(region);await settle(7)
		map.set_motion_enabled(false);await settle(5)
		var paused:=root.get_texture().get_image()
		await settle(8)
		assert(paused.get_data()==root.get_texture().get_image().get_data(),"Each region's climate must freeze with reduced motion")
		root.get_texture().get_image().save_png(OUT+"region-%02d.png"%region)
		map.set_motion_enabled(true)
	for boundary in 9:
		map.set_scroll_offset(map.biomes.boundaries[boundary]-map.size.x*.5);await settle(5)
		root.get_texture().get_image().save_png(OUT+"transition-%02d.png"%boundary)
	map.set_motion_enabled(false);await settle(5)
	var frozen:=root.get_texture().get_image()
	await settle(8)
	assert(frozen.get_data()==root.get_texture().get_image().get_data(),"All ten biome effects share the paused map clock")
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	map.set_motion_enabled(true)
	for frame in range(180):
		map.set_scroll_offset(map.max_scroll()*smoothstep(0,1,clampf((frame-8)/164.0,0,1)))
		await settle(2)
		var shot:=root.get_texture().get_image()
		shot.resize(1000,562,Image.INTERPOLATE_NEAREST)
		shot.save_png(OUT+"frames/frame-%03d.png"%frame)
	root.size=Vector2i(1000,620);await settle(8)
	root.get_texture().get_image().save_png(OUT+"compact.png")
	gallery.free();await process_frame
	print("ART_CATALOG_RESULT:10 regions,50 independent icons,9 ecotones,exact motion freeze,horizontal journey,compact layout; gameplay untouched")
	quit()
