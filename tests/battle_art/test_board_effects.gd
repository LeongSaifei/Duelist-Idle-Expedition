extends SceneTree
const Effects=preload("res://scripts/battle_art/board_art_effects.gd")
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Board=preload("res://tools/battle_lab/ui/board.gd")
const Documents=preload("res://tools/battle_lab/scripts/map_documents.gd")
var checks:=0
var failures:=0

func check(value: bool,message: String) -> void:
	checks+=1
	if value:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)

func _initialize() -> void:_run.call_deferred()

func _run() -> void:
	root.size=Vector2i(1200,800);root.content_scale_size=root.size
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for name in Effects.SHADERS:
		var uniforms:=[]
		for entry in Effects.SHADERS[name].get_shader_uniform_list():uniforms.append(entry.name)
		check("cell_size" in uniforms and "clock_seconds" in uniforms,"shader compiles and exposes world-space parameters: "+name)
	var document:=Examples.expedition_map("pass")
	var original:=document.duplicate(true)
	var board:=Board.new();root.add_child(board);board.size=Vector2(1200,800)
	board.set_view(document.map,{},[],true,"")
	await process_frame
	var rect: Rect2=board.grid_geometry()
	var fx=board.get("_effects")
	check(fx.sync(document.map,rect,"overlay"),"shader layers enabled by default")
	check(fx.layers.size()==8 and fx.materials.size()==8,"separate monolithic stone, backdrop and effects layers")
	check(board.material==null and fx.show_behind_parent,"effects stay behind and off host UI")
	check(fx.life.leaves is GPUParticles2D and fx.life.leaves.amount==4,"four restrained GPU maple particles are attached")
	check(fx.life.lights.size()>=4 and fx.life.lights[0] is PointLight2D,"lanterns use real PointLight2D nodes")
	check(fx.life.lights[0].range_item_cull_mask==2 and fx.layers.ground.light_mask==2,"lantern mask isolates light from actors and UI")
	check(fx.materials.ground!=fx.materials.water,"water distortion cannot affect ground or UI")
	var before: Dictionary=board.get("_art").plan(document.map).duplicate(true)
	var mask: Image=fx.mask_texture.get_image()
	var wood_edge:=mask.get_pixel(5*Effects.TEXELS-1,5*Effects.TEXELS+3).b
	var sand_edge:=mask.get_pixel(5*Effects.TEXELS,5*Effects.TEXELS+3).b
	check(wood_edge>0.0 and wood_edge<sand_edge and sand_edge<1.0,"both sides of a wood-sand seam share a continuous transition")
	check(mask.get_pixel(3*Effects.TEXELS+3,5*Effects.TEXELS+3).b<.01 and mask.get_pixel(7*Effects.TEXELS+3,5*Effects.TEXELS+3).b>.99,"the broad blend preserves clean material interiors")
	check(mask.get_pixel(7*Effects.TEXELS+3,2*Effects.TEXELS-1).b>0.0 and mask.get_pixel(7*Effects.TEXELS+3,2*Effects.TEXELS).b<1.0,"sand ends also join the surrounding apron without hard rectangular caps")
	check(roundi(mask.get_pixel(5*Effects.TEXELS+3,5*Effects.TEXELS+3).a*255)%4==3,"transition data retains the authored sand material identity")
	check(mask.get_pixel((4+2)*Effects.TEXELS+3,2*Effects.TEXELS+3).r>.9,"water mask contains exact blocked cells")
	check(mask.get_pixel((4+2)*Effects.TEXELS+3,(2+2)*Effects.TEXELS+3).r>.9,"visual water continues under a walkable stone bridge")
	check(int(fx.materials.ground.get_shader_parameter("light_count"))>=4,"perimeter lanterns supply real shader light sources")
	fx.set_time(3.25)
	check(is_zero_approx(fx.life.leaves.speed_scale),"fixed clock also freezes GPU particles")
	for name in fx.materials:check(is_equal_approx(float(fx.materials[name].get_shader_parameter("clock_seconds")),3.25),"all passes share frozen clock: "+name)
	fx.manual_time=false
	document.map.visual.effects.motion=false
	fx.sync(document.map,rect,"art");fx._process(1.0)
	check(not fx.is_processing() and is_equal_approx(fx.clock,3.25),"pause disables processing and freezes procedural motion")
	document.map.visual.effects.enabled=false
	check(not fx.sync(document.map,rect,"art") and not fx.visible,"shader-off mode uses full flat fallback")
	fx._process(1.0)
	check(is_equal_approx(fx.clock,3.25),"motion pause also applies while shaders are off")
	document.map.visual.effects.enabled=true;document.map.visual.effects.motion=true
	fx.sync(document.map,rect,"art");board.set_motion_enabled(false);fx._process(.1)
	check(is_equal_approx(fx.clock,3.25),"reduce-motion override preserves static lighting")
	board.set_motion_enabled(true);fx._process(.1)
	check(fx.life.leaves.speed_scale>0,"particles resume with the shared motion override")
	check(fx.is_processing() and fx.clock>3.25,"animation resumes after motion override is released")
	board.hide()
	check(not fx.is_processing() and is_zero_approx(fx.life.leaves.speed_scale), "hidden boards stop both environmental callbacks and particles")
	board.show()
	check(fx.is_processing() and fx.life.leaves.speed_scale > 0.0, "showing a board resumes its environmental effects")
	var renderer=board.get("_art")
	var plan_count: int=renderer.build_count;var mask_count: int=fx.rebuild_count
	document.map.visual.effects.profile="night"
	fx.sync(document.map,rect,"art")
	check(renderer.build_count==plan_count and fx.rebuild_count==mask_count,"lighting changes never rebuild geometry or masks")
	var ambient: Vector3=fx.materials.ground.get_shader_parameter("ambient_color")
	check(ambient.z>ambient.x and ambient.x<.9,"night uses cool moonlight while preserving readable midtones")
	var moved:=Rect2(rect.position+Vector2(42,-19),rect.size*1.2)
	var local_cell: float = fx.materials.ground.get_shader_parameter("geometry_cell")
	fx.sync(document.map,moved,"art")
	for terrain in fx.TERRAIN_PASSES:
		var layer: Node2D = fx.layers[terrain]
		check(layer.position == moved.position and is_equal_approx(layer.scale.x * local_cell, moved.size.x / 10.0), "retained terrain follows camera: " + terrain)
	check(fx.layers.glow.visible == (fx.materials.glow.get_shader_parameter("light_count") > 0), "only lit boards draw lamp glow")
	check(fx.materials.water.get_shader_parameter("board_origin")==moved.position,"water and lights follow shared pan origin")
	check(is_equal_approx(float(fx.materials.ground.get_shader_parameter("cell_size")),moved.size.x/10.0),"effect scale tracks square-cell zoom")
	check(fx.rebuild_count==mask_count,"pan and zoom reuse the topology mask")
	check(renderer.plan(document.map).wet==before.wet,"effects never change river or bridge topology")
	check(document.map.terrain==original.map.terrain and document.map.deployment==original.map.deployment,"lighting preserves terrain and deployment permissions")
	var other:=Board.new();root.add_child(other);other.size=Vector2(600,400)
	var second:=Examples.document(6,5,"none");second.map.visual.effects.profile="morning"
	other.set_view(second.map,{},[],true,"");await process_frame
	other.get("_effects").sync(second.map,other.grid_geometry(),"art")
	check(other.get("_effects").materials.ground!=fx.materials.ground,"maps do not share mutable shader materials")
	check(fx.materials.ground.get_shader_parameter("ambient_color")==ambient,"opening another map does not alter existing lights")
	var path:="user://board_effects_test.json"
	check(Documents.save_file(path,document).is_empty(),"save lighting settings with map")
	var loaded:=Documents.load_file(path)
	check(loaded.errors.is_empty() and loaded.data.map.visual.effects==document.map.visual.effects,"lighting settings survive JSON round trip")
	var broken:=document.duplicate(true);broken.map.visual.effects.fog=2.0
	check(not Documents.validate_document(broken).is_empty(),"out-of-range effect settings are rejected")
	broken.map.visual.effects.fog=.3;broken.map.visual.effects.profile="unknown"
	check(not Documents.validate_document(broken).is_empty(),"unknown lighting profile is rejected")
	check(not fx.sync(document.map,rect,"logic"),"logic view bypasses artistic shaders")
	DirAccess.remove_absolute(path)
	var marsh := preload("res://scripts/models/expedition/expedition.gd").map_of(19)
	fx.sync(marsh, rect, "art")
	check(bool(fx.materials.ground.get_shader_parameter("surface_blend_ready")) and fx.materials.ground.get_shader_parameter("ground_atlas") is Texture2D, "campaign marsh binds the ferry deck atlas")
	board.queue_free();other.queue_free();await process_frame
	print("RESULT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
