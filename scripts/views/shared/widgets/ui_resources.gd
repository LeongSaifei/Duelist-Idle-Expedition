class_name UIResources
extends RefCounted
## Unified Resource Presentation Registry (single source of truth for view-layer resource display).
## Strictly derived from `Glossary` (names, order, tips), `UIIcons` (symbols & dual-surface textures),
## and `CopyFormat` (compact/exact number formatting) — zero copy-pasted resource lists across views.

const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Icons = preload("res://scripts/views/shared/icons/ui_icons.gd")

static var ORDER: Array[String] = Glossary.RESOURCE_ORDER
const BASE_KEYS := {"gold": true, "wood": true}

## Canonical mineral pigment colors on light washi paper.
const PAPER_COLORS := {
	"gold": Color("a56632"),
	"wood": Color("3c7865"),
	"iron": Color("454a52"),
	"hide": Color("8f5c3a"),
	"dust": Color("5f4b78"),
	"ash": Color("4e5e56"),
	"amber": Color("a56632"),
	"metals": Color("3f5a72"),
}

## Warm mineral halo accents for watercolor washes / wooden plaques (e.g. OfflineReceipt).
const HALO_COLORS := {
	"gold": Color("d6a03b"),
	"wood": Color("6c8a56"),
	"iron": Color("657485"),
	"hide": Color("b3714e"),
	"dust": Color("866ba1"),
	"ash": Color("798d7c"),
	"amber": Color("d48e39"),
	"metals": Color("3f8c8a"),
}

## Deep emphasis mineral ink accents for highlighted hero amounts (gold / mithril).
const EMPHASIS_INK := {
	"gold": Color("7a4814"),
	"metals": Color("215b5e"),
}

const COLOR_GROUP := {
	"gold": "gold",
	"wood": "wood",
	"iron": "iron",
	"hide": "wood",
	"dust": "metals",
	"ash": "iron",
	"amber": "gold",
	"metals": "metals",
}

static var _cached_entries: Array[Dictionary] = []


static func display_name(key: String) -> String:
	return Glossary.resource_name(key)


static func short_tip(key: String) -> String:
	return String(Glossary.RESOURCE_SHORT_TIPS.get(key, Glossary.resource_name(key)))


static func symbol(key: String) -> String:
	return Icons.resource_symbol(key)


static func icon(key: String, surface: StringName = &"light") -> Texture2D:
	return Icons.resource(key, surface)


static func is_base(key: String) -> bool:
	return BASE_KEYS.has(key)


static func color(key: String, context: StringName = &"paper") -> Color:
	match context:
		&"halo":
			return HALO_COLORS.get(key, HALO_COLORS.gold)
		&"emphasis":
			return EMPHASIS_INK.get(key, PAPER_COLORS.get(key, Color("342b22")))
		&"sky":
			return Color("f6efe0")
		_:
			return PAPER_COLORS.get(key, Color("342b22"))


static func compact(value: int) -> String:
	return CopyFormat.amount_compact(value)


static func exact(value: int) -> String:
	return CopyFormat.amount_exact(value)


## Canonical ordered list of resource descriptors ({key, name, icon, tip, color, is_base}) derived from Glossary.
static func entries() -> Array[Dictionary]:
	if _cached_entries.is_empty():
		for key: String in ORDER:
			_cached_entries.append({
				"key": key,
				"name": display_name(key),
				"icon": symbol(key),
				"tip": short_tip(key),
				"color": String(COLOR_GROUP.get(key, "iron")),
				"is_base": is_base(key),
			})
	return _cached_entries


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cached_entries.clear()
