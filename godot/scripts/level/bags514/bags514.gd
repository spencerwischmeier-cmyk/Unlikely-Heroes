extends RefCounted
## bags514: the luggage dropped all over the level (layout/chaos.gd) and the cases the evacuees carry (panic/crowd.gd) were
## plain rounded blocks, a capsule and a box. Same bags, places, sizes, colours and materials; only the drawn shape is
## finished: ribbed shells with corner guards, a zip round the edge, four wheels and handles; a soft holdall with straps,
## a pocket and a zip; a belted travelling case. PC tier only, `--no-bags514` turns it off. No colliders are involved.
const Look501 := preload("res://scripts/level/look501/look501.gd")
const Device := preload("res://scripts/device.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-bags514")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## chaos.gd mesh_of(): the finished mesh for a prop, made with the materials it had, or the mesh it had
static func dress(name_: String, had: ArrayMesh) -> ArrayMesh:     # load614: kept on disk between launches
	if had == null or not on() or not (name_.begins_with("suitcase_") or name_ == "duffel"): return had
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("b514 " + name_, func() -> Mesh: return _dress614(name_, had), preload("res://scripts/level/load614/load614_mesh.gd").mats(had))
static func _dress614(name_: String, had: ArrayMesh) -> ArrayMesh:
	if had == null or not on(): return had
	var parts: Array
	if name_.begins_with("suitcase_"): parts = _suitcase(name_)
	elif name_ == "duffel": parts = _duffel()
	else: return had
	var mats := {}
	for s in had.get_surface_count():
		var m := had.surface_get_material(s)
		mats[m.resource_name.trim_prefix("cx_").replace(name_ + "_shell", "shell")] = [m, s]
	var by := {}; var order := []
	for p in parts:
		if not mats.has(p[2]): return had          # not the model this was made for
		if not by.has(p[2]): by[p[2]] = _st(); order.append(p[2])
		(by[p[2]] as SurfaceTool).append_from(p[0], 0, p[1])
	var am := ArrayMesh.new()
	for k in order:
		(by[k] as SurfaceTool).commit(am); am.surface_set_material(am.get_surface_count() - 1, mats[k][0])
	if mats.has("sticker"):                         # the label stays as it was
		var st := _st(); st.append_from(had, mats.sticker[1], Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0)))
		st.commit(am); am.surface_set_material(am.get_surface_count() - 1, mats.sticker[0])
	return _fit(am, had.get_aabb())

## the evacuees' case: [box mesh, belts and fittings mesh]
static func carried(box: Mesh, band: Mesh) -> Array:
	if not on(): return [box, band]
	if not _made.has("case"):
		var h := Vector3(0.31, 0.21, 0.13)
		var belts := _st()
		var belt := func(p: Vector3) -> bool: return absf(absf(p.x) - 0.17) < 0.0251
		var cap := func(p: Vector3) -> bool: return absf(p.x) > h.x - 0.0601 and absf(p.y) > h.y - 0.0601
		var cx := [-0.195, -0.145, 0.145, 0.195]
		belts.append_from(_shell(h, 0.035, cx, [], [], Callable(), belt, 0.006), 0, Transform3D.IDENTITY)
		belts.append_from(_shell(h, 0.035, [-0.25, 0.25], [-0.15, 0.15], [], Callable(), cap, 0.005), 0, Transform3D.IDENTITY)
		belts.append_from(Look501._wire("b_case_grip", _arc(0.075, 0.05, h.y - 0.004), 0.013), 0, Transform3D.IDENTITY)
		var lid := func(p: Vector3) -> float: return -0.006 * _groove(p.z, 0.02, 0.006)
		_made["case"] = [_shell(h, 0.035, [], [], [0.01, 0.017, 0.023, 0.03], lid), belts.commit()]
	return _made["case"]

# ------------------------------------------------------------------ the bags
static func _suitcase(key: String) -> Array:
	if _made.has(key): return _made[key]
	var h := Vector3(0.268, 0.368, 0.125); var c := Transform3D(Basis.IDENTITY, Vector3(0, 0.445, 0))
	var ribs := [-0.17, -0.102, -0.034, 0.034, 0.102, 0.17]
	var xs := []; for g in ribs: xs.append_array([g - 0.013, g - 0.006, g + 0.006, g + 0.013])
	var sunk := func(p: Vector3) -> float:
		var d := 0.0
		if absf(p.z) > h.z - 0.03:
			for g in ribs: d = maxf(d, _groove(p.x, g, 0.0061))
			d *= 1.0 - smoothstep(0.275, 0.295, absf(p.y))
		return -0.009 * d
	var seam := func(p: Vector3) -> bool: return absf(p.z) < 0.0071
	var cap := func(p: Vector3) -> bool: return absf(p.x) > h.x - 0.0701 and absf(p.y) > h.y - 0.0701
	var out := [[_shell(h, 0.05, xs, [-0.295, -0.275, 0.275, 0.295], [], sunk), c, "shell"],
		[_shell(h, 0.05, [], [], [-0.007, 0.007], Callable(), seam, 0.004), c, "dark"],
		[_shell(h, 0.05, [-0.198, 0.198], [-0.298, 0.298], [], Callable(), cap, 0.004), c, "dark"],
		[_shell(Vector3(0.15, 0.02, 0.022), 0.017, [], [], [], Callable(), Callable(), 0.0, true), _at(Vector3(0, 1.058, -0.078)), "dark"],
		[_shell(Vector3(0.15, 0.008, 0.026), 0.007, [], [], [], Callable(), Callable(), 0.0, true), _at(Vector3(0, 0.815, -0.078)), "dark"],
		[Look501._wire("b_top_grip", _arc(0.07, 0.03, 0.81), 0.011), _at(Vector3(0, 0, 0.03)), "dark"],
		[Look501._wire("b_side_grip", _arc(0.08, 0.032, 0.262), 0.011), Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0, 0.47, 0.03)), "dark"]]
	var tube := Look501._lathe("b_rod", [0.0095, -0.125, 0.0095, 0.125], 10)
	var tyre := Look501._lathe("b_tyre", [0.0, -0.014, 0.03, -0.016, 0.039, -0.009, 0.039, 0.009, 0.03, 0.016, 0.0, 0.014], 12)
	var foot := _shell(Vector3(0.022, 0.016, 0.026), 0.008, [], [], [], Callable(), Callable(), 0.0, true)
	for sx in [-1.0, 1.0]:
		out.append([tube, _at(Vector3(sx * 0.12, 0.93, -0.078)), "steel"])
		for z in [-0.078, 0.078]:
			out.append([tyre, _at(Vector3(sx * 0.19, 0.041, z), Vector3(0, 0, PI / 2)), "dark"])
			out.append([foot, _at(Vector3(sx * 0.19, 0.08, z)), "dark"])
	_made[key] = out
	return out

static func _duffel() -> Array:
	if _made.has("duffel"): return _made.duffel
	var xs := [-0.49, -0.483, -0.465, -0.44, -0.425, -0.405, -0.36, -0.3, -0.225, -0.2, -0.175, -0.14, -0.115, -0.06, 0.0,
		0.06, 0.115, 0.14, 0.175, 0.2, 0.225, 0.3, 0.36, 0.405, 0.425, 0.44, 0.465, 0.483, 0.49]
	var n := 32
	# i runs round the bag from the zip on top; the bottom sits flat and wide, the top sags between the straps
	var at := func(x: float, i: int) -> Vector3:
		var a := TAU * i / n
		var ca := cos(a); var sa := sin(a)
		var e := absf(x) / 0.49
		var end := pow(maxf(0.0, 1.0 - pow(e, 14.0)), 0.5) if e < 0.9999 else 0.0
		var tight := 0.05 * exp(-pow((absf(x) - 0.2) / 0.035, 2.0))                                    # the straps pull it in
		var wr := 0.012 * sin(x * 47.0 + sa * 3.0) * maxf(ca, 0.0) + 0.007 * sin(x * 83.0 - a * 2.0)      # creases, most on top
		var r := (1.0 - tight + wr) * lerpf(0.0, 1.0, end)
		var y := signf(ca) * pow(absf(ca), 0.72) * 0.187; var z := signf(sa) * pow(absf(sa), 0.8) * 0.212
		if ca > 0.0: y *= 1.0 - 0.09 * cos(x * PI / 0.98) * ca
		var p := Vector3(x, 0.22 + y * r, z * r)
		if absf(x) < 0.1401 and absf(ca) < 0.6: p.z += signf(sa) * 0.014 * (1.0 - smoothstep(0.112, 0.14, absf(x))) * (1.0 - smoothstep(0.42, 0.6, absf(ca)))   # a pocket each side
		return p
	var strap := func(x: float, _i: int) -> bool: return absf(absf(x) - 0.2) < 0.0251
	var pipe := func(x: float, _i: int) -> bool: return absf(absf(x) - 0.4325) < 0.0076
	var zip := func(x: float, i: int) -> bool: return absf(x) < 0.4051 and (i == 0 or i == n - 1)
	var out := [[_skin(at, xs, n), _at(), "duffel"], [_skin(at, xs, n, strap, 0.006), _at(), "dark"], [_skin(at, xs, n, pipe, 0.007), _at(), "dark"],
		[_skin(at, xs, n, zip, 0.004), _at(), "dark"]]
	for s in [-1.0, 1.0]:                             # two carrying straps that meet over the zip
		var pts := []
		for k in 15:
			var u := k / 14.0; var a := PI * u
			var up := pow(sin(a), 0.7)
			pts.append(Vector3(-cos(a) * lerpf(0.2, 0.15, up), lerpf(0.33, 0.585, up), s * lerpf(0.135, 0.016, up)))
		out.append([Look501._wire("b_strap%d" % s, pts, 0.0135), _at(), "dark"])
	out.append([Look501._lathe("b_wrap", [0.026, -0.055, 0.031, -0.05, 0.031, 0.05, 0.026, 0.055], 12), _at(Vector3(0, 0.583, 0), Vector3(0, 0, PI / 2)), "dark"])
	_made["duffel"] = out
	return out

# ------------------------------------------------------------------ shape makers
static func _st() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _at(p := Vector3.ZERO, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), p)

## 1 in the middle of a groove at `at`, 0 from about twice its half width `w` on
static func _groove(v: float, at: float, w: float) -> float:
	return 1.0 - smoothstep(w, w * 2.1, absf(v - at))

## a grip: up from (-w, y) over y + h to (w, y)
static func _arc(w: float, h: float, y: float) -> Array:
	return [Vector3(-w, y, 0), Vector3(-w, y + h * 0.55, 0), Vector3(-w * 0.86, y + h * 0.9, 0), Vector3(-w * 0.6, y + h, 0), Vector3(0, y + h * 1.04, 0),
		Vector3(w * 0.6, y + h, 0), Vector3(w * 0.86, y + h * 0.9, 0), Vector3(w, y + h * 0.55, 0), Vector3(w, y, 0)]

## a box of half size `h` with edges rounded by `r`. xs / ys / zs: extra grid lines; push(p): how far a point moves along
## its normal; keep(p): only the faces whose middle passes (bands, corner guards), lifted by `grow`; small: one step round an edge, not three
static func _shell(h: Vector3, r: float, xs := [], ys := [], zs := [], push := Callable(), keep := Callable(), grow := 0.0, small := false) -> ArrayMesh:
	var g := [_lines(h.x, r, xs, small), _lines(h.y, r, ys, small), _lines(h.z, r, zs, small)]
	var inner := h - Vector3.ONE * r
	var pt := func(q: Vector3) -> Array:
		var c := q.clamp(-inner, inner); var n := (q - c).normalized()
		var p := c + n * r
		return [p + n * (grow + (float(push.call(p)) if push.is_valid() else 0.0)), n]
	var st := _st()
	for ax in 3:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for s in [-1.0, 1.0]:
			for i in g[u].size() - 1:
				for j in g[v].size() - 1:
					var q := []
					for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var p := Vector3.ZERO; p[ax] = h[ax] * s; p[u] = g[u][e[0]]; p[v] = g[v][e[1]]; q.append(p)
					if keep.is_valid() and not keep.call((q[0] + q[2]) * 0.5): continue
					for k in ([0, 2, 1, 0, 3, 2] if s > 0.0 else [0, 1, 2, 0, 2, 3]):
						var o: Array = pt.call(q[k])
						st.set_uv(Vector2(q[k][u], q[k][v])); st.set_smooth_group(0); st.set_normal(o[1]); st.add_vertex(o[0])
	if push.is_valid(): st.generate_normals()
	st.index()
	return st.commit()

static func _lines(h: float, r: float, extra: Array, small := false) -> Array:
	var o := [-h, -h + r, h - r, h] if small else [-h, -h + r * 0.28, -h + r * 0.62, -h + r, h - r, h - r * 0.62, h - r * 0.28, h]
	for e in extra: if not o.any(func(v): return absf(v - e) < 0.001): o.append(e)
	o.sort()
	return o

## a skin over rings: at(x, i), i round the ring of `n` points, one ring for each of `xs`; keep(x, i) and grow as above
static func _skin(at: Callable, xs: Array, n: int, keep := Callable(), grow := 0.0) -> ArrayMesh:
	var nrm := func(a: int, i: int) -> Vector3:
		if a == 0: return Vector3.LEFT
		if a == xs.size() - 1: return Vector3.RIGHT
		var d1: Vector3 = at.call(xs[a + 1], i) - at.call(xs[a - 1], i)
		var d2: Vector3 = at.call(xs[a], posmod(i + 1, n)) - at.call(xs[a], posmod(i - 1, n))
		return d2.cross(d1).normalized()
	var st := _st()
	for a in xs.size() - 1:
		for i in n:
			if keep.is_valid() and not keep.call((xs[a] + xs[a + 1]) * 0.5, i): continue
			for e in [[a, i], [a + 1, i], [a + 1, i + 1], [a, i], [a + 1, i + 1], [a, i + 1]]:
				var m: Vector3 = nrm.call(e[0], e[1] % n)
				st.set_uv(Vector2(xs[e[0]], float(e[1]) / n)); st.set_normal(m); st.add_vertex(at.call(xs[e[0]], e[1] % n) + m * grow)
	st.index()
	return st.commit()

## the same outside size as the prop it stands in for, so it rests on the ground and is found and hidden as before
static func _fit(am: ArrayMesh, to: AABB) -> ArrayMesh:
	var ab := am.get_aabb(); var k := to.size / ab.size
	var out := ArrayMesh.new()
	for s in am.get_surface_count():
		var st := _st(); st.append_from(am, s, Transform3D(Basis.from_scale(k), to.position - ab.position * k))
		st.commit(out); out.surface_set_material(s, am.surface_get_material(s))
	return out
