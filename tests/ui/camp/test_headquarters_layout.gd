extends SceneTree
## All headquarters levels stay grounded and readable without loading player saves.
const Dock = preload("res://scenes/camp/camp_dock.tscn")
var checks := 0
var failures := 0
func _initialize() -> void:
 run.call_deferred()
func check(value: bool, message: String) -> void:
 checks += 1
 if not value:
  failures += 1
  push_error(message)
func run() -> void:
 var dock = Dock.instantiate()
 root.add_child(dock)
 dock.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
 for extent in [Vector2(900,144),Vector2(1280,160),Vector2(1920,200)]:
  dock.size = extent
  await process_frame
  for level in range(1,40):
   dock.set_headquarters_level(level)
   var entrance: Button = dock.get_node("Camp")
   var building: TextureRect = dock.get_node("Camp/ThatchHouse")
   var scale: Vector2 = building.size / building.texture.get_size()
   var ground := building.position.y + 416.0 * scale.y
   var reference: TextureRect = dock.get_node("Forge/Forge")
   var forge_ground := reference.global_position.y + reference.size.y - entrance.global_position.y
   var label := "Lv.%d at %s" % [level,extent]
   check(absf(ground-forge_ground)<0.01,label+" foundation matches forge ground")
   check(absf(scale.x-scale.y)<0.0001,label+" preserves sprite aspect ratio")
   var visible: Rect2 = building.get_meta("camp_visible_rect")
   var placed := Rect2(building.position+visible.position,visible.size)
   check(Rect2(Vector2.ZERO,entrance.size).grow(0.5).encloses(placed),label+" visible headquarters fits entrance")
   var bench: TextureRect = dock.get_node("Camp/ParasolBench")
   check(not bench.visible or not placed.intersects(bench.get_rect()),label+" expanded headquarters clears the parasol bench")
   check(maxf(visible.size.x,visible.size.y)>=minf(90.0,entrance.size.y-24.0)-0.1,label+" remains legible")
   if level == 1 and extent==Vector2(1280,160):
    check(visible.size.y>=90,"Lv.1 visible height exceeds old 73px presentation")
   check(building.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,label+" keeps pixel filtering")
 dock.free()
 await process_frame
 print("HEADQUARTERS_LAYOUT: %d checks, %d failures"%[checks,failures])
 quit(1 if failures else 0)
