extends SceneTree
## Embed licensed Ma Shan Zheng brush calligraphy font for diegetic architectural plaques
## (e.g. Residence Hall beam signboard "壹楼·大堂") with Noto Serif SC punctuation fallback.

const SOURCE := "res://archive/sources/fonts/plaque/MaShanZheng-Regular.ttf"
const RUNTIME_TARGET := "res://assets/fonts/runtime/plaque_calligraphy.res"
const PROFILE_TARGET := "res://assets/fonts/profiles/plaque.tres"
const FALLBACK_SERIF := "res://assets/fonts/runtime/noto_serif_sc.res"

func _initialize() -> void:
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes(SOURCE)
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.hinting = TextServer.HINTING_LIGHT
	font.set_meta("source_file", SOURCE)
	var prev_rt := ResourceLoader.get_resource_uid(RUNTIME_TARGET) if FileAccess.file_exists(RUNTIME_TARGET) else ResourceUID.INVALID_ID
	assert(ResourceSaver.save(font, RUNTIME_TARGET, ResourceSaver.FLAG_COMPRESS) == OK)
	if prev_rt != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(RUNTIME_TARGET, prev_rt)

	var variation := FontVariation.new()
	variation.resource_name = "Diegetic Plaque / Ma Shan Zheng"
	variation.base_font = ResourceLoader.load(RUNTIME_TARGET, "FontFile", ResourceLoader.CACHE_MODE_IGNORE)
	variation.fallbacks = [ResourceLoader.load(FALLBACK_SERIF, "FontFile", ResourceLoader.CACHE_MODE_IGNORE)]
	variation.spacing_glyph = 2
	var prev_prof := ResourceLoader.get_resource_uid(PROFILE_TARGET) if FileAccess.file_exists(PROFILE_TARGET) else ResourceUID.INVALID_ID
	assert(ResourceSaver.save(variation, PROFILE_TARGET) == OK)
	if prev_prof != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(PROFILE_TARGET, prev_prof)

	print("Built Ma Shan Zheng diegetic plaque font runtime & profile")
	quit()
