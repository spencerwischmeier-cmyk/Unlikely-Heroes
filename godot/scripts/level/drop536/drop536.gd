extends RefCounted
## drop536 (`--no-drop536` leaves it out; PC only): bots ride into a fight on a crane cable whose hook was a yellow box, a
## black box and a plain ring; it is now a pulley block with a sheave, a swivel and an open hook with a latch, drawn as one
## shared mesh (it was four, with three new materials for every bot). The hauler bots' crate and the gardeners' watering can
## were bare boxes, and the gulls circling the docks a stretched ball with box wings. Same places, sizes, colours, motion.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-drop536") and preload("res://scripts/device.gd").tier() == "pc"
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const J535 := preload("res://scripts/level/jib535/jib535.gd")
static var _kept := {}

## Hangs the cable and hook under `cable` (its origin is where the hook takes the bot).
static func cable(at: Node3D) -> void:
	if not _kept.has("hook"):
		var steel := _paint(Color(0.22, 0.23, 0.25), 0.8, 0.4); var yellow := _paint(Color(0.85, 0.6, 0.13), 0.3, 0.5); var black := _paint(Color(0.08, 0.08, 0.09), 0.0, 0.6)
		var s := J535._tool(); var y := J535._tool(); var b := J535._tool(); var m := ArrayMesh.new()
		J535._rod(s, Vector3(0, 0.6, 0), Vector3(0, 30.55, 0), 0.025)
		J535._put(s, K511.tube(0.035, 0.045, 0.1), Vector3(0, 0.62, 0))
		# the sheave shows between the two cheeks
		var wheel: Mesh = K511._lathe([Vector2(0, 0.03), Vector2(0.13, 0.03), Vector2(0.145, 0.026), Vector2(0.12, 0.0), Vector2(0.145, -0.026), Vector2(0.13, -0.03), Vector2(0, -0.03)])
		s.append_from(wheel, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.47, 0)))
		for z in [-0.075, 0.075]:
			J535._box(y, Vector3(0.34, 0.26, 0.035), Vector3(0, 0.45, z), 0.012); J535._box(y, Vector3(0.2, 0.32, 0.03), Vector3(0, 0.45, z), 0.012)
			J535._box(b, Vector3(0.345, 0.055, 0.04), Vector3(0, 0.42, z), 0.008)
			s.append_from(K511.tube(0.035, 0.035, 0.03), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.5, z * 1.3)))
		J535._box(y, Vector3(0.3, 0.05, 0.15), Vector3(0, 0.335, 0), 0.012)
		J535._put(s, K511.tube(0.04, 0.03, 0.05), Vector3(0, 0.3, 0))
		# the hook: down from the swivel, round under the load, up to an open tip
		var p := Vector3(0, 0.285, 0); var mid := Vector3(0, 0.15, 0)
		for i in 15:
			var a := lerpf(0.0, TAU * 0.76, i / 14.0); var r := lerpf(0.1, 0.112, i / 14.0)
			var q := mid + Vector3(sin(a) * r, cos(a) * r, 0); J535._rod(s, p, q, lerpf(0.026, 0.028, i / 14.0) if i < 11 else lerpf(0.028, 0.014, (i - 10) / 4.0))
			var ball := SphereMesh.new(); ball.radius = lerpf(0.026, 0.028, i / 14.0) if i < 11 else lerpf(0.028, 0.014, (i - 10) / 4.0); ball.height = ball.radius * 2.0; ball.radial_segments = 10; ball.rings = 5
			J535._put(s, ball, q); p = q
		J535._rod(s, p, Vector3(-0.02, 0.255, 0), 0.007)      # latch
		s.commit(m); m.surface_set_material(0, steel); y.commit(m); m.surface_set_material(1, yellow); b.commit(m); m.surface_set_material(2, black)
		_kept["hook"] = m
	var mi := MeshInstance3D.new(); mi.mesh = _kept["hook"]; at.add_child(mi)

## A slatted crate 0.5 x 0.4 x 0.5 in one colour.
static func crate(old: Mesh) -> Mesh:
	if not ON: return old
	if not _kept.has("crate"):
		var st := J535._tool()
		for k in 3:
			var y := (k - 1) * 0.112
			for s in [-1.0, 1.0]: J535._box(st, Vector3(0.44, 0.1, 0.02), Vector3(0, y, s * 0.226), 0.006); J535._box(st, Vector3(0.02, 0.1, 0.44), Vector3(s * 0.226, y, 0), 0.006)
		for k in 4:
			for s in [-1.0, 1.0]: J535._box(st, Vector3(0.105, 0.02, 0.46), Vector3((k - 1.5) * 0.114, s * 0.182, 0), 0.006)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]: J535._box(st, Vector3(0.05, 0.4, 0.05), Vector3(x * 0.225, 0, z * 0.225), 0.01)
			for y in [-1.0, 1.0]: J535._box(st, Vector3(0.45, 0.045, 0.03), Vector3(0, y * 0.177, x * 0.235), 0.008); J535._box(st, Vector3(0.03, 0.045, 0.45), Vector3(x * 0.235, y * 0.177, 0), 0.008)
		_kept["crate"] = st.commit()
	return _kept["crate"]

## `body` and `spout` were a box and a bar tilted up at the front (+Z).
static func watering_can(body: MeshInstance3D, spout: MeshInstance3D) -> void:
	if not ON: return
	if not _kept.has("can"):
		var st := J535._tool()
		J535._put(st, K511._lathe([Vector2(0, 0.085), Vector2(0.075, 0.085), Vector2(0.082, 0.1), Vector2(0.092, 0.1), Vector2(0.1, 0.085), Vector2(0.112, 0.07), Vector2(0.116, 0.05), Vector2(0.11, 0.03),
			Vector2(0.118, -0.075), Vector2(0.124, -0.085), Vector2(0.12, -0.1), Vector2(0, -0.1)]))
		_bow(st, Vector3(0, 0.08, 0), 0.1, PI * 0.05, PI * 0.95, 0.011)           # carrying handle over the top
		_bow(st, Vector3(0, 0.0, -0.11), 0.075, PI * 0.6, PI * 1.4, 0.011)         # pouring handle at the back
		_kept["can"] = st.commit()
		var sp := J535._tool()      # along +Z
		var tube := CylinderMesh.new(); tube.top_radius = 0.017; tube.bottom_radius = 0.028; tube.height = 0.3; tube.radial_segments = 14; tube.rings = 1
		sp.append_from(tube, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		sp.append_from(K511._lathe([Vector2(0, 0.02), Vector2(0.05, 0.01), Vector2(0.054, 0.0), Vector2(0.048, -0.01), Vector2(0.018, -0.04), Vector2(0, -0.04)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 0.16)))
		_kept["spout"] = sp.commit()
	body.mesh = _kept["can"]
	var up := Transform3D(Basis(Vector3.RIGHT, -0.4 * 2.0), Vector3(0, 0.0, -0.02))      # the bar tilted down; a can's spout climbs
	spout.mesh = _kept["spout"]; spout.transform = Transform3D(up.basis * spout.basis, spout.position + up.origin + Vector3(0, 0.02, 0))

## A circling gull: `body` was a ball stretched to 0.22 x 0.2 x 0.5, the wings boxes 0.7 long.
static func gull(body: MeshInstance3D, wings: Array) -> void:
	if not ON: return
	var beak := MeshInstance3D.new(); var parts: Array = []
	for i in 2: parts.append(wings[i])
	J535.gull(body, beak, parts); beak.free()
	body.scale = Vector3.ONE * 0.78
	for w in parts: (w as MeshInstance3D).scale = Vector3(0.64, 0.8, 0.74)

static func _bow(st: SurfaceTool, mid: Vector3, r: float, a0: float, a1: float, thick: float) -> void:
	for i in 10:      # in the YZ plane
		var a := lerpf(a0, a1, i / 10.0); var b := lerpf(a0, a1, (i + 1) / 10.0)
		J535._rod(st, mid + Vector3(0, sin(a), cos(a)) * r, mid + Vector3(0, sin(b), cos(b)) * r, thick)

static func _paint(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = rough
	preload("res://scripts/level/metal507/metal507.gd").wear(m, 4.0); return m
