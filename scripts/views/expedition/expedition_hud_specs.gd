extends RefCounted
## Material and typography constants shared by the battle HUD and report.

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")
const BAMBOO_TEX = preload("res://assets/ui/samurai/textures/bamboo_grain.png")
const PLAQUE_FONT: Font = UI.Typography.PLAQUE
const TOP_STRIP_INSET := 10.0
const STATUS_WIDTH := 364.0
const TOP_STRIP_HEIGHT := 48.0
const TOP_STRIP_BOTTOM := TOP_STRIP_INSET + TOP_STRIP_HEIGHT
const COMMAND_TRAY_HEIGHT := 49.0
const COMMAND_TRAY_WIDTH := 464.0
const COMMAND_TRAY_TOP := TOP_STRIP_BOTTOM + 4.0
const HUD_IVORY := Color("fff2d6")
const HUD_INK := Color("241c15")
const TRACK_INK := Color("564a3d")
static var WAVE_CN: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/battle_ui.json").data["expedition_hud_specs.wave_cn"])
