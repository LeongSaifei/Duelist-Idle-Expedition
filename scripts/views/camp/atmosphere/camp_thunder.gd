extends AudioStreamPlayer
## Keep each flash and its delayed rumble on the same local clock.
var period := 7.8
var delay := 0.65
var distance := 0.4
var _rng := RandomNumberGenerator.new()

var strength := 0.0
var age := 0.0
var strike := 0
var thunder_mode := "sharp" # "sharp" | "winter_muffled" | "distant_heat" | "crimson_epic"
var _streams := {}

func set_mode(mode: String) -> void:
	var next := mode if mode in ["sharp", "winter_muffled", "distant_heat", "crimson_epic"] else "sharp"
	if thunder_mode == next:
		return
	thunder_mode = next
	if strength > 0.0:
		_next_strike()

func _next_strike() -> void:
	strike += 1
	distance = _rng.randf_range(0.0, 1.0)
	if thunder_mode == "crimson_epic":
		period = _rng.randf_range(4.4, 9.2)
		delay = lerpf(0.28, 1.25, distance)
		pitch_scale = lerpf(0.92, 0.68, distance)
	elif thunder_mode == "distant_heat":
		period = _rng.randf_range(16.0, 28.0)
		delay = lerpf(1.1, 2.4, distance)
		pitch_scale = lerpf(0.74, 0.62, distance)
	elif thunder_mode == "winter_muffled":
		period = _rng.randf_range(8.5, 15.5)
		delay = lerpf(0.65, 1.85, distance)
		pitch_scale = lerpf(0.80, 0.62, distance)
	else:
		period = _rng.randf_range(6.4, 13.5)
		delay = lerpf(0.4, 1.65, distance)
		pitch_scale = lerpf(1.03, 0.78, distance)

func _ready() -> void:
	AudioService.ensure_buses()
	bus = AudioService.resolve_bus(AudioService.BUS_AMBIENT)
	set_process(false)

func set_strength(value: float) -> void:
	var was_active := strength > 0.0
	strength = clampf(value, 0.0, 1.0)
	if (strength > 0.0) == was_active:
		return
	age = 0.0
	if strength == 0.0:
		stop()
	else:
		_next_strike()
	set_process(strength > 0.0)
	_update_flash()

func _process(delta: float) -> void:
	var previous := age
	age += delta
	if age >= period:
		age = fposmod(age, period)
		_next_strike()
		previous = 0.0
	_update_flash()
	if previous < delay and age >= delay and DisplayServer.get_name() != "headless" and get_window().visible and get_parent().is_visible_in_tree():
		if not _streams.has(thunder_mode):
			_streams[thunder_mode] = _rumble_for(thunder_mode)
		stream = _streams[thunder_mode]
		var base_db := -21.0 if thunder_mode == "distant_heat" else (-15.0 if thunder_mode == "winter_muffled" else (-11.5 if thunder_mode == "crimson_epic" else -13.0))
		volume_db = base_db - distance * 7.0 + linear_to_db(strength)
		play()

func _update_flash() -> void:
	RenderingServer.global_shader_parameter_set(&"camp_lightning", Vector2(age if strength > 0.0 else -1.0, strike))

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"camp_lightning", Vector2(-1, 0))

static func _rumble() -> AudioStreamWAV:
	return _rumble_for("sharp")

static func _rumble_for(mode: String) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 11025
	var noise := RandomNumberGenerator.new()
	noise.seed = 8317 if mode == "sharp" else (8353 if mode == "winter_muffled" else (8419 if mode == "crimson_epic" else 8389))
	var samples := PackedByteArray()
	var dur := 3.6 if mode == "crimson_epic" else (3.2 if mode == "winter_muffled" else (3.0 if mode == "distant_heat" else 2.6))
	var count := floori(sound.mix_rate * dur)
	samples.resize(count * 2)
	var low := 0.0
	var body := 0.0
	var lp_a := 0.048 if mode == "crimson_epic" else (0.032 if mode == "winter_muffled" else (0.040 if mode == "distant_heat" else 0.06))
	var lp_b := 0.050 if mode == "crimson_epic" else (0.038 if mode == "winter_muffled" else (0.045 if mode == "distant_heat" else 0.065))
	for i in count:
		var t := float(i) / sound.mix_rate
		low = lerpf(low, noise.randf_range(-1.0, 1.0), lp_a)
		body = lerpf(body, low, lp_b)
		var roll := 0.72 + 0.28 * cos(t * (9.0 if mode == "crimson_epic" else (7.5 if mode != "sharp" else 11.0)))
		var atk := 0.06 if mode == "crimson_epic" else (0.28 if mode == "distant_heat" else (0.14 if mode == "winter_muffled" else 0.08))
		var decay := 0.92 if mode == "crimson_epic" else (1.05 if mode == "winter_muffled" else (1.15 if mode == "distant_heat" else 1.45))
		var envelope := smoothstep(0.0, atk, t) * exp(-decay * t) * (1.0 - smoothstep(dur - 0.45, dur, t))
		var gain := 4.3 if mode == "crimson_epic" else (4.0 if mode == "winter_muffled" else (2.9 if mode == "distant_heat" else 3.4))
		samples.encode_s16(i * 2, roundi(clampf(body * gain * roll * envelope, -1.0, 1.0) * 32767.0))
	sound.data = samples
	return sound
