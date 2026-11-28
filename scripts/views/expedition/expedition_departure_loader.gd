extends RefCounted
## Warms the map and sprite resources needed by one departure request.

const Specs = preload("res://scripts/views/expedition/expedition_page_specs.gd")

enum Status { CANCELLED, REQUEST_FAILED, LOAD_FAILED, READY }

class Result:
	var status := Status.CANCELLED
	var resources: Array[Resource] = []


static func paths_for(assets: Dictionary, characters: Dictionary, party: Array, enemies: Array) -> Array[String]:
	var paths: Array[String] = []
	for id in Specs.DEPARTURE_ART_IDS:
		var path := "res://" + str(assets.get(id, {}).get("atlas", ""))
		if ResourceLoader.exists(path) and not paths.has(path):
			paths.append(path)
	var visuals: Array = []
	for entry in party:
		visuals.append(entry.visual)
	visuals.append_array(enemies)
	for visual in visuals:
		var path: String = characters.get(visual, {}).get("resource", "")
		if not path.is_empty() and not paths.has(path):
			paths.append(path)
	return paths


## Resources stay retained by the caller through the synchronous start signal.
static func prepare(tree: SceneTree, paths: Array[String], began: int,
		is_current: Callable, report_progress: Callable) -> Result:
	var result := Result.new()
	await tree.process_frame
	for i in paths.size():
		if not _is_current(is_current):
			return result
		var path := paths[i]
		if not ResourceLoader.exists(path):
			continue
		var progress: Array = []
		var state := ResourceLoader.load_threaded_get_status(path, progress)
		if state == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if ResourceLoader.load_threaded_request(path) != OK:
				result.status = Status.REQUEST_FAILED
				return result
			state = ResourceLoader.load_threaded_get_status(path, progress)
		while state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not _is_current(is_current):
				return result
			var fraction := float(progress[0]) if not progress.is_empty() else 0.0
			report_progress.call((i + fraction) / paths.size() * 100.0, -1, paths.size())
			await tree.process_frame
			state = ResourceLoader.load_threaded_get_status(path, progress)
		if not _is_current(is_current):
			return result
		if state != ResourceLoader.THREAD_LOAD_LOADED:
			result.status = Status.LOAD_FAILED
			return result
		result.resources.append(ResourceLoader.load_threaded_get(path))
		report_progress.call(float(i + 1) / paths.size() * 100.0, i + 1, paths.size())
		await tree.process_frame
	while Time.get_ticks_msec() - began < 200:
		if not _is_current(is_current):
			return result
		await tree.process_frame
	if _is_current(is_current):
		result.status = Status.READY
	return result


static func _is_current(check: Callable) -> bool:
	return check.is_valid() and bool(check.call())
