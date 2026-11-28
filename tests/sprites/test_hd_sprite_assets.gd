extends RefCounted
const Library = preload("res://scripts/views/shared/character_library.gd")
const MANIFEST := "res://assets/animations/characters/asset_manifest.json"

func run(_tree: SceneTree, check: Callable) -> void:
	var library := Library.new(true)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var legacy := 0
	var upgraded := 0
	var canvases := true
	var anchors := true
	var selection := true
	for id in library.entries:
		var role: Dictionary = library.entries[id]
		var expected: Dictionary = manifest.roles[id]
		var frames: SpriteFrames = library.frames(id)
		var first_action: StringName = frames.get_animation_names()[0]
		var first := frames.get_frame_texture(first_action, 0)
		var is_sheet := first is AtlasTexture and not first.has_meta("pose_bounds")
		var density := library.pixel_density(id)
		if is_sheet:
			legacy += 1
			selection = selection and density == 1.0
		else:
			upgraded += 1
			var expected_density := float(expected.pixel_density)
			selection = selection and density == 1.0 and expected_density == 1.0
			for action in expected.animations:
				for index in frames.get_frame_count(action.name):
					var dimensions: Array = action.frames[index].size
					var pose := frames.get_frame_texture(action.name, index) as AtlasTexture
					canvases = canvases and pose != null and pose.has_meta("pose_bounds") and pose.get_size() == Vector2(dimensions[0], dimensions[1])
		var actor := (load(role.scene) as PackedScene).instantiate() as AnimatedSprite2D
		var old_scale := Vector2(expected.scene.scale[0], expected.scene.scale[1])
		var old_offset := Vector2(expected.scene.offset[0], expected.scene.offset[1])
		anchors = anchors and actor.scale.is_equal_approx(old_scale) and actor.offset.is_equal_approx(old_offset)
		anchors = anchors and actor.centered == expected.scene.centered and actor.texture_filter == expected.scene.texture_filter
		actor.free()
	check.call(selection and legacy + upgraded == manifest.roles.size(), "canonical atlas and single-pose counts match the published inventory and density contracts")
	check.call(canvases, "canonical HD canvases preserve the pre-move native snapshot")
	check.call(anchors, "all canonical actor roots retain the pre-move scale, offset, centering and filtering")
