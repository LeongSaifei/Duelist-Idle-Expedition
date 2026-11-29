extends RefCounted
## Versioned JSON saves. A validated prior save is kept as a recovery copy.
const Format = preload("res://scripts/services/save_format.gd")
const Schema = preload("res://scripts/services/save_schema.gd")
const CURRENT_VERSION := Format.CURRENT_VERSION
const DEFAULT_PATH := "user://expedition_v1.json"

## 重置前保留的备份格式：`<存档名>.before-reset-<Unix 秒>-<同秒序号>.json`
const RESET_PREFIX := ".before-reset-"
var path: String
var warning := ""
var writable := true
var last_write_phase := ""
var _last_written := PackedByteArray()
var _logger: GameLogger

func _init(save_path := DEFAULT_PATH, logger: GameLogger = null) -> void:
	path = save_path
	_logger = logger

func replace_with_backup(previous: Dictionary, initial: Dictionary) -> Error:
	if not writable:
		last_write_phase = "validation"
		warning = GameText.settings_ui("save_store.replace_with_backup.warning")
		return ERR_UNAUTHORIZED
	var now := int(Time.get_unix_time_from_system())
	var latest := _reset_backup_info(now)
	var sequence := int(latest.get("sequence", -1)) + 1
	var backup = get_script().new(path + RESET_PREFIX + "%d-%d.json" % [now, sequence])
	var result: Error = backup.write(previous)
	if result != OK:
		last_write_phase = "reset_backup"
		warning = GameText.settings_ui("save_store.replace_with_backup.warning_2")
		return result
	result = write(initial)
	if result != OK:
		warning = GameText.settings_ui("save_store.replace_with_backup.warning_3")
	return result

## 恢复最近一次"重置前"的备份。恢复本身也可回退：write() 会先把当前主存档复制成 .bak，
## 所以"重置 → 恢复 → 又想回到重置后的状态"这条路没有断。
func restore_latest() -> Dictionary:
	if not writable:
		return {"ok": false, "reason": GameText.settings_ui("save_store.restore_latest.reason"), "state": {}}
	var file := latest_reset_backup()
	if file.is_empty():
		return {"ok": false, "reason": GameText.settings_ui("save_store.restore_latest.reason_2"), "state": {}}
	var data := _validate_for_read(_decode(file), "reset_backup")
	if data.is_empty():
		return {"ok": false, "reason": GameText.settings_ui("save_store.restore_latest.reason_3"), "state": {}}
	var error := write(data)
	if error != OK:
		_log(GameLogger.Level.WARN, "Restore write failed", {"phase": last_write_phase, "error": int(error)})
		return {"ok": false, "reason": GameText.settings_ui("save_store.restore_latest.reason_4") % error, "state": {}}
	_log(GameLogger.Level.INFO, "Reset backup restored", {"version": CURRENT_VERSION})
	return {"ok": true, "reason": "", "state": data, "file": file}


## 返回最近一次重置/导入前备份的元信息（路径与 unix 秒级时间戳），供档案页展示。
func latest_reset_backup_info() -> Dictionary:
	return _reset_backup_info()


func _reset_backup_info(only_second := -1) -> Dictionary:
	var best := {}
	var folder := path.get_base_dir()
	var prefix := path.get_file() + RESET_PREFIX
	var dir := DirAccess.open(folder)
	if dir == null:
		return {}
	for entry in dir.get_files():
		if not entry.begins_with(prefix) or not entry.ends_with(".json"):
			continue
		var parts := entry.trim_prefix(prefix).trim_suffix(".json").split("-")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var unix := int(parts[0])
		if only_second >= 0 and unix != only_second:
			continue
		var sequence := int(parts[1])
		if best.is_empty() or unix > int(best.unix) or (unix == int(best.unix) and sequence > int(best.sequence)):
			best = {"path": folder.path_join(entry), "name": entry, "unix": unix, "sequence": sequence}
	return best


## 导出当前有效存档到指定路径（原子写入，不改动主存档）。
func export_to_file(state: Dictionary, dest_path: String) -> Error:
	if dest_path.strip_edges().is_empty() or validate(state).is_empty():
		return ERR_INVALID_DATA
	var dest := ProjectSettings.globalize_path(dest_path)
	var folder := DirAccess.open(dest.get_base_dir())
	if folder == null:
		return ERR_FILE_BAD_PATH
	var primary := ProjectSettings.globalize_path(path)
	if folder.is_equivalent(dest.get_base_dir(), primary.get_base_dir()):
		var name := dest.get_file()
		var reserved := primary.get_file()
		if not folder.is_case_sensitive(dest.get_base_dir()):
			name = name.to_lower()
			reserved = reserved.to_lower()
		if name in [reserved, reserved + ".bak", reserved + ".tmp", reserved + ".bak.tmp", reserved + ".damaged"] or name.begins_with(reserved + RESET_PREFIX):
			return ERR_UNAUTHORIZED
	# Existing staging files may belong to another writer or link to a protected file.
	if folder.file_exists(dest.get_file() + ".tmp") or folder.is_link(dest.get_file() + ".tmp"):
		return ERR_ALREADY_IN_USE
	var error := _stage_file(dest_path, _encode(state))
	if error != OK:
		return error
	return _publish_staged_file(dest_path)


## 从外部 JSON 文件导入存档：严格校验并自动迁移旧版本，覆盖前先把当前进度备份为 .before-reset。
func import_from_file(src_path: String, current_state: Dictionary) -> Dictionary:
	if not writable:
		return {"ok": false, "reason": GameText.settings_ui("save_store.import_from_file.reason"), "state": {}}
	if src_path.strip_edges().is_empty() or not FileAccess.file_exists(src_path):
		return {"ok": false, "reason": GameText.settings_ui("save_store.import_from_file.reason_2"), "state": {}}
	var raw: Variant = _decode(src_path)
	if raw is Dictionary and int(raw.get("version", 0)) > CURRENT_VERSION:
		_log(GameLogger.Level.WARN, "Import version unsupported", {"version": int(raw.version), "supported_version": CURRENT_VERSION})
		return {"ok": false, "reason": GameText.settings_ui("save_store.import_from_file.reason_3"), "state": {}}
	var data := _validate_for_read(raw, "import")
	if data.is_empty():
		return {"ok": false, "reason": GameText.settings_ui("save_store.import_from_file.reason_4"), "state": {}}
	var err := replace_with_backup(current_state, data)
	if err != OK:
		_log(GameLogger.Level.WARN, "Import write failed", {"phase": last_write_phase, "error": int(err)})
		return {"ok": false, "reason": warning if not warning.is_empty() else (GameText.settings_ui("save_store.import_from_file") % err), "state": {}}
	_log(GameLogger.Level.INFO, "Save imported", {"version": CURRENT_VERSION})
	return {"ok": true, "reason": "", "state": data, "file": src_path}


func latest_reset_backup() -> String:
	return latest_reset_backup_info().get("path", "")


func read() -> Dictionary:
	warning = ""
	if not FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			var backup := _validate_for_read(_decode(path + ".bak"), "backup")
			if not backup.is_empty():
				warning = GameText.settings_ui("save_store.read.warning")
				_log(GameLogger.Level.WARN, "Save recovered from backup", {"reason": "primary_missing"})
				return backup
		_log(GameLogger.Level.INFO, "No primary save found")
		return {}
	var raw: Variant = _decode(path)
	# 版本号超过本机支持的上界（CURRENT_VERSION）才算"来自更新版本"。
	# 这条一定要跟着 CURRENT_VERSION 一起改，否则新档会被自己判成未来档。
	if raw is Dictionary and int(raw.get("version", 0)) > CURRENT_VERSION:
		warning = GameText.settings_ui("save_store.read.warning_2")
		writable = false
		_log(GameLogger.Level.WARN, "Primary save version protected", {"version": int(raw.version), "supported_version": CURRENT_VERSION})
		return {}
	var data := _validate_for_read(raw, "primary")
	if not data.is_empty():
		_log(GameLogger.Level.INFO, "Save loaded", {"version": CURRENT_VERSION})
		return data
	if FileAccess.file_exists(path + ".bak"):
		data = _validate_for_read(_decode(path + ".bak"), "backup")
		if not data.is_empty():
			warning = GameText.settings_ui("save_store.read.warning_3")
			_log(GameLogger.Level.WARN, "Save recovered from backup", {"reason": "primary_invalid"})
			return data
	warning = GameText.settings_ui("save_store.read.warning_4")
	var copy_error := DirAccess.copy_absolute(path, path + ".damaged")
	_log(GameLogger.Level.ERROR, "Save recovery unavailable", {"damaged_copy_error": int(copy_error)})
	return {}


func _validate_for_read(raw: Variant, role: String) -> Dictionary:
	var data := validate(raw)
	if _logger == null:
		return data
	var version: Variant = raw.get("version", 0) if raw is Dictionary else 0
	var from_version := int(version) if version is int or version is float else 0
	if data.is_empty():
		_log(GameLogger.Level.WARN, "Save rejected", {"role": role, "version": from_version})
	elif from_version != CURRENT_VERSION:
		_log(GameLogger.Level.INFO, "Save migrated", {"role": role, "from_version": from_version, "to_version": CURRENT_VERSION})
	return data


func _log(level: int, message: String, context: Dictionary = {}) -> void:
	if _logger != null:
		_logger.log_event(level, &"save", message, context)


func write(state: Dictionary) -> Error:
	last_write_phase = "validation"
	if not writable or validate(state).is_empty():
		return ERR_INVALID_DATA
	var payload := _encode(state)
	last_write_phase = "stage_primary"
	var error := _stage_file(path, payload)
	if error != OK:
		return error
	if FileAccess.file_exists(path):
		var previous := FileAccess.get_file_as_bytes(path)
		# A byte-for-byte match identifies the primary written by this instance.
		# Revalidate any different file before it can replace the recovery copy.
		if not previous.is_empty() and (previous == _last_written or not validate(_parse(previous.get_string_from_utf8())).is_empty()):
			last_write_phase = "stage_backup"
			error = _stage_file(path + ".bak", previous)
			if error == OK:
				last_write_phase = "publish_backup"
				error = _publish_staged_file(path + ".bak")
			if error != OK:
				DirAccess.remove_absolute(path + ".tmp")
				return error
	last_write_phase = "publish_primary"
	error = _publish_staged_file(path)
	if error == OK:
		_last_written = payload
		last_write_phase = ""
	return error


static func _encode(state: Dictionary) -> PackedByteArray:
	# Only the top-level timestamp changes. Encoding is synchronous.
	var saved := state.duplicate()
	saved.last_seen = maxi(int(saved.last_seen), int(Time.get_unix_time_from_system()))
	return JSON.stringify(saved, "\t").to_utf8_buffer()


static func _stage_file(destination: String, payload: PackedByteArray) -> Error:
	var temporary := destination + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(payload)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		DirAccess.remove_absolute(temporary)
	return error


static func _publish_staged_file(destination: String) -> Error:
	var temporary := destination + ".tmp"
	var error := DirAccess.rename_absolute(temporary, destination)
	if error != OK:
		DirAccess.remove_absolute(temporary)
	return error


static func _decode(filename: String) -> Variant:
	return _parse(FileAccess.get_file_as_string(filename))


static func _parse(content: String) -> Variant:
	var json := JSON.new()
	if json.parse(content) != OK:
		return null
	return json.data


static func validate(raw: Variant) -> Dictionary:
	return Schema.validate(raw)
