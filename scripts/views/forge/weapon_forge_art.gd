extends Control
## High-craft Japanese pixel-art blacksmith weapon showcase & embossed brass-rivet forge rail.
## Displays exact 2x nearest-neighbor 96x56 class weapons from weapons_atlas.png inside a
## dark cedar hearth niche, with 10 embossed forged brass rivets replacing flat progress bars.
const Glossary = preload("res://scripts/contracts/glossary.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Contract = preload("res://scripts/contracts/residence_contract.gd")
const WEAPONS_ATLAS: Texture2D = preload("res://assets/forge/weapons_atlas.png")
const WALNUT_TEX: Texture2D = preload("res://assets/ui/textures/walnut_grain.png")

const CELL_W := 96
const CELL_H := 56
const ARCHETYPES := [
	"bulwark", "paladin", "commander", "archer",
	"assassin", "musketeer", "sorcerer", "samurai",
]

var archetype := "bulwark"
var weapon_title := GameText.forge_ui("weapon_forge_art.weapon_title")
var gear_level := 0
var gear_cap := 10
var material_name := GameText.forge_ui("weapon_forge_art.material_name")
var motion_enabled := true
var _clock := 0.0
var _forge_flash := 0.0
var _last_visual_id := ""


func _ready() -> void:
	custom_minimum_size = Vector2(0, 154)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_PASS


func _process(delta: float) -> void:
	var win := get_window()
	if not is_visible_in_tree() or (win != null and not win.visible):
		return
	var dt := minf(delta, 0.1)
	if _forge_flash > 0.0:
		_forge_flash = maxf(0.0, _forge_flash - dt * float(Contract.MOTION.forge_flash_decay_rate))
		queue_redraw()
	if motion_enabled and gear_level > 0:
		_clock += dt
		queue_redraw()
	elif _forge_flash <= 0.0:
		set_process(false)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process((enabled and gear_level > 0) or _forge_flash > 0.0)
	queue_redraw()


func present(visual_id: String, job_name: String, level: int, cap: int, mat_name: String) -> void:
	var prev_vid := _last_visual_id
	var prev_lvl := gear_level
	_last_visual_id = visual_id
	archetype = _classify(visual_id, job_name)
	gear_level = maxi(0, level)
	gear_cap = maxi(1, cap)
	material_name = mat_name
	weapon_title = _title_for(archetype, job_name, gear_level)

	if prev_vid != visual_id:
		_forge_flash = 0.0
	elif gear_level == prev_lvl + 1 and motion_enabled:
		_forge_flash = 1.0
	set_process((motion_enabled and gear_level > 0) or _forge_flash > 0.0)
	queue_redraw()


static func _classify(visual_id: String, job_name: String) -> String:
	var low := (visual_id + " " + job_name).to_lower()
	if low.contains("bulwark") or low.contains("guardian") or low.contains("cavalry") or low.contains("重卫") or low.contains("禁卫") or low.contains("重骑"):
		return "bulwark"
	if low.contains("paladin") or low.contains("crusader") or low.contains("inquisitor") or low.contains("誓卫") or low.contains("十字军") or low.contains("审判"):
		return "paladin"
	if low.contains("commander") or low.contains("banneret") or low.contains("统帅") or low.contains("执旗"):
		return "commander"
	if low.contains("musketeer") or low.contains("cannon") or low.contains("gunner") or low.contains("bapper") or low.contains("pyromaniac") or low.contains("火炮") or low.contains("投弹") or low.contains("纵火"):
		return "musketeer"
	if low.contains("marksman") or low.contains("windrunner") or low.contains("windwalker") or low.contains("sniper") or low.contains("sharpshooter") or low.contains("archer") or low.contains("ballista") or low.contains("falconer") or low.contains("trapper") or low.contains("skirmisher") or low.contains("ranger") or low.contains("射") or low.contains("弓") or low.contains("狙") or low.contains("弩") or low.contains("标枪"):
		return "archer"
	if low.contains("duelist") or low.contains("决斗"):
		return "samurai"
	if low.contains("assassin") or low.contains("rogue") or low.contains("shinobi") or low.contains("shadowblade") or low.contains("nightstalker") or low.contains("phantomthief") or low.contains("poisoner") or low.contains("刺") or low.contains("忍"):
		return "assassin"
	if low.contains("warlock") or low.contains("sorcerer") or low.contains("pyromancer") or low.contains("chronomancer") or low.contains("archon") or low.contains("evoker") or low.contains("necromancer") or low.contains("electromancer") or low.contains("alchemist") or low.contains("plaguedoctor") or low.contains("madchemist") or low.contains("toxicologist") or low.contains("mage") or low.contains("法") or low.contains("术") or low.contains("医") or low.contains("药"):
		return "sorcerer"
	if low.contains("warlord") or low.contains("samurai") or low.contains("blademaster") or low.contains("swordsaint") or low.contains("kensei") or low.contains("berserker") or low.contains("executioner") or low.contains("spellblade") or low.contains("ronin") or low.contains("monk") or low.contains("zenmaster") or low.contains("ironfist") or low.contains("drunkenfist") or low.contains("winddancer") or low.contains("tigerclaw") or low.contains("狂") or low.contains("武") or low.contains("战将") or low.contains("剑") or low.contains("破军") or low.contains("浪人") or low.contains("拳") or low.contains("禅"):
		return "samurai"
	return "bulwark"


static func _title_for(kind: String, job_name: String, lvl: int) -> String:
	var prefix := GameText.forge_ui("weapon_forge_art.title_for.prefix") if lvl <= 0 else (GameText.forge_ui("weapon_forge_art.title_for") if lvl < 4 else (GameText.forge_ui("weapon_forge_art.title_for_2") if lvl < 8 else GameText.forge_ui("weapon_forge_art.title_for_3")))
	match kind:
		"bulwark":
			return GameText.forge_ui("weapon_forge_art.title_for_4") % prefix
		"paladin":
			return GameText.forge_ui("weapon_forge_art.title_for_5") % prefix
		"commander":
			return GameText.forge_ui("weapon_forge_art.title_for_6") % prefix
		"archer":
			return GameText.forge_ui("weapon_forge_art.title_for_7") % prefix
		"assassin":
			return GameText.forge_ui("weapon_forge_art.title_for_8") % prefix
		"musketeer":
			return GameText.forge_ui("weapon_forge_art.title_for_9") % prefix
		"sorcerer":
			return GameText.forge_ui("weapon_forge_art.title_for_10") % prefix
		"samurai":
			return GameText.forge_ui("weapon_forge_art.title_for_11") % prefix
	return GameText.forge_ui("weapon_forge_art.title_for_12") % [prefix, job_name]


func _draw_tiled_wood(rect: Rect2, alpha: float) -> void:
	if WALNUT_TEX == null:
		return
	var tw := float(WALNUT_TEX.get_width())
	var th := float(WALNUT_TEX.get_height())
	var y := rect.position.y
	while y < rect.end.y:
		var ch := minf(th, rect.end.y - y)
		var x := rect.position.x
		while x < rect.end.x:
			var cw := minf(tw, rect.end.x - x)
			draw_texture_rect_region(WALNUT_TEX, Rect2(x, y, cw, ch), Rect2(0.0, 0.0, cw, ch), Color(1.0, 1.0, 1.0, alpha))
			x += tw
		y += th


func _draw() -> void:
	if size.x < 80.0 or size.y < 80.0:
		return
	var tier := 0 if gear_level <= 0 else (1 if gear_level < 4 else (2 if gear_level < 8 else 3))

	# 1. Recessed Dark-Cedar Weapon Alcove (upper 114px) with subtle walnut woodgrain & overhanging top shadow
	var alcove_h := 114.0
	var alcove := Rect2(0.0, 0.0, size.x, alcove_h)
	draw_rect(alcove, Color("312116"))
	draw_rect(Rect2(2.0, 2.0, size.x - 4.0, alcove_h - 4.0), Color("3c281b"))
	_draw_tiled_wood(alcove.grow(-2.0), 0.72)
	# Soft vertical depth wash (darker ceiling recess, warm lantern pool near center stand)
	draw_rect(Rect2(0.0, 0.0, size.x, 12.0), Color(0.06, 0.03, 0.01, 0.42))
	draw_rect(Rect2(0.0, 12.0, size.x, 10.0), Color(0.06, 0.03, 0.01, 0.18))
	draw_rect(Rect2(0.0, alcove_h - 16.0, size.x, 16.0), Color(0.11, 0.07, 0.04, 0.36))
	draw_rect(Rect2(0.0, alcove_h - 1.5, size.x, 1.5), Color(0.95, 0.83, 0.62, 0.24))

	# Warm hearth aura behind forged weapon (intensifies with forging tier + forge flash!)
	var pulse := (0.86 + 0.14 * sin(_clock * 2.6)) if motion_enabled else 0.94
	var glow_a := (0.06 + float(tier) * 0.055) * pulse + _forge_flash * 0.28
	var glow_c := Color("f5c56b") if tier >= 3 else (Color("8ec7f0") if tier == 2 else Color("e8b972"))
	var gcx := floorf(size.x * 0.5)
	var gcy := floorf(alcove_h * 0.54)
	for step_g in [Vector3(96.0, 38.0, 0.35), Vector3(68.0, 26.0, 0.65), Vector3(42.0, 16.0, 1.0)]:
		var v: Vector3 = step_g
		var rx: float = v.x
		var ry: float = v.y
		var col := Color(glow_c.r, glow_c.g, glow_c.b, glow_a * v.z)
		draw_rect(Rect2(gcx - rx, gcy - ry, rx * 2.0, ry * 2.0), col)

	# 2. Exact 2x Integer Nearest-Neighbor 96x56 Weapon Sprite from weapons_atlas.png (192x112!)
	var col_idx := ARCHETYPES.find(archetype)
	if col_idx < 0:
		col_idx = 0
	if WEAPONS_ATLAS != null:
		var scale_f := 2.0 if size.x >= 210.0 else 1.5
		var dw := float(CELL_W) * scale_f
		var dh := float(CELL_H) * scale_f
		var dest := Rect2(floorf(gcx - dw * 0.5), floorf(alcove_h - dh + 4.0), dw, dh)
		var src := Rect2(float(col_idx * CELL_W), float(tier * CELL_H), float(CELL_W), float(CELL_H))
		draw_texture_rect_region(WEAPONS_ATLAS, dest, src, Color.WHITE)
		# Crisp double-band blade-gleam highlight sweep immediately after forging
		if _forge_flash > 0.02:
			var prog := 1.0 - _forge_flash
			var sweep_x := lerpf(dest.position.x + 8.0, dest.end.x - 22.0, prog)
			draw_rect(Rect2(floorf(sweep_x), dest.position.y + 16.0, 14.0, dh - 32.0), Color(1.0, 0.96, 0.80, _forge_flash * 0.48))
			draw_rect(Rect2(floorf(sweep_x + 4.0), dest.position.y + 20.0, 5.0, dh - 40.0), Color(1.0, 0.99, 0.92, _forge_flash * 0.62))

	# 3. Top-left & Top-right Lacquered Name/Tier Engraving inside Alcove
	var font_title := get_theme_font("font", "SectionLabel")
	var font_cap := get_theme_font("font", "CaptionLabel")
	if font_title != null:
		UI.Typography.draw_bounded_text(self, font_title, Vector2(11.0, 22.0), weapon_title, HORIZONTAL_ALIGNMENT_LEFT, int(size.x - 94.0), 13, Color("f6e9cc"))
	if font_cap != null:
		var tier_txt := CopyFormat.level_with_cap(gear_level, gear_cap)
		var tw := UI.Typography.text_width(font_cap, tier_txt, 11)
		var tier_col := Color("f7dc8d") if tier >= 2 else Color("d4c09e")
		UI.Typography.draw_text(self, font_cap, Vector2(size.x - tw - 11.0, 21.0), tier_txt, 11, tier_col)

	# 4. Lower Carved Forge Rail with 10 Symmetrically Spaced Embossed Forged Brass Rivets (锻纹铜钉)
	var rail := Rect2(0.0, alcove_h + 4.0, size.x, maxf(28.0, size.y - alcove_h - 4.0))
	draw_rect(rail, Color("e6dac1"))
	draw_rect(Rect2(rail.position.x, rail.position.y, rail.size.x, 1.5), Color(0.16, 0.10, 0.05, 0.18))
	draw_rect(Rect2(rail.position.x, rail.end.y - 1.5, rail.size.x, 1.5), Color(1.0, 0.98, 0.92, 0.56))

	var pips := mini(10, gear_cap)
	var filled := clampi(roundi(float(gear_level) * float(pips) / float(maxi(1, gear_cap))), 0, pips)
	if gear_level > 0 and filled == 0:
		filled = 1
	var slot_w := 14.0
	var pad_rail := 18.0
	var gap := minf(22.0, maxf(6.0, (size.x - pad_rail * 2.0 - float(pips) * slot_w) / float(maxi(1, pips - 1))))
	var total_w := float(pips) * slot_w + float(pips - 1) * gap
	var rx0 := floorf((size.x - total_w) * 0.5)
	var rcy := floorf(rail.get_center().y)
	# Subtle carved horizontal groove linking the rivets
	draw_rect(Rect2(rx0 + 4.0, rcy - 1.0, total_w - 8.0, 2.0), Color(0.32, 0.23, 0.14, 0.25))
	for i in range(pips):
		var cx_p := floorf(rx0 + float(i) * (slot_w + gap) + slot_w * 0.5)
		var lit := i < filled
		# Recessed socket hole
		draw_rect(Rect2(cx_p - 5.0, rcy - 5.0, 10.0, 10.0), Color("4f3825") if lit else Color("c4b393"))
		draw_rect(Rect2(cx_p - 5.0, rcy - 5.0, 10.0, 1.5), Color(0.10, 0.06, 0.03, 0.34))
		if lit:
			# Embossed forged brass dome rivet catching light
			var brass := Color("d6a442") if tier < 3 else Color("f5cc5d")
			var gleam := Color("fff0b3")
			draw_rect(Rect2(cx_p - 4.0, rcy - 4.0, 8.0, 8.0), brass)
			draw_rect(Rect2(cx_p - 3.0, rcy - 3.0, 5.0, 3.0), gleam)
			draw_rect(Rect2(cx_p - 4.0, rcy + 2.0, 8.0, 2.0), Color("7a531d"))
			# Freshly forged brass rivet warm gleam pulse
			if _forge_flash > 0.05 and i == filled - 1:
				draw_rect(Rect2(cx_p - 6.0, rcy - 6.0, 12.0, 12.0), Color(1.0, 0.92, 0.56, _forge_flash * 0.52))
		else:
			# Dim hollow un-forged socket
			draw_rect(Rect2(cx_p - 3.0, rcy - 3.0, 6.0, 6.0), Color("d5c6a8"))
			draw_rect(Rect2(cx_p - 3.0, rcy + 2.0, 6.0, 1.0), Color(1.0, 0.98, 0.92, 0.50))
