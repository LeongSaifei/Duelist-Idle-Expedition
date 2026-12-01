class_name CampVillagersRenderer
extends RefCounted

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const GameText = preload("res://scripts/contracts/game_text.gd")
## Procedural pixel-art CanvasItem renderer for CampVillagers (residents, commuters, pets, watchman, effects, speech bubbles).
## Stateless static renderer operating on host: Control (zero RefCounted back-references).

const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const INK = CampVillagersSpecs.INK
const SKIN = CampVillagersSpecs.SKIN
const SKIN_WARM = CampVillagersSpecs.SKIN_WARM
const WHITE = CampVillagersSpecs.WHITE
const SILVER_HAIR = CampVillagersSpecs.SILVER_HAIR
const INDIGO = CampVillagersSpecs.INDIGO
const INDIGO_HI = CampVillagersSpecs.INDIGO_HI
const VERMILION = CampVillagersSpecs.VERMILION
const VERMILION_HI = CampVillagersSpecs.VERMILION_HI
const BROWN = CampVillagersSpecs.BROWN
const BROWN_HI = CampVillagersSpecs.BROWN_HI
const OLIVE = CampVillagersSpecs.OLIVE
const OCHRE = CampVillagersSpecs.OCHRE
const CHARCOAL = CampVillagersSpecs.CHARCOAL
const SLATE = CampVillagersSpecs.SLATE
const SAGE = CampVillagersSpecs.SAGE
const TAUPE = CampVillagersSpecs.TAUPE
const SAKURA = CampVillagersSpecs.SAKURA
const WISTERIA = CampVillagersSpecs.WISTERIA
const CELADON = CampVillagersSpecs.CELADON
const PERSIMMON = CampVillagersSpecs.PERSIMMON
const SKY_TUNIC = CampVillagersSpecs.SKY_TUNIC
const MARIGOLD = CampVillagersSpecs.MARIGOLD
const MINT_TUNIC = CampVillagersSpecs.MINT_TUNIC
const PLUM = CampVillagersSpecs.PLUM
const CORAL = CampVillagersSpecs.CORAL
const GOLD = CampVillagersSpecs.GOLD
const EMBER = CampVillagersSpecs.EMBER
const IRON = CampVillagersSpecs.IRON
const SNOW_WHITE = CampVillagersSpecs.SNOW_WHITE
const STRAW = CampVillagersSpecs.STRAW
const STRAW_HI = CampVillagersSpecs.STRAW_HI
const GINGER = CampVillagersSpecs.GINGER
const GINGER_DARK = CampVillagersSpecs.GINGER_DARK
const SHIBA = CampVillagersSpecs.SHIBA
const SHIBA_CREAM = CampVillagersSpecs.SHIBA_CREAM
const UMBRELLA_PALETTES = CampVillagersSpecs.UMBRELLA_PALETTES
const PARASOL_PALETTES = CampVillagersSpecs.PARASOL_PALETTES
const RAINBOW_SPARK_COLORS = CampVillagersSpecs.RAINBOW_SPARK_COLORS

static func _lamp_warmth_at(host: Control, foot: Vector2) -> float:
	if host.daylight.x < 0.28 or host.lamp_positions.is_empty():
		return 0.0
	var best := 0.0
	for lp in host.lamp_positions:
		var dx := absf(foot.x - lp.x)
		if dx < 64.0:
			best = maxf(best, exp(-(dx * dx) / (34.0 * 34.0)))
	return best * smoothstep(0.28, 0.78, host.daylight.x)


static func _env_tint(host: Control, col: Color, alpha := 1.0, lamp_warmth := 0.0) -> Color:
	var night := clampf(host.daylight.x, 0.0, 1.0)
	var twi := clampf(host.daylight.y, 0.0, 1.0)
	var tinted := col.lerp(col * Color(0.52, 0.60, 0.82), night * 0.80)
	tinted = tinted.lerp(tinted * Color(1.06, 0.90, 0.78), twi * 0.35)
	if lamp_warmth > 0.01:
		var warmed := Color(
			minf(1.0, tinted.r + 0.34 * lamp_warmth),
			minf(1.0, tinted.g + 0.22 * lamp_warmth),
			minf(1.0, tinted.b + 0.07 * lamp_warmth)
		)
		tinted = tinted.lerp(warmed, 0.85)
	return Color(tinted.r, tinted.g, tinted.b, col.a * alpha)


static func draw_all(host: Control) -> void:
	if host.anchors.is_empty():
		return
	var phase: String = host.time_phase()
	var mode: String = host.weather_mode()
	var phenom: String = host.active_phenomenon()
	var is_evening_or_night: bool = phase in ["evening", "curfew", "late_night"] or host.daylight.x >= 0.45

	# 1. Ambient smoke & steam behind rooflines (GPU-batched via ParticleBatch2D when mounted)
	var bg_batch: MultiMeshInstance2D = host.get("_bg_particle_batch")
	var use_bg_batch := is_instance_valid(bg_batch)
	if use_bg_batch:
		bg_batch.begin()
	for p in host.particles:
		var kind := String(p.kind)
		if kind != "smoke" and kind != "hq_smoke" and kind != "steam":
			continue
		var frac := float(p.life) / float(p.max_life)
		var base_a := 0.44 if kind == "smoke" else (0.36 if kind == "hq_smoke" else 0.42)
		var a := (1.0 - frac) * base_a
		var r := float(p.size) + frac * 2.5
		var base_c := Color("4f4b4a") if kind == "smoke" else (Color("dedcd6") if kind == "hq_smoke" else Color("f2f6f5"))
		var c := _env_tint(host, base_c, a)
		var rr := roundf(r)
		if use_bg_batch:
			bg_batch.push_quad(Vector2(roundf(Vector2(p.pos).x), roundf(Vector2(p.pos).y)), Vector2(rr, rr), c)
		else:
			host.draw_rect(Rect2(roundf(Vector2(p.pos).x - r * 0.5), roundf(Vector2(p.pos).y - r * 0.5), rr, rr), c)
	if use_bg_batch:
		bg_batch.commit()

	# 1b. Winter mini snowman beside HQ when deep snow accumulates
	if host.season == 3 and host.snow_depth > 0.24 and host.anchors.has("camp"):
		_draw_mini_snowman(host, Vector2(roundf(float(host.anchors.camp.door.x) - 15.0), roundf(float(host.anchors.camp.ground_y) + 1.0)))

	# 2. Resident villagers
	for res in host.residents:
		var alpha := float(res.get("alpha", 1.0))
		if String(res.get("state", "inside")) == "inside" or alpha <= 0.02:
			continue
		_draw_resident(host, res, is_evening_or_night, mode, phenom)

	# 3. Village pets (ginger cat & Shiba Inu)
	for pet in host.pets:
		if String(pet.get("state", "inside")) != "inside" and float(pet.get("alpha", 0.0)) > 0.02:
			_draw_pet(host, pet, phenom)

	# 4. Commuting villagers (Y-sorted) + night watchman
	var walkers: Array[Dictionary] = []
	for c in host.commuters:
		if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.02:
			walkers.append(c)
	walkers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.y) < float(b.y))
	for c in walkers:
		_draw_commuter(host, c, is_evening_or_night, mode, phase, phenom)

	if not host.watchman.is_empty() and String(host.watchman.get("state", "inside")) != "inside" and float(host.watchman.get("alpha", 0.0)) > 0.02:
		_draw_watchman(host, mode)

	# 5. Foreground effects: sparks, clashes, snow puffs, leaves, puddle splashes, breath, fireflies & sparkles
	var fg_batch: MultiMeshInstance2D = host.get("_fg_particle_batch")
	var use_fg_batch := is_instance_valid(fg_batch)
	if use_fg_batch:
		fg_batch.begin()
	for p in host.particles:
		var kind := String(p.kind)
		if kind == "smoke" or kind == "hq_smoke" or kind == "steam":
			continue
		var frac := float(p.life) / float(p.max_life)
		var pos := Vector2(p.pos)
		if kind == "firefly":
			var pulse := 0.45 + 0.55 * sin(host.elapsed * 6.0 + float(p.get("phase", 0.0)))
			var fa := sin(PI * frac) * pulse
			host.draw_circle(pos, 3.5, Color(0.84, 0.96, 0.45, fa * 0.22))
			if use_fg_batch:
				fg_batch.push_quad(Vector2(roundf(pos.x) + 0.75, roundf(pos.y) + 0.75), Vector2(1.5, 1.5), Color(0.95, 1.0, 0.65, fa * 0.92))
			else:
				host.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 1.5, 1.5), Color(0.95, 1.0, 0.65, fa * 0.92))
			continue
		if kind == "breath_puff":
			var bc := Color(0.92, 0.95, 0.98, (1.0 - frac) * 0.52)
			if use_fg_batch: fg_batch.push_quad(Vector2(roundf(pos.x) + 1.0, roundf(pos.y) + 1.0), Vector2(2.0, 2.0), bc)
			else: host.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 2.0, 2.0), bc)
			continue
		if kind == "splash":
			var sc := Color(0.74, 0.88, 0.95, (1.0 - frac) * 0.78)
			if use_fg_batch: fg_batch.push_quad(Vector2(roundf(pos.x) + 0.75, roundf(pos.y) + 0.75), Vector2(1.5, 1.5), sc)
			else: host.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 1.5, 1.5), sc)
			continue
		if kind == "wonder_sparkle":
			var wc: Color = p.get("col", GOLD)
			wc.a = sin(PI * frac) * 0.90
			if use_fg_batch:
				fg_batch.push_quad(Vector2(roundf(pos.x) + 1.0, roundf(pos.y) + 1.0), Vector2(2.0, 2.0), wc)
				fg_batch.push_quad(Vector2(roundf(pos.x) + 1.0, roundf(pos.y) + 1.5), Vector2(4.0, 1.0), Color(wc.r, wc.g, wc.b, wc.a * 0.45))
			else:
				host.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 2.0, 2.0), wc)
				host.draw_rect(Rect2(roundf(pos.x) - 1.0, roundf(pos.y) + 1.0, 4.0, 1.0), Color(wc.r, wc.g, wc.b, wc.a * 0.45))
			continue
		var c := GOLD.lerp(EMBER, frac) if kind == "spark" else (SNOW_WHITE if kind == "snow_puff" else (Color("d96b27").lerp(OCHRE, frac) if kind == "autumn_leaf" else WHITE))
		c.a = 1.0 - frac
		if use_fg_batch: fg_batch.push_quad(Vector2(roundf(pos.x) + 1.0, roundf(pos.y) + 1.0), Vector2(2.0, 2.0), c)
		else: host.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 2.0, 2.0), c)
	if use_fg_batch:
		fg_batch.commit()

	# 6. Restrained borderless washi speech bubbles & hover nameplates above named NPCs
	var font := ThemeDB.fallback_font
	var active_bubble_ids := {}
	for b in host.speech_bubbles:
		var life := float(b.get("life", 0.0))
		var max_life := maxf(0.1, float(b.get("max_life", 3.2)))
		var fade := minf(1.0, life * 6.0) * clampf((max_life - life) * 2.4, 0.0, 1.0)
		if fade <= 0.02 or font == null:
			continue
		var bnid := String(b.get("npc_id", ""))
		active_bubble_ids[bnid] = true
		var txt := String(b.get("text", ""))
		var anchor: Vector2 = Vector2(b.get("pos_override", Vector2.ZERO)) if b.has("pos_override") else host._npc_anchor_pos(bnid)
		var tw := UI.Typography.text_width(font, txt, 11)
		var bw := tw + 12.0
		var bh := 17.0
		var bx := clampf(roundf(anchor.x - bw * 0.5), 6.0, maxf(6.0, host.size.x - bw - 6.0))
		var by := clampf(roundf(anchor.y - bh - 4.0), 4.0, maxf(4.0, host.size.y - bh - 4.0))
		host.draw_rect(Rect2(bx + 1.0, by + 2.0, bw, bh), Color(0.10, 0.07, 0.04, 0.20 * fade))
		host.draw_rect(Rect2(bx, by, bw, bh), Color(0.96, 0.93, 0.85, 0.94 * fade))
		host.draw_rect(Rect2(bx, by, 2.0, bh), Color(0.71, 0.24, 0.18, 0.92 * fade) if bool(b.get("heart", false)) else Color(0.78, 0.62, 0.34, 0.85 * fade))
		UI.Typography.draw_text(host, font, Vector2(bx + 6.0, by + 12.5), txt, 11, Color(0.20, 0.16, 0.12, fade))

	# Warm crimson-gold tiny heart marker above awake spouse on the desktop strip
	if not host.spouse_id.is_empty() and not active_bubble_ids.has(host.spouse_id) and host.hovered_npc_id != host.spouse_id:
		var sp_anchor: Vector2 = host._npc_anchor_pos(host.spouse_id)
		if sp_anchor.x > 8.0 and sp_anchor.x < host.size.x - 8.0:
			var pulse_y := sin(host.elapsed * 2.8) * 1.2 if host.motion_enabled else 0.0
			var hx := roundf(sp_anchor.x)
			var hy := roundf(sp_anchor.y - 6.0 + pulse_y)
			host.draw_rect(Rect2(hx - 2.0, hy - 2.0, 2.0, 2.0), Color("d9483b"))
			host.draw_rect(Rect2(hx + 1.0, hy - 2.0, 2.0, 2.0), Color("d9483b"))
			host.draw_rect(Rect2(hx - 1.0, hy - 1.0, 3.0, 2.0), Color("f26a5a"))
			host.draw_rect(Rect2(hx, hy + 1.0, 1.0, 1.0), Color("d9483b"))

	if font != null and not host.hovered_npc_id.is_empty() and not active_bubble_ids.has(host.hovered_npc_id):
		var hentry := CampNpcs.npc_of(host.hovered_npc_id)
		if not hentry.is_empty():
			var _is_sp: bool = (host.hovered_npc_id == host.spouse_id)
			var hname := String(hentry.get("name", ""))
			var hbday: bool = host.birthday_npc_ids.has(host.hovered_npc_id)
			var hstory: bool = host.story_npc_ids.has(host.hovered_npc_id)
			var sp_cur: String = String(host.spouse_npc_id) if not String(host.spouse_npc_id).is_empty() else String(host.spouse_id)
			var hspouse: bool = (not sp_cur.is_empty()) and sp_cur == host.hovered_npc_id
			if hbday:
				hname = GameText.camp_ui("camp_villagers.tag.birthday") % hname
			elif hstory:
				hname = GameText.camp_ui("camp_villagers.tag.story") % hname
			elif hspouse:
				hname = "★ " + hname
			var hwish: bool = host.wish_npc_ids.has(host.hovered_npc_id)
			var hfavor: bool = host.favor_npc_ids.has(host.hovered_npc_id)
			var hungreet: bool = host.ungreeted_npc_ids.has(host.hovered_npc_id)
			var has_dot: bool = hbday or hstory or hspouse or hwish or hfavor or hungreet
			var dot_col := (
				Color("e67896") if hbday
				else (Color("c43b31") if hspouse
				else (Color("d99b38") if (hstory or hwish)
				else (Color("365273") if hfavor else Color("b83c2c"))))
			)
			var anchor: Vector2 = host._npc_anchor_pos(host.hovered_npc_id)
			var tw := UI.Typography.text_width(font, hname, 11)
			var bw := tw + (16.0 if has_dot else 12.0)
			var bh := 17.0
			var bx := clampf(roundf(anchor.x - bw * 0.5), 6.0, maxf(6.0, host.size.x - bw - 6.0))
			var by := clampf(roundf(anchor.y - bh - 3.0), 4.0, maxf(4.0, host.size.y - bh - 4.0))
			host.draw_rect(Rect2(bx + 1.0, by + 1.5, bw, bh), Color(0.08, 0.05, 0.03, 0.22))
			host.draw_rect(Rect2(bx, by, bw, bh), Color(0.96, 0.93, 0.85, 0.94))
			host.draw_rect(Rect2(bx, by, 2.0, bh), dot_col if has_dot else Color("8c6645"))
			var tx := bx + 6.0
			if has_dot:
				host.draw_circle(Vector2(bx + 7.5, by + bh * 0.5), 2.0, dot_col)
				tx = bx + 11.5
			UI.Typography.draw_text(host, font, Vector2(tx, by + 12.5), hname, 11, Color("2e2218"))


static func _draw_mini_snowman(host: Control, foot: Vector2) -> void:
	var warmth := _lamp_warmth_at(host, foot)
	var ink := Color(INK.r, INK.g, INK.b, 0.92)
	var body := _env_tint(host, SNOW_WHITE, 1.0, warmth)
	host.draw_rect(Rect2(foot.x - 3.0, foot.y - 1.0, 6.0, 1.5), Color(0.10, 0.12, 0.16, 0.28))
	host.draw_rect(Rect2(foot.x - 3.0, foot.y - 5.0, 6.0, 4.0), ink)
	host.draw_rect(Rect2(foot.x - 2.0, foot.y - 4.0, 4.0, 3.0), body)
	host.draw_rect(Rect2(foot.x - 2.0, foot.y - 8.0, 4.0, 3.0), ink)
	host.draw_rect(Rect2(foot.x - 1.0, foot.y - 7.0, 2.0, 2.0), body)
	host.draw_rect(Rect2(foot.x - 2.0, foot.y - 5.0, 4.0, 1.0), _env_tint(host, VERMILION, 1.0, warmth))
	host.draw_rect(Rect2(foot.x + 1.0, foot.y - 7.0, 1.0, 1.0), _env_tint(host, EMBER, 1.0, warmth))


static func _draw_pet(host: Control, pet: Dictionary, phenom: String) -> void:
	var alpha := float(pet.get("alpha", 1.0))
	var pos := Vector2(pet.get("pos", pet.base_pos))
	var kind := String(pet.get("kind", "cat"))
	var dir := 1.0 if int(pet.get("facing", 1)) >= 0 else -1.0
	var react := float(pet.get("hover_react", 0.0))
	var warmth := _lamp_warmth_at(host, pos)
	var ink := Color(INK.r, INK.g, INK.b, alpha)
	var foot := Vector2(roundf(pos.x), roundf(pos.y))

	if kind == "cat":
		# Lounging ginger tabby cat (橘猫) near inn eaves
		var stretch := react > 0.01
		var prowling := String(pet.state) == "prowl"
		host.draw_rect(Rect2(foot.x - 3.0, foot.y - 1.0, 6.0, 1.5), Color(0.10, 0.08, 0.05, 0.28 * alpha))
		var fur := _env_tint(host, GINGER, alpha, warmth)
		var stripe := _env_tint(host, GINGER_DARK, alpha, warmth)
		var cream := _env_tint(host, SHIBA_CREAM, alpha, warmth)
		var body_h := 3.5 if stretch else 3.0
		var body_y := foot.y - (4.5 if (stretch or prowling) else 3.5)
		# Tiny paws when prowling/stretching
		if prowling or stretch:
			host.draw_rect(Rect2(foot.x - 2.5, foot.y - 1.5, 1.0, 1.5), ink)
			host.draw_rect(Rect2(foot.x + 1.5, foot.y - 1.5, 1.0, 1.5), ink)
		# Plump body + tabby stripes
		host.draw_rect(Rect2(foot.x - 3.0, body_y, 6.0, body_h), ink)
		host.draw_rect(Rect2(foot.x - 2.0, body_y + 0.5, 4.0, body_h - 1.0), fur)
		host.draw_rect(Rect2(foot.x - 1.0, body_y + 0.5, 1.0, 1.5), stripe)
		host.draw_rect(Rect2(foot.x + 0.5, body_y + 0.5, 1.0, 1.5), stripe)
		# Head + perked triangular ears
		var hx := foot.x + dir * 2.2
		var hy := body_y - (1.8 if stretch else 1.0)
		host.draw_rect(Rect2(hx - 1.5, hy, 3.0, 2.8), ink)
		host.draw_rect(Rect2(hx - 1.0, hy + 0.5, 2.0, 1.8), fur)
		host.draw_rect(Rect2(hx - 1.5, hy - 1.0, 1.0, 1.0), fur)
		host.draw_rect(Rect2(hx + 0.5, hy - 1.0, 1.0, 1.0), fur)
		host.draw_rect(Rect2(hx + dir * 0.5, hy + 1.5, 1.0, 0.8), cream)
		# Gently flicking upright tail
		var flick := sin(host.elapsed * (7.5 if stretch else 2.2) + float(pet.phase))
		var tx := foot.x - dir * 3.2
		host.draw_rect(Rect2(tx, body_y - 1.5 + flick * 0.6, 1.2, 2.8), fur)
		host.draw_rect(Rect2(tx, body_y - 2.0 + flick * 0.6, 1.2, 1.0), cream)
		# Festive pet adornments for Ginger Cat!
		match host.active_occasion():
			"christmas":
				host.draw_rect(Rect2(hx - 1.5, hy - 1.5, 3.0, 1.0), _env_tint(host, SNOW_WHITE, alpha, warmth))
				host.draw_rect(Rect2(hx - 1.0, hy - 3.0, 2.0, 1.5), _env_tint(host, Color("cc3329"), alpha, warmth))
				host.draw_rect(Rect2(hx - dir * 1.5, hy - 2.5, 1.0, 1.0), _env_tint(host, SNOW_WHITE, alpha, warmth))
			"halloween":
				host.draw_rect(Rect2(hx - 2.2, hy - 0.8, 4.4, 1.0), ink)
				host.draw_rect(Rect2(hx - 1.2, hy - 3.0, 2.4, 2.2), _env_tint(host, Color("45295e"), alpha, warmth))
				host.draw_rect(Rect2(hx - 1.2, hy - 1.5, 2.4, 0.8), _env_tint(host, Color("eb8826"), alpha, warmth))
			"new_year", "new_years_eve":
				host.draw_rect(Rect2(hx - 1.2, body_y + 0.5, 2.4, 1.2), _env_tint(host, VERMILION_HI, alpha, warmth))
				host.draw_rect(Rect2(hx - 0.5, body_y + 0.5, 1.0, 1.2), _env_tint(host, GOLD, alpha, warmth))
			"hanami":
				host.draw_rect(Rect2(hx - 0.8, hy - 1.6, 2.0, 1.4), _env_tint(host, Color("f7b5c8"), alpha, warmth))
			"mid_autumn":
				host.draw_rect(Rect2(hx - 1.2, hy - 2.5, 1.0, 2.0), _env_tint(host, SNOW_WHITE, alpha, warmth))
				host.draw_rect(Rect2(hx + 0.4, hy - 2.5, 1.0, 2.0), _env_tint(host, SNOW_WHITE, alpha, warmth))
			"tanabata", "starlight_watch":
				host.draw_rect(Rect2(hx - 0.5, body_y + 0.6, 1.2, 1.2), Color(0.98, 0.92, 0.54, alpha))
	else:
		# Playful Shiba Inu (柴犬) trotting near children
		var excited: bool = react > 0.01 or phenom == "rainbow" or not String(host.active_occasion()).is_empty()
		var hop := -absf(sin(host.elapsed * (12.0 if excited else 7.5) + float(pet.phase))) * (2.2 if excited else 1.1)
		var py := foot.y + hop
		host.draw_rect(Rect2(foot.x - 3.5, foot.y - 1.0, 7.0, 1.5), Color(0.10, 0.08, 0.05, 0.30 * alpha))
		var coat := _env_tint(host, SHIBA, alpha, warmth)
		var belly := _env_tint(host, SHIBA_CREAM, alpha, warmth)
		var collar := _env_tint(host, VERMILION_HI, alpha, warmth)
		var leg_sw := sin(host.elapsed * 12.0 + float(pet.phase))
		host.draw_rect(Rect2(foot.x - 2.5 + (0.6 if leg_sw > 0.0 else -0.6), py - 2.0, 1.2, 2.0), ink)
		host.draw_rect(Rect2(foot.x + 1.5 + (-0.6 if leg_sw > 0.0 else 0.6), py - 2.0, 1.2, 2.0), ink)
		# Body + cream underbelly + red neckerchief collar
		host.draw_rect(Rect2(foot.x - 3.5, py - 5.0, 7.0, 3.5), ink)
		host.draw_rect(Rect2(foot.x - 2.5, py - 4.5, 5.0, 2.2), coat)
		host.draw_rect(Rect2(foot.x - 2.0, py - 3.0, 4.0, 1.0), belly)
		host.draw_rect(Rect2(foot.x + dir * 1.5, py - 4.5, 1.2, 2.5), collar)
		# Perky Shiba head + cream cheeks + dark nose
		var hx := foot.x + dir * 3.0
		var hy := py - 7.0
		host.draw_rect(Rect2(hx - 1.5, hy, 3.5, 3.0), ink)
		host.draw_rect(Rect2(hx - 1.0, hy + 0.5, 2.5, 2.0), coat)
		host.draw_rect(Rect2(hx - 0.5, hy + 1.5, 2.0, 1.0), belly)
		host.draw_rect(Rect2(hx - 1.2, hy - 1.2, 1.0, 1.2), coat)
		host.draw_rect(Rect2(hx + 0.8, hy - 1.2, 1.0, 1.2), coat)
		host.draw_rect(Rect2(hx + dir * 1.2, hy + 1.2, 1.0, 1.0), ink)
		# Curled fluffy tail wagging joyfully!
		var wag := sin(host.elapsed * (16.0 if excited else 6.0) + float(pet.phase)) * 0.9
		var tx := foot.x - dir * 3.8
		host.draw_rect(Rect2(tx + wag * 0.4, py - 6.8, 2.0, 2.2), coat)
		host.draw_rect(Rect2(tx + wag * 0.4, py - 6.5, 1.2, 1.0), belly)
		# Festive pet adornments for Shiba Inu!
		match host.active_occasion():
			"christmas":
				# Mini reindeer antlers + golden jingle bell!
				var ant := _env_tint(host, Color("6e4526"), alpha, warmth)
				host.draw_rect(Rect2(hx - 1.6, hy - 3.2, 1.0, 2.2), ant)
				host.draw_rect(Rect2(hx + 1.0, hy - 3.2, 1.0, 2.2), ant)
				host.draw_rect(Rect2(hx - 2.4, hy - 2.8, 1.0, 1.0), ant)
				host.draw_rect(Rect2(hx + 1.8, hy - 2.8, 1.0, 1.0), ant)
				host.draw_rect(Rect2(foot.x + dir * 1.8, py - 3.2, 1.2, 1.2), _env_tint(host, GOLD, alpha, warmth))
			"halloween":
				host.draw_rect(Rect2(foot.x + dir * 1.4, py - 4.6, 1.8, 2.4), _env_tint(host, Color("eb7d26"), alpha, warmth))
				host.draw_rect(Rect2(hx - 0.6, hy - 2.2, 2.0, 1.4), _env_tint(host, Color("5b3482"), alpha, warmth))
			"summer_matsuri", "bonfire_feast":
				host.draw_rect(Rect2(hx - 1.4, hy - 0.5, 3.2, 1.0), _env_tint(host, VERMILION_HI, alpha, warmth))
				host.draw_rect(Rect2(hx - 0.4, hy - 0.5, 1.2, 1.0), _env_tint(host, SNOW_WHITE, alpha, warmth))
			"new_year", "new_years_eve":
				host.draw_rect(Rect2(foot.x + dir * 1.6, py - 4.2, 1.5, 1.5), _env_tint(host, GOLD, alpha, warmth))
			"hanami":
				host.draw_rect(Rect2(hx - 0.5, hy - 1.8, 2.0, 1.4), _env_tint(host, Color("f7b5c8"), alpha, warmth))
			"mid_autumn", "lantern_night":
				host.draw_rect(Rect2(foot.x + dir * 1.6, py - 3.6, 1.4, 1.4), Color(1.0, 0.88, 0.46, alpha))


static func _draw_resident(host: Control, res: Dictionary, is_night: bool, mode: String, phenom: String) -> void:
	var st := String(res.get("state", "work"))
	var alpha := float(res.get("alpha", 1.0))
	var pos := Vector2(res.get("pos", res.base_pos))
	var facing := int(res.facing)
	var phase := float(res.phase)
	var arch := String(res.get("archetype", "man"))
	var hover_r := float(res.get("hover_react", 0.0))
	var arr_glow := float(res.get("arrival_glow", 0.0))
	if arr_glow > 0.05 and alpha > 0.5:
		var pulse := 0.5 + 0.5 * sin(host.elapsed * 5.0 + phase)
		var ga := clampf(arr_glow / 5.5, 0.0, 1.0) * (0.22 + 0.16 * pulse)
		host.draw_circle(pos + Vector2(0.0, -4.0), 10.0 + pulse * 3.0, Color(0.98, 0.84, 0.44, ga))
	var stride := 0.0
	var arm_swing := 0.0
	var tool := ""
	var hunched := false
	var pose := "normal"
	var has_parasol := bool(res.get("uses_parasol", false)) and st != "hurry_home" and not is_night

	if st == "hurry_home":
		stride = sin(host.elapsed * 17.0 + phase)
		hunched = true
		tool = "lantern" if is_night else "none"
	elif st == "exit_to_work":
		stride = sin(host.elapsed * 10.0 + phase)
		tool = "lantern" if is_night else "none"
	elif st == "admire":
		facing = 1 if phenom == "rainbow" else facing
		if arch == "child":
			pose = "cheer_sky"
			pos.y -= absf(sin(host.elapsed * 7.5 + phase)) * 2.5
			arm_swing = sin(host.elapsed * 9.0 + phase)
		else:
			pose = "point_sky"
			arm_swing = 1.0
		tool = "lantern" if is_night else ("cane" if arch == "elder" else "none")
	elif st == "chase_fireflies":
		pos.x += sin(host.elapsed * 2.4 + phase) * 9.0
		pos.y -= absf(sin(host.elapsed * 8.0 + phase)) * 1.5
		facing = 1 if cos(host.elapsed * 2.4 + phase) >= 0.0 else -1
		stride = sin(host.elapsed * 13.0 + phase)
		pose = "cheer_sky"
		tool = "net" if host.is_summer_sun() else "none"
	elif st == "awe_blood_moon":
		pose = "point_sky"
		tool = "lantern" if is_night else "none"
	else:
		var action := String(res.action)
		match action:
			"hammer":
				arm_swing = sin(host.elapsed * 2.4 * TAU)
				tool = "hammer"
			"hammer_wood":
				arm_swing = sin(host.elapsed * 1.9 * TAU + phase)
				tool = "hammer"
			"sweep":
				if is_night:
					arm_swing = sin(host.elapsed * 2.4 + phase) * 0.5
					tool = "lantern"
				else:
					pos.x += sin(host.elapsed * 1.2 + phase) * 5.0
					stride = sin(host.elapsed * 5.0 + phase) * 0.5
					arm_swing = sin(host.elapsed * 4.5 + phase)
					tool = "broom"
			"draw_water":
				arm_swing = sin(host.elapsed * 2.2 + phase)
				tool = "bucket"
			"haul_loop":
				var t := 0.5 - 0.5 * cos(host.elapsed * 0.85 + phase)
				var p0: Vector2 = res.start_pos
				var p1: Vector2 = res.end_pos
				pos = p0.lerp(p1, t)
				facing = 1 if sin(host.elapsed * 0.85 + phase) >= 0.0 else -1
				stride = sin(host.elapsed * 10.0 + phase)
				tool = "ore"
			"inspect":
				pos.x += sin(host.elapsed * 0.7 + phase) * 6.0
				stride = sin(host.elapsed * 4.0 + phase) * 0.4
				tool = "lantern" if is_night else ("fan" if host.temperature >= 28.0 and not has_parasol else "scroll")
			"guard":
				tool = "lantern" if is_night else "spear"
			"sit_tea":
				pos.y -= 2.0
				arm_swing = sin(host.elapsed * 1.6 + phase) * 0.4
				tool = "fan" if host.temperature >= 27.0 else "cup"
			"story_tell":
				arm_swing = sin(host.elapsed * 2.6 + phase)
				tool = "fan" if not has_parasol else "cane"
			"story_listen":
				pos.y -= absf(sin(host.elapsed * 3.8 + phase)) * 1.0
				tool = String(res.get("child_prop", "dango")) if (host.is_summer_sun() or host.season == 0) else "none"
			"bow":
				arm_swing = maxf(0.0, sin(host.elapsed * 1.1 + phase))
				tool = "cane" if arch == "elder" else "ema"
			"chat_left", "chat_right":
				var offset_p := 2.2 if action == "chat_right" else 0.0
				arm_swing = sin(host.elapsed * 3.1 + phase + offset_p)
				tool = "fan" if (host.temperature >= 27.0 and not has_parasol) else "none"
			"stroll_grace":
				pos.x += sin(host.elapsed * 0.65 + phase) * 7.0
				stride = sin(host.elapsed * 4.2 + phase) * 0.45
				facing = 1 if cos(host.elapsed * 0.65 + phase) >= 0.0 else -1
				tool = "lantern" if is_night else ("fan" if (host.temperature >= 26.0 and not has_parasol) else "none")
			"elder_stroll":
				pos.x += sin(host.elapsed * 0.5 + phase) * 5.0
				stride = sin(host.elapsed * 3.2 + phase) * 0.35
				facing = 1 if cos(host.elapsed * 0.5 + phase) >= 0.0 else -1
				tool = "cane"
			"elder_watch":
				arm_swing = sin(host.elapsed * 1.8 + phase) * 0.3
				tool = "cane"
			"play_hop", "play_chase":
				var amp := 8.0 if action == "play_chase" else 5.5
				var spd := 2.0 if action == "play_chase" else 1.5
				pos.x += sin(host.elapsed * spd + phase) * amp
				pos.y -= absf(sin(host.elapsed * 6.8 + phase)) * 1.8
				facing = 1 if cos(host.elapsed * spd + phase) >= 0.0 else -1
				stride = sin(host.elapsed * 12.0 + phase)
				tool = String(res.get("child_prop", "pinwheel")) if host.is_summer_sun() else "none"
			"cheer_match":
				pos.y -= absf(sin(host.elapsed * 5.6 + phase)) * 1.5
				pose = "cheer_sky" if sin(host.elapsed * 2.2 + phase) > 0.3 else "normal"
				tool = String(res.get("child_prop", "pinwheel")) if host.is_summer_sun() else "none"
			"snow_play":
				pos.x += sin(host.elapsed * 1.8 + phase) * 4.0
				pos.y -= absf(sin(host.elapsed * 6.0 + phase)) * 1.5
				arm_swing = sin(host.elapsed * 4.5 + phase)
				tool = "snowball"
			"shovel_snow":
				arm_swing = sin(host.elapsed * 1.3 * TAU + phase)
				tool = "shovel"
			"spar_left":
				var lunge := maxf(0.0, sin(host.elapsed * 1.45 * TAU))
				pos.x += lunge * 4.0
				pos.y -= absf(sin(host.elapsed * 2.9 * TAU)) * 1.5
				arm_swing = sin(host.elapsed * 1.45 * TAU)
				tool = "bokken"
			"spar_right":
				var lunge := maxf(0.0, sin(host.elapsed * 1.45 * TAU + PI))
				pos.x -= lunge * 4.0
				pos.y -= absf(sin(host.elapsed * 2.9 * TAU + 1.0)) * 1.5
				arm_swing = sin(host.elapsed * 1.45 * TAU + PI)
				tool = "bokken"
			"drum":
				arm_swing = sin(host.elapsed * 3.2 * TAU + phase)
				tool = "bachi"

	# Subtle hover micro-response when cursor passes nearby
	if hover_r > 0.01 and pose == "normal" and st != "hurry_home":
		if arch == "child":
			pose = "wave_hi"
			pos.y -= absf(sin(host.elapsed * 10.0 + phase)) * 1.8
		else:
			pose = "nod_hi"

	var garment: String = host._effective_garment(String(res.get("garment", "happi")), arch, mode, false, int(res.get("style_seed", 0)))
	var hat := String(res.hat)
	if hat == "summer_hat" and not host.is_summer_sun():
		hat = "bun"
	var res_seed := int(absf(phase * 10.0))
	hat = host._occasion_hat_override(hat, arch, res_seed)
	if st != "hurry_home":
		tool = host._occasion_tool_override(tool, arch, is_night, res_seed, false, has_parasol)
	var foot := Vector2(roundf(pos.x), roundf(pos.y))
	_draw_villager(host,
		foot, facing, arch, host._seasonal_tunic(Color(res.tunic), arch), Color(res.accent), hat, garment,
		stride, tool, arm_swing, alpha,
		false, 0, has_parasol, int(res.get("parasol_style", 0)), hunched, pose
	)
	var res_nid := CampNpcs.role_to_npc_id(String(res.get("role", "")))
	_draw_npc_micro_ornament(host, res_nid, foot, arch, alpha)


static func _draw_commuter(host: Control, c: Dictionary, is_night: bool, mode: String, phase: String, phenom: String) -> void:
	var alpha := float(c.alpha)
	var st := String(c.state)
	var arch := String(c.get("archetype", "man"))
	var hurrying := st == "hurry_home"
	var walking := st in ["walk", "exit_door", "enter_door", "hurry_home", "chase_fireflies"]
	var stride_freq := 16.5 if hurrying else (13.5 if arch == "child" else (7.5 if arch == "elder" else 10.5))
	var stride := sin(host.elapsed * stride_freq + float(c.phase)) if walking else 0.0
	var hop := 0.0
	var hover_r := float(c.get("hover_react", 0.0))
	if arch == "child" and (walking or st == "admire" or hover_r > 0.01):
		hop = -absf(sin(host.elapsed * (9.5 if (st == "admire" or hover_r > 0.01) else 11.0) + float(c.phase))) * (2.0 if st == "admire" else 1.4)
	var foot := Vector2(roundf(float(c.x)), roundf(float(c.y) + hop))
	var facing := int(c.facing)
	var dir := 1.0 if facing >= 0 else -1.0
	var has_umbrella := bool(c.get("uses_umbrella", false)) and not hurrying
	var has_parasol := bool(c.get("uses_parasol", false)) and not hurrying and not has_umbrella and not is_night
	var role := String(c.get("commuter_role", "porter"))
	var hat := String(c.hat)
	if mode == "light_snow" and not has_umbrella and arch != "child":
		hat = "kasa"
	elif hat == "summer_hat" and not host.is_summer_sun():
		hat = "bun"

	var pose := "normal"
	if st == "admire":
		pose = "cheer_sky" if arch == "child" else "point_sky"
		if phenom == "rainbow":
			facing = 1
			dir = 1.0
	elif st == "chase_fireflies":
		pose = "cheer_sky"
	elif st == "awe_blood_moon":
		pose = "point_sky"
	elif hover_r > 0.01 and not hurrying:
		pose = "wave_hi" if arch == "child" else "nod_hi"

	var tool := String(c.cargo)
	var arm_swing := 0.0
	if hurrying:
		tool = "lantern" if is_night else ("cane" if arch == "elder" else "none")
	elif is_night:
		tool = "lantern"
	elif mode == "fog" and (host.weather_id == 13 or phase == "dawn" or phase == "dusk" or host.daylight.x >= 0.25):
		tool = "lantern"
	elif phase == "dusk" and bool(c.get("dusk_lighter", false)) and not has_umbrella:
		tool = "light_pole"
	elif st == "pause" and host.temperature >= 28.0 and not has_parasol and arch != "child":
		tool = "fan"
		arm_swing = sin(host.elapsed * 7.0 + float(c.phase))
	elif arch == "elder":
		tool = "cane"
	elif arch == "child":
		if mode == "light_snow":
			tool = "snowball"
		elif host.is_summer_sun():
			tool = String(c.get("child_prop", "pinwheel"))
		else:
			tool = "none"
	elif not has_umbrella and not has_parasol:
		if role == "cart_wood" or role == "cart_ore":
			tool = role
		elif role == "pole_water" or role == "pole_baskets":
			tool = role

	var c_seed := int(c.get("idx", 0)) + 7
	hat = host._occasion_hat_override(hat, arch, c_seed)
	if not hurrying:
		tool = host._occasion_tool_override(tool, arch, is_night, c_seed, has_umbrella, has_parasol)

	var garment: String = host._effective_garment(String(c.get("garment", "happi")), arch, mode, has_umbrella, int(c.get("idx", 0)))
	var pair_on: bool = host._commuter_pair_active(c, mode, phase)
	var pair_kind := String(c.get("pair_kind", "")) if pair_on else ""

	# Companion Scene A: Mother & Child hand-in-hand (drawn smoothly together!)
	if pair_kind == "mother_child":
		var child_hop := -absf(sin(host.elapsed * 10.5 + float(c.phase) + 1.0)) * (1.8 if st == "admire" else 1.1)
		var child_foot := Vector2(roundf(foot.x - dir * 5.0), roundf(foot.y + 0.5 + child_hop))
		var child_garment: String = host._effective_garment("festival_vest", "child", mode, false, 77)
		var child_tool := "pinwheel" if host.is_summer_sun() else "dango"
		var child_pose := "cheer_sky" if st == "admire" else ("wave_hi" if hover_r > 0.01 else "normal")
		# Draw little child first, then linked hand pixel, then mother + shared parasol shading both!
		_draw_villager(host,
			child_foot, facing, "child", host._seasonal_tunic(SKY_TUNIC, "child"), GOLD, "twin_bun", child_garment,
			stride * 1.1, child_tool, 0.0, alpha,
			false, 0, false, 0, false, child_pose
		)
		host.draw_rect(Rect2(roundf((foot.x + child_foot.x) * 0.5) - 0.5, foot.y - 4.5, 2.0, 1.0), _env_tint(host, SKIN, alpha, _lamp_warmth_at(host, foot)))
		_draw_villager(host,
			foot, facing, arch, host._seasonal_tunic(Color(c.tunic), arch), Color(c.accent), hat, garment,
			stride, tool, arm_swing, alpha,
			false, 0, has_parasol, int(c.get("parasol_style", 0)),
			hurrying or (absf(host.wind) >= 0.45 and host.wind * dir < 0.0), pose, true
		)
		return

	# Companion Scene B: Couple sharing a wide vermilion oil-paper umbrella in light rain!
	if pair_kind == "shared_umbrella":
		var partner_foot := Vector2(roundf(foot.x - dir * 4.5), roundf(foot.y - 0.5))
		var partner_garment: String = host._effective_garment("haori", "man", mode, true, 55)
		# Draw partner closely beside her, then woman holding the wide shared umbrella spanning both!
		_draw_villager(host,
			partner_foot, facing, "man", host._seasonal_tunic(INDIGO, "man"), GOLD, "chonmage", partner_garment,
			stride, "none", 0.0, alpha,
			false, 0, false, 0, false, pose
		)
		_draw_villager(host,
			foot, facing, arch, host._seasonal_tunic(Color(c.tunic), arch), Color(c.accent), hat, garment,
			stride, "none", arm_swing, alpha,
			true, 0, false, 0, false, pose, true
		)
		return

	_draw_villager(host,
		foot, facing, arch, host._seasonal_tunic(Color(c.tunic), arch), Color(c.accent), hat, garment,
		stride, tool, arm_swing, alpha,
		has_umbrella, int(c.get("umbrella_style", 0)),
		has_parasol, int(c.get("parasol_style", 0)),
		hurrying or (absf(host.wind) >= 0.45 and host.wind * dir < 0.0), pose
	)


static func _draw_watchman(host: Control, mode: String) -> void:
	var alpha := float(host.watchman.alpha)
	var st := String(host.watchman.state)
	var walking := st == "patrol" or st == "hurry_home"
	var stride := sin(host.elapsed * (16.0 if st == "hurry_home" else 8.0)) if walking else 0.0
	var foot := Vector2(roundf(float(host.watchman.x)), roundf(float(host.watchman.y)))
	var clap := sin(float(host.watchman.clap_phase)) if st in ["clap_pause", "awe_blood_moon"] else 0.0
	var pose := "point_sky" if st in ["admire", "awe_blood_moon"] else "normal"
	var garment: String = host._effective_garment("ronin_cloak", "man", mode, false, 99)
	_draw_villager(host,
		foot, int(host.watchman.facing), "man", CHARCOAL, GOLD, "kasa", garment, stride, "watch_lantern",
		clap, alpha, false, 0, false, 0, st == "hurry_home", pose
	)
	_draw_npc_micro_ornament(host, "watchman_tetsuzo", foot, "man", alpha)


static func _draw_npc_micro_ornament(host: Control, nid: String, foot: Vector2, arch: String, alpha: float) -> void:
	if nid.is_empty() or alpha < 0.5:
		return
	var is_bday: bool = host.birthday_npc_ids.has(nid)
	var is_story: bool = host.story_npc_ids.has(nid)
	var is_spouse: bool = (not String(host.spouse_npc_id).is_empty()) and String(host.spouse_npc_id) == nid
	if not is_bday and not is_story and not is_spouse:
		return
	var bob := sin(host.elapsed * 3.0 + foot.x * 0.07) * 0.55
	var center := Vector2(roundf(foot.x), roundf(foot.y - (13.0 if arch == "child" else 16.5) + bob))
	if is_bday:
		host.draw_circle(center, 3.0, Color(0.96, 0.66, 0.75, 0.28 * alpha))
		host.draw_rect(Rect2(center.x - 1.5, center.y - 0.5, 3.0, 1.0), Color(0.96, 0.68, 0.78, 0.95 * alpha))
		host.draw_rect(Rect2(center.x - 0.5, center.y - 1.5, 1.0, 3.0), Color(0.96, 0.68, 0.78, 0.95 * alpha))
		host.draw_rect(Rect2(center.x - 0.5, center.y - 0.5, 1.0, 1.0), Color(0.98, 0.86, 0.44, alpha))
	elif is_story:
		host.draw_circle(center, 2.8, Color(0.95, 0.80, 0.42, 0.26 * alpha))
		host.draw_rect(Rect2(center.x - 1.5, center.y - 0.5, 3.0, 1.0), Color(0.96, 0.82, 0.45, 0.95 * alpha))
		host.draw_rect(Rect2(center.x - 0.5, center.y - 1.5, 1.0, 3.0), Color(0.96, 0.82, 0.45, 0.95 * alpha))
	elif is_spouse:
		host.draw_circle(center, 2.6, Color(0.78, 0.24, 0.20, 0.24 * alpha))
		host.draw_rect(Rect2(center.x - 1.0, center.y - 1.0, 2.0, 2.0), Color(0.80, 0.24, 0.20, 0.92 * alpha))
		host.draw_rect(Rect2(center.x - 0.5, center.y - 0.5, 1.0, 1.0), Color(0.96, 0.84, 0.50, 0.95 * alpha))


static func _draw_villager(host: Control,
	foot: Vector2,
	facing: int,
	archetype: String,
	tunic: Color,
	accent: Color,
	hat: String,
	garment: String,
	stride: float,
	tool: String,
	arm_swing: float,
	alpha: float,
	has_umbrella := false,
	umbrella_style := 0,
	has_parasol := false,
	parasol_style := 0,
	hunched := false,
	pose := "normal",
	wide_canopy := false
) -> void:
	var dir := 1.0 if facing >= 0 else -1.0
	var is_child := archetype == "child"
	var is_woman := archetype == "woman"
	var is_elder := archetype == "elder"
	var bob := -1.0 if absf(stride) > 0.55 else 0.0
	var bow_drop := 1.0 if ((tool == "ema" and arm_swing > 0.5) or hunched or is_elder or pose == "nod_hi") else 0.0
	var self_lantern := 0.55 if tool in ["lantern", "watch_lantern", "pumpkin_bucket", "rabbit_lantern", "sparkler", "sky_lantern_hold"] else 0.0
	var warmth := maxf(_lamp_warmth_at(host, foot), self_lantern)
	var ink := Color(INK.r, INK.g, INK.b, alpha)
	var body_c := _env_tint(host, tunic, alpha, warmth)
	var acc_c := _env_tint(host, accent, alpha, warmth)
	var skin_c := _env_tint(host, SKIN_WARM if is_child else SKIN, alpha, warmth)
	var silver_c := _env_tint(host, SILVER_HAIR, alpha, warmth)
	var white_c := _env_tint(host, WHITE, alpha, warmth)

	# Ground contact shadow (+ warm lantern ground spill at night)
	if tool in ["lantern", "watch_lantern", "pumpkin_bucket", "rabbit_lantern", "sparkler", "sky_lantern_hold"] and host.daylight.x >= 0.30:
		var pool_a := smoothstep(0.30, 0.75, host.daylight.x) * alpha
		var pc := Vector2(foot.x + dir * 3.0, foot.y)
		for ring in [Vector3(13.0, 3.0, 0.10), Vector3(8.5, 2.0, 0.16), Vector3(4.5, 1.3, 0.22)]:
			var pts := PackedVector2Array()
			for st_i in 12:
				var ang := TAU * float(st_i) / 12.0
				pts.append(pc + Vector2(cos(ang) * ring.x, sin(ang) * ring.y))
			host.draw_colored_polygon(pts, Color(1.0, 0.80, 0.36, ring.z * pool_a))
	var shadow_w := 4.5 if is_child else 6.0
	host.draw_rect(Rect2(foot.x - shadow_w * 0.5, foot.y - 1.0, shadow_w, 2.0), Color(0.10, 0.08, 0.05, 0.34 * alpha))

	# Handcart in front of porter
	if tool == "cart_wood" or tool == "cart_ore":
		var cx := foot.x + dir * 8.0
		var cy := foot.y
		var wheel_bob := -0.5 if absf(stride) > 0.5 else 0.0
		host.draw_rect(Rect2(cx - 5.0, cy - 1.0, 10.0, 2.0), Color(0.10, 0.08, 0.05, 0.30 * alpha))
		host.draw_rect(Rect2(minf(foot.x + dir * 2.0, cx - dir * 4.0), cy - 5.5 + wheel_bob, 5.0, 1.0), _env_tint(host, BROWN_HI, alpha, warmth))
		host.draw_rect(Rect2(cx - 5.0, cy - 7.0 + wheel_bob, 10.0, 4.0), ink)
		host.draw_rect(Rect2(cx - 4.0, cy - 6.0 + wheel_bob, 8.0, 2.0), _env_tint(host, BROWN, alpha, warmth))
		if tool == "cart_wood":
			host.draw_rect(Rect2(cx - 4.0, cy - 9.0 + wheel_bob, 8.0, 2.0), ink)
			host.draw_rect(Rect2(cx - 3.0, cy - 8.5 + wheel_bob, 6.0, 1.5), _env_tint(host, OCHRE, alpha, warmth))
		else:
			host.draw_rect(Rect2(cx - 4.0, cy - 9.0 + wheel_bob, 8.0, 2.0), ink)
			host.draw_rect(Rect2(cx - 3.0, cy - 8.5 + wheel_bob, 6.0, 1.5), _env_tint(host, IRON, alpha, warmth))
		host.draw_rect(Rect2(cx - 4.0, cy - 3.0, 3.0, 3.0), ink)
		host.draw_rect(Rect2(cx - 3.0, cy - 2.0, 1.0, 1.0), _env_tint(host, BROWN_HI, alpha, warmth))
		host.draw_rect(Rect2(cx + 1.0, cy - 3.0, 3.0, 3.0), ink)
		host.draw_rect(Rect2(cx + 2.0, cy - 2.0, 1.0, 1.0), _env_tint(host, BROWN_HI, alpha, warmth))

	# Legs & Multi-Style Japanese Garments
	var leg_l := -1.0 if stride > 0.3 else 0.0
	var leg_r := 1.0 if stride < -0.3 else 0.0
	var by := 0.0
	var hy := 0.0
	if is_child:
		host.draw_rect(Rect2(foot.x - 1.5 + leg_l, foot.y - 2.0, 1.5, 2.0), ink)
		host.draw_rect(Rect2(foot.x + 0.5 + leg_r, foot.y - 2.0, 1.5, 2.0), ink)
		by = foot.y - 6.0 + bob
		if garment == "winter_coat":
			# Cozy wider padded winter coat with cream plush collar
			host.draw_rect(Rect2(foot.x - 3.0, by, 6.0, 4.5), ink)
			host.draw_rect(Rect2(foot.x - 2.0, by + 1.0, 4.0, 2.8), body_c)
			host.draw_rect(Rect2(foot.x - 2.0, by + 0.8, 4.0, 1.0), white_c)
		elif garment == "jinbei":
			# Breezy summer two-piece jinbei
			host.draw_rect(Rect2(foot.x - 2.5, by, 5.0, 4.2), ink)
			host.draw_rect(Rect2(foot.x - 1.5, by + 0.8, 3.0, 2.6), body_c)
			host.draw_rect(Rect2(foot.x - 0.5, by + 1.0, 1.0, 1.8), white_c)
		else:
			# Festival sleeveless vest over crisp white sleeves
			host.draw_rect(Rect2(foot.x - 2.5, by, 5.0, 4.5), ink)
			host.draw_rect(Rect2(foot.x - 2.0, by + 1.0, 4.0, 2.0), white_c)
			host.draw_rect(Rect2(foot.x - 1.2, by + 0.8, 2.4, 2.8), body_c)
			host.draw_rect(Rect2(foot.x - 1.5, by + 2.6, 3.0, 1.0), acc_c)
		hy = by - 3.5
		host.draw_rect(Rect2(foot.x - 2.0, hy, 4.0, 4.0), ink)
		host.draw_rect(Rect2(foot.x - 1.0, hy + 1.0, 2.0, 2.0), skin_c)
		host.draw_rect(Rect2(foot.x + (0.5 if dir > 0 else -1.0), hy + (1.0 if pose in ["point_sky", "cheer_sky"] else 1.5), 1.0, 1.0), ink)
	elif is_woman:
		host.draw_rect(Rect2(foot.x - 1.5 + leg_l * 0.6, foot.y - 2.0, 1.5, 2.0), ink)
		host.draw_rect(Rect2(foot.x + leg_r * 0.6, foot.y - 2.0, 1.5, 2.0), ink)
		by = foot.y - 8.5 + bob + (1.0 if hunched else 0.0)
		if garment == "miko":
			# Crisp white chihaya top + flowing vermilion hakama skirt
			host.draw_rect(Rect2(foot.x - 2.5, by, 5.0, 3.5), ink)
			host.draw_rect(Rect2(foot.x - 3.2, by + 3.0, 6.4, 3.8), ink)
			host.draw_rect(Rect2(foot.x - 1.8, by + 0.8, 3.6, 2.4), white_c)
			host.draw_rect(Rect2(foot.x - 2.4, by + 3.0, 4.8, 2.8), _env_tint(host, VERMILION, alpha, warmth))
			host.draw_rect(Rect2(foot.x - 2.0, by + 2.8, 4.0, 0.9), _env_tint(host, VERMILION_HI, alpha, warmth))
		elif garment == "furisode":
			# Graceful long hanging sleeves + festive obi bow on back
			host.draw_rect(Rect2(foot.x - 3.5, by + 1.0, 7.0, 4.0), ink)
			host.draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.6), ink)
			host.draw_rect(Rect2(foot.x - 2.5, by + 1.2, 5.0, 3.0), body_c)
			host.draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.6), body_c)
			host.draw_rect(Rect2(foot.x - 2.2, by + 2.8, 4.4, 1.2), acc_c)
			# Prominent raised obi bow on back
			host.draw_rect(Rect2(foot.x - dir * 3.0, by + 2.2, 1.8, 2.0), acc_c)
		elif garment == "kappogi":
			# Protective white cooking/inn apron over kimono
			host.draw_rect(Rect2(foot.x - 2.5, by, 5.0, 3.5), ink)
			host.draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.5), ink)
			host.draw_rect(Rect2(foot.x - 1.5, by + 1.0, 3.0, 2.5), body_c)
			host.draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.5), body_c)
			host.draw_rect(Rect2(foot.x - 1.5, by + 1.2, 3.0, 3.4), white_c)
		elif garment == "shawl":
			# Kimono draped with warm woven autumn/winter shawl
			host.draw_rect(Rect2(foot.x - 3.0, by, 6.0, 3.5), ink)
			host.draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.5), ink)
			host.draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.6), body_c)
			host.draw_rect(Rect2(foot.x - 2.4, by + 0.8, 4.8, 2.2), acc_c)
			host.draw_rect(Rect2(foot.x - 1.8, by + 3.0, 3.6, 1.0), white_c)
		else:
			# Kosode floral/patterned kimono with contrasting hem dots & obi
			host.draw_rect(Rect2(foot.x - 2.5, by, 5.0, 3.5), ink)
			host.draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.5), ink)
			host.draw_rect(Rect2(foot.x - 1.5, by + 1.0, 3.0, 2.5), body_c)
			host.draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.5), body_c)
			host.draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 1.0), acc_c)
			host.draw_rect(Rect2(foot.x - 1.5, by + 4.5, 1.0, 1.0), acc_c)
			host.draw_rect(Rect2(foot.x + 0.8, by + 4.5, 1.0, 1.0), acc_c)
		hy = by - 4.0
		host.draw_rect(Rect2(foot.x - 2.0, hy, 4.5, 4.5), ink)
		host.draw_rect(Rect2(foot.x - 1.0, hy + 1.0, 2.5, 2.5), skin_c)
		host.draw_rect(Rect2(foot.x + dir * 0.5, hy + (1.0 if pose == "point_sky" else 2.0), 1.0, 1.0), ink)
	else:
		# Man or Elder
		var lean := dir * 0.6 if is_elder else 0.0
		host.draw_rect(Rect2(foot.x - 2.0 + leg_l, foot.y - 3.0, 2.0, 3.0), ink)
		host.draw_rect(Rect2(foot.x + leg_r, foot.y - 3.0, 2.0, 3.0), ink)
		by = foot.y - 9.0 + bob + bow_drop
		if garment == "mino":
			# Rain/snow golden woven straw raincoat (蓑衣)
			var straw_c := _env_tint(host, STRAW, alpha, warmth)
			var straw_h := _env_tint(host, STRAW_HI, alpha, warmth)
			host.draw_rect(Rect2(foot.x - 3.5 + lean, by, 7.0, 6.5), ink)
			host.draw_rect(Rect2(foot.x - 2.8 + lean, by + 0.8, 5.6, 5.0), straw_c)
			host.draw_rect(Rect2(foot.x - 2.0 + lean, by + 1.2, 1.0, 4.0), straw_h)
			host.draw_rect(Rect2(foot.x + 0.8 + lean, by + 1.2, 1.0, 4.0), straw_h)
		elif garment == "hakama":
			# Upper gi + wider flared pleated hakama trousers
			host.draw_rect(Rect2(foot.x - 2.8 + lean, by, 5.6, 3.2), ink)
			host.draw_rect(Rect2(foot.x - 3.4 + lean, by + 2.8, 6.8, 4.2), ink)
			host.draw_rect(Rect2(foot.x - 1.8 + lean, by + 0.8, 3.6, 2.2), body_c)
			host.draw_rect(Rect2(foot.x - 2.4 + lean, by + 3.0, 4.8, 3.2), acc_c)
		elif garment == "ronin_cloak":
			# Traveler mantle draped across shoulders
			host.draw_rect(Rect2(foot.x - 3.5 + lean, by, 7.0, 6.2), ink)
			host.draw_rect(Rect2(foot.x - 2.5 + lean, by + 0.8, 5.0, 4.5), body_c)
			host.draw_rect(Rect2(foot.x - 2.8 + lean, by + 0.8, 5.6, 2.2), body_c.darkened(0.20))
			host.draw_rect(Rect2(foot.x - 0.5 + lean, by + 2.0, 1.2, 1.0), acc_c)
		elif garment == "apron":
			# Artisan coat + sturdy waist-to-knee craftsperson apron
			host.draw_rect(Rect2(foot.x - 3.0 + lean, by, 6.0, 6.0), ink)
			host.draw_rect(Rect2(foot.x - 2.0 + lean, by + 1.0, 4.0, 4.0), body_c)
			host.draw_rect(Rect2(foot.x - 1.5 + lean, by + 2.2, 3.0, 3.5), acc_c)
		elif garment == "haori" or garment == "haori_elder":
			# Layered open-front outer haori showing light inner kosode
			host.draw_rect(Rect2(foot.x - 3.2 + lean, by, 6.4, 6.0), ink)
			host.draw_rect(Rect2(foot.x - 2.2 + lean, by + 1.0, 4.4, 4.2), body_c)
			host.draw_rect(Rect2(foot.x - 0.8 + lean, by + 1.0, 1.6, 4.2), white_c)
			host.draw_rect(Rect2(foot.x - 1.2 + lean, by + 2.8, 2.4, 0.9), acc_c)
		elif garment == "monk_robe":
			# Flowing surplice robe with diagonal kesa stole
			host.draw_rect(Rect2(foot.x - 3.0 + lean, by, 6.0, 6.4), ink)
			host.draw_rect(Rect2(foot.x - 2.0 + lean, by + 0.8, 4.0, 4.8), body_c)
			host.draw_rect(Rect2(foot.x - 1.8 + lean, by + 1.2, 1.5, 1.5), acc_c)
			host.draw_rect(Rect2(foot.x - 0.2 + lean, by + 2.6, 1.8, 1.5), acc_c)
		elif garment == "hanten":
			# Cozy quilted padded coat with plush lapel
			host.draw_rect(Rect2(foot.x - 3.3 + lean, by, 6.6, 6.0), ink)
			host.draw_rect(Rect2(foot.x - 2.3 + lean, by + 0.9, 4.6, 4.2), body_c)
			host.draw_rect(Rect2(foot.x - 1.2 + lean, by + 0.9, 2.4, 1.4), acc_c)
		else:
			# Happi festival/artisan short coat with bold collar lapel & waist sash
			host.draw_rect(Rect2(foot.x - 3.0 + lean, by, 6.0, 6.0), ink)
			host.draw_rect(Rect2(foot.x - 2.0 + lean, by + 1.0, 4.0, 4.0), body_c)
			host.draw_rect(Rect2(foot.x - 2.0 + lean, by + 3.0, 4.0, 1.0), acc_c)
			host.draw_rect(Rect2(foot.x - 0.6 + lean, by + 1.0, 1.2, 2.0), acc_c)
		hy = by - 4.0
		host.draw_rect(Rect2(foot.x - 2.5 + lean, hy, 5.0, 5.0), ink)
		host.draw_rect(Rect2(foot.x - 1.5 + lean, hy + 1.0, 3.0, 3.0), skin_c)
		host.draw_rect(Rect2(foot.x + dir * 0.5 + lean, hy + (1.0 if pose == "point_sky" else 2.0), 1.0, 1.0), ink)
		if is_elder:
			host.draw_rect(Rect2(foot.x - 1.5 + lean, hy, 3.0, 1.0), silver_c)

	# Cozy winter scarf (冬日围巾) when chilly or winter
	if host._wears_winter_scarf(archetype, garment):
		var scarf_col := _env_tint(host, VERMILION_HI if (is_child or is_woman) else GOLD, alpha, warmth)
		var sw := 3.6 if is_child else 4.6
		host.draw_rect(Rect2(foot.x - sw * 0.5, by + 0.2, sw, 1.2), scarf_col)
		host.draw_rect(Rect2(foot.x - dir * (sw * 0.35), by + 1.2, 1.2, 1.8), scarf_col)

	# Raised arms for sky cheering, pointing, or friendly hover wave!
	if pose == "cheer_sky":
		var wave := -1.0 if sin(host.elapsed * 12.0 + foot.x) > 0.0 else 0.0
		host.draw_rect(Rect2(foot.x - 3.0, by - 1.5 + wave, 1.5, 2.5), skin_c)
		host.draw_rect(Rect2(foot.x + 2.0, by - 1.5 - wave, 1.5, 2.5), skin_c)
	elif pose == "wave_hi":
		var wave := -1.2 if sin(host.elapsed * 14.0 + foot.x) > 0.0 else 0.0
		host.draw_rect(Rect2(foot.x + dir * 2.2, by - 1.5 + wave, 1.5, 2.5), skin_c)
	elif pose == "point_sky":
		host.draw_rect(Rect2(foot.x + dir * 2.5, by - 1.5, 2.0, 1.5), skin_c)

	# Demographic headwear & hairstyles
	match hat:
		"kasa":
			var kasa_c := _env_tint(host, STRAW, alpha, warmth)
			host.draw_rect(Rect2(foot.x - 4.0, hy, 8.0, 2.0), ink)
			host.draw_rect(Rect2(foot.x - 3.0, hy - 1.0, 6.0, 2.0), kasa_c)
			host.draw_rect(Rect2(foot.x - 1.0, hy - 2.0, 2.0, 1.0), kasa_c)
			if host.snow_rate > 0.08 or host.weather_id == 4:
				host.draw_rect(Rect2(foot.x - 2.0, hy - 1.0, 4.0, 1.0), _env_tint(host, SNOW_WHITE, alpha, warmth))
		"summer_hat":
			var sh_c := _env_tint(host, STRAW_HI, alpha, warmth)
			host.draw_rect(Rect2(foot.x - 4.0, hy + 0.2, 8.0, 1.5), ink)
			host.draw_rect(Rect2(foot.x - 3.5, hy - 0.8, 7.0, 1.6), sh_c)
			host.draw_rect(Rect2(foot.x - 2.0, hy - 1.5, 4.0, 1.2), sh_c)
			host.draw_rect(Rect2(foot.x - 2.0, hy - 0.5, 4.0, 0.8), _env_tint(host, CORAL, alpha, warmth))
		"headband":
			host.draw_rect(Rect2(foot.x - 2.0, hy + 1.0, 4.0, 1.0), white_c)
		"headband_red":
			host.draw_rect(Rect2(foot.x - 2.0, hy + 1.0, 4.0, 1.0), _env_tint(host, VERMILION_HI, alpha, warmth))
		"chonmage":
			host.draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.0, 1.5), ink)
		"bun":
			host.draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 2.0), ink)
		"hairpin":
			host.draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 2.0), ink)
			host.draw_rect(Rect2(foot.x - dir * 1.5, hy - 1.0, 1.5, 1.0), _env_tint(host, GOLD, alpha, warmth))
			host.draw_rect(Rect2(foot.x + dir * 1.0, hy - 1.5, 1.5, 1.5), _env_tint(host, VERMILION_HI, alpha, warmth))
		"jade_pin":
			host.draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 2.0), ink)
			host.draw_rect(Rect2(foot.x - dir * 1.5, hy - 1.2, 1.8, 1.0), _env_tint(host, CELADON, alpha, warmth))
			host.draw_rect(Rect2(foot.x + dir * 1.0, hy - 1.5, 1.4, 1.4), _env_tint(host, GOLD, alpha, warmth))
		"ribbon":
			host.draw_rect(Rect2(foot.x - 1.5, hy - 1.0, 3.0, 1.5), ink)
			host.draw_rect(Rect2(foot.x - dir * 2.0, hy, 1.5, 2.0), _env_tint(host, VERMILION_HI, alpha, warmth))
		"elder_beard":
			host.draw_rect(Rect2(foot.x + dir * 0.5, hy + 3.0, 2.0, 2.0), silver_c)
			host.draw_rect(Rect2(foot.x - 1.5, hy - 1.0, 3.0, 1.5), silver_c)
		"elder_bun":
			host.draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 1.5), silver_c)
		"twin_bun":
			host.draw_rect(Rect2(foot.x - 2.5, hy - 1.0, 1.5, 1.5), ink)
			host.draw_rect(Rect2(foot.x + 1.0, hy - 1.0, 1.5, 1.5), ink)
			host.draw_rect(Rect2(foot.x - 2.5, hy, 1.0, 1.0), _env_tint(host, VERMILION_HI, alpha, warmth))
			host.draw_rect(Rect2(foot.x + 1.5, hy, 1.0, 1.0), _env_tint(host, VERMILION_HI, alpha, warmth))
		"child_bob":
			host.draw_rect(Rect2(foot.x - 2.0, hy, 4.0, 1.5), ink)
		"santa_hat":
			# Festive crimson Santa cap with snowy fur cuff & drooping pom-pom!
			host.draw_rect(Rect2(foot.x - 2.5, hy - 0.5, 5.0, 1.5), _env_tint(host, SNOW_WHITE, alpha, warmth))
			host.draw_rect(Rect2(foot.x - 2.0, hy - 2.5, 4.0, 2.0), _env_tint(host, Color("cc3329"), alpha, warmth))
			host.draw_rect(Rect2(foot.x - 1.0, hy - 3.5, 2.5, 1.5), _env_tint(host, Color("de4638"), alpha, warmth))
			host.draw_rect(Rect2(foot.x - dir * 2.5, hy - 2.5, 1.5, 1.5), _env_tint(host, SNOW_WHITE, alpha, warmth))
		"witch_hat":
			# Tall pointy Halloween plum-black witch hat with glowing amber buckle band
			host.draw_rect(Rect2(foot.x - 4.0, hy, 8.0, 1.5), ink)
			host.draw_rect(Rect2(foot.x - 2.5, hy - 2.0, 5.0, 2.0), _env_tint(host, Color("3a264d"), alpha, warmth))
			host.draw_rect(Rect2(foot.x - 2.0, hy - 1.0, 4.0, 1.0), _env_tint(host, Color("eb8826"), alpha, warmth))
			host.draw_rect(Rect2(foot.x - 1.0, hy - 4.0, 2.5, 2.0), _env_tint(host, Color("4e3366"), alpha, warmth))
		"fox_mask":
			# Traditional Japanese white-and-vermilion festival fox mask (狐面) perched on head!
			host.draw_rect(Rect2(foot.x - 2.0, hy - 2.0, 4.0, 2.5), white_c)
			host.draw_rect(Rect2(foot.x - 2.0, hy - 3.0, 1.5, 1.5), _env_tint(host, VERMILION_HI, alpha, warmth))
			host.draw_rect(Rect2(foot.x + 0.5, hy - 3.0, 1.5, 1.5), _env_tint(host, VERMILION_HI, alpha, warmth))
			host.draw_rect(Rect2(foot.x - 1.0, hy - 1.0, 2.0, 1.0), _env_tint(host, VERMILION, alpha, warmth))
		"sakura_wreath":
			# Delicate Hanami cherry-blossom crown
			host.draw_rect(Rect2(foot.x - 2.5, hy - 1.0, 5.0, 1.5), _env_tint(host, Color("f5b6c4"), alpha, warmth))
			host.draw_rect(Rect2(foot.x - 1.5, hy - 1.5, 1.5, 1.0), _env_tint(host, Color("fff0f3"), alpha, warmth))
			host.draw_rect(Rect2(foot.x + 0.5, hy - 1.5, 1.5, 1.0), _env_tint(host, Color("e07b96"), alpha, warmth))
		"gold_ribbon":
			# New Year / Lantern Night auspicious gold-crimson mizuhiki hair tie
			host.draw_rect(Rect2(foot.x - 2.0, hy - 1.0, 4.0, 1.2), _env_tint(host, VERMILION_HI, alpha, warmth))
			host.draw_rect(Rect2(foot.x - 1.0, hy - 1.8, 2.0, 1.4), _env_tint(host, GOLD, alpha, warmth))
		"star_hairpin":
			# Tanabata glowing cyan-gold star hairpin
			host.draw_rect(Rect2(foot.x - 2.0, hy - 1.0, 4.0, 1.2), _env_tint(host, Color("5ea6d9"), alpha, warmth))
			host.draw_rect(Rect2(foot.x + dir * 1.0, hy - 2.2, 1.8, 1.8), Color(1.0, 0.92, 0.52, alpha))
		"rabbit_ears":
			# Mid-Autumn playful jade-rabbit headband ears
			host.draw_rect(Rect2(foot.x - 2.0, hy - 3.5, 1.2, 3.0), white_c)
			host.draw_rect(Rect2(foot.x + 0.8, hy - 3.5, 1.2, 3.0), white_c)
			host.draw_rect(Rect2(foot.x - 1.8, hy - 2.5, 0.8, 1.5), _env_tint(host, Color("f5b6c4"), alpha, warmth))
			host.draw_rect(Rect2(foot.x + 1.0, hy - 2.5, 0.8, 1.5), _env_tint(host, Color("f5b6c4"), alpha, warmth))
		"osmanthus_pin":
			# Golden sweet-osmanthus floral crown pin
			host.draw_rect(Rect2(foot.x - 2.0, hy - 1.0, 4.0, 1.2), _env_tint(host, Color("e8b94c"), alpha, warmth))
			host.draw_rect(Rect2(foot.x + dir * 0.8, hy - 1.8, 1.5, 1.2), Color(1.0, 0.88, 0.44, alpha))
		"merchant_scarf":
			# Caravan market colorful wrapped headscarf
			host.draw_rect(Rect2(foot.x - 2.5, hy - 1.2, 5.0, 2.0), _env_tint(host, Color("3c6e8f"), alpha, warmth))
			host.draw_rect(Rect2(foot.x - 1.5, hy - 1.6, 3.0, 1.0), _env_tint(host, GOLD, alpha, warmth))
		"astro_cap":
			# Deep-indigo stargazer cap with silver crescent dot
			host.draw_rect(Rect2(foot.x - 2.5, hy - 1.5, 5.0, 2.0), _env_tint(host, Color("263d66"), alpha, warmth))
			host.draw_rect(Rect2(foot.x - 0.5, hy - 1.2, 1.4, 1.2), Color(0.88, 0.96, 1.0, alpha))

	# Held tools, props, toys & glowing lanterns
	var hx := foot.x + dir * (2.5 if is_child else 3.0)
	var hand_y := by + (1.5 if is_child else 2.0)
	match tool:
		"cane":
			var cx := foot.x + dir * 3.5
			host.draw_rect(Rect2(cx, hand_y, 1.0, foot.y - hand_y), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(cx - dir * 0.5, hand_y - 0.5, 2.0, 1.0), _env_tint(host, BROWN, alpha, warmth))
		"fan":
			var flutter := sin(host.elapsed * 8.0 + foot.x) * 1.0
			host.draw_rect(Rect2(hx - 1.0, hand_y - 1.5 + flutter * 0.5, 3.0, 2.5), white_c)
			host.draw_rect(Rect2(hx - 0.5, hand_y - 1.0 + flutter * 0.5, 2.0, 1.0), _env_tint(host, VERMILION_HI, alpha, warmth))
		"pinwheel":
			var px := foot.x + dir * 3.0
			var py := by - 2.0
			host.draw_rect(Rect2(px, py + 1.0, 1.0, 4.0), _env_tint(host, BROWN_HI, alpha, warmth))
			var spin_col := _env_tint(host, VERMILION_HI if int(host.elapsed * 8.0) % 2 == 0 else GOLD, alpha, warmth)
			host.draw_rect(Rect2(px - 1.0, py - 1.0, 3.0, 3.0), spin_col)
			host.draw_rect(Rect2(px, py, 1.0, 1.0), white_c)
		"dango":
			# Three-color Japanese sweet skewer (三色团子)
			var dx := foot.x + dir * 2.8
			host.draw_rect(Rect2(dx, by - 1.5, 1.0, 4.2), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(dx - 0.5, by - 2.2, 1.8, 1.1), _env_tint(host, SAKURA, alpha, warmth))
			host.draw_rect(Rect2(dx - 0.5, by - 1.1, 1.8, 1.1), white_c)
			host.draw_rect(Rect2(dx - 0.5, by, 1.8, 1.1), _env_tint(host, MINT_TUNIC, alpha, warmth))
		"net":
			# Summer butterfly/firefly net (捕虫网)
			var nx := foot.x + dir * 3.2
			host.draw_rect(Rect2(nx, by - 4.0, 1.0, 6.0), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(nx - 1.0, by - 6.0, 3.2, 2.4), _env_tint(host, Color("dce8e4"), alpha * 0.85, warmth))
		"snowball":
			host.draw_rect(Rect2(hx - 0.5, hand_y - 1.0, 2.0, 2.0), _env_tint(host, SNOW_WHITE, alpha, warmth))
		"spear":
			var sx := foot.x + dir * 3.5
			host.draw_rect(Rect2(sx, by - 5.0, 1.0, 11.0), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(sx - 0.5, by - 7.0, 2.0, 2.5), _env_tint(host, IRON, alpha, warmth))
		"hammer":
			var raise := -3.0 if arm_swing > 0.0 else 1.0
			host.draw_rect(Rect2(hx, hand_y + raise - 2.0, 1.0, 4.0), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(hx + dir * 1.0 - 1.0, hand_y + raise - 3.0, 3.0, 2.0), _env_tint(host, IRON, alpha, warmth))
		"broom":
			var sw := sin(arm_swing * 2.0) * 1.5
			host.draw_rect(Rect2(hx + sw, hand_y - 1.0, 1.0, 6.0), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(hx + sw - 1.0, foot.y - 2.0, 3.0, 2.0), _env_tint(host, OCHRE, alpha, warmth))
		"shovel":
			var scoop := sin(arm_swing) * 1.5
			host.draw_rect(Rect2(hx + scoop, hand_y - 1.0, 1.0, 6.0), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(hx + scoop - 1.0, foot.y - 2.5, 3.5, 2.5), _env_tint(host, SNOW_WHITE, alpha, warmth))
		"bucket":
			var pull := arm_swing * 2.0
			host.draw_rect(Rect2(hx, hand_y + pull, 3.0, 3.0), _env_tint(host, BROWN, alpha, warmth))
			host.draw_rect(Rect2(hx + 0.5, hand_y + pull, 2.0, 1.0), _env_tint(host, Color("82b5c9"), alpha, warmth))
		"pole_water", "pole_baskets":
			var sway := roundf(stride * 0.8)
			host.draw_rect(Rect2(foot.x - 7.0, by - 0.5, 14.0, 1.5), _env_tint(host, Color("b89658"), alpha, warmth))
			var load_col := _env_tint(host, Color("6ba3ba") if tool == "pole_water" else OCHRE, alpha, warmth)
			for side_x in [foot.x - 6.5, foot.x + 5.5]:
				host.draw_rect(Rect2(side_x, by + 1.0, 1.0, 3.0), ink)
				host.draw_rect(Rect2(side_x - 1.5 + sway * 0.5, by + 3.5, 4.0, 3.0), ink)
				host.draw_rect(Rect2(side_x - 0.5 + sway * 0.5, by + 4.0, 2.0, 2.0), load_col)
		"crate":
			var bx := foot.x + dir * 2.0 - 2.0
			host.draw_rect(Rect2(bx, by, 5.0, 4.0), ink)
			host.draw_rect(Rect2(bx + 1.0, by + 1.0, 3.0, 2.0), _env_tint(host, OCHRE, alpha, warmth))
		"logs":
			var lx := foot.x - 3.0
			host.draw_rect(Rect2(lx, hy - 2.0, 7.0, 3.0), ink)
			host.draw_rect(Rect2(lx + 1.0, hy - 1.0, 5.0, 1.0), _env_tint(host, BROWN_HI, alpha, warmth))
		"ore":
			var ox := foot.x + dir * 2.0 - 2.0
			host.draw_rect(Rect2(ox, by, 5.0, 4.0), ink)
			host.draw_rect(Rect2(ox + 1.0, by + 1.0, 3.0, 2.0), _env_tint(host, IRON, alpha, warmth))
		"scroll":
			host.draw_rect(Rect2(hx, hand_y - 1.0, 3.0, 4.0), white_c)
		"cup":
			host.draw_rect(Rect2(hx - 0.5, hand_y, 2.0, 2.0), white_c)
		"light_pole":
			var px := foot.x + dir * 4.0
			host.draw_rect(Rect2(px, by - 7.0, 1.0, 11.0), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_circle(Vector2(px + 0.5, by - 7.5), 3.5, Color(1.0, 0.78, 0.30, 0.28 * alpha))
			host.draw_rect(Rect2(px - 0.5, by - 8.5, 2.0, 2.0), Color(GOLD.r, GOLD.g, GOLD.b, alpha))
		"bokken":
			var swing_y := -4.0 if arm_swing > 0.1 else -1.0
			var bx_r := Rect2(hx, hand_y + swing_y, 5.0, 1.5) if dir > 0 else Rect2(hx - 5.0, hand_y + swing_y, 5.0, 1.5)
			host.draw_rect(bx_r, _env_tint(host, BROWN_HI, alpha, warmth))
		"bachi":
			var beat := -2.0 if arm_swing > 0.0 else 0.0
			host.draw_rect(Rect2(hx - 2.0, hand_y + beat, 3.0, 1.5), white_c)
		"lantern", "watch_lantern":
			var lx := foot.x + dir * 4.0
			var ly := hand_y + 1.0
			var halo_r := 9.0 if tool == "watch_lantern" else 7.5
			host.draw_circle(Vector2(lx + 1.0, ly + 1.0), halo_r, Color(1.0, 0.76, 0.30, 0.14 * alpha))
			host.draw_circle(Vector2(lx + 1.0, ly + 1.0), halo_r * 0.55, Color(1.0, 0.84, 0.42, 0.26 * alpha))
			host.draw_rect(Rect2(lx - 0.5, ly - 1.0, 3.0, 4.0), ink)
			host.draw_rect(Rect2(lx, ly, 2.0, 2.0), Color(GOLD.r, GOLD.g, GOLD.b, alpha))
			if tool == "watch_lantern":
				var cx_w := foot.x - dir * 3.5
				var clap_shift := 1.0 if arm_swing > 0.2 else 0.0
				host.draw_rect(Rect2(cx_w, hand_y - clap_shift, 2.0, 2.5), _env_tint(host, OCHRE, alpha, warmth))
		"gift_box":
			var gx := foot.x + dir * 2.5 - 1.5
			host.draw_rect(Rect2(gx - 0.5, hand_y - 1.0, 4.0, 4.0), ink)
			host.draw_rect(Rect2(gx, hand_y - 0.5, 3.0, 3.0), _env_tint(host, Color("c9382e"), alpha, warmth))
			host.draw_rect(Rect2(gx + 1.0, hand_y - 0.5, 1.0, 3.0), _env_tint(host, GOLD, alpha, warmth))
			host.draw_rect(Rect2(gx, hand_y + 0.5, 3.0, 1.0), _env_tint(host, GOLD, alpha, warmth))
		"pumpkin_bucket":
			var px := foot.x + dir * 3.5
			var py := hand_y + 1.0
			host.draw_circle(Vector2(px + 1.0, py + 1.0), 6.5, Color(1.0, 0.54, 0.14, 0.24 * alpha))
			host.draw_rect(Rect2(px - 1.0, py - 1.0, 4.0, 3.5), ink)
			host.draw_rect(Rect2(px - 0.5, py - 0.5, 3.0, 2.5), Color(0.94, 0.46, 0.12, alpha))
			host.draw_rect(Rect2(px, py, 2.0, 1.0), Color(1.0, 0.92, 0.48, alpha))
		"rabbit_lantern":
			var rx := foot.x + dir * 4.0
			var ry := hand_y + 0.5
			host.draw_circle(Vector2(rx + 1.0, ry + 1.0), 7.5, Color(1.0, 0.86, 0.46, 0.24 * alpha))
			host.draw_rect(Rect2(rx - 0.5, ry - 2.0, 1.0, 2.0), Color(1.0, 0.96, 0.85, alpha))
			host.draw_rect(Rect2(rx + 1.5, ry - 2.0, 1.0, 2.0), Color(1.0, 0.96, 0.85, alpha))
			host.draw_rect(Rect2(rx - 1.0, ry, 4.0, 3.0), ink)
			host.draw_rect(Rect2(rx - 0.5, ry + 0.5, 3.0, 2.0), Color(1.0, 0.95, 0.78, alpha))
		"gold_fan":
			var fl := sin(host.elapsed * 7.5 + foot.x) * 1.0
			host.draw_rect(Rect2(hx - 1.0, hand_y - 1.5 + fl * 0.5, 3.5, 2.5), _env_tint(host, GOLD, alpha, warmth))
			host.draw_rect(Rect2(hx, hand_y - 1.0 + fl * 0.5, 1.5, 1.0), _env_tint(host, VERMILION_HI, alpha, warmth))
		"wish_strip":
			var wx := foot.x + dir * 3.0
			host.draw_rect(Rect2(wx, by - 3.0, 1.0, 6.0), _env_tint(host, Color("4c824e"), alpha, warmth))
			host.draw_rect(Rect2(wx + dir * 1.0, by - 2.0, 1.5, 3.0), _env_tint(host, Color("f2cc5a"), alpha, warmth))
			host.draw_rect(Rect2(wx - dir * 1.0, by - 1.0, 1.5, 2.5), _env_tint(host, Color("66b0e0"), alpha, warmth))
		"kite_spool":
			var kx := foot.x + dir * 8.0 + sin(host.elapsed * 2.5 + foot.x) * 2.5
			var ky := hy - 9.0 + cos(host.elapsed * 3.0 + foot.x) * 1.5
			host.draw_line(Vector2(hx, hand_y), Vector2(kx, ky + 2.0), Color(0.92, 0.88, 0.78, 0.55 * alpha), 1.0)
			host.draw_colored_polygon(PackedVector2Array([
				Vector2(kx, ky - 2.5), Vector2(kx + 2.0, ky), Vector2(kx, ky + 2.5), Vector2(kx - 2.0, ky)
			]), _env_tint(host, VERMILION_HI, alpha, warmth))
		"feast_cup":
			host.draw_rect(Rect2(hx - 0.5, hand_y - 0.5, 2.5, 2.0), _env_tint(host, VERMILION_HI, alpha, warmth))
			host.draw_rect(Rect2(hx, hand_y - 1.0, 1.5, 1.0), _env_tint(host, GOLD, alpha, warmth))
		"merchant_pack":
			var mx := foot.x - dir * 2.5
			host.draw_rect(Rect2(mx - 1.5, by + 0.5, 4.0, 4.0), ink)
			host.draw_rect(Rect2(mx - 1.0, by + 1.0, 3.0, 3.0), _env_tint(host, Color("3c6e8f"), alpha, warmth))
			host.draw_rect(Rect2(mx - 0.5, by + 1.5, 2.0, 1.0), _env_tint(host, GOLD, alpha, warmth))
		"sparkler":
			# Flickering festival handheld sparkler (线香花火)
			var spx := foot.x + dir * 4.5
			var spy := hand_y - 1.5
			host.draw_line(Vector2(hx, hand_y), Vector2(spx, spy), _env_tint(host, BROWN_HI, alpha, warmth), 1.0)
			var flick := 0.7 + 0.3 * sin(host.elapsed * 22.0 + foot.x)
			host.draw_circle(Vector2(spx, spy), 5.0 * flick, Color(1.0, 0.78, 0.36, 0.24 * alpha))
			host.draw_rect(Rect2(spx - 1.0, spy - 1.0, 2.0, 2.0), Color(1.0, 0.96, 0.76, alpha))
			host.draw_rect(Rect2(spx + sin(host.elapsed * 18.0) * 2.2, spy - 2.0, 1.0, 1.0), Color(1.0, 0.62, 0.42, alpha * 0.9))
			host.draw_rect(Rect2(spx - sin(host.elapsed * 15.0) * 2.0, spy + 1.5, 1.0, 1.0), Color(1.0, 0.90, 0.48, alpha * 0.9))
		"sky_lantern_hold":
			# Warm amber sky lantern cradled before release
			var slx := foot.x + dir * 4.0
			var sly := hand_y - 2.5
			host.draw_circle(Vector2(slx, sly), 7.5, Color(1.0, 0.68, 0.24, 0.26 * alpha))
			host.draw_rect(Rect2(slx - 1.8, sly - 2.2, 3.6, 4.4), Color(0.98, 0.64, 0.22, alpha))
			host.draw_rect(Rect2(slx - 0.9, sly - 0.8, 1.8, 2.2), Color(1.0, 0.95, 0.74, alpha))
		"skewer":
			# Bonfire feast roasted meat skewer (烤串)
			var skx := foot.x + dir * 3.0
			host.draw_rect(Rect2(skx, by - 1.5, 1.0, 4.2), _env_tint(host, BROWN_HI, alpha, warmth))
			host.draw_rect(Rect2(skx - 0.6, by - 2.0, 2.2, 1.4), _env_tint(host, Color("b84c28"), alpha, warmth))
			host.draw_rect(Rect2(skx - 0.6, by - 0.4, 2.2, 1.4), _env_tint(host, Color("d97a38"), alpha, warmth))
		"hagoita":
			# New Year painted wooden battledore paddle (羽子板)
			var hgx := foot.x + dir * 3.2
			host.draw_rect(Rect2(hgx - 1.0, hand_y - 3.5, 2.6, 3.6), _env_tint(host, VERMILION_HI, alpha, warmth))
			host.draw_rect(Rect2(hgx - 0.4, hand_y - 2.8, 1.4, 1.8), _env_tint(host, GOLD, alpha, warmth))
			host.draw_rect(Rect2(hgx - 0.2, hand_y, 1.0, 2.0), _env_tint(host, BROWN_HI, alpha, warmth))
		"star_chart":
			# Indigo celestial star map scroll
			host.draw_rect(Rect2(hx - 0.5, hand_y - 1.5, 3.6, 3.6), _env_tint(host, Color("263d66"), alpha, warmth))
			host.draw_rect(Rect2(hx + 0.5, hand_y - 0.5, 1.0, 1.0), Color(0.92, 0.97, 1.0, alpha))
			host.draw_rect(Rect2(hx + 1.8, hand_y + 0.4, 1.0, 1.0), Color(1.0, 0.92, 0.56, alpha))

	# Rain/snow oil-paper umbrella (油纸伞; wider when shared by a couple!)
	if has_umbrella:
		var pal: Dictionary = UMBRELLA_PALETTES[umbrella_style % UMBRELLA_PALETTES.size()]
		var u_fill := _env_tint(host, pal.fill, alpha, warmth)
		var u_hi := _env_tint(host, pal.hi, alpha, warmth)
		var wind_tilt := clampf(host.wind * 3.5, -2.5, 2.5)
		var extra := 3.0 if wide_canopy else 0.0
		var shift_x := -dir * 2.0 if wide_canopy else dir * 1.0
		var ux := foot.x + shift_x + roundf(wind_tilt)
		var uy := hy - 4.0
		host.draw_line(Vector2(foot.x + (0.0 if wide_canopy else dir * 2.0), by + 2.0), Vector2(ux, uy + 1.0), _env_tint(host, BROWN_HI, alpha, warmth), 1.0)
		host.draw_rect(Rect2(ux - 6.0 - extra * 0.5, uy + 1.0, 12.0 + extra, 2.0), ink)
		host.draw_rect(Rect2(ux - 5.0 - extra * 0.5, uy, 10.0 + extra, 2.0), u_fill)
		host.draw_rect(Rect2(ux - 3.0 - extra * 0.3, uy - 1.0, 6.0 + extra * 0.6, 2.0), u_hi)
		host.draw_rect(Rect2(ux - 1.0, uy - 2.0, 2.0, 1.0), ink)
		host.draw_rect(Rect2(ux, uy, 1.0, 2.0), _env_tint(host, WHITE, alpha * 0.75, warmth))
	# Airy pastel summer sun parasol (夏日太阳伞; slightly wider when shading mother + child!)
	elif has_parasol:
		var ppal: Dictionary = PARASOL_PALETTES[parasol_style % PARASOL_PALETTES.size()]
		var p_fill := _env_tint(host, ppal.fill, alpha, warmth)
		var p_hi := _env_tint(host, ppal.hi, alpha, warmth)
		var p_trim := _env_tint(host, ppal.trim, alpha, warmth)
		var sun_tilt := clampf(-host.daylight.z * 1.4 + host.wind * 1.5, -1.8, 1.8)
		var extra := 2.5 if wide_canopy else 0.0
		var shift_x := -dir * 1.5 if wide_canopy else dir * 1.0
		var px := foot.x + shift_x + roundf(sun_tilt)
		var py := hy - 4.5
		host.draw_line(Vector2(foot.x + (0.5 * dir if wide_canopy else dir * 2.0), by + 1.5), Vector2(px, py + 1.0), _env_tint(host, OCHRE, alpha, warmth), 1.0)
		host.draw_rect(Rect2(px - 6.0 - extra * 0.5, py + 1.5, 12.0 + extra, 1.5), ink)
		host.draw_rect(Rect2(px - 5.5 - extra * 0.5, py + 1.0, 11.0 + extra, 1.5), p_trim)
		host.draw_rect(Rect2(px - 5.0 - extra * 0.5, py, 10.0 + extra, 1.5), p_fill)
		host.draw_rect(Rect2(px - 3.0 - extra * 0.3, py - 1.0, 6.0 + extra * 0.6, 1.5), p_hi)
		host.draw_rect(Rect2(px - 1.0, py - 2.0, 2.0, 1.0), _env_tint(host, OCHRE, alpha, warmth))
