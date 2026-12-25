extends RefCounted
## What the graphics card is asked to work out. A power of a number below zero is
## no number at all: at the edge of a surface the interpolated values reach a
## little past their range, and the glow then spreads such a dot over the picture
## as white flicker (it stood round the ship's legs once).

const FOLDER := "res://assets/shaders/"
const SAFE := ["abs(", "max(", "clamp(", "1.0 - clamp(", "smoothstep("]
## file -> what its power is taken of, looked at one by one: never below zero.
const KNOWN := {"space_air.gdshader": ["k"], "space_sky.gdshader": ["h.z"]}


func test_no_power_of_a_number_below_zero() -> bool:
	var ok := true
	var n := 0
	for f in DirAccess.get_files_at(FOLDER):
		if not f.get_extension() in ["gdshader", "gdshaderinc"]:
			continue
		var text := FileAccess.get_file_as_string(FOLDER + f)
		var at := text.find("pow(")
		while at >= 0:
			var what := text.substr(at + 4, 60).get_slice("\n", 0).strip_edges()
			var fine := SAFE.any(func(s: String) -> bool: return what.begins_with(s))
			for k: String in KNOWN.get(f, []):
				fine = fine or what.begins_with(k + ",")
			if not fine:
				push_error("%s: pow(%s … may be taken of a number below zero" % [f, what])
				ok = false
			n += 1
			at = text.find("pow(", at + 4)
	if n < 20:
		push_error("only %d powers were found" % n)
		return false
	return ok


## Hashed cells (floor() of a place in the world) stand on thin things as bars
## that jump from picture to picture while the camera moves.
func test_the_dust_on_the_legs_has_a_soft_edge() -> bool:
	var ok := true
	for f: String in ["outpost_flight.gdshader", "outpost_window.gdshader"]:
		var text := FileAccess.get_file_as_string(FOLDER + f)
		if text.contains("floor(") or not text.contains("dust_line(world)"):
			push_error("%s: the dust stands in bars again" % f)
			ok = false
	return ok
