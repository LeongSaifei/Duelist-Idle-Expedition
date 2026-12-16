extends RefCounted

const PROFILE := "artillery"
const BODY_SIZE := Vector2(2.0, 1.5)
const AURA_RADIUS := 2.1
const AURA_INTERVAL := 0.2
const AURA_TIER_SECONDS := 5.0
const AURA_BASE_DAMAGE := 2
const SHELL_DAMAGE := 7.0
const BLAST_RADIUS := 1.25
const SHELL_SPEED := 8.0
const VOLLEY_INTERVAL := 15.0
const WINDUP := 5.0
const SHOT_INTERVAL := 0.1
const SHOT_COUNT := 50
const ANGLE_SPREAD := PI / 4.0
const RADIAL_SPREAD := 1.0
const SUMMARY := "静止矩形 2×1.5 格 内圈 2.1 格内每 0.2 秒受伤，进圈每跳 2 点，连续待满每 5 秒每跳加 1 点，离圈重置 外圈蓄力 5 秒后保持待命，有目标即锁定最近圈外单位的位置，每隔 0.1 秒连发，共 50 发；首发 10 秒后开始下一轮蓄力"


static func apply_definition(stats: Dictionary) -> void:
	stats["body_size"] = BODY_SIZE
	stats["hurt_shape"] = "rect"
	stats.erase("hurt_radius")
	stats["move_speed"] = 0.0
	stats["damage"] = 0.0
	stats["range"] = 0.0


static func aura_damage(exposure_ticks: int, tier_ticks: int) -> int:
	@warning_ignore("integer_division")
	return AURA_BASE_DAMAGE + exposure_ticks / tier_ticks


static func scatter(origin: Vector2, aim: Vector2, rng: RandomNumberGenerator) -> Vector2:
	var offset := aim - origin
	var angle := rng.randf_range(-ANGLE_SPREAD, ANGLE_SPREAD)
	var radius := maxf(0.0, offset.length() + rng.randf_range(-RADIAL_SPREAD, RADIAL_SPREAD))
	return origin + offset.normalized().rotated(angle) * radius
