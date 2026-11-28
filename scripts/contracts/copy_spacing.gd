extends RefCounted
## Typography shared by Glossary and CopyFormat without a circular dependency.

const GAP := "\u2004"
const LEGACY_GAP := "\u00b7"
const LEGACY_THIN_SPACE := "\u2009"
const EDGE_SPACES := " \t\r\n\u3000" + GAP
static var _legacy_pattern := RegEx.create_from_string("[\\t \\p{Zs}]*[" + LEGACY_GAP + LEGACY_THIN_SPACE + "][\\t \\p{Zs}]*")


static func replace_legacy(text: String) -> String:
	return _legacy_pattern.sub(text, GAP, true) if text.contains(LEGACY_GAP) or text.contains(LEGACY_THIN_SPACE) else text


static func clean(text: String) -> String:
	return replace_legacy(text).lstrip(EDGE_SPACES).rstrip(EDGE_SPACES)


static func join_parts(parts, separator := GAP) -> String:
	var cleaned := PackedStringArray()
	for part in parts:
		var text := clean(str(part))
		if not text.is_empty():
			cleaned.append(text)
	return separator.join(cleaned)
