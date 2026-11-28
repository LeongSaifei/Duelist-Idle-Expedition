extends RefCounted
## Sequential historical migrations, isolated from current-version validation.


const Early = preload("res://scripts/services/save_migrations/v01_to_v06.gd")
const CalendarAndRoster = preload("res://scripts/services/save_migrations/v06_to_v11.gd")
const WorkshopAndShop = preload("res://scripts/services/save_migrations/v11_to_v15.gd")


static func upgrade(raw: Dictionary) -> Dictionary:
	var migrated := Early.apply(raw.duplicate(true))
	migrated = CalendarAndRoster.apply(migrated)
	return WorkshopAndShop.apply(migrated)
