class_name Workbench
extends Node3D
## Industrial modular workbench. Origin = floor level, centre of the footprint.
## Every measure derives from the constants below, so props placed with
## MeshKit.rest_on(prop, Workbench.TOP_Y) sit exactly on the tabletop.

const WIDTH := 1.6
const DEPTH := 0.8
const TOP_Y := 0.92          # height of the work surface
const TOP_THICK := 0.1
const BUMPER := 0.11         # corner bumper footprint
const LEG := 0.085           # leg profile
const LEG_INSET := 0.07      # leg centre distance from the tabletop edge
const APRON_H := 0.03
const CABINET_H := 0.2
const CABINET_INSET := 0.17  # cabinet narrower than the top on each side

var _bolts := []
var _built := false


func _ready() -> void:
	build()


## Builds the bench once (safe to call before the node is ready, e.g. in tests).
func build() -> void:
	if _built:
		return
	_built = true
	_build_top()
	_build_fascia()
	_build_cabinet()
	_build_tool_rack()
	_build_legs()
	MeshKit.add_bolts(self, _bolts)


func _bolt(p: Vector3, n: Vector3) -> void:
	_bolts.append([p, n])


# 1. Tabletop: thick chamfered slab, recessed groove, corner bumpers.
func _build_top() -> void:
	var hx := WIDTH / 2.0
	var hz := DEPTH / 2.0
	var y := TOP_Y - TOP_THICK / 2.0
	MeshKit.add_box(self, Vector3(WIDTH - 0.02, TOP_THICK, DEPTH - 0.02), Vector3(0, y, 0), StationMats.WHITE, StationMats.polymer(), 0.018, "Tabletop")
	# recessed groove ring and the two front panel splits (dark inset lines)
	var g := 0.06
	var gy := TOP_Y + 0.0004
	var seam := StationMats.SEAM
	var poly := StationMats.polymer()
	MeshKit.add_box(self, Vector3(WIDTH - 2 * g, 0.001, 0.006), Vector3(0, gy, hz - g), seam, poly, 0.0)
	MeshKit.add_box(self, Vector3(WIDTH - 2 * g, 0.001, 0.006), Vector3(0, gy, -hz + g), seam, poly, 0.0)
	MeshKit.add_box(self, Vector3(0.006, 0.001, DEPTH - 2 * g), Vector3(hx - g, gy, 0), seam, poly, 0.0)
	MeshKit.add_box(self, Vector3(0.006, 0.001, DEPTH - 2 * g), Vector3(-hx + g, gy, 0), seam, poly, 0.0)
	for x in [-WIDTH / 6.0, WIDTH / 6.0]:
		MeshKit.add_box(self, Vector3(0.005, TOP_THICK * 0.7, 0.002), Vector3(x, y, hz - 0.009), seam, poly, 0.0)
	# small countersunk bolts near the corners of the groove
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_bolt(Vector3(sx * (hx - g - 0.03), TOP_Y, sz * (hz - g - 0.03)), Vector3.UP)
	# bolted safety-orange corner bumpers
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (hx - BUMPER / 2.0 + 0.012), y, sz * (hz - BUMPER / 2.0 + 0.012))
			MeshKit.add_box(self, Vector3(BUMPER, TOP_THICK + 0.024, BUMPER), p, StationMats.ORANGE, StationMats.plastic(), 0.016, "Bumper")
			_bolt(p + Vector3(sx * 0.02, TOP_THICK / 2.0 + 0.012, sz * 0.02), Vector3.UP)
			_bolt(p + Vector3(0, 0.0, sz * (BUMPER / 2.0)), Vector3(0, 0, sz))


# 2. Fascia on the tabletop front: segmented LED power bar + cyan status light.
func _build_fascia() -> void:
	var z := DEPTH / 2.0 - 0.01
	var y := TOP_Y - TOP_THICK / 2.0
	var x0 := -WIDTH / 2.0 + 0.24
	MeshKit.add_box(self, Vector3(0.2, 0.045, 0.012), Vector3(x0, y, z), StationMats.CHARCOAL, StationMats.metal(), 0.004, "PowerBarFrame")
	for i in 6:
		var b := BoxMesh.new()
		b.size = Vector3(0.024, 0.026, 0.006)
		MeshKit.add_mesh(self, b, StationMats.emissive(StationMats.LED_YELLOW, 1.1), Vector3(x0 - 0.075 + 0.03 * i, y, z + 0.006), "PowerSegment%d" % i)
	MeshKit.add_box(self, Vector3(0.07, 0.03, 0.012), Vector3(x0 + 0.17, y, z), StationMats.CHARCOAL, StationMats.metal(), 0.004)
	var cap := CapsuleMesh.new()
	cap.radius = 0.009
	cap.height = 0.05
	cap.radial_segments = 12
	cap.rings = 2
	var status := MeshKit.add_mesh(self, cap, StationMats.emissive(StationMats.LED_CYAN, 1.0), Vector3(x0 + 0.17, y, z + 0.006), "StatusLight")
	status.rotation_degrees = Vector3(0, 0, 90)
	var glow := OmniLight3D.new()
	glow.light_color = StationMats.LED_CYAN
	glow.light_energy = 0.12
	glow.omni_range = 0.35
	glow.position = Vector3(x0 + 0.17, y, z + 0.05)
	add_child(glow)


# 3. Apron band and cabinet with two drawers.
func _build_cabinet() -> void:
	var w := WIDTH - 2.0 * CABINET_INSET
	var apron_y := TOP_Y - TOP_THICK - APRON_H / 2.0
	MeshKit.add_box(self, Vector3(WIDTH - 0.12, APRON_H, DEPTH - 0.12), Vector3(0, apron_y, 0), StationMats.ANTHRACITE, StationMats.metal(), 0.006, "Apron")
	var cy := TOP_Y - TOP_THICK - APRON_H - CABINET_H / 2.0
	var depth := DEPTH - 0.16
	MeshKit.add_box(self, Vector3(w, CABINET_H, depth), Vector3(0, cy, -0.01), StationMats.WHITE_PANEL, StationMats.polymer(), 0.012, "Cabinet")
	var front_z := depth / 2.0 - 0.01
	var dw := w / 3.0 - 0.02
	for i in 2:
		var x := -w / 2.0 + dw / 2.0 + 0.012 + i * (dw + 0.012)
		MeshKit.add_box(self, Vector3(dw, CABINET_H - 0.04, 0.02), Vector3(x, cy, front_z + 0.006), StationMats.WHITE, StationMats.polymer(), 0.008, "Drawer%d" % i)
		MeshKit.add_box(self, Vector3(dw * 0.4, 0.016, 0.004), Vector3(x, cy + 0.035, front_z + 0.017), StationMats.CHARCOAL, StationMats.polymer(), 0.003, "DrawerGrip%d" % i)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				_bolt(Vector3(x + sx * (dw / 2.0 - 0.018), cy + sy * (CABINET_H / 2.0 - 0.036), front_z + 0.016), Vector3.BACK)


# 4. Right-front tool rack: slotted dark panel, screwdrivers, wrenches, cable coil.
func _build_tool_rack() -> void:
	var w := WIDTH - 2.0 * CABINET_INSET
	var dw := w / 3.0 - 0.02
	var cx := w / 2.0 - dw / 2.0 - 0.012
	var cy := TOP_Y - TOP_THICK - APRON_H - CABINET_H / 2.0
	var z := (DEPTH - 0.16) / 2.0 - 0.01 + 0.008
	var rack := Node3D.new()
	rack.name = "ToolRack"
	rack.position = Vector3(cx, cy, z)
	add_child(rack)
	MeshKit.add_box(rack, Vector3(dw, CABINET_H - 0.04, 0.014), Vector3.ZERO, StationMats.ANTHRACITE, StationMats.metal(), 0.005, "RackPanel")
	MeshKit.add_box(rack, Vector3(dw - 0.03, 0.018, 0.006), Vector3(0, 0.05, 0.009), StationMats.CHARCOAL, StationMats.metal(), 0.003, "RackRail")
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_bolt(rack.position + Vector3(sx * (dw / 2.0 - 0.015), sy * (CABINET_H / 2.0 - 0.035), 0.008), Vector3.BACK)
	var steel := StationMats.solid(StationMats.ALU, 0.35, 0.85)
	var orange := StationMats.solid(StationMats.ORANGE, 0.6)
	# two orange-handled screwdrivers hanging from the rail
	for i in 2:
		var x := -dw / 2.0 + 0.04 + i * 0.035
		MeshKit.add_mesh(rack, MeshKit.cylinder(0.009, 0.011, 0.055, 10), orange, Vector3(x, 0.03, 0.02))
		MeshKit.add_mesh(rack, MeshKit.cylinder(0.003, 0.003, 0.05, 6), steel, Vector3(x, -0.022, 0.02))
	# two brushed-steel open-end wrenches
	for i in 2:
		var x := -dw / 2.0 + 0.125 + i * 0.04
		MeshKit.add_box(rack, Vector3(0.012, 0.085, 0.005), Vector3(x, 0.0, 0.016), StationMats.ALU, StationMats.metal(), 0.003)
		var head := TorusMesh.new()
		head.inner_radius = 0.008
		head.outer_radius = 0.017
		head.rings = 12
		head.ring_segments = 6
		var hm := MeshKit.add_mesh(rack, head, steel, Vector3(x, -0.05, 0.016))
		hm.rotation_degrees = Vector3(90, 0, 0)
	# hook + coiled dark cable on the right end
	var hook_x := dw / 2.0 - 0.045
	MeshKit.add_box(rack, Vector3(0.014, 0.03, 0.04), Vector3(hook_x, 0.05, 0.03), StationMats.CHARCOAL, StationMats.metal(), 0.004)
	var rubber := StationMats.solid(StationMats.RUBBER, 0.8)
	for k in 3:
		var coil := TorusMesh.new()
		coil.inner_radius = 0.026
		coil.outer_radius = 0.034
		coil.rings = 20
		coil.ring_segments = 8
		var cm := MeshKit.add_mesh(rack, coil, rubber, Vector3(hook_x, 0.0 - k * 0.004, 0.045 + k * 0.006))
		cm.rotation_degrees = Vector3(90, 0, 8 * k)


# 5. Heavy orange legs with bracket collars, foot pads, sockets and crossbars.
func _build_legs() -> void:
	var hx := WIDTH / 2.0 - LEG_INSET
	var hz := DEPTH / 2.0 - LEG_INSET
	var leg_top := TOP_Y - TOP_THICK
	var orange := StationMats.plastic()
	var metal := StationMats.metal()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * hx
			var z: float = sz * hz
			MeshKit.add_box(self, Vector3(LEG, leg_top, LEG), Vector3(x, leg_top / 2.0, z), StationMats.ORANGE, orange, 0.012, "Leg")
			MeshKit.add_box(self, Vector3(LEG + 0.02, 0.06, LEG + 0.02), Vector3(x, leg_top - 0.03, z), StationMats.ANTHRACITE, metal, 0.008, "Collar")
			MeshKit.add_box(self, Vector3(LEG + 0.03, 0.04, LEG + 0.03), Vector3(x, 0.02, z), StationMats.ANTHRACITE, metal, 0.01, "FootPad")
			for f in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]:
				_bolt(Vector3(x, leg_top - 0.03, z) + f * ((LEG + 0.02) / 2.0), f)
				_bolt(Vector3(x, 0.02, z) + f * ((LEG + 0.03) / 2.0), f)
			# Astroneer-style attachment socket on the front face of the front legs
			if sz > 0:
				var sock_y := TOP_Y - TOP_THICK - APRON_H - CABINET_H / 2.0
				var ring := TorusMesh.new()
				ring.inner_radius = 0.016
				ring.outer_radius = 0.028
				ring.rings = 20
				ring.ring_segments = 8
				var rm := MeshKit.add_mesh(self, ring, StationMats.solid(StationMats.SOCKET_RED, 0.55), Vector3(x, sock_y, z + LEG / 2.0 + 0.004), "Socket")
				rm.rotation_degrees = Vector3(90, 0, 0)
				var hole := MeshKit.add_mesh(self, MeshKit.cylinder(0.017, 0.017, 0.006, 16), StationMats.solid(StationMats.CHARCOAL, 0.8), Vector3(x, sock_y, z + LEG / 2.0 + 0.001))
				hole.rotation_degrees = Vector3(90, 0, 0)
	# crossbars: back and both sides, clamped at the legs
	var bar_y := 0.2
	MeshKit.add_box(self, Vector3(2.0 * hx - LEG, 0.05, 0.04), Vector3(0, bar_y, -hz), StationMats.ORANGE, orange, 0.01, "CrossbarBack")
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(self, Vector3(0.04, 0.05, 2.0 * hz - LEG), Vector3(sx * hx, bar_y, 0), StationMats.ORANGE, orange, 0.01, "CrossbarSide")
		for sz in [-1.0, 1.0]:
			MeshKit.add_box(self, Vector3(LEG + 0.016, 0.07, LEG + 0.016), Vector3(sx * hx, bar_y, sz * hz), StationMats.ANTHRACITE, metal, 0.008, "Clamp")
