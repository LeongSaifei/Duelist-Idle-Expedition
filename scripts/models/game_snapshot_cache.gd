extends RefCounted
## Keeps detached projections and their input values. A revision advances only
## when the projected output changes, including changes from ticks and restores.

var _inputs: Dictionary[String, Array] = {}
var _slices: Dictionary[String, Dictionary] = {}
var _domain_rev: Dictionary[String, int] = {}


func read(domain: String, dependencies: Array, project: Callable) -> Dictionary:
	if not _inputs.has(domain) or _inputs[domain] != dependencies:
		_inputs[domain] = dependencies.duplicate(true)
		return record(domain, project.call())
	return _slices[domain]


func record(domain: String, projection: Dictionary) -> Dictionary:
	if not _slices.has(domain) or _slices[domain] != projection:
		_slices[domain] = projection.duplicate(true)
		_domain_rev[domain] = revision(domain) + 1
	return _slices[domain]


## Only the local merge buffer is edited. Each domain owns disjoint top-level keys.
func detach(snapshot: Dictionary, domains: Array, since: Dictionary) -> Dictionary:
	if since.get("source") == get_instance_id():
		for domain in domains:
			if _slices.has(domain) and since.get(domain, -1) == revision(domain):
				for key in _slices[domain]:
					snapshot.erase(key)
	return snapshot.duplicate(true)


func revision(domain: String) -> int:
	return int(_domain_rev.get(domain, 0))


func revisions() -> Dictionary:
	var copy := _domain_rev.duplicate()
	copy["source"] = get_instance_id()
	return copy
