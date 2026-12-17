extends SceneTree
## Headless worker, one validated request per process. Only verdicts go to stdout.
const Race = preload("res://scripts/models/expedition/race.gd")
const Store = preload("res://scripts/services/save_store.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var request: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var result := {}
	if request.has("state"):
		var checked := Store.validate(request.state)
		result.valid = not checked.is_empty() and EconomyLedger.detect_pollution(checked).is_empty()
	else:
		var results := []
		for plan: Dictionary in request.plans:
			var score := Race.run(request.room, plan)
			if score.is_empty():
				quit(2)
				return
			results.append(score)
		result.scores = results
	print("VERDICT ", JSON.stringify(result))
	quit()
