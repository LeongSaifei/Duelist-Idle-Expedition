extends RefCounted
## One bit per texel, populated only for frames approached by an arrow or struck.
var masks := {}

func edge(sprite: AnimatedSprite2D, center: Vector2, incoming: Vector2, limit: float) -> Vector2:
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var fallback := center - incoming * limit
	if frame == null:
		return fallback
	if not masks.has(frame):
		var image := frame.get_image()
		if image == null:
			return fallback
		var mask := BitMap.new()
		mask.create_from_image_alpha(image, .52)
		masks[frame] = mask
	var mask: BitMap = masks[frame]
	# AtlasTexture draws the original canvas, but get_image() returns the cropped region.
	var crop_origin := Vector2.ZERO
	if frame is AtlasTexture:
		crop_origin = (frame as AtlasTexture).margin.position
	var size := frame.get_size()
	var origin := sprite.offset - size * .5
	var inverse := sprite.transform.affine_inverse()
	var start := inverse * center - origin
	var outward := inverse.basis_xform(-incoming)
	if sprite.flip_h:
		start.x = size.x - start.x
		outward.x = -outward.x
	var pixels_per_unit := outward.length()
	if pixels_per_unit <= .00001:
		return fallback
	outward /= pixels_per_unit
	var bounds := Rect2i(Vector2i.ZERO, mask.get_size())
	var step_size := maxf(1., float(sprite.material.get_shader_parameter("source_density")) * .5)
	var reach := limit * pixels_per_unit
	# Scan from the near rim inward. Try the adjacent rows if the centreline is hollow.
	for lateral: float in [0., .19, -.19]:
		var line := start + outward.orthogonal() * reach * lateral
		var travel := reach
		while travel >= -reach:
			var point := line + outward * travel
			var index := Vector2i((point - crop_origin).floor())
			if bounds.has_point(index) and mask.get_bitv(index):
				if sprite.flip_h:
					point.x = size.x - point.x
				return sprite.transform * (origin + point)
			travel -= step_size
	return fallback
