class_name OutsideView
extends Node3D
## What changes when the camera leaves the ship, for the drone's flight and for
## the opening film: the hull from outside (ShipHull), the sun and the air out
## there, which lamps burn and how much is drawn of the rooms behind the windows.

const INSIDE_SEEN := 30.0                       # metres from which the furniture behind the windows is still drawn
const PILOT_SEEN := 90.0                        # and the pilot, whom the player looks for

var room: WorkshopRoom
var hull: ShipHull
var sun: DirectionalLight3D
var air: Environment
var open := false
var _shaded: Array[Light3D] = []                # lamps in the ship that throw no shadows while the camera is outside


func setup(p_room: WorkshopRoom) -> void:
	name = "Outside"
	room = p_room


## Made at the first look from outside and kept: the hull with every room that
## stands by now, the sun and the air.
func build() -> void:
	if hull != null:
		hull.show_rooms(room.rooms)
		return
	hull = ShipHull.new()
	add_child(hull)
	hull.build(room.rooms)
	hull.visible = false
	sun = BeltField.outside_sun()
	sun.visible = false
	add_child(sun)
	air = BeltField.outside_air()


## Swaps what the camera sees and which lamps burn. `own`: what belongs out
## there (the drone, the film): its lamps shine and all of it is drawn.
func show_outside(on: bool, own: Array[Node] = []) -> void:
	open = on
	var moon := room.hangar.space.moon
	moon.set_flight(on)
	for l: Light3D in room.find_children("*", "Light3D", true, false):
		if l == sun or l == moon.lamp or hull.is_ancestor_of(l) or own.any(func(n: Node) -> bool: return n.is_ancestor_of(l)):
			continue
		l.light_cull_mask &= ~BeltField.LAYER               # the ship's lamps do not reach out there
		if on and l.shadow_enabled and not l is DirectionalLight3D:
			_shaded.append(l)
	for l in _shaded:                                       # nobody sees from out here what they do in there
		l.shadow_enabled = not on
	if on:
		_thin_out(own)
	else:
		_shaded.clear()
	sun.visible = on
	sun.shadow_enabled = room.light.quality > RoomLight.Quality.LOW
	air.ssao_enabled = room.light.quality == RoomLight.Quality.HIGH
	room.camera.environment = air if on else null
	room.light.sun.visible = not on
	room.light.key.visible = not on
	hull.visible = on
	for n in ["Boulders", "Lane0", "Lane1", "Lane2", "Lane3"]:
		(room.hangar.space.get_node(n) as Node3D).visible = not on
	if room.rooms != null:
		room.rooms.show_everything(on)


## From farther off nobody makes out what stands behind a window: only the
## walls of the hall and of the rooms are drawn then.
func _thin_out(own: Array[Node]) -> void:
	var inside: Array[Node] = []
	for n in room.get_children():
		if n not in own and n not in [self, room.flight, room.hangar, room.rooms]:
			inside.append(n)
	if room.rooms != null:
		for r: StationRoom in room.rooms.rooms.values():
			inside.append(r.get_node("Pieces"))
	var pilot := room.player.body
	for n in inside:
		for mi: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			mi.visibility_range_end = PILOT_SEEN if pilot != null and pilot.is_ancestor_of(mi) else INSIDE_SEEN
