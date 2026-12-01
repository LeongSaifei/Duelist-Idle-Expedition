extends SceneTree

const Art = preload("res://scripts/views/camp/dock/camp_decoration_art.gd")

func _initialize() -> void:
	var first_frames := {}
	for kind in Art.LABELS:
		var animation := Art.animation(kind)
		var distinct := {}
		for i in animation.frames:
			var image := animation.get_frame_texture(i).get_image()
			if image.get_used_rect().has_area() and image.detect_alpha() != Image.ALPHA_NONE and is_equal_approx(animation.get_frame_duration(i), 1.0 / Art.FPS):
				distinct[hash(image.get_data())] = true
		first_frames[hash(animation.get_frame_texture(0).get_image().get_data())] = true
		if animation.frames != Art.FRAME_COUNT or distinct.size() < 3:
			push_error("FAIL: incomplete procedural animation for " + kind)
			quit(1)
			return
	var ok := first_frames.size() == 4
	print("BACKGROUND_ASSET_TEST_COMPLETE distinct_props=", first_frames.size())
	quit(0 if ok else 1)
