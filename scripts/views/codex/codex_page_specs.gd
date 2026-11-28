extends RefCounted
## Shared presentation constants for this surface.


const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
static var STAT_LABELS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex_page_specs.stat_labels"])
static var CLASS_NAMES: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex_page_specs.class_names"])
static var RETURN_LABELS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex_page_specs.return_labels"])
const VOLUME_CYCLE := CodexContract.VALID_VOLUMES
static var VOLUME_TABS := [
	{"id": CodexContract.VOLUME_MONSTERS, "label": GameText.codex_ui("codex_page_specs.volume_tabs.label"), "title": GameText.codex_ui("codex_page_specs.volume_tabs.title"), "tip": GameText.codex_ui("codex_page_specs.volume_tabs.tip"), "bg": Color("654c39")},
	{"id": CodexContract.VOLUME_HUMANS, "label": GameText.codex_ui("codex_page_specs.volume_tabs.label_2"), "title": GameText.codex_ui("codex_page_specs.volume_tabs.title_2"), "tip": GameText.codex_ui("codex_page_specs.volume_tabs.tip_2"), "bg": Color("4e5a63")},
	{"id": CodexContract.VOLUME_NEIGHBORS, "label": GameText.codex_ui("codex_page_specs.volume_tabs.label_3"), "title": GameText.codex_ui("codex_page_specs.volume_tabs.title_3"), "tip": GameText.codex_ui("codex_page_specs.volume_tabs.tip_3"), "bg": Color("5b614b")},
	{"id": CodexContract.VOLUME_ITEMS, "label": GameText.codex_ui("codex_page_specs.volume_tabs.label_4"), "title": GameText.codex_ui("codex_page_specs.volume_tabs.title_4"), "tip": GameText.codex_ui("codex_page_specs.volume_tabs.tip_4"), "bg": Color("7a5b3b")},
	{"id": CodexContract.VOLUME_REGIONS, "label": GameText.codex_ui("codex_page_specs.volume_tabs.label_5"), "title": GameText.codex_ui("codex_page_specs.volume_tabs.title_5"), "tip": GameText.codex_ui("codex_page_specs.volume_tabs.tip_5"), "bg": Color("3f5e5c")},
	{"id": CodexContract.VOLUME_ALMANAC, "label": GameText.codex_ui("codex_page_specs.volume_tabs.label_6"), "title": GameText.codex_ui("codex_page_specs.volume_tabs.title_6"), "tip": GameText.codex_ui("codex_page_specs.volume_tabs.tip_6"), "bg": Color("72493d")},
]

const BOOK_LEFT := 38.0
const BOOK_TOP := 24.0
const BOOK_RIGHT_MARGIN := 92.0
const BOOK_BOTTOM_MARGIN := 38.0
const SPINE_RATIO := 0.486
const PAGE_PAD_OUTER := 22.0
const PAGE_PAD_GUTTER := 24.0
const PAGE_PAD_TOP := 18.0
const PAGE_PAD_BOTTOM := 18.0
const CARD_GAP_H := 10
const CARD_GAP_V := 12
const MAX_ACTION_CHIPS := 3
const WHEEL_FLIP_COOLDOWN_MS := 220
