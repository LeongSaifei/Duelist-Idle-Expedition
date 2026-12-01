extends SceneTree

const Facilities = preload("res://scripts/views/camp/dock/camp_facilities_procedural.gd")

func _initialize() -> void:
	for level in range(1, 40):
		var pack := Facilities.roster_well_pack(level)
		if not pack.has_roof or pack.roof_mask.get_size() != pack.texture.get_size():
			push_error("Missing procedural well roof at level %d" % level)
			quit(1)
			return
		if level <= 5:
			var mask: Image = pack.roof_mask.get_image()
			for y in mask.get_height():
				for x in mask.get_width():
					if (mask.get_pixel(x, y).r > 0.5) != Rect2i(6, 9, 24, 3).has_point(Vector2i(x, y)):
						push_error("Well roof mask differs from the wooden canopy")
						quit(1)
						return
	print("CAMP_ROOF_MASKS_COMPLETE levels=39")
	quit()
