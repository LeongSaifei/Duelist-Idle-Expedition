extends RefCounted
## Character timbre, secondary material, pitch centre (Hz), rhythm, optional offensive animation.
const Foley := preload("res://scripts/views/shared/procedural_foley.gd")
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
	var rhythm: Array = RHYTHMS[profile[3]]
	var tempo := 1.0
	var pitch := 1.0
	var accent := 1
	match action:
		"attack2":
			tempo = 0.73
			pitch = 1.18
			accent = 0
		"attack4":
			tempo = 1.43
			pitch = 0.68
			rhythm = RHYTHMS["heavy"]
		"attack3":
			tempo = 1.32
			pitch = 0.80
			accent = 0
		"attack", "attack1":
			pass
		_:
			# Named skills resolve the character's motif with a separate, longer final accent.
			tempo = 1.25
			rhythm = rhythm.duplicate()
			rhythm.append([float(rhythm.back()[0]) + 0.094, 0.67, 0.88])
			if action in ["roll", "slide", "dash", "step_dash", "shadowstep", "vanish", "phase"]:
				tempo = 0.66
				pitch = 1.34
			elif action in ["block", "shield", "parry", "shell_guard", "drink", "heal", "drink_potion"]:
				tempo = 1.55
				pitch = 0.77
	var ending := ""
	if action.begins_with("impact_") and TIMBRES.has(action.trim_prefix("impact_")):
		ending = action.trim_prefix("impact_")
		rhythm = [[0, 0.92, 0.8]]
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
	var mix := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = (visual + action).hash()
	for i in rhythm.size():
		var event: Array = rhythm[i]
		var surface: String = profile[1] if i % 2 == accent else profile[0]
		if i == rhythm.size()-1 and not ending.is_empty():
			surface = ending
		var tone: Array = TIMBRES[surface]
		var offset := roundi(float(event[0]) * tempo * Foley.RATE)
		var count := ceili(4.2 / float(tone[2]) * Foley.RATE)
		mix.resize(maxi(mix.size(), offset + count))
		var frequency := float(profile[2]) * float(event[1]) * pitch
		var modulation := 0.0
		match surface:
			"growl", "gear": modulation = 53.0
			"arc": modulation = 86.0
			"voice", "bird", "ghost": modulation = 6.0
		var noise := 0.0
		for j in count:
			var t := float(j) / Foley.RATE
			var phase := TAU * frequency * (t + float(tone[3]) * (1.0 - exp(-20.0*t)) / 20.0)
			if modulation > 0:
				phase += 0.8*sin(TAU*modulation*t)
			noise = lerpf(noise, rng.randf_range(-1, 1), clampf(frequency / 2100, 0.12, 0.81))
			var resonator := 0.66*sin(phase) + 0.34*sin(phase*float(tone[0]))
			var env := minf(1, t / float(tone[4])) * exp(-float(tone[2])*t)
			env *= minf(1, float(count-j-1)/48)
			mix[offset+j] += 0.60 * float(event[2]) * env * lerpf(resonator, 1.8*noise, float(tone[1]))
	return Foley.make_wav(mix)
