extends RefCounted
## clock546 (`--no-clock546` leaves it out; PC only): the plaza's clock tower up close. The hands and hour marks were
## sticks, the bell half a ball on a drum, the dome a plain cap with straight bars through it, the trims square slabs, the
## spire a bare cone and the horns solid. The clock has shaped hands, tapered marks, a minute track and a stepped bezel;
## the bell is a bell; the ribs follow a panelled dome; the trims are stepped, the spire has collars, the horns are hollow
## and the wall rungs have rails. Each piece keeps its node, material and place, so the plaza still merges them into the
## same draws. Walls, windows, signs and colliders are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-clock546") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

## `parts` are the tower's pieces as plaza.gd just built them, `T` its foot.
static func dress(parts: Array, T: Vector3) -> void:
	if not ON: return
	var kept := {}; var rungs: Array = []
	for mi: MeshInstance3D in parts:
		var key := ""
		if mi.mesh is BoxMesh:
			var s := (mi.mesh as BoxMesh).size
			if is_equal_approx(s.z, 0.04) and is_equal_approx(s.x, 0.08) and s.y < 0.5: key = "mark %.2f" % s.y
			elif s.is_equal_approx(Vector3(0.14, 0.85, 0.04)): key = "hour"
			elif s.is_equal_approx(Vector3(0.08, 1.25, 0.04)): key = "minute"
			elif s.is_equal_approx(Vector3(0.08, 0.06, 0.7)): rungs.append(mi)
			elif s.is_equal_approx(Vector3(0.14, 2.1, 0.14)): mi.mesh = _rib(mi, T + Vector3(0, 18.9, 0)); continue
			elif is_equal_approx(s.x, s.z) and s.x > 4.6 and s.y < 0.31: key = "trim %.2f %.2f" % [s.x, s.y]
		elif mi.mesh is CylinderMesh:
			var c := mi.mesh as CylinderMesh
			if is_equal_approx(c.height, 2.6): key = "spire"
			elif is_equal_approx(c.height, 0.8): key = "collar"
			elif is_equal_approx(c.height, 0.3) and c.bottom_radius > 0.9: key = "clapper"
			elif is_equal_approx(c.height, 16.0): key = "pipe"
			elif is_equal_approx(c.height, 0.6) and c.top_radius > 0.3: key = "horn"
			elif is_equal_approx(c.height, 0.12):
				c.radial_segments = 72
				for n in mi.get_parent().get_children():
					if n is MeshInstance3D and (n as MeshInstance3D).mesh is TorusMesh: (n as MeshInstance3D).mesh = _bezel()
		elif mi.mesh is SphereMesh:
			var r := (mi.mesh as SphereMesh).radius
			if absf(r - 0.75) < 0.01: key = "bell"
			elif r > 2.0: key = "dome"
			else: (mi.mesh as SphereMesh).radial_segments = 32; (mi.mesh as SphereMesh).rings = 16
		if key == "": continue
		if not kept.has(key): kept[key] = _shape(key)
		mi.mesh = kept[key]
		if key == "mark 0.30" and is_zero_approx(mi.rotation.z):      # twelve o'clock carries the face's minute track
			var st := J535._tool(); st.append_from(mi.mesh, 0, Transform3D.IDENTITY)
			for i in 60:
				if i % 5 == 0: continue
				var a := i * TAU / 60.0
				J535._put(st, _dot(), Vector3(sin(a) * 1.44, cos(a) * 1.44 - 1.3, -0.012))
			mi.mesh = st.commit()
	if rungs.size() > 1:
		var st := J535._tool(); var at: Vector3 = rungs[0].position
		J535._rod(st, Vector3(0.03, 0, -0.35), Vector3(0.03, 0, 0.35), 0.03)
		var top: float = rungs[-1].position.y - at.y + 0.4
		for z in [-0.33, 0.33]:
			J535._rod(st, Vector3(0.03, -0.6, z), Vector3(0.03, top, z), 0.035)
			for y in [0.5, top * 0.5, top - 0.5]: J535._rod(st, Vector3(-0.08, y, z), Vector3(0.03, y, z), 0.025)
		st.index(); rungs[0].mesh = st.commit()
		var one := J535._tool(); J535._rod(one, Vector3(0.03, 0, -0.35), Vector3(0.03, 0, 0.35), 0.03); var rung := one.commit()
		for i in range(1, rungs.size()): rungs[i].mesh = rung

static func _shape(key: String) -> Mesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("clock546 " + key, func() -> Mesh: return _shape614(key))
static func _shape614(key: String) -> Mesh:
	var st := J535._tool(); var k := key.split(" ")
	match k[0]:
		"mark":
			var h := float(k[1])
			if h > 0.2: _slab(st, [Vector2(-0.03, -0.17), Vector2(0.03, -0.17), Vector2(0.065, 0.13), Vector2(0.0, 0.17), Vector2(-0.065, 0.13)], 0.04)
			else: _slab(st, [Vector2(-0.022, -0.08), Vector2(0.022, -0.08), Vector2(0.036, 0.08), Vector2(-0.036, 0.08)], 0.04)
		"hour":      # a spade, its pivot 0.4 below the middle
			_slab(st, [Vector2(-0.05, -0.62), Vector2(0.05, -0.62), Vector2(0.075, -0.5), Vector2(0.04, -0.3), Vector2(0.045, 0.06), Vector2(0.15, 0.14), Vector2(0.165, 0.22), Vector2(0.11, 0.29), Vector2(0.04, 0.33), Vector2(0.0, 0.47),
				Vector2(-0.04, 0.33), Vector2(-0.11, 0.29), Vector2(-0.165, 0.22), Vector2(-0.15, 0.14), Vector2(-0.045, 0.06), Vector2(-0.04, -0.3), Vector2(-0.075, -0.5)], 0.04)
		"minute":      # pivot 0.6 below the middle
			_slab(st, [Vector2(-0.055, -0.95), Vector2(0.055, -0.95), Vector2(0.075, -0.82), Vector2(0.03, -0.62), Vector2(0.032, 0.2), Vector2(0.075, 0.33), Vector2(0.0, 0.66), Vector2(-0.075, 0.33), Vector2(-0.032, 0.2), Vector2(-0.03, -0.62), Vector2(-0.075, -0.82)], 0.04)
		"trim":
			var w := float(k[1]); var h := float(k[2])
			J535._box(st, Vector3(w - 0.12, h * 0.36, w - 0.12), Vector3(0, -h * 0.32, 0), 0.02); J535._box(st, Vector3(w, h * 0.4, w), Vector3(0, h * 0.04, 0), 0.035); J535._box(st, Vector3(w - 0.07, h * 0.26, w - 0.07), Vector3(0, h * 0.37, 0), 0.02)
		"spire":
			return K511._lathe([Vector2(0, 1.3), Vector2(0.012, 1.25), Vector2(0.035, 0.62), Vector2(0.09, 0.58), Vector2(0.1, 0.53), Vector2(0.09, 0.48), Vector2(0.045, 0.44), Vector2(0.075, -0.42), Vector2(0.15, -0.47), Vector2(0.165, -0.53),
				Vector2(0.15, -0.59), Vector2(0.085, -0.64), Vector2(0.11, -1.15), Vector2(0.17, -1.3), Vector2(0, -1.3)])
		"collar":
			return K511._lathe([Vector2(0, 0.4), Vector2(0.36, 0.4), Vector2(0.44, 0.36), Vector2(0.44, 0.28), Vector2(0.36, 0.22), Vector2(0.38, 0.0), Vector2(0.5, -0.17), Vector2(0.62, -0.2), Vector2(0.64, -0.27), Vector2(0.6, -0.31), Vector2(0.72, -0.4), Vector2(0, -0.4)])
		"pipe":
			J535._put(st, K511.tube(0.12, 0.12, 16.0))
			for y in [-6.0, -2.0, 2.0, 6.0]: J535._put(st, K511.tube(0.16, 0.16, 0.14), Vector3(0, y, 0)); J535._box(st, Vector3(0.36, 0.05, 0.08), Vector3(-0.1, y + 0.2, 0), 0.01)
		"horn": return K511.horn(0.32, 0.08, 0.6)
		"bell":      # its rim 0.5 below, crown 0.75 above, hollow
			J535._put(st, K511._lathe([Vector2(0, 0.7), Vector2(0.3, 0.69), Vector2(0.44, 0.62), Vector2(0.52, 0.5), Vector2(0.57, 0.3), Vector2(0.6, 0.27), Vector2(0.6, 0.23), Vector2(0.59, 0.2), Vector2(0.64, -0.05), Vector2(0.74, -0.28),
				Vector2(0.78, -0.3), Vector2(0.79, -0.35), Vector2(0.95, -0.47), Vector2(0.96, -0.51), Vector2(0.9, -0.51), Vector2(0.72, -0.34), Vector2(0.58, -0.02), Vector2(0.5, 0.42), Vector2(0, 0.6)]))
			J535._put(st, K511.tube(0.09, 0.12, 0.2), Vector3(0, 0.76, 0))
		"clapper":      # 0.35 under the crown piece's centre
			J535._rod(st, Vector3(0, 0.9, 0), Vector3(0, 0.0, 0), 0.035)
			var ball := SphereMesh.new(); ball.radius = 0.13; ball.height = 0.26; ball.radial_segments = 24; ball.rings = 12; J535._put(st, ball)
		"dome": _dome(st)
	st.index()
	return st.commit()

static func _bezel() -> Mesh:      # the torus lies in the node's XZ plane, squashed to half its height
	return K511._lathe([Vector2(1.54, -0.1), Vector2(1.54, 0.06), Vector2(1.58, 0.1), Vector2(1.62, 0.1), Vector2(1.63, 0.18), Vector2(1.67, 0.23), Vector2(1.72, 0.2), Vector2(1.735, 0.06), Vector2(1.78, 0.03), Vector2(1.78, -0.1)])

static func _dot() -> Mesh:
	var c := CylinderMesh.new(); c.top_radius = 0.016; c.bottom_radius = 0.016; c.height = 0.03; c.radial_segments = 8; c.rings = 1
	var st := J535._tool(); st.append_from(c, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)); return st.commit()

## The half ball (radius 2.45) in eight sheets that bulge a little between the ribs, with two lap seams round it.
static func _dome(st: SurfaceTool) -> void:
	var at := func(u: float, a: float) -> Vector3:
		var r := 2.45 * (1.0 + 0.018 * absf(sin(a * 4.0)) * cos(u)) - (0.02 if u > 0.52 else 0.0) - (0.02 if u > 1.02 else 0.0)
		return Vector3(sin(a) * cos(u), sin(u), cos(a) * cos(u)) * r
	var us := [0.0, 0.1, 0.2, 0.3, 0.4, 0.519, 0.521, 0.62, 0.72, 0.82, 0.92, 1.019, 1.021, 1.12, 1.22, 1.32, 1.43, PI / 2]
	for i in us.size() - 1:
		for j in 64:
			var q: Array = []
			for k in [[us[i], j], [us[i], j + 1], [us[i + 1], j + 1], [us[i + 1], j]]: q.append([at.call(k[0], TAU * k[1] / 64.0), TAU * k[1] / 64.0, k[0]])
			var lap: bool = us[i + 1] - us[i] < 0.01
			for k in [0, 2, 1, 0, 3, 2]:
				var n := Vector3(sin(q[k][1]) * cos(q[k][2]), sin(q[k][2]), cos(q[k][1]) * cos(q[k][2]))
				st.set_normal(Vector3(n.x, 1.0, n.z).normalized() if lap else n); st.set_uv(Vector2(q[k][1], q[k][2])); st.add_vertex(q[k][0])

## A rib bent over the dome (centre `c`, 1.15 times as high as wide), written in its old bar's own space.
static func _rib(mi: MeshInstance3D, c: Vector3) -> Mesh:
	var out := mi.position - c; var a := atan2(out.x, out.z)
	var st := J535._tool(); var pts: Array = []
	for i in 13:
		var u := lerpf(0.0, 1.42, i / 12.0)
		pts.append(Vector3(sin(a) * cos(u), sin(u) * 1.15, cos(a) * cos(u)) * 2.46)
	for i in 12: J535._rod(st, pts[i], pts[i + 1], 0.06)
	var knob := SphereMesh.new(); knob.radius = 0.06; knob.height = 0.12; knob.radial_segments = 8; knob.rings = 4
	for i in 13: J535._put(st, knob, pts[i])
	var turned := J535._tool()
	turned.append_from(st.commit(), 0, mi.transform.affine_inverse() * Transform3D(Basis.IDENTITY, c)); turned.index()
	return turned.commit()

## A flat outline in XY given `thick` along Z.
static func _slab(st: SurfaceTool, line: Array, thick: float) -> void:
	var poly := PackedVector2Array(line)
	if Geometry2D.is_polygon_clockwise(poly): poly.reverse()
	var tri := Geometry2D.triangulate_polygon(poly); var z := thick * 0.5
	for i in range(0, tri.size(), 3): J535._face(st, [Vector3(poly[tri[i]].x, poly[tri[i]].y, z), Vector3(poly[tri[i + 1]].x, poly[tri[i + 1]].y, z), Vector3(poly[tri[i + 2]].x, poly[tri[i + 2]].y, z)], Vector3.BACK)
	for i in poly.size():
		var p := poly[i]; var q := poly[(i + 1) % poly.size()]; var n := Vector2(q.y - p.y, p.x - q.x).normalized()
		J535._face(st, [Vector3(p.x, p.y, -z), Vector3(q.x, q.y, -z), Vector3(q.x, q.y, z), Vector3(p.x, p.y, z)], Vector3(n.x, n.y, 0.35).normalized())
