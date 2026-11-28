extends RefCounted
## Canonical contract for the Achievement Hall (功绩阁):
## stage identifiers, 5-state plaque lifecycle, snapshot/row schema, validation, and audio event kinds.

const STAGE_ALL := 0
const STAGE_CAMP := 1
const STAGE_TRAINING := 2
const STAGE_JOURNEY := 3
const STAGE_SECRET := 4
const STAGE_SEASONS := 5
## Display/navigation order of category tabs (mirrors Data.ACHIEVEMENT_STAGES after STAGE_ALL).
const VALID_STAGES := [STAGE_ALL, STAGE_CAMP, STAGE_TRAINING, STAGE_JOURNEY, STAGE_SEASONS, STAGE_SECRET]
const ROW_STAGES := [STAGE_CAMP, STAGE_TRAINING, STAGE_JOURNEY, STAGE_SEASONS, STAGE_SECRET]

enum PlaqueState {
	IN_PROGRESS,
	PENDING,
	BLOCKED,
	CLAIMED,
	MASKED,
}

const SOUND_HOVER := "ema_hover"
const SOUND_TAP := "ema_tap"
const SOUND_BLIND_TAP := "ema_blind_tap"
const SOUND_FOCUS := "focus_tick"
const SOUND_CLAIM := "claim_celebrate"
const SOUND_CLAIM_SECRET := "claim_secret"
const SOUND_MILESTONE := "milestone_chime"
const SOUND_BLOCKED := "locked_thud"
const VALID_SOUNDS := [
	SOUND_HOVER,
	SOUND_TAP,
	SOUND_BLIND_TAP,
	SOUND_FOCUS,
	SOUND_CLAIM,
	SOUND_CLAIM_SECRET,
	SOUND_MILESTONE,
	SOUND_BLOCKED,
]

const MASKED_NAME := "？？？"
static var MASKED_DESC := GameText.interface("achievement_contract.masked_desc")

const ROW_KEYS := [
	"id",
	"name",
	"desc",
	"stage",
	"secret",
	"unlocked",
	"pending",
	"claimed",
	"state",
	"progress",
	"goal",
	"reward",
	"reward_text",
	"claim_reason",
]

const SNAPSHOT_KEYS := [
	"rows",
	"stages",
	"unlocked",
	"total",
	"secret_unlocked",
	"secret_total",
	"pending_count",
]


static func resolve_plaque_state(unlocked: bool, secret: bool, pending: bool, claimed: bool, claim_reason := "") -> int:
	if secret and not unlocked:
		return PlaqueState.MASKED
	if pending:
		return PlaqueState.BLOCKED if not claim_reason.is_empty() else PlaqueState.PENDING
	if claimed or unlocked:
		return PlaqueState.CLAIMED
	return PlaqueState.IN_PROGRESS


static func is_state_unlocked(plaque_state: int) -> bool:
	return plaque_state in [PlaqueState.PENDING, PlaqueState.BLOCKED, PlaqueState.CLAIMED]


static func is_state_actionable(plaque_state: int) -> bool:
	return plaque_state == PlaqueState.PENDING


static func make_row(
	id: String,
	title: String,
	description: String,
	stage: int,
	secret: bool,
	unlocked: bool,
	progress: int,
	goal: int,
	reward: Dictionary,
	reward_label_text: String,
	pending := false,
	claimed := false,
	claim_reason := ""
) -> Dictionary:
	var masked := secret and not unlocked
	var resolved_pending := pending and unlocked
	var resolved_claimed := claimed and unlocked and not resolved_pending
	var resolved_reason := claim_reason if resolved_pending else ""
	var plaque_state := resolve_plaque_state(unlocked, secret, resolved_pending, resolved_claimed, resolved_reason)
	return {
		"id": id,
		"name": MASKED_NAME if masked else title,
		"desc": MASKED_DESC if masked else description,
		"stage": stage,
		"secret": secret,
		"unlocked": unlocked,
		"pending": resolved_pending,
		"claimed": resolved_claimed,
		"state": plaque_state,
		"progress": 0 if masked else mini(maxi(0, progress), maxi(1, goal)),
		"goal": maxi(1, goal),
		"reward": {} if masked else reward.duplicate(true),
		"reward_text": "" if masked else reward_label_text,
		"claim_reason": resolved_reason,
	}


static func make_snapshot(rows: Array, stages: Array, pending_count: int) -> Dictionary:
	var unlocked_count := 0
	var total := 0
	var secret_unlocked := 0
	var secret_total := 0
	for row in rows:
		if bool(row.get("secret", false)):
			secret_total += 1
			if bool(row.get("unlocked", false)):
				secret_unlocked += 1
		else:
			total += 1
			if bool(row.get("unlocked", false)):
				unlocked_count += 1
	return {
		"rows": rows,
		"stages": stages.duplicate(true),
		"unlocked": unlocked_count,
		"total": total,
		"secret_unlocked": secret_unlocked,
		"secret_total": secret_total,
		"pending_count": maxi(0, pending_count),
	}


## Validates that a snapshot strictly conforms to the achievement contract.
## Returns an empty array when valid, or human-readable error strings otherwise.
static func validate_snapshot(snapshot: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in SNAPSHOT_KEYS:
		if not snapshot.has(key):
			errors.append("snapshot missing key: " + key)
	if not errors.is_empty():
		return errors
	if not snapshot.rows is Array:
		errors.append("snapshot.rows must be Array")
		return errors
	if not snapshot.stages is Array:
		errors.append("snapshot.stages must be Array")
	var public_total := 0
	var public_unlocked := 0
	var secret_total := 0
	var secret_unlocked := 0
	var pending_rows := 0
	for raw in snapshot.rows:
		if not raw is Dictionary:
			errors.append("row must be Dictionary")
			continue
		var row: Dictionary = raw
		for key in ROW_KEYS:
			if not row.has(key):
				errors.append("row %s missing key: %s" % [str(row.get("id", "?")), key])
		var id := str(row.get("id", ""))
		var stage := int(row.get("stage", -1))
		if not ROW_STAGES.has(stage):
			errors.append("row %s has invalid stage: %d" % [id, stage])
		var secret := bool(row.get("secret", false))
		var unlocked := bool(row.get("unlocked", false))
		var pending := bool(row.get("pending", false))
		var claimed := bool(row.get("claimed", false))
		var reason := str(row.get("claim_reason", ""))
		var state := int(row.get("state", -1))
		var expected_state := resolve_plaque_state(unlocked, secret, pending, claimed, reason)
		if state != expected_state:
			errors.append("row %s state mismatch: got %d expected %d" % [id, state, expected_state])
		if state == PlaqueState.MASKED:
			if str(row.get("name", "")) != MASKED_NAME or str(row.get("desc", "")) != MASKED_DESC \
					or not str(row.get("reward_text", "")).is_empty() or not (row.get("reward", {}) as Dictionary).is_empty():
				errors.append("masked secret %s leaked identity or reward" % id)
		if pending:
			pending_rows += 1
		if secret:
			secret_total += 1
			if unlocked:
				secret_unlocked += 1
		else:
			public_total += 1
			if unlocked:
				public_unlocked += 1
	if int(snapshot.total) != public_total or int(snapshot.unlocked) != public_unlocked:
		errors.append("public counts mismatch: %d/%d vs %d/%d" % [int(snapshot.unlocked), int(snapshot.total), public_unlocked, public_total])
	if int(snapshot.secret_total) != secret_total or int(snapshot.secret_unlocked) != secret_unlocked:
		errors.append("secret counts mismatch: %d/%d vs %d/%d" % [int(snapshot.secret_unlocked), int(snapshot.secret_total), secret_unlocked, secret_total])
	if int(snapshot.pending_count) != pending_rows:
		errors.append("pending_count mismatch: %d vs %d" % [int(snapshot.pending_count), pending_rows])
	return errors
