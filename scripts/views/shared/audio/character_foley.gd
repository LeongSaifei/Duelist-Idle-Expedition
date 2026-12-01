extends RefCounted
## Character timbre, secondary material, pitch centre (Hz), rhythm, optional offensive animation.
const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const PROFILES := {
	"Humans/Alchemist/Bapper": ["gear", "boom", 350, "scatter"],
	"Humans/Alchemist/MadChemist": ["glass", "acid", 835, "scatter"],
	"Humans/Alchemist/PlagueDoctor": ["glass", "water", 855, "echo"],
	"Humans/Alchemist/Pyromaniac": ["flame", "air", 155, "swell", "fire_wave"],
	"Humans/Alchemist/Toxicologist": ["glass", "steam", 690, "drag", "toss"],
	"Humans/Assassin/Assassin": ["edge", "silk", 1020, "double"],
	"Humans/Assassin/Duelist": ["steel", "bell", 1260, "counter"],
	"Humans/Assassin/Nightstalker": ["ghost", "edge", 995, "vanish", "shadowstep"],
	"Humans/Assassin/PhantomThief": ["silk", "air", 630, "vanish"],
	"Humans/Assassin/Poisoner": ["air", "acid", 855, "sting"],
	"Humans/Assassin/Rogue": ["hide", "edge", 450, "counter", "roll"],
	"Humans/Assassin/ShadowBlade": ["silk", "edge", 710, "echo"],
	"Humans/Assassin/Shinobi": ["steel", "air", 1230, "scatter", "shurikenthrow"],
	"Humans/Knight/Banneret": ["horn", "silk", 390, "call"],
	"Humans/Knight/Bulwark": ["plate", "steel", 275, "counter"],
	"Humans/Knight/Cavalry": ["hoof", "edge", 185, "gallop"],
	"Humans/Knight/Commander": ["horn", "steel", 345, "call"],
	"Humans/Knight/Crusader": ["bell", "edge", 531, "double"],
	"Humans/Knight/Guardian": ["plate", "chain", 337, "seal"],
	"Humans/Knight/Inquisitor": ["bell", "glass", 610, "seal", "silence_cast"],
	"Humans/Knight/Paladin": ["plate", "bell", 440, "seal"],
	"Humans/Monk/DrunkenFist": ["water", "drum", 285, "gallop"],
	"Humans/Monk/IronFist": ["drum", "hide", 145, "double"],
	"Humans/Monk/TigerClaw": ["growl", "hide", 350, "double", "pounce"],
	"Humans/Monk/WindDancer": ["air", "silk", 770, "swirl"],
	"Humans/Monk/ZenMaster": ["bell", "drum", 409, "seal"],
	"Humans/Ranger/Ballista": ["string", "wood", 160, "heavy"],
	"Humans/Ranger/Cannoneer": ["gear", "boom", 125, "heavy"],
	"Humans/Ranger/Falconer": ["string", "bird", 635, "call", "attack_bow"],
	"Humans/Ranger/Marksman": ["string", "air", 470, "sting"],
	"Humans/Ranger/Sharpshooter": ["gear", "string", 396, "sting"],
	"Humans/Ranger/Skirmisher": ["wood", "air", 390, "sting"],
	"Humans/Ranger/Trapper": ["gear", "string", 690, "snap"],
	"Humans/Ranger/Windrunner": ["air", "string", 660, "triple"],
	"Humans/Samurai/Berserker": ["edge", "drum", 285, "triple"],
	"Humans/Samurai/Blademaster": ["steel", "edge", 725, "swirl"],
	"Humans/Samurai/Executioner": ["drum", "edge", 147, "heavy", "attack4"],
	"Humans/Samurai/Kensei": ["stone", "steel", 246, "heavy"],
	"Humans/Samurai/Ronin": ["silk", "steel", 930, "sting"],
	"Humans/Samurai/Spellblade": ["edge", "arc", 590, "echo"],
	"Humans/Samurai/SwordSaint": ["air", "steel", 1030, "vanish"],
	"Humans/Samurai/Warlord": ["horn", "drum", 240, "heavy"],
	"Humans/Warlock/Archon": ["glass", "rune", 695, "seal"],
	"Humans/Warlock/Chronomancer": ["clock", "glass", 780, "reverse"],
	"Humans/Warlock/Electromancer": ["arc", "boom", 955, "snap"],
	"Humans/Warlock/Evoker": ["rune", "boom", 310, "swell"],
	"Humans/Warlock/Necromancer": ["bone", "ghost", 265, "echo"],
	"Humans/Warlock/Pyromancer": ["flame", "stone", 225, "heavy"],
	"Humans/Warlock/Sorcerer": ["rune", "bell", 735, "call"],
	"Humans/Warlock/Warlock": ["ghost", "rune", 365, "seal"],
	"Monsters/Abyssal/AnglerCultist": ["bell", "water", 530, "sting", "flash_blind"],
	"Monsters/Abyssal/BarnacleGolem": ["shell", "stone", 169, "heavy"],
	"Monsters/Abyssal/CrabBrute": ["shell", "stone", 260, "double"],
	"Monsters/Abyssal/DeepseaHunter": ["water", "shell", 490, "sting", "waterdash"],
	"Monsters/Abyssal/DrownedCaptain": ["chain", "water", 305, "drag", "ghost_anchor"],
	"Monsters/Abyssal/Krakenspawn": ["water", "acid", 308, "scatter", "ink"],
	"Monsters/Abyssal/Siren": ["voice", "water", 720, "call", "charm_song"],
	"Monsters/Abyssal/TideCaller": ["water", "horn", 239, "swell", "wave"],
	"Monsters/Clockwork/ClockworkKing": ["gear", "arc", 276, "triple", "overload"],
	"Monsters/Clockwork/ClockworkSniper": ["clock", "arc", 1030, "sting"],
	"Monsters/Clockwork/FlameAutomaton": ["gear", "flame", 223, "swell", "spew"],
	"Monsters/Clockwork/GearProwler": ["clock", "hoof", 350, "gallop", "pounce"],
	"Monsters/Clockwork/SawbladeScamp": ["gear", "steel", 440, "swirl", "charge"],
	"Monsters/Clockwork/ShieldDrone": ["arc", "plate", 695, "seal"],
	"Monsters/Clockwork/SteamGoliath": ["steam", "drum", 166, "heavy", "steam_burst"],
	"Monsters/Clockwork/TeslaCore": ["arc", "gear", 805, "triple", "overload_pulse"],
	"Monsters/Inferno/BrimstoneDemon": ["edge", "flame", 318, "heavy"],
	"Monsters/Inferno/FireImp": ["flame", "wood", 545, "triple"],
	"Monsters/Inferno/FlameDancer": ["flame", "hide", 570, "snap", "whippull"],
	"Monsters/Inferno/Hellhound": ["growl", "flame", 146, "swell", "flame_breath"],
	"Monsters/Inferno/MagmaColossus": ["stone", "flame", 130, "swell", "eruption"],
	"Monsters/Inferno/PitLord": ["flame", "boom", 105, "scatter", "rain_of_fire"],
	"Monsters/Swamp/Basilisk": ["stone", "ghost", 335, "seal"],
	"Monsters/Swamp/BogHag": ["glass", "acid", 485, "snap", "spore"],
	"Monsters/Swamp/Bomber": ["gear", "boom", 270, "snap", "bomb"],
	"Monsters/Swamp/Divider": ["acid", "hide", 315, "double"],
	"Monsters/Swamp/FungalGiant": ["wood", "air", 195, "swell", "spore_aura"],
	"Monsters/Swamp/Hydra": ["growl", "acid", 230, "triple"],
	"Monsters/Swamp/Infiltrator": ["hide", "edge", 745, "sting"],
	"Monsters/Swamp/MireFiend": ["water", "stone", 178, "drag"],
	"Monsters/Swamp/Shaman": ["wood", "rune", 465, "swirl", "spore"],
	"Monsters/Undead/Abomination": ["chain", "hide", 214, "drag"],
	"Monsters/Undead/Banshee": ["voice", "ghost", 895, "swell"],
	"Monsters/Undead/BladeCaller": ["rune", "steel", 870, "triple"],
	"Monsters/Undead/BoneReaper": ["bone", "edge", 570, "swirl", "spin"],
	"Monsters/Undead/DreadKnight": ["plate", "ghost", 203, "heavy"],
	"Monsters/Undead/GraveDigger": ["iron", "stone", 275, "heavy", "tomb_place"],
	"Monsters/Undead/Lich": ["ice", "air", 935, "scatter", "frost_cast"],
	"Monsters/Undead/Scout": ["bone", "air", 670, "double"],
	"Monsters/Undead/Wraith": ["ghost", "voice", 515, "vanish", "phase"],
	"Monsters/Void/AbyssTentacle": ["water", "hide", 197, "snap"],
	"Monsters/Void/AstralDevourer": ["ghost", "boom", 136, "reverse"],
	"Monsters/Void/Colossus": ["stone", "boom", 119, "heavy"],
	"Monsters/Void/CosmicWeaver": ["rune", "string", 625, "swirl", "gravity_net"],
	"Monsters/Void/RiftColossus": ["stone", "rune", 161, "heavy", "rift_open"],
	"Monsters/Void/RiftStalker": ["edge", "ghost", 835, "double"],
	"Monsters/Void/Trickster": ["wood", "ghost", 455, "reverse"],
	"Monsters/Void/VoidBehemoth": ["ghost", "stone", 109, "reverse", "blackhole"],
	"Monsters/Void/VoidLarva": ["acid", "ghost", 340, "sting", "infest"],
	"Monsters/Void/VoidMage": ["ghost", "acid", 490, "echo", "poison"],
}

## Relative onset, pitch ratio and strength for each gesture.
const RHYTHMS := {
	"double": [[0,1,1],[0.081,1.34,0.86]],
	"triple": [[0,1,0.85],[0.057,1.17,0.72],[0.12,1.48,1]],
	"scatter": [[0,1,1],[0.032,1.52,0.66],[0.093,0.79,0.88],[0.148,1.24,0.52]],
	"counter": [[0,1.3,0.69],[0.119,0.86,1]],
	"swell": [[0,0.72,0.75],[0.068,1,0.85],[0.14,1.22,1]],
	"vanish": [[0,1.28,0.85],[0.041,0.87,0.52],[0.158,1.63,0.41]],
	"sting": [[0,1,0.75],[0.047,1.68,1]],
	"echo": [[0,1,1],[0.089,0.99,0.69],[0.18,0.75,0.48]],
	"gallop": [[0,0.75,0.75],[0.045,1,1],[0.153,0.86,0.9]],
	"call": [[0,1,0.82],[0.101,1.50,1]],
	"seal": [[0,1.5,0.65],[0.054,1.25,0.76],[0.135,1,1]],
	"swirl": [[0,0.85,0.64],[0.047,1.1,0.82],[0.103,1.49,0.97],[0.167,1,0.63]],
	"heavy": [[0,1.52,0.70],[0.036,0.80,1],[0.128,0.65,0.54]],
	"snap": [[0,1,0.7],[0.025,1.73,1]],
	"reverse": [[0,1.45,0.42],[0.073,1.18,0.74],[0.15,0.87,1]],
	"drag": [[0,1,1],[0.051,0.83,0.80],[0.139,0.66,0.82]],
}

## Overtone ratio, noise mix, decay per second, pitch glide and attack time.
const TIMBRES := {
	"steel":[2.84,0.09,24,-0.08,0.002], "edge":[3.77,0.32,32,-0.17,0.003],
	"plate":[1.64,0.18,19,-0.06,0.002], "iron":[2.57,0.17,30,-0.09,0.003],
	"chain":[3.18,0.24,33,0.07,0.002], "bell":[2.68,0.02,10,0,0.003],
	"glass":[3.83,0.03,21,0.04,0.002], "ice":[4.37,0.17,25,0.22,0.004],
	"string":[2.01,0.10,29,-0.24,0.002], "wood":[2.45,0.20,53,-0.09,0.002],
	"bone":[3.41,0.26,62,0.10,0.002], "hoof":[1.65,0.36,48,-0.31,0.002],
	"stone":[1.51,0.44,32,-0.28,0.004], "shell":[2.29,0.26,40,-0.20,0.003],
	"silk":[1.87,0.85,35,0.48,0.014], "hide":[1.72,0.60,47,-0.35,0.004],
	"air":[2.9,0.80,23,-0.55,0.023], "steam":[3.3,0.90,15,0.39,0.019],
	"acid":[1.57,0.37,24,0.91,0.009], "water":[2.02,0.20,26,0.68,0.006],
	"flame":[1.48,0.73,16,0.62,0.015], "boom":[2.04,0.30,16,-0.65,0.003],
	"gear":[4.13,0.19,32,-0.11,0.003], "clock":[3.63,0.09,77,0,0.001],
	"drum":[1.79,0.14,19,-0.42,0.003], "arc":[4.43,0.24,26,-0.59,0.002],
	"rune":[1.51,0.03,14,0.26,0.016], "ghost":[1.014,0.16,13,-0.36,0.028],
	"growl":[1.46,0.36,16,-0.29,0.017], "bird":[2.04,0.07,23,0.74,0.011],
	"voice":[2.05,0.10,12,0.47,0.021], "horn":[2,0.08,14,-0.09,0.012],
}

static func offensive_animation(visual: String) -> StringName:
	var profile: Array = PROFILES.get(visual, [])
	return StringName(profile[4]) if profile.size() > 4 else &""

static func cue(visual: String, action: String) -> String:
	if not PROFILES.has(visual) or action.is_empty():
		return ""
	return "actor:%s:%s" % [visual, action]

static func render(visual: String, action: String) -> AudioStreamWAV:
	var profile: Array = PROFILES[visual]
	var rng := RandomNumberGenerator.new()
	rng.seed = (visual + ":" + action).hash()
	var mix := PackedFloat32Array()
	var base_pitch := float(profile[2]) * rng.randf_range(0.97, 1.03)

	# Dedicated tactile physical impact synthesis for all projectile/skill landings.
	if action.begins_with("impact_") and TIMBRES.has(action.trim_prefix("impact_")):
		var mat := action.trim_prefix("impact_")
		_render_impact_material(mix, mat, base_pitch, rng)
		return Foley.make_wav(mix)

	var rhythm: Array = RHYTHMS[profile[3]]
	var tempo := 1.0
	var pitch := 1.0
	var accent := 1
	match action:
		"attack2":
			tempo = 0.78
			pitch = 1.14
			accent = 0
		"attack4":
			tempo = 1.32
			pitch = 0.74
			rhythm = RHYTHMS["heavy"]
		"attack3":
			tempo = 1.22
			pitch = 0.84
			accent = 0
		"attack", "attack1":
			pass
		_:
			tempo = 1.18
			rhythm = rhythm.duplicate()
			rhythm.append([float(rhythm.back()[0]) + 0.088, 0.74, 0.90])
			if action in ["roll", "slide", "dash", "step_dash", "shadowstep", "vanish", "phase"]:
				tempo = 0.68
				pitch = 1.28
			elif action in ["block", "shield", "parry", "shell_guard", "drink", "heal", "drink_potion"]:
				tempo = 1.42
				pitch = 0.82
	var ending := ""
	match action:
		"frost_cast": ending = "ice"
		"flame_breath", "fire_wave", "spew": ending = "flame"
		"rain_of_fire", "eruption", "bomb": ending = "boom"
		"time_rewind": ending = "clock"
		"gravity_net", "blackhole", "rift_open": ending = "ghost"
		"ink", "toss", "spore", "spore_aura", "infest", "poison": ending = "acid"
		"charm_song", "flash_blind", "silence_cast": ending = "voice"
		"overload", "overload_pulse": ending = "arc"
		"shell_guard", "block": ending = "plate"
		"shurikenthrow", "spin", "whippull": ending = "edge"
		"wave", "waterdash", "drink", "drink_potion": ending = "water"
		"ghost_anchor": ending = "chain"
		"attack_bow": ending = "string"

	# Special unmistakable weapon release signatures for flagship ranged & melee archetypes.
	if visual == "Humans/Ranger/Cannoneer" and action in ["attack", "attack1"]:
		_add_cannon_fire(mix, 0, base_pitch * pitch, rng)
		return Foley.make_wav(mix)
	if visual == "Monsters/Clockwork/ClockworkSniper" and action in ["attack", "attack1"]:
		_add_rifle_shot(mix, 0, base_pitch * pitch, rng)
		return Foley.make_wav(mix)
	if visual == "Monsters/Clockwork/SteamGoliath" and action in ["attack", "attack1", "steam_burst"]:
		Foley.add_filtered_noise(mix, 0, 0.24, "hp", 2800.0, 1200.0, 1.3, 0.012, 11.0, 0.54, rng, 0.02)
		Foley.add_sub_thump(mix, roundi(0.03 * Foley.RATE), 0.24, 138.0, 44.0, 0.80, 13.0)
		Foley.add_modal_bank(mix, roundi(0.03 * Foley.RATE), 0.18, 420.0, [1.0, 1.78, 2.94], [0.46, 0.26, 0.14], [22.0, 38.0, 68.0], 0.44)
		return Foley.make_wav(mix)
	if visual == "Monsters/Clockwork/SawbladeScamp" and action in ["attack", "attack1", "charge"]:
		Foley.add_modal_bank(mix, 0, 0.20, 460.0 * pitch, [1.0, 2.02, 3.05, 4.12], [0.44, 0.30, 0.20, 0.12], [18.0, 26.0, 38.0, 56.0], 0.48, -0.24, 72.0, 0.85)
		Foley.add_filtered_noise(mix, 0, 0.18, "bp", 3100.0, 1800.0, 1.8, 0.005, 18.0, 0.46, rng, 0.08)
		return Foley.make_wav(mix)
	if visual == "Monsters/Inferno/MagmaColossus" and action in ["attack", "attack1", "eruption"]:
		Foley.add_sub_thump(mix, 0, 0.30, 122.0, 36.0, 0.86, 10.0)
		Foley.add_filtered_noise(mix, 0, 0.26, "lp", 920.0, 200.0, 0.9, 0.008, 11.0, 0.62, rng, 0.04)
		Foley.add_filtered_noise(mix, roundi(0.02 * Foley.RATE), 0.20, "hp", 2500.0, 1300.0, 1.4, 0.01, 18.0, 0.32, rng, 0.09)
		return Foley.make_wav(mix)
	if visual == "Humans/Samurai/SwordSaint" and action in ["attack1", "attack2", "attack3"]:
		Foley.add_filtered_noise(mix, 0, 0.13, "hp", 3600.0 * pitch, 1400.0, 1.4, 0.002, 32.0, 0.56, rng)
		Foley.add_modal_bank(mix, 0, 0.22, 1320.0 * pitch, [1.0, 1.94, 3.18, 4.72], [0.46, 0.26, 0.16, 0.08], [22.0, 36.0, 58.0, 92.0], 0.44, -0.14)
		return Foley.make_wav(mix)

	# Keep ordinary basic attacks tight and crisp (max 2 gestures) so rapid volleys never sound melodic/beepy.
	var limit := rhythm.size()
	if action in ["attack", "attack1", "attack2"] and limit > 2:
		limit = 2

	for i in limit:
		var event: Array = rhythm[i]
		var surface: String = profile[1] if i % 2 == accent else profile[0]
		if i == limit - 1 and not ending.is_empty():
			surface = ending
		var onset := roundi(float(event[0]) * tempo * 0.72 * Foley.RATE)
		var freq := clampf(base_pitch * float(event[1]) * pitch, 85.0, 1800.0)
		var strength := float(event[2]) * (0.85 if i == 0 else 0.72)
		_render_release_layer(mix, onset, surface, freq, strength, rng)
	return Foley.make_wav(mix)


static func _add_cannon_fire(mix: PackedFloat32Array, onset: int, base_hz: float, rng: RandomNumberGenerator) -> void:
	# Mechanical iron breech click -> heavy black-powder cannon boom -> swirling smoke tail
	Foley.add_modal_bank(mix, onset, 0.04, 880.0, [1.0, 2.55], [0.42, 0.22], [110.0, 180.0], 0.30)
	Foley.add_filtered_noise(mix, onset + roundi(0.008 * Foley.RATE), 0.055, "hp", 2200.0, 720.0, 0.9, 0.001, 72.0, 0.62, rng, 0.06)
	Foley.add_sub_thump(mix, onset + roundi(0.008 * Foley.RATE), 0.30, clampf(base_hz * 1.15, 118.0, 165.0), 38.0, 0.88, 10.5)
	Foley.add_filtered_noise(mix, onset + roundi(0.014 * Foley.RATE), 0.28, "lp", 980.0, 180.0, 0.85, 0.006, 10.0, 0.64, rng, 0.015)


static func _add_rifle_shot(mix: PackedFloat32Array, onset: int, base_hz: float, rng: RandomNumberGenerator) -> void:
	# Brass escapement tick -> sharp supersonic rifle crack -> zipping tracer overtone
	Foley.add_modal_bank(mix, onset, 0.03, 1850.0, [1.0, 2.42], [0.45, 0.25], [140.0, 220.0], 0.32)
	var shot_at := onset + roundi(0.010 * Foley.RATE)
	Foley.add_filtered_noise(mix, shot_at, 0.065, "hp", 3400.0, 1100.0, 1.0, 0.001, 68.0, 0.72, rng, 0.08)
	Foley.add_sub_thump(mix, shot_at, 0.12, 235.0, 74.0, 0.62, 32.0)
	Foley.add_modal_bank(mix, shot_at + roundi(0.004 * Foley.RATE), 0.14, clampf(base_hz * 1.1, 780.0, 1450.0), [1.0, 2.74], [0.36, 0.18], [32.0, 56.0], 0.34, 0.22)


static func _render_release_layer(mix: PackedFloat32Array, onset: int, surface: String, freq: float, gain: float, rng: RandomNumberGenerator) -> void:
	match surface:
		"string":
			# Bowstring twang + crisp arrow fletch whoosh
			Foley.add_modal_bank(mix, onset, 0.14, clampf(freq * 0.62, 165.0, 420.0), [1.0, 2.01, 3.04, 4.08], [0.54, 0.28, 0.14, 0.06], [26.0, 48.0, 82.0, 130.0], gain * 0.58, 0.18)
			Foley.add_filtered_noise(mix, onset + roundi(0.006 * Foley.RATE), 0.11, "bp", 2600.0, 920.0, 1.8, 0.005, 32.0, gain * 0.48, rng)
		"wood":
			# Spear/staff flick + crisp hardwood knock
			Foley.add_modal_bank(mix, onset, 0.10, clampf(freq * 0.85, 220.0, 580.0), [1.0, 2.38, 4.12], [0.56, 0.28, 0.14], [46.0, 90.0, 150.0], gain * 0.54, 0.10)
			Foley.add_filtered_noise(mix, onset, 0.095, "bp", 1500.0, 620.0, 1.4, 0.006, 30.0, gain * 0.42, rng)
		"steel", "edge":
			# Sharp shuriken/blade zip + steel sheen
			Foley.add_filtered_noise(mix, onset, 0.11, "hp", 2800.0, 1250.0, 1.3, 0.003, 38.0, gain * 0.50, rng)
			Foley.add_modal_bank(mix, onset, 0.16, clampf(freq * 1.25, 680.0, 1950.0), [1.0, 1.84, 2.96, 4.45], [0.42, 0.26, 0.18, 0.10], [28.0, 44.0, 68.0, 105.0], gain * 0.46, -0.10)
		"plate", "iron", "chain":
			# Metallic clank / anchor chain rattle
			Foley.add_sub_thump(mix, onset, 0.09, 190.0, 76.0, gain * 0.42, 34.0)
			Foley.add_modal_bank(mix, onset, 0.17, clampf(freq * 1.15, 380.0, 1250.0), [1.0, 1.66, 2.58, 3.92], [0.46, 0.28, 0.18, 0.10], [24.0, 38.0, 60.0, 92.0], gain * 0.52, -0.05)
			Foley.add_filtered_noise(mix, onset, 0.05, "bp", 2400.0, 1100.0, 1.6, 0.002, 85.0, gain * 0.36, rng, 0.05 if surface == "chain" else 0.0)
		"gear", "clock":
			# Crisp brass escapement click + spring release
			Foley.add_modal_bank(mix, onset, 0.09, clampf(freq * 1.45, 580.0, 1850.0), [1.0, 2.12, 3.64, 5.18], [0.44, 0.28, 0.18, 0.10], [52.0, 84.0, 125.0, 175.0], gain * 0.54, 0.04)
			Foley.add_filtered_noise(mix, onset, 0.036, "hp", 3100.0, 1500.0, 1.5, 0.001, 120.0, gain * 0.40, rng, 0.06)
		"boom":
			# Heavy launch blast / mortar thump
			Foley.add_sub_thump(mix, onset, 0.24, clampf(freq * 0.9, 115.0, 175.0), 42.0, gain * 0.78, 12.5)
			Foley.add_filtered_noise(mix, onset, 0.22, "lp", 950.0, 200.0, 0.9, 0.004, 13.0, gain * 0.56, rng, 0.02)
		"flame":
			# Fiery cast whoosh + ember crackle
			Foley.add_sub_thump(mix, onset, 0.15, 165.0, 62.0, gain * 0.36, 18.0)
			Foley.add_filtered_noise(mix, onset, 0.22, "bp", 420.0, 1280.0, 1.1, 0.018, 13.5, gain * 0.62, rng, 0.02)
			Foley.add_filtered_noise(mix, onset + roundi(0.02 * Foley.RATE), 0.15, "hp", 2600.0, 1400.0, 1.5, 0.008, 22.0, gain * 0.26, rng, 0.05)
		"ice":
			# Crystalline frost lance shimmer + cold snap
			Foley.add_filtered_noise(mix, onset, 0.13, "hp", 3400.0, 1800.0, 1.4, 0.004, 28.0, gain * 0.42, rng, 0.06)
			Foley.add_modal_bank(mix, onset, 0.19, clampf(freq * 1.55, 1100.0, 2400.0), [1.0, 2.38, 3.85], [0.46, 0.28, 0.16], [22.0, 40.0, 68.0], gain * 0.48, -0.12)
		"arc":
			# High-voltage electric discharge crack + plasma snap
			Foley.add_filtered_noise(mix, onset, 0.14, "bp", 3800.0, 1200.0, 1.8, 0.001, 28.0, gain * 0.58, rng, 0.11)
			Foley.add_modal_bank(mix, onset, 0.13, clampf(freq * 0.85, 360.0, 1200.0), [1.0, 2.65, 4.38], [0.42, 0.24, 0.14], [32.0, 52.0, 82.0], gain * 0.38, 0.38, 92.0, 0.95)
		"glass", "acid":
			# Bottle lob whoosh + subtle glass clink / liquid slosh
			Foley.add_filtered_noise(mix, onset, 0.13, "bp", 1350.0, 580.0, 1.5, 0.008, 24.0, gain * 0.48, rng)
			Foley.add_modal_bank(mix, onset, 0.13, clampf(freq * 1.45, 950.0, 2300.0), [1.0, 2.86, 4.92], [0.44, 0.26, 0.12], [28.0, 52.0, 88.0], gain * 0.40, -0.06)
		"water":
			# Swept liquid surge + resonant droplet chirp
			Foley.add_filtered_noise(mix, onset, 0.17, "bp", 680.0, 1850.0, 1.5, 0.012, 18.0, gain * 0.54, rng)
			Foley.add_modal_bank(mix, onset + roundi(0.012 * Foley.RATE), 0.15, clampf(freq * 1.1, 340.0, 980.0), [1.0, 2.04], [0.54, 0.22], [22.0, 44.0], gain * 0.42, -0.35)
		"bell", "rune":
			# Restrained Japanese temple chime / arcane seal bloom
			Foley.add_modal_bank(mix, onset, 0.28, clampf(freq * 0.95, 320.0, 1250.0), [1.0, 2.0, 2.76, 4.06], [0.50, 0.26, 0.14, 0.08], [11.0, 20.0, 34.0, 54.0], gain * 0.52, -0.04 if surface == "rune" else 0.0, 5.5 if surface == "rune" else 0.0, 0.12 if surface == "rune" else 0.0, 0.005)
			Foley.add_filtered_noise(mix, onset, 0.11, "bp", 1900.0, 950.0, 1.8, 0.008, 28.0, gain * 0.22, rng)
		"ghost", "voice":
			# Ethereal resonant sigh / siren harmonic swell
			Foley.add_filtered_noise(mix, onset, 0.22, "bp", 920.0, 440.0, 2.2, 0.025, 13.0, gain * 0.42, rng)
			Foley.add_modal_bank(mix, onset, 0.26, clampf(freq * 0.9, 240.0, 1150.0), [1.0, 1.50, 2.01, 2.99], [0.46, 0.24, 0.18, 0.08], [11.0, 18.0, 28.0, 44.0], gain * 0.44, 0.16 if surface == "ghost" else -0.18, 5.8, 0.18, 0.018)
		"air", "silk", "steam":
			# Crisp rushing air / silk flick / steam hiss
			var fc0 := 2200.0 if surface == "steam" else 1450.0
			var fc1 := 950.0 if surface == "steam" else 620.0
			Foley.add_filtered_noise(mix, onset, 0.16, "bp", fc0, fc1, 1.4, 0.012, 20.0, gain * 0.58, rng)
		"bird":
			# Crisp wing-flap whoosh + brief hawk cry overtone
			Foley.add_filtered_noise(mix, onset, 0.14, "bp", 780.0, 360.0, 1.2, 0.014, 22.0, gain * 0.50, rng)
			Foley.add_modal_bank(mix, onset + roundi(0.018 * Foley.RATE), 0.13, clampf(freq * 1.7, 920.0, 1850.0), [1.0, 2.02], [0.48, 0.18], [22.0, 44.0], gain * 0.34, -0.28, 7.0, 0.22, 0.010)
		"drum", "hoof", "stone", "shell", "hide", "bone", "horn", "growl":
			# Grounded physical percussion / body weight
			Foley.add_sub_thump(mix, onset, 0.16, clampf(freq * 0.65, 115.0, 240.0), 52.0, gain * 0.58, 22.0)
			Foley.add_modal_bank(mix, onset, 0.16, clampf(freq * 0.9, 180.0, 760.0), [1.0, 1.72, 2.86], [0.48, 0.24, 0.12], [26.0, 48.0, 84.0], gain * 0.44, 0.14, 48.0 if surface == "growl" else 0.0, 0.55 if surface == "growl" else 0.0)
			Foley.add_filtered_noise(mix, onset, 0.08, "bp", 1250.0, 480.0, 1.3, 0.004, 42.0, gain * 0.36, rng)
		_:
			Foley.add_modal_bank(mix, onset, 0.14, freq, [1.0, 2.2, 3.6], [0.5, 0.26, 0.12], [28.0, 52.0, 90.0], gain * 0.50)


static func _render_impact_material(mix: PackedFloat32Array, mat: String, base_hz: float, rng: RandomNumberGenerator) -> void:
	var tune := clampf(base_hz / 450.0, 0.72, 1.38)
	match mat:
		"wood":
			# Solid arrow/shaft thunk into target
			Foley.add_sub_thump(mix, 0, 0.09, 235.0 * tune, 96.0, 0.64, 42.0)
			Foley.add_modal_bank(mix, 0, 0.10, 520.0 * tune, [1.0, 2.24, 3.72], [0.48, 0.26, 0.14], [52.0, 98.0, 160.0], 0.46, 0.10)
			Foley.add_filtered_noise(mix, 0, 0.045, "bp", 2500.0 * tune, 980.0, 1.5, 0.001, 115.0, 0.48, rng)
		"iron", "steel", "edge", "chain", "gear":
			# Crisp metallic impact strike + damped plate/gear clank
			Foley.add_sub_thump(mix, 0, 0.11, 205.0 * tune, 76.0, 0.58, 34.0)
			Foley.add_filtered_noise(mix, 0, 0.052, "hp", 2800.0 * tune, 1250.0, 1.2, 0.001, 86.0, 0.56, rng, 0.05 if mat in ["chain", "gear"] else 0.0)
			Foley.add_modal_bank(mix, roundi(0.003 * Foley.RATE), 0.18, clampf(880.0 * tune, 540.0, 1650.0), [1.0, 1.64, 2.68, 4.12], [0.46, 0.28, 0.18, 0.10], [26.0, 42.0, 68.0, 105.0], 0.52, -0.05)
		"boom":
			# Heavy explosion / meteor / shell detonation
			Foley.add_filtered_noise(mix, 0, 0.05, "hp", 2000.0, 640.0, 0.9, 0.001, 72.0, 0.62, rng, 0.06)
			Foley.add_sub_thump(mix, 0, 0.32, 142.0 * tune, 38.0, 0.86, 10.0)
			Foley.add_filtered_noise(mix, roundi(0.008 * Foley.RATE), 0.34, "lp", 900.0 * tune, 175.0, 0.85, 0.006, 9.0, 0.68, rng, 0.02)
		"flame":
			# Fiery hit burst + roaring ember flare
			Foley.add_sub_thump(mix, 0, 0.18, 168.0 * tune, 58.0, 0.64, 18.0)
			Foley.add_filtered_noise(mix, 0, 0.22, "bp", 920.0 * tune, 260.0, 1.0, 0.003, 14.0, 0.64, rng, 0.03)
			Foley.add_filtered_noise(mix, roundi(0.022 * Foley.RATE), 0.16, "hp", 2600.0, 1300.0, 1.4, 0.008, 22.0, 0.34, rng, 0.07)
		"ice":
			# Crystalline shatter burst
			Foley.add_filtered_noise(mix, 0, 0.045, "hp", 3400.0, 1800.0, 1.3, 0.001, 105.0, 0.52, rng, 0.10)
			Foley.add_sub_thump(mix, 0, 0.09, 250.0, 108.0, 0.36, 36.0)
			for k in 4:
				var dt := roundi((0.004 + float(k) * 0.020) * Foley.RATE)
				var f := (1650.0 + float(k) * 560.0) * clampf(tune, 0.85, 1.2)
				Foley.add_modal_bank(mix, dt, 0.18, f, [1.0, 2.42, 3.92], [0.50, 0.26, 0.14], [24.0, 44.0, 76.0], 0.34 - float(k) * 0.04)
		"arc":
			# Electric discharge crackle + sharp zap impact
			Foley.add_sub_thump(mix, 0, 0.11, 210.0, 68.0, 0.50, 28.0)
			Foley.add_filtered_noise(mix, 0, 0.17, "bp", 4000.0, 1100.0, 1.9, 0.001, 24.0, 0.66, rng, 0.14)
			Foley.add_modal_bank(mix, 0, 0.14, 720.0 * tune, [1.0, 2.74, 4.52], [0.38, 0.22, 0.12], [28.0, 48.0, 82.0], 0.36, 0.42, 95.0, 1.1)
		"glass", "acid":
			# Glass flask shatter (staggered crystal pings) + wet sizzling poison splash!
			Foley.add_filtered_noise(mix, 0, 0.036, "hp", 3500.0, 1900.0, 1.3, 0.001, 115.0, 0.48, rng, 0.12)
			for k in 3:
				var dt := roundi((0.002 + float(k) * 0.018) * Foley.RATE)
				var f := (1950.0 + float(k) * 640.0) * clampf(tune, 0.85, 1.2)
				Foley.add_modal_bank(mix, dt, 0.15, f, [1.0, 2.86, 4.95], [0.46, 0.26, 0.12], [28.0, 52.0, 90.0], 0.32 - float(k) * 0.04)
			Foley.add_filtered_noise(mix, roundi(0.015 * Foley.RATE), 0.24, "bp", 2400.0, 900.0, 1.3, 0.010, 13.0, 0.50, rng, 0.04)
		"water":
			# Resonant water splash plunge + rising water droplets
			Foley.add_sub_thump(mix, 0, 0.12, 185.0, 68.0, 0.44, 24.0)
			Foley.add_filtered_noise(mix, 0, 0.22, "bp", 1650.0, 520.0, 1.2, 0.004, 15.0, 0.62, rng)
			for k in 3:
				var dt := roundi((0.018 + float(k) * 0.034) * Foley.RATE)
				var f := (520.0 + float(k) * 240.0) * clampf(tune, 0.85, 1.2)
				Foley.add_modal_bank(mix, dt, 0.12, f, [1.0, 2.02], [0.54, 0.20], [28.0, 54.0], 0.30, -0.45)
		"bell", "rune", "clock":
			# Authoritative seal/rune/clock impact: crisp strike + restrained warm Japanese chime
			Foley.add_sub_thump(mix, 0, 0.12, 195.0, 74.0, 0.46, 26.0)
			Foley.add_modal_bank(mix, 0, 0.26, clampf(620.0 * tune, 380.0, 1280.0), [1.0, 2.0, 2.76, 4.08], [0.50, 0.26, 0.16, 0.08], [12.0, 22.0, 38.0, 62.0], 0.50)
			Foley.add_filtered_noise(mix, 0, 0.045, "hp", 2800.0, 1300.0, 1.5, 0.001, 95.0, 0.32, rng)
		"ghost", "air":
			# Hollow spectral/sonic shockwave impact
			Foley.add_sub_thump(mix, 0, 0.16, 160.0, 52.0, 0.50, 18.0)
			Foley.add_filtered_noise(mix, 0, 0.22, "bp", 1350.0, 420.0, 1.8, 0.006, 14.0, 0.54, rng)
			Foley.add_modal_bank(mix, 0, 0.22, clampf(440.0 * tune, 260.0, 920.0), [1.0, 1.51, 2.02], [0.42, 0.24, 0.14], [14.0, 24.0, 42.0], 0.34, 0.22, 6.2, 0.24)
		"bird":
			# Talon strike + feather burst
			Foley.add_sub_thump(mix, 0, 0.09, 220.0, 88.0, 0.52, 36.0)
			Foley.add_filtered_noise(mix, 0, 0.12, "bp", 2200.0, 720.0, 1.4, 0.002, 26.0, 0.52, rng)
			Foley.add_modal_bank(mix, 0, 0.10, 1180.0 * tune, [1.0, 2.35], [0.36, 0.16], [34.0, 66.0], 0.32, -0.18)
		"stone":
			# Heavy stone/earth/colossus smash: deep sub-bass punch + gravel crunch
			Foley.add_sub_thump(mix, 0, 0.22, 146.0 * tune, 44.0, 0.82, 14.0)
			Foley.add_filtered_noise(mix, 0, 0.14, "bp", 1350.0 * tune, 340.0, 1.0, 0.002, 22.0, 0.60, rng, 0.05)
			Foley.add_modal_bank(mix, 0, 0.14, 340.0 * tune, [1.0, 1.62, 2.48], [0.46, 0.24, 0.12], [32.0, 56.0, 92.0], 0.42, 0.16)
		"drum", "hide":
			# Crisp martial palm/fist impact: tight chest thump + skin snap
			Foley.add_sub_thump(mix, 0, 0.14, 182.0 * tune, 58.0, 0.76, 22.0)
			Foley.add_filtered_noise(mix, 0, 0.048, "bp", 1750.0 * tune, 640.0, 1.3, 0.001, 88.0, 0.54, rng)
			Foley.add_modal_bank(mix, 0, 0.09, 310.0 * tune, [1.0, 1.88], [0.42, 0.18], [44.0, 82.0], 0.36, 0.12)
		"shell":
			# Crab pincer / chitinous shell crunch + wet snap
			Foley.add_modal_bank(mix, 0, 0.10, 860.0 * tune, [1.0, 2.28, 3.84], [0.52, 0.28, 0.14], [48.0, 86.0, 138.0], 0.56, 0.14)
			Foley.add_filtered_noise(mix, 0, 0.06, "hp", 2600.0 * tune, 1100.0, 1.4, 0.001, 78.0, 0.52, rng, 0.09)
			Foley.add_sub_thump(mix, 0, 0.09, 210.0, 86.0, 0.46, 36.0)
		"bone":
			# Sharp claw/fang tear + dry bone crack
			Foley.add_filtered_noise(mix, 0, 0.085, "hp", 2900.0 * tune, 1150.0, 1.3, 0.001, 52.0, 0.58, rng, 0.06)
			Foley.add_modal_bank(mix, 0, 0.09, 720.0 * tune, [1.0, 2.54, 4.18], [0.46, 0.26, 0.12], [58.0, 102.0, 160.0], 0.44, 0.10)
			Foley.add_sub_thump(mix, 0, 0.09, 225.0, 90.0, 0.48, 38.0)
		"steam":
			# Pressurized steam burst + heavy brass/iron punch
			Foley.add_sub_thump(mix, 0, 0.18, 165.0 * tune, 52.0, 0.72, 18.0)
			Foley.add_filtered_noise(mix, 0, 0.24, "hp", 3200.0, 1150.0, 1.2, 0.003, 13.0, 0.62, rng, 0.03)
			Foley.add_modal_bank(mix, 0, 0.15, 580.0 * tune, [1.0, 1.72, 2.84], [0.40, 0.22, 0.12], [28.0, 48.0, 82.0], 0.38)
		"plate":
			# Heavy armor plate slam
			Foley.add_sub_thump(mix, 0, 0.14, 178.0 * tune, 64.0, 0.64, 26.0)
			Foley.add_modal_bank(mix, 0, 0.18, 640.0 * tune, [1.0, 1.56, 2.46, 3.82], [0.48, 0.28, 0.18, 0.10], [24.0, 38.0, 62.0, 96.0], 0.54)
		_:
			Foley.add_sub_thump(mix, 0, 0.12, 190.0 * tune, 72.0, 0.56, 28.0)
			Foley.add_filtered_noise(mix, 0, 0.08, "bp", 1800.0, 680.0, 1.4, 0.002, 48.0, 0.44, rng)
			Foley.add_modal_bank(mix, 0, 0.14, 540.0 * tune, [1.0, 2.18, 3.56], [0.46, 0.24, 0.12], [28.0, 52.0, 88.0], 0.40)
