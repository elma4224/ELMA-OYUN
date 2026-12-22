extends RefCounted
## What a player's hand would do next at the drones' repair stand: which tool to
## take, where the pointer goes, whether the button is down. The robot turns it
## into real mouse events, tests/test_repair.gd calls DroneWork with it.

var _t := 0.0
var _wait := 0.0


## {"at": where the pointer goes, "down": the button, "tool": to pick up first (or missing)}
func next(w: DroneWork, delta: float) -> Dictionary:
	_t += delta
	var up := {"at": w.mouse, "down": false}
	var s := w.now()
	if s.is_empty():
		return up
	var list := w.targets()
	if list.is_empty():
		_wait = 0.0
		if w.pressing and s["do"] in ["undo", "drive", "drip", "fit"]:      # the button stays down while a screw flies
			return {"at": w.mouse, "down": true}
		return up
	if not w.is_still():
		return up
	if s.has("tool") and w.tool != s["tool"]:
		return {"at": w.mouse, "down": false, "tool": s["tool"]}
	var t: Dictionary = list[0]
	for q: Dictionary in list:
		if q["id"] == w.plug or w.pressing and q["id"] == w.aim:
			t = q
	var p := w.room.camera.unproject_position(t["at"])
	match s["do"]:
		"rub":
			var r := w.radius_on_screen(t) * 0.7
			return {"at": p + Vector2(cos(_t * 9.0), sin(_t * 7.0)) * r, "down": w.aim == t["id"]}
		"turn":
			if absf(w._angle) < 4.0:                                # sharp enough: let go
				return up
			if not w.pressing:
				return {"at": p, "down": w.aim == t["id"]}
			return {"at": w.mouse + Vector2(-5.0 if w._angle > 0.0 else 5.0, 0.0), "down": true}
		"undo", "drive", "drip", "fit":
			return {"at": p, "down": w.aim == t["id"]}
	_wait += delta                                              # a click: there, a moment, down, up
	if _wait < 0.12 or w.aim != t["id"] and not w.pressing:
		return {"at": p, "down": false}
	var click := _wait < 0.2
	if not click:
		_wait = 0.0
	return {"at": p, "down": click}
