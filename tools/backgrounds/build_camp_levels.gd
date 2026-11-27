extends SceneTree
## Normalize original image_gen cutouts. Originals and alpha are never repainted.
const SOURCE := "res://archive/sources/backgrounds/authoring/source/camp_levels/"
const FRAMES := "res://archive/backgrounds/camp_levels/retired_20261128/frames/"
const META := "res://archive/backgrounds/camp_levels/retired_20261128/metadata/"
const CANVAS := Vector2i(512,448)
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FRAMES)
	DirAccess.make_dir_recursive_absolute(META)
	var entries: Array = []
	var partial := OS.get_cmdline_user_args().has("--partial")
	for level in range(1,40):
		var filename := "level_%02d.png" % level
		var original_path := SOURCE + filename
		if not FileAccess.file_exists(original_path):
			if partial: continue
			push_error("Missing original: " + original_path)
			quit(1)
			return
		var original := Image.load_from_file(ProjectSettings.globalize_path(original_path))
		if original == null or original.is_empty() or not original.detect_alpha():
			push_error("Expected transparent building: " + original_path)
			quit(1)
			return
		var used := original.get_used_rect()
		var image := original.get_region(used)
		var fit := minf(456.0 / image.get_width(), 384.0 / image.get_height())
		# All front-facing sprites use discrete pixel clusters, like the town art.
		# Compile at half size then double with nearest sampling to retain that density.
		image.resize(maxi(1,roundi(image.get_width()*fit/2.0)),maxi(1,roundi(image.get_height()*fit/2.0)),Image.INTERPOLATE_NEAREST)
		image.resize(image.get_width()*2,image.get_height()*2,Image.INTERPOLATE_NEAREST)
		var canvas := Image.create(CANVAS.x,CANVAS.y,false,Image.FORMAT_RGBA8)
		canvas.fill(Color.TRANSPARENT)
		var footing := _solid_bottom(image)+1
		var at := Vector2i((CANVAS.x-image.get_width())/2,416-footing)
		canvas.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),at)
		var path := FRAMES+filename
		canvas.save_png(path)
		entries.append({"level":level,"path":path,"original":original_path,"source_sha256":FileAccess.get_sha256(original_path),"frame_sha256":FileAccess.get_sha256(path),"source_rect":[used.position.x,used.position.y,used.size.x,used.size.y],"foot_anchor":[256,416]})
	var file := FileAccess.open(META+"manifest.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"generator":"built-in image_gen","compiler":"tools/backgrounds/build_camp_levels.gd","canvas":[512,448],"transparent_background":true,"entries":entries},"\t")+"\n")
	print("CAMP_BUILDINGS_COMPILED: ",entries.size())
	quit()

func _solid_bottom(image: Image) -> int:
	# Contact shadows belong below the ground anchor, not between the walls and floor.
	for y in range(image.get_height()-1,-1,-1):
		var solid := 0
		for x in image.get_width():
			if image.get_pixel(x,y).a > 0.7: solid += 1
		if solid >= maxi(3,roundi(image.get_width()*0.015)): return y
	return image.get_height()-1
