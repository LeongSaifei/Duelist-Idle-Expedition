class_name PolyphonicSfxPlayer
extends AudioStreamPlayer
## Single-node polyphonic SFX emitter built on Godot 4's AudioStreamPolyphonic.
## Replaces multi-AudioStreamPlayer pooling with native C++ voice mixing inside AudioServer.

var _poly_stream: AudioStreamPolyphonic
var _max_voices: int = 16
var _active_ids: Array[int] = []


func _init(polyphony: int = 16, target_bus: StringName = &"UI") -> void:
	_max_voices = maxi(1, polyphony)
	_poly_stream = AudioStreamPolyphonic.new()
	_poly_stream.polyphony = _max_voices
	stream = _poly_stream
	bus = AudioService.resolve_bus(target_bus)


func play_voice(sample: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0) -> int:
	if sample == null or not is_inside_tree():
		return -1
	if not playing:
		play()
	var pb := get_stream_playback() as AudioStreamPlaybackPolyphonic
	if pb == null:
		return -1
	_prune_voices(pb)
	var voice_id := pb.play_stream(sample, 0.0, volume_db, pitch_scale)
	if voice_id >= 0:
		_active_ids.append(voice_id)
	return voice_id


func _prune_voices(pb: AudioStreamPlaybackPolyphonic) -> void:
	if _active_ids.is_empty():
		return
	for i in range(_active_ids.size() - 1, -1, -1):
		if not pb.is_stream_playing(_active_ids[i]):
			_active_ids.remove_at(i)


func active_voice_count() -> int:
	if not playing:
		_active_ids.clear()
		return 0
	var pb := get_stream_playback() as AudioStreamPlaybackPolyphonic
	if pb == null:
		_active_ids.clear()
		return 0
	_prune_voices(pb)
	return _active_ids.size()


func stop_all() -> void:
	_active_ids.clear()
	if playing:
		stop()


func max_voices() -> int:
	return _max_voices
