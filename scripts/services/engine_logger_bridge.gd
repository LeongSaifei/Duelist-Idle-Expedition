class_name EngineLoggerBridge
extends Logger
## Bridges Godot 4.7 native C++ / GDScript / Shader errors & warnings into GameLogger
## via OS.add_logger(), capturing structured ScriptBacktrace frames without recursion.

const MAX_BACKTRACE_FRAMES := 6

var _target: GameLogger
var _mutex := Mutex.new()
var _in_callback := false
var _attached := false


func _init(target_logger: GameLogger = null) -> void:
	_target = target_logger


func attach() -> bool:
	if _attached:
		return true
	_attached = true
	OS.add_logger(self)
	return _attached


func detach() -> void:
	_mutex.lock()
	_target = null
	_mutex.unlock()
	if _attached:
		_attached = false
		OS.remove_logger(self)


func is_attached() -> bool:
	return _attached


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	_mutex.lock()
	if _in_callback or _target == null:
		_mutex.unlock()
		return
	_in_callback = true
	var logger_ref := _target
	_mutex.unlock()

	var is_warning := error_type == Logger.ERROR_TYPE_WARNING
	var lvl := GameLogger.Level.WARN if is_warning else GameLogger.Level.ERROR
	var domain := &"engine_shader" if error_type == Logger.ERROR_TYPE_SHADER else (
		&"engine_script" if error_type == Logger.ERROR_TYPE_SCRIPT else &"engine")
	var msg := rationale if not rationale.is_empty() else code
	if msg.is_empty():
		msg = "engine_error"
	var frames: Array[String] = []
	for bt in script_backtraces:
		if bt == null:
			continue
		var count := mini(bt.get_frame_count(), MAX_BACKTRACE_FRAMES)
		for i in count:
			frames.append("%s (%s:%d)" % [bt.get_frame_function(i), bt.get_frame_file(i), bt.get_frame_line(i)])
		if not frames.is_empty():
			break
	var ctx := {
		"function": function,
		"file": file,
		"line": line,
		"error_type": error_type,
	}
	if not code.is_empty() and code != msg:
		ctx["code"] = code
	if not frames.is_empty():
		ctx["backtrace"] = frames
	logger_ref.record_from_engine(lvl, domain, msg, ctx)

	_mutex.lock()
	_in_callback = false
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	# Standard print() output stays noise-free; structured domain logs go through GameLogger directly.
	pass
