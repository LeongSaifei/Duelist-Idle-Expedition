extends SceneTree
const Battle=preload("res://scripts/views/expedition_battle.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
var checks:=0
var failures:=0
func check(value: bool,message: String) -> void:
	checks+=1
	if not value:failures+=1;push_error("FAIL: "+message)
	else:print("PASS: "+message)
func _initialize() -> void:run.call_deferred()
func actor(id: String,visual: String,position: Vector2,team: String="red") -> Dictionary:
	return {"id":id,"visual":visual,"position":position,"team":team,"hp":100.0,"max_hp":100.0,"phase":"idle"}
func run() -> void:
	var battle:=Battle.new();root.add_child(battle);battle.size=Vector2(1200,960)
	battle.set_process(false)
	var units: Array=[actor("human","Humans/Knight/Bulwark",Vector2(3,3)),actor("rat","Monsters/Swamp/Infiltrator",Vector2(5,3),"blue"),actor("bat","Monsters/Undead/Scout",Vector2(6,4),"blue")]
	var state: Dictionary={"map":Examples.expedition_map("pass").map,"units":units,"hits":[],"swings":{}}
	var original:=state.duplicate(true)
	battle.set_snapshot(state)
	var cell: Vector2=battle._cell_size()
	var human_height:=battle.unit_height("human")
	check(human_height>=cell.y*.90,"human readable height is close to a full square")
	check(battle.unit_height("rat")<human_height*.30,"rat stays visibly smaller than a human")
	check(battle.unit_height("bat")<human_height*.50,"bat remains a small flying creature")
	var rat: AnimatedSprite2D=battle._sprites.rat
	var rat_bounds: Rect2=battle._figure_bounds["Monsters/Swamp/Infiltrator"]
	check(rat_bounds.size.x*rat.scale.x<=cell.x*.55+.01,"flattened animal width cannot balloon after normalization")
	for id in ["human","rat","bat"]:
		var sprite: AnimatedSprite2D=battle._sprites[id]
		var bounds: Rect2=battle._figure_bounds[String(sprite.get_meta("visual"))]
		var tex: Texture2D=sprite.sprite_frames.get_frame_texture(&"idle",0)
		if sprite.flip_h:bounds.position.x=tex.get_width()-bounds.end.x
		var visible:=Rect2((bounds.position-tex.get_size()*.5+sprite.offset)*sprite.scale,bounds.size*sprite.scale)
		check(absf(visible.end.y)<.01 and absf(visible.get_center().x)<.01,"visible idle feet and center are grounded for "+id)
	check(battle._actors.y_sort_enabled and rat.get_parent()==battle._actors,"actors share a ground-height sort, independent of team")
	check(battle._overlay.get_index()>battle._actors.get_index() and battle._overlay.z_index==0,"combat feedback renders above actors without crossing settlement HUD")
	check(battle._sprites.human.material!=rat.material,"hit materials are isolated per actor")
	var lighting_map: Dictionary = state.map.duplicate(true)
	for recipe in ["art_snow_pass", "art_moonlit_shrine"]:
		lighting_map = battle.ArtConfig.Library.with_appearance(lighting_map, {"theme":recipe}, true)
		battle._effects.sync(lighting_map, battle._board_rect(), "art")
		var ambient: Vector3 = rat.material.get_shader_parameter("scene_ambient")
		check((rat.material.get_shader_parameter("actor_key") as Vector3).length_squared()>0.0, "actors receive the scene key for "+recipe)
		check(ambient != Vector3.ONE and ambient == battle._scene_ambient, "actors receive the board's ambient color for " + recipe)
		check((float(rat.material.get_shader_parameter("frost_edge")) > 0) == (recipe == "art_snow_pass"), "snow ink follows the ground cover for " + recipe)
	battle._effects.sync(lighting_map, battle._board_rect(), "logic")
	check(rat.material.get_shader_parameter("actor_key") == Vector3.ZERO,"disabling lighting clears both the actor rim and projected key shadow")
	check(rat.material.get_shader_parameter("scene_ambient") == Vector3.ONE, "disabling board effects restores the actor's own colors")
	battle._effects.sync(state.map, battle._board_rect(), "art")
	var bars: Array=[]
	var bar: Rect2=battle._place_bar(units[0],cell,bars)
	check(bar.size.y<=4 and bar.size.x<human_height,"health bar remains a slim head-sized accent")
	check(bar.end.y<=3*cell.y-human_height-4,"health bar is anchored above visible hair, not above canvas padding")
	var crowded:=true
	for i in range(8):
		var another: Rect2=battle._place_bar(units[0],cell,bars)
		for existing in bars.slice(0,bars.size()-1):crowded=crowded and not (existing as Rect2).grow(1).intersects(another)
	check(crowded,"a crowded melee has separate health bars")
	state.hits=[{"source_id":"human","target_id":"rat","position":Vector2(5,3),"life":.26}]
	battle.set_snapshot(state);battle._process(.08)
	check(rat.rotation > 0.0 and rat.position == battle._sprite_targets.rat, "a hit from the left recoils around the planted foot")
	battle.set_motion_enabled(false)
	check(is_zero_approx(rat.rotation), "reduced motion immediately settles an active recoil")
	battle.set_motion_enabled(true)
	var remaining: float=battle._flash.rat
	state.hits[0].life=.20;battle.set_snapshot(state)
	check(is_equal_approx(remaining,battle._flash.rat),"retained hit afterglow does not repeatedly restart flash")
	state.hits[0].life=.26;battle.set_snapshot(state)
	check(is_equal_approx(battle._flash.rat,battle.FLASH_LIFE),"a fresh hit restarts its own short flash")
	units[0].hp=40.0;battle.set_snapshot(state)
	check(battle._health_trails.human.echo>battle._health_trails.human.current,"health loss leaves a short readable damage trail")
	battle._process(.6)
	check(battle._health_trails.human.echo<1.0,"damage trail catches up instead of persisting")
	units[0].hp=100.0;battle.set_snapshot(state)
	check(battle._health_trails.human.echo==1.0,"healing resets the damage trail")
	units[0].position+=Vector2(.3,0);battle.set_snapshot(state)
	var sprite: AnimatedSprite2D=battle._sprites.human
	var distance: float=sprite.position.distance_to(battle._sprite_targets.human)
	battle._process(.02)
	check(distance>0.0 and sprite.position.distance_to(battle._sprite_targets.human)<distance,"snapshot motion interpolates only in the presentation")
	check(state.units[0].position==units[0].position and original.units[0].position==Vector2(3,3),"presentation never writes positions back into gameplay snapshots")
	units[1].visual="Monsters/Void/VoidMage";battle.set_snapshot(state)
	check(battle._sprites.rat.get_meta("visual")==units[1].visual,"reused enemy ID updates its art between waves")
	units[1].hp=0.0;units[1].phase="dead";battle.set_snapshot(state);battle._process(.2)
	var faded: float=battle._fade.rat
	battle.set_snapshot(state)
	check(battle._fade.rat==faded,"death without a clip keeps fading across snapshots")
	var height_before: float=battle.unit_height("human")
	battle.size=Vector2(900,700);battle._sync_sprites()
	check(battle.unit_height("human")<height_before and battle.unit_height("human")>=battle._cell_size().y*.90,"resizing preserves per-tile body proportions")
	var authored_units: Array=[
		actor("knight","Monsters/Undead/DreadKnight",Vector2(2,2)),
		actor("core","Monsters/Clockwork/TeslaCore",Vector2(4,2),"blue"),
		actor("giant","Monsters/Void/VoidBehemoth",Vector2(6,2)),
		actor("larva","Monsters/Void/VoidLarva",Vector2(4,4)),
		actor("ghost","Monsters/Undead/Wraith",Vector2(6,4)),
	]
	battle.set_snapshot({"map":state.map,"units":authored_units,"hits":[],"swings":{}})
	cell=battle._cell_size()
	for sample in authored_units:
		var id:=String(sample.id)
		var visual:=String(sample.visual)
		var definition: Dictionary=battle._library.entries[visual]
		var actual: AnimatedSprite2D=battle._sprites[id]
		var density: float=battle._library.pixel_density(visual)
		check(is_equal_approx(actual.scale.x*density,cell.y*battle.FIGURE_CELLS/50.0),"authored world pixel ruler is stable for "+id)
		check(is_equal_approx(battle.unit_height(id),float(definition.logical_body_height)*actual.scale.y*density),"body height excludes weapons and padding for "+id)
		var pivot: Array=definition.logical_pivot
		var anchor:=Vector2(float(pivot[0]),float(pivot[1]))*density
		var canvas: Vector2=actual.sprite_frames.get_frame_texture(&"idle",0).get_size()
		if actual.flip_h:anchor.x=canvas.x-anchor.x
		check((canvas*.5-actual.offset).is_equal_approx(anchor),"authored ground anchor survives team mirroring for "+id)
		var health: Rect2=battle._place_bar(sample,cell,[])
		check(health.end.y<battle._unit_center(sample,cell).y-battle._head_height(id)-3.0,"health bar clears the visible silhouette for "+id)
	check(is_equal_approx(battle.unit_height("core")/battle.unit_height("knight"),26.0/50.0),"small hovering core keeps its designed scale beside the knight")
	check(is_equal_approx(battle.unit_height("giant")/battle.unit_height("knight"),64.0/50.0),"giant keeps its designed scale beside the knight")
	check(battle.unit_height("larva")<battle.unit_height("knight")*.45,"tiny larva remains small in combat")
	check(is_equal_approx(battle.visual_cells("Monsters/Swamp/FungalGiant"),1.25),"authored geometry retains the giant's established display size")
	var core: AnimatedSprite2D=battle._sprites.core
	var core_bounds: Rect2=battle._figure_bounds["Monsters/Clockwork/TeslaCore"]
	var core_canvas: Vector2=core.sprite_frames.get_frame_texture(&"idle",0).get_size()
	check((core_bounds.end.y-core_canvas.y*.5+core.offset.y)*core.scale.y< -1.0,"hovering core keeps its authored gap above the ground")
	var shadow_visual:="Humans/Assassin/ShadowBlade"
	check(is_equal_approx(battle.visual_cells(shadow_visual),1.0),"human source ruler does not shrink ShadowBlade in combat")
	battle.set_snapshot({"map":state.map,"units":[actor("shadow",shadow_visual,Vector2(3,3))],"hits":[],"swings":{}})
	check(battle.unit_height("shadow")>=battle._cell_size().y*.90,"updated ShadowBlade retains a readable human combat height")
	check(battle._sprites.shadow.sprite_frames.has_animation(&"run"),"updated ShadowBlade has a dedicated movement animation")
	battle.clear()
	check(battle._sprites.is_empty() and battle._health_trails.is_empty() and battle._sprite_targets.is_empty(),"clearing a battle removes actors and all transient presentation state")
	battle.queue_free();await process_frame
	print("RESULT: %s checks, %s failures"%[checks,failures]);quit(1 if failures else 0)
