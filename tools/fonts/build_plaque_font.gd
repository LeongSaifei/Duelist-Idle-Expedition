extends SceneTree
## Embed the bundled brush font used by the shared plaque profile.

const SOURCE := "res://assets/fonts/plaque/ZKTKuangSKSJW.TTF"
const RUNTIME_TARGET := "res://assets/fonts/runtime/plaque_calligraphy.res"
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

	print("Built the ZiKuTang KuangShan KaiShu plaque font")
	quit()
