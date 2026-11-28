extends PanelContainer
## Common scrolling dossier and fixed action area; pages supply their content.
@onready var scroll: ScrollContainer = $Body/Scroll
@onready var content: VBoxContainer = $Body/Scroll/Content
@onready var actions: VBoxContainer = $Body/Actions
func _ready() -> void:
	actions.visible = actions.get_child_count() > 0
