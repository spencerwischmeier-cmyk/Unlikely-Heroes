extends RefCounted
## wreck515: what the panic knocked over (models/chaos: stall_wreck, sandbags, rubble, sawhorse, luggage_cart) was made of
## smooth slabs and pillows. Each part keeps its place, size, colour and material and gets a finished shape: a counter and
## crates of boards, sagging awning cloth, filled bags with pinched ends, broken concrete with bent bars, a barrier with
## clean stripes, tube rails on the cart. PC tier only, `--no-wreck515` turns it off. Colliders keep their size (`box`).
const Look501 := preload("res://scripts/level/look501/look501.gd")
const Bags := preload("res://scripts/level/bags514/bags514.gd")
const Device := preload("res://scripts/device.gd")
const G811 := preload("res://scripts/level/g811/g811.gd")      # g811: the counter is a broken frame, not a block
const Sack607 := preload("res://scripts/level/sack607/sack607.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-wreck515")

const G873 := preload("res://scripts/level/g873/g873.gd")
static var _key := ""                          # load614: the part being shaped
static var box := {}                              # prop -> its old outside box: chaos.gd sizes some colliders from the mesh

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## chaos.gd mesh_of(): reshape the model's parts before they are merged
static func dress(root: Node, name_: String) -> void:
	if not on() or not name_ in ["stall_wreck", "sandbags", "rubble", "sawhorse", "luggage_cart"]: return
	var had := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.transform; var up := mi.get_parent()
		while up is Node3D: xf = (up as Node3D).transform * xf; up = up.get_parent()
		had.append(xf * mi.mesh.get_aabb())
	box[name_] = had.reduce(func(a, b): return a.merge(b))
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		n += 1
		var k := String(mi.name)
		_key = "w515 %s %d " % [name_, n]
		match name_:
			"stall_wreck":
				if k.begins_with("aw"): _swap(mi, func(h): return _cloth(h, n))
				elif k == "counter": _swap(mi, func(h): return G811.counter(h, Bags._st(), _plank) if G811.ON else _boards(h, 5, 0.03))
				elif k.begins_with("crate"): _swap(mi, func(h): return _boards(h, 3, 0.022))
				elif k.begins_with("fruit"):
					_use(mi, _fruit())
				else: _swap(mi, func(h): return Bags._shell(h, 0.012, [], [], [], Callable(), Callable(), 0.0, true))
			"sandbags":
				var low := mi.position.y < 0.2
				_use(mi, Sack607.bag.call(n, 0.12 if low else 0.0975) if Sack607.ON else preload("res://scripts/level/load614/load614_mesh.gd").mesh(_key + str(low), _bag.bind(n, 0.12 if low else 0.0975)))
				if low: mi.position.y += 0.0225         # the lower row fills the gap the two rows had between them
			"rubble":
				if k.begins_with("chunk"): _swap(mi, func(h): return _broken(h, n))
				else: _swap(mi, func(h): return _bar(h, n))
			"sawhorse":
				if G873.wanted(): G873.stand(mi, k)
				if k.begins_with("stripe"): _use(mi, _stripe())
				elif k == "lamp": _use(mi, Look501._lathe("w_lamp", [0.066, -0.05, 0.07, -0.045, 0.07, 0.0, 0.062, 0.035, 0.045, 0.062, 0.02, 0.078, 0.0, 0.08], 18))
				elif k == "lamp_base": _use(mi, Look501._lathe("w_lamp_b", [0.05, -0.03, 0.07, -0.026, 0.07, 0.012, 0.076, 0.016, 0.076, 0.028, 0.066, 0.03], 18))
				else: _swap(mi, func(h): return Bags._shell(h, 0.008, [], [], [], Callable(), Callable(), 0.0, true))
			"luggage_cart":
				if k == "deck": _use(mi, _deck())
				elif k.begins_with("caster"): _use(mi, Look501._lathe("w_caster", [0.0, -0.022, 0.03, -0.022, 0.034, -0.03, 0.075, -0.033, 0.09, -0.02, 0.09, 0.02, 0.075, 0.033, 0.034, 0.03, 0.03, 0.022, 0.0, 0.022], 18), 1.0, Basis(Vector3.BACK, PI / 2))
				elif k.begins_with("fork"): _use(mi, _fork())
				elif k.begins_with("side") or k.begins_with("upright") or k == "handle": _swap(mi, func(h): return _tube(h))

# ------------------------------------------------------------------ parts in the model's own frame
static func _use(mi: MeshInstance3D, m: Mesh, k := 1.0, b := Basis.IDENTITY) -> void:
	mi.material_override = mi.get_active_material(0); mi.mesh = m; mi.basis = b.scaled(Vector3.ONE * k)

## the models' boxes are turned in their points, not in their nodes: find the box's own axes and half size, ask `make` for
## a part of that size and turn it the same way. The longest side is x, the thinnest y
static func _swap(mi: MeshInstance3D, make: Callable) -> void:
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var seen := []                                 # [normal, area]
	for t in range(0, ix.size(), 3):
		var c := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]); var ar := c.length()
		if ar < 1e-9: continue
		c /= ar; var hit := false
		for s in seen: if absf(s[0].dot(c)) > 0.9999: s[1] += ar; hit = true; break
		if not hit: seen.append([c, ar])
	seen.sort_custom(func(p, q): return p[1] > q[1])
	var ax := [seen[0][0]]
	for s in seen: if absf(s[0].dot(ax[0])) < 0.01: ax.append(s[0]); break
	if ax.size() < 2: return
	ax[1] = (ax[1] - ax[0] * ax[0].dot(ax[1])).normalized(); ax.append(ax[0].cross(ax[1]))
	var lo := [INF, INF, INF]; var hi := [-INF, -INF, -INF]
	for p in v: for i in 3: lo[i] = minf(lo[i], p.dot(ax[i])); hi[i] = maxf(hi[i], p.dot(ax[i]))
	var o := [0, 1, 2]; o.sort_custom(func(p, q): return hi[p] - lo[p] > hi[q] - lo[q])
	var x: Vector3 = ax[o[0]]; var y: Vector3 = ax[o[2]]
	if y.y < 0.0: y = -y
	var b := Basis(x, y, x.cross(y))
	var mid := Vector3.ZERO
	for i in 3: mid += ax[i] * (lo[i] + hi[i]) * 0.5
	var h := Vector3(hi[o[0]] - lo[o[0]], hi[o[2]] - lo[o[2]], hi[o[1]] - lo[o[1]]) * 0.5
	mi.material_override = mi.get_active_material(0)
	mi.transform = mi.transform * Transform3D(b, mid); mi.mesh = preload("res://scripts/level/load614/load614_mesh.gd").mesh(_key + preload("res://scripts/level/load614/load614_mesh.gd").hex([h]), make.bind(h))   # load614: kept on disk

# ------------------------------------------------------------------ shapes
static func _r(a: float, b := 0.0) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

static func _box(st: SurfaceTool, h: Vector3, at: Vector3, r := 0.006) -> void:
	st.append_from(Bags._shell(h, minf(r, h[h.min_axis_index()] * 0.8), [], [], [], Callable(), Callable(), 0.0, true), 0, Transform3D(Basis.IDENTITY, at))

static func _plank(st: SurfaceTool, h: Vector3, at: Vector3) -> void:
	var b := BoxMesh.new(); b.size = h * 2.0
	st.append_from(b, 0, Transform3D(Basis.IDENTITY, at))

## a box of boards along x on four sides, closed ends, corner posts; `t` board thickness
static func _boards(h: Vector3, n: int, t: float) -> Mesh:
	var st := Bags._st()
	_plank(st, h - Vector3(t * 0.7, t * 0.75, t * 0.75), Vector3.ZERO)
	for s in [-1.0, 1.0]:
		for i in n:
			var w := h.z / n; var z := -h.z + w * (2 * i + 1)
			_plank(st, Vector3(h.x - 0.004 - 0.012 * _r(i, s), t * 0.5, w * 0.95), Vector3(0, s * (h.y - t * 0.5), z))
			var m := maxi(2, int(roundf(n * h.y / h.z))); 
			if i < m:
				var v := h.y / m; var y := -h.y + v * (2 * i + 1)
				_plank(st, Vector3(h.x - 0.004 - 0.012 * _r(i, s + 5.0), v * 0.95, t * 0.5), Vector3(0, y, s * (h.z - t * 0.5)))
				_plank(st, Vector3(t * 0.5, v * 0.95, h.z - t), Vector3(s * (h.x - t * 0.5), y, 0))
		for z in [-1.0, 1.0]: _plank(st, Vector3(t * 0.45, h.y - 0.002, t * 1.1), Vector3(s * (h.x + t * 0.2), 0, z * (h.z - t * 1.3)))
	return st.commit()

## a strip of awning cloth that has come down: folds along it, a limp hem, both sides drawn
static func _cloth(h: Vector3, seed_: int) -> Mesh:
	var nx := 8; var nz := 18                     # x is the strip's long side
	var ph := _r(seed_) * 6.0
	var f := func(i: int, j: int) -> Vector3:
		var u := clampf(float(i) / nz, 0.0, 1.0) * 2.0 - 1.0; var v := clampf(float(j) / nx, 0.0, 1.0) * 2.0 - 1.0
		var y := 0.030 * sin(u * 5.0 + v * 1.3 + ph) + 0.014 * sin(v * 7.0 + u * 2.0 + ph * 2.0) - 0.05 * smoothstep(0.7, 1.0, u) * (0.6 + 0.4 * cos(v * 9.0))
		return Vector3(u * h.x, y, v * h.z * (1.0 - 0.03 * sin(u * 8.0 + ph)))
	var st := Bags._st()
	for s in [1.0, -1.0]:
		for i in nz:
			for j in nx:
				for e in ([[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]] if s > 0.0 else [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]):
					var a: int = i + e[0]; var b: int = j + e[1]
					var dx: Vector3 = f.call(mini(a + 1, nz), b) - f.call(maxi(a - 1, 0), b)
					var dz: Vector3 = f.call(a, mini(b + 1, nx)) - f.call(a, maxi(b - 1, 0))
					var n: Vector3 = dz.cross(dx).normalized() * s
					st.set_uv(Vector2(float(a) / nz, float(b) / nx)); st.set_normal(n); st.add_vertex(f.call(a, b) + n * 0.004)
	st.index()
	return st.commit()

## a dropped fruit, 0.18 across: dimpled at the stalk
static func _fruit() -> Mesh:
	var at := func(i: int, j: int) -> Vector3:
		var ph := TAU * i / 14; var th := PI * j / 8
		return Vector3(cos(ph) * sin(th) * 0.09, cos(th) * 0.088 - 0.02 * pow(maxf(cos(th), 0.0), 8.0), sin(ph) * sin(th) * 0.09)
	var st := Bags._st()
	st.append_from(Look501._blob(at, 14, 8), 0, Transform3D.IDENTITY)
	st.append_from(Look501._wire("w_stalk", [Vector3(0, 0.06, 0), Vector3(0.002, 0.08, 0), Vector3(0.01, 0.096, 0.004)], 0.005), 0, Transform3D.IDENTITY)
	return st.commit()

## a filled sandbag, 0.58 long: flat where it lies, full in the middle, ends pinched to a seam
static func _bag(seed_: int, hy: float) -> Mesh:
	var xs := [-0.29, -0.282, -0.268, -0.255, -0.235, -0.2, -0.15, -0.09, -0.03, 0.03, 0.09, 0.15, 0.2, 0.235, 0.255, 0.268, 0.282, 0.29]
	var at := func(x: float, i: int) -> Vector3:
		var a := TAU * i / 22; var e := absf(x) / 0.29
		var full := pow(maxf(0.0, 1.0 - pow(e / 0.93, 5.0)), 0.6) if e < 0.93 else 0.0
		var ry := lerpf(0.010, hy * (0.96 + 0.07 * sin(x * 13.0 + seed_ * 2.0)), full); var rz := lerpf(0.118 + 0.02 * (e - 0.93), 0.163, pow(full, 0.6))
		if e > 0.999: ry = 0.0004; rz *= 0.98
		var ca := cos(a); var sa := sin(a)
		var y := signf(ca) * pow(absf(ca), 0.6 if ca < 0.0 else 0.85) * ry
		var pucker := 0.006 * sin(a * 9.0 + seed_) * smoothstep(0.6, 0.9, e) * full
		return Vector3(x, y - (0.045 * hy / 0.1) * (1.0 - full) * smoothstep(0.7, 1.0, e), signf(sa) * pow(absf(sa), 0.85) * (rz + pucker))
	return Bags._skin(at, xs, 22)

## a broken lump: a box whose edges and corners are knocked in by different amounts, one normal a face
static func _broken(h: Vector3, seed_: int) -> Mesh:
	var g := [-1.0, -0.62, -0.1, 0.5, 1.0]
	var m := h[h.min_axis_index()]
	var f := func(p: Vector3) -> Vector3:
		var r1 := _r(p.x * 3.1 + p.y * 7.7 + seed_, p.z * 5.3 + seed_ * 0.37); var r2 := _r(p.z * 4.3 + seed_, p.x * 9.1 + p.y)
		var on := int(absf(p.x) > 0.99) + int(absf(p.y) > 0.99) + int(absf(p.z) > 0.99)      # 1 face, 2 edge, 3 corner
		var q := p * h
		var cut: float = [0.0, 0.05, 0.22, 0.42][on] * m * (0.35 + r1)
		q -= Vector3(signf(p.x) * float(absf(p.x) > 0.99), signf(p.y) * float(absf(p.y) > 0.99), signf(p.z) * float(absf(p.z) > 0.99)).normalized() * cut
		if on < 3: q += Vector3(r2 - 0.5, r1 - 0.5, r2 * r1 * 2.0 - 0.5) * 0.12 * m * float(on == 1)
		return q
	var st := Bags._st(); st.set_smooth_group(-1)
	for ax in 3:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for s in [-1.0, 1.0]:
			for i in 4:
				for j in 4:
					var q := []
					for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var p := Vector3.ZERO; p[ax] = s; p[u] = g[e[0]]; p[v] = g[e[1]]; q.append(f.call(p))
					for k in ([0, 2, 1, 0, 3, 2] if s > 0.0 else [0, 1, 2, 0, 2, 3]): st.add_vertex(q[k])
	st.generate_normals(); st.index()
	return st.commit()

## a reinforcing bar pulled out of the concrete, bent
static func _bar(h: Vector3, seed_: int) -> Mesh:
	var pts := []
	for i in 9:
		var u := i / 8.0 * 2.0 - 1.0
		pts.append(Vector3(u * h.x, 0.05 * (1.0 - u * u) * (1.0 if seed_ % 2 else -1.0), 0.07 * pow(absf(u), 3.0) * signf(u)))
	return Look501._wire("w_bar%d" % seed_, pts, maxf(0.014, h.y * 0.8))

static func _tube(h: Vector3) -> Mesh:
	var l := h.x; var r := h.y * 1.05
	var st := Bags._st()
	st.append_from(Look501._lathe("w_tube%.3f_%.3f" % [l, r], [0.0, -l, r * 0.7, -l, r, -l + r * 0.35, r, l - r * 0.35, r * 0.7, l, 0.0, l], 12), 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO))
	return st.commit()

## one slanted stripe on the barrier's board (0.26 high), cut off level with it: the old ones stuck out as diamonds
static func _stripe() -> Mesh:
	var st := Bags._st()
	var w := 0.085; var s := 0.085; var y := 0.124; var z := 0.0275
	for f in [1.0, -1.0]:
		var q := [Vector3(-w - s, -y, z * f), Vector3(w - s, -y, z * f), Vector3(w + s, y, z * f), Vector3(-w + s, y, z * f)]
		for k in ([0, 2, 1, 0, 3, 2] if f > 0.0 else [0, 1, 2, 0, 2, 3]): st.set_uv(Vector2(q[k].x, q[k].y)); st.set_normal(Vector3(0, 0, f)); st.add_vertex(q[k])
	st.index()
	return st.commit()

static func _deck() -> Mesh:
	var st := Bags._st()
	_box(st, Vector3(0.53, 0.018, 0.83), Vector3(0, -0.004, 0), 0.008)
	for s in [-1.0, 1.0]:
		_box(st, Vector3(0.02, 0.03, 0.85), Vector3(s * 0.53, 0, 0), 0.01)
		_box(st, Vector3(0.53, 0.03, 0.02), Vector3(0, 0, s * 0.83), 0.01)
	for i in 5: _box(st, Vector3(0.018, 0.005, 0.79), Vector3(-0.36 + i * 0.18, 0.018, 0), 0.004)     # grip ridges
	return st.commit()

static func _fork() -> Mesh:
	var st := Bags._st()
	for s in [-1.0, 1.0]: _box(st, Vector3(0.005, 0.07, 0.022), Vector3(s * 0.042, -0.045, 0), 0.004)
	_box(st, Vector3(0.047, 0.008, 0.03), Vector3(0, 0.03, 0), 0.004)
	_box(st, Vector3(0.02, 0.02, 0.02), Vector3(0, 0.045, 0), 0.006)
	return st.commit()
