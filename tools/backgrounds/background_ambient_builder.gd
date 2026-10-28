extends RefCounted
## Offline PNG authoring. Runtime uses only the generated AnimatedTexture resources.
const Paths = preload("res://scripts/backgrounds/background_paths.gd")
const COUNT := 8
var effects := {}
var manifest: Array = []
var profiles: Dictionary
var town_life: RefCounted

func generate(only_town := false, asset_id := "") -> void:
	profiles = JSON.parse_string(FileAccess.get_file_as_string(Paths.PROFILES))["profiles"]
	assert(asset_id.is_empty() or profiles.has(asset_id), "Unknown background asset: " + asset_id)
	town_life = preload("res://tools/backgrounds/town_life_builder.gd").new()
	town_life.prepare()
	if only_town or not asset_id.is_empty():
		var previous: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Paths.MANIFEST))
		for entry in previous.assets:
			if (not asset_id.is_empty() and entry.id != asset_id) or (asset_id.is_empty() and not entry.id.begins_with("town/")):
				manifest.append(entry)
	for effect in ["water-flow", "mist", "dappled-light"]:
		var image := Image.load_from_file(Paths.SOURCE + effect + "-generated.png")
		var cells: Array[Image] = []
		var cell := Vector2i(image.get_width() / 4, image.get_height() / 2)
		for i in COUNT:
			var tile := image.get_region(Rect2i(Vector2i(i % 4, i / 4) * cell, cell))
			# Clear isolated colored edge artifacts around generated alpha cutouts.
			for y in tile.get_height():
				for x in tile.get_width():
					var c := tile.get_pixel(x, y)
					if c.a < 0.35 or c.g > c.r * 1.8 or c.r > c.g * 1.8 or c.b > c.g * 1.8:
						tile.set_pixel(x, y, Color.TRANSPARENT)
			cells.append(tile)
		effects[effect] = cells
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(Paths.CATALOG))["assets"]
	var sheets := {}
	for asset in catalog:
		if (not asset_id.is_empty() and asset.id != asset_id) or (only_town and not asset.id.begins_with("town/")):
			continue
		if not sheets.has(asset.source):
			sheets[asset.source] = []
		sheets[asset.source].append(asset)
	for source in sheets:
		_build_sheet(source, sheets[source], not asset_id.is_empty())
	var ordered: Array = []
	for asset in catalog:
		for entry in manifest:
			if entry.id == asset.id:
				ordered.append(entry)
	var updated := {"version": 3, "asset_count": manifest.size(), "frame_count": COUNT, "town_frame_count": 48, "assets": ordered}
	if JSON.parse_string(FileAccess.get_file_as_string(Paths.MANIFEST)) != JSON.parse_string(JSON.stringify(updated)):
		FileAccess.open(Paths.MANIFEST, FileAccess.WRITE).store_string(JSON.stringify(updated, "\t", false) + "\n")
	print("BACKGROUND_AMBIENT_COMPLETE assets=%d town_frames=48 rebuilt_atlases=%d" % [manifest.size(), sheets.size()])

func _build_sheet(source: String, assets: Array, preserve_atlas := false) -> void:
	var original := Image.load_from_file(source)
	var sheet_name := source.get_file().get_basename()
	var sheet_count := 48 if sheet_name.begins_with("town_") else COUNT
	var sheet_frames: Array[Image] = []
	for i in sheet_count:
		if preserve_atlas:
			var existing := Image.load_from_file(Paths.ATLASES + sheet_name + "/%03d.png" % i)
			assert(existing != null and existing.get_size() == original.get_size())
			sheet_frames.append(existing)
		else:
			sheet_frames.append(original.duplicate() as Image)
	for asset in assets:
		var id: String = asset.id
		var profile: Dictionary = profiles[id]
		var r: Array = asset.region
		var region := Rect2i(r[0], r[1], r[2], r[3])
		var base := original.get_region(region)
		var frames: Array[Image] = []
		if "seed" in profile.effects:
			var seeds: Array[Image] = []
			for i in 4:
				seeds.append(Image.load_from_file(Paths.FRAMES + id + "/%03d.png" % i))
			for i in COUNT:
				frames.append(seeds[i / 2] if i % 2 == 0 else _mix(seeds[i / 2], seeds[(i / 2 + 1) % 4]))
		else:
			for i in COUNT:
				frames.append(_render(base, profile, i))
		if profile.has("life"):
			frames = town_life.compose(frames, profile.life)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Paths.FRAMES + id))
		for i in frames.size():
			var frame: Image = frames[i % frames.size()]
			assert(frame.get_size() == base.get_size())
			assert(frame.save_png(Paths.FRAMES + id + "/%03d.png" % i) == OK)
			# Copy, not alpha-blend: moving leaves must clear their previous location.
			sheet_frames[i].blit_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), region.position)
		_write_resources(asset, profile, frames.size())
		manifest.append({"id": id, "label": asset.label, "source": source, "region": r, "size": [base.get_width(), base.get_height()], "sheet_size": [original.get_width(), original.get_height()], "frames": frames.size(), "fps": profile.fps, "effects": profile.effects, "description": profile.description, "texture": Paths.TEXTURES + id + ".tres", "scene": Paths.SCENES + id + ".tscn", "atlas_folder": Paths.ATLASES + sheet_name})
	var atlas_folder := Paths.ATLASES + sheet_name
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(atlas_folder))
	for i in sheet_count:
		assert(sheet_frames[i].save_png(atlas_folder + "/%03d.png" % i) == OK)
	print("BACKGROUND_ATLAS %s: %d objects, %dx%d" % [sheet_name, assets.size(), original.get_width(), original.get_height()])

func _render(base: Image, profile: Dictionary, index: int) -> Image:
	var frame := base.duplicate() as Image
	var phase := TAU * float(index) / COUNT
	var kinds: Array = profile.effects
	if "sway" in kinds:
		_sway(frame, base, phase, float(profile.get("amplitude", 3.0)))
	if "cloth" in kinds or "swing" in kinds:
		for rect in profile.regions:
			_fabric(frame, base, _rect(rect, base.get_size()), phase, "cloth" in kinds)
	if "wheel" in kinds:
		_wheel(frame, base, Vector2(profile.wheel_center[0], profile.wheel_center[1]), profile.wheel_radius, phase / 4.0)
	if "water" in kinds:
		for rect in profile.water_regions:
			_overlay(frame, effects["water-flow"][index], _rect(rect, base.get_size()), 0.40, Color("dce6df"), true)
	if "mist" in kinds:
		var at := Rect2i(0, int(base.get_height() * 0.30), base.get_width(), int(base.get_height() * 0.67))
		_overlay(frame, effects.mist[index], at, 0.18, Color("dbe2d6"))
	if "dapple" in kinds:
		# Regional light passes over existing opaque surfaces, never empty space.
		var at := Rect2i(0, int(base.get_height() * 0.08), base.get_width(), int(base.get_height() * 0.78))
		_overlay(frame, effects["dappled-light"][index], at, 0.07, Color("d6c394"))
	if "glow" in kinds:
		for rect in profile.glow_regions:
			_glow(frame, _rect(rect, base.get_size()), phase)
		for values in profile.get("light_slots", []):
			var slot := Rect2i(values[0], values[1], values[2], values[3])
			for y in range(slot.position.y, slot.end.y):
				for x in range(slot.position.x, slot.end.x):
					var c := base.get_pixel(x, y)
					if c.a < 0.5:
						var lamp := Color("dca35b").lerp(Color("f3d995"), 0.35 + 0.22 * sin(phase))
						lamp.a = 0.86
						frame.set_pixel(x, y, lamp)
	return frame

func _mix(a: Image, b: Image) -> Image:
	var frame := a.duplicate() as Image
	for y in a.get_height():
		for x in a.get_width():
			frame.set_pixel(x, y, a.get_pixel(x, y).lerp(b.get_pixel(x, y), 0.5))
	return frame

func _rect(values: Array, extent: Vector2i) -> Rect2i:
	return Rect2i(int(values[0] * extent.x), int(values[1] * extent.y), maxi(1, int(values[2] * extent.x)), maxi(1, int(values[3] * extent.y))).intersection(Rect2i(Vector2i.ZERO, extent))

func _sway(frame: Image, base: Image, phase: float, amplitude: float) -> void:
	var w := base.get_width()
	var h := base.get_height()
	# Inverse sampling yields solid foliage without holes; the bottom 22% is fixed.
	for y in int(h * 0.78):
		var weight := pow(maxf(0.0, 1.0 - float(y) / (h * 0.78)), 1.25)
		for x in w:
			var edge := sin(PI * float(x) / maxf(1, w - 1))
			var dx := roundi(sin(phase + float(y) / h * 1.3) * amplitude * weight * edge)
			frame.set_pixel(x, y, base.get_pixel(clampi(x - dx, 0, w - 1), y))

func _fabric(frame: Image, base: Image, rect: Rect2i, phase: float, cloth: bool) -> void:
	for y in range(rect.position.y, rect.end.y):
		var down := float(y - rect.position.y) / maxf(1, rect.size.y - 1)
		for x in range(rect.position.x, rect.end.x):
			var across := float(x - rect.position.x) / maxf(1, rect.size.x - 1)
			var dx := roundi(sin(phase + down * 1.0) * 3.0 * down * sin(PI * across))
			var sx := clampi(x - dx, rect.position.x, rect.end.x - 1)
			var ink := base.get_pixel(sx, y)
			var weight := (0.025 if cloth else 0.012) * sin(phase + across * 5.0) * down
			ink.r = clampf(ink.r * (1 + weight), 0, 1)
			ink.g = clampf(ink.g * (1 + weight), 0, 1)
			ink.b = clampf(ink.b * (1 + weight), 0, 1)
			frame.set_pixel(x, y, ink)

func _wheel(frame: Image, base: Image, center: Vector2, radius: float, angle: float) -> void:
	for y in base.get_height():
		for x in base.get_width():
			var offset := Vector2(x, y) - center
			if offset.length() < 11 or offset.length() > radius:
				continue
			var sample := Vector2i((center + offset.rotated(-angle)).round())
			if sample.x >= 0 and sample.x < base.get_width() and sample.y >= 0 and sample.y < base.get_height():
				frame.set_pixel(x, y, base.get_pixelv(sample))

func _overlay(frame: Image, art: Image, rect: Rect2i, strength: float, tint: Color, water := false) -> void:
	# Work on a low-resolution pixel grid; no bilinear blur in final game art.
	var tile := art.duplicate() as Image
	tile.resize(maxi(1, rect.size.x / 3), maxi(1, rect.size.y / 3), Image.INTERPOLATE_NEAREST)
	tile.resize(rect.size.x, rect.size.y, Image.INTERPOLATE_NEAREST)
	for y in rect.size.y:
		for x in rect.size.x:
			var p := rect.position + Vector2i(x, y)
			var base := frame.get_pixelv(p)
			var ink := tile.get_pixel(x, y)
			if base.a < 0.99 or ink.a < 0.35:
				continue
			var amount := strength * ink.a
			var target := base.lerp(tint, 0.36)
			if water:
				target = ink.lerp(tint, 0.35)
			var mixed := base.lerp(target, amount)
			mixed.a = base.a
			frame.set_pixelv(p, mixed)

func _glow(frame: Image, rect: Rect2i, phase: float) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := frame.get_pixel(x, y)
			# Preserve dark outlines and structural edges; illuminate warm lamp paper.
			if c.a < 0.99 or c.r < 0.16 or c.r < c.g * 0.9 or c.g < c.b * 1.1:
				continue
			var warm := c.lerp(Color("f2c96d"), 0.12 + 0.08 * sin(phase))
			warm.a = c.a
			frame.set_pixel(x, y, warm)

func _write_resources(asset: Dictionary, profile: Dictionary, frame_count: int) -> void:
	var id: String = asset.id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path((Paths.TEXTURES + id).get_base_dir()))
	var text := '[gd_resource type="AnimatedTexture" load_steps=%d format=3]\n\n' % (frame_count + 1)
	for i in frame_count:
		text += '[ext_resource type="Texture2D" path="%s%s/%03d.png" id="frame_%d"]\n' % [Paths.FRAMES, id, i, i]
	text += '\n[resource]\nresource_name = %s\nframes = %d\nspeed_scale = 1.0\n' % [JSON.stringify(asset.label), frame_count]
	for i in frame_count:
		text += 'frame_%d/texture = ExtResource("frame_%d")\nframe_%d/duration = %.6f\n' % [i, i, i, 1.0 / float(profile.fps)]
	FileAccess.open(Paths.TEXTURES + id + ".tres", FileAccess.WRITE).store_string(text)
	# Canonical scenes and static crops are owned by generate_background_assets.gd.
