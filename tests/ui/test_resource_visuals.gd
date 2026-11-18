extends RefCounted
## Coverage and scale contracts for resource imagery in the real UI scene.
const UI=preload("res://scripts/views/ui_theme.gd")
const ResourceText=preload("res://scripts/views/resource_text.gd")
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Dock=preload("res://scripts/views/camp_dock.gd")
const Data=preload("res://scripts/models/game_data.gd")
func run(tree: SceneTree,check: Callable) -> void:
 var paths: Dictionary={}
 var host:=Control.new();host.theme=UI.create();tree.root.add_child(host)
 var row:=ResourceText.new();host.add_child(row);row.size=Vector2(600,40)
 var values: Dictionary={}
 for key in ResourceText.NAMES:
  var texture:=UI.icon(UI.resource_symbol(key));paths[texture.resource_path]=true;values[key]=321
  check.call(texture.get_size()==Vector2(48,48),"resource: high-density texture covers "+str(key))
 row.set_amounts(values)
 await tree.process_frame
 check.call(paths.size()==8,"resource: all eight resources have distinct artwork, no generic forge fallback")
 check.call(row.text.count("[img ")==8 and not row.get_parsed_text().contains("金币") and row.get_parsed_text().contains("321"),"resource: amounts render actual inline textures and numeric values")
 check.call(row.tooltip_text==row.source_text and row.tooltip_text.contains("晶尘") and not row.hint_underlined and row.focus_mode==Control.FOCUS_NONE,"resource: plain descriptions remain available without dotted underlines or extra keyboard stops")
 row.set_value("金币 15 [url=https://example.invalid]不要打开[/url]")
 check.call(not row.text.contains("[url=") and row.text.count("[img ")==1,"resource: arbitrary presentation text cannot inject BBCode or links")
 host.free()
 var game:=Game.instantiate();tree.root.add_child(game)
 var model:=Model.new();model.state.camp=8;model.state.gold=100000;model.state.wood=1000
 for material in Data.MATERIALS:
  if material.id!="wood":model.state.materials[material.id]=333
 game.render(model.snapshot());game._navigate("roster");game._select_hero("knight")
 game.management_window.size=Vector2i(1520,900)
 await tree.process_frame;await tree.process_frame
 # Header coverage, abbreviation boundaries and actual font fit at the dock canvas size.
 for sample in [[0,"0"],[999,"999"],[1000,"1K"],[10000,"10K"],[12500,"12.5K"],[999999,"999K"],[1000000,"1M"],[999999999,"999M"],[1000000000,"1B"],[10000000000,"10B"],[1000000000000,"1T"]]:
  check.call(Dock.compact_amount(sample[0])==sample[1],"resource: compact stock formats "+str(sample[0]))
 var dock=game.camp_dock
 dock.size=Vector2(1280,160);dock.arrange()
 var stock_snapshot:=model.snapshot()
 stock_snapshot.gold=999951234;stock_snapshot.wood=10000000000;stock_snapshot.metals=2
 dock.present_resources(stock_snapshot)
 check.call(dock.RESOURCES.size()==ResourceText.NAMES.size() and game.refs.gold.text=="999M" and game.refs.wood.text=="10B" and game.refs.metals.text.ends_with("/3"),"resource: header covers all eight stocks and abbreviates large non-round values")
 var previous_end: float=1280.0/2.0+dock.TAB_WIDTH
 for entry in dock.RESOURCES:
  var label: Label=game.refs[entry.key]
  var icon: TextureRect=game.refs[entry.key+"_icon"]
  var expected:=333 if entry.key in ["iron","hide","dust","ash","amber"] else 0
  if expected>0:check.call(label.text==str(expected),"resource: header reads material stock for "+entry.key)
  check.call(icon.position.x>=previous_end and label.get_rect().end.x<=1280 and label.position.x>=icon.get_rect().end.x,"resource: header slots stay clear of navigation and adjacent resources for "+entry.key)
  previous_end=label.get_rect().end.x
  var font: Font=label.get_theme_font("font")
  var font_size:=label.get_theme_font_size("font_size")
  check.call(font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=label.size.x,"resource: content-sized amount fits its actual font")
 var zero_stock := stock_snapshot.duplicate(true)
 zero_stock.iron=0;zero_stock.metals=0
 dock.present_resources(zero_stock)
 check.call(not dock.refs.iron.visible and not dock.refs.iron_icon.visible and not dock.refs.metals.visible,"resource: zero stock hides both icon and amount, including capped mithril")
 var compact_width: float=dock.resource_width
 dock.present_resources(stock_snapshot)
 check.call(dock.refs.iron.visible and dock.resource_width>compact_width,"resource: newly acquired stock returns and zero stocks reclaim space")
 for width in [800,1024,1280]:
  dock.size.x=width;dock.arrange()
  var boxes: Array[Rect2]=[]
  for entry in dock.RESOURCES:
   var label: Label=dock.refs[entry.key]
   if not label.visible:continue
   var icon: TextureRect=dock.refs[entry.key+"_icon"]
   var box:=Rect2(icon.position,Vector2(label.get_rect().end.x-icon.position.x,icon.size.y))
   check.call(box.position.x>=width/2.0+dock.TAB_WIDTH and box.end.x<=width and box.position.y>=0 and box.end.y<=dock.TOP,"resource: wrapped stock stays inside its header at "+str(width))
   for other in boxes:check.call(not box.intersects(other),"resource: compact stock groups never overlap")
   boxes.append(box)
 dock.size.x=1280;dock.arrange()
 var portrait=game.refs.roster_browser.portrait_view
 var scale_before: Vector2=portrait.preview.actor.scale
 portrait.action_picker.select(portrait.action_picker.item_count-1)
 portrait.play_selected()
 check.call(portrait.idle_only and portrait.preview.actor.animation==portrait.library.default_action(portrait.character_id) and portrait.preview.actor.scale==scale_before,"residence: action changes keep the idle pose and portrait scale")
 check.call(portrait.stage.focus_mode==Control.FOCUS_NONE and portrait.stage.tooltip_text.is_empty(),"residence: stage has no action viewer entry point")
 check.call(game.refs.roster_browser.level_badge.number.text=="1" and game.roster_cards.values()[0].level_badge.stamp.text=="LV","levels: residence and cards share the LV stamp with bold numerals")

 check.call(game.refs.gold.tooltip_text.contains("999951234") and game.refs.gold_icon.tooltip_text==game.refs.gold.tooltip_text,"resource: header labels and icons disclose exact holdings on hover")
 game.render(model.snapshot())
 var browser=game.refs.roster_browser
 check.call(game.refs.search.icon_expand_mode==LineEdit.EXPAND_MODE_FIT_TO_TEXT and game.refs.search.get_combined_minimum_size().y<=44,"resource: high-density search art does not increase field height")
 check.call(not browser.balance.visible and game.refs.upgrade_preview.text.count("[img ")==1 and game.refs.upgrade_preview.tooltip_text.contains("100,000"),"resource: residence prioritizes actual cost and discloses holdings in the price tooltip")
 browser.journal_tabs.current_tab=2
 check.call(game.refs.forge_preview.text.count("[img ")==2 and game.refs.forge_preview.source_text.contains("铁锭"),"resource: enhancement cost shows both currency and the correct material")
 var action=game.refs.forge
 game.render(model.snapshot());game.render(model.snapshot())
 check.call(action==game.refs.forge and game.refs.forge_preview.text.count("[img ")==2 and not game.refs.forge_preview.text.contains("[lb]hint"),"resource: repeated snapshots never recreate actions or double-format resource markup")
 var camp=game.pages.camp
 check.call(camp.overview.get_node("Income/Gold/Caption").text.count("[img ")==1 and camp.overview.get_node("Income/Wood/Caption").text.count("[img ")==1,"resource: both hourly income captions use currency imagery")
 check.call(camp.materials.get_child_count()==7,"resource: stock covers every material line and mithril")
 var stock_paths: Dictionary={}
 for tile in camp.materials.get_children():stock_paths[tile.get_child(0).get_child(0).get_child(0).texture.resource_path]=true
 check.call(stock_paths.size()==7 and not stock_paths.has(UI.icon("forge").resource_path),"resource: stock never substitutes a forge for a specific material")
 # Large inventories must never force stock cards past the scroll viewport.
 var large_stock:=model.snapshot()
 for entry in large_stock.material_rows:entry.amount=999999999
 camp.present_materials(large_stock)
 await tree.process_frame;await tree.process_frame
 for tile in camp.materials.get_children():
  var amount: Label=tile.get_node("Body/Heading/Amount")
  if not tile.tooltip_text.contains("秘银"):
   check.call(amount.text=="999M" and tile.tooltip_text.contains("999,999,999"),"resource: stock cards abbreviate while hover preserves exact inventory")
 camp.present_materials(model.snapshot())
 for tile in camp.materials.get_children():
  if tile.tooltip_text.begins_with("晶尘"):
   check.call(tile.get_node("Body/Rate").text=="未开启产出" and tile.get_node("Body/Rate").tooltip_text.contains("招募"),"resource: inactive production explains how to enable it while retaining stock")
 var book=game.pages.achievements
 var public_rewards:=true;var secret_rewards:=true
 for card in book.cards.values():
  if card.badge.secret and not card.badge.unlocked:secret_rewards=secret_rewards and not card.reward.visible
  elif not card.reward.source_text.is_empty():public_rewards=public_rewards and card.reward.text.contains("[img ")
 check.call(public_rewards and secret_rewards,"resource: achievement rewards use icons while undiscovered rewards stay hidden")
 var expedition=game.expedition
 expedition.set_map(null,[{"id":"reward_test","label":"测试关卡","reward":{"gold":45,"wood":23,"metals":1},"available":true,"position":Vector2(.5,.5)}],"reward_test")
 check.call(expedition.reward_label.text.count("[img ")==3 and expedition.reward_label.source_text.contains("45"),"resource: stage preview covers gold, wood and first-clear mithril")
 expedition.battle_layer._update_hud({"settlement":{"won":true,"gold":87,"wood":39,"metals":2}})
 check.call(expedition.battle_layer.settle_loot.text.count("[img ")==3 and expedition.battle_layer.settle_loot.source_text.contains("87"),"resource: settlement uses the actual paid reward values")
 expedition.battle_layer._update_hud({"settlement":{"won":true,"first_clear":true,"gold":8,"wood":4,"metals":0}})
 check.call(not expedition.battle_layer.settle_note.text.contains("秘银"),"resource: ordinary first clears never promise a mithril reward")
 expedition.battle_layer._update_hud({"settlement":{"won":true,"first_clear":true,"gold":48,"wood":24,"metals":1}})
 check.call(expedition.battle_layer.settle_note.text.contains("额外秘银") and expedition.battle_layer.settle_loot.text.count("[img ")==3,"resource: a paid duel bounty shows the received mithril")
 expedition.battle_layer._update_hud({"settlement":{"won":true,"first_clear":true,"gold":48,"wood":24,"metals":0,"metals_overflow":1}})
 check.call(expedition.battle_layer.settle_note.text.contains("已达上限") and expedition.battle_layer.settle_note.tooltip_text.contains("1 枚") and expedition.battle_layer.settle_loot.text.count("[img ")==2,"resource: full mithril stock shows the cap explanation and only actually credited currencies")
 var before:=model.export_state()
 var receipt=game.refs.offline_receipt
 receipt.set_motion_enabled(false)
 game.offline_reward={"seconds":1800,"gold":1200,"wood":800};game.show_offline()
 check.call(receipt.visible and not game.refs.modal_body.visible and receipt.gold.text=="+1,200" and receipt.wood.text=="+800" and receipt.get_node("Rewards/Gold/Content/Caption/Icon").texture==UI.icon("coin") and receipt.get_node("Rewards/Wood/Content/Caption/Icon").texture==UI.icon("wood"),"resource: offline receipt shows actual credited values and canonical currency imagery")
 game.offline_reward={"seconds":28800,"gold":123456789012,"wood":98765432109,"materials":["铁锭 +640","晶尘 +320"],"metals":1};game.show_offline()
 await tree.process_frame;await tree.process_frame
 check.call(receipt.gold.text=="+123B" and receipt.wood.text=="+98.7B" and receipt.get_node("Rewards/Gold").tooltip_text.contains("123,456,789,012") and receipt.get_node("Rewards/Wood").tooltip_text.contains("98,765,432,109"),"resource: large offline totals stay compact with exact credited values on hover")
 check.call(receipt.entries.size()==5 and receipt.cards.iron.visible and receipt.cards.dust.visible and receipt.cards.metals.visible and receipt.cards.iron.tooltip_text=="铁锭 +640" and receipt.cards.dust.tooltip_text=="晶尘 +320" and receipt.cards.metals.tooltip_text=="秘银 +1","resource: offline receipt includes every credited material and mithril in the same resource grid without granting rewards")
 var dialog_rect: Rect2=game.dialog_window.get_visible_rect()
 check.call(dialog_rect.encloses(receipt.get_global_rect()) and dialog_rect.encloses(game.refs.modal_ok.get_global_rect()),"resource: large offline rewards cannot push the receipt or its continue action outside the dialog")
 var offline_model:=Model.new()
 offline_model.state.last_seen=1000
 var paid:=offline_model.apply_offline(29800)
 var credited:=offline_model.export_state()
 receipt.present(paid)
 var all_paid_materials:=true
 for entry in paid.get("materials",[]):
  var found:=false
  for card in receipt.cards.values():found=found or (card.visible and card.tooltip_text==str(entry))
  all_paid_materials=all_paid_materials and found
 check.call(not paid.get("materials",[]).is_empty() and all_paid_materials and receipt.rewards.visible and offline_model.export_state()==credited,"resource: the actual model's offline material payout appears without a second credit")
 receipt.present({"seconds":0,"gold":123,"wood":456,"materials":["铁锭 +640"],"metals":1})
 check.call(not receipt.rewards.visible and receipt.entries.is_empty() and receipt.gold.text=="+0" and receipt.get_node("Empty").visible, "resource: a receipt without settlement clears previous material cards and shows its empty state")
 game._close_modal();game.show_offline()
 check.call(model.export_state()==before,"resource: showing resource imagery never grants or spends resources")
 game._close_modal();game.show_modal("说明","金币用于修习，木材用于扩建。")
 check.call(game.refs.modal_body.visible and not receipt.visible and not game.refs.modal_body.text.contains("[img ") and game.window_mode.dialog_canvas==game.window_mode.Layout.DIALOG_SIZE,"resource: explanatory dialogs restore their full layout after the compact receipt")
 game._close_modal()
 game.achievement_notice.clear()
 game.achievement_notice.enqueue({"id":"first_party","name":"初结旅团","reward_text":"木材 ×40"})
 check.call(game.achievement_notice.caption.text.count("[img ")==1,"resource: unlock notices share the reward icon presentation")
 await tree.process_frame;await tree.process_frame
 var close: Button=game.achievement_notice.get_child(0).get_child(2)
 check.call(close.size.x>=32 and close.size.y<=36 and close.size.x>=close.get_theme_constant("icon_max_width")+close.get_theme_stylebox("normal").get_minimum_size().x,"resource: unlock notice close icon has a usable, bounded hit area")
 game.achievement_notice.clear()
 game.achievement_notice.enqueue({"id":"secret_test","name":"发现秘闻","hidden":true,"reward_text":"金币 ×15"})
 check.call(game.achievement_notice.badge.secret,"resource: secret unlock notices retain their own seal instead of borrowing a public badge")
 game.free();await tree.process_frame
