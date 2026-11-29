extends "res://scripts/models/game_model.gd"
## Test adapter for the camp simulator used by pre-expedition regression fixtures.
const Loop = preload("res://tests/fixtures/legacy_camp_battle/camp_battle_loop.gd")

signal hit(side: String, index: int, amount: int, skill: bool)

var allies: Array = []
var enemies: Array = []
var running := false
var battle_started := false
var speed := 1
var rest := 0.0
var combat_clock := 0.0
var status := GameText.interface("game_model.status")


func _init(start_immediately := false) -> void:
	super()
	if start_immediately:
		begin_battle()


func begin_battle() -> void:
	Loop.begin(self)


func stop_battle() -> void:
	Loop.stop(self)


func tick(delta: float) -> void:
	super.tick(delta)
	if delta > 0.0:
		Loop.advance(self, delta)


func restore_state(value: Dictionary) -> void:
	running = false
	battle_started = false
	allies.clear()
	enemies.clear()
	speed = 1
	rest = 0.0
	combat_clock = 0.0
	super.restore_state(value)


func _notify_party_changed(team := 0) -> void:
	if team == 0 and battle_started:
		begin_battle()
		notify_message(CopyCatalog.FEEDBACK["party_restarted"])
	else:
		super._notify_party_changed(team)
