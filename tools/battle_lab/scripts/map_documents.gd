extends RefCounted
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Legality = preload("res://tools/battle_lab/scripts/map_legality.gd")
const Art = preload("res://scripts/battle_art/board_art_config.gd")

static func load_file(path: String) -> Dictionary:
    var loaded: Dictionary = Config.load_file(path)
    if not loaded.errors.is_empty(): return loaded
    loaded.data.map = preload("res://scripts/battle_art/board_art_library.gd").apply_to_map(loaded.data.map,str(loaded.data.map.get("id","")))
    var errors: Array[String] = Legality.validate_map(loaded.data.map)
    errors.append_array(Art.validate(loaded.data.map))
    if not errors.is_empty(): return {"errors":errors,"data":{}}
    if loaded.data.map.has("visual"): loaded.data.map.visual=Art.normalized(loaded.data.map)
    return loaded

static func validate_document(data: Dictionary) -> Array[String]:
    var normalized: Dictionary = Config.normalize(to_plain(data))
    var errors: Array[String] = []
    for message in normalized.errors: errors.append(String(message))
    if errors.is_empty(): errors.append_array(Legality.validate_map(normalized.data.map))
    if errors.is_empty(): errors.append_array(Art.validate(normalized.data.map))
    return errors

static func save_file(path: String, data: Dictionary) -> Array[String]:
    var errors: Array[String] = validate_document(data)
    if not errors.is_empty(): return errors
    var target := path.strip_edges()
    if target.is_empty(): return ["保存路径为空"]
    var file := FileAccess.open(target, FileAccess.WRITE)
    if file == null: return ["无法写入配置：%s（错误码 %d）" % [target,FileAccess.get_open_error()]]
    file.store_string(JSON.stringify(to_plain(data), "  ", false, true))
    file.close()
    return []

static func to_plain(value: Variant) -> Variant:
    if value is Vector2: return [value.x,value.y]
    if value is Vector2i: return [value.x,value.y]
    if value is Dictionary:
        var result := {}
        for key in value: result[key]=to_plain(value[key])
        return result
    if value is Array:
        var result: Array=[]
        for item in value: result.append(to_plain(item))
        return result
    return value
