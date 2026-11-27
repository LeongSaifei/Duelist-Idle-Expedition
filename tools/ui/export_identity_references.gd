extends SceneTree
## Rebuild sprite identity references from the canonical animation catalogue.
## Does not change animation resources, original frames or runtime portraits.
const Library=preload("res://scripts/views/character_library.gd")
func _initialize() -> void:run.call_deferred()
func run() -> void:
	var library:=Library.new(true)
	var plan: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://archive/sources/ui/cards/authoring/source/catalog_identity/prompts.json"))
	for entry in plan.entries:
		var frames: SpriteFrames=library.frames(str(entry.visual))
		var texture: Texture2D=frames.get_frame_texture(str(entry.action),int(entry.frame))
		var image: Image=texture.get_image()
		image=image.get_region(image.get_used_rect())
		var factor:=maxi(1,floori(300.0/maxi(image.get_width(),image.get_height())))
		image.resize(image.get_width()*factor,image.get_height()*factor,Image.INTERPOLATE_NEAREST)
		DirAccess.make_dir_recursive_absolute(str(entry.reference).get_base_dir())
		var result:=image.save_png(str(entry.reference))
		if result!=OK:quit(result);return
	print("EXPORTED ",plan.entries.size()," canonical sprite references; animation sources unchanged")
	quit()
