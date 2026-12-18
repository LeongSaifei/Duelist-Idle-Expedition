@tool
extends Button
## Free-shaped non-rectangular Japanese physical craft artifact button (zero box/rectangle chrome!).
## Renders a 2x NEAREST pixel artifact sprite from CampTeaArtifacts with object-specific hover physics
## (shake, pendulum sway, lift, rising tea steam, glowing embers), optional inlaid material icon,
## a whisper-clean 2-4 char caption underneath, and a subtle status tag dot.

signal hover_detail_changed(btn: Button, active: bool)

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const Artifacts = preload("res://scripts/views/camp/neighbors/camp_tea_artifacts.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")

const IVORY := Color("fbf1dc")
const WARM_SUB := Color("d8c3a2")
const GOLD_HI := Color("fae294")
const SEAL_HI := Color("de5b45")
const INDIGO_HI := Color("7ca4cf")

var artifact_kind := "seal_hanko"
var artifact_variant := "normal"
var caption_text := ""
var badge_text := ""
var badge_color := GOLD_HI
var detail_text := ""
var reward_text := ""
var reward_amounts: Dictionary = {}
var reward_options: Dictionary = {}
var cost_items: Array = []
var inlay_icon: Texture2D
var pixel_scale := 2.0
var motion_enabled := true
var dark_caption := false
var grounded_plaque := false

var _hovered := false
var _pressed_down := false
var _elapsed := 0.0
var _hover_t := 0.0
var _hover_anim := 0.0
var _pulse_t := 0.0


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("ui_custom_feedback", true)
	set_meta("ui_custom_audio", true)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, empty)
	text = ""
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(func():
		_pressed_down = true
		queue_redraw())
	button_up.connect(func():
		_pressed_down = false
		queue_redraw())
	MotionGuard.bind(self, _sync_process, false)
	_sync_process()


func configure_artifact(
	kind: String,
	caption: String,
	badge := "",
	b_col := GOLD_HI,
	detail := "",
	variant := "normal",
	icon_tex: Texture2D = null,
	costs: Array = [],
	reward := "",
	amounts: Dictionary = {},
	options: Dictionary = {}
) -> void:
	artifact_kind = kind
	caption_text = caption
	badge_text = badge
	badge_color = b_col
	detail_text = detail
	reward_text = reward
	reward_amounts = amounts
	reward_options = options
	artifact_variant = variant
	inlay_icon = icon_tex
	cost_items = costs.duplicate(true)
	_sync_process()
	queue_redraw()


func has_hover_copy() -> bool:
	return not detail_text.is_empty() or not reward_text.is_empty() or not cost_items.is_empty() \
		or not reward_amounts.is_empty() or not reward_options.is_empty()


func trigger_pulse() -> void:
	_pulse_t = 1.0
	_sync_process()
	queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_process()
	queue_redraw()


func _on_mouse_entered() -> void:
	_hovered = true
	_hover_anim = 1.0
	hover_detail_changed.emit(self, true)
	_sync_process()
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	_pressed_down = false
	_hover_anim = 0.0
	hover_detail_changed.emit(self, false)
	_sync_process()
	queue_redraw()


func _sync_process() -> void:
	var needs_live := artifact_kind in ["teacup_poke", "ema_plaque", "brazier_kettle", "omamori_charm", "keepsake_box"] or _hovered or _hover_t > 0.01 or _hover_anim > 0.01 or _pulse_t > 0.01
	MotionGuard.sync(self, motion_enabled and needs_live and not Engine.is_editor_hint())


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt
	var tgt := 1.0 if (_hovered and not disabled) else 0.0
	_hover_t = move_toward(_hover_t, tgt, dt * 11.0)
	if _hover_anim > 0.0:
		_hover_anim = maxf(0.0, _hover_anim - dt * 2.0)
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - dt * 5.2)
	if not _hovered and _hover_t <= 0.01 and _hover_anim <= 0.01 and _pulse_t <= 0.01 and not (artifact_kind in ["teacup_poke", "ema_plaque", "brazier_kettle", "omamori_charm", "keepsake_box"]):
		set_process(false)
	queue_redraw()


## One-shot damped swing for the hover entrance: plays once on mouse_entered and rests until exit.
func _hover_swing(cycles: float) -> float:
	if _hover_anim <= 0.0:
		return 0.0
	return sin((1.0 - _hover_anim) * TAU * cycles) * _hover_anim


func _resolve_variant() -> String:
	if disabled:
		return "disabled"
	if artifact_kind in ["ema_plaque", "omamori_charm"]:
		return artifact_variant
	if artifact_kind == "furoshiki_bundle":
		if artifact_variant == "wish":
			return "wish_hover" if _hovered else "wish"
		return "pressed" if _pressed_down else ("hover" if _hovered else "normal")
	return "pressed" if _pressed_down else ("hover" if _hovered else artifact_variant)


func _draw() -> void:
	var tex := Artifacts.get_texture(artifact_kind, _resolve_variant())
	if tex == null:
		return
	var tex_sz := Vector2(tex.get_size()) * pixel_scale
	var cx := floorf(size.x * 0.5)
	var art_cy := floorf((size.y - (18.0 if not caption_text.is_empty() else 4.0)) * 0.5)

	# Grounded contact shadow resting gently on the lacquer wood / garden stone
	var sh_w := minf(tex_sz.x * 0.40, 30.0)
	var sh_y := floorf(art_cy + tex_sz.y * 0.42)
	draw_rect(Rect2(floorf(cx - sh_w), sh_y, sh_w * 2.0, 4.0), Color(0.04, 0.02, 0.01, 0.18))
	draw_rect(Rect2(floorf(cx - sh_w * 0.68), sh_y + 1.0, sh_w * 1.36, 2.0), Color(0.04, 0.02, 0.01, 0.24))

	# Whisper-soft warm tabletop halo on hover (zero box border!)
	if _hover_t > 0.02 and not disabled:
		draw_circle(Vector2(cx, art_cy + 4.0), maxf(tex_sz.x, tex_sz.y) * 0.40, Color(0.98, 0.86, 0.56, 0.09 * _hover_t))

	# Object-specific physical micro-motion (shake / sway / lift / recoil)
	var dy := (-3.5 * _hover_t) if not _pressed_down else 2.0
	if _pulse_t > 0.01:
		dy -= sin(_pulse_t * PI) * 4.0
	var dx := 0.0
	var rot := 0.0
	if motion_enabled and not disabled:
		match artifact_kind:
			"omikuji_box":
				var shake := _hover_swing(3.0)
				rot = shake * 0.09
				dx = shake * 1.5
			"ema_plaque", "omamori_charm":
				rot = sin(_elapsed * 2.1) * 0.022 + _hover_swing(2.0) * 0.06
			"furoshiki_bundle":
				rot = _hover_swing(1.5) * 0.05
			"sake_cup":
				rot = _hover_swing(2.0) * 0.06
			"rumor_fan":
				rot = _hover_swing(3.0) * 0.085
			"craft_lesson":
				if _hovered:
					dy -= 1.0
			"brazier_kettle":
				if _hovered:
					dy = -1.5
			"keepsake_box":
				dy -= (0.6 + sin(_elapsed * 3.0) * 1.1) if not _pressed_down else 0.0

	var draw_pos := Vector2(floorf(cx - tex_sz.x * 0.5 + dx), floorf(art_cy - tex_sz.y * 0.5 + dy))
	if absf(rot) > 0.001:
		var piv := Vector2(cx, draw_pos.y + (6.0 if artifact_kind in ["ema_plaque", "omamori_charm"] else (tex_sz.y * 0.78 if artifact_kind == "rumor_fan" else tex_sz.y * 0.55)))
		draw_set_transform(piv, rot, Vector2.ONE)
		draw_texture_rect(tex, Rect2(draw_pos - piv, tex_sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect(tex, Rect2(draw_pos, tex_sz), false)

	# Peeking pixel material icon nested inside the Furoshiki cloth medallion!
	if inlay_icon != null and artifact_kind == "furoshiki_bundle" and not disabled:
		var ic_sz := Vector2(18.0, 18.0)
		var ic_pos := Vector2(floorf(cx - ic_sz.x * 0.5 + dx), floorf(draw_pos.y + tex_sz.y * 0.60 - ic_sz.y * 0.5))
		draw_texture_rect(inlay_icon, Rect2(ic_pos, ic_sz), false)

	# Live rising pixel steam wisps for Teacup & Charcoal Brazier Kettle
	if motion_enabled and not disabled and artifact_kind in ["teacup_poke", "brazier_kettle"]:
		var count := 4 if artifact_kind == "brazier_kettle" else 2
		for i in range(count):
			var ph := fposmod(_elapsed * (0.65 if _hovered else 0.42) + float(i) * (1.0 / float(count)), 1.0)
			var sx := cx + (sin(ph * 5.0 + float(i) * 1.9) * 6.0) + (-10.0 if (artifact_kind == "brazier_kettle" and i == 0) else 0.0)
			var sy := draw_pos.y + (8.0 if artifact_kind == "brazier_kettle" else 4.0) - ph * (20.0 + _hover_t * 10.0)
			var a := sin(ph * PI) * (0.68 if _hovered else 0.42)
			draw_rect(Rect2(floorf(sx), floorf(sy), 3.0, 3.0), Color(0.98, 0.96, 0.90, a))

	# Ultra-restrained 1-line handwritten caption resting gently beneath the physical object (zero corner spoiler tags!)
	var cap_font := Typography.CAPTION
	if cap_font != null and not caption_text.is_empty():
		var tw := Typography.text_width(cap_font, caption_text, 11)
		var tx := floorf(cx - tw * 0.5)
		var ty := floorf(size.y - 4.0)
		if grounded_plaque:
			# Hand-cut dark cedar nameplate pill so standalone world objects read sharply on light gravel!
			var pw := tw + 14.0
			var px := floorf(cx - pw * 0.5)
			var py := floorf(size.y - 16.0)
			draw_rect(Rect2(px + 1.0, py + 1.0, pw, 15.0), Color(0.05, 0.03, 0.01, 0.30))
			draw_rect(Rect2(px + 2.0, py, pw - 4.0, 15.0), Color("3b271ae8"))
			draw_rect(Rect2(px, py + 2.0, pw, 11.0), Color("3b271ae8"))
			draw_rect(Rect2(px + 2.0, py, pw - 4.0, 1.5), Color("b88b48", 0.55))
		var col: Color
		if disabled:
			col = Color("a69682") if not dark_caption else Color("8c7d6b")
		elif dark_caption:
			col = Color("2e2218") if not _hovered else Color("9e3424")
		else:
			col = GOLD_HI if _hovered else IVORY
		if not dark_caption:
			Typography.draw_text(self, cap_font, Vector2(tx + 1.0, ty + 1.0), caption_text, 11, Color(0.05, 0.03, 0.01, 0.78))
		Typography.draw_text(self, cap_font, Vector2(tx, ty), caption_text, 11, col)
