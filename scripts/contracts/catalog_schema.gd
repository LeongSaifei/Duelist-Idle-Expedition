extends RefCounted
## Lightweight runtime JSON schema validator shared by gameplay catalogs and content editor checks.


static func check(value: Variant, shape: Variant, path: String, errors: Array[String]) -> Variant:
	if shape is Dictionary and shape.has("$number"):
		var number: Variant = check(value, shape["$number"], path, errors)
		if (number is int or number is float) and (number < shape.min or number > shape.get("max", INF)):
			errors.append("%s: expected number in [%s, %s]" % [path, shape.min, shape.get("max", INF)])
		return number
	if shape is Dictionary and value is Dictionary:
		if shape.has("*"):
			for key in value:
				value[key] = check(value[key], shape["*"], path + "/" + key, errors)
			return value
		for field: String in shape:
			var key := field.trim_suffix("?")
			if value.has(key):
				value[key] = check(value[key], shape[field], path + "/" + key, errors)
			elif field == key:
				errors.append(path + "/" + key + ": required")
		for key: String in value:
			if not shape.has(key) and not shape.has(key + "?"):
				errors.append(path + "/" + key + ": unknown field")
		return value
	if shape is Array and shape.size() == 1 and value is Array:
		for index in value.size():
			value[index] = check(value[index], shape[0], "%s/%d" % [path, index], errors)
		return value
	match shape:
		"string":
			if value is String: return value
		"bool":
			if value is bool: return value
		"int", "float":
			if (value is float or value is int) and is_finite(float(value)):
				if shape == "float": return float(value)
				if float(value) == floorf(float(value)) and absf(float(value)) <= 9007199254740991.0:
					return int(value)
	errors.append("%s: invalid value for schema" % path)
	return value
