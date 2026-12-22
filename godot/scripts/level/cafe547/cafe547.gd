extends RefCounted
## cafe547 (`--no-cafe547` leaves it out; PC only): the plaza's cafe terrace and the two brass telescopes up close. The
## parasols were solid twelve-sided lids, the chairs boxes on slabs, the tables plain discs with a ball and an eight-sided
## cup, the telescopes tapered pipes with the wide end at your eye. The parasols are open cloth in eight panels over ribs
## with a scalloped edge; the chairs have slats, bent legs and a curved back; the tables have a cast foot and a banded top
## with a sugar pot and a hollow cup; the telescopes have draw tubes, a hood and a yoke. Each piece keeps its node,
## material, size and place, so the plaza merges them into the same draws; colliders are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cafe547") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
## what plaza.gd built, by size: cylinders [top, bottom, height], boxes [x, y, z]
const ROUND := { foot = [0.06, 0.28, 0.76], top = [0.55, 0.55, 0.06], pole = [0.03, 0.03, 1.4], canopy = [0.06, 1.25, 0.45], valance = [1.26, 1.26, 0.1], cup = [0.06, 0.05, 0.12], post = [0.08, 0.16, 1.2], scope = [0.12, 0.16, 1.0] }
const SQUARE := { seat = [0.42, 0.06, 0.42], back = [0.42, 0.55, 0.06], leg = [0.04, 0.44, 0.36] }

static func dress(parts: Array) -> void:
	if not ON: return
	var kept := {}; var seat: MeshInstance3D = null; var legs: Array = []; var yaw := 0.0
	for mi: MeshInstance3D in parts:
		var key := ""
		if mi.mesh is CylinderMesh:
			var c := mi.mesh as CylinderMesh; key = _match(ROUND, Vector3(c.top_radius, c.bottom_radius, c.height))
		elif mi.mesh is BoxMesh: key = _match(SQUARE, (mi.mesh as BoxMesh).size)
		elif mi.mesh is SphereMesh and absf((mi.mesh as SphereMesh).radius - 0.07) < 0.001 and absf(mi.position.y - 0.88) < 0.001: key = "sugar"
		match key:
			"": continue
			"seat": seat = mi; legs = []; continue
			"back":      # built right after its seat, which was never turned to match it
				yaw = mi.rotation.y
				if seat: seat.mesh = _turned(kept, "seat", yaw)
			"leg":      # two slabs a chair: the first becomes the whole frame, the second goes
				legs.append(mi)
				if legs.size() == 1 and seat: mi.mesh = _moved(_turned(kept, "frame", yaw), seat.position - mi.position)
				else: mi.mesh = null
				continue
		if not kept.has(key): kept[key] = _shape(key)
		mi.mesh = kept[key]

static func _match(list: Dictionary, s: Vector3) -> String:
	for k in list: if s.is_equal_approx(Vector3(list[k][0], list[k][1], list[k][2])): return k
	return ""

static func _turned(kept: Dictionary, key: String, yaw: float) -> Mesh:
	var k := "%s %.3f" % [key, yaw]
	if not kept.has(k):
		var st := J535._tool(); st.append_from(_shape(key), 0, Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)); kept[k] = st.commit()
	return kept[k]

static func _moved(m: Mesh, by: Vector3) -> Mesh:
	var st := J535._tool(); st.append_from(m, 0, Transform3D(Basis.IDENTITY, by)); return st.commit()

static func _shape(key: String) -> Mesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("cafe547 " + key, func() -> Mesh: return _shape614(key))
static func _shape614(key: String) -> Mesh:
	var st := J535._tool()
	match key:
		"foot": return K511._lathe([Vector2(0, 0.38), Vector2(0.2, 0.38), Vector2(0.2, 0.355), Vector2(0.06, 0.33), Vector2(0.04, 0.25), Vector2(0.036, 0.0), Vector2(0.05, -0.05), Vector2(0.05, -0.08), Vector2(0.04, -0.12), Vector2(0.045, -0.22),
				Vector2(0.09, -0.29), Vector2(0.24, -0.33), Vector2(0.28, -0.35), Vector2(0.28, -0.38), Vector2(0, -0.38)])
		"top": return K511._lathe([Vector2(0, 0.022), Vector2(0.5, 0.022), Vector2(0.507, 0.03), Vector2(0.54, 0.03), Vector2(0.55, 0.02), Vector2(0.55, -0.022), Vector2(0.54, -0.03), Vector2(0.5, -0.03), Vector2(0.49, -0.018), Vector2(0, -0.018)])
		"pole":      # its middle 1.4 up; the canopy's ribs and runner ride on it
			J535._put(st, K511.tube(0.026, 0.026, 1.4)); J535._put(st, K511.tube(0.045, 0.045, 0.1), Vector3(0, 0.42, 0)); J535._put(st, K511.tube(0.04, 0.05, 0.05), Vector3(0, -0.55, 0))
			for i in 8:
				var d := Vector3(sin(i * TAU / 8), 0, cos(i * TAU / 8))
				J535._rod(st, d * 0.04 + Vector3(0, 1.045, 0), d * 1.23 + Vector3(0, 0.615, 0), 0.011); J535._rod(st, d * 0.045 + Vector3(0, 0.44, 0), d * 0.62 + Vector3(0, 0.83, 0), 0.009)
		"canopy": _canopy(st)
		"valance": _valance(st)
		"sugar":
			J535._put(st, K511._lathe([Vector2(0, 0.075), Vector2(0.012, 0.072), Vector2(0.015, 0.06), Vector2(0.008, 0.05), Vector2(0.035, 0.04), Vector2(0.055, 0.022), Vector2(0.058, 0.014), Vector2(0.05, 0.012), Vector2(0.062, -0.01), Vector2(0.06, -0.035), Vector2(0.04, -0.06), Vector2(0.042, -0.07), Vector2(0, -0.07)]))
		"cup":
			J535._put(st, K511._lathe([Vector2(0, -0.04), Vector2(0.04, -0.04), Vector2(0.05, -0.01), Vector2(0.053, 0.06), Vector2(0.06, 0.06), Vector2(0.057, -0.015), Vector2(0.042, -0.048), Vector2(0.1, -0.05), Vector2(0.1, -0.057), Vector2(0.03, -0.06), Vector2(0, -0.06)]))
			for i in 6:
				var a := lerpf(-1.35, 1.35, i / 6.0); var b := lerpf(-1.35, 1.35, (i + 1) / 6.0)
				J535._rod(st, Vector3(0.05 + cos(a) * 0.03, sin(a) * 0.032 + 0.008, 0), Vector3(0.05 + cos(b) * 0.03, sin(b) * 0.032 + 0.008, 0), 0.006)
		"seat":
			for i in 5: J535._box(st, Vector3(0.42, 0.03, 0.074), Vector3(0, 0.012, (i - 2) * 0.085), 0.01)
			for x in [-0.15, 0.15]: J535._box(st, Vector3(0.03, 0.03, 0.4), Vector3(x, -0.014, 0), 0.006)
		"back":      # three bowed slats
			for y in [-0.05, 0.08, 0.21]:
				for i in 6:
					var u := (i + 0.5) / 6.0 - 0.5
					var one := J535._tool(); J535._box(one, Vector3(0.078, 0.09, 0.022), Vector3.ZERO, 0.006)
					st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, u * 1.05), Vector3(u * 0.42, y, 0.03 - u * u * 0.22)))
		"frame":      # round the seat's own middle, back towards +Z
			for s in [-1.0, 1.0]:
				J535._rod(st, Vector3(s * 0.2, -0.45, -0.2), Vector3(s * 0.17, -0.03, -0.17), 0.013)
				J535._rod(st, Vector3(s * 0.2, -0.45, 0.24), Vector3(s * 0.19, -0.03, 0.17), 0.013); J535._rod(st, Vector3(s * 0.19, -0.03, 0.17), Vector3(s * 0.19, 0.56, 0.215), 0.013)
				J535._rod(st, Vector3(s * 0.17, -0.03, -0.17), Vector3(s * 0.19, -0.03, 0.17), 0.012); J535._rod(st, Vector3(s * 0.19, -0.27, -0.187), Vector3(s * 0.196, -0.27, 0.21), 0.008)
				for z in [-0.2, 0.24]: J535._put(st, K511.tube(0.018, 0.022, 0.025), Vector3(s * 0.2, -0.437, z))
			J535._rod(st, Vector3(-0.17, -0.03, -0.17), Vector3(0.17, -0.03, -0.17), 0.012); J535._rod(st, Vector3(-0.19, -0.27, 0.21), Vector3(0.19, -0.27, 0.21), 0.008)
		"post":
			J535._put(st, K511._lathe([Vector2(0, 0.6), Vector2(0.05, 0.6), Vector2(0.06, 0.55), Vector2(0.05, 0.5), Vector2(0.055, 0.0), Vector2(0.075, -0.03), Vector2(0.075, -0.09), Vector2(0.055, -0.12), Vector2(0.065, -0.42), Vector2(0.11, -0.52), Vector2(0.17, -0.55), Vector2(0.17, -0.6), Vector2(0, -0.6)]))
			for s in [-1.0, 1.0]: J535._box(st, Vector3(0.022, 0.24, 0.07), Vector3(s * 0.155, 0.7, 0.13), 0.008)
			J535._box(st, Vector3(0.33, 0.03, 0.08), Vector3(0, 0.585, 0.1), 0.01)
		"scope":      # up its own Y: eyepiece at the bottom, lens and hood at the top
			J535._put(st, K511._lathe([Vector2(0, 0.42), Vector2(0.125, 0.42), Vector2(0.135, 0.52), Vector2(0.15, 0.52), Vector2(0.15, 0.36), Vector2(0.16, 0.35), Vector2(0.16, 0.31), Vector2(0.135, 0.3), Vector2(0.13, -0.08), Vector2(0.14, -0.09), Vector2(0.14, -0.13),
				Vector2(0.1, -0.14), Vector2(0.1, -0.3), Vector2(0.11, -0.31), Vector2(0.11, -0.34), Vector2(0.075, -0.35), Vector2(0.075, -0.46), Vector2(0.09, -0.47), Vector2(0.095, -0.52), Vector2(0.05, -0.52), Vector2(0.03, -0.49), Vector2(0, -0.49)]))
			st.append_from(K511.tube(0.045, 0.045, 0.36), 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.02, 0)))
	st.index()
	return st.commit()

## Height and reach of the parasol's cloth at `v` (0 the crown, 1 the edge) and angle `a`; it sags between the eight ribs.
static func _cloth(v: float, a: float) -> Vector3:
	var between := absf(sin(a * 4.0)); var r := lerpf(0.05, 1.25, v) * (1.0 - 0.045 * between * v)
	return Vector3(sin(a) * r, 0.225 - 0.45 * v + 0.05 * sin(v * PI) - 0.035 * between * sin(v * PI * 0.8), cos(a) * r)

static func _canopy(st: SurfaceTool) -> void:
	for i in 8:
		for j in 64:
			var q: Array = []
			for k in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]: q.append(Vector2(k[0] / 8.0, TAU * k[1] / 64.0))
			for k in [0, 1, 2, 0, 2, 3]:
				var v: float = q[k].x; var a: float = q[k].y
				var n := (_cloth(v, a + 0.02) - _cloth(v, a - 0.02)).cross(_cloth(minf(v + 0.02, 1.0), a) - _cloth(maxf(v - 0.02, 0.0), a)).normalized()
				st.set_normal(n if n.y > 0.0 else -n); st.set_uv(Vector2(a, v)); st.add_vertex(_cloth(v, a))
	st.index()      # indexed parts added to a bare list of triangles would drop it
	J535._put(st, K511.tube(0.055, 0.07, 0.05), Vector3(0, 0.235, 0)); J535._put(st, K511.tube(0.018, 0.026, 0.08), Vector3(0, 0.29, 0))

## The hanging edge under it, scalloped twice a panel. Its middle is 0.23 under the canopy's.
static func _valance(st: SurfaceTool) -> void:
	for j in 128:
		var q: Array = []
		for k in [[0, j], [0, j + 1], [1, j + 1], [1, j]]:
			var a: float = TAU * k[1] / 128.0; var p := _cloth(1.0, a) + Vector3(0, 0.23, 0)
			q.append([p + Vector3(sin(a), 0, cos(a)) * (0.004 + 0.012 * k[0]) - Vector3(0, k[0] * (0.07 + 0.045 * absf(sin(a * 8.0))), 0), Vector3(sin(a), 0.1, cos(a)).normalized()])
		for k in [0, 1, 2, 0, 2, 3]: st.set_normal(q[k][1]); st.set_uv(Vector2(j / 8.0, 0)); st.add_vertex(q[k][0])
