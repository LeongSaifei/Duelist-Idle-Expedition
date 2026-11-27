extends "res://scripts/views/character_card.gd"
## Deployment uses the same floating portrait stock as the roster, without labels.
var lineup: VBoxContainer
var visual_id := ""
var occupied := false
var empty_icon := TextureRect.new()
var drop_ready := false
func _ready() -> void:
	super._ready()
	caption.hide()
	status.hide()
	empty_icon.texture = UI.icon("party")
	empty_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	empty_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	empty_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	empty_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_icon.modulate = Color(0.6,0.59,0.5,0.42)
	surface.add_child(empty_icon)
	_arrange()
func _arrange() -> void:
	super._arrange()
	var art_width := maxf(1.0, minf(size.x-14, (size.y-16)*COVER_ASPECT))
	cover.size = Vector2(art_width,art_width/COVER_ASPECT)
	cover.position = Vector2((size.x-art_width)*0.5,10)
	art_material.set_shader_parameter("extent",cover.size)
	if is_instance_valid(empty_icon):
		empty_icon.size = Vector2(24,24)
		empty_icon.position = (size-empty_icon.size)/2
		empty_icon.visible = not occupied or cover.texture == null
func present_member(entry: Dictionary, selected: bool) -> void:
	member_id = str(entry.get("id",""))
	visual_id = str(entry.get("visual",""))
	occupied = not member_id.is_empty()
	owned = occupied
	text = ""
	caption.text = ""
	status.text = ""
	if not occupied or visual_id.is_empty() or not set_cover(visual_id):
		cover.texture = null
		cover_id = ""
	preview.hide()
	cover.visible = cover.texture != null
	tooltip_text = "%s · %s\nLv.%d · 拖回名录撤下" % [str(entry.get("name",member_id)),str(entry.get("job","")),int(entry.get("level",1))] if occupied else "将旅团角色卡拖入此处上阵"
	if occupied:
		var recall: Dictionary = lineup.offers.get(member_id, {})
		if not bool(recall.get("ok", true)) and not str(recall.get("reason", "")).is_empty():
			tooltip_text = "%s · %s\nLv.%d · %s" % [str(entry.get("name", member_id)), str(entry.get("job", "")), int(entry.get("level", 1)), str(recall.reason)]
	set_pressed_no_signal(selected and occupied)
	_arrange()
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		drop_ready = false
		last_active = -1
		_sync_state()
func _get_drag_data(_position: Vector2) -> Variant:
	if disabled or member_id.is_empty():
		return null
	var image := TextureRect.new()
	image.texture = cover.texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(64,88)
	set_drag_preview(image)
	return {"kind":"roster_member","id":member_id,"visual":visual_id,"source":"lineup"}
func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	drop_ready = lineup.can_place(data, get_index())
	return drop_ready
func _drop_data(_position: Vector2, data: Variant) -> void:
	lineup.request_place(data, get_index())
