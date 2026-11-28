extends AudioStreamPlayer
## Keep each flash and its delayed rumble on the same local clock.
var period := 7.8
var delay := 0.65
var distance := 0.4
var _rng := RandomNumberGenerator.new()

var strength := 0.0
var age := 0.0
var strike := 0

func _next_strike() -> void:
	strike += 1
	distance = _rng.randf_range(0.0, 1.0)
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
		if stream == null:
			stream = _rumble()
		volume_db = -13.0 - distance * 7.0 + linear_to_db(strength)
		play()

func _update_flash() -> void:
	RenderingServer.global_shader_parameter_set(&"camp_lightning", Vector2(age if strength > 0.0 else -1.0, strike))

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"camp_lightning", Vector2(-1, 0))

static func _rumble() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 11025
	var noise := RandomNumberGenerator.new()
	noise.seed = 8317
	var samples := PackedByteArray()
	var count := floori(sound.mix_rate * 2.6)
	samples.resize(count * 2)
	var low := 0.0
	var body := 0.0
	for i in count:
		var t := float(i) / sound.mix_rate
		low = lerpf(low, noise.randf_range(-1.0, 1.0), 0.06)
		body = lerpf(body, low, 0.065)
		var roll := 0.72 + 0.28 * cos(t * 11.0)
		var envelope := smoothstep(0.0, 0.08, t) * exp(-1.45 * t) * (1.0 - smoothstep(2.2, 2.6, t))
		samples.encode_s16(i * 2, roundi(clampf(body * 3.4 * roll * envelope, -1.0, 1.0) * 32767.0))
	sound.data = samples
	return sound
