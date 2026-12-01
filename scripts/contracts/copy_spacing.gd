@tool
extends RefCounted
## Typography shared by Glossary and CopyFormat without a circular dependency.

const GAP := "\u2004"
const LEVEL_TAG := "Lv"
const LEVEL_PREFIX := LEVEL_TAG + GAP
const LEGACY_GAP := "\u00b7"
const LEGACY_THIN_SPACE := "\u2009"
const EDGE_SPACES := " \t\r\n\u3000" + GAP
static var _legacy_pattern := RegEx.create_from_string("[\\t \\p{Zs}]*[" + LEGACY_GAP + LEGACY_THIN_SPACE + "][\\t \\p{Zs}]*")
static var _level_pattern := RegEx.create_from_string("\\[\\[level:(\\d+|%d|\\{[a-z_]+\\})\\]\\]")


static func inline_gap(size: int) -> int:
	return maxi(3, roundi(size * 0.25))


static func field_gap(size: int) -> int:
	return maxi(inline_gap(size) + 2, roundi(size * 0.5))


static func level(value: int) -> String:
	return LEVEL_PREFIX + str(maxi(0, value))


static func resolve_levels(text: String) -> String:
	return _level_pattern.sub(text, LEVEL_PREFIX + "$1", true) if text.contains("[[level:") else text


static func replace_legacy(text: String) -> String:
	return _legacy_pattern.sub(text, GAP, true) if text.contains(LEGACY_GAP) or text.contains(LEGACY_THIN_SPACE) else text


static func clean(text: String) -> String:
	return replace_legacy(text).lstrip(EDGE_SPACES).rstrip(EDGE_SPACES)


static func join_parts(parts: Variant, separator := GAP) -> String:
	var cleaned := PackedStringArray()
	for part in parts:
		var text := clean(str(part))
		if not text.is_empty():
			cleaned.append(text)
	return separator.join(cleaned)
