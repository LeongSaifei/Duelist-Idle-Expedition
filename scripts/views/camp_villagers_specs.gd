class_name CampVillagersSpecs
extends RefCounted
## Declarative palettes, resident/commuter demographic blueprints, and festive occasion wardrobe overrides.

const INK := Color("1f1713")
const SKIN := Color("f2cfa8")
const SKIN_WARM := Color("ecc297")
const WHITE := Color("f2ecde")
const SILVER_HAIR := Color("dde1e6")
const INDIGO := Color("334c6b")
const INDIGO_HI := Color("50729c")
const VERMILION := Color("b53e2e")
const VERMILION_HI := Color("db5742")
const BROWN := Color("735238")
const BROWN_HI := Color("99704e")
const OLIVE := Color("546e48")
const OCHRE := Color("c79246")
const CHARCOAL := Color("383436")
const SLATE := Color("626a75")
const SAGE := Color("647a68")
const TAUPE := Color("8b7862")
const SAKURA := Color("d98fa0")
const WISTERIA := Color("8f7ba8")
const CELADON := Color("5b8f88")
const PERSIMMON := Color("d96b38")
const SKY_TUNIC := Color("598eb8")
const MARIGOLD := Color("e0a93b")
const MINT_TUNIC := Color("6ca676")
const PLUM := Color("7d4864")
const CORAL := Color("df7466")
const GOLD := Color("f4d47c")
const EMBER := Color("ff8c38")
const IRON := Color("9fb0bd")
const SNOW_WHITE := Color("eef4f6")
const STRAW := Color("c9a25e")
const STRAW_HI := Color("e0be7b")
const GINGER := Color("d9823b")
const GINGER_DARK := Color("a85922")
const SHIBA := Color("cf8d48")
const SHIBA_CREAM := Color("f5e5c8")

## Traditional rain/snow oil-paper umbrellas (油纸伞).
const UMBRELLA_PALETTES := [
	{"fill": Color("b53e2e"), "hi": Color("e0664e")}, # Vermilion oil-paper
	{"fill": Color("2f4c6e"), "hi": Color("5479a3")}, # Indigo oil-paper
	{"fill": Color("c79246"), "hi": Color("e8bd72")}, # Golden ochre oil-paper
	{"fill": Color("47664b"), "hi": Color("6b9170")}, # Pine green oil-paper
]

## Airy pastel summer sun parasols (夏日太阳伞 / 和纸遮阳伞).
const PARASOL_PALETTES := [
	{"fill": Color("e8a2b2"), "hi": Color("fff0f3"), "trim": Color("f6dce2")}, # Sakura pink
	{"fill": Color("82bfa9"), "hi": Color("dff5ec"), "trim": Color("c5eadb")}, # Mint celadon
	{"fill": Color("b39ad4"), "hi": Color("efe7fb"), "trim": Color("dfd0f5")}, # Wisteria lavender
	{"fill": Color("f0dca2"), "hi": Color("fff9e4"), "trim": Color("e8c87a")}, # Sunlit cream-gold
	{"fill": Color("82b8d9"), "hi": Color("dff1fc"), "trim": Color("c4e3f7")}, # Summer sky azure
]

const RAINBOW_SPARK_COLORS := [
	Color("f27c72"),
	Color("f5bd60"),
	Color("8bd685"),
	Color("72b8e8"),
	Color("b692e0"),
]


static func occasion_hat_override(occ: String, base_hat: String, arch: String, seed_idx: int) -> String:
	match occ:
		"christmas":
			if arch == "child" or seed_idx % 2 == 0:
				return "santa_hat"
		"halloween":
			if arch == "child":
				return "witch_hat" if seed_idx % 2 == 0 else "fox_mask"
			if seed_idx % 2 == 0:
				return "witch_hat"
		"summer_matsuri":
			if arch == "child" or seed_idx % 3 == 0:
				return "fox_mask"
			if arch == "man" or seed_idx % 2 == 1:
				return "headband_red"
		"hanami":
			if arch == "child" or arch == "woman" or seed_idx % 3 == 0:
				return "sakura_wreath"
		"new_year", "new_years_eve":
			if arch == "child" or seed_idx % 3 == 0:
				return "headband_red"
			if arch == "woman" or seed_idx % 2 == 0:
				return "gold_ribbon"
		"tanabata":
			if arch in ["child", "woman"] or seed_idx % 2 == 0:
				return "star_hairpin"
		"mid_autumn":
			if arch == "child":
				return "rabbit_ears"
			if arch in ["woman", "elder"] or seed_idx % 3 == 0:
				return "osmanthus_pin"
		"caravan_market":
			if seed_idx % 2 == 0 and arch != "elder":
				return "merchant_scarf"
		"lantern_night":
			if arch in ["child", "woman"] or seed_idx % 3 == 0:
				return "gold_ribbon"
		"bonfire_feast":
			if arch == "child" or seed_idx % 2 == 0:
				return "headband_red"
		"starlight_watch":
			if arch in ["elder", "woman"] or seed_idx % 3 == 0:
				return "astro_cap"
	return base_hat


static func occasion_tool_override(occ: String, term_decor: String, daylight: Vector3, rain_rate: float, base_tool: String, arch: String, is_night: bool, seed_idx: int, has_umbrella: bool, has_parasol: bool) -> String:
	if is_night:
		match occ:
			"halloween":
				if arch == "child" or seed_idx % 2 == 0:
					return "pumpkin_bucket"
			"mid_autumn":
				if arch in ["child", "elder"] or seed_idx % 2 == 0:
					return "rabbit_lantern"
			"summer_matsuri", "new_years_eve":
				if arch == "child" or seed_idx % 2 == 0:
					return "sparkler"
			"lantern_night":
				if arch != "elder" or seed_idx % 2 == 0:
					return "sky_lantern_hold"
			"bonfire_feast":
				if arch == "child" or seed_idx % 2 == 1:
					return "skewer"
				return "feast_cup"
			"starlight_watch":
				if arch in ["elder", "woman"] or seed_idx % 2 == 0:
					return "star_chart"
			"tanabata":
				if arch == "child" or seed_idx % 2 == 0:
					return "wish_strip"
			"christmas":
				if arch == "child" or seed_idx % 3 == 0:
					return "gift_box"
			"hanami":
				if arch == "child" or seed_idx % 3 == 0:
					return "dango"
			"new_year":
				if arch in ["woman", "elder"] or seed_idx % 3 == 0:
					return "gold_fan"
		return base_tool
	if has_umbrella or has_parasol:
		return base_tool
	if base_tool in ["hammer", "shovel", "spear", "bokken", "bachi", "cart_wood", "cart_ore", "pole_water", "pole_baskets"]:
		return base_tool
	match occ:
		"christmas":
			if arch == "child" or seed_idx % 3 == 0:
				return "gift_box"
		"halloween":
			if arch == "child" or seed_idx % 2 == 0:
				return "pumpkin_bucket"
		"summer_matsuri":
			if arch == "child":
				return "pinwheel"
			if arch in ["woman", "elder"] or seed_idx % 2 == 0:
				return "gold_fan"
		"new_year":
			if arch == "child":
				return "hagoita"
			if arch in ["woman", "elder"] or seed_idx % 2 == 0:
				return "gold_fan"
		"new_years_eve":
			if arch == "child":
				return "sparkler"
			if arch in ["woman", "elder"] or seed_idx % 3 == 0:
				return "gold_fan"
		"hanami":
			if arch == "child" or seed_idx % 2 == 0:
				return "dango"
			if arch == "woman":
				return "gold_fan"
		"tanabata":
			if arch == "child" or seed_idx % 2 == 0:
				return "wish_strip"
		"mid_autumn":
			if arch == "child" or seed_idx % 3 == 0:
				return "rabbit_lantern"
		"caravan_market":
			if seed_idx % 2 == 0 and arch != "elder":
				return "merchant_pack"
		"lantern_night":
			if arch == "child" or seed_idx % 2 == 0:
				return "sky_lantern_hold"
		"bonfire_feast":
			if arch == "child" or seed_idx % 2 == 1:
				return "skewer"
			return "feast_cup"
		"starlight_watch":
			if arch in ["elder", "woman"] or seed_idx % 2 == 0:
				return "star_chart"
		"":
			if term_decor == "kite" and arch == "child" and daylight.x < 0.48 and rain_rate < 0.10:
				return "kite_spool"
	return base_tool



static func build_resident_specs(anchors: Dictionary, tier: int) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []

	# 1. 居所 (Roster): Warm inn atmosphere from Lv.1 (5 residents at Tier 0 -> 9 at Tier 4)
	if anchors.has("roster"):
		var a: Dictionary = anchors.roster
		specs.append({
			"role": "innkeeper", "facility": "roster", "action": "sweep",
			"archetype": "woman", "garment": "kappogi", "style_seed": 1,
			"base_pos": Vector2(a.door.x + 11.0, a.ground_y), "facing": 1,
			"tunic": CELADON, "accent": WHITE, "hat": "bun", "phase": 0.4,
			"evening_active": true, "can_parasol": true, "parasol_style": 1, "admires_sky": true,
		})
		if a.has("well"):
			specs.append({
				"role": "well_worker", "facility": "roster", "action": "draw_water",
				"archetype": "man", "garment": "happi", "style_seed": 2,
				"base_pos": Vector2(a.well.x - 10.0, a.ground_y), "facing": 1,
				"tunic": OLIVE, "accent": WHITE, "hat": "kasa", "phase": 1.3,
				"evening_active": false, "admires_sky": false,
			})
		specs.append({
			"role": "chatter_a", "facility": "roster", "action": "chat_left",
			"archetype": "woman", "garment": "kosode", "style_seed": 3,
			"base_pos": Vector2(a.door.x - 20.0, a.ground_y - 0.5), "facing": 1,
			"tunic": SAKURA, "accent": WHITE, "hat": "hairpin", "phase": 1.7,
			"evening_active": false, "can_parasol": true, "parasol_style": 0, "admires_sky": true,
		})
		specs.append({
			"role": "chatter_b", "facility": "roster", "action": "chat_right",
			"archetype": "woman", "garment": "furisode", "style_seed": 4,
			"base_pos": Vector2(a.door.x - 11.0, a.ground_y - 0.5), "facing": -1,
			"tunic": WISTERIA, "accent": GOLD, "hat": "jade_pin", "phase": 1.7,
			"evening_active": false, "can_parasol": true, "parasol_style": 2, "admires_sky": true,
		})
		specs.append({
			"role": "play_child_a", "facility": "roster", "action": "play_hop",
			"archetype": "child", "garment": "festival_vest", "style_seed": 5,
			"base_pos": Vector2(a.door.x + 25.0, a.ground_y + 1.0), "facing": 1,
			"tunic": PERSIMMON, "accent": GOLD, "hat": "child_bob", "phase": 0.9,
			"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "pinwheel",
		})
		if tier >= 1:
			specs.append({
				"role": "play_child_b", "facility": "roster", "action": "play_chase",
				"archetype": "child", "garment": "jinbei", "style_seed": 6,
				"base_pos": Vector2(a.door.x + 34.0, a.ground_y + 1.5), "facing": -1,
				"tunic": SKY_TUNIC, "accent": WHITE, "hat": "twin_bun", "phase": 2.4,
				"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "net",
			})
		if tier >= 2:
			specs.append({
				"role": "herb_woman", "facility": "roster", "action": "inspect",
				"archetype": "woman", "garment": "shawl", "style_seed": 7,
				"base_pos": Vector2(a.door.x - 31.0, a.ground_y + 0.5), "facing": 1,
				"tunic": OCHRE, "accent": CORAL, "hat": "summer_hat", "phase": 1.1,
				"evening_active": true, "can_parasol": true, "parasol_style": 3, "admires_sky": true,
			})
		if tier >= 3:
			specs.append({
				"role": "market_woman", "facility": "roster", "action": "inspect",
				"archetype": "woman", "garment": "kosode", "style_seed": 8,
				"base_pos": Vector2(a.door.x - 40.0, a.ground_y + 0.8), "facing": 1,
				"tunic": PLUM, "accent": GOLD, "hat": "ribbon", "phase": 2.0,
				"evening_active": true, "can_parasol": true, "parasol_style": 4, "admires_sky": true,
			})
		if tier >= 4:
			specs.append({
				"role": "traveling_monk", "facility": "roster", "action": "elder_stroll",
				"archetype": "elder", "garment": "monk_robe", "style_seed": 9,
				"base_pos": Vector2(a.door.x + 43.0, a.ground_y + 0.8), "facing": -1,
				"tunic": TAUPE, "accent": OCHRE, "hat": "kasa", "phase": 0.7,
				"evening_active": false, "can_parasol": true, "parasol_style": 3, "admires_sky": true, "moon_viewer": true,
			})

	# 2. 兵装 (Forge): Blacksmith + Ore apprentice from Lv.1 (living smithy scenery!)
	if anchors.has("forge"):
		var a: Dictionary = anchors.forge
		specs.append({
			"role": "blacksmith", "facility": "forge", "action": "hammer",
			"archetype": "man", "garment": "apron", "style_seed": 10,
			"base_pos": Vector2(a.anvil.x, a.ground_y - 1.0), "facing": -1,
			"tunic": CHARCOAL, "accent": BROWN_HI, "hat": "headband", "phase": 0.2,
			"evening_active": false, "admires_sky": false,
		})
		if a.has("depot"):
			specs.append({
				"role": "forge_hand", "facility": "forge", "action": "haul_loop",
				"archetype": "man", "garment": "happi", "style_seed": 11,
				"start_pos": Vector2(a.door.x + 14.0, a.ground_y),
				"end_pos": Vector2(a.depot.x, a.ground_y),
				"base_pos": Vector2(a.door.x + 14.0, a.ground_y), "facing": 1,
				"tunic": BROWN, "accent": IRON, "hat": "headband", "cargo": "ore", "phase": 0.9,
				"evening_active": false, "admires_sky": false,
			})
		if tier >= 2:
			specs.append({
				"role": "bellows_boy", "facility": "forge", "action": "inspect",
				"archetype": "man", "garment": "apron", "style_seed": 12,
				"base_pos": Vector2(a.door.x - 16.0, a.ground_y + 0.5), "facing": 1,
				"tunic": SLATE, "accent": OCHRE, "hat": "headband", "phase": 1.6,
				"evening_active": false, "admires_sky": false,
			})

	# 3. 本阵 (Camp): Steward, Elder tea guest, Elder storyteller + listening child from Lv.1!
	if anchors.has("camp"):
		var a: Dictionary = anchors.camp
		specs.append({
			"role": "steward", "facility": "camp", "action": "inspect",
			"archetype": "man", "garment": "haori", "style_seed": 13,
			"base_pos": Vector2(a.door.x - 18.0, a.ground_y), "facing": 1,
			"tunic": INDIGO, "accent": GOLD, "hat": "chonmage", "phase": 1.1,
			"evening_active": true, "admires_sky": true,
		})
		if a.has("bench"):
			specs.append({
				"role": "tea_guest", "facility": "camp", "action": "sit_tea",
				"archetype": "elder", "garment": "hanten", "style_seed": 14,
				"base_pos": Vector2(a.bench.x, a.ground_y - 1.0), "facing": -1,
				"tunic": TAUPE, "accent": OCHRE, "hat": "elder_beard", "phase": 2.1,
				"evening_active": false, "admires_sky": true, "moon_viewer": true,
			})
		specs.append({
			"role": "storyteller_elder", "facility": "camp", "action": "story_tell",
			"archetype": "elder", "garment": "haori_elder", "style_seed": 15,
			"base_pos": Vector2(a.door.x + 8.0, a.ground_y + 1.0), "facing": 1,
			"tunic": SLATE, "accent": WHITE, "hat": "elder_beard", "phase": 2.6,
			"evening_active": false, "can_parasol": true, "parasol_style": 3, "admires_sky": true, "moon_viewer": true,
		})
		specs.append({
			"role": "story_child", "facility": "camp", "action": "story_listen",
			"archetype": "child", "garment": "festival_vest", "style_seed": 16,
			"base_pos": Vector2(a.door.x + 16.5, a.ground_y + 1.2), "facing": -1,
			"tunic": MARIGOLD, "accent": VERMILION, "hat": "twin_bun", "phase": 1.4,
			"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "dango",
		})
		if tier >= 1:
			specs.append({
				"role": "carpenter", "facility": "camp", "action": "hammer_wood",
				"archetype": "man", "garment": "apron", "style_seed": 17,
				"base_pos": Vector2(a.door.x + 28.0, a.ground_y), "facing": -1,
				"tunic": BROWN_HI, "accent": WHITE, "hat": "headband", "phase": 0.6,
				"evening_active": false, "admires_sky": false,
			})
			specs.append({
				"role": "tea_maiden", "facility": "camp", "action": "chat_left",
				"archetype": "woman", "garment": "kappogi", "style_seed": 18,
				"base_pos": Vector2(a.door.x - 7.0, a.ground_y + 0.5), "facing": 1,
				"tunic": SAKURA, "accent": GOLD, "hat": "hairpin", "phase": 1.5,
				"evening_active": false, "can_parasol": true, "parasol_style": 0, "admires_sky": true, "moon_viewer": true,
			})
		if tier >= 3:
			specs.append({
				"role": "guard_man", "facility": "camp", "action": "guard",
				"archetype": "man", "garment": "hakama", "style_seed": 19,
				"base_pos": Vector2(a.door.x - 31.0, a.ground_y), "facing": 1,
				"tunic": INDIGO_HI, "accent": VERMILION, "hat": "headband", "phase": 0.3,
				"evening_active": true, "admires_sky": false,
			})
		if tier >= 4:
			specs.append({
				"role": "banner_man", "facility": "camp", "action": "inspect",
				"archetype": "man", "garment": "ronin_cloak", "style_seed": 20,
				"base_pos": Vector2(a.door.x + 37.0, a.ground_y), "facing": -1,
				"tunic": VERMILION, "accent": GOLD, "hat": "chonmage", "phase": 1.8,
				"evening_active": true, "admires_sky": true,
			})
		# Seasonal chores & seasonal snow play
		specs.append({
			"role": "snow_shoveler", "facility": "camp", "action": "shovel_snow",
			"archetype": "man", "garment": "happi", "style_seed": 21,
			"base_pos": Vector2(a.door.x + 22.0, a.ground_y + 0.5), "facing": 1,
			"tunic": OLIVE, "accent": WHITE, "hat": "kasa", "phase": 0.5,
			"evening_active": false, "winter_only": true, "admires_sky": false,
		})
		specs.append({
			"role": "snow_child", "facility": "camp", "action": "snow_play",
			"archetype": "child", "garment": "winter_coat", "style_seed": 22,
			"base_pos": Vector2(a.door.x - 24.0, a.ground_y + 1.5), "facing": 1,
			"tunic": VERMILION_HI, "accent": GOLD, "hat": "twin_bun", "phase": 1.2,
			"evening_active": false, "winter_only": true, "admires_sky": true,
		})
		specs.append({
			"role": "leaf_sweeper", "facility": "camp", "action": "sweep",
			"archetype": "woman", "garment": "shawl", "style_seed": 23,
			"base_pos": Vector2(a.door.x + 22.0, a.ground_y + 0.5), "facing": -1,
			"tunic": OCHRE, "accent": BROWN_HI, "hat": "kasa", "phase": 1.4,
			"evening_active": false, "autumn_only": true, "admires_sky": true,
		})

	# 4. 功绩阁 (Achievements): Shrine keeper miko + Chronicler + Lantern maiden + Noble lady + Festival child
	if anchors.has("achievements"):
		var a: Dictionary = anchors.achievements
		specs.append({
			"role": "shrine_keeper", "facility": "achievements", "action": "sweep",
			"archetype": "woman", "garment": "miko", "style_seed": 24,
			"base_pos": Vector2(a.door.x - 15.0, a.ground_y), "facing": 1,
			"tunic": WHITE, "accent": VERMILION, "hat": "ribbon", "phase": 0.8,
			"evening_active": true, "can_parasol": true, "parasol_style": 0, "admires_sky": true, "moon_viewer": true,
		})
		if tier >= 2 and a.has("board"):
			specs.append({
				"role": "chronicler", "facility": "achievements", "action": "bow",
				"archetype": "elder", "garment": "monk_robe", "style_seed": 25,
				"base_pos": Vector2(a.board.x - 8.0, a.ground_y), "facing": 1,
				"tunic": SAGE, "accent": GOLD, "hat": "elder_bun", "phase": 1.9,
				"evening_active": false, "admires_sky": true, "moon_viewer": true,
			})
		if tier >= 3:
			specs.append({
				"role": "lantern_maiden", "facility": "achievements", "action": "stroll_grace",
				"archetype": "woman", "garment": "miko", "style_seed": 26,
				"base_pos": Vector2(a.door.x + 10.0, a.ground_y + 0.8), "facing": -1,
				"tunic": WHITE, "accent": VERMILION_HI, "hat": "hairpin", "phase": 1.2,
				"evening_active": true, "can_parasol": true, "parasol_style": 1, "admires_sky": true, "moon_viewer": true,
			})
		if tier >= 4:
			specs.append({
				"role": "noble_lady", "facility": "achievements", "action": "stroll_grace",
				"archetype": "woman", "garment": "furisode", "style_seed": 27,
				"base_pos": Vector2(a.door.x + 22.0, a.ground_y + 1.0), "facing": -1,
				"tunic": WISTERIA, "accent": GOLD, "hat": "jade_pin", "phase": 2.2,
				"evening_active": false, "can_parasol": true, "parasol_style": 2, "admires_sky": true, "moon_viewer": true,
			})
			specs.append({
				"role": "festival_child", "facility": "achievements", "action": "play_hop",
				"archetype": "child", "garment": "festival_vest", "style_seed": 28,
				"base_pos": Vector2(a.door.x - 27.0, a.ground_y + 1.5), "facing": 1,
				"tunic": MINT_TUNIC, "accent": WHITE, "hat": "child_bob", "phase": 0.4,
				"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "pinwheel",
			})

	# 5. 竞技场 (Pvp): Sparring fighters in hakama, War drummer, Cheering child & Elder spectator
	if anchors.has("pvp"):
		var a: Dictionary = anchors.pvp
		var stage_y: float = a.stage_y
		var stage_cx: float = a.stage_cx
		specs.append({
			"role": "fighter_a", "facility": "pvp", "action": "spar_left",
			"archetype": "man", "garment": "hakama", "style_seed": 29,
			"base_pos": Vector2(stage_cx - 11.0, stage_y), "facing": 1,
			"tunic": WHITE, "accent": VERMILION, "hat": "headband_red", "phase": 0.0,
			"evening_active": false, "admires_sky": false,
		})
		specs.append({
			"role": "fighter_b", "facility": "pvp", "action": "spar_right",
			"archetype": "man", "garment": "hakama", "style_seed": 30,
			"base_pos": Vector2(stage_cx + 11.0, stage_y), "facing": -1,
			"tunic": INDIGO_HI, "accent": CHARCOAL, "hat": "headband", "phase": 0.0,
			"evening_active": false, "admires_sky": false,
		})
		if tier >= 1 and a.has("drum"):
			specs.append({
				"role": "drummer", "facility": "pvp", "action": "drum",
				"archetype": "man", "garment": "happi", "style_seed": 31,
				"base_pos": Vector2(a.drum.x + 8.0, a.ground_y + 1.0), "facing": -1,
				"tunic": VERMILION, "accent": GOLD, "hat": "headband", "phase": 0.5,
				"evening_active": false, "admires_sky": false,
			})
		if tier >= 2:
			specs.append({
				"role": "arena_kid", "facility": "pvp", "action": "cheer_match",
				"archetype": "child", "garment": "jinbei", "style_seed": 32,
				"base_pos": Vector2(a.door.x - 24.0, a.ground_y + 1.2), "facing": 1,
				"tunic": PERSIMMON, "accent": WHITE, "hat": "child_bob", "phase": 1.3,
				"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "pinwheel",
			})
		if tier >= 3:
			specs.append({
				"role": "arena_elder", "facility": "pvp", "action": "elder_watch",
				"archetype": "elder", "garment": "haori_elder", "style_seed": 33,
				"base_pos": Vector2(a.door.x + 24.0, a.ground_y + 1.0), "facing": -1,
				"tunic": SLATE, "accent": OCHRE, "hat": "elder_beard", "phase": 2.0,
				"evening_active": false, "can_parasol": true, "parasol_style": 3, "admires_sky": true,
			})

	return specs



static func commuter_blueprint(idx: int) -> Dictionary:
	# Balanced demographic & wardrobe roster; includes mother_child pair (idx 1) & shared_umbrella rain couple (idx 5).
	const PROFILES := [
		{"archetype": "man", "garment": "happi", "tunic": INDIGO, "accent": WHITE, "hat": "kasa", "role": "cart_wood", "cargo": "logs", "speed": 24.0, "pair": ""},
		{"archetype": "woman", "garment": "kosode", "tunic": SAKURA, "accent": WHITE, "hat": "hairpin", "role": "stroller", "cargo": "none", "speed": 20.5, "pair": "mother_child"},
		{"archetype": "elder", "garment": "haori_elder", "tunic": SLATE, "accent": GOLD, "hat": "elder_beard", "role": "elder_walk", "cargo": "none", "speed": 15.0, "pair": ""},
		{"archetype": "child", "garment": "festival_vest", "tunic": PERSIMMON, "accent": GOLD, "hat": "child_bob", "role": "child_run", "cargo": "none", "speed": 30.0, "pair": "", "prop": "pinwheel"},
		{"archetype": "man", "garment": "apron", "tunic": BROWN, "accent": GOLD, "hat": "headband", "role": "pole_water", "cargo": "none", "speed": 25.0, "pair": ""},
		{"archetype": "woman", "garment": "furisode", "tunic": CELADON, "accent": GOLD, "hat": "jade_pin", "role": "stroller", "cargo": "none", "speed": 21.5, "pair": "shared_umbrella"},
		{"archetype": "man", "garment": "haori", "tunic": OLIVE, "accent": WHITE, "hat": "chonmage", "role": "messenger", "cargo": "scroll", "speed": 28.0, "pair": ""},
		{"archetype": "child", "garment": "jinbei", "tunic": SKY_TUNIC, "accent": WHITE, "hat": "twin_bun", "role": "child_run", "cargo": "none", "speed": 31.0, "pair": "", "prop": "net"},
		{"archetype": "woman", "garment": "shawl", "tunic": WISTERIA, "accent": WHITE, "hat": "ribbon", "role": "stroller", "cargo": "none", "speed": 22.0, "pair": ""},
		{"archetype": "elder", "garment": "monk_robe", "tunic": SAGE, "accent": WHITE, "hat": "elder_bun", "role": "elder_walk", "cargo": "none", "speed": 14.5, "pair": ""},
		{"archetype": "man", "garment": "ronin_cloak", "tunic": CHARCOAL, "accent": IRON, "hat": "kasa", "role": "cart_ore", "cargo": "ore", "speed": 23.0, "pair": ""},
		{"archetype": "woman", "garment": "kappogi", "tunic": OCHRE, "accent": VERMILION, "hat": "summer_hat", "role": "pole_baskets", "cargo": "none", "speed": 23.5, "pair": ""},
		{"archetype": "child", "garment": "festival_vest", "tunic": MARIGOLD, "accent": VERMILION, "hat": "child_bob", "role": "child_run", "cargo": "none", "speed": 29.5, "pair": "", "prop": "dango"},
		{"archetype": "man", "garment": "hakama", "tunic": INDIGO_HI, "accent": GOLD, "hat": "chonmage", "role": "porter", "cargo": "crate", "speed": 25.5, "pair": ""},
		{"archetype": "elder", "garment": "hanten", "tunic": TAUPE, "accent": OCHRE, "hat": "elder_beard", "role": "elder_walk", "cargo": "none", "speed": 15.5, "pair": ""},
		{"archetype": "woman", "garment": "kosode", "tunic": CORAL, "accent": GOLD, "hat": "bun", "role": "stroller", "cargo": "none", "speed": 23.5, "pair": ""},
		{"archetype": "child", "garment": "jinbei", "tunic": MINT_TUNIC, "accent": WHITE, "hat": "twin_bun", "role": "child_run", "cargo": "none", "speed": 30.5, "pair": "", "prop": "pinwheel"},
		{"archetype": "man", "garment": "ronin_cloak", "tunic": SLATE, "accent": VERMILION, "hat": "kasa", "role": "messenger", "cargo": "scroll", "speed": 26.5, "pair": ""},
		{"archetype": "woman", "garment": "furisode", "tunic": PLUM, "accent": GOLD, "hat": "hairpin", "role": "stroller", "cargo": "none", "speed": 22.0, "pair": ""},
		{"archetype": "elder", "garment": "haori_elder", "tunic": BROWN, "accent": WHITE, "hat": "elder_bun", "role": "elder_walk", "cargo": "none", "speed": 14.8, "pair": ""},
	]
	return PROFILES[idx % PROFILES.size()]


