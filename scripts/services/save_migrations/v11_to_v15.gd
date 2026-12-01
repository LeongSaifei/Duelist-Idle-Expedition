extends RefCounted
## Versions 11–14 to v15, including formations, workshop, camp hub and shop.
const ForgeWorkshop = preload("res://scripts/models/workshop/forge_workshop.gd")
const CampHub = preload("res://scripts/models/camp/camp_hub.gd")
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")


static func apply(migrated: Dictionary) -> Dictionary:
	if int(migrated.version) == 11:
		migrated = _migrate_v11(migrated)
	if int(migrated.version) == 12:
		migrated = _migrate_v12(migrated)
	if int(migrated.version) == 13:
		migrated = _migrate_v13(migrated)
	if int(migrated.version) == 14:
		migrated = _migrate_v14(migrated)
	return migrated


## v11→v12：补齐战前布阵记忆与锻造坊（刀铭、研造、油膏、双队涂抹与统计）默认状态。
static func _migrate_v11(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 12
	if not migrated.get("formations") is Dictionary:
		migrated["formations"] = {}
	if not migrated.get("forge") is Dictionary:
		migrated["forge"] = ForgeWorkshop.default_state()
	return migrated


## v12→v13：补齐本阵跨系统中枢（集市每日限购与岁时庭院礼仪防刷）默认状态。
static func _migrate_v12(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 13
	if not migrated.get("camp_hub") is Dictionary:
		migrated["camp_hub"] = CampHub.default_state()
	return migrated


## v13→v14：补齐行囊（inventory）与商铺（shop）默认状态。
static func _migrate_v13(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 14
	if not migrated.get("inventory") is Dictionary:
		migrated["inventory"] = BagShop.default_inventory()
	if not migrated.get("shop") is Dictionary:
		migrated["shop"] = BagShop.default_shop()
	return migrated


## v14→v15：补齐行囊床之间陈设（displayed_curios）、锁定防误售（locked_items）、新入囊角标（unseen）与护油战鼓/刀铭省料砂状态。
static func _migrate_v14(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 15
	BagShop.ensure_inventory(migrated)
	return migrated
