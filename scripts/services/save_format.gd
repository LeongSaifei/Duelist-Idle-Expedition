extends RefCounted
## Current save version and numeric shape checks for decoded JSON.
const CURRENT_VERSION := 15


static func whole(value: Variant, low: int, high: int) -> bool:
	if not (value is int or value is float):
		return false
	return is_finite(float(value)) and float(value) == floor(float(value)) and value >= low and value <= high
