extends SceneTree
## Embed the licensed SC font for clean-start/export loads, preserving profile UIDs.
func _initialize() -> void:
	var font:=FontFile.new()
	var source:="res://assets/fonts/noto/NotoSansSC-VF.ttf"
	font.data=FileAccess.get_file_as_bytes(source)
	font.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	font.hinting=TextServer.HINTING_LIGHT
	font.set_meta("source_file",source)
	var target:="res://assets/fonts/runtime/noto_sans_sc.res"
	var previous:=ResourceLoader.get_resource_uid(target) if FileAccess.file_exists(target) else ResourceUID.INVALID_ID
	assert(ResourceSaver.save(font,target,ResourceSaver.FLAG_COMPRESS)==OK)
	if previous!=ResourceUID.INVALID_ID:ResourceSaver.set_uid(target,previous)
	for role in ["caption","body","action","section","heading","display"]:
		var path: String="res://assets/fonts/profiles/"+role+".tres"
		var text:=FileAccess.get_file_as_string(path)
		var identity:=RegEx.new();identity.compile('uid="(uid://[^"]+)"')
		var match_uid:=identity.search(text.get_slice("\n",0))
		var profile_uid: String=match_uid.get_string(1) if match_uid else ""
		var lines:=text.split("\n")
		for i in lines.size():
			if lines[i].contains("id=\"latin\""):
				lines[i]="[ext_resource type=\"FontFile\" path=\""+target+"\" id=\"latin\"]"
			elif lines[i].begins_with("resource_name ="):
				lines[i]="resource_name = \"UI "+role.capitalize()+" / Noto Sans SC\""
		var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string("\n".join(lines));file.close()
		var profile: FontVariation=ResourceLoader.load(path,"FontVariation",ResourceLoader.CACHE_MODE_IGNORE)
		# Noto includes the Chinese UI glyphs. Do not retain the retired pixel
		# fallback whose source TTF is no longer part of the project.
		profile.fallbacks = []
		var weight_tag:=TextServerManager.get_primary_interface().name_to_tag("wght")
		profile.variation_opentype={weight_tag:550.0 if role in ["heading","display","section"] else 450.0}
		assert(ResourceSaver.save(profile,path)==OK)
		if not profile_uid.is_empty():
			var saved:=FileAccess.get_file_as_string(path)
			var header:=saved.get_slice("\n",0)
			file=FileAccess.open(path,FileAccess.WRITE)
			file.store_string(saved.replace(header,'[gd_resource type="FontVariation" format=3 uid="'+profile_uid+'"]'))
			file.close()
	print("Built readable UI runtime and retained all six profile identities")
	quit()
