extends RefCounted
## look501: the small things Vesk kicks, shoots and runs past in every area had bare primitive shapes (buckets were
## solid cones with a lid, gears were octagons, crates plain cubes, pots a cone under a ball). Same props, places,
## sizes, materials and physics numbers; only the drawn shape is finished. PC tier only, `--no-look501` turns it off.
## react44 (and react71, which uses its props) asks parts() when it merges a prop; react73 calls dress_pot().
const Mat500 := preload("res://scripts/level/mat500/mat500.gd")
const Device := preload("res://scripts/device.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-look501")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## the finished parts for one prop ([mesh, transform, material key] as react44 merges them), or the ones it had
static func parts(key: String, had: Array) -> Array:
	if not on(): return had
	match key:
		"k_can_red": return _can(0.13, 0.15, "can_red")
		"k_can_blue": return _can(0.12, 0.17, "can_blue")
		"k_bucket": return _bucket("bucket", "can_steel")
		"k_bucket_o": return _bucket("bucket_o", "can_steel")
		"k_crate": return _crate(0.5, "crate", 0.034) + had.slice(1)
		"k_crate_g": return _crate(0.36, "crate_g", 0.026) + had.slice(1)
		"k_cone": return _cone()
		"k_pipe": return _pipe()
		"k_gear": return _gear()
		"k_bottle": return [[_lathe("bottle", [0, -0.1, 0.05, -0.1, 0.06, -0.088, 0.06, 0.02, 0.05, 0.062, 0.027, 0.1, 0.021, 0.168, 0.027, 0.171, 0.027, 0.187, 0.017, 0.19, 0.016, 0.175, 0, 0.175], 14), _at(), "leaf_c"],
			[_lathe("bottle_l", [0.0608, -0.065, 0.0615, -0.063, 0.0615, 0.0, 0.0608, 0.002], 14), _at(), "cone_w"]]
		"drum_drum_r": return _drum("drum_r")
		"drum_drum_b": return _drum("drum_b")
		"bell_hang": return [had[0], [_lathe("bell", [0.0, -0.2, 0.05, -0.202, 0.075, -0.22, 0.088, -0.26, 0.1, -0.34, 0.128, -0.41, 0.17, -0.455, 0.2, -0.475, 0.22, -0.482, 0.22, -0.5, 0.205, -0.498, 0.155, -0.455, 0.112, -0.4, 0.085, -0.33, 0.0, -0.24], 20), _at(), "brass"], had[2]]
	return had

static func _at(p := Vector3.ZERO, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), p)

static func _bx(x: float, y: float, z: float) -> Mesh:
	var k := "bx%.3f_%.3f_%.3f" % [x, y, z]
	if not _made.has(k): var b := BoxMesh.new(); b.size = Vector3(x, y, z); _made[k] = b
	return _made[k]

# ------------------------------------------------------------------ shape makers
## a turned shape: `prof` is r, y, r, y, ... from the bottom outside round to wherever it ends; corners sharper than
## 40 degrees stay crisp, the rest is smooth
static func _lathe(key: String, prof: Array, seg: int) -> Mesh:     # load614: kept on disk between launches
	if not _made.has(key): _made[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("l501 lathe " + key, func() -> Mesh: return _lathe614(key, prof, seg))
	return _made[key]
static func _lathe614(key: String, prof: Array, seg: int) -> Mesh:
	if _made.has(key): return _made[key]
	var p: Array[Vector2] = []
	for i in range(0, prof.size(), 2): p.append(Vector2(prof[i], prof[i + 1]))
	var nn: Array[Vector2] = []
	for i in p.size() - 1:
		var d := (p[i + 1] - p[i]).normalized(); nn.append(Vector2(d.y, -d.x))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nn.size():
		var n0 := nn[i]; var n1 := nn[i]
		if i > 0 and nn[i].dot(nn[i - 1]) > 0.766: n0 = (nn[i] + nn[i - 1]).normalized()
		if i < nn.size() - 1 and nn[i].dot(nn[i + 1]) > 0.766: n1 = (nn[i] + nn[i + 1]).normalized()
		for s in seg:
			var u0 := float(s) / seg; var u1 := float(s + 1) / seg
			var quad := [[u0, p[i], n0, 0.0], [u1, p[i], n0, 0.0], [u1, p[i + 1], n1, 1.0], [u0, p[i + 1], n1, 1.0]]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				if (tri == [0, 1, 2] and p[i].x < 0.0001) or (tri == [0, 2, 3] and p[i + 1].x < 0.0001): continue   # no slivers at the axis
				for k in tri:
					var q: Array = quad[k]
					var c := cos(q[0] * TAU); var sn := sin(q[0] * TAU)
					var r: Vector2 = q[1]; var n: Vector2 = q[2]
					st.set_uv(Vector2(q[0], q[3])); st.set_normal(Vector3(n.x * c, n.y, n.x * sn)); st.add_vertex(Vector3(r.x * c, r.y, r.x * sn))
	st.index()      # react44 joins these with box meshes, and joining drops the shapes that have no index
	st.generate_tangents()
	_made[key] = st.commit()
	return _made[key]

## a bent wire through `pts`
static func _wire(key: String, pts: Array, r: float) -> Mesh:     # load614: kept on disk between launches
	if not _made.has(key): _made[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("l501 wire " + key, func() -> Mesh: return _wire614(key, pts, r))
	return _made[key]
static func _wire614(key: String, pts: Array, r: float) -> Mesh:
	if _made.has(key): return _made[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	var ref := Vector3.UP if absf((pts[1] - pts[0]).normalized().y) < 0.7 else Vector3.RIGHT     # one for the whole wire, or it twists
	for i in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var a := d.cross(ref).normalized(); var b := d.cross(a)
		var ring := []
		for k in 6: ring.append(a * cos(k * TAU / 6) + b * sin(k * TAU / 6))
		rings.append(ring)
	for i in pts.size() - 1:
		for k in 6:
			var k2 := (k + 1) % 6
			for e in [[i, k], [i + 1, k], [i + 1, k2], [i, k], [i + 1, k2], [i, k2]]:
				var n: Vector3 = rings[e[0]][e[1]]
				st.set_uv(Vector2(e[1] / 6.0, e[0])); st.set_normal(n); st.add_vertex(pts[e[0]] + n * r)
	st.index()      # react44 joins these with box meshes, and joining drops the shapes that have no index
	st.generate_tangents()
	_made[key] = st.commit()
	return _made[key]

## a closed round shape from `at(i, j)`: i round the axis, j from the top down. Normals come from the neighbours on the
## grid (SurfaceTool's own left a dark slit in the side)
static func _blob(at: Callable, seg: int, rings: int) -> Mesh:
	var nrm := func(i: int, j: int) -> Vector3:
		if j == 0: return Vector3.UP
		if j == rings: return Vector3.DOWN
		var a: Vector3 = at.call(posmod(i + 1, seg), j) - at.call(posmod(i - 1, seg), j)
		var b: Vector3 = at.call(i % seg, j + 1) - at.call(i % seg, j - 1)
		return a.cross(b).normalized()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings:
		for i in seg:
			for t in [[[i, j], [i + 1, j + 1], [i + 1, j]], [[i, j], [i, j + 1], [i + 1, j + 1]]]:
				if (j == 0 and t[2][1] == 0) or (j == rings - 1 and t[1][1] == rings and t[2][1] == rings): continue     # nothing at the poles
				for e in t:
					st.set_uv(Vector2(float(e[0]) / seg, float(e[1]) / rings)); st.set_normal(nrm.call(e[0], e[1])); st.add_vertex(at.call(e[0] % seg, e[1]))
	st.index(); st.generate_tangents()
	return st.commit()

# ------------------------------------------------------------------ props
static func _can(r: float, h: float, m: String) -> Array:
	var k := "can%.2f" % r
	return [[_lathe(k, [r - 0.008, -h + 0.012, r, -h + 0.024, r, h - 0.036, r - 0.018, h - 0.01], 18), _at(), m],
		[_lathe(k + "b", [0.0, -h + 0.014, r - 0.03, -h + 0.014, r - 0.022, -h, r - 0.012, -h, r - 0.006, -h + 0.014], 18), _at(), "can_steel"],
		[_lathe(k + "t", [r - 0.018, h - 0.012, r - 0.012, h - 0.006, r - 0.012, h + 0.004, r - 0.02, h + 0.008, r - 0.028, h + 0.002, r - 0.03, h - 0.012, 0.0, h - 0.012], 18), _at(), "can_steel"],
		[_lathe(k + "s", [r, -h * 0.36, r + 0.0012, -h * 0.35, r + 0.0012, h * 0.3, r, h * 0.31], 18), _at(), "cone_w"],
		[_bx(0.026, 0.006, 0.05), _at(Vector3(0, h - 0.008, 0.022)), "scrap_b"]]

static func _bucket(m: String, rim: String) -> Array:
	var arc := []
	for i in 13:
		var a := PI * i / 12.0
		arc.append(Vector3(cos(a) * 0.243, 0.15 - 0.075 * sin(a), sin(a) * 0.236 + 0.004))
	return [[_lathe("pail", [0, -0.168, 0.15, -0.168, 0.156, -0.18, 0.17, -0.18, 0.1735, -0.165, 0.1945, -0.03, 0.2035, -0.024, 0.2055, -0.012, 0.1985, -0.004, 0.214, 0.09, 0.223, 0.096, 0.225, 0.108, 0.2185, 0.116, 0.226, 0.168], 22), _at(), m],
		[_lathe("pail_in", [0.222, 0.168, 0.162, -0.15, 0.0, -0.15], 22), _at(), "iron"],
		[_lathe("pail_rim", [0.226, 0.166, 0.238, 0.17, 0.243, 0.18, 0.238, 0.19, 0.228, 0.193, 0.22, 0.186, 0.221, 0.166], 22), _at(), rim],
		[_wire("pail_wire", arc, 0.0065), _at(), rim],
		[_bx(0.03, 0.05, 0.035), _at(Vector3(0.226, 0.145, 0)), rim], [_bx(0.03, 0.05, 0.035), _at(Vector3(-0.226, 0.145, 0)), rim]]

## a crate of boards round a dark core: the gaps between boards are real
static func _crate(s: float, m: String, t: float) -> Array:
	var out := [[_bx(s - t * 2.0, s - t * 2.0, s - t * 2.0), _at(), "base_dark"]]
	var h := s * 0.5; var gap := s * 0.022
	var w := s / 4.0
	for i in 4:
		var y := -h + w * (i + 0.5)
		for side in 4:
			out.append([_bx(s - t * 2.0, w - gap, t), Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO) * _at(Vector3(0, y, h - t * 0.5 - 0.003)), m])
		out.append([_bx(s - 0.004, t, w - gap), _at(Vector3(0, h - t * 0.5, y)), m])
		out.append([_bx(s - 0.004, t, w - gap), _at(Vector3(0, -h + t * 0.5, y)), m])
	for c in 4:
		out.append([_bx(t * 1.6, s - t * 2.0, t * 1.6), _at(Vector3((h - t * 0.8) * (1 if c % 2 else -1), 0, (h - t * 0.8) * (1 if c > 1 else -1))), m])
	return out

static func _cone() -> Array:
	var r := func(y: float) -> float: return lerpf(0.152, 0.024, (y + 0.2) / 0.47)
	var band := func(k: String, a: float, b: float) -> Mesh:
		var ra: float = r.call(a); var rb: float = r.call(b)
		return _lathe(k, [ra, a, ra + 0.0018, a + 0.002, rb + 0.0018, b - 0.002, rb, b], 18)
	return [[_lathe("cone", [0.172, -0.222, 0.17, -0.212, 0.152, -0.2, 0.024, 0.27, 0.02, 0.278, 0.013, 0.278, 0.011, 0.26, 0.0, 0.25], 18), _at(), "cone"],
		[band.call("cone_b1", -0.02, 0.075), _at(), "cone_w"], [band.call("cone_b2", 0.125, 0.175), _at(), "cone_w"],
		[_bx(0.42, 0.04, 0.42), _at(Vector3(0, -0.24, 0)), "base_dark"]]      # one slab: a stepped one reads as loose stripes

static func _pipe() -> Array:
	var lie := Vector3(0, 0, PI / 2)
	var out := [[_lathe("pipe", [0.046, -0.4, 0.056, -0.4, 0.06, -0.396, 0.06, 0.396, 0.056, 0.4, 0.046, 0.4], 14), _at(Vector3.ZERO, lie), "scrap_b"],
		[_lathe("pipe_in", [0.046, 0.4, 0.046, -0.4], 14), _at(Vector3.ZERO, lie), "base_dark"],
		[_lathe("flange", [0.06, -0.022, 0.082, -0.022, 0.086, -0.018, 0.086, 0.018, 0.082, 0.022, 0.06, 0.022], 16), _at(Vector3(-0.3, 0, 0), lie), "scrap"],
		[_lathe("collar", [0.06, -0.03, 0.068, -0.026, 0.068, 0.026, 0.06, 0.03], 14), _at(Vector3(0.12, 0, 0), lie), "scrap"]]
	for i in 6:
		var a := i * TAU / 6
		out.append([_lathe("bolt", [0.0085, -0.031, 0.0085, 0.031, 0.0, 0.031], 6), _at(Vector3(-0.3, cos(a) * 0.073, sin(a) * 0.073), lie), "iron"])
	return out

static func _gear() -> Array:
	return [[_cog("cog", 10, 0.205, 0.28, 0.02), _at(), "brass"],
		[_lathe("cog_web", [0.075, 0.018, 0.085, 0.03, 0.105, 0.03, 0.115, 0.0201], 20), _at(), "brass"],
		[_lathe("cog_web2", [0.115, -0.0201, 0.105, -0.03, 0.085, -0.03, 0.075, -0.018], 20), _at(), "brass"],
		[_lathe("cog_hub", [0.05, -0.034, 0.075, -0.034, 0.078, -0.03, 0.078, 0.03, 0.075, 0.034, 0.05, 0.034, 0.05, -0.034], 16), _at(), "iron"]]

## a flat toothed ring (open middle, hidden by the hub), thickness 2 * t
static func _cog(key: String, teeth: int, r0: float, r1: float, t: float) -> Mesh:     # load614: kept on disk between launches
	if not _made.has(key): _made[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("l501 cog " + key, func() -> Mesh: return _cog614(key, teeth, r0, r1, t))
	return _made[key]
static func _cog614(key: String, teeth: int, r0: float, r1: float, t: float) -> Mesh:
	if _made.has(key): return _made[key]
	var o: Array[Vector2] = []
	for i in teeth:
		for e in [[-0.30, r0], [-0.17, r1], [0.17, r1], [0.30, r0]]:
			var a: float = (i + e[0]) * TAU / teeth
			o.append(Vector2(cos(a), sin(a)) * float(e[1]))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := 0.055
	var put := func(v: Vector3, n: Vector3) -> void: st.set_uv(Vector2(v.x, v.z) * 2.0); st.set_normal(n); st.add_vertex(v)
	for i in o.size():
		var a := o[i]; var b := o[(i + 1) % o.size()]
		var ia := a.normalized() * inner; var ib := b.normalized() * inner
		for s in [1.0, -1.0]:
			var q := [Vector3(ia.x, t * s, ia.y), Vector3(a.x, t * s, a.y), Vector3(b.x, t * s, b.y), Vector3(ib.x, t * s, ib.y)]
			for k in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]): put.call(q[k], Vector3(0, s, 0))
		var d := (b - a).normalized(); var n := Vector3(d.y, 0, -d.x)
		var w := [Vector3(a.x, -t, a.y), Vector3(b.x, -t, b.y), Vector3(b.x, t, b.y), Vector3(a.x, t, a.y)]
		for k in [0, 1, 2, 0, 2, 3]: put.call(w[k], n)
	st.index()      # react44 joins these with box meshes, and joining drops the shapes that have no index
	st.generate_tangents()
	_made[key] = st.commit()
	return _made[key]

static func _drum(m: String) -> Array:
	return [[_lathe("drum", [0.0, 0.012, 0.285, 0.012, 0.29, 0.0, 0.306, 0.0, 0.31, 0.012, 0.3, 0.026, 0.3, 0.17, 0.311, 0.188, 0.314, 0.2, 0.311, 0.212, 0.3, 0.23, 0.3, 0.59, 0.311, 0.608, 0.314, 0.62, 0.311, 0.632, 0.3, 0.65,
			0.3, 0.874, 0.31, 0.888, 0.306, 0.9, 0.29, 0.9, 0.285, 0.888, 0.284, 0.872, 0.0, 0.872], 26), _at(), m],
		[_lathe("bung", [0.036, 0.0, 0.036, 0.018, 0.03, 0.022, 0.014, 0.022, 0.012, 0.014, 0.0, 0.014], 10), _at(Vector3(0.17, 0.872, 0)), "scrap_b"],
		[_lathe("bung2", [0.022, 0.0, 0.022, 0.016, 0.018, 0.02, 0.0, 0.02], 10), _at(Vector3(-0.19, 0.872, 0.03)), "scrap_b"]]

# ------------------------------------------------------------------ react73's pots, pumpkins and bottles
## the prop's own nodes and materials, new shapes (children in the order _make_pot adds them)
static func dress_pot(n: Node3D, sub: String) -> void:
	if not on(): return
	var a := n.get_child(0) as MeshInstance3D
	match sub:
		"pot":
			a.mesh = _lathe("pot", [0.0, -0.145, 0.118, -0.145, 0.122, -0.15, 0.132, -0.148, 0.175, 0.07, 0.192, 0.072, 0.2, 0.08, 0.204, 0.142, 0.198, 0.15, 0.182, 0.15, 0.176, 0.142, 0.172, 0.115, 0.0, 0.122], 20)
			var b := n.get_child(1) as MeshInstance3D
			if Mat500.on() and Mat500.PUFF:
				b.mesh = Mat500.puff(false); b.scale = Vector3(0.44, 0.38, 0.44)
				b.material_override = Mat500.leafy(b.material_override, "pot_bush")
		"pumpkin":
			a.mesh = _pumpkin()
			n.get_child(1).mesh = _wire("stem", [Vector3(0, -0.075, 0), Vector3(0.002, -0.03, 0), Vector3(0.012, 0.012, 0.004), Vector3(0.034, 0.04, 0.01)], 0.017)
		_:
			a.mesh = _lathe("bot73", [0.0, -0.152, 0.058, -0.158, 0.068, -0.15, 0.07, -0.138, 0.07, 0.02, 0.06, 0.052, 0.036, 0.085, 0.03, 0.135, 0.035, 0.138, 0.035, 0.156, 0.026, 0.16, 0.022, 0.146, 0.0, 0.146], 14)

static func _pumpkin() -> Mesh:
	if _made.has("pumpkin"): return _made.pumpkin
	var seg := 40; var rings := 12
	var at := func(i: int, j: int) -> Vector3:
		var ph := TAU * i / seg; var th := PI * j / rings
		var rib := 1.0 - 0.13 * pow(absf(cos(ph * 4.5)), 6.0) * sin(th)         # nine lobes with narrow creases (cos 4.5 x: 9 zeros)
		var y := cos(th) * 0.19 - 0.05 * pow(absf(cos(th)), 6.0) * signf(cos(th))   # dimples at the stem and under it
		return Vector3(cos(ph) * sin(th) * 0.24 * rib, y, sin(ph) * sin(th) * 0.24 * rib)
	_made["pumpkin"] = _blob(at, seg, rings)
	return _made.pumpkin

# ------------------------------------------------------------------ the plaza's produce sacks and window boxes
## a tied-open sack (it was a plain ball) and its heap of fruit (it was half a ball); same nodes, places and materials
static func sack(bag: MeshInstance3D, heap: MeshInstance3D) -> void:
	if not on(): return
	bag.mesh = _lathe("sack", [0.0, -0.355, 0.21, -0.352, 0.3, -0.31, 0.345, -0.2, 0.36, -0.05, 0.342, 0.12, 0.285, 0.26, 0.236, 0.315, 0.25, 0.345, 0.262, 0.372, 0.248, 0.388, 0.226, 0.37, 0.205, 0.32, 0.0, 0.32], 20)
	if not _made.has("heap"):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var b := SphereMesh.new(); b.radius = 0.062; b.height = 0.116; b.radial_segments = 10; b.rings = 5
		for ring in [[7, 0.142, 0.035], [6, 0.098, 0.095], [1, 0.0, 0.14]]:
			for i in ring[0]:
				var a: float = (i + ring[1] * 3.0) * TAU / ring[0]
				st.append_from(b, 0, Transform3D(Basis.from_euler(Vector3(a, a * 2.0, 0)), Vector3(cos(a) * ring[1], ring[2], sin(a) * ring[1])))
		_made["heap"] = st.commit()
	heap.mesh = _made.heap

## a window-box plant: mat500's leaf ball in the size of the bare ball it was
static func posy(ball: MeshInstance3D, key: String) -> void:
	if not on() or not Mat500.on() or not Mat500.PUFF: return
	var m := ball.material_override if ball.material_override else ball.mesh.surface_get_material(0)
	if not m is StandardMaterial3D: return
	ball.scale = Vector3.ONE * (ball.mesh as SphereMesh).radius * 2.0
	ball.mesh = Mat500.puff(false); ball.material_override = Mat500.leafy(m, "plaza_" + key)
