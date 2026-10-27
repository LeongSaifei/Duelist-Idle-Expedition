extends "res://scripts/views/character_browser.gd"
## Interactive roster specialization. Shared components own presentation;
## GameView/GameController own recruitment, growth, equipment and party commands.

signal deployed_selected(id: String)
@onready var lineup: VBoxContainer = $Index/Content/Header/PartyLineup

func _ready() -> void:
	super._ready()
	filter = $Index/Content/Filters/Filter
	lineup.character_selected.connect(func(id): deployed_selected.emit(id))

func adapt_layout() -> void:
	super.adapt_layout()
	if is_node_ready():
		lineup.slots.visible = size.y >= 300
