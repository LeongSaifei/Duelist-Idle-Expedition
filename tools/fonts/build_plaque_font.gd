extends SceneTree
## Embed the bundled brush font used by the shared plaque profile.

const SOURCE := "res://assets/fonts/plaque/ZKTKuangSKSJW.TTF"
const RUNTIME_TARGET := "res://assets/fonts/runtime/plaque_calligraphy.res"


func _resolve_source() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--subset-dir="):
			var candidate := arg.substr("--subset-dir=".length()).path_join("plaque_calligraphy.ttf")
			if FileAccess.file_exists(candidate):
				return candidate
	return SOURCE


func _initialize() -> void:
	var src := _resolve_source()
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes(src)
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.hinting = TextServer.HINTING_LIGHT
	font.set_meta("source_file", SOURCE)
	if src != SOURCE:
		font.set_meta("subsetted", true)
	var prev_rt := ResourceLoader.get_resource_uid(RUNTIME_TARGET) if FileAccess.file_exists(RUNTIME_TARGET) else ResourceUID.INVALID_ID
	assert(ResourceSaver.save(font, RUNTIME_TARGET, ResourceSaver.FLAG_COMPRESS) == OK)
	if prev_rt != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(RUNTIME_TARGET, prev_rt)

	print("Built the ZiKuTang KuangShan KaiShu plaque font")
	quit()
