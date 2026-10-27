# Battle core contract v2 (2026-10-17)

Implementation authorization received. Requirements: BATTLE_CORE_REQUIREMENTS.md; task plan: BATTLE_CORE_TODO.md. This contract fixes module boundaries; Codex owns changes here.

## Files and ownership
- dsh core worker: scripts/battle_core/battle_config.gd, scripts/battle_core/battle_sim.gd only.
- dsh UI worker: scripts/battle_lab/battle_lab.gd, scripts/battle_lab/board_view.gd only.
- Codex: scenes/tools/battle_lab.tscn, startup tools, docs, integration and final fixes.
- Test worker (later): tests/battle_core/test_battle_core.gd only.
No existing game scripts, save files, project.godot or Git actions by workers. No global class_name declarations (use preload).

## Coordinate and config schema
One cell = 1 world unit; x right, y down; top-left origin. Deploy at Vector2(column+0.5,row+0.5).
Map dictionary: {id:String,name:String,width:int,height:int,deployment:Array[String]}.
Teams: "red", "blue". Class IDs: "tank", "warrior", "mage", "archer".
Placement dictionary: {id:String,team:String,class_id:String,position:Vector2}. IDs unique and stable.
Class definition keys: hp,damage,attack_interval,range,windup,backswing,move_speed,radius,projectile_speed,aoe_radius (all numeric).
Config script extends RefCounted. Static methods classes()->Dictionary, maps()->Array. Always return fresh copies.
Initial candidates (tunable, not balance promises):
 tank: hp=300 damage=12 interval=1.2 range=0.15 windup=0 backswing=0.15
 warrior: hp=180 damage=30 interval=1.2 range=0.15 windup=0 backswing=0.15
 mage: hp=100 damage=35 interval=1.8 range=2.5 windup=0.3 backswing=0.2 projectile_speed=5 aoe_radius=0.8
 archer: hp=100 damage=28 interval=1.2 range=3.5 windup=0.2 backswing=0.15 projectile_speed=7
All move_speed=1.5 radius=0.3; unused projectile/aoe keys can be 0. Test panel may tune positive values. Melee windup remains 0. Require interval>=windup+backswing and >0; valid non-negative range/damage/windup/backswing/aoe; hp,radius,move_speed positive finite; ranged projectile speed positive finite. Reject invalid values, no silent global mutation.
Maps: normal 10x8 rows "1110000222" repeated 8 times; interleaved rows ["11022","11022","22011","11022","11022"]. Body must fit in board, radius <=0.5 for valid deployment centers. Deployment exact cell centers, one unit per cell.

## Model API (battle_sim.gd extends RefCounted)
const STEP := 1.0/60.0
start(map:Dictionary, placements:Array, definitions:Dictionary={}, options:Dictionary={}) -> Array[String]
  validates; no partial new match on failure; defaults classes if definitions empty. Success resets entire match and starts it.
  options: max_units:int=4,timeout:float=120.0,retarget_interval:float=0.2,random_seed:int=0,target_epsilon:float=1e-5. Seed must be TYPE_INT; epsilon must be positive finite.
step() -> void: advance exactly STEP unless finished/not started. UI owns real-time accumulator and pause.
snapshot() -> Dictionary: detached data; keys tick:int,time:float,status:String("idle"/"running"/"finished"),result:String(""/"red"/"blue"/"draw"),units:Array,projectiles:Array,random_seed:int,target_epsilon:float.
drain_events() -> Array: return new events and clear pending queue. Events contain tick,time,type and event-specific data.
Unit snapshot keys: id,team,class_id,position:Vector2,hp,max_hp,radius,range,target_id:String ("" if none),phase:String.
Projectile snapshot keys: id,team,kind:String("arrow"/"fireball"),position:Vector2,destination:Vector2,target_id:String,aoe_radius:float.
Event types at least: attack,projectile_spawn,hit,damage,death,result. damage includes source_id,target_id,amount,position; hit includes position,kind,aoe_radius; result includes result.

## Deterministic simulation
No scene tree, OS clocks, global randomness or UI dependencies. Stable iteration/candidate order from placement IDs. A match-local RandomNumberGenerator resets to options.random_seed on each successful start. Core never reads time. Compute the actual minimum edge distance first; uniformly sample only enemies whose distance minus this minimum is strictly less than target_epsilon. A unique candidate consumes no randomness. In-range locks remain unchanged; only acquisition/reacquisition samples. Same seed, IDs, inputs and rule version reproduce the match; renaming IDs can change assignments in tied cases. Randomness permits symmetric setups to diverge in a single match, with no guaranteed draw. Body edge distance=max(0,center distance-r1-r2). Bodies never block or push; clamp movement to radius inset of board. Zero length direction safe.
Movement/target decisions all read the same phase-start geometry. Calculate every movement intent without changing any position, then commit all positions together before windup/release phases. Moving acquires nearest live enemy every retarget_interval. In range locks. Leave range outside committed windup => moving/retarget. During windup do not switch due to range, even if original target leaves; cancel only if target dies/invalid.
Schedule next allowed release from actual previous release + attack_interval. Start next windup early enough to include windup inside interval, but after backswing, and never release before next_allowed_release. Initial attack may begin windup immediately. Cancel windup preserves existing release deadline (no cooldown reset); new windup duration must still complete. Cooldown may move when enemy is out of range, but windup/backswing may not. Melee windup=0; no release distance recheck.
All releases and due projectile hits in a tick use pre-damage alive state; gather damage then apply together, then mark deaths. Thus simultaneous attacks are not canceled merely because red iterates first. Start-of-tick already-dead targets invalid. New projectiles move starting next tick (no free delta on spawn). Arrow homes, vanishes if target already dead; fireball fixed destination captured at release. Both ignore units and continue after owner death. AOE circle intersection inclusive, no friendly damage.
Finish only after one/both teams have no living units AND all projectiles are settled; both dead => draw. If last team dies and remaining projectiles can still kill, wait. Timeout at fixed simulation deadline stops match as draw (after that tick's due effects); timeout overrides unresolved projectiles. Publish one result event only; no steps after finished. Empty teams rejected at start.

## UI and scene
battle_lab.gd extends Control, board_view.gd extends Control. Codex scene has one full-rect Control with battle_lab.gd attached; UI creates children in code. UI preload core scripts.
BoardView has configure(map:Dictionary), set_placements(placements:Array), set_battle_snapshot(snapshot:Dictionary), set_debug_enabled(enabled:bool), set_editable(enabled:bool), add_effect(event:Dictionary), clear_effects().
BoardView signals cell_clicked(cell:Vector2i,button:int), unit_dragged(unit_id:String,cell:Vector2i). Controller owns validation/mutation. Show hovered/selected cells as useful; deterministic identity. Render non-square boards with equal-sized square cells. Keep screen/world mapping correct under resizing.
Controller builds sidebar, scrollable class parameters, map selector, red/blue & class selection, max-unit spinbox, start/pause/reset/clear, step, 0.5/1/2 speed, debug toggle, event log, result/time/alive counters. Clear only selected team (label explicitly); reset whole match. Right-click unit delete; left-click deploy; drag to empty valid cell. Defaults populate red/blue with one each class so first launch can demonstrate. Pause/playing disables edits, map, parameter and roster controls; reset returns preparation. Map switch confirmation clears placements and keeps class defs. Cap log to recent 300 lines.
Smoke entry: tools/pve/Start-BattleLab.ps1 -SmokeTest runs tests/battle_core/test_battle_lab_smoke.gd. It checks controller integration and writes artifacts/battle_lab_setup.png and battle_lab_combat.png when graphics are available. test_battle_lab_input.gd independently pushes mouse events through the Godot viewport GUI dispatch. Neither is claimed as native OS mouse verification.

## Testability
Tests must preload scripts and run as SceneTree via --headless --path REPO --script res://tests/battle_core/test_battle_core.gd. Existing tests/test_runner.gd left unchanged. No real save writes. Snapshot may include extra debug fields for cooldown deadlines if documented.

## Seed controls (v2)
UI defaults to time seed: reads clock once at battle start, generates a monotonically increasing microsecond seed, and passes the integer to core. Display seed in a text field and opening event log; disable time mode to edit/reuse a seed. Reset retains the displayed seed; next automatic start generates a new one. All seed controls lock during a battle. Replay requires the same map, IDs/placements, class parameters and rule version in addition to seed. Old v1 replays are not compatible with v2 movement/random targeting. Core direct callers use deterministic seed 0 by default.
