extends RefCounted
## 行囊的陈设、佩带与珍藏。预览和执行共用持有量与槽位上限判定。
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")


static func display_curio(model: RefCounted, id: String, apply: bool) -> Dictionary:
	var state: Dictionary = model.state
	if not BagShop.is_curio_id(id):
		return {"ok": false, "reason": "行囊中无此风雅珍玩可陈设" if apply else CopyCatalog.FEEDBACK["curio_only_display"]}
	if BagShop.item_qty(state, id) <= 0:
		return {"ok": false, "reason": "行囊中无此风雅珍玩可陈设" if apply else "行囊中尚未持有此件珍玩"}
	var displayed: Array = []
	displayed.assign(BagShop.displayed_curio_ids(state))
	var adding := not displayed.has(id)
	if adding and displayed.size() >= BagShop.MAX_DISPLAYED_CURIOS:
		return {"ok": false, "reason": "床之间已陈设满 %d 件，请先取下一件" % BagShop.MAX_DISPLAYED_CURIOS}
	if not apply:
		return {"ok": true}
	_set_selected(displayed, id, adding)
	BagShop.ensure_inventory(state)["displayed_curios"] = displayed
	var name := String(BagShop.item_def(id).get("name", id))
	var note := ("已将「%s」陈设于床之间，增益即刻生效。" if adding else "已将「%s」从床之间取下收回桐木匣。") % name
	model.message.emit(note)
	model.changed.emit()
	return {"ok": true, "item_id": id, "displayed": adding, "note": note}


static func equip_keepsake(model: RefCounted, id: String, apply: bool) -> Dictionary:
	var state: Dictionary = model.state
	var keepsake := CampNpcs.Keepsakes.keepsake_of_id(id)
	if keepsake.is_empty():
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["keepsake_missing"] if apply else "找不到这件挚友信物"}
	if not CampNpcs.Keepsakes.is_owned(state, id):
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["keepsake_missing"]}
	if apply:
		CampNpcs.ensure_state(state)
	var equipped: Array = []
	equipped.assign(CampNpcs.Keepsakes.equipped_ids(state))
	var adding := not equipped.has(id)
	if adding and equipped.size() >= CampNpcs.Keepsakes.MAX_EQUIPPED:
		return {"ok": false, "reason": "随身佩带已满 %d 件，请先卸下一件" % CampNpcs.Keepsakes.MAX_EQUIPPED}
	if not apply:
		return {"ok": true}
	_set_selected(equipped, id, adding)
	state.npc_bonds["equipped_keepsakes"] = equipped
	var note := ("已随身佩带挚友信物「%s」" if adding else "已卸下挚友信物「%s」") % String(keepsake.name)
	model.message.emit(note)
	model.changed.emit()
	return {"ok": true, "keepsake_id": id, "equipped": adding, "note": note}


static func toggle_lock(model: RefCounted, id: String, apply: bool) -> Dictionary:
	var state: Dictionary = model.state
	if not BagShop.is_known_item(id) or BagShop.item_qty(state, id) <= 0:
		return {"ok": false, "reason": "行囊中找不到此件器物"}
	if not apply:
		return {"ok": true}
	var locked: Array = BagShop.ensure_inventory(state).locked_items
	var adding := not locked.has(id)
	_set_selected(locked, id, adding)
	var name := String(BagShop.item_def(id).get("name", id))
	var note := ("已锁定珍藏「%s」，万屋寄售与批量清仓将自动跳过。" if adding else "已解除「%s」珍藏锁定。") % name
	model.message.emit(note)
	model.changed.emit()
	return {"ok": true, "item_id": id, "locked": adding, "note": note}


static func _set_selected(ids: Array, id: String, selected: bool) -> void:
	if selected:
		ids.append(id)
	else:
		ids.erase(id)
