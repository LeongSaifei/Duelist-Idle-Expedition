extends RefCounted
## 全游戏统一文案格式化契约（纯静态函数，零视图依赖、零磁盘 I/O）。
##
## 统一约束：
## - 等级标签统一由 level() 生成，前缀和数字之间使用共用间距；
## - 数量用 ×，负增量用 Unicode 减号 −，演进用 →，并列字段用 U+2004 标记。
## - 资材包严格按 Glossary.RESOURCE_ORDER 顺序输出；
## - 按钮文案保持单动作简洁表达（≤ 6 字），详情与数值归入副注或悬浮提示。

const Glossary = preload("res://scripts/contracts/glossary.gd")
const Spacing = preload("res://scripts/contracts/copy_spacing.gd")
const LEVEL_PREFIX := Spacing.LEVEL_PREFIX

const META_SPACE := Spacing.GAP
const SEP_ARROW := " → "
const SYM_MUL := "×"
const SYM_MINUS := "−"
const SYM_PLUS := "+"
const EMPTY_DASH := "—"
const INSCRIPTION_TIER_SUFFIXES := ["I", "II", "III"]


static func quote(text: String) -> String:
	return "“%s”" % text.replace("“", "‘").replace("”", "’")


static func inscription_name(base_name: String, tier: int) -> String:
	return base_name + INSCRIPTION_TIER_SUFFIXES[clampi(tier, 1, INSCRIPTION_TIER_SUFFIXES.size()) - 1]


static func level_step(before: int, after: int) -> String:
	return arrow_step(level(before), str(after))


static func level(lv: int) -> String:
	return Spacing.level(lv)


static func level_with_cap(current: int, cap: int) -> String:
	return "%s/%d" % [level(current), maxi(0, cap)]


static func gear_level(lv: int) -> String:
	return "+%d" % maxi(0, lv)


static func count(amount: int) -> String:
	return "%s%d" % [SYM_MUL, amount]


static func amount_exact(value: int, ascii_minus := false) -> String:
	var negative := value < 0
	var digits := str(absi(value))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	if not negative:
		return out
	return ("-" if ascii_minus else SYM_MINUS) + out


## Exact integer-or-one-decimal abbreviation (never invents rounded digits; used by camp/view prices).
static func amount_short_exact(value: int) -> String:
	var magnitude := absi(value)
	var sign_text := "-" if value < 0 else ""
	for tier in [[1000000000, 1000000000, "B"], [1000000, 1000000, "M"], [10000, 1000, "k"]]:
		var floor_value: int = tier[0]
		var unit: int = tier[1]
		var suffix: String = tier[2]
		if magnitude < floor_value:
			continue
		var whole := magnitude / unit
		var rest := magnitude % unit
		if rest == 0:
			return "%s%d%s" % [sign_text, whole, suffix]
		if (rest * 10) % unit == 0:
			return "%s%d.%d%s" % [sign_text, whole, (rest * 10) / unit, suffix]
		return str(value)
	return str(value)


static func amount_compact(value: int) -> String:
	var magnitude := absi(value)
	var sign_text := "-" if value < 0 else ""
	for tier in [
		[1000000000000000000, "E"],
		[1000000000000000, "P"],
		[1000000000000, "T"],
		[1000000000, "B"],
		[1000000, "M"],
		[1000, "K"],
	]:
		var unit: int = tier[0]
		if magnitude < unit:
			continue
		var whole := magnitude / unit
		var tenth := (magnitude % unit) / (unit / 10)
		if whole < 100 and tenth > 0:
			return "%s%d.%d%s" % [sign_text, whole, tenth, tier[1]]
		return "%s%d%s" % [sign_text, whole, tier[1]]
	return str(value)


static func duration_words(seconds: int) -> String:
	var parts := PackedStringArray()
	if seconds >= 3600:
		parts.append(GameText.interface("copy_format.duration_hours") % (seconds / 3600))
	if seconds % 3600 >= 60:
		parts.append(GameText.interface("copy_format.duration_minutes") % ((seconds % 3600) / 60))
	if seconds % 60 > 0 or parts.is_empty():
		parts.append(GameText.interface("copy_format.duration_seconds") % (seconds % 60))
	return " ".join(parts)


static func signed_int(value: int, suffix := "") -> String:
	if value < 0:
		return "%s%d%s" % [SYM_MINUS, absi(value), suffix]
	return "%s%d%s" % [SYM_PLUS, value, suffix]


static func percent_delta(pct: int) -> String:
	return signed_int(pct, "%")


static func ratio(current: int, total: int, spaced := false) -> String:
	if spaced:
		return "%d / %d" % [current, total]
	return "%d/%d" % [current, total]


static func arrow_step(before_text: String, after_text: String) -> String:
	return "%s%s%s" % [before_text, SEP_ARROW, after_text]


static func meta(left: Variant, right: Variant) -> String:
	return join_meta([left, right])


static func join_meta(parts: Variant, sep := META_SPACE) -> String:
	return Spacing.join_parts(parts, sep)


static func split_meta(text: String, allow_empty := true, maxsplit := 0) -> PackedStringArray:
	return Spacing.clean(text).split(META_SPACE, allow_empty, maxsplit)


static func resource_icon(res_id: String) -> String:
	return "[[icon:%s]]" % res_id if Glossary.is_known_resource(res_id) else Glossary.resource_name(res_id)


static func inline_icon(id: String, alt: String) -> String:
	return "[[icon:%s|%s]]" % [id, alt]


static func resource_item(res_id: String, amount: int, signed := false, use_mul := false, icons := false) -> String:
	var label := resource_icon(res_id) if icons else Glossary.resource_name(res_id)
	if use_mul:
		return "%s %s%s" % [label, SYM_MUL, amount_exact(amount)]
	if signed:
		var prefix := SYM_MINUS if amount < 0 else SYM_PLUS
		return "%s %s%s" % [label, prefix, amount_exact(absi(amount))]
	return "%s %s" % [label, amount_exact(amount)]


static func resource_bundle(
	bundle: Dictionary,
	sep := META_SPACE,
	signed := false,
	use_mul := false,
	empty_text := "",
	icons := false
) -> String:
	var parts: PackedStringArray = []
	for rid in Glossary.RESOURCE_ORDER:
		if not bundle.has(rid):
			continue
		var amount := int(bundle[rid])
		if amount == 0:
			continue
		parts.append(resource_item(rid, amount, signed, use_mul, icons))
	if parts.is_empty():
		return empty_text
	return sep.join(parts)


static func member_status(lv: int, team_index := -1) -> String:
	if team_index >= 0:
		return meta(level(lv), Glossary.team_name(team_index))
	return level(lv)


static func shortcut_hint(label: String, key_text: String) -> String:
	return meta(label, key_text)


static func is_concise_button(label: String, max_chars := 6) -> bool:
	var trimmed := label.strip_edges()
	return not trimmed.is_empty() and trimmed.length() <= max_chars
