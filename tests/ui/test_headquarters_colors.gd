extends SceneTree
## Check authored base colors independently from environmental and interaction effects.
const Dock = preload("res://scenes/camp/camp_dock.tscn")
const TextureMotion = preload("res://scripts/views/camp_texture_motion.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func settle() -> void:
 for frame in 3: await process_frame
 await RenderingServer.frame_post_draw
func run() -> void:
 var viewport := SubViewport.new()
 viewport.size=Vector2i(1280,160)
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(viewport)
 var dock=Dock.instantiate()
 viewport.add_child(dock)
 dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 TextureMotion.apply(dock,false)
 dock.get_node("Residents").hide()
 dock.get_node("ForegroundScenery").hide()
 var entrance: Button=dock.get_node("Camp")
 entrance.set_motion_enabled(false)
 var atmosphere: ColorRect=dock.get_node("Atmosphere")
 atmosphere.material.set_shader_parameter("lighting_strength",1.0)
 var checks := 0
 for level in [1,6,12,21,30,39]:
  dock.set_headquarters_level(level)
  var building: TextureRect=dock.get_node("Camp/ThatchHouse")
  var source=building.texture.get_image()
  var material: ShaderMaterial=building.material
  material.set_shader_parameter("lighting_strength",0.0)
  entrance.hover_amount=0.0
  entrance.press_amount=0.0
  atmosphere.hide()
  building.material=null
  await settle()
  var reference=viewport.get_texture().get_image()
  building.material=material
  var modes=[
   {"name":"base", "surface":0.0, "air":false, "hover":0.0, "press":0.0},
   {"name":"surface light", "surface":1.0, "air":false, "hover":0.0, "press":0.0},
   {"name":"foreground rays", "surface":0.0, "air":true, "hover":0.0, "press":0.0},
   {"name":"hover", "surface":0.0, "air":false, "hover":1.0, "press":0.0},
   {"name":"press", "surface":0.0, "air":false, "hover":0.0, "press":1.0},
  ]
  for mode in modes:
   material.set_shader_parameter("lighting_strength",mode.surface)
   atmosphere.visible=mode.air
   entrance.hover_amount=mode.hover
   entrance.press_amount=mode.press
   await settle()
   var actual=viewport.get_texture().get_image()
   var rect: Rect2=building.get_global_rect()
   var samples := 0
   var worst := 0.0
   for y in range(maxi(0,ceili(rect.position.y)),mini(160,floori(rect.end.y)),2):
    for x in range(maxi(0,ceili(rect.position.x)),mini(1280,floori(rect.end.x)),2):
     var uv=(Vector2(x+0.5,y+0.5)-rect.position)/rect.size
     var pixel=Vector2i(uv*Vector2(source.get_size()))
     if source.get_pixelv(pixel).a<0.99: continue
     var a=actual.get_pixel(x,y)
     var b=reference.get_pixel(x,y)
     worst=maxf(worst,maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))))
     samples+=1
   checks+=1
   var valid=worst<=2.0/255.0 if mode.name=="base" else worst>2.0/255.0
   if samples<100 or not valid:
    failures+=1
    push_error("Headquarters Lv.%d mode=%s samples=%d color difference=%.4f"%[level,mode.name,samples,worst])
   else:
    print("PASS: Lv.%d mode=%s samples=%d difference=%.4f"%[level,mode.name,samples,worst])
 viewport.queue_free()
 await process_frame
 print("HEADQUARTERS_COLORS: %d checks, %d failures"%[checks,failures])
 quit(1 if failures else 0)
