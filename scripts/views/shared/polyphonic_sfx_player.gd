class_name PolyphonicSfxPlayer
extends AudioStreamPlayer
## Single-node polyphonic SFX emitter built on Godot 4's AudioStreamPolyphonic.
## Replaces multi-AudioStreamPlayer pooling with native C++ voice mixing inside AudioServer.

var _poly_stream: AudioStreamPolyphonic
var _max_voices: int = 16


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
	return pb.play_stream(sample, 0.0, volume_db, pitch_scale)


func max_voices() -> int:
	return _max_voices
