extends Control
## 全局营地邻里折帖与祝言承载层（CampNpcOverlays）。
## 统一挂载于 ManagementWindow 顶层，使全部 9 处营地场所（庭院/茶亭/居所/道场/功绩阁/库房/锻炉/商铺/茶案）
## 共享同一份「相约小叙 / 羁绊小传」双折和纸案帖与「朱红鸟居神前祝言」成婚演出。

signal interact_requested(npc_id: String, verb: String)
signal sound_requested(kind: String)

const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const DateTray = preload("res://scripts/views/camp/neighbors/camp_npc_date_tray.gd")
const WeddingCeremony = preload("res://scripts/views/camp/neighbors/camp_wedding_ceremony.gd")

var date_tray: DateTray
var wedding_ceremony: WeddingCeremony
var motion_enabled := true


func _ready() -> void:
	name = "CampNpcOverlays"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 58

	date_tray = DateTray.new()
	date_tray.name = "GlobalNeighborDateTray"
	date_tray.choice_selected.connect(func(npc_id: String, idx: int):
		interact_requested.emit(npc_id, "date:%d" % idx))
	date_tray.story_choice_selected.connect(func(npc_id: String, idx: int):
		interact_requested.emit(npc_id, "story:%d" % idx))
	add_child(date_tray)

	wedding_ceremony = WeddingCeremony.new()
	wedding_ceremony.name = "GlobalWeddingCeremony"
	add_child(wedding_ceremony)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if date_tray != null:
		date_tray.set_motion_enabled(enabled)
	if wedding_ceremony != null:
		wedding_ceremony.set_motion_enabled(enabled)


func handle_verb(npc_id: String, verb: String, snapshot: Dictionary) -> bool:
	if verb == "date_open":
		if date_tray != null:
			sound_requested.emit("paper")
			date_tray.open_for(npc_id)
		return true
	if verb == "story_open":
		var info: Dictionary = (snapshot.get("camp_npcs", {}) as Dictionary).get("by_id", {}).get(npc_id, {})
		var stage := int(info.get("story_stage", 0))
		var lvl := int(info.get("bond_level", 0))
		var act := CampNpcs.Stories.next_story_act_for_stage(npc_id, stage, lvl)
		if not act.is_empty() and date_tray != null:
			sound_requested.emit("paper")
			date_tray.open_story_for(npc_id, act)
		return true
	return false


func present_wedding(npc_id: String, snapshot: Dictionary) -> void:
	if wedding_ceremony == null:
		return
	var bsum := String((snapshot.get("camp_npcs", {}) as Dictionary).get("spouse_bonus_summary", ""))
	wedding_ceremony.begin_wedding(npc_id, bsum)
	sound_requested.emit("chime")


func close_all(include_wedding := true) -> void:
	if date_tray != null and (date_tray.is_open or date_tray.visible):
		date_tray.close_tray()
	if include_wedding and wedding_ceremony != null and (wedding_ceremony.is_active or wedding_ceremony.visible):
		wedding_ceremony.dismiss()


func handle_escape() -> bool:
	if not is_visible_in_tree():
		return false
	if wedding_ceremony != null and wedding_ceremony.is_visible_in_tree() and wedding_ceremony.handle_escape():
		sound_requested.emit("paper")
		return true
	if date_tray != null and date_tray.is_visible_in_tree() and date_tray.handle_escape():
		sound_requested.emit("paper")
		return true
	return false
