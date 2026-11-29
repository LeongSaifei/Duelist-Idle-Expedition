extends RefCounted
## Material and typography constants shared by the battle HUD and report.

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Art = preload("res://scripts/battle_art/board_art_config.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")
const BAMBOO_TEX = preload("res://assets/ui/samurai/textures/bamboo_grain.png")
const PLAQUE_FONT: Font = UI.Typography.PLAQUE
const TOP_STRIP_INSET := 10.0
const BATTLE_HUD_WIDTH := 464.0
const TOP_STRIP_HEIGHT := 48.0
const TOP_STRIP_BOTTOM := TOP_STRIP_INSET + TOP_STRIP_HEIGHT
const HUD_IVORY := Color("fff2d6")
const HUD_INK := Color("241c15")
const TRACK_INK := Color("564a3d")

# Pigment for each battlefield recipe. The active lighting supplies the surface tint.
const BATTLE_PIGMENTS := {
	"art_shrine": Color("b08a5b"), "art_overgrown": Color("718358"),
	"art_spring_shrine": Color("c5818d"), "art_summer_grove": Color("60946b"),
	"art_autumn_court": Color("b46645"), "art_winter_shrine": Color("889fae"),
	"art_moonlit_shrine": Color("626d9a"), "art_mist_valley": Color("a28bb0"),
	"art_reed_marsh": Color("548b83"), "art_fungal_karst": Color("418d79"),
	"art_crystal_depths": Color("548cbb"), "art_frost_forest": Color("65a29d"),
	"art_snow_pass": Color("819fbf"), "art_basalt_rift": Color("8c6258"),
	"art_ashen_fortress": Color("907179"), "art_river_sanctuary": Color("749b91"),
	"art_crescent_dunes": Color("c39756"), "art_tide_pools": Color("5395ae"),
	"art_cinder_caldera": Color("b16843"), "art_wind_steppe": Color("91a46c"),
	"art_salt_pan": Color("a7ad9d"), "art_shingle_inlet": Color("85969a"),
	"art_obsidian_flow": Color("716886"), "art_hay_meadow": Color("bf9d53"),
	"art_lotus_backwater": Color("789765"), "art_fossil_quarry": Color("ae9079"),
	"art_paper_yard": Color("b6a094"), "art_tea_terraces": Color("809b58"),
	"art_glacial_cirque": Color("76a9bd"), "art_kiln_yard": Color("b57760"),
}


static func battle_palette(map_data: Dictionary) -> Dictionary:
	var art := Art.settings(map_data)
	var render: Dictionary = Art.Library.recipe(art.theme).get("render", {})
	var profile: String = art.effects.profile
	var lighting: Dictionary = render.get("lighting", {}).get(profile, {})
	var ambient := Color.from_string(lighting.get("ambient", ""), Color("e9dfcf"))
	var key := Color.from_string(lighting.get("key", ""), Color("ffdeaf"))
	var pigment: Color = BATTLE_PIGMENTS.get(art.theme, ambient)
	var tone := pigment.lerp(ambient.lerp(key, 0.25), 0.18)
	var dark: bool = profile == "night" or bool(render.get("cave_haze", false))
	var paper := Color("25272b").lerp(tone.darkened(0.61), 0.72) if dark else Color("fff8eb").lerp(tone.lightened(0.48), 0.48)
	var ink := Color("f9f3e8").lerp(tone.lightened(0.60), 0.14) if dark else Color("251e19").lerp(tone.darkened(0.54), 0.27)
	return {
		"dark": dark,
		"bg": Color(paper, 0.95),
		"ink": ink,
		"muted": ink.lerp(paper, 0.36),
		"accent": tone.lightened(0.38) if dark else tone.darkened(0.32),
		"hover": Color(paper.lerp(tone, 0.18), 0.88),
		"chip_active": Color(paper.lerp(tone, 0.27), 0.94),
		"washi_tint": Color(paper.lightened(0.43), 0.12 if dark else 0.30),
		"top_hi": Color(paper.lightened(0.5), 0.34 if dark else 0.82),
		"bottom_shade": Color(paper.darkened(0.52), 0.34 if dark else 0.22),
		"shadow": Color(tone.darkened(0.82), 0.42 if dark else 0.20),
	}
