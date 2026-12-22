extends RefCounted
## find526 (`--no-find526` = off, PC only): the props the small finds hang on, seen up close. terrace_polish, plaza_polish and
## junk_opening put them together from plain boxes, 8- to 20-sided cylinders and balls; Vesk stands on them or hits them, so they
## fill the screen. dress() swaps the drawn shapes once they are built:
##   Market     Auntie Cog's steamer (hooped bamboo baskets, a woven lid, dumplings once the lid is off), the pepper sack (gathered
##              folds, rolled neck, twine, a torn ribbon)
##   Gardens    the clipped hedge (leaves like the hedges round it, bot and duck), the koi feeder
##   Plaza      the tip tin, the barrel organ's case and hat; Pier A: the fish scale
##   Junkyard   Lucky Clank's cabinet, globe collar and capsules
## The same nodes keep moving, hiding and being hit as before: only `mesh` and `material_override` change, and sizes stay the same
## to a few centimetres. Shapes come from life513's builder; vertex colour carries the shading over the old textures.
const Device := preload("res://scripts/device.gd")
const B := preload("res://scripts/level/life513/life513.gd")
const Look := preload("res://scripts/level/gardens/gardens_look.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-find526")
static var _mats := {}

static func on() -> bool:
	return ON and not Device.lite()

static func dress(L) -> void:
	var t0 := Time.get_ticks_msec()
	_mats.clear()
	var t: Node = L.get_node_or_null("TerracePolish"); var p: Node = L.get_node_or_null("PlazaPolish"); var j: Node = L.get_node_or_null("JunkOpening")
	if t:
		for n in t.get_children():
			if n is StaticBody3D and "lid_flying" in n: _steamer(n)
			elif n is StaticBody3D and "duck" in n: _topiary(n)
		if t._sack: _pepper_sack(t._sack.get_node("Body"))
		if t._pedal: _feeder(t._pedal.get_parent(), t._pedal)
	if p:
		if p._tin: _put(p._tin, _tin())
		if p._scale_post: _scale(p._scale_post)
		for n in p.get_children():
			if n is StaticBody3D and "crank" in n: _organ(n)
	if j:
		for n in j.get_children():
			if n is StaticBody3D and "balls" in n: _clank(n)
	print("[find526] %d materials, built in %d ms" % [_mats.size(), Time.get_ticks_msec() - t0])
	_mats.clear()

# ---------------------------------------------------------------- building
static func _begin() -> void:
	B._v = PackedVector3Array(); B._n = PackedVector3Array(); B._c = PackedColorArray()

static func _end(uv2 := PackedVector2Array(), uv := PackedVector2Array()) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = B._v; a[Mesh.ARRAY_NORMAL] = B._n; a[Mesh.ARRAY_COLOR] = B._c
	if uv.size(): a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_begin()
	return m

static func _at(p: Vector3, b := Basis.IDENTITY) -> Transform3D: return Transform3D(b, p)
static func _g(k: float) -> Color: return Color(k, k, k)

## the old material, tinted by vertex colour
static func _vc(m: Material) -> Material:
	if not (m is StandardMaterial3D): return m
	if not _mats.has(m):
		var d: StandardMaterial3D = m.duplicate(); d.vertex_color_use_as_albedo = true; d.vertex_color_is_srgb = true; _mats[m] = d       # sRGB: Forward+ would read plain numbers as linear light and wash the shading out
	return _mats[m]

static func _put(mi: MeshInstance3D, m: Mesh) -> void:
	mi.mesh = m; mi.material_override = _vc(mi.material_override)

static func _meshes(n: Node) -> Array:
	return n.get_children().filter(func(c): return c is MeshInstance3D)

## the same box, cylinder or ball with bevels and round sides
static func _fine(mi: MeshInstance3D) -> void:
	var m := mi.mesh
	_begin()
	if m is BoxMesh: B._box(m.size, Transform3D.IDENTITY, Color.WHITE)
	elif m is CylinderMesh: _tube(m.bottom_radius, m.top_radius, m.height)
	elif m is SphereMesh: B._ball(Vector3(m.radius, m.height * 0.5, m.radius), Transform3D.IDENTITY, Color.WHITE)
	else: return
	_put(mi, _end())

static func _tube(r0: float, r1: float, h: float, xf := Transform3D.IDENTITY, col := Color.WHITE, seg := 32) -> void:
	var y := h * 0.5; var b := minf(minf(maxf(r0, r1) * 0.25, h * 0.3), 0.014); var s := (r0 - r1) / h
	B._lathe([[0.0, -y, 0.0, -1.0, col.darkened(0.16)], [maxf(r0 - b, 0.0), -y, 0.0, -1.0, col.darkened(0.16)], [r0, -y + b, 1.0, s, col.darkened(0.12)], [r1, y - b, 1.0, s, col],
		[maxf(r1 - b, 0.0), y, 0.0, 1.0, col], [0.0, y, 0.0, 1.0, col]], xf, seg)

## a hoop round the axis: a rounded band `w` high standing out from radius `r`
static func _hoop(r: float, y: float, w: float, out: float, col: Color, xf := Transform3D.IDENTITY, seg := 40) -> void:
	var prof := []
	for k in 7:
		var a := -PI * 0.5 + PI * k / 6.0
		prof.append([r + cos(a) * out, y + sin(a) * w * 0.5, maxf(cos(a), 0.0), sin(a), col])
	B._lathe(prof, xf, seg)

## a skin over a grid: `f.call(u, v)` gives the point (u goes round, 0..1; v goes up, 0..1), `c.call(u, v)` its colour
static func _skin(f: Callable, c: Callable, nu: int, nv: int, xf := Transform3D.IDENTITY) -> void:
	var w := nu + 1; var pts := PackedVector3Array(); var nor := PackedVector3Array(); var col := PackedColorArray()
	pts.resize(w * (nv + 1)); nor.resize(pts.size()); col.resize(pts.size())
	for j in nv + 1:
		for i in w:
			pts[j * w + i] = xf * (f.call(float(i) / nu, float(j) / nv) as Vector3); col[j * w + i] = c.call(float(i) / nu, float(j) / nv)
	for j in nv + 1:
		var j0 := maxi(j - 1, 0) * w; var j1 := mini(j + 1, nv) * w
		for i in w:                               # the skin closes on itself round u
			var n := (pts[j1 + i] - pts[j0 + i]).cross(pts[j * w + (i + 1 if i < nu else 1)] - pts[j * w + (i - 1 if i > 0 else nu - 1)])
			nor[j * w + i] = n.normalized() if n.length_squared() > 1e-16 else (xf.basis * Vector3.UP).normalized()
	for j in nv:
		for i in nu:
			var a := j * w + i
			for k in [a, a + w + 1, a + w, a, a + 1, a + w + 1]:
				B._v.append(pts[k]); B._n.append(nor[k]); B._c.append(col[k])

## a small raised lozenge or petal: a flat-topped stud `h` high with `seg` sides, for things seen by the dozen
static func _stud(r: Vector2, h: float, xf: Transform3D, col: Color, seg := 6) -> void:
	var up := (xf.basis * Vector3.UP).normalized(); var top := xf * Vector3(0, h, 0)
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var d0 := xf.basis * Vector3(cos(a0) * r.x, 0, sin(a0) * r.y); var d1 := xf.basis * Vector3(cos(a1) * r.x, 0, sin(a1) * r.y)
		var p0 := xf.origin + d0; var p1 := xf.origin + d1; var q0 := top + d0 * 0.7; var q1 := top + d1 * 0.7
		var n0 := (d0.normalized() + up).normalized(); var n1 := (d1.normalized() + up).normalized()
		for t in [[top, up], [q0, up], [q1, up], [q0, n0], [p0, n0], [p1, n1], [q0, n0], [p1, n1], [q1, n1]]:
			B._v.append(t[0]); B._n.append(t[1]); B._c.append(col)

# ---------------------------------------------------------------- the dumpling steamer
static func _steamer(s: Node) -> void:
	var ms := _meshes(s)                     # bowl, embers, three legs
	if ms.size() != 5: return
	_begin()
	var pr := [[0.0, -0.17, 0.0, -1.0, _g(0.8)]]
	for k in 9:
		var a := PI * 0.5 * k / 8.0
		pr.append([0.16 + sin(a) * 0.24, -0.17 + (1.0 - cos(a)) * 0.3, sin(a), -cos(a) * 0.8, _g(0.85)])
	pr.append_array([[0.44, 0.13, 0.7, -0.5, _g(1.0)], [0.45, 0.145, 1.0, 0.0, _g(1.2)], [0.44, 0.16, 0.5, 0.9, _g(1.2)], [0.40, 0.155, 0.0, 1.0, _g(1.0)], [0.385, 0.12, -1.0, 0.2, _g(0.6)]])
	B._lathe(pr, Transform3D.IDENTITY, 36)
	for sx in [-1.0, 1.0]:                   # a ring handle on each side
		for i in 10:
			var a := TAU * i / 10.0
			B._ball(Vector3(0.014, 0.024, 0.014), _at(Vector3(sx * (0.445 + 0.008), 0.03 + cos(a) * 0.05, sin(a) * 0.05), Basis(Vector3.RIGHT, a + PI * 0.5)), _g(1.3))
	_put(ms[0], _end())
	for i in [2, 3, 4]:
		_begin(); _tube(0.026, 0.04, 0.42); _tube(0.06, 0.045, 0.03, _at(Vector3(0, -0.195, 0)))
		_put(ms[i], _end())
	var st := _meshes(s.stack)               # basket, hoop, three times over
	if st.size() != 6: return
	for i in 3:
		_begin(); _basket(i == 2); _put(st[i * 2], _end())
		_begin()
		for y in [0.0, 0.162]: _hoop(0.375, y, 0.042, 0.016, _g(1.0))        # the hoops of two baskets meet, so no sky shows between them
		for k in 2:                              # where each hoop's ends overlap, stitched down
			for q in 3: B._box(Vector3(0.012, 0.05, 0.012), _at(Vector3(sin(0.5 + i * 1.9 + q * 0.07) * 0.392, k * 0.162, cos(0.5 + i * 1.9 + q * 0.07) * 0.392), Basis(Vector3.UP, 0.5 + i * 1.9 + q * 0.07)), _g(0.7))
		_put(st[i * 2 + 1], _end())
	var dm := MeshInstance3D.new(); dm.name = "Dumplings"; dm.mesh = _dumplings(); dm.position = st[4].position      # under the lid until it flies
	dm.material_override = _vc(preload("res://scripts/mats.gd").std(Color(0.96, 0.9, 0.78), 0.0, 0.6)); s.stack.add_child(dm)
	var ld := _meshes(s.lid)
	if ld.size() != 2: return
	_begin(); _woven_lid(); _put(ld[0], _end())
	_begin()
	for i in 14:
		var a := PI * i / 13.0
		B._ball(Vector3.ONE * 0.016, _at(Vector3(cos(a) * 0.055, sin(a) * 0.05 - 0.03, 0)), _g(1.0))
	_put(ld[1], _end())

## a bent-bamboo wall, open at the top with a slatted floor; the top basket shows its dumplings once the lid is off
static func _basket(top: bool) -> void:
	var f := func(u: float, v: float) -> Vector3:
		var a := u * TAU; var r := 0.372 + 0.0035 * sin(a * 44.0)
		return Vector3(cos(a) * r, -0.09 + v * 0.18, sin(a) * r)
	var c := func(u: float, _v: float) -> Color: return _g(0.92 + 0.14 * sin(u * TAU * 11.0 + 1.0) * sin(u * TAU * 7.0))
	_skin(f, c, 176, 1)
	B._lathe([[0.372, 0.09, 0.0, 1.0, _g(1.1)], [0.35, 0.09, 0.0, 1.0, _g(1.1)]], Transform3D.IDENTITY, 36)
	if not top: return
	B._lathe([[0.35, 0.09, -1.0, 0.0, _g(0.8)], [0.35, 0.02, -1.0, 0.0, _g(0.5)]], Transform3D.IDENTITY, 36)
	B._lathe([[0.35, 0.02, 0.0, 1.0, _g(0.45)], [0.0, 0.02, 0.0, 1.0, _g(0.45)]], Transform3D.IDENTITY, 36)
	for i in 9:
		var x := (i - 4) * 0.075
		B._box(Vector3(0.05, 0.012, 2.0 * sqrt(maxf(0.0, 0.1156 - x * x))), _at(Vector3(x, 0.024, 0)), _g(0.8))

static func _dumplings() -> ArrayMesh:
	_begin()
	for i in 5:
		var a := TAU * i / 5.0 + 0.3; var p := Vector3(cos(a), 0, sin(a)) * 0.2 + Vector3(0, 0.03, 0)
		var df := func(u: float, v: float) -> Vector3:                       # a pleated round dumpling pinched to a point
			var r := 0.082 * sin(minf(v * 1.15 + 0.12, 1.0) * PI * 0.94 + 0.12) * (1.0 + 0.07 * sin(u * TAU * 12.0) * v)
			return Vector3(cos(u * TAU) * maxf(r, 0.004), v * 0.085, sin(u * TAU) * maxf(r, 0.004))
		_skin(df, func(_u, v): return _g(1.0 - 0.25 * (1.0 - v)), 36, 8, _at(p))
	return _end()

static func _woven_lid() -> void:
	var f := func(u: float, v: float) -> Vector3:
		var a := u * TAU; var r := lerpf(0.385, 0.0, v); var y := -0.05 + 0.115 * sin(minf(v * 1.6, 1.0) * PI * 0.5)
		var w := sin(a * 24.0) * signf(sin(v * PI * 14.0)) * 0.004 * clampf(r * 6.0, 0.0, 1.0)       # over and under
		return Vector3(cos(a) * r, y + w, sin(a) * r)
	var c := func(u: float, v: float) -> Color:
		return _g(0.94 + 0.16 * signf(sin(u * TAU * 24.0)) * signf(sin(v * PI * 14.0))).lerp(_g(1.0), smoothstep(0.75, 1.0, v))
	_skin(f, c, 96, 28)
	_hoop(0.375, -0.05, 0.07, 0.018, _g(0.75))

# ---------------------------------------------------------------- the pepper sack
static func _pepper_sack(body: Node) -> void:
	var ms := _meshes(body)                  # sack, bulge, neck, twine, pepper, ribbon
	if ms.size() != 6: return
	_begin()
	# radius by height, gathered in under the twine, folds fading out towards the belly
	var keys := [[0.0, 0.70], [0.04, 0.755], [0.16, 0.795], [0.30, 0.80], [0.46, 0.765], [0.62, 0.70], [0.72, 0.635], [0.76, 0.615], [0.80, 0.63], [0.88, 0.655]]
	var rad := func(y: float) -> float:
		for k in keys.size() - 1:
			if y <= keys[k + 1][0]:
				var t: float = (y - keys[k][0]) / (keys[k + 1][0] - keys[k][0])
				var p0: float = keys[maxi(k - 1, 0)][1]; var p3: float = keys[mini(k + 2, keys.size() - 1)][1]
				return cubic_interpolate(keys[k][1], keys[k + 1][1], p0, p3, t)
		return keys[-1][1]
	var fold := func(a: float, y: float) -> float:
		var near := exp(-pow((y - 0.76) / 0.2, 2.0))
		return near * (0.024 * sin(a * 17.0 + sin(a * 3.0) * 1.3) + 0.012 * sin(a * 29.0 + 2.0)) + 0.018 * sin(a * 3.0 + 0.7) * sin(y * 4.0) + 0.01 * sin(a * 5.0 - y * 9.0) * (1.0 - near)
	var f := func(u: float, v: float) -> Vector3:
		var y := v * 0.88; var a := u * TAU; var r: float = rad.call(y) + fold.call(a, y)
		return Vector3(cos(a) * r, y - 0.42, sin(a) * r)
	var c := func(u: float, v: float) -> Color:
		var y := v * 0.88; return _g(1.0 - 0.28 * smoothstep(0.14, 0.0, y) - 0.2 * exp(-pow((y - 0.75) / 0.05, 2.0)) + 6.0 * fold.call(u * TAU, y) * exp(-pow((y - 0.76) / 0.2, 2.0)))
	_skin(f, c, 116, 24)
	_put(ms[0], _end())
	ms[1].visible = false
	_begin()                                 # the neck rolled down on itself: a fat, uneven roll
	var rf := func(u: float, v: float) -> Vector3:
		var a := u * TAU; var b := v * TAU
		var t := 0.075 + 0.010 * sin(a * 9.0 + 1.0) + 0.006 * sin(a * 17.0)
		var r := 0.632 + 0.008 * sin(a * 17.0) + cos(b) * t; var y := 0.02 + sin(b) * t * 1.15 + 0.012 * sin(a * 2.0)
		return Vector3(cos(a) * r, y, sin(a) * r)
	_skin(rf, func(u, v): return _g(0.86 + 0.18 * sin(v * TAU) + 0.05 * sin(u * TAU * 17.0)), 90, 10)
	_put(ms[2], _end())
	_begin()                                 # two turns of twine and a knot
	for w in 2:
		var tf := func(u: float, v: float) -> Vector3:
			var a := u * TAU; var b := v * TAU; var y := (w - 0.5) * 0.034 + 0.005 * sin(a * 2.0 + w)
			var r: float = 0.622 + 0.5 * fold.call(a, 0.76) + cos(b) * 0.018
			return Vector3(cos(a) * r, y + sin(b) * 0.018, sin(a) * r)
		_skin(tf, func(u, v): return _g(1.0 + 0.3 * sin(u * TAU * 90.0 + v * TAU)), 130, 6)
	B._ball(Vector3(0.05, 0.04, 0.035), _at(Vector3(0.13, 0, 0.63)), _g(1.0))
	for s in [-1.0, 1.0]: B._cyl(0.012, 0.16, _at(Vector3(0.13 + s * 0.035, -0.09, 0.655), Basis(Vector3.BACK, s * 0.35)), _g(0.95))
	_put(ms[3], _end())
	_begin()                                 # the heap of pepper: a lumpy mound with corns on it
	var rng := RandomNumberGenerator.new(); rng.seed = 526
	var pf := func(u: float, v: float) -> Vector3:
		var a := u * TAU; var r := (1.0 - v) * 0.57; var h := 0.15 * (1.0 - pow(1.0 - v, 2.2)) + 0.012 * sin(a * 4.0 + r * 9.0) * sin(r * 14.0)
		return Vector3(cos(a) * r, h, sin(a) * r)
	_skin(pf, func(u, v): return _g(0.5 + 0.2 * sin(u * 71.0 + v * 33.0) * sin(v * 47.0)), 48, 14)
	for i in 150:
		var u := rng.randf(); var v := 1.0 - sqrt(rng.randf()) * 0.96
		var cr := rng.randf_range(0.012, 0.019)
		_stud(Vector2(cr, cr), cr * 1.3, _at(pf.call(u, v)), Color(1.0, 0.92, 0.84) * rng.randf_range(0.45, 1.0))
	ms[4].scale = Vector3.ONE; ms[4].position.y = 0.97; _put(ms[4], _end())
	_begin()                                 # the ribbon lies on the sack and ends in a swallowtail
	var k := 10; var mi: MeshInstance3D = ms[5]; mi.transform = Transform3D.IDENTITY
	for s in 2:
		var x0 := 0.0 if s else -0.1; var x1 := 0.1 if s else 0.0
		for i in k:
			var q := []
			for e in [[x0, i], [x1, i], [x1, i + 1], [x0, i + 1]]:
				var t := float(e[1]) / k; var x: float = e[0]; var y := 0.75 - 0.3 * t * (1.0 if absf(x) > 0.01 else 0.82)
				var a := atan2(1.0, x / 0.68); var r: float = rad.call(y) + fold.call(a, y) + 0.016 + 0.008 * sin(t * 7.0 + x * 12.0)
				q.append(Vector3(cos(a) * r, y, sin(a) * r))
			var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
			if n.z < 0.0: n = -n
			var sh := _g(1.0 - 0.18 * sin(float(i) / k * 7.0))
			B._quad(Transform3D.IDENTITY, [q[3], q[2], q[1], q[0]], [n, n, n, n], [sh, sh, sh, sh])
			B._quad(Transform3D.IDENTITY, [q[0], q[1], q[2], q[3]], [-n, -n, -n, -n], [sh, sh, sh, sh])
	_put(mi, _end())

# ---------------------------------------------------------------- the clipped hedge
## leaves over an ellipsoid of half-size `r`, close-clipped; one mesh in the garden's own leaf shader (vertex colour = the leaf tint)
static func _leaves(r: Vector3, col: Color, size: float, seed_i: int, skip := Vector2.ZERO) -> ArrayMesh:
	_begin()
	var uv := PackedVector2Array(); var uv2 := PackedVector2Array()
	var rng := RandomNumberGenerator.new(); rng.seed = seed_i
	var area := 4.0 * PI * pow((pow(r.x * r.y, 1.6) + pow(r.x * r.z, 1.6) + pow(r.y * r.z, 1.6)) / 3.0, 1.0 / 1.6)
	var n := clampi(int(area / (size * size) * 4.6), 24, 1700); var golden := PI * (3.0 - sqrt(5.0))
	for i in n:
		var y := 1.0 - (i + 0.5) / n * 2.0; var rr := sqrt(maxf(0.0, 1.0 - y * y)); var a := golden * i
		var d := Vector3(cos(a) * rr, y, sin(a) * rr)
		if skip != Vector2.ZERO and absf(d.y * r.y - skip.x) < skip.y: continue
		var nrm := (d / r).normalized()
		var deep := i % 5 == 0
		var p := d * r * (rng.randf_range(0.84, 0.92) if deep else rng.randf_range(0.93, 0.99))
		var lean := (nrm + Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.35, 0.55), rng.randf_range(-0.55, 0.55))).normalized()
		var t := (Vector3.UP if absf(lean.y) < 0.9 else Vector3.RIGHT).cross(lean).normalized().rotated(lean, rng.randf() * TAU)
		var b := lean.cross(t)
		var s := size * rng.randf_range(0.8, 1.2); var q := p - b * s * 0.5
		var cs := [q - t * s * 0.5, q + t * s * 0.5, q + t * s * 0.5 + b * s, q - t * s * 0.5 + b * s]
		var us := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		var i2 := Vector2(0.55 if deep else rng.randf_range(0.8, 1.0), rng.randf())
		for k in [0, 1, 2, 0, 2, 3]:
			B._v.append(cs[k]); B._n.append((nrm * 0.8 + lean * 0.2).normalized()); B._c.append(col); uv.append(us[k]); uv2.append(i2)
	return _end(uv2, uv)

static func _hedge(mi: MeshInstance3D, col: Color, size: float, i: int, leaf: Material, core: Material, skip := Vector2.ZERO) -> void:
	var r := mi.scale * 0.5
	_begin(); B._ball(r * 0.86, Transform3D.IDENTITY, Color.WHITE)
	mi.scale = Vector3.ONE; mi.mesh = _end(); mi.material_override = core
	var lv := MeshInstance3D.new(); lv.name = "Leaves"; lv.mesh = _leaves(r, col, size, 5260 + i, skip); lv.material_override = leaf
	lv.visibility_range_end = mi.visibility_range_end; lv.visibility_range_end_margin = mi.visibility_range_end_margin; lv.visibility_range_fade_mode = mi.visibility_range_fade_mode
	mi.add_child(lv)

static func _topiary(s: Node) -> void:
	var pot: MeshInstance3D = _meshes(s)[0]; var ro := _meshes(s.roller); var du := _meshes(s.duck)
	if ro.size() != 7 or du.size() != 6: return
	var leaf: ShaderMaterial = Look.leaf_mat().duplicate()
	leaf.set_shader_parameter("sway", 0.006); leaf.set_shader_parameter("flutter", 0.006)       # clipped hard: it hardly moves
	var core := StandardMaterial3D.new(); core.albedo_color = Color(0.09, 0.22, 0.07); core.roughness = 1.0
	var g1 := Color(0.2, 0.46, 0.16); var g2 := Color(0.27, 0.56, 0.18)
	_begin()                                 # the clay pot, with a lip and soil in it
	var clay := _g(1.0); var soil := Color(0.28, 0.3, 0.32)
	B._lathe([[0.0, -0.2, 0.0, -1.0, clay], [0.55, -0.2, 0.0, -1.0, clay], [0.575, -0.18, 1.0, -0.3, _g(0.75)], [0.69, 0.07, 1.0, -0.4, clay], [0.69, 0.07, 0.3, -1.0, _g(0.7)], [0.735, 0.08, 0.6, -0.8, _g(0.9)],
		[0.75, 0.1, 1.0, 0.0, clay], [0.75, 0.18, 1.0, 0.0, clay], [0.735, 0.2, 0.4, 0.9, _g(1.1)], [0.68, 0.2, -0.3, 0.9, _g(1.1)], [0.66, 0.15, -1.0, 0.2, _g(0.7)]], Transform3D.IDENTITY, 44)
	B._lathe([[0.66, 0.15, 0.0, 1.0, soil], [0.0, 0.17, 0.0, 1.0, soil]], Transform3D.IDENTITY, 44)
	pot.scale = Vector3.ONE; _put(pot, _end())
	_hedge(ro[0], g1, 0.15, 0, leaf, core, Vector2(0.0, 0.045))
	_hedge(ro[1], g2, 0.12, 1, leaf, core); _hedge(ro[2], g2, 0.12, 2, leaf, core); _hedge(ro[3], g2, 0.1, 3, leaf, core)
	_geranium(ro[4])
	ro[5].visible = false                    # the clipped seam is a gap in the leaves now
	_hedge(ro[6], g2, 0.09, 6, leaf, core)
	_hedge(du[0], g1, 0.15, 10, leaf, core); _hedge(du[1], g2, 0.11, 11, leaf, core); _hedge(du[2], g2, 0.11, 12, leaf, core)
	_begin()                                 # a duck's bill: two rounded halves, wider at the tip
	for k in 2:
		var bf := func(u: float, v: float) -> Vector3:
			var a := u * TAU; var z := v * 0.34 - 0.17; var w := lerpf(0.1, 0.155, smoothstep(0.0, 0.7, v)) * sqrt(maxf(0.0, 1.0 - pow(maxf(v - 0.6, 0.0) / 0.4, 2.0)))
			var h := (0.045 - 0.022 * v) * sqrt(maxf(0.0, 1.0 - pow(maxf(v - 0.8, 0.0) / 0.2, 2.0)))
			return Vector3(-cos(a) * w, sin(a) * h + (0.018 - 0.012 * v if k == 0 else -0.032 - 0.01 * v), z)
		_skin(bf, func(_u, v): return _g(1.05 - 0.15 * k - 0.1 * (1.0 - v)), 28, 14)
	du[3].scale = Vector3.ONE; _put(du[3], _end())
	for k in [4, 5]: _fine(du[k])

## the red "eye": a tight head of geranium flowers
static func _geranium(mi: MeshInstance3D) -> void:
	var r := mi.scale * 0.5
	_begin()
	var golden := PI * (3.0 - sqrt(5.0)); var n := 46
	for i in n:
		var y := 1.0 - (i + 0.5) / n; var rr := sqrt(maxf(0.0, 1.0 - y * y)); var a := golden * i        # the front half only: +z
		var d := Vector3(cos(a) * rr, sin(a) * rr, y); var p := d * Vector3(r.x, r.y, r.z * 1.5)
		var bs := Basis(Quaternion(Vector3.UP, (d + Vector3(0, 0, 0.3)).normalized()))
		var sh := 0.62 + 0.33 * fposmod(i * 0.618, 1.0)
		for k in 5:
			var b := bs * Basis(Vector3.UP, TAU * k / 5.0 + i)
			_stud(Vector2(0.015, 0.012), 0.004, _at(p + b * Vector3(0.014, 0, 0), b), _g(sh))
		_stud(Vector2(0.006, 0.006), 0.009, _at(p, bs), _g(1.0))
	B._ball(Vector3(r.x * 0.95, r.y * 0.95, r.z), Transform3D.IDENTITY, _g(0.45))
	mi.scale = Vector3.ONE; _put(mi, _end())

# ---------------------------------------------------------------- the koi feeder
static func _feeder(root: Node, pedal: Node) -> void:
	var ms := _meshes(root)                  # post, hopper, lid, spout
	var pd := _meshes(pedal)                 # plate, rim, lever
	if ms.size() != 4 or pd.size() != 3: return
	_begin()
	_tube(0.055, 0.045, 1.2); _tube(0.13, 0.12, 0.03, _at(Vector3(0, -0.585, 0))); _hoop(0.05, -0.55, 0.05, 0.02, _g(0.9)); _hoop(0.045, 0.52, 0.05, 0.02, _g(0.9))
	for i in 4: _tube(0.016, 0.014, 0.016, _at(Vector3(cos(i * PI * 0.5 + 0.8) * 0.095, -0.563, sin(i * PI * 0.5 + 0.8) * 0.095)), _g(0.7), 6)
	_put(ms[0], _end())
	_begin()                                 # the hopper: a funnel with a rolled rim and pressed ribs
	var hf := func(u: float, v: float) -> Vector3:
		var a := u * TAU; var r := lerpf(0.075, 0.215, smoothstep(0.0, 0.62, v)) + 0.005 * pow(maxf(cos(a * 8.0), 0.0), 6.0) * sin(clampf(v, 0.0, 1.0) * PI)
		return Vector3(cos(a) * r, v * 0.34 - 0.17, sin(a) * r)
	_skin(hf, func(_u, v): return _g(0.82 + 0.2 * v), 96, 16)
	_hoop(0.212, 0.155, 0.032, 0.014, _g(1.1)); _hoop(0.076, -0.16, 0.03, 0.012, _g(0.8))
	_put(ms[1], _end())
	_begin()
	var lp := [[0.0, -0.05, 0.0, -1.0, _g(0.7)], [0.236, -0.05, 0.0, -1.0, _g(0.7)], [0.245, -0.04, 1.0, 0.0, _g(0.9)]]
	for k in 8:
		var a := PI * 0.5 * k / 7.0
		lp.append([cos(a) * 0.235 if k < 7 else 0.0, -0.03 + sin(a) * 0.075, cos(a) * 0.4, sin(a) + 0.2, _g(1.0)])
	B._lathe(lp, Transform3D.IDENTITY, 36); B._ball(Vector3(0.026, 0.022, 0.026), _at(Vector3(0, 0.06, 0)), _g(0.8))
	_put(ms[2], _end())
	_begin()                                 # the spout: an open pipe
	B._lathe([[0.034, 0.2, 0.0, 1.0, _g(1.1)], [0.034, 0.1, -1.0, 0.0, _g(0.2)]], Transform3D.IDENTITY, 24)
	B._lathe([[0.034, 0.1, 0.0, 1.0, _g(0.15)], [0.0, 0.1, 0.0, 1.0, _g(0.15)]], Transform3D.IDENTITY, 24)
	B._lathe([[0.04, -0.2, 1.0, 0.0, _g(0.8)], [0.04, 0.17, 1.0, 0.0, _g(1.0)], [0.048, 0.18, 1.0, -0.3, _g(1.0)], [0.048, 0.195, 1.0, 0.2, _g(1.1)], [0.034, 0.2, 0.0, 1.0, _g(1.1)]], Transform3D.IDENTITY, 24)
	_put(ms[3], _end())
	_begin()                                 # the pedal: a plate with raised grips
	B._box(Vector3(0.62, 0.05, 0.5), _at(Vector3(0, -0.005, 0)), _g(0.92))
	for i in 6: B._box(Vector3(0.5, 0.012, 0.03), _at(Vector3(0, 0.024, -0.19 + i * 0.076)), _g(1.05))
	_put(pd[0], _end())
	for k in [1, 2]: _fine(pd[k])

# ---------------------------------------------------------------- the tip tin, the fish scale
static func _tin() -> ArrayMesh:
	_begin()
	var pr := [[0.0, -0.13, 0.0, -1.0, _g(0.6)], [0.15, -0.13, 0.0, -1.0, _g(0.6)], [0.158, -0.122, 1.0, 0.0, _g(0.7)]]
	for k in 25:                               # rolled ribs round the middle
		var t := k / 24.0; var y := -0.105 + t * 0.2; var w := smoothstep(0.2, 0.3, t) * smoothstep(0.8, 0.7, t)
		pr.append([0.153 + 0.004 * w * sin(t * TAU * 5.0), y, 1.0, -0.6 * w * cos(t * TAU * 5.0), _g(0.95 + 0.12 * w * sin(t * TAU * 5.0))])
	pr.append_array([[0.158, 0.112, 1.0, 0.0, _g(1.1)], [0.16, 0.122, 1.0, 0.3, _g(1.1)], [0.155, 0.13, 0.3, 1.0, _g(1.1)], [0.146, 0.126, -0.8, 0.6, _g(0.9)], [0.144, 0.05, -1.0, 0.0, _g(0.4)]])
	B._lathe(pr, Transform3D.IDENTITY, 44)
	B._lathe([[0.144, 0.05, 0.0, 1.0, _g(0.3)], [0.0, 0.05, 0.0, 1.0, _g(0.3)]], Transform3D.IDENTITY, 44)
	var rng := RandomNumberGenerator.new(); rng.seed = 52
	for i in 9: B._cyl(0.034, 0.008, _at(Vector3(rng.randf_range(-0.09, 0.09), 0.056 + i * 0.004, rng.randf_range(-0.09, 0.09)), Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)))), _g(rng.randf_range(0.9, 1.25)))
	return _end()

static func _scale(post: Node) -> void:
	var plate: MeshInstance3D = post.get_parent().get_node("Plate")
	_begin()                                 # a steel platform: a frame, a tread plate let into it, a dark gap under it
	B._box(Vector3(1.2, 0.055, 1.2), _at(Vector3(0, 0.0355, 0)), _g(0.88))
	B._box(Vector3(1.1, 0.09, 1.1), _at(Vector3(0, -0.025, 0)), _g(0.28))
	for i in 11:
		for k in 11:
			var b := Basis(Vector3.UP, PI * 0.25 if (i + k) % 2 else -PI * 0.25)
			_stud(Vector2(0.036, 0.011), 0.005, _at(Vector3((i - 5) * 0.092, 0.0625, (k - 5) * 0.092), b), _g(1.0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: _tube(0.05, 0.05, 0.05, _at(Vector3(sx * 0.53, -0.045, sz * 0.53)), _g(0.4))
	_put(plate, _end())
	var ms := _meshes(post)                  # post, rim, face, 8 ticks, wedge, plank
	for m in ms: if (m as MeshInstance3D).mesh is BoxMesh: _fine(m)
	if ms.size() < 3: return
	_begin()
	B._box(Vector3(0.14, 1.5, 0.14), Transform3D.IDENTITY, _g(1.0)); B._box(Vector3(0.24, 0.03, 0.2), _at(Vector3(0, -0.735, 0)), _g(0.9))
	B._box(Vector3(0.2, 0.1, 0.16), _at(Vector3(0, 0.6, 0)), _g(0.95))
	_put(ms[0], _end())
	_begin()                                 # the dial's bezel stands proud of the face
	B._lathe([[0.0, -0.04, 0.0, -1.0, _g(0.8)], [0.34, -0.04, 0.0, -1.0, _g(0.8)], [0.36, -0.02, 1.0, -0.3, _g(0.9)], [0.36, 0.03, 1.0, 0.0, _g(1.0)], [0.352, 0.052, 0.7, 0.7, _g(1.05)], [0.335, 0.06, 0.0, 1.0, _g(1.1)],
		[0.318, 0.055, -0.7, 0.7, _g(1.0)], [0.31, 0.04, -1.0, 0.2, _g(0.7)], [0.0, 0.04, 0.0, 1.0, _g(0.7)]], Transform3D.IDENTITY, 56)
	_put(ms[1], _end())
	_begin(); _tube(0.31, 0.31, 0.02, Transform3D.IDENTITY, Color.WHITE, 56)
	for i in 40:                               # small marks between the big ones
		if i % 5 == 0: continue
		var a := TAU * i / 40.0; _stud(Vector2(0.005, 0.018), 0.001, _at(Vector3(sin(a) * 0.272, 0.0105, -cos(a) * 0.272), Basis(Vector3.UP, -a)), _g(0.18), 4)
	_put(ms[2], _end())
	for m in _meshes(post.get_parent().find_child("Needle", true, false) if post.has_node("Needle") else post.get_children().filter(func(c): return c.get_class() == "Node3D")[0]): _fine(m)

# ---------------------------------------------------------------- the barrel organ
static func _organ(s: Node) -> void:
	var ms := _meshes(s.body)
	for m in ms: if (m as MeshInstance3D).mesh is BoxMesh: _fine(m)
	_begin()                                 # the case: panelled ends, a moulding along the foot
	B._box(Vector3(1.1, 0.8, 0.7), Transform3D.IDENTITY, _g(1.0)); B._box(Vector3(1.14, 0.07, 0.74), _at(Vector3(0, -0.35, 0)), _g(0.85))
	for x in [-0.53, 0.53]:
		for z in [-0.33, 0.33]: B._box(Vector3(0.07, 0.72, 0.07), _at(Vector3(x, 0.03, z)), _g(1.1))
	_put(ms[0], _end())
	_begin()                                 # the front panel sits in a raised frame
	B._box(Vector3(0.8, 0.5, 0.02), Transform3D.IDENTITY, _g(1.0))
	for y in [-0.24, 0.24]: B._box(Vector3(0.84, 0.035, 0.04), _at(Vector3(0, y, 0.008)), _g(0.86))
	for x in [-0.402, 0.402]: B._box(Vector3(0.035, 0.515, 0.04), _at(Vector3(x, 0, 0.008)), _g(0.86))
	_put(ms[2], _end())
	var h := _meshes(s.hat)                  # brim, crown (upside down: a tip hat)
	if h.size() != 2: return
	for m in h: (m as MeshInstance3D).position.y -= 0.195      # it was sunk into the lid with only the brim showing: stand it on its crown (the hat is upside down, so down is up)
	_begin()
	B._lathe([[0.12, -0.012, 0.0, -1.0, _g(0.8)], [0.18, -0.01, 0.0, -1.0, _g(0.8)], [0.2, 0.004, 0.8, -0.6, _g(1.0)], [0.2, 0.012, 0.6, 0.8, _g(1.1)], [0.18, 0.004, -0.2, 1.0, _g(1.0)], [0.12, 0.002, 0.0, 1.0, _g(1.0)]], Transform3D.IDENTITY, 40)
	_put(h[0], _end())
	_begin()                                 # open to the lining, with a band
	B._lathe([[0.0, 0.06, 0.0, -1.0, _g(0.5)], [0.11, 0.06, 0.0, -1.0, _g(0.5)], [0.112, -0.105, -1.0, 0.0, _g(1.0)]], Transform3D.IDENTITY, 40)
	B._lathe([[0.122, -0.1, 1.0, 0.0, _g(1.0)], [0.13, 0.08, 1.0, 0.0, _g(1.0)], [0.12, 0.098, 0.6, 0.8, _g(1.1)], [0.0, 0.094, 0.0, 1.0, _g(1.0)]], Transform3D.IDENTITY, 40)
	_hoop(0.121, -0.065, 0.045, 0.006, Color(1.0, 0.45, 0.38))
	_put(h[1], _end())

# ---------------------------------------------------------------- Lucky Clank
static func _clank(s: Node) -> void:
	for m in _meshes(s.body):
		if m == s.globe or (m as MeshInstance3D).mesh == null: continue
		if (m as MeshInstance3D).mesh is BoxMesh and (m as MeshInstance3D).mesh.size.is_equal_approx(Vector3(0.84, 0.06, 0.74)):
			_begin(); B._box(Vector3(0.84, 0.06, 0.74), Transform3D.IDENTITY, _g(1.0)); _hoop(0.33, 0.045, 0.05, 0.03, _g(1.05)); _hoop(0.33, 0.075, 0.02, 0.018, _g(1.2))      # the collar the globe sits in
			_put(m, _end())
		elif (m as MeshInstance3D).mesh is BoxMesh and (m as MeshInstance3D).mesh.size.is_equal_approx(Vector3(0.3, 0.22, 0.06)):
			_begin()                                 # the chute: a dark mouth in a pressed steel surround, a lip to catch the prize
			B._box(Vector3(0.24, 0.16, 0.05), Transform3D.IDENTITY, _g(0.35))
			_put(m, _end())
			_begin()
			for y in [-0.095, 0.095]: B._box(Vector3(0.3, 0.03, 0.075), _at(Vector3(0, y, 0)), _g(1.0))
			for x in [-0.135, 0.135]: B._box(Vector3(0.03, 0.22, 0.075), _at(Vector3(x, 0, 0)), _g(1.0))
			B._box(Vector3(0.24, 0.02, 0.09), _at(Vector3(0, -0.075, 0.03), Basis(Vector3.RIGHT, 0.25)), _g(0.9))
			var fr := MeshInstance3D.new(); fr.name = "Surround"; fr.mesh = _end(); fr.position = m.position
			fr.material_override = _vc(preload("res://scripts/mats.gd").std(Color(0.42, 0.43, 0.45), 0.7, 0.4)); s.body.add_child(fr)
		elif (m as MeshInstance3D).mesh is CylinderMesh and (m as MeshInstance3D).mesh.height > 0.1:      # the cap, with a knob
			_begin(); _tube(0.2, 0.12, 0.12); _hoop(0.2, -0.045, 0.03, 0.012, _g(1.1)); B._ball(Vector3(0.045, 0.04, 0.045), _at(Vector3(0, 0.08, 0)), _g(1.1)); _put(m, _end())
		else: _fine(m)
	var g := SphereMesh.new(); g.radius = 0.4; g.height = 0.78; g.radial_segments = 40; g.rings = 20
	if s.globe: s.globe.mesh = g
	if s.balls:                                # capsules: a coloured half, a clear-white half and a seam
		_begin(); var pr := []
		for k in 13:
			var a := -PI * 0.5 + PI * k / 12.0; pr.append([maxf(cos(a), 0.0) * 0.08 if k > 0 and k < 12 else 0.0, sin(a) * 0.08, cos(a), sin(a), _g(1.0)])
		B._lathe(pr, Transform3D.IDENTITY, 20); _hoop(0.079, 0.0, 0.012, 0.004, _g(0.75), Transform3D.IDENTITY, 20)
		var mm: MultiMesh = s.balls.multimesh; mm.mesh = _end()
		s.balls.material_override = s.balls.material_override.duplicate(); s.balls.material_override.vertex_color_is_srgb = true       # bright capsules, not pastel, on Forward+
		var rng := RandomNumberGenerator.new(); rng.seed = 7
		for i in mm.instance_count:
			var x := mm.get_instance_transform(i); x.basis = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)); mm.set_instance_transform(i, x)
