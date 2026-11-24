extends "res://scripts/views/character_browser.gd"

const Library = preload("res://scripts/views/character_library.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const STAT_LABELS := {"hp": "生命", "damage": "攻击", "attack_interval": "攻击间隔", "range": "射程"}
const CLASS_NAMES := {"tank": "重卫", "warrior": "战士", "archer": "射手", "mage": "术士"}

var library := Library.new(true)
var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/character_almanac.json"))
var first_encounters := {}
var stat_values := {}
var selected := ""

func _ready() -> void:
	super._ready()
	index_view.filters.hide()
	search.hide()
	portrait_view.use_residence_stage()
	_build_stat_grid()
	character_selected.connect(select)
	visibility_changed.connect(_open_catalog)
	_open_catalog()

func _open_catalog() -> void:
	if not is_visible_in_tree() or not cards.is_empty():
		return
	for stage in Expedition.total_stages():
		var waves: Array = Expedition.template_of(stage).waves
		for wave_index in waves.size():
			for enemy in waves[wave_index].enemies:
				var id := Expedition.boss_visual(stage) if enemy.get("boss", false) else str(Expedition.ENEMY_VISUALS.get(enemy.class_id, ""))
				if not id.is_empty() and not first_encounters.has(id):
					first_encounters[id] = {"stage": stage, "wave": wave_index, "enemy": enemy}
	var ids := first_encounters.keys()
	for role in library.roles("Monsters"):
		if not first_encounters.has(role.id):
			ids.append(role.id)
	for id in ids:
		var card := add_character(library, id)
		card.set_cover(id)
		card.show()
	count.text = "%d 种" % cards.size()
	select(ids.front())

func _build_stat_grid() -> void:
	var style := UI.ornament("ebe6d7", "d4cbb6", 7)
	for key in STAT_LABELS:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", style)
		%Stats.add_child(tile)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		tile.add_child(column)
		var caption := Label.new()
		caption.theme_type_variation = "CaptionLabel"
		caption.add_theme_color_override("font_color", UI.MUTED)
		caption.text = STAT_LABELS[key]
		column.add_child(caption)
		var number := Label.new()
		number.theme_type_variation = "SectionLabel"
		column.add_child(number)
		stat_values[key] = number

func select(id: String) -> void:
	if not cards.has(id) or selected == id:
		return
	selected = id
	var profile: Dictionary = profiles[id]
	title.text = library.title(id)
	subtitle.text = "%s · %s" % [library.group_title(id), profile.role]
	show_character(library, id)
	%Skill.text = profile.skill_name
	%Description.text = profile.skill
	var stats := {}
	if first_encounters.has(id):
		var encounter: Dictionary = first_encounters[id]
		stats = Expedition.encounter_stats(encounter.stage, encounter.wave, encounter.enemy, 1.0)
		%Basis.text = "首次遭遇 · %s第 %d 波 · 队伍 1 级" % [Expedition.stage_name_at(encounter.stage), encounter.wave + 1]
		%Basis.tooltip_text = "按队伍平均 1 级计算。生命和攻击会随关卡、波次与队伍等级变化。"
	else:
		var archetype := str(profile.get("reference_class", ""))
		stats = Expedition.Config.classes().get(archetype, {})
		%Basis.text = "尚未出战 · %s参考值" % CLASS_NAMES.get(archetype, "职业")
		%Basis.tooltip_text = "取自对应战斗职业的基础配置。"
	for key in stat_values:
		var suffix := " 秒" if key == "attack_interval" else " 格" if key == "range" else ""
		stat_values[key].text = String.num(snappedf(stats[key], 0.01)).trim_suffix(".0") + suffix if stats.has(key) else "—"
	journal_scroll.scroll_vertical = 0

func adapt_layout() -> void:
	super.adapt_layout()
	if is_node_ready():
		role_badge.hide()
		title.theme_type_variation = "SectionLabel"
		preview.max_display_size = Vector2(240, 260) if size.y >= 340 else Vector2(128, 100)
		preview.arrange()
