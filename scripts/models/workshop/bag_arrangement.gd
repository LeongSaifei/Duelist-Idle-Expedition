extends RefCounted
## 行囊的陈设、佩带与珍藏。预览和执行共用持有量与槽位上限判定。
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")


static func display_curio(model: RefCounted, id: String, apply: bool) -> Dictionary:
	var state: Dictionary = model.state
	if not BagShop.is_curio_id(id):
		return {"ok": false, "reason": GameText.interface("bag_arrangement.display_curio.reason") if apply else CopyCatalog.FEEDBACK["curio_only_display"]}
	if BagShop.item_qty(state, id) <= 0:
		return {"ok": false, "reason": GameText.interface("bag_arrangement.display_curio.reason") if apply else GameText.interface("bag_arrangement.display_curio")}
	var displayed: Array = []
	displayed.assign(BagShop.displayed_curio_ids(state))
	var adding := not displayed.has(id)
	if adding and displayed.size() >= BagShop.MAX_DISPLAYED_CURIOS:
		return {"ok": false, "reason": GameText.interface("bag_arrangement.display_curio.reason_2") % BagShop.MAX_DISPLAYED_CURIOS}
	if not apply:
		return {"ok": true}
	_set_selected(displayed, id, adding)
	BagShop.ensure_inventory(state)["displayed_curios"] = displayed
	var name := String(BagShop.item_def(id).get("name", id))
	var note := (GameText.interface("bag_arrangement.display_curio.note") if adding else GameText.interface("bag_arrangement.display_curio.note_2")) % name
	model.notify_message(note)
	model.notify_changed()
	return {"ok": true, "item_id": id, "displayed": adding, "note": note}


static func equip_keepsake(model: RefCounted, id: String, apply: bool) -> Dictionary:
	var state: Dictionary = model.state
	var keepsake := CampNpcs.Keepsakes.keepsake_of_id(id)
	if keepsake.is_empty():
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["keepsake_missing"] if apply else GameText.interface("bag_arrangement.equip_keepsake")}
	if not CampNpcs.Keepsakes.is_owned(state, id):
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["keepsake_missing"]}
	if apply:
		CampNpcs.ensure_state(state)
	var equipped: Array = []
	equipped.assign(CampNpcs.Keepsakes.equipped_ids(state))
	var adding := not equipped.has(id)
	if adding and equipped.size() >= CampNpcs.Keepsakes.MAX_EQUIPPED:
		return {"ok": false, "reason": GameText.interface("bag_arrangement.equip_keepsake.reason") % CampNpcs.Keepsakes.MAX_EQUIPPED}
	if not apply:
		return {"ok": true}
	_set_selected(equipped, id, adding)
	state.npc_bonds["equipped_keepsakes"] = equipped
	var note := (GameText.interface("bag_arrangement.equip_keepsake.note") if adding else GameText.interface("bag_arrangement.equip_keepsake.note_2")) % String(keepsake.name)
	model.notify_message(note)
	model.notify_changed()
	return {"ok": true, "keepsake_id": id, "equipped": adding, "note": note}


static func toggle_lock(model: RefCounted, id: String, apply: bool) -> Dictionary:
	var state: Dictionary = model.state
	if not BagShop.is_known_item(id) or BagShop.item_qty(state, id) <= 0:
		return {"ok": false, "reason": GameText.interface("bag_arrangement.toggle_lock.reason")}
	if not apply:
		return {"ok": true}
	var locked: Array = BagShop.ensure_inventory(state).locked_items
	var adding := not locked.has(id)
	_set_selected(locked, id, adding)
	var name := String(BagShop.item_def(id).get("name", id))
	var note := (GameText.interface("bag_arrangement.toggle_lock.note") if adding else GameText.interface("bag_arrangement.toggle_lock.note_2")) % name
	model.notify_message(note)
	model.notify_changed()
	return {"ok": true, "item_id": id, "locked": adding, "note": note}


static func _set_selected(ids: Array, id: String, selected: bool) -> void:
	if selected:
		ids.append(id)
	else:
		ids.erase(id)
