class_name BagSlotControls
extends RefCounted
## Extracted detail-panel control builders for fish, materials & keepsakes (keeps bag_page.gd cleanly <2000L).

const GameText = preload("res://scripts/contracts/game_text.gd")
const ResourceText = preload("res://scripts/views/shared/widgets/resource_text.gd")


static func clear_dups_label(active_category: String, armed: bool, cnt: int, gold: int) -> String:
	if active_category == "fish":
		return (GameText.camp_ui("camp_forage.bag.sell_bulk_confirm") % ResourceText.compact_amount(gold)) if armed else (GameText.camp_ui("camp_forage.bag.sell_bulk") % [cnt, gold])
	return (GameText.shop_bag_ui("bag_page.desk.clear_dups_confirm_fmt") % ResourceText.compact_amount(gold)) if armed else (GameText.shop_bag_ui("bag_page.desk.clear_dups_fmt") % cnt)


static func build_fish_controls(host: Control, slot: Dictionary) -> void:
	var fid := String(slot.id)
	host._set_context_pass(GameText.shop_bag_ui("bag_page.desk.pass_shop_sell"), func():
		host.shop_bell_btn.ring()
		host.sound_requested.emit("lucky_bell")
		host.shop_requested.emit("sell"))
	if bool(slot.get("is_coffer", false)):
		host._set_seal(GameText.camp_ui("camp_forage.bag.btn_open_coffer"), true, func():
			host.sound_requested.emit("wood")
			host.stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_2"))
			host.bag_action_requested.emit("forage_open_coffer", fid), "gold")
	elif bool(slot.get("is_king", false)):
		var is_rel := bool(slot.get("is_released", false))
		host._set_seal(GameText.camp_ui("camp_forage.bag.btn_released" if is_rel else "camp_forage.bag.btn_release"), not is_rel, func():
			host.sound_requested.emit("seal")
			host.stamp_fx.trigger(GameText.shop_bag_ui("bag_page.build_item_controls_28"))
			host.bag_action_requested.emit("forage_release_fish", fid), "gold" if not is_rel else "cedar")
	else:
		host._set_seal(GameText.shop_bag_ui("bag_page.desk.pass_shop_sell"), true, func():
			host.shop_bell_btn.ring()
			host.sound_requested.emit("lucky_bell")
			host.shop_requested.emit("sell"), "cedar")


static func build_material_controls(host: Control, slot: Dictionary) -> void:
	var mid := String(slot.id)
	if mid == "metal":
		host._set_seal(GameText.shop_bag_ui("bag_page.build_material_controls"), false, Callable(), "cedar")
	else:
		host._set_seal(GameText.shop_bag_ui("bag_page.desk.pass_forge"), true, func():
			host.sound_requested.emit("paper")
			host.forge_requested.emit("smelt"), "cedar")
