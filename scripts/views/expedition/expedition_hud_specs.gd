extends RefCounted
## Material and typography constants shared by the battle HUD and report.

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")
const BAMBOO_TEX = preload("res://assets/ui/samurai/textures/bamboo_grain.png")
const PLAQUE_FONT: Font = UI.Typography.PLAQUE
const HUD_IVORY := Color("fff2d6")
const HUD_INK := Color("241c15")
const TRACK_INK := Color("564a3d")
const WAVE_CN := ["壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖", "拾"]
