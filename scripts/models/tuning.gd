extends RefCounted
## 测试期的**数值热改中枢**：进程外的修改器（`tools/Tuning-Window.ps1` 那个窗口）背后的那一层。
##
## 为什么需要它：养成数值（等级曲线、营火产出、关卡强度、职业面板）全靠手改常量再重启，
## 一轮试玩只能验一组数。这里把「哪些数可以改」「改完写到哪」集中成一张表，
## 改一个输入框就立刻生效，还能存成 user:// 的文件反复切换。
##
## 三条边界，别越过去：
## 1. **不碰存档**。覆盖值存在 `user://tuning.json`，和 `user://` 里的进度存档完全分离；
##    删掉这个文件就回到默认，玩家进度不会因为调参而变形。
## 2. **不改玩法结构**。这里只动数值（数字与倍率），不动表的结构、不动字段名。
##    要加一条新机制请在各自的模块里做，别塞进调参层。
## 3. **正式版没有入口**。表单一律在进程外，游戏里没有一处 widget 读它；
##    没人带 `--tune` 启动时，`scripts/dev/tuning_server.gd` 连实例都不会建。
##    真要让它彻底不进包，把 `scripts/dev/` 和 `tools/` 加进导出排除列表即可 ——
##    这一步不影响玩法，因为没人调的时候这些 `static var` 就是普通常量，零开销。
##
## 落地方式：每个参数给一对 getter/setter（闭包），直接读写目标模块的 `static var`。
## 这样不需要反射、不需要在游戏代码里插一层"先问调参表"的判断。
##
## 唯一的入口是 `scripts/dev/tuning_server.gd`：`--tune` 启动时开一个只监听回环地址的
## HTTP 服务，`schema()` 喂表、`set_value()` 收改动，窗口在 `tools/Tuning-Window.ps1`。
## 桌面上那个「远征旅团-数值修改器」快捷方式就是：带 `--tune` 起游戏 + 拉起窗口。

const Data = preload("res://scripts/models/game_data.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const PlayerConfig = preload("res://scripts/battle_core/battle_config.gd")
const CoreConfig = preload("res://scripts/battle_core/point_circle/config.gd")
## 等级/强化价格曲线的实现（指数版）。名字不能叫 Curve —— 那是引擎自带的类。
const ExpCurve = preload("res://scripts/models/growth_curve_exponential.gd")

## 覆盖值落盘的位置。JSON 而不是 cfg：要能一眼看出改了哪几项，也方便手改后重载。
const PATH := "user://tuning.json"
const VERSION := 1

## 界面顺序就是这里的顺序。
const G_LEVEL := "等级与硬墙"
const G_PRICE := "等级 / 强化价格"
const G_CAMP := "营火与产出"
const G_STAGE := "关卡与奖励"
const G_RECRUIT := "招募"
const G_PLAYER := "职业数值 · 我方"
const G_ENEMY := "职业数值 · 敌方 / 内核"
const GROUPS := [G_LEVEL, G_PRICE, G_CAMP, G_STAGE, G_RECRUIT, G_PLAYER, G_ENEMY]

## 战斗核心那张职业表里"可调的那几列"。windup / backswing / body_size 属于手感与
## 碰撞形状，改了会牵动索敌和受击判定，不放进来。
const CLASS_FIELDS := [
	{"field": "hp", "label": "生命", "kind": "float", "min": 1.0, "max": 100000.0},
	{"field": "damage", "label": "伤害", "kind": "float", "min": 0.0, "max": 100000.0},
	{"field": "attack_interval", "label": "攻击间隔（秒）", "kind": "float", "min": 0.05, "max": 30.0},
	{"field": "range", "label": "射程（格）", "kind": "float", "min": 0.0, "max": 15.0},
	{"field": "move_speed", "label": "移速（格/秒）", "kind": "float", "min": 0.1, "max": 20.0},
]
const CLASS_LABELS := {"tank": "守卫", "warrior": "战士", "mage": "法师", "archer": "射手"}

## 参数表缓存（第一次用到时构建，之后直接复用 —— 界面每次刷新都读它）。
static var _rows: Array = []
## 默认值快照：构建参数表的那一刻（还没载入覆盖值）记下来，「恢复默认」就把它们写回去。
static var _defaults: Dictionary = {}
## 已载入的覆盖值（key → value）。只用于判断"这一项是不是被改过"和落盘。
static var _overrides: Dictionary = {}
static var _loaded := false
## 变更回调：视图/控制器接上来刷新界面。用 Callable 列表而不是 signal ——
## 静态类发不了实例信号，而这些回调本来就是"谁关心谁挂"。
static var _listeners: Array = []


## ── 参数表 ──────────────────────────────────────────────────────────────


static func rows() -> Array:
	if _rows.is_empty():
		_build()
	return _rows


static func _build() -> void:
	var built: Array = []
	# ── 等级与硬墙 ──
	built.append(_entry("max_level", G_LEVEL, "绝对等级上限", "int", 1, 500,
		func(): return Data.MAX_LEVEL, func(v): Data.MAX_LEVEL = int(v),
		"存档校验用的硬顶；真正的玩法天花板是下面的硬墙"))
	built.append(_entry("level_cap_base", G_LEVEL, "硬墙底数", "int", 0, 100,
		func(): return Data.LEVEL_CAP_BASE, func(v): Data.LEVEL_CAP_BASE = int(v),
		"角色等级上限 = 这个值 + 营火等级。营火 Lv.1 时 = 底数+1"))
	built.append(_entry("break_level", G_LEVEL, "突破等级", "int", 1, 500,
		func(): return Data.BREAK_LEVEL, func(v): Data.BREAK_LEVEL = int(v),
		"消耗 1 秘银解锁专精"))
	built.append(_entry("awaken_level", G_LEVEL, "觉醒等级", "int", 1, 500,
		func(): return Data.AWAKEN_LEVEL, func(v): Data.AWAKEN_LEVEL = int(v),
		"消耗 1 秘银的第二个里程碑"))
	built.append(_entry("max_gear", G_LEVEL, "强化上限", "int", 0, 100,
		func(): return Data.MAX_GEAR, func(v): Data.MAX_GEAR = int(v), ""))
	built.append(_entry("armor_per_level", G_LEVEL, "每级护甲", "float", 0.0, 10.0,
		func(): return Data.ARMOR_PER_LEVEL, func(v): Data.ARMOR_PER_LEVEL = float(v),
		"护甲 = 这个值 ×（等级 - 1）。护甲在战斗里折算成有效生命，不是直接减伤"))

	# ── 等级 / 强化价格 ──
	built.append(_entry("level_cost_base", G_PRICE, "升级底价", "float", 0.1, 10000.0,
		func(): return ExpCurve.COST_BASE, func(v): ExpCurve.COST_BASE = float(v),
		"Lv.1→2 的原价（还要再乘「价格乘子」）"))
	built.append(_entry("level_cost_rate", G_PRICE, "升级每级增幅", "float", 1.0, 3.0,
		func(): return ExpCurve.COST_RATE, func(v): ExpCurve.COST_RATE = float(v),
		"1.6 = 每级贵 60%"))
	built.append(_entry("forge_base", G_PRICE, "强化材料底价", "float", 0.1, 10000.0,
		func(): return ExpCurve.FORGE_BASE, func(v): ExpCurve.FORGE_BASE = float(v), ""))
	built.append(_entry("forge_rate", G_PRICE, "强化每级增幅", "float", 1.0, 3.0,
		func(): return ExpCurve.FORGE_RATE, func(v): ExpCurve.FORGE_RATE = float(v), ""))
	built.append(_entry("forge_gold_base", G_PRICE, "强化金币底价", "float", 0.1, 10000.0,
		func(): return ExpCurve.FORGE_GOLD_BASE, func(v): ExpCurve.FORGE_GOLD_BASE = float(v), ""))

	# ── 营火与产出 ──
	built.append(_entry("camp_cap_base", G_CAMP, "营火上限底数", "int", 0, 200,
		func(): return Data.CAMP_CAP_BASE, func(v): Data.CAMP_CAP_BASE = int(v),
		"一个大关卡都没通关时，营火最高能扩到第几级"))
	built.append(_entry("camp_cap_step", G_CAMP, "每通一区 +级", "int", 0, 100,
		func(): return Data.CAMP_CAP_STEP, func(v): Data.CAMP_CAP_STEP = int(v),
		"每打通一个区域的营火上限，就抬这么多级"))
	built.append(_entry("camp_gold_per_level", G_CAMP, "金币产出 / 级", "float", 0.0, 100.0,
		func(): return Data.CAMP_GOLD_PER_LEVEL, func(v): Data.CAMP_GOLD_PER_LEVEL = float(v),
		"每跳产出 = ceil(营火等级 × 这个值)，向上取整所以低等级会被抹平"))
	built.append(_entry("camp_wood_per_level", G_CAMP, "木材产出 / 级", "float", 0.0, 100.0,
		func(): return Data.CAMP_WOOD_PER_LEVEL, func(v): Data.CAMP_WOOD_PER_LEVEL = float(v), ""))
	built.append(_entry("camp_period", G_CAMP, "结算周期（秒）", "float", 1.0, 600.0,
		func(): return Data.CAMP_PERIOD, func(v): Data.CAMP_PERIOD = float(v),
		"跳一次算一次产出；改小 = 同等级产出更高、屏幕数字更碎"))
	built.append(_entry("camp_upgrade_gold", G_CAMP, "扩建底价 · 金", "float", 0.1, 100000.0,
		func(): return Data.CAMP_UPGRADE_GOLD, func(v): Data.CAMP_UPGRADE_GOLD = float(v), ""))
	built.append(_entry("camp_upgrade_wood", G_CAMP, "扩建底价 · 木", "float", 0.1, 100000.0,
		func(): return Data.CAMP_UPGRADE_WOOD, func(v): Data.CAMP_UPGRADE_WOOD = float(v), ""))
	built.append(_entry("camp_upgrade_rate", G_CAMP, "扩建增幅（前段）", "float", 1.0, 3.0,
		func(): return Data.CAMP_UPGRADE_RATE, func(v): Data.CAMP_UPGRADE_RATE = float(v), ""))
	built.append(_entry("camp_upgrade_rate_late", G_CAMP, "扩建增幅（后段）", "float", 1.0, 3.0,
		func(): return Data.CAMP_UPGRADE_RATE_LATE, func(v): Data.CAMP_UPGRADE_RATE_LATE = float(v), ""))
	built.append(_entry("camp_upgrade_knee", G_CAMP, "后段起点（级）", "int", 0, 200,
		func(): return Data.CAMP_UPGRADE_KNEE, func(v): Data.CAMP_UPGRADE_KNEE = int(v), ""))
	built.append(_entry("price_scale", G_CAMP, "价格乘子", "int", 1, 100,
		func(): return Data.PRICE_SCALE, func(v): Data.PRICE_SCALE = int(v),
		"所有出口价格（升级/强化/扩建/招募）统一乘它；改动立刻影响每一笔报价"))

	# ── 关卡与奖励 ──
	built.append(_entry("wave_seconds", G_STAGE, "单波时限（秒）", "float", 5.0, 600.0,
		func(): return Expedition.WAVE_SECONDS, func(v): Expedition.WAVE_SECONDS = float(v),
		"没在这么长时间里打完就判负；区域决斗另有模板覆盖"))
	built.append(_entry("repeat_rate", G_STAGE, "重复刷折扣", "float", 0.0, 1.0,
		func(): return Data.REPEAT_RATE, func(v): Data.REPEAT_RATE = float(v),
		"非首通按这个比例结算"))
	for i in range(Data.REGIONS.size()):
		built.append_array(_region_entries(i))

	# ── 招募 ──
	built.append(_entry("recruit_base", G_RECRUIT, "招募底价", "float", 1.0, 10000.0,
		func(): return Data.RECRUIT_BASE, func(v): Data.RECRUIT_BASE = float(v),
		"第 3 个人的原价（还要再乘「价格乘子」）"))
	built.append(_entry("recruit_step", G_RECRUIT, "每多一人 +价", "float", 0.0, 10000.0,
		func(): return Data.RECRUIT_STEP, func(v): Data.RECRUIT_STEP = float(v), ""))

	# ── 职业数值：我方（battle_config，玩家面板的底子）──
	for class_id in CLASS_LABELS.keys():
		built.append_array(_class_entries(G_PLAYER, PlayerConfig, class_id, "我方"))
	# ── 职业数值：敌方 / 内核（point_circle config）──
	for class_id in CLASS_LABELS.keys():
		built.append_array(_class_entries(G_ENEMY, CoreConfig, class_id, "内核"))

	_rows = built
	# 默认值必须在**任何覆盖值被应用之前**抓下来，否则「恢复默认」会把上一次的覆盖当成默认。
	_defaults.clear()
	for row in _rows:
		_defaults[String(row.key)] = row.get.call()


static func _region_entries(index: int) -> Array:
	var region: Dictionary = Data.REGIONS[index]
	var tag := "%s · 第 %d 区" % [String(region.name), index + 1]
	return [
		_entry("region%d_hp" % index, G_STAGE, tag + " 敌血基准", "float", 1.0, 100000.0,
			func(): return float(Data.REGIONS[index].hp),
			func(v): _set_region(index, "hp", float(v)),
			"敌方生命 = 这个值 × 关卡系数 × 等级系数"),
		_entry("region%d_atk" % index, G_STAGE, tag + " 敌攻基准", "float", 0.0, 10000.0,
			func(): return float(Data.REGIONS[index].atk),
			func(v): _set_region(index, "atk", float(v)), ""),
		_entry("region%d_gold" % index, G_STAGE, tag + " 金币掉落", "float", 0.0, 1000000.0,
			func(): return float(Data.REGIONS[index].gold),
			func(v): _set_region(index, "gold", int(round(float(v)))),
			"这一区单场的金币；区域内按关卡序号再 +25%/关"),
		_entry("region%d_wood" % index, G_STAGE, tag + " 木材掉落", "float", 0.0, 1000000.0,
			func(): return float(Data.REGIONS[index].wood),
			func(v): _set_region(index, "wood", int(round(float(v)))), ""),
	]


## 写回区域表。取一层局部引用再改字段：直接写 `Data.REGIONS[i].hp = v` 这种
## 跨脚本静态变量的深层赋值在 GDScript 里不保证能编译通过，绕开它更稳。
static func _set_region(index: int, field: String, value: Variant) -> void:
	var regions: Array = Data.REGIONS
	(regions[index] as Dictionary)[field] = value


static func _class_entries(group: String, config: GDScript, class_id: String, owner_label: String) -> Array:
	var out: Array = []
	var name := String(CLASS_LABELS.get(class_id, class_id))
	for spec in CLASS_FIELDS:
		var field := String(spec.field)
		out.append(_entry("%s_%s_%s" % [owner_label, class_id, field],
			group, "%s · %s" % [name, spec.label], String(spec.kind),
			float(spec.min), float(spec.max),
			func(): return float((config.classes() as Dictionary)[class_id][field]),
			func(v): _set_class(config, class_id, field, float(v)),
			""))
	return out


## 写回职业表。理由同 `_set_region`：先取局部引用，再改字段。
static func _set_class(config: GDScript, class_id: String, field: String, value: float) -> void:
	# 写进覆盖表，由 config.classes() 在返回时合并 —— 那边的默认表是每次新建的字典，
	# 直接改它不会留下来。
	var table: Dictionary = config.class_overrides
	if not table.has(class_id):
		table[class_id] = {}
	(table[class_id] as Dictionary)[field] = value


static func _entry(key: String, group: String, label: String, kind: String,
		low: float, high: float, getter: Callable, setter: Callable, hint: String) -> Dictionary:
	return {"key": key, "group": group, "label": label, "kind": kind,
		"min": low, "max": high, "get": getter, "set": setter, "hint": hint}


static func entry(key: String) -> Dictionary:
	for row in rows():
		if String(row.key) == key:
			return row
	return {}


## ── 读写 ────────────────────────────────────────────────────────────────


static func get_value(key: String) -> Variant:
	var row := entry(key)
	return row.get.call() if not row.is_empty() else null


## 写一个值：先按类型与范围夹一次，再落到目标模块。返回实际写入的值（无效 key 返回 null）。
static func set_value(key: String, value: Variant) -> Variant:
	var row := entry(key)
	if row.is_empty():
		return null
	var clean: Variant = _coerce(row, value)
	if clean == null:
		return null
	row.set.call(clean)
	_overrides[key] = clean
	_notify()
	return clean


static func default_of(key: String) -> Variant:
	rows()
	return _defaults.get(key, null)


static func is_overridden(key: String) -> bool:
	return _overrides.has(key)


static func overridden_count() -> int:
	return _overrides.size()


## 把一项改回默认值，并从覆盖表里删掉（下次落盘就不会再带它）。
static func reset_one(key: String) -> void:
	var row := entry(key)
	if row.is_empty():
		return
	row.set.call(_defaults[key])
	_overrides.erase(key)
	_notify()


static func reset_all() -> void:
	for row in rows():
		row.set.call(_defaults[String(row.key)])
	_overrides.clear()
	_notify()


## ── 持久化 ──────────────────────────────────────────────────────────────


static func save_to(path := PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var payload := {"version": VERSION, "values": _overrides}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


## 载入覆盖值。文件不存在 = 什么都不做（返回 0），返回实际应用的条数。
static func load_from(path := PATH) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return 0
	var values: Variant = (json.data as Dictionary).get("values", {})
	if not values is Dictionary:
		return 0
	return apply(values)


## 把一批 key → value 应用上去（文件读出来走这里，用例也用它）。返回成功条数。
static func apply(values: Dictionary) -> int:
	rows()
	reset_all()
	var applied := 0
	for key in values.keys():
		if set_value(String(key), values[key]) != null:
			applied += 1
	return applied


## 首次进入界面/读到存档前调一次：构建参数表并载入落盘的覆盖值。幂等。
##
## `apply_saved = false` 只建表、不读 `user://tuning.json`：冒烟测试走这一条。
## 那份文件是开发自己试玩时留下的覆盖值（等级上限、营火天花板……），
## 让它渗进断言里，同一个 commit 在不同机器上会红出不同的样子。
static func ensure_loaded(apply_saved := true) -> void:
	rows()
	if _loaded:
		return
	_loaded = true
	if apply_saved:
		load_from()


static func loaded_state() -> Dictionary:
	rows()
	return {"path": ProjectSettings.globalize_path(PATH), "exists": FileAccess.file_exists(PATH),
		"overridden": _overrides.size(), "total": _rows.size(),
		"values": _overrides.duplicate()}


## 把参数表导成**可序列化**的一张表，给进程外的修改器用（tools/Tuning-Window.ps1）。
##
## 刻意剥掉 get/set 两个闭包：JSON 装不下 Callable，外部工具也不该隔着网络回调到引擎里。
## 范围（min/max）和默认值一起出去，是为了让外部那份表单**不再抄一遍口径** ——
## 抄一份就是等着两边对不上。
static func schema() -> Dictionary:
	rows()
	var groups: Array = []
	for group in GROUPS:
		var listed: Array = []
		for row in _rows:
			if String(row.group) != group:
				continue
			var key := String(row.key)
			var value: Variant = row.get.call()
			listed.append({"key": key, "label": String(row.label), "kind": String(row.kind),
				"min": float(row.min), "max": float(row.max), "hint": String(row.hint),
				# kind 决定外部表单用 input[type=number] 的整数还是小数档；
				# 值一律给字符串，免得 JSON 把 3.0 写成 3 之后前端分不清类型。
				"value": format_value(row, value), "default": format_value(row, _defaults.get(key, value)),
				"overridden": _overrides.has(key)})
		groups.append({"name": group, "rows": listed})
	return {"version": VERSION, "path": ProjectSettings.globalize_path(PATH),
		"groups": groups, "total": _rows.size(), "overridden": _overrides.size()}


## 从磁盘重读一次覆盖值。文件被删掉 = 回到默认（外部工具「清空」就是删文件）。
## 和 `load_from` 的差别只在"文件不存在"这一支：那边当没这回事，这边当"全部撤回"。
static func reload_from_disk(path := PATH) -> int:
	if not FileAccess.file_exists(path):
		reset_all()
		return 0
	return load_from(path)


## ── 变更通知 ────────────────────────────────────────────────────────────


static func on_changed(callback: Callable) -> void:
	if not _listeners.has(callback):
		_listeners.append(callback)


static func _notify() -> void:
	for callback in _listeners:
		if (callback as Callable).is_valid():
			callback.call()


## ── 文本 ↔ 值 ───────────────────────────────────────────────────────────


## 界面显示用：整数不带小数点，小数去掉多余的 0（1.6000 → 1.6）。窗口只负责显示，
## 不抄一份格式口径 —— 它拿到的就是这里格式化好的字符串。
static func format_value(row: Dictionary, value: Variant) -> String:
	if String(row.kind) == "int":
		return str(int(round(float(value))))
	var text := String.num(float(value), 4)
	# 只有带小数点时才削 0 —— 否则 "100" 会被削成 "1"。
	return text.rstrip("0").rstrip(".") if text.contains(".") else text


## 读输入框。空串或非数字返回 null —— 界面据此把它标红，而不是把 0 悄悄写进去。
static func parse_text(row: Dictionary, text: String) -> Variant:
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		return null
	if not trimmed.is_valid_float():
		return null
	return _coerce(row, trimmed.to_float())


static func _coerce(row: Dictionary, value: Variant) -> Variant:
	if value == null:
		return null
	var number := float(value)
	if is_nan(number) or is_inf(number):
		return null
	number = clampf(number, float(row.min), float(row.max))
	if String(row.kind) == "int":
		return int(round(number))
	return number
