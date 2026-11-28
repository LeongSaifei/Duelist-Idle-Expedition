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
const ATTACK_CANDIDATES: Array[StringName] = [&"attack1", &"attack2", &"attack3", &"attack"]
const FLASH_LIFE := 0.16
const FIGURE_CELLS := 1.07
const AUTHORED_BODY_RULER := 50.0
const VISUAL_CELLS_DEFAULT := 1.0
const BOSS_FRAME := Color("b7995c")
const ATTACK_MIN_HOLD := 0.30
