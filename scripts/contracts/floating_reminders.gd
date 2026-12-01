extends RefCounted
## Collects the active reminders in display priority order, keyed by stable ID.

const GameText = preload("res://scripts/contracts/game_text.gd")
const COPY_PREFIX := "floating_status.reminders."
const SNAPSHOT_DOMAINS := ["common", "neighbors", "achievements", "hub", "bag"]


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
	if bool(snapshot.get("camp", {}).get("action", {}).get("available", false)):
		entries["expansion"] = GameText.interface(COPY_PREFIX + "expansion")
	if bool(snapshot.get("camp_npcs", {}).get("has_attention", false)):
		entries["neighbors"] = _neighbor_reminder(snapshot)
	if int(snapshot.get("metals", 0)) >= maxi(1, int(snapshot.get("metal_cap", 3))):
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
	var occ_id := String((snapshot.get("camp_hub", {}) as Dictionary).get("occasion_id", ""))
	if not occ_id.is_empty():
		for item in npcs.get("items", []):
			if item is Dictionary and bool(item.get("unlocked", false)) and not bool(item.get("festival_done_today", false)):
				return GameText.interface(COPY_PREFIX + "npc_festival")
	return GameText.interface(COPY_PREFIX + "neighbors")
