extends SceneTree
## Prepare identity references from canonical pixel artwork; never overwrite illustrated covers.
## Godot --path . --script tools/ui/prepare_human_card_references.gd
const Library = preload("res://scripts/views/character_library.gd")
const PALETTES := {"Samurai": ["b79979", "e8d8b3"], "Knight": ["85978a", "dce2c6"], "Warlock": ["9490ad", "ded7e8"], "Ranger": ["89996d", "e0dfb8"], "Assassin": ["7d8f9a", "d6dee1"], "Alchemist": ["ae9870", "e9d9af"], "Monk": ["aa8c79", "e6d9bf"]}
class Cover extends Control:
	var frame: Texture2D
	var bounds := Rect2()
	var palette: Array
	var scenery: Texture2D
	func _draw() -> void:
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color(palette[0])
		draw_style_box(paper, Rect2(Vector2.ZERO, size))
		for y in int(size.y):
			draw_line(Vector2(0,y),Vector2(size.x,y),Color(palette[0]).lerp(Color(palette[1]),float(y)/size.y))
		var extent := Vector2(size.x * 1.6, size.x * 0.8)
		draw_texture_rect(scenery,Rect2(Vector2(-size.x*0.3,size.y*0.3),extent),false,Color(0.55,0.52,0.43,0.22))
		# Upper-body framing deliberately fills the card. Preserve source aspect
		# and nearest pixels; the animation stage retains the full uncut actor.
		var factor := ceilf(maxf(size.x * 0.82 / bounds.size.x, size.y * 1.30 / bounds.size.y))
		var origin := Vector2(size.x/2 - bounds.get_center().x*factor, 12 - bounds.position.y*factor)
		draw_texture_rect(frame,Rect2(origin,frame.get_size()*factor),false)
		for y in range(int(size.y)-30,int(size.y)):
			draw_line(Vector2(0,y),Vector2(size.x,y),Color(0.18,0.19,0.16,float(y-int(size.y)+30)/30*0.18))

func _initialize() -> void:
	call_deferred("_build")
func _build() -> void:
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts/roster-redesign/references")
	var library := Library.new(true)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(192,224)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var cover := Cover.new()
	cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cover.size = Vector2(192,224)
	viewport.add_child(cover)
	var manifest := {"version":1,"size":[192,224],"framing":"upper-body portrait; full animation is unchanged","covers":{}}
	for role in library.roles("Humans"):
		var id := str(role.id)
		var group := id.get_slice("/",1)
		var frames := library.frames(id)
		cover.frame = frames.get_frame_texture(library.default_action(id),0)
		cover.bounds = Rect2(cover.frame.get_image().get_used_rect())
		cover.palette = PALETTES.get(group,PALETTES.Samurai)
		cover.scenery = load("res://assets/backgrounds/frames/far/" + ("pine_peak" if group in ["Ranger","Monk"] else "shrine_island") + "/000.png")
		cover.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var filename := id.trim_prefix("Humans/").replace("/","_").to_lower()+".png"
		var path := "res://.local/artifacts/roster-redesign/references/"+filename
		var result := viewport.get_texture().get_image().save_png(path)
		if result != OK:
			quit(result)
			return
		manifest.covers[id] = {"image":path,"source":str(role.resource),"title":library.title(id),"group":group}
	var file := FileAccess.open("res://.local/artifacts/roster-redesign/references/manifest.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest,"\t")+"\n")
	print("HUMAN_COVERS_BUILT ",manifest.covers.size())
	quit()
