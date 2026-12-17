extends SceneTree
const Battle=preload("res://scripts/views/expedition/battle/expedition_battle.gd")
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
	var expected_ruler: float = cell.y * battle.FIGURE_CELLS / battle.AUTHORED_BODY_RULER
	check(is_equal_approx(battle._sprites.human.scale.x * battle._library.pixel_density("Humans/Knight/Bulwark"), expected_ruler),"human uses the shared world pixel ruler")
	check(is_equal_approx(battle._sprites.rat.scale.x * battle._library.pixel_density("Monsters/Swamp/Infiltrator"), expected_ruler),"rat shares the exact same world pixel density as humans")
	check(is_equal_approx(battle._sprites.bat.scale.x * battle._library.pixel_density("Monsters/Undead/Scout"), expected_ruler),"bat shares the exact same world pixel density as humans")
	check(human_height>=cell.y*.75,"human readable height preserves source-art proportions")
	check(battle.unit_height("rat")<human_height*.60,"rat stays visibly smaller than a human at source pixel density")
	var bat_bounds: Rect2=battle._figure_bounds["Monsters/Undead/Scout"]
	check(is_equal_approx(battle.unit_height("bat"), bat_bounds.size.y * expected_ruler / battle._library.pixel_density("Monsters/Undead/Scout")),"bat preserves its true source-art height at shared pixel density")
	var rat: AnimatedSprite2D=battle._sprites.rat
	var rat_bounds: Rect2=battle._figure_bounds["Monsters/Swamp/Infiltrator"]
	check(is_equal_approx(rat_bounds.size.x*rat.scale.x, rat_bounds.size.x * expected_ruler / battle._library.pixel_density("Monsters/Swamp/Infiltrator")),"animal width follows true source-art aspect and world pixel density")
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
	check(not battle._show_health_bar(units[0]) and not battle._show_health_bar(units[2]), "untouched full-health fighters and small creatures use quiet faction markers")
	var chief: Dictionary=units[0].duplicate()
	chief.boss=true
	check(battle._show_health_bar(chief),"a full-health leader retains its bar")
	var bars: Array=[]
	var bar: Rect2=battle._place_bar(units[0],cell,bars)
	check(bar.size.y<=4 and bar.size.x<human_height,"health bar remains a slim head-sized accent")
	check(bar.end.y<=3*cell.y-human_height-4,"health bar is anchored above visible hair, not above canvas padding")
	var crowded:=true
	for i in range(8):
		var another: Rect2=battle._place_bar(units[0],cell,bars)
		for existing in bars.slice(0,bars.size()-1):crowded=crowded and not (existing as Rect2).grow(1).intersects(another)
	check(crowded,"a crowded melee has separate health bars")
	var mixed: Array=[]
	var first:=battle._place_bar(chief,cell,mixed)
	var second:=battle._place_bar(units[0],cell,mixed)
	check(second.end.y<=first.position.y-3 and second.size.y<first.size.y, "crowded regular and boss bars leave room for their pixel terminals")
	var tiny:=battle._place_bar(units[1],cell,[])
	check(tiny.size.x<bar.size.x and tiny.size.y==2, "small creatures get a short two-pixel lane")
	state.hits=[{"source_id":"human","target_id":"rat","position":Vector2(5,3),"life":.26}]
	battle.set_snapshot(state);battle._process(.08)
	check((rat.material.get_shader_parameter("reaction_pose") as Vector3).x > 0.0 and rat.position == battle._sprite_targets.rat, "a hit from the left recoils around the planted foot")
	battle.set_motion_enabled(false)
	check((rat.material.get_shader_parameter("reaction_pose") as Vector3).is_zero_approx(), "reduced motion immediately settles an active recoil")
	battle.set_motion_enabled(true)
	check(battle._show_health_bar(units[1]),"a fresh hit reveals the bar even at full HP")
	var remaining: float=battle._flash.rat
	state.hits[0].life=.20;battle.set_snapshot(state)
	check(is_equal_approx(remaining,battle._flash.rat),"retained hit afterglow does not repeatedly restart flash")
	state.hits[0].life=.26;battle.set_snapshot(state)
	check(is_equal_approx(battle._flash.rat,battle.FLASH_LIFE * 0.69),"a fresh hit restarts its own short flash")
	battle._process(battle.HIT_BAR_SECONDS+.01)
	battle.set_snapshot(state)
	check(not battle._show_health_bar(units[1]),"an old hit in a repeated snapshot cannot keep a healthy unit visible")
	units[0].hp=40.0;battle.set_snapshot(state)
	check(battle._health_trails.human.echo>battle._health_trails.human.current,"health loss leaves a short readable damage trail")
	battle._process(.6)
	check(battle._health_trails.human.echo<1.0,"damage trail catches up instead of persisting")
	battle._process(battle.HIT_BAR_SECONDS+.01)
	check(battle._show_health_bar(units[0]),"injured units stay visible after the recent-hit timer")
	units[0].hp=100.0;battle.set_snapshot(state)
	check(not battle._show_health_bar(units[0]),"healing fully after the hold returns the unit to its marker")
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
	check(battle.unit_height("human")<height_before and battle.unit_height("human")>=battle._cell_size().y*.75,"resizing preserves per-tile source-art body proportions")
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
	check(is_equal_approx(battle.visual_cells("Monsters/Swamp/FungalGiant"),54.0/50.0),"authored geometry keeps the giant's true world-pixel height ratio")
	var core: AnimatedSprite2D=battle._sprites.core
	var core_bounds: Rect2=battle._figure_bounds["Monsters/Clockwork/TeslaCore"]
	var core_canvas: Vector2=core.sprite_frames.get_frame_texture(&"idle",0).get_size()
	check((core_bounds.end.y-core_canvas.y*.5+core.offset.y)*core.scale.y< -1.0,"hovering core keeps its authored gap above the ground")
	var shadow_visual:="Humans/Assassin/ShadowBlade"
	check(is_equal_approx(battle.visual_cells(shadow_visual),38.0/50.0),"ShadowBlade uses its true 38px logical body height on the shared pixel ruler")
	battle.set_snapshot({"map":state.map,"units":[actor("shadow",shadow_visual,Vector2(3,3))],"hits":[],"swings":{}})
	check(is_equal_approx(battle._sprites.shadow.scale.x*battle._library.pixel_density(shadow_visual),battle._cell_size().y*battle.FIGURE_CELLS/50.0),"ShadowBlade matches the global world pixel density")
	check(battle.unit_height("shadow")>=battle._cell_size().y*.75,"updated ShadowBlade retains a readable source-proportion combat height")
	check(battle._sprites.shadow.sprite_frames.has_animation(&"run"),"updated ShadowBlade has a dedicated movement animation")
	_check_impacts(battle,state.map)
	_check_impact_protocol()
	_check_spell_impacts(battle,state.map)
	battle.clear()
	check(battle._sprites.is_empty() and battle._health_trails.is_empty() and battle._sprite_targets.is_empty(),"clearing a battle removes actors and all transient presentation state")
	_test_combat_sounds(battle, state.map)
	battle.queue_free();await process_frame
	print("RESULT: %s checks, %s failures"%[checks,failures]);quit(1 if failures else 0)

func _check_impacts(battle: Battle, map: Dictionary) -> void:
	var units := [actor("bow","Humans/Knight/Bulwark",Vector2(3,3)),
		actor("armor","Monsters/Undead/DreadKnight",Vector2(3,3),"blue")]
	var arrow := {"serial":101,"kind":"arrow","source_id":"bow","target_id":"armor",
		"position":Vector2(3,3),"incoming":Vector2.RIGHT,"life":.26}
	var state := {"map":map,"units":units,"hits":[arrow],"swings":{}}
	battle.set_snapshot(state)
	var target: AnimatedSprite2D = battle._sprites.armor
	var attacker: AnimatedSprite2D = battle._sprites.bow
	check(target.material.get_shader_parameter("impact_from")==Vector2.LEFT and not battle._flash.has("bow"),
		"even at identical positions the last arrow segment lights only the struck unit's entry side")
	target.animation=&"run"
	target.frame=5
	var frame := target.sprite_frames.get_frame_texture(target.animation,target.frame) as AtlasTexture
	var pixels := frame.get_image()
	var contacts: Array[Vector2] = []
	for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		var point: Vector2 = battle._body_contact("armor",Vector2.ZERO,direction,battle._cell_size())+battle._board_rect().position
		contacts.append(point)
		var texel := target.transform.affine_inverse()*point-target.offset+frame.get_size()*.5
		if target.flip_h: texel.x=frame.get_width()-texel.x
		var index := Vector2i((texel-frame.margin.position).floor())
		check(Rect2i(Vector2i.ZERO,pixels.get_size()).has_point(index) and pixels.get_pixelv(index).a>.5,
			"impact touches a visible texel in the mirrored, cropped run frame for "+str(direction))
	check(contacts[0].x<contacts[1].x and contacts[2].y>contacts[3].y,"opposite approaches land on opposite silhouette edges")
	var second := arrow.duplicate()
	second.merge({"serial":102,"kind":"melee","target_id":"bow","source_id":"armor","incoming":Vector2.LEFT},true)
	state.hits.append(second)
	state.swings={"armor":1}
	battle.set_snapshot(state)
	var kept: Vector2 = battle._hit_marks[102].cut
	check(battle._hit_marks.size()==2 and battle._hit_marks[101].cool!=battle._hit_marks[102].cool,
		"simultaneous hits at the same position retain independent source accents")
	state.swings.armor=2
	battle.set_snapshot(state)
	check(battle._hit_marks[102].cut==kept,"an existing cut keeps its release angle when the attacker starts another clip")
	attacker.animation=&"attack1"
	var down := battle._swing_tangent(attacker,Vector2.RIGHT)
	check(down.is_equal_approx(battle._swing_tangent(attacker,Vector2.DOWN)),"a diagonal engagement preserves the blade angle of the displayed frame")
	attacker.flip_h=true
	var mirror := battle._swing_tangent(attacker,Vector2.LEFT)
	attacker.animation=&"attack2"
	check(down.y>0.0 and down.is_equal_approx(Vector2(-mirror.x,mirror.y)) and battle._swing_tangent(attacker,Vector2.LEFT).y<0.0,
		"downstroke and returning cut mirror with the attacking sprite")

func _check_impact_protocol() -> void:
	var fixture := preload("res://scripts/battle_core/point_circle/config.gd").load_file("res://tests/fixtures/point_circle/hardest_8v12.json")
	var ordinary := preload("res://scripts/battle_core/point_circle/sim.gd").new()
	var visual := preload("res://scripts/battle_core/point_circle/sim.gd").new()
	visual.include_impact_directions=true
	visual.include_audio_release_ticks=true
	for sim in [ordinary,visual]:
		sim.start(fixture.data.map,fixture.data.placements,fixture.data.classes,fixture.data.options)
	var hits := 0
	var identical := true
	for tick in 600:
		ordinary.step()
		visual.step()
		var snapshot := visual.snapshot()
		for unit in snapshot.units:
			unit.erase("release_index")
		for projectile in snapshot.projectiles:
			projectile.erase("release_index")
			projectile.erase("launch_position")
			projectile.erase("source_id")
		var events := visual.drain_events()
		for event in events:
			event.erase("release_index")
			event.erase("release_tick")
			if event.type == "hit":
				event.erase("projectile_id")
			event.erase("weight")
			event.erase("heavy")
			event.erase("recipients")
			event.erase("heavy_recipients")
			if event.erase("incoming"): hits+=1
		if snapshot!=ordinary.snapshot() or events!=ordinary.drain_events():
			identical=false
			break
	check(identical and hits>0,"600 ticks with impact telemetry preserve all combat states, events and timing")

func _check_spell_impacts(battle: Battle, art_map: Dictionary) -> void:
	var sim := preload("res://scripts/battle_core/point_circle/sim.gd").new()
	var expedition := preload("res://scripts/models/expedition/expedition.gd").new()
	sim.include_impact_directions=true
	sim.include_audio_release_ticks = true
	var layout := {"id":"blasts","name":"blasts","width":8,"height":1,
		"terrain":["........"],"deployment":["10002220"]}
	var positions := [0,4,5,6]
	var placements := []
	for x in positions:
		placements.append({"id":str(x),"team":"red" if x==0 else "blue","class_id":"mage","position":Vector2(x+.5,.5)})
	var errors := sim.start(layout,placements,preload("res://scripts/battle_core/point_circle/config.gd").classes(),{})
	check(errors.is_empty(),"spell readback fixture starts")
	if not errors.is_empty():return
	var pending := []
	var spell := {"aoe_radius":1.1,"damage":2.,"source_id":"0","team":"red","spawn_tick":0}
	sim._units_by_id["5"].hp=1.
	var centers := [4.5, 6.5, 0.5]
	for i in centers.size():
		spell["id"] = "proj_%d" % i
		var x: float = centers[i]
		sim._explode(spell,Vector2(x,.5),1,pending)
	sim._apply_damage(pending,1)
	expedition._sim=sim
	expedition._drain()
	var hits := expedition._hits
	check(hits.size() == 3, "each projectile records one impact including a miss")
	if hits.size() != 3:
		return
	for i in hits.size():
		check(hits[i].get("projectile_id") == "proj_%d" % i, "impact preserves projectile identity and order %d" % i)
	check(hits[0].get("release_tick", -1) == 0, "expedition preserves projectile release tick in the hit snapshot")
	check(hits.size()==3 and hits[0].recipients==["4","5"] and hits[1].recipients==["6"],
		"simultaneous blasts keep their individual damage recipients, including a shared lethal target")
	check(hits[2].position==Vector2(.5,.5) and hits[2].recipients.is_empty(),"a miss records the actual landing point without tagging a nearby ally")
	var units := []
	for id in ["4","5","6","0"]:
		units.append(actor(id,"Humans/Knight/Bulwark",Vector2(4,3),"red" if id=="0" else "blue"))
	battle.set_snapshot({"map":art_map,"units":units,"hits":[hits[0],hits[2]]})
	# Actor shader parameters are published during the presentation tick.
	battle._process(1.0 / 60.0)
	for id in ["4","5","6","0"]:
		var rim: Variant = battle._sprites[id].material.get_shader_parameter("ember_rim")
		check(rim is float and (rim > 0.0 if id in ["4","5"] else is_zero_approx(rim)),
			"overlapping figures use the recorded blast membership for "+id)
	battle._process(expedition.SPELL_HIT_LIFE+.01)
	var expired: Variant = battle._sprites["5"].material.get_shader_parameter("ember_rim")
	check(expired is float and is_zero_approx(expired), "the spell rim expires between snapshots")

func _test_combat_sounds(battle: Control, layout: Dictionary) -> void:
	battle.clear()
	battle.set_motion_enabled(false)
	var heard: Array[String] = []
	battle.sfx_requested.connect(func(kind: String, _volume: float, _side: int): heard.append(kind))
	var archer := actor("a", "Humans/Knight/Bulwark", Vector2(2, 3))
	archer.class_id = "archer"
	var boss := actor("b", "Monsters/Void/VoidMage", Vector2(5, 3), "blue")
	boss.boss = true
	boss.class_id = "mage"
	var state := {"map": layout, "units": [archer, boss], "swings": {}}
	battle.set_snapshot(state)
	state.swings.a = 1
	boss.phase = "windup"
	battle.set_snapshot(state)
	battle.set_snapshot(state)
	check(heard.count("actor:Humans/Knight/Bulwark:attack1") == 1 and heard.count("boss_windup") == 1, "repeated snapshots preserve one shot and one boss warning with reduced motion")
	heard.clear()
	boss.class_id = "warrior"
	boss.phase = "backswing"
	state.swings.b = 2
	battle.set_snapshot(state)
	battle.set_snapshot(state)
	check(heard.size() == 2 and heard.has("boss_windup") and heard.any(func(k): return k.begins_with("actor:Monsters/Void/VoidMage:")), "instant melee boss attack plays one drum on release")
	heard.clear()
	boss.hp = 0
	archer.hp = 0
	battle.set_snapshot(state)
	battle.set_snapshot(state)
	check(heard.count("ally_down") == 1 and heard.count("boss_down") == 1, "boss and ally falls are independently audible once")
	battle.hide()
	archer.hp = 100
	battle.set_snapshot(state)
	heard.clear()
	state.swings.a = 2
	battle.set_snapshot(state)
	battle.show()
	battle.set_snapshot(state)
	check(heard.is_empty(), "returning to the board does not replay an offscreen shot")

	battle._record_landing("caster", 18, "Monsters/Undead/Lich", "frost_cast")
	battle._record_landing("caster", 23, "Monsters/Undead/Lich", "attack")
	check(battle._landing_cue({"source_id": "caster", "release_tick": 18}, "fireball_boom") == "ice_impact"
		and battle._landing_cue({"source_id": "caster", "release_tick": 23}, "fireball_boom") == "fireball_boom",
		"a later cast does not replace an earlier projectile's landing timbre")

	battle.clear()
	heard.clear()
	archer.hp = 100
	boss.hp = 100
	boss.boss = false
	state.swings = {}
	state.hits = [{"serial": 101, "source_id": "a", "target_id": "b", "release_tick": 34, "kind": "melee", "life": 0.3}]
	state.damage_popups = [{"serial": 102, "source_id": "a", "target_id": "b", "release_tick": 34, "kind": "melee", "amount": 40.0}]
	battle.set_snapshot(state)
	battle.set_snapshot(state)
	check(heard.count("heavy_hit") == 1 and not heard.has("blade_hit"), "one heavy contact replaces its ordinary impact, including on duplicate snapshots")
