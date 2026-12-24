extends RefCounted
## How deep two hands of the player are in each other (metres, 0 = they do not
## touch): every finger, the palm and the sleeve as capsules, as thick as
## assets/models/people/hand.glb is.

const FINGER := 0.0115
const TIP := 0.016                        # of the last joint, from the joint on
const PALM := 0.019
## Of the sleeve, before it is slimmed: [from the wrist, thickness].
const SLEEVE := [[0.03, 0.050], [0.10, 0.062], [0.22, 0.072], [0.40, 0.080], [0.60, 0.084]]


## [from, to, thickness, what] in world space.
static func shapes(h: PlayerHand) -> Array:
	var out := []
	var sk := h.skeleton
	var world := sk.global_transform
	for f: String in PlayerHand.FINGERS:
		var p := []
		for i in 3:
			p.append(sk.get_bone_global_pose(sk.find_bone("%s%d" % [f, i + 1])))
		out.append([world * p[0].origin, world * p[1].origin, FINGER, f])
		out.append([world * p[1].origin, world * p[2].origin, FINGER, f])
		out.append([world * p[2].origin, world * (p[2] * Vector3(0, 0, -TIP)), FINGER, f])
		if f != "thumb":
			out.append([world * Vector3(0, 0, -0.012), world * p[0].origin, PALM, "palm"])
	var arm := world * sk.get_bone_global_pose(sk.find_bone("arm"))
	for i in SLEEVE.size() - 1:
		var a: Array = SLEEVE[i]
		var b: Array = SLEEVE[i + 1]
		out.append([arm * Vector3(0, 0, a[0]), arm * Vector3(0, 0, b[0]), (float(a[1]) + float(b[1])) * 0.5 * PlayerHand.SLIM, "sleeve"])
	return out


## {"deep": metres, "what": the two parts that are deepest in each other}
static func overlap(one: Array, other: Array) -> Dictionary:
	var deep := -INF
	var what := ""
	for a: Array in one:
		for b: Array in other:
			var c := Geometry3D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
			var d: float = float(a[2]) + float(b[2]) - c[0].distance_to(c[1])
			if d > deep:
				deep = d
				what = "%s/%s" % [a[3], b[3]]
	return {"deep": deep, "what": what}
