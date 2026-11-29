extends RefCounted
## Shared presentation constants for this surface.


const ARRIVAL_LIFE := .48
const MIN_ZOOM := 0.65
const MAX_ZOOM := 3.0
const HOME_ZOOM := 2.25
const FALLBACK_RED := Color("b4553f")
const FALLBACK_BLUE := Color("4a6f8c")
const BAR_ALLY := Color("78b58a")
const BAR_ENEMY := Color("80a9c0")
const BAR_MID := Color("d6a354")
const BAR_LOW := Color("c76551")
const HIT_BAR_SECONDS := 1.2
const BAR_BACK := Color("252c2b")
const BAR_FRAME := Color("605446")
const POPUP_STAGGER := [-38.0, 34.0, -18.0, 44.0, 14.0, -30.0]
const POPUP_Y_STAGGER := [0.0, -16.0, -32.0, -9.0, -25.0, -40.0]
const MAX_POPUPS := 6
const ATTACK_CANDIDATES: Array[StringName] = [&"attack1", &"attack2", &"attack3", &"attack4", &"attack"]
const FLASH_LIFE := 0.16
const FIGURE_CELLS := 1.07
const AUTHORED_BODY_RULER := 50.0
const VISUAL_CELLS_DEFAULT := 1.0
const BOSS_FRAME := Color("b7995c")
const ATTACK_MIN_HOLD := 0.30

# Vertical ground steps, in equal portions of one cell. Unlisted runners hold idle.
const SHORT_STEPS := {
	"Humans/Assassin/Assassin": [1, 5],
	"Humans/Assassin/Duelist": [0, 2, 3, 2],
	"Humans/Assassin/PhantomThief": [0, 2, 3, 2],
	"Humans/Assassin/Poisoner": [0, 2, 3, 2],
	"Humans/Assassin/Rogue": [3, 7],
	"Humans/Assassin/ShadowBlade": [0, 2, 3, 2],
	"Humans/Assassin/Shinobi": [0, 2, 3, 2],
	"Humans/Knight/Banneret": [0, 2, 3, 2],
	"Humans/Knight/Bulwark": [2, 5],
	"Humans/Knight/Cavalry": [2, 6],
	"Humans/Knight/Commander": [2, 6],
	"Humans/Knight/Crusader": [0, 2, 3, 2],
	"Humans/Knight/Guardian": [0, 2, 3, 2],
	"Humans/Knight/Inquisitor": [0, 2, 3, 2],
	"Humans/Knight/Paladin": [3, 7],
	"Humans/Monk/DrunkenFist": [0, 2, 3, 2],
	"Humans/Monk/IronFist": [0, 2, 3, 2],
	"Humans/Monk/TigerClaw": [0, 2, 3, 2],
	"Humans/Ranger/Cannoneer": [0, 2, 3, 2],
	"Humans/Ranger/Falconer": [0, 2, 3, 2],
	"Humans/Ranger/Marksman": [2, 6],
	"Humans/Ranger/Sharpshooter": [0, 2, 3, 2],
	"Humans/Ranger/Skirmisher": [3, 7],
	"Humans/Ranger/Trapper": [0, 2, 3, 2],
	"Humans/Ranger/Windrunner": [0, 2, 3, 2],
	"Humans/Samurai/Berserker": [0, 4],
	"Humans/Samurai/Blademaster": [1, 5],
	"Humans/Samurai/Executioner": [3, 7],
	"Humans/Samurai/Kensei": [0, 2, 3, 2],
	"Humans/Samurai/Ronin": [0, 2, 3, 2],
	"Humans/Samurai/Spellblade": [0, 2, 3, 2],
	"Humans/Samurai/SwordSaint": [3, 7],
	"Humans/Samurai/Warlord": [2, 6],
	"Humans/Warlock/Necromancer": [1, 5],
	"Humans/Warlock/Sorcerer": [2, 6],
}
