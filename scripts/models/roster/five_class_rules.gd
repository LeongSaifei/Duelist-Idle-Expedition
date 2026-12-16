extends RefCounted
## 计算职业养成面板、招募池与旧档迁移。

const Data = preload("res://scripts/models/game_data.gd")
const FIRE_REBALANCE_VERSION := 7
const VERSION := FIRE_REBALANCE_VERSION
const BALANCE_CAP := preload("res://scripts/models/camp/camp_resources.gd").MAX_SAVED_BALANCE
const RAW := ["iron", "hide", "dust"]
const SLOTS := ["weapon","armor","trinket"]
static var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/five_class.json"))

const QUEUE_LIMIT := 99

static func exchange_seconds(fire: int) -> int:
	return 12 - clampi(fire, 1, 10)

static func job(id: String) -> String:
	for key in book.roles:
		if id in book.roles[key].ids: return key
	return ""

static func member(id: String, level: int) -> Dictionary:
	return {"id":id,"archetype":job(id),"level":level,"gear":0,"broken":false,"awakened":false,"spec":""}

static func recruit_level(roster: Array) -> int:
	var level := 1
	for member_row: Dictionary in roster:
		level = maxi(level, mini(10, int(member_row.level) - 3))
	return level

static func development(level: int) -> Dictionary:
	return {"copies":1,"xp":0,"tech":int(level>=2),"ult":int(level>=4),"breaks":int(level>10)+int(level>20),
		"spent":{"tech":0,"ult":0},"spent_dust":{"tech":0,"ult":0},"paths":[0,0],"enhance":{"weapon":0,"armor":0,"trinket":0},
		"items":{"weapon":"","armor":"","trinket":""},"guard":""}

static func star(copies: int) -> int:
	return 3 if copies>=9 else (2 if copies>=3 else 1)

static func talent_count(level: int) -> int:
	return int(level>=12)+int(level>=21)

static func profile(m: Dictionary, f: Dictionary) -> Dictionary:
	var id: String = m.id
	var h: Dictionary = book.heroes[id]
	var key := job(id)
	var d: Dictionary = f.members.get(id, {})
	if d.is_empty(): d = development(int(m.level))
	var n := int(m.level)-1
	var growth_quarters := 4 * mini(n, 9) + 5 * clampi(n - 9, 0, 10) + 6 * maxi(n - 19, 0)
	var tier := star(d.copies)-1
	var p := d.duplicate(true)
	p.merge({"id":id,"job":key,"variant":book.roles[key].ids.find(id),"level":m.level,"interval":h.interval,"range":h.reach,"tent":f.buildings.tent,"ti":0,"wl":0,"al":0})
	var attack_pct := 0
	var hp_pct := 0
	var armor_add := 0
	for slot in SLOTS:
		var item: Dictionary = f.inventory.get(d.items[slot],{})
		p[slot] = item.get("style",-1)
		if item.is_empty(): continue
		var q := int(item.q)
		var e := mini(int(d.enhance[slot]),2+2*q)
		match slot:
			"weapon":
				attack_pct = int([3,5,8][q])+2*e
				p.wl = e
			"armor":
				hp_pct = int([3,5,8][q])+2*e
				armor_add = 2+2*q+e
				p.al = e
			"trinket": p.ti = q+floori(e/2.0)
	var base_hp := roundi(int(h.hp) * (800 + 13 * growth_quarters) / 800.0)
	var base_attack := roundi(int(h.atk) * (400 + 6 * growth_quarters) / 400.0)
	p.hp = roundi(base_hp * (100 + 15 * tier) * (100 + hp_pct) / 10000.0)
	p.atk = roundi(base_attack * (100 + 10 * tier) * (100 + attack_pct) / 10000.0)
	p.def = int(h.armor)+floori(n/3.0)*int(book.roles[key].armor_step)+armor_add
	if p.trinket==1: p.interval /= 1+(4+2*int(p.ti))/100.0
	p.level_cap = level_cap(int(f.buildings.fire), int(d.breaks))
	return p

static func fill_slots(s: Dictionary) -> void:
	var taken := []
	for slot in s.slots.values(): taken.append(slot.get("visual",""))
	for id in book.heroes:
		var key := job(id)
		if String(s.slots.get(id, {}).get("visual", "")).is_empty():
			var visual := String(book.heroes[id].character_id)
			if visual in taken:
				visual = Data._first_free_visual(key, taken)
			s.slots[id] = {"visual":visual}
			taken.append(visual)
		s.slots[id].archetype = key
		var slot: Dictionary = s.slots[id]
		var old_label := "%s　%s" % [book.heroes[id].label, book.heroes[id].duty]
		if String(slot.get("name", "")) in ["", old_label, String(book.heroes[id].label)]:
			slot.name = Data.visual_name(slot.visual)

static func fresh() -> Dictionary:
	var s := Data.starting_state()
	var f := {"version":VERSION,"gather":"dust","gather_fraction":{"iron":0.0,"hide":0.0,"dust":0.0},"members":{},"buildings":{"fire":1,"tavern":1,"forge":1,"training":0,"tent":0},
		"shop":[],"refresh_at":int(Time.get_unix_time_from_system())+1800,"first_used":false,"oil":0,"uses":[0,0],"training":{},
		"assignments":[-1,-1],"fraction":[0.0,0.0],"repeats":0,"inventory":{},"serial":0,"claimed":[],
		"repeat_wood_day":0,"repeat_wood_wins":0}
	s.five_class=f
	s.roster=[]
	s.party=["rogue","cleric"]
	s.gold=0
	s.wood=0
	s.codex.humans={}
	var used: Array=[]
	for key in book.roles:
		for id in book.roles[key].ids.slice(0,2):
			var visual := String(book.heroes[id].character_id)
			used.append(visual)
			s.slots[id]={"visual":visual,"archetype":key,"name":Data.visual_name(visual)}
	for id in ["warden","s12"]:
		var visual:=Data._first_free_visual("warden",used)
		used.append(visual)
		s.slots[id]={"visual":visual,"archetype":"warden","name":Data.visual_name(visual,id)}
	fill_slots(s)
	for id in s.party:
		s.roster.append(member(id,1))
		f.members[id]=development(1)
		s.codex.humans[s.slots[id].visual]={"recruited":true}
	roll_shop(s)
	return s

static func cleared_stage(s: Dictionary, number: int) -> bool:
	if number <= 0: return true
	var region := floori(float(number - 1) / Data.STAGES_PER_REGION)
	var slot := (number - 1) % Data.STAGES_PER_REGION + 1
	return Data.stage_id(region, slot) in s.cleared

static func building_max(key: String) -> int:
	return book.buildings[key].size() - 1

static func fire_cap(s: Dictionary) -> int:
	var cap := int(s.camp)
	var clears: Array = book.camp_progression.clear_stage
	while cap < clears.size() and cleared_stage(s, int(clears[cap])):
		cap += 1
	return cap

static func level_cap(fire: int, breaks: int) -> int:
	return mini(10 + 10 * breaks, int(book.camp_progression.hero_level_cap[fire - 1]))

static func gate(id: String) -> int:
	var variant: int = book.roles[job(id)].ids.find(id)
	return int(book.camp_progression.recruit_clear[variant])

static func unlocked(s: Dictionary, id: String) -> bool:
	var f: Dictionary = s.five_class
	return f.members.has(id) or cleared_stage(s, gate(id))

static func candidates(s: Dictionary) -> Array:
	var pool := []
	var copy_cap := 8 if int(s.camp) < int(book.camp_progression.three_star_fire) else 9
	for id: String in book.heroes:
		var copies := int(s.five_class.members.get(id, {}).get("copies", 0))
		if copies < copy_cap and unlocked(s, id):
			pool.append(id)
	return pool

static func roll_shop(s: Dictionary) -> void:
	var pool := candidates(s)
	pool.shuffle()
	s.five_class.shop=pool.slice(0,2+int(s.five_class.buildings.tavern))

static func add_xp(m: Dictionary, d: Dictionary, amount: int, fire: int) -> void:
	var remaining := 0
	for i in range(int(m.level)-1,29): remaining+=int(book.xp[i])
	d.xp=mini(remaining,int(d.xp)+amount)
	var cap := level_cap(fire, int(d.breaks))
	while int(m.level) < cap:
		var need := int(book.xp[int(m.level)-1])
		if int(d.xp)<need: break
		d.xp-=need
		m.level+=1
	d.tech=maxi(int(d.tech),int(m.level>=2))
	d.ult=maxi(int(d.ult),int(m.level>=4))

static func band(region: int) -> int:
	return 0 if region<2 else (1 if region<6 else 2)

static func new_item(f: Dictionary,slot: String,style: int,q: int,key: String) -> String:
	f.serial+=1
	var uid := str(int(f.serial))
	f.inventory[uid]={"slot":slot,"style":style,"q":q,"job":key if slot=="weapon" else ""}
	return uid

static func owner(f: Dictionary,uid: String) -> String:
	for id in f.members:
		if uid in f.members[id].items.values(): return id
	return ""

static func bag_size(f: Dictionary) -> int:
	var worn := 0
	for d in f.members.values():
		for uid in d.items.values(): worn+=int(uid!="")
	return f.inventory.size()-worn

static func stage_materials(region: int, stage: int, first: bool) -> Dictionary:
	var rates: Dictionary = book.materials
	var bracket := band(region)
	if stage == 5:
		var portion := int(rates.boss_first[bracket] if first else rates.boss_repeat[bracket])
		var bundle := {}
		for raw: String in RAW: bundle[raw] = portion * int(rates.yield_factor[raw])
		bundle.dust = int(rates.boss_dust_first[bracket] if first else rates.boss_dust_repeat[bracket])
		return bundle
	var index := region % RAW.size() if stage == 4 else stage - 1
	var material: String = RAW[index]
	var amount := int(rates.first[bracket] if first else rates.repeat[bracket]) * int(rates.yield_factor[material])
	if not first and stage == 4 and material == "hide":
		amount += floori(float(amount) / int(rates.hunt_divisor))
	return {material: amount}

static func first_clear_wood(region: int, stage: int) -> int:
	var number := region * Data.STAGES_PER_REGION + stage
	var wood: Dictionary = book.income.expedition_wood
	return int(wood.first) if number >= int(wood.first_from) and number <= int(wood.first_through) else 0

static func migrate(s: Dictionary) -> void:
	var f: Dictionary = s.five_class
	if int(f.version) >= VERSION: return
	if int(f.version) < 5:
		_migrate_currency(s)
	if int(f.version) < 6:
		_migrate_first_clear_wood(s)
	# Keep the four- or five-person formation and all purchased building and hero ranks.
	var old_fire := int(f.buildings.fire)
	f.buildings.fire = [1, 3, 5][old_fire - 1]
	s.camp = f.buildings.fire
	f.version = FIRE_REBALANCE_VERSION

static func _migrate_first_clear_wood(s: Dictionary) -> void:
	var f: Dictionary = s.five_class
	var wood := int(s.wood)
	for region in 10:
		for stage in range(1, Data.STAGES_PER_REGION + 1):
			if Data.stage_id(region, stage) in s.cleared:
				wood += first_clear_wood(region, stage)
	s.wood = mini(BALANCE_CAP, wood)
	f.repeat_wood_day = 0
	f.repeat_wood_wins = 0
	f.version = 6

static func _migrate_currency(s: Dictionary) -> void:
	_migrate_materials(s)
	var f: Dictionary = s.five_class
	# Preserve old balances, partial production, and actual skill payments in the new units.
	for i in 2:
		var key := "gold" if i == 0 else "wood"
		var scale := 50 if i == 0 else 30
		var fraction := float(f.fraction[i]) * scale
		s[key] = mini(BALANCE_CAP, int(s[key]) * scale + floori(fraction))
		f.fraction[i] = (fraction - floorf(fraction)) / float(book.income.payout[key])
	for member_data: Dictionary in f.members.values():
		for skill in ["tech", "ult"]:
			member_data.spent[skill] = int(member_data.spent[skill]) * 50
	f.version = 5

static func _migrate_materials(s: Dictionary) -> void:
	if int(s.five_class.version) == 1:
		_migrate_roster(s)
	var f: Dictionary = s.five_class
	if int(f.version) >= 4: return
	# Historical conversion for v1–v3 balances; independent of future drop tuning.
	var scale := {"iron":6,"hide":3,"dust":1}
	var cap := preload("res://scripts/models/camp/camp_resources.gd").MAX_SAVED_BALANCE
	for raw: String in RAW:
		var fraction := float(f.get("gather_fraction",{}).get(raw,0.0)) * int(scale[raw])
		s.materials[raw] = mini(cap, int(s.materials.get(raw,0)) * int(scale[raw]) + floori(fraction))
		if int(f.version) == 3: f.gather_fraction[raw] = fposmod(fraction,1.0)
	var previous := int(f.version)
	f.version = 4
	if previous == 3: return
	f.gather = "dust"
	f.gather_fraction = {"iron":0.0,"hide":0.0,"dust":0.0}
	for member_data: Dictionary in f.members.values():
		member_data.spent_dust = {"tech":0,"ult":0}
	for region in 10:
		for stage in range(1, 6):
			if Data.stage_id(region, stage) not in s.cleared: continue
			var drops := stage_materials(region, stage, true)
			for key: String in drops:
				s.materials[key] = mini(cap, int(s.materials.get(key, 0)) + int(drops[key]))

static func _migrate_roster(s: Dictionary) -> void:
	var f: Dictionary=s.five_class
	if int(f.version)!=1: return
	f.version=2
	f.first_used=s.roster.size()>2
	f.merge({"inventory":{},"serial":0,"repeats":0,"claimed":[]})
	for m in s.roster:
		var old: Dictionary=f.members[m.id]
		var d:=development(m.level)
		for field in ["copies","xp","tech","ult"]: d[field]=int(old[field])
		for skill in ["tech","ult"]:
			var paid: Array=[0,12,36] if skill=="tech" else [0,18,48]
			for i in int(d[skill]): d.spent[skill]+=int(paid[i])
		var key:=job(m.id)
		for slot in ["weapon","armor"]:
			var e:=int(f.gear[key][slot])
			d.enhance[slot]=e
			d.items[slot]=new_item(f,slot,int(old[slot]),clampi(ceili(e/2.0)-1,0,2),key)
		if int(old.trinket)>0: d.items.trinket=new_item(f,"trinket",mini(2,int(old.trinket)-1),0,key)
		f.members[m.id]=d
	f.erase("gear")
	f.erase("direct")
	fill_slots(s)
