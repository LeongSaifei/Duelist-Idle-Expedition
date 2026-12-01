extends SceneTree
## Headless font glyph coverage gate.
## Scans all player-facing copy in data/**/*.json and verifies that the bundled
## runtime UI fonts (body & heading profiles) cover every CJK/full-width/symbol glyph
## without falling back to missing-box glyphs.

const Typography = preload("res://scripts/views/shared/typography.gd")


func _initialize() -> void:
	call_deferred("_run")


func _collect_json_files(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if dir.current_is_dir():
				_collect_json_files(full, out)
			elif name.ends_with(".json"):
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()


func _collect_chars(val: Variant, seen: Dictionary) -> void:
	if val is String:
		var s: String = val
		for i in s.length():
			var cp := s.unicode_at(i)
			# Check printable non-ASCII characters (CJK, full-width punctuation, game symbols).
			if cp >= 0x00A0:
				seen[cp] = true
	elif val is Dictionary:
		for v in (val as Dictionary).values():
			_collect_chars(v, seen)
	elif val is Array:
		for item in (val as Array):
			_collect_chars(item, seen)


func _run() -> void:
	var files: Array[String] = []
	_collect_json_files("res://data", files)
	files.sort()

	var chars := {}
	for path in files:
		var raw := FileAccess.get_file_as_string(path)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed != null:
			_collect_chars(parsed, chars)

	var body_font: Font = Typography.ROLES[&"body"].font
	var heading_font: Font = Typography.ROLES[&"heading"].font
	var missing_body: Array[String] = []
	var missing_heading: Array[String] = []

	for cp_var in chars.keys():
		var cp := int(cp_var)
		# Skip zero-width / formatting whitespace codepoints handled by TextServer/CopyFormat
		if cp in [0x00A0, 0x2004, 0x200B, 0x200C, 0x200D, 0x2060, 0xFEFF]:
			continue
		if not body_font.has_char(cp):
			missing_body.append("%s(U+%04X)" % [String.chr(cp), cp])
		if not heading_font.has_char(cp):
			missing_heading.append("%s(U+%04X)" % [String.chr(cp), cp])

	var failures := 0
	if not missing_body.is_empty():
		failures += 1
		push_error("FAIL: body runtime font missing %d glyphs from data/**/*.json: %s — run `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime`" % [
			missing_body.size(), ", ".join(missing_body.slice(0, 20))])
	if not missing_heading.is_empty():
		failures += 1
		push_error("FAIL: heading runtime font missing %d glyphs from data/**/*.json: %s — run `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime`" % [
			missing_heading.size(), ", ".join(missing_heading.slice(0, 20))])

	print("FONT_COVERAGE: %d checks, %d failures (files=%d, unique_non_ascii=%d)" % [
		chars.size(), failures, files.size(), chars.size()])
	quit(0 if failures == 0 else 1)
