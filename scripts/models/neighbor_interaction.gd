extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Executes validated neighbor actions. All per-visit state is discarded after the command.
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")


static func apply(model: RefCounted, npc_id: String, raw_verb: String) -> Dictionary:
	var verb := raw_verb.get_slice(":", 0)
	if verb == "talk" or verb.is_empty():
		verb = "greet"
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := CampNpcs.ensure_state(state)
	var keepsake_bonus := CampNpcs.Keepsakes.total_bonuses(state)
	var display_bonus: Dictionary = BagShop.curio_display_bonuses(state).bonuses
	var bond_mult := 1.0 + float(keepsake_bonus.get("bond_gain", 0.0)) + float(display_bonus.get("bond_gain", 0.0))
	match verb:
		"tea_party":
			return _tea_party(model, block, day, bond_mult)
		"dilemma":
			return _dilemma(model, block, day, bond_mult, raw_verb)
	var npc := CampNpcs.npc_of(npc_id)
	if npc.is_empty():
		return {"ok": false}
	var visit := Visit.new(state, block, npc, day)
	var moment_tag := raw_verb.get_slice(":", 1) if raw_verb.contains(":") else ""
	return visit.run(model, verb, moment_tag, bond_mult)


static func _tea_party(model: RefCounted, block: Dictionary, cur_day: int, bond_mult: float) -> Dictionary:
	var state: Dictionary = model.state
	var wood_cost := CampNpcs.tea_party_wood_cost(state)
	var bond_gain := int(round(float(CampNpcs.TEA_PARTY_BOND) * bond_mult))
	model._spend_tea_spirit(CampNpcs.TEA_PARTY_SPIRIT_COST)
	state.wood = maxi(0, int(state.wood) - wood_cost)
	model._ledger("out", "npc", 0, wood_cost, GameText.npc_interactions("neighbor_interaction.tea_party"))
	block["tea_party_day"] = cur_day
	block["tea_parties"] = int(block.get("tea_parties", 0)) + 1
	var guests: Array[String] = []
	var leveled_guests: Array[String] = []
	for entry in CampNpcs.NPCS:
		var guest_id := String(entry.id)
		if not CampNpcs.is_unlocked(guest_id, int(state.camp)):
			continue
		var guest_row: Dictionary = CampNpcs.entry_row(state, guest_id).duplicate(true)
		var previous_level := CampNpcs.bond_level_for(int(guest_row.get("bond", 0)))
		guest_row["met"] = true
		guest_row["bond"] = mini(9999, int(guest_row.get("bond", 0)) + bond_gain)
		guest_row["stories"] = int(guest_row.get("stories", 0)) + 1
		block.entries[guest_id] = guest_row
		Codex.record_neighbor_met(state, guest_id, true)
		guests.append(guest_id)
		if CampNpcs.bond_level_for(int(guest_row.bond)) > previous_level:
			leveled_guests.append(guest_id)
	model._check_achievements()
	model.changed.emit()
	return {
		"ok": true,
		"npc_id": "all",
		"verb": "tea_party",
		"raw_verb": "tea_party",
		"bond_delta": bond_gain,
		"guests": guests,
		"leveled_guests": leveled_guests,
		"leveled_up": not leveled_guests.is_empty(),
		"reward_text": GameText.npc_interactions("neighbor_interaction.tea_party.reward_text") % guests.size(),
	}


static func _dilemma(model: RefCounted, block: Dictionary, cur_day: int, bond_mult: float, raw_verb: String) -> Dictionary:
	var state: Dictionary = model.state
	var pair_id := raw_verb.get_slice(":", 1)
	var side := raw_verb.get_slice(":", 2)
	var pair := CampNpcs.social_pair_of(pair_id)
	if pair.is_empty():
		return {"ok": false}
	model._spend_tea_spirit(1)
	if int(block.get("dilemma_day", 1)) != cur_day:
		block["dilemma_day"] = cur_day
		block["dilemmas_done"] = []
	var today_pairs: Array = block.get("dilemmas_done", [])
	if not today_pairs.has(pair_id):
		today_pairs.append(pair_id)
	block["dilemmas_done"] = today_pairs
	var seen_pairs: Array = block.get("seen_pairs", [])
	if not seen_pairs.has(pair_id):
		seen_pairs.append(pair_id)
	block["seen_pairs"] = seen_pairs
	var win_id := String(pair.a) if side == "a" else String(pair.b)
	var lose_id := String(pair.b) if side == "a" else String(pair.a)
	var winner: Dictionary = CampNpcs.entry_row(state, win_id).duplicate(true)
	var partner: Dictionary = CampNpcs.entry_row(state, lose_id).duplicate(true)
	var winner_previous_level := CampNpcs.bond_level_for(int(winner.get("bond", 0)))
	var winner_gain := int(round(float(CampNpcs.DILEMMA_WIN_BOND) * bond_mult))
	winner["met"] = true
	winner["bond"] = mini(9999, int(winner.get("bond", 0)) + winner_gain)
	winner["stories"] = int(winner.get("stories", 0)) + 1
	var partner_bond := int(partner.get("bond", 0))
	var partner_loss := mini(partner_bond, CampNpcs.DILEMMA_POUT_PENALTY)
	partner["met"] = true
	partner["bond"] = maxi(0, partner_bond - partner_loss)
	partner["talks"] = int(partner.get("talks", 0)) + 1
	block.entries[win_id] = winner
	block.entries[lose_id] = partner
	Codex.record_neighbor_met(state, win_id, true)
	Codex.record_neighbor_met(state, lose_id, true)
	var reward: Dictionary = pair.get("reward_a", {}) if side == "a" else pair.get("reward_b", {})
	var win_npc := CampNpcs.npc_of(win_id)
	var reward_parts: Array[String] = model._grant_resource_bundle(reward, GameText.npc_interactions("neighbor_interaction.dilemma") % String(win_npc.get("name", "")))
	var win_line := String(pair.get("win_a", "")) if side == "a" else String(pair.get("win_b", ""))
	var lose_line := String(pair.get("pout_b", "")) if side == "a" else String(pair.get("pout_a", ""))
	var winner_level := CampNpcs.bond_level_for(int(winner.bond))
	model._check_achievements()
	model.changed.emit()
	return {
		"ok": true,
		"npc_id": win_id,
		"partner_id": lose_id,
		"pair_id": pair_id,
		"verb": "dilemma",
		"raw_verb": raw_verb,
		"bond_delta": winner_gain,
		"partner_delta": -partner_loss,
		"custom_line": win_line,
		"partner_line": lose_line,
		"play_great": true,
		"play_tag": String(pair.get("choice_a", "") if side == "a" else pair.get("choice_b", "")),
		"leveled_up": winner_level > winner_previous_level,
		"reward_text": "、".join(reward_parts),
	}


class Visit:
	var state: Dictionary
	var block: Dictionary
	var npc: Dictionary
	var npc_id: String
	var cur_day: int
	var row: Dictionary
	var prev_bond: int
	var prev_level: int
	var bond_delta := 0
	var already_counted := false
	var wish_hit := false
	var play_great := false
	var play_tag := ""
	var custom_line := ""
	var news_kind := ""
	var reward_parts: Array[String] = []


	func _init(live_state: Dictionary, bonds: Dictionary, neighbor: Dictionary, day: int) -> void:
		state = live_state
		block = bonds
		npc = neighbor
		npc_id = String(npc.id)
		cur_day = day
		row = CampNpcs.entry_row(state, npc_id).duplicate(true)
		prev_bond = int(row.get("bond", 0))
		prev_level = CampNpcs.bond_level_for(prev_bond)


	func run(model: RefCounted, verb: String, moment_tag: String, bond_mult: float) -> Dictionary:
		var prev_met := bool(row.get("met", false))
		if int(block.get("daily_tokens_day", 1)) != cur_day:
			block["daily_tokens_day"] = cur_day
			block["daily_tokens_used"] = 0
		match verb:
			"keepsake":
				if not _get_keepsake(model):
					return {"ok": false}
			"charm":
				_charm(model)
			"gift":
				_gift(model)
			"play":
				_play(model)
			"favor":
				_favor(model)
			"moment":
				_moment(model, moment_tag)
			"toast":
				_toast(model)
			"lesson":
				_lesson(model)
			"rumor":
				_rumor(model)
			"wake":
				_wake()
			"venue":
				_venue(model, moment_tag)
			_:
				_greet(model)
		return _finish(model, verb, moment_tag, bond_mult, prev_met)


	func _get_keepsake(model: RefCounted) -> bool:
		var ks := CampNpcs.Keepsakes.keepsake_of_npc(npc_id)
		if ks.is_empty():
			return false
		var ks_id := String(ks.id)
		var owned_list: Array = block.get("keepsakes", [])
		if not owned_list.has(ks_id):
			owned_list.append(ks_id)
		block["keepsakes"] = owned_list
		play_great = true
		play_tag = String(ks.name)
		custom_line = String(ks.quote)
		reward_parts = [GameText.npc_interactions("neighbor_interaction.get_keepsake.reward_parts") % String(ks.name)]
		row["stories"] = int(row.get("stories", 0)) + 1
		model.message.emit(CopyCatalog.FEEDBACK["keepsake_received_fmt"] % [String(npc.name), String(ks.name)])
		return true


	func _charm(model: RefCounted) -> void:
		model._spend_tea_spirit(1)
		block["charm_day"] = cur_day
		block["charm_npc_id"] = npc_id
		var charm := CampNpcs.charm_spec_of(npc_id)
		bond_delta = CampNpcs.CHARM_BOND_BONUS
		play_great = true
		play_tag = String(charm.get("title", GameText.npc_interactions("neighbor_interaction.charm.play_tag")))
		custom_line = String(charm.get("line", GameText.npc_dialogue("neighbor_interaction.charm.custom_line")))
		row["stories"] = int(row.get("stories", 0)) + 1


	func _gift(model: RefCounted) -> void:
		wish_hit = CampNpcs.has_daily_wish(npc_id, cur_day, int(state.camp))
		bond_delta = CampNpcs.WISH_GIFT_BOND if wish_hit else CampNpcs.GIFT_BOND
		model._spend_resource_bundle(npc.get("gift_cost", {}), GameText.npc_interactions("neighbor_interaction.gift") % String(npc.name))
		row["gifts"] = int(row.get("gifts", 0)) + 1
		row["gift_day"] = cur_day
		if wish_hit:
			reward_parts = model._grant_resource_bundle(npc.get("wish_reward", {}), GameText.npc_interactions("neighbor_interaction.gift.reward_parts") % String(npc.name))


	func _play(model: RefCounted) -> void:
		model._spend_tea_spirit(1)
		var prior_interactions := int(row.get("talks", 0)) + int(row.get("stories", 0))
		var rolled := CampNpcs.roll_play_outcome(npc_id, cur_day, prior_interactions)
		_apply_roll(model, rolled, "play", CampNpcs.PLAY_BOND_BASE, GameText.npc_interactions("neighbor_interaction.play"))


	func _favor(model: RefCounted) -> void:
		var favor := CampNpcs.favor_spec_of(npc_id)
		model._spend_resource_bundle(favor.get("cost", {}), GameText.npc_interactions("neighbor_interaction.favor") % String(npc.name))
		reward_parts = model._grant_resource_bundle(favor.get("reward", {}), GameText.npc_interactions("neighbor_interaction.favor.reward_parts") % String(npc.name))
		bond_delta = CampNpcs.FAVOR_BOND
		row["gifts"] = int(row.get("gifts", 0)) + 1
		row["favor_day"] = cur_day
		block["favors_done"] = int(block.get("favors_done", 0)) + 1
		custom_line = String(favor.get("reply", ""))


	func _moment(model: RefCounted, moment_tag: String) -> void:
		model._spend_tea_spirit(1)
		bond_delta = CampNpcs.MOMENT_BOND
		row["stories"] = int(row.get("stories", 0)) + 1
		row["moment_day"] = cur_day
		row["moment_tag"] = moment_tag.substr(0, 32)
		reward_parts = model._grant_resource_bundle(CampNpcs.scale_reward(CampNpcs.moment_reward_for(npc_id, moment_tag), CampNpcs.reward_mult_for("moment", prev_level)), GameText.npc_interactions("neighbor_interaction.moment.reward_parts") % String(npc.name))


	func _toast(model: RefCounted) -> void:
		var toast := CampNpcs.toast_spec_of(npc_id)
		model._spend_tea_spirit(int(toast.get("tea_cost", 1)))
		model._spend_resource_bundle(toast.get("cost", {}), GameText.npc_interactions("neighbor_interaction.toast") % String(npc.name))
		var prior_interactions := int(row.get("talks", 0)) + int(row.get("stories", 0))
		var rolled := CampNpcs.roll_toast_outcome(npc_id, cur_day, prior_interactions)
		_apply_roll(model, rolled, "toast", CampNpcs.TOAST_BOND_BASE, GameText.npc_interactions("neighbor_interaction.toast_2"))


	func _lesson(model: RefCounted) -> void:
		var lesson := CampNpcs.lesson_spec_of(npc_id)
		model._spend_tea_spirit(int(lesson.get("tea_cost", 1)))
		model._spend_resource_bundle(lesson.get("cost", {}), GameText.npc_interactions("neighbor_interaction.lesson") % String(npc.name))
		var prior_interactions := int(row.get("talks", 0)) + int(row.get("stories", 0))
		var rolled := CampNpcs.roll_lesson_outcome(npc_id, cur_day, prior_interactions)
		_apply_roll(model, rolled, "lesson", CampNpcs.LESSON_BOND_BASE, GameText.npc_interactions("neighbor_interaction.lesson_2"))


	func _rumor(model: RefCounted) -> void:
		var rumor := CampNpcs.rumor_spec_of(npc_id)
		model._spend_resource_bundle(rumor.get("cost", {}), GameText.npc_interactions("neighbor_interaction.rumor") % String(npc.name))
		if int(block.get("rumor_day", 1)) != cur_day:
			block["rumor_day"] = cur_day
			block["rumor_used"] = 0
		block["rumor_used"] = int(block.get("rumor_used", 0)) + 1
		var clue := CampNpcs.generate_rumor_line(state, int(state.camp), cur_day, npc_id)
		play_tag = String(clue.get("tag", GameText.npc_interactions("camp_npcs.generate_rumor_line.tag_4")))
		custom_line = String(clue.get("line", ""))
		bond_delta = CampNpcs.RUMOR_BOND
		row["talks"] = int(row.get("talks", 0)) + 1
		row["rumor_day"] = cur_day


	func _wake() -> void:
		var actual_loss := mini(prev_bond, CampNpcs.WAKE_BOND_PENALTY)
		bond_delta = -actual_loss
		row["wake_day"] = cur_day
		row["talks"] = int(row.get("talks", 0)) + 1
		custom_line = CampNpcs.sleep_grumble_line(npc_id)


	func _venue(model: RefCounted, moment_tag: String) -> void:
		var venue := CampNpcs.venue_interaction_spec(npc_id, moment_tag)
		row["talks"] = int(row.get("talks", 0)) + 1
		play_tag = String(venue.get("verb", GameText.npc_interactions("neighbor_interaction.venue.play_tag")))
		if int(row.get("venue_day", 0)) == cur_day:
			already_counted = true
			bond_delta = 0
			custom_line = String(venue.get("repeat", ""))
		else:
			model._spend_tea_spirit(1)
			bond_delta = int(venue.get("bond", CampNpcs.VENUE_BOND))
			row["venue_day"] = cur_day
			row["venue_last"] = moment_tag.substr(0, 24)
			block["venue_visits"] = int(block.get("venue_visits", 0)) + 1
			custom_line = String(venue.get("line", ""))
			reward_parts = model._grant_resource_bundle(CampNpcs.scale_reward(venue.get("reward", {}), CampNpcs.reward_mult_for("venue", prev_level)), CopyFormat.meta(String(venue.get("venue_label", GameText.npc_interactions("camp_npcs.venue_label"))), String(npc.name)))


	func _greet(model: RefCounted) -> void:
		row["talks"] = int(row.get("talks", 0)) + 1
		if int(row.get("greet_day", 0)) == cur_day:
			already_counted = true
			bond_delta = 0
		else:
			model._spend_tea_spirit(1)
			bond_delta = CampNpcs.GREET_BOND
			row["greet_day"] = cur_day
			news_kind = CampNpcs.news_today(state, cur_day)
			if int(block.get("daily_tokens_used", 0)) < CampNpcs.DAILY_TOKEN_CAP:
				block["daily_tokens_used"] = int(block.get("daily_tokens_used", 0)) + 1
				reward_parts = model._grant_resource_bundle(npc.get("token_reward", {}), GameText.npc_interactions("neighbor_interaction.greet.reward_parts") % String(npc.name))


	func _apply_roll(model: RefCounted, rolled: Dictionary, verb: String, base_bond: int, ledger_label: String) -> void:
		play_great = bool(rolled.get("great", false))
		play_tag = String(rolled.get("tag", ""))
		custom_line = String(rolled.get("line", ""))
		bond_delta = int(rolled.get("bond", base_bond))
		row["stories"] = int(row.get("stories", 0)) + 1
		row[verb + "_day"] = cur_day
		var reward := CampNpcs.scale_reward(rolled.get("reward", {}), CampNpcs.reward_mult_for(verb, prev_level))
		reward_parts = model._grant_resource_bundle(reward, "%s %s" % [ledger_label, String(npc.name)])


	func _finish(model: RefCounted, verb: String, moment_tag: String, bond_mult: float, prev_met: bool) -> Dictionary:
		if bond_delta > 0 and bond_mult > 1.001:
			bond_delta = int(round(float(bond_delta) * bond_mult))
		row["met"] = true
		row["bond"] = clampi(prev_bond + bond_delta, 0, 9999)
		block.entries[npc_id] = row
		Codex.record_neighbor_met(state, npc_id, true)
		var next_level := CampNpcs.bond_level_for(int(row.bond))
		model._check_achievements()
		model.changed.emit()
		var feedback_verb := verb
		if wish_hit:
			feedback_verb = "wish_gift"
		elif already_counted:
			feedback_verb = "repeat"
		return {
			"ok": true,
			"npc_id": npc_id,
			"verb": feedback_verb,
			"raw_verb": verb,
			"woken": verb == "wake",
			"already_counted": already_counted,
			"wish_hit": wish_hit,
			"play_great": play_great,
			"play_tag": play_tag,
			"custom_line": custom_line,
			"moment_tag": moment_tag,
			"venue_id": moment_tag if verb == "venue" else "",
			"newly_met": not prev_met,
			"bond_delta": bond_delta,
			"bond": int(row.bond),
			"bond_level": next_level,
			"bond_title": CampNpcs.bond_title(next_level),
			"leveled_up": next_level > prev_level,
			"reward_text": "、".join(reward_parts),
			"line_day": cur_day,
			"line_index": int(row.get("talks", 0)),
			"news_kind": news_kind,
		}
