extends RefCounted
## market547: the Market Terrace's and Roof Gardens' wall dressing (look46) on PC, `--no-market547` turns it off.
##  - Nothing hangs in the air. look46 finds walls with physics rays, and a stall, a cart or a round house has a plain box
##    for a collider, so posters, pots, pipes and stains hung up to a metre from anything you can see. `seat()` looks for the
##    drawn wall behind a piece: the piece is moved onto it, or left out if there is none. No random number is skipped, so
##    everything else lands where it did; none of these pieces has a collider.
##  - The goods strung along the stalls (cones, balls and discs) are chillies, garlic, fish, pans and herbs on one rope;
##    posters are paper; the barrels have staves and the sacks a tied neck.
const T530 := preload("res://scripts/level/trim530/trim530.gd")
const Bags := preload("res://scripts/level/bags514/bags514.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")
const Device := preload("res://scripts/device.gd")

const REACH := 0.6          # how far in front of or behind the collider's face a drawn wall is looked for
const FLAT := 0.12          # how much the wall may bulge behind one flat piece

static var ON := not OS.get_cmdline_user_args().has("--no-market547")
static var _near: Array = []          # [mesh, its global transform, its box in the level grown by REACH]
static var _tri := {}                 # mesh id -> TriangleMesh, only while look46 builds
static var stats := { kept = 0, moved = 0, dropped = 0 }

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

# ------------------------------------------------------------------ is there a wall?
static func begin(L: Node3D, areas: Array) -> void:
	_near.clear(); _tri.clear(); stats = { kept = 0, moved = 0, dropped = 0 }
	if not on(): return
	for g: GeometryInstance3D in L.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree(): continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh: _stand((g as MeshInstance3D).mesh, g.global_transform, areas)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm.transform_format != MultiMesh.TRANSFORM_3D: continue
			for i in mm.instance_count: _stand(mm.mesh, g.global_transform * mm.get_instance_transform(i), areas)

static func _stand(m: Mesh, t: Transform3D, areas: Array) -> void:
	if absf(t.basis.determinant()) < 1e-9: return
	var b := (t * m.get_aabb()).abs()
	if b.size.y < 0.5: return                       # floors, rugs, stains
	for a: Rect2 in areas:
		if a.intersects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z)): _near.append([m, t, b.grow(REACH)]); return

static func end() -> void:
	if OS.get_cmdline_user_args().has("--look46-stats"): print("[market547] on a drawn wall %d, moved onto one %d, left out %d; %d meshes read" % [stats.kept, stats.moved, stats.dropped, _tri.size()])
	_near.clear(); _tri.clear()

## T moved onto the drawn wall behind the points `at` (x, y in the wall's plane), or [] when one of them has none
static func seat(T: Transform3D, at: Array) -> Array:
	if not on() or DisplayServer.get_name() == "headless": return [T]      # (no mesh data to read there)
	var lo := INF; var hi := -INF
	for q: Vector2 in at:
		var z := _depth(T, Vector3(q.x, q.y, 0))
		if z == INF: stats.dropped += 1; return []
		lo = minf(lo, z); hi = maxf(hi, z)
	if hi - lo > FLAT: stats.dropped += 1; return []
	if absf(hi) < 0.02: stats.kept += 1; return [T]
	stats.moved += 1
	return [T * T530._at(Vector3(0, 0, hi))]

static func _depth(T: Transform3D, q: Vector3) -> float:
	var a := T * (q + Vector3(0, 0, REACH)); var b := T * (q - Vector3(0, 0, REACH)); var mid := T * q
	var best := INF
	for e in _near:
		if not (e[2] as AABB).has_point(mid): continue
		var id := (e[0] as Mesh).get_instance_id()
		if not _tri.has(id): _tri[id] = _solid(e[0])
		if _tri[id] == null: continue
		var inv := (e[1] as Transform3D).affine_inverse()
		var h: Dictionary = (_tri[id] as TriangleMesh).intersect_segment(inv * a, inv * b)
		if h.is_empty(): continue
		var z := ((e[1] as Transform3D) * (h.position as Vector3) - mid).dot(T.basis.z)
		if best == INF or z > best: best = z                 # the face nearest to the viewer
	return best

## (Mesh.get_faces() would keep a copy on every mesh for good, see mem319)
static func _solid(m: Mesh) -> TriangleMesh:
	var f := PackedVector3Array()
	for s in m.get_surface_count():
		if m is ArrayMesh and (m as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var ar := m.surface_get_arrays(s)
		if ar.is_empty() or ar[Mesh.ARRAY_VERTEX] == null: continue
		var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		if ar[Mesh.ARRAY_INDEX] == null: f.append_array(v)
		else:
			var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var from := f.size(); f.resize(from + ix.size())
			for i in ix.size(): f[from + i] = v[ix[i]]
	if f.is_empty(): return null
	var tm := TriangleMesh.new()
	return tm if tm.create_from_faces(f) else null

# ------------------------------------------------------------------ paper
## a unit poster (z in metres): one lower corner lifts off, the paper is a little wavy
static func bill() -> Mesh:
	return T530._once("bill", func() -> Mesh: return T530._join([[_leaf(0.05, 0.0), T530._at(), func(q: Vector3) -> float: return 0.93 + 0.07 * sin(q.y * 7.0 + q.x * 4.0)]]))

## the scrap pasted over it: a torn edge, no curl
static func scrap() -> Mesh:
	return T530._once("scrap", func() -> Mesh: return T530._join([[_leaf(0.004, 0.025), T530._at(), 1.0]]))

static func _leaf(lift: float, torn: float) -> Mesh:
	return T530._sheet(func(u: float, v: float) -> Vector3:
		var c := maxf(0.0, u - v - 1.0)                      # 0 but for the lower right corner
		var e := torn * (absf(sin(v * 9.0 + u * 5.0)) + 0.6 * sin(u * 17.0 - v * 7.0)) * smoothstep(0.7, 1.0, maxf(absf(u), absf(v)))
		return Vector3(u * (0.5 - e) - 0.04 * c * c, v * (0.5 - e) + 0.05 * c * c, 0.004 + 0.002 * sin(v * 8.0 + u * 3.0) + lift * c * c), 12, 14)

# ------------------------------------------------------------------ goods on a rope
## T: look46's stall; k picks what hangs where, as there; y: the rope's height
static func strings(K: Dictionary, T: Transform3D, k: int, y: float) -> void:
	var pts := []
	for i in 33: var u := i / 32.0; pts.append(Vector3(-1.35 + 2.7 * u, y - 0.64 * u * (1.0 - u), 1.12))
	K.add.call(T530._once("awning_rope", T530._rope.bind(pts, 0.0125)), K.tint, T, T530.ROPE)
	for i in range(1, 8):
		var u := i / 8.0
		var cur := Vector3(-1.35 + 2.7 * u, y - 0.64 * u * (1.0 - u), 1.12)
		var drop := 0.24 + 0.12 * ((i * 7 + k) % 3)
		K.add.call(TK.cyl_mesh(5), TK.mat("rope"), T * TK.tf(cur - Vector3(0, drop / 2, 0), Vector3(0.012, drop, 0.012)))
		var e := T * T530._at(cur - Vector3(0, drop, 0), Vector3(0, 0.5 * sin(i * 2.3 + k), 0))
		match (i + k) % 4:
			0: K.add.call(T530._once("chillies", _chillies), K.tint, e)
			1: K.add.call(T530._once("garlic", _garlic), K.tint, e)
			2: K.add.call(T530._once("fish", _fish), K.tint, e)
			_: K.add.call(T530._once("pan", _pan), TK.mat("brass"), e)
		if (i + k) % 3 == 0: K.add.call(T530._once("herbs", _herbs), K.tint, T * T530._at(cur + Vector3(0.12, 0, 0), Vector3(0, i * 1.3, 0)))

static func _chillies() -> Mesh:
	var pod := func(x: float, i: int) -> Vector3:       # along x, a bent horn
		var t := clampf(x / 0.2, 0.0, 1.0); var a := TAU * i / 8
		var r := 0.0 if x < 0.0001 or x > 0.1999 else 0.021 * pow(sin(PI * pow(t, 0.45)), 0.7) * (1.0 - 0.35 * t)
		return Vector3(x, cos(a) * r - 0.045 * t * t, sin(a) * r)
	var p := []
	var one := Bags._skin(pod, [0.0, 0.006, 0.02, 0.05, 0.09, 0.13, 0.165, 0.19, 0.2], 8)
	var cap := Look501._lathe("m_cap", [0.0, 0.03, 0.004, 0.03, 0.006, 0.008, 0.021, 0.0, 0.019, -0.012], 8)
	for i in 8:
		var a := i * 2.4; var t := T530._at(Vector3(cos(a) * 0.022, -0.015 - 0.016 * i, sin(a) * 0.022), Vector3(0, -a, -1.2 + 0.08 * (i % 3)))
		p.append([one, t, Color(0.85, 0.12, 0.08) * (0.8 + 0.1 * (i % 3))])
		p.append([cap, t * T530._at(Vector3(0.004, 0, 0), Vector3(0, 0, PI / 2)), Color(0.25, 0.42, 0.12)])
	return T530._join(p)

static func _garlic() -> Mesh:
	var bulb := Look501._blob(func(i: int, j: int) -> Vector3:
		var th := PI * j / 9.0; var ph := TAU * i / 24.0
		var r := (0.055 * pow(sin(th), 0.85) + 0.008 * smoothstep(0.75, 0.0, th)) * (1.0 + 0.06 * cos(ph * 6.0) * sin(th)) if j < 9 and j > 0 else 0.0
		return Vector3(cos(ph) * r, 0.05 * cos(th) + 0.03 * pow(maxf(cos(th), 0.0), 6.0), sin(ph) * r), 24, 9)
	var p := []
	for i in 3:                                         # a short plait of three heads
		var at := T530._at(Vector3([0.03, -0.035, 0.01][i], -0.06 - i * 0.075, [0.02, 0.01, 0.035][i]), Vector3(0.25 * (i - 1), i * 1.1, 0.3 * (1 - i)))
		p.append([bulb, at, func(q: Vector3) -> float: return 0.86 + 0.14 * sin(q.x * 160.0)])
		p.append([Look501._wire("m_stalk", [Vector3(0, 0.07, 0), Vector3(0.0, 0.1, 0.0), Vector3(-0.01, 0.14, -0.01)], 0.007), at, Color(0.8, 0.72, 0.52)])
	for e in p: if not e[2] is Color: e[2] = Color(0.96, 0.93, 0.84)
	return T530._join(p)

static func _fish() -> Mesh:
	var body := func(x: float, i: int) -> Vector3:      # nose at x = 0, hung by the tail
		var t := clampf(x / 0.3, 0.0, 1.0); var a := TAU * i / 14
		var r := 0.0 if t < 0.001 or t > 0.999 else pow(sin(PI * pow(t, 0.62)), 0.75) * 0.5
		return Vector3(x, cos(a) * r * 0.105 + 0.005, sin(a) * r * 0.05)
	var fin := func(a: Vector3, b: Vector3, c: Vector3) -> Mesh: return T530._sheet(func(u: float, v: float) -> Vector3: return a.lerp(b.lerp(c, v * 0.5 + 0.5), u * 0.5 + 0.5) + Vector3(0, 0, 0.003 * sin(v * 9.0) * (u + 1.0)), 2, 6)
	var hang := T530._at(Vector3(0, -0.36, 0), Vector3(0, 0, PI / 2))
	var p := [[Bags._skin(body, [0.0, 0.004, 0.015, 0.035, 0.06, 0.09, 0.13, 0.17, 0.21, 0.25, 0.28, 0.295, 0.3], 14), hang, func(q: Vector3) -> float: return 1.0 if q.x > -0.012 else 0.62],
		[fin.call(Vector3(0.285, 0.004, 0), Vector3(0.36, -0.045, 0), Vector3(0.36, 0.055, 0)), hang, 0.6], [fin.call(Vector3(0.1, 0.045, 0), Vector3(0.2, 0.04, 0), Vector3(0.19, 0.085, 0)), hang, 0.6],
		[fin.call(Vector3(0.12, -0.04, 0), Vector3(0.18, -0.035, 0), Vector3(0.18, -0.07, 0)), hang, 0.6]]
	for s in [-1.0, 1.0]:
		p.append([Look501._lathe("m_eye", [0.0, 0.0, 0.008, 0.0, 0.006, 0.004, 0.0, 0.005], 8), hang * T530._at(Vector3(0.036, 0.012, s * 0.0135), Vector3(s * PI / 2, 0, 0)), 0.06])
	for e in p:                                         # silver, painted into the points: one mesh, one colour
		var g = e[2]
		e[2] = (Color(0.72, 0.78, 0.82) * g) if g is float else g
	return T530._join(p)

static func _pan() -> Mesh:
	var flat := T530._at(Vector3(0, -0.36, 0), Vector3(PI / 2, 0, 0))
	return T530._join([[Look501._lathe("m_pan", [0.0, -0.022, 0.115, -0.022, 0.128, -0.014, 0.15, 0.022, 0.155, 0.025, 0.152, 0.029, 0.146, 0.026, 0.124, -0.009, 0.112, -0.015, 0.0, -0.015], 24), flat, 1.0],
		[T530._soft(Vector3(0.013, 0.085, 0.004), 0.0035), T530._at(Vector3(0, -0.13, 0.022)), 1.0],
		[Look501._wire("m_eyelet", [Vector3(0, -0.045, 0.022), Vector3(0.016, -0.03, 0.022), Vector3(0.012, -0.008, 0.022), Vector3(-0.012, -0.008, 0.022), Vector3(-0.016, -0.03, 0.022), Vector3(0, -0.045, 0.022)], 0.004), T530._at(), 1.0]])

static func _herbs() -> Mesh:
	var p := []
	var leaf := T530._sheet(func(u: float, v: float) -> Vector3:
		var t := v * 0.5 + 0.5
		return Vector3(u * 0.02 * sin(PI * clampf(t * 0.9 + 0.06, 0.0, 1.0)), -t * 0.075, 0.012 * u * u + 0.02 * t * t), 2, 3)
	for i in 34:
		var a := i * 2.39996; var d := i / 34.0; var r := 0.014 + 0.05 * sqrt(d) * (0.4 + 0.6 * d)
		p.append([leaf, T530._at(Vector3(cos(a) * r, -0.1 - 0.2 * d, sin(a) * r), Vector3(0, PI / 2 - a, 0)) * T530._at(Vector3.ZERO, Vector3(-0.5 - 0.35 * d, 0, 0)), Color(0.35, 0.6, 0.25) * (0.7 + 0.12 * (i % 4))])
	for i in 7:
		var a := i * TAU / 7.0
		p.append([Look501._wire("m_stem%d" % i, [Vector3(cos(a) * 0.017, 0.0, sin(a) * 0.017), Vector3(cos(a) * 0.008, -0.05, sin(a) * 0.008), Vector3(cos(a) * 0.03, -0.2, sin(a) * 0.03)], 0.0035), T530._at(), Color(0.4, 0.5, 0.22)])
	p.append([Look501._lathe("m_twine", [0.012, -0.06, 0.017, -0.056, 0.017, -0.044, 0.012, -0.04], 10), T530._at(), T530.ROPE])
	return T530._join(p)

## the slate on the counter: a frame round it (the chalk strokes stay look46's)
static func slate(K: Dictionary, xf: Transform3D) -> void:
	K.add.call(T530._once("slate", func() -> Mesh:
		var p := [[T530._bx(0.46, 0.32, 0.016), T530._at(Vector3(0, 0, -0.004)), 1.0]]
		for s in [-1.0, 1.0]:
			p.append([T530._soft(Vector3(0.25, 0.017, 0.015), 0.005), T530._at(Vector3(0, s * 0.163, 0.01)), 1.0])
			p.append([T530._soft(Vector3(0.017, 0.147, 0.014), 0.005), T530._at(Vector3(s * 0.233, 0, 0.01)), 1.0])
		return T530._join(p)), TK.mat("wood_dark"), xf)

# ------------------------------------------------------------------ on the floor
static func barrel(K: Dictionary, T: Transform3D) -> void:
	K.add.call(T530._once("cask", _cask), TK.mat("wood_dark"), T, Color.WHITE, true)
	K.add.call(T530._once("cask_hoops", _hoops), TK.mat("iron"), T)
	K.add.call(T530._once("cask_lid", _lid), TK.mat("wood"), T)

static func _belly(y: float) -> float: return 0.35 + 0.05 * sin(PI * clampf(y / 0.92, 0.0, 1.0))

static func _cask() -> Mesh:
	var p := []; var n := 18
	for i in n:
		var a0 := TAU * i / n
		p.append([T530._sheet(func(u: float, v: float) -> Vector3:
			var y := 0.46 + v * 0.46; var a := a0 + u * PI / n; var r := _belly(y) - 0.007 * pow(absf(u), 6.0)      # a groove between staves
			return Vector3(sin(a) * r, y, cos(a) * r), 6, 8, false), T530._at(), 1.0])
	p.append([Look501._lathe("m_cask_rim", [0.351, 0.92, 0.32, 0.92, 0.318, 0.87], 24), T530._at(), 1.0])
	return T530._join(p)

static func _hoops() -> Mesh:
	var p := []
	for y in [0.07, 0.24, 0.68, 0.85]:
		var r := _belly(y - 0.025); var r2 := _belly(y + 0.025)
		p.append([Look501._lathe("m_hoop%.2f" % y, [r - 0.004, y - 0.028, r + 0.007, y - 0.026, r2 + 0.007, y + 0.026, r2 - 0.004, y + 0.028], 28), T530._at(), 1.0])
		p.append([T530._bolt(), T530._at(Vector3(0, y, _belly(y) + 0.004), Vector3(PI / 2, 0, 0)), 1.0])
	return T530._join(p)

static func _lid() -> Mesh:
	var p := []
	for k in 5:
		var x := -0.256 + k * 0.128
		p.append([T530._bx(0.122, 0.02, 2.0 * sqrt(0.119 - pow(absf(x) + 0.061, 2.0))), T530._at(Vector3(x, 0.875, 0)), 1.0])
	p.append([Look501._lathe("m_under", [0.345, 0.86, 0.0, 0.868], 20), T530._at(), 0.7])
	p.append([Look501._lathe("m_cork", [0.03, 0.88, 0.028, 0.905, 0.0, 0.907], 10), T530._at(Vector3(0.12, 0, 0.1)), 1.0])
	return T530._join(p)

## a full sack: `at` its middle, 0.62 high, tied at the neck
static func sack(K: Dictionary, at: Transform3D, c: Color) -> void:
	K.add.call(T530._once("full_sack", _sack), K.tint, at, c, true)

static func _sack() -> Mesh:
	var prof := [[0.0, -0.31], [0.2, -0.305], [0.27, -0.26], [0.305, -0.14], [0.3, 0.0], [0.27, 0.12], [0.2, 0.225], [0.105, 0.285], [0.062, 0.31], [0.06, 0.325], [0.085, 0.35], [0.125, 0.39], [0.135, 0.405], [0.1, 0.395], [0.05, 0.36], [0.0, 0.35]]
	var body := Look501._blob(func(i: int, j: int) -> Vector3:
		var q: Array = prof[prof.size() - 1 - j]; var a := TAU * i / 30.0
		var neck := smoothstep(0.02, 0.28, q[1])                                                        # pleats run up into the neck
		var r: float = q[0] * (1.0 + 0.10 * neck * sin(a * 10.0) + 0.03 * sin(a * 3.0 + 0.6) * (1.0 - neck) + 0.02 * sin(a * 5.0 + q[1] * 14.0))
		return Vector3(cos(a) * r, q[1] - 0.02 * (1.0 - neck) * sin(a * 2.0) * q[0], sin(a) * r * 0.84), 30, prof.size() - 1)
	var tie := []
	for i in 25: var a := TAU * i / 12.0; tie.append(Vector3(cos(a) * 0.07, 0.31 + 0.012 * i / 12.0, sin(a) * 0.062))
	tie.append_array([Vector3(0.1, 0.29, 0.05), Vector3(0.12, 0.23, 0.08)])
	return T530._join([[body, T530._at(), func(q: Vector3) -> float: return 0.8 + 0.2 * smoothstep(-0.3, -0.05, q.y) - 0.25 * smoothstep(0.24, 0.31, q.y) * smoothstep(0.37, 0.32, q.y)],
		[T530._rope(tie, 0.011), T530._at(), Color(0.5, 0.36, 0.24)]])
