extends RefCounted
## Collects the active reminders in display priority order, keyed by stable ID.

const GameText = preload("res://scripts/contracts/game_text.gd")
const COPY_PREFIX := "floating_status.reminders."
const SNAPSHOT_DOMAINS := ["common", "neighbors", "achievements", "hub", "bag_badge"]


static func collect(snapshot: Dictionary, defeated_teams: int) -> Dictionary[String, String]:
	var entries: Dictionary[String, String] = {}
	if defeated_teams > 0:
		entries["defeated"] = GameText.interface(COPY_PREFIX + "defeated") % defeated_teams
	var pending_rewards := int(snapshot.get("achievements", {}).get("pending_count", 0))
	if pending_rewards > 0:
		entries["achievements"] = GameText.interface(COPY_PREFIX + "achievements") % pending_rewards
	var hub: Dictionary = snapshot.get("camp_hub", {})
	if bool(hub.get("ritual_active", false)) and not bool(hub.get("ritual_claimed", false)):
		entries["festival_ritual"] = GameText.interface(COPY_PREFIX + "festival_ritual")
	var camp_action: Dictionary = snapshot.get("camp", {}).get("action", {})
	if bool(camp_action.get("ok", camp_action.get("available", false))):
		entries["expansion"] = GameText.interface(COPY_PREFIX + "expansion")
	if bool(snapshot.get("camp_npcs", {}).get("has_attention", false)):
		entries["neighbors"] = _neighbor_reminder(snapshot)
	if int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 5))):
		entries["metals"] = GameText.interface(COPY_PREFIX + "metals")
	if bool(hub.get("caravan_active", false)):
		for offer in hub.get("caravan_offers", []):
			if offer is Dictionary and not bool(offer.get("bought", false)):
				entries["caravan"] = GameText.interface(COPY_PREFIX + "caravan")
				break
	var new_items := int(snapshot.get("bag", {}).get("unseen_count", 0))
	if new_items > 0:
		entries["bag"] = GameText.interface(COPY_PREFIX + "bag") % new_items
	return entries


static func _neighbor_reminder(snapshot: Dictionary) -> String:
	var npcs: Dictionary = snapshot.get("camp_npcs", {})
	var by_id: Dictionary = npcs.get("by_id", {})
	for bid in npcs.get("birthday_ids", []):
		var brow: Dictionary = by_id.get(String(bid), {})
		if bool(brow.get("unlocked", false)) and not bool(brow.get("birthday_done_today", false)):
			return GameText.interface(COPY_PREFIX + "npc_birthday") % String(brow.get("name", ""))
	var spouse_id := String(npcs.get("spouse_id", ""))
	if not spouse_id.is_empty():
		var srow: Dictionary = by_id.get(spouse_id, {})
		if bool(srow.get("spouse_gift_ready", false)):
			return GameText.interface(COPY_PREFIX + "npc_spouse")
	for nid in by_id:
		var nrow: Dictionary = by_id[nid]
		if bool(nrow.get("unlocked", false)) and bool(nrow.get("story_available", false)):
			return GameText.interface(COPY_PREFIX + "npc_story")
	for nid in by_id:
		var krow: Dictionary = by_id[nid]
		if bool(krow.get("unlocked", false)) and bool(krow.get("keepsake_claimable", false)):
			return GameText.interface(COPY_PREFIX + "npc_keepsake")
	var occ_id := String((snapshot.get("camp_hub", {}) as Dictionary).get("occasion_id", ""))
	if not occ_id.is_empty():
		for item in npcs.get("items", []):
			if item is Dictionary and bool(item.get("unlocked", false)) and not bool(item.get("festival_done_today", false)):
				return GameText.interface(COPY_PREFIX + "npc_festival")
	return GameText.interface(COPY_PREFIX + "neighbors")


static func dock_signals(snapshot: Dictionary, defeated_teams := 0) -> Dictionary:
	var npcs: Dictionary = snapshot.get("camp_npcs", {})
	var by_id: Dictionary = npcs.get("by_id", {})
	var hub: Dictionary = snapshot.get("camp_hub", {})
	var bday_ids: Array[String] = []
	var story_ids: Array[String] = []
	var keepsake_ready := false
	for nid in by_id:
		var info: Dictionary = by_id[nid]
		if not bool(info.get("unlocked", false)):
			continue
		if bool(info.get("is_birthday_today", false)) and not bool(info.get("birthday_done_today", false)):
			bday_ids.append(String(nid))
		if bool(info.get("story_available", false)):
			story_ids.append(String(nid))
		if bool(info.get("keepsake_claimable", false)):
			keepsake_ready = true
	var spouse_id := String(npcs.get("spouse_id", ""))
	var spouse_gift := (not spouse_id.is_empty()) and bool((by_id.get(spouse_id, {}) as Dictionary).get("spouse_gift_ready", false))
	var wish_ready := not Array(npcs.get("wish_ids", [])).is_empty()
	var ritual_ready := bool(hub.get("ritual_active", false)) and not bool(hub.get("ritual_claimed", false))
	var caravan_ready := false
	if bool(hub.get("caravan_active", false)):
		for offer in hub.get("caravan_offers", []):
			if offer is Dictionary and not bool(offer.get("bought", false)):
				caravan_ready = true
				break
	var camp_action: Dictionary = snapshot.get("camp", {}).get("action", {})
	return {
		"upgrade_ready": bool(camp_action.get("ok", camp_action.get("available", false))),
		"neighbor_ready": wish_ready or (not bday_ids.is_empty()) or (not story_ids.is_empty()) or keepsake_ready or spouse_gift or bool(npcs.get("has_attention", false)),
		"birthday_ids": bday_ids,
		"story_ids": story_ids,
		"spouse_id": spouse_id,
		"achievement_ready": int(snapshot.get("achievements", {}).get("pending_count", 0)) > 0,
		"ritual_ready": ritual_ready,
		"caravan_ready": caravan_ready,
		"mithril_full": int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 5))),
		"bag_unseen": int(snapshot.get("bag", {}).get("unseen_count", 0)) > 0,
		"defeated_teams": defeated_teams,
	}
