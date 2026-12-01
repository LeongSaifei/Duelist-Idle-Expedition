extends SceneTree
## Read current project data and exercise the item using a caller-owned temporary save.
const Model = preload("res://scripts/models/game_model.gd")
const Bag = preload("res://scripts/models/workshop/bag_shop.gd")
const Book = preload("res://scripts/models/codex/codex_item_catalog.gd")
const Store = preload("res://scripts/services/save_store.gd")
const Catalog = preload("res://scripts/models/gameplay_catalog.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[1].ends_with("/content-editor-check.json") or FileAccess.file_exists(args[1]):
		quit(1)
		return
	var issues := Catalog.validation_errors()
	var item := Bag.item_def(args[0])
	if item.is_empty() or not issues.is_empty():
		print("目录校验失败 ", issues)
		quit(1)
		return
	var model := Model.new()
	model.state.gold = 100000000
	model.state.camp = maxi(6, int(item.camp))
	var found := false
	for entry in Book.resolve_entries(model.snapshot()):
		if entry.id == args[0]:
			found = entry.name == item.name and ItemIcons.has_icon(entry.icon_id)
	if not found:
		print("物品卷名称或图标缺失")
		quit(1)
		return
	print("图鉴收录与图标通过")
	if item.staple:
		var bought := model.execute("shop_buy_staple", args[0] + "@1")
		if not bought.ok:
			print("购买失败 ", bought)
			quit(1)
			return
		print("常备商品购买通过")
	else:
		Bag.add_item(model.state, args[0], 1)
	var store := Store.new(args[1])
	if store.write(model.state) != OK or Bag.item_qty(store.read(), args[0]) != 1:
		print("物品存档往返失败")
		quit(1)
		return
	print("隔离存档写入与读回通过")
	if item.use_kind in ["open_wood", "open_mats", "camp_harvest"]:
		var wood := int(model.state.wood)
		var used := model.execute("bag_use", args[0] + "@1")
		if not used.ok or Bag.item_qty(model.state, args[0]) != 0 or (item.use_kind == "open_wood" and model.state.wood != wood + Bag.effect_amount(item, model.state.camp)):
			print("使用效果验证失败 ", used)
			quit(1)
			return
		print("补给使用与扣除通过")
	print("ITEM_VERIFIED")
	quit(0)
