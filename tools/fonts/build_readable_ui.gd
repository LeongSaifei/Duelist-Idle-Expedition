extends SceneTree
## Build bundled fonts and regenerate the six UI roles with their existing UIDs.

func _save_runtime(source: String, target: String, canonical_source: String = "") -> void:
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes(source)
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.hinting = TextServer.HINTING_LIGHT
	var tracked_source := canonical_source if not canonical_source.is_empty() else source
	font.set_meta("source_file", tracked_source)
	if source != tracked_source:
		font.set_meta("subsetted", true)
	var previous := ResourceLoader.get_resource_uid(target) if FileAccess.file_exists(target) else ResourceUID.INVALID_ID
	assert(ResourceSaver.save(font, target, ResourceSaver.FLAG_COMPRESS) == OK)
	if previous != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(target, previous)

func _save_cjk_fallback(runtime_path: String, target: String, weight: float, label: String, spacing_bottom := 0) -> void:
	var ts := TextServerManager.get_primary_interface()
	var weight_tag := ts.name_to_tag("wght")
	var tnum_tag := ts.name_to_tag("tnum")
	var base: FontFile = ResourceLoader.load(runtime_path, "FontFile", ResourceLoader.CACHE_MODE_IGNORE)
	var variation := FontVariation.new()
	variation.resource_name = label
	variation.base_font = base
	variation.variation_opentype = {weight_tag: weight}
	variation.opentype_features = {tnum_tag: 1}
	if spacing_bottom != 0:
		variation.spacing_bottom = spacing_bottom
	var previous := ResourceLoader.get_resource_uid(target) if FileAccess.file_exists(target) else ResourceUID.INVALID_ID
	assert(ResourceSaver.save(variation, target) == OK)
	if previous != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(target, previous)

func _subset_override(key: String, default_source: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--subset-dir="):
			var base_dir := arg.substr("--subset-dir=".length())
			for ext in [".ttf", ".otf"]:
				var candidate := base_dir.path_join(key + ext)
				if FileAccess.file_exists(candidate):
					return candidate
	return default_source


func _initialize() -> void:
	var sans_cjk := "res://assets/fonts/runtime/noto_sans_sc.res"
	var serif_cjk := "res://assets/fonts/runtime/noto_serif_sc.res"
	var sans_num := "res://assets/fonts/runtime/ibm_plex_sans.res"
	var serif_num := "res://assets/fonts/runtime/crimson_pro.res"

	var noto_sans_src := "res://archive/sources/fonts/noto/NotoSansSC-VF.ttf"
	var noto_serif_src := "res://archive/sources/fonts/noto/NotoSerifSC-VF.ttf"
	var wenkai_src := "res://assets/fonts/wenkai/LXGWWenKai-Regular.ttf"
	var mincho_src := "res://assets/fonts/mincho/FZFWZhuZiAOldMinchoD.TTF"

	_save_runtime(_subset_override("noto_sans_sc", noto_sans_src), sans_cjk, noto_sans_src)
	_save_runtime(_subset_override("noto_serif_sc", noto_serif_src), serif_cjk, noto_serif_src)
	_save_runtime("res://assets/fonts/numerals/IBMPlexSans-VF.ttf", sans_num)
	_save_runtime("res://assets/fonts/numerals/CrimsonPro-VF.ttf", serif_num)

	_save_cjk_fallback(serif_cjk, "res://assets/fonts/runtime/noto_serif_sc_550.tres", 550.0, "CJK Fallback / Noto Serif SC 550", -2)
	_save_cjk_fallback(sans_cjk, "res://assets/fonts/runtime/noto_sans_sc_450.tres", 450.0, "CJK Fallback / Noto Sans SC 450")
	_save_runtime(_subset_override("lxgw_wenkai", wenkai_src), "res://assets/fonts/runtime/lxgw_wenkai.res", wenkai_src)
	_save_runtime(_subset_override("zhuzi_a_old_mincho_d", mincho_src), "res://assets/fonts/runtime/zhuzi_a_old_mincho_d.res", mincho_src)
	var serif_cjk_var: Font = load("res://assets/fonts/runtime/title_cjk.tres")
	var sans_cjk_var: Font = load("res://assets/fonts/runtime/body_cjk.tres")

	var serif_base: FontFile = ResourceLoader.load(serif_num, "FontFile", ResourceLoader.CACHE_MODE_IGNORE)
	var sans_base: FontFile = ResourceLoader.load(sans_num, "FontFile", ResourceLoader.CACHE_MODE_IGNORE)
	var ts := TextServerManager.get_primary_interface()
	var weight_tag := ts.name_to_tag("wght")
	var tnum_tag := ts.name_to_tag("tnum")
	var lnum_tag := ts.name_to_tag("lnum")

	var serif_roles := ["section", "heading", "display"]
	for role in ["caption", "body", "action", "section", "heading", "display"]:
		var is_serif: bool = role in serif_roles
		var path: String = "res://assets/fonts/profiles/" + role + ".tres"
		var text := FileAccess.get_file_as_string(path)
		var identity := RegEx.new()
		identity.compile('uid="(uid://[^"]+)"')
		var match_uid := identity.search(text.get_slice("\n", 0))
		var profile_uid: String = match_uid.get_string(1) if match_uid else ""

		var profile := FontVariation.new()
		profile.resource_name = "UI %s / %s" % [
			role.capitalize(),
			"Crimson Pro + ZhuZi A Old Mincho D" if is_serif else "IBM Plex Sans + LXGW WenKai"
		]
		profile.base_font = serif_base if is_serif else sans_base
		profile.fallbacks = [serif_cjk_var] if is_serif else [sans_cjk_var]
		profile.variation_opentype = {weight_tag: 580.0 if is_serif else 480.0}
		profile.opentype_features = {tnum_tag: 1, lnum_tag: 1} if is_serif else {tnum_tag: 1}
		# Retain the shared compact metrics for body controls.
		if not is_serif:
			profile.spacing_top = -1
			profile.spacing_bottom = -2 if role == "action" else -1
		assert(ResourceSaver.save(profile, path) == OK)
		if not profile_uid.is_empty():
			var saved := FileAccess.get_file_as_string(path)
			var header := saved.get_slice("\n", 0)
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(saved.replace(header, '[gd_resource type="FontVariation" format=3 uid="' + profile_uid + '"]'))
			file.close()
	print("Built Crimson Pro + IBM Plex Sans numeral/Latin fonts with the configured Chinese fonts and retained all six profile UIDs")
	quit()
