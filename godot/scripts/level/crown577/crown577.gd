extends RefCounted
## crown577 (PC only, `--no-crown577` leaves it out): the Market Terrace look pass and the Rooftop Run up close
## (terrace/terrace_look.gd, terrace/rooftop_run.gd). Both build from the terrace kit's plain box, tube, ball and cone.
## The same pieces now have a unit shape of their own: glazed tiles with pillowed edges, thrown pots, leaves and open
## flowers instead of balls, planked troughs and cart, spoked wheels, ribbed paper parasols, crates with battens. Same
## places, sizes, colours and materials, and still batched by the kit.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-crown577") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

static var _kept := {}

## The shape for `key` in the 1 x 1 x 1 box `old` filled (`old` when switched off).
static func mesh(key: String, old: Mesh) -> Mesh:
	if not ON: return old
	if not _kept.has(key):
		match key:
			"tile": _kept[key] = _unit(func(st: SurfaceTool) -> void: _tile(st, 0.3, 0.3), Vector3(0.3, 0.02, 0.3))
			"tile_long": _kept[key] = _unit(func(st: SurfaceTool) -> void: _tile(st, 0.2, 0.55), Vector3(0.2, 0.02, 0.55))
			"pot": _kept[key] = _pot()
			"rim": _kept[key] = _rim()
			"leaf": _kept[key] = _leaves()
			"bloom": _kept[key] = _bloom()
			"trough": _kept[key] = _unit(_trough, Vector3(1.2, 0.56, 0.5))
			"trough_rim": _kept[key] = _unit(_trough_rim, Vector3(1.28, 0.05, 0.56))
			"cart": _kept[key] = _unit(_cart, Vector3(1.9, 0.42, 1.0))
			"cart_bed": _kept[key] = _unit(_cart_bed, Vector3(2.0, 0.06, 1.1))
			"wheel": _kept[key] = _unit(_wheel, Vector3(0.84, 0.1, 0.84))
			"bucket": _kept[key] = _bucket()
			"bar": _kept[key] = _unit(func(st: SurfaceTool) -> void: J535._box(st, Vector3(0.9, 0.06, 0.06), Vector3.ZERO, 0.018), Vector3(0.9, 0.06, 0.06))
			"crate": _kept[key] = _unit(_crate, Vector3(0.9, 0.9, 0.9))
			"stile": _kept[key] = _unit(func(st: SurfaceTool) -> void: J535._box(st, Vector3(0.08, 2.1, 0.08), Vector3.ZERO, 0.014), Vector3(0.08, 2.1, 0.08))
			"rung": _kept[key] = _unit(func(st: SurfaceTool) -> void: J535._rod(st, Vector3(0, 0, -0.31), Vector3(0, 0, 0.31), 0.026), Vector3(0.06, 0.06, 0.62))
			"canopy": _kept[key] = _canopy()
			"parasol": _kept[key] = _parasol()
			"hoop": _kept[key] = _hoop()
	return _kept[key]

## Builds at real size, then shrinks to the unit the kit stretches.
static func _unit(make: Callable, size: Vector3) -> Mesh:
	var st := J535._tool(); make.call(st)
	var out := J535._tool(); out.append_from(st.commit(), 0, Transform3D(Basis.from_scale(Vector3.ONE / size), Vector3.ZERO)); out.index()
	return _plain(out.commit())

## White corners: some of these materials and batches colour by corner.
static func _plain(m: Mesh) -> Mesh:
	var a := m.surface_get_arrays(0); var c := PackedColorArray(); c.resize(a[Mesh.ARRAY_VERTEX].size()); c.fill(Color.WHITE)
	a[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return out

## A glazed tile: the glaze pulls down in a soft curve at the edges, so each one catches its own light.
static func _tile(st: SurfaceTool, w: float, d: float) -> void:
	var one := J535._tool(); one.set_smooth_group(0)
	var ring := func(inset: float, y: float) -> Array[Vector3]:
		var x := w * 0.5 - inset; var z := d * 0.5 - inset
		return [Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(-x, y, z)]
	var rows := [ring.call(0.0, -0.01), ring.call(0.0, 0.003), ring.call(0.004, 0.0075), ring.call(0.014, 0.01)]
	for i in 3:
		for k in 4:
			var a: Vector3 = rows[i][k]; var b: Vector3 = rows[i][(k + 1) % 4]; var c: Vector3 = rows[i + 1][k]; var e: Vector3 = rows[i + 1][(k + 1) % 4]
			for p in [a, b, c, b, e, c]: one.set_uv(Vector2(p.x, p.z)); one.add_vertex(p)
	for p in [rows[3][0], rows[3][1], rows[3][2], rows[3][0], rows[3][2], rows[3][3]]: one.set_uv(Vector2(p.x, p.z)); one.add_vertex(p)
	one.index(); one.generate_normals(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

# ---------------------------------------------------------------- pots, leaves, flowers
## Thrown on a wheel: a foot, a belly with two scored lines, a thick lip. 1 across, 1 high.
static func _pot() -> Mesh:
	return _plain(K511._lathe([Vector2(0, 0.49), Vector2(0.42, 0.49), Vector2(0.5, 0.48), Vector2(0.505, 0.4), Vector2(0.47, 0.36), Vector2(0.45, 0.34), Vector2(0.462, 0.2), Vector2(0.45, 0.185), Vector2(0.46, 0.17),
		Vector2(0.455, 0.05), Vector2(0.443, 0.035), Vector2(0.448, 0.02), Vector2(0.42, -0.2), Vector2(0.36, -0.42), Vector2(0.38, -0.44), Vector2(0.38, -0.5), Vector2(0, -0.5)]))

## The band round the pot's mouth: open in the middle, so the pot's fill shows inside. 1 across, 1 high (stretched flat).
static func _rim() -> Mesh:
	return _plain(K511._lathe([Vector2(0.4, -0.3), Vector2(0.41, 0.35), Vector2(0.44, 0.5), Vector2(0.48, 0.5), Vector2(0.5, 0.25), Vector2(0.5, -0.3), Vector2(0.47, -0.5), Vector2(0.44, -0.5)]))

static func _bucket() -> Mesh:
	return _plain(K511._lathe([Vector2(0, 0.3), Vector2(0.46, 0.3), Vector2(0.475, 0.48), Vector2(0.49, 0.5), Vector2(0.505, 0.48), Vector2(0.495, 0.44), Vector2(0.48, 0.25), Vector2(0.49, 0.235), Vector2(0.478, 0.22),
		Vector2(0.43, -0.2), Vector2(0.44, -0.215), Vector2(0.425, -0.23), Vector2(0.4, -0.47), Vector2(0.41, -0.5), Vector2(0, -0.5)]))

## One blade from `p` along `dir`: folded down its middle, drooping. Two-sided by drawing both faces.
static func _blade(st: SurfaceTool, p: Vector3, dir: Vector3, up: Vector3, len: float, wide: float, droop: float, c: float) -> void:
	var side := dir.cross(up).normalized() * wide; var n := up
	const T := [0.0, 0.3, 0.65, 1.0]; const W := [0.25, 1.0, 0.75, 0.0]
	for i in 3:
		var a: Vector3 = p + dir * len * T[i] - up * droop * T[i] * T[i]; var b: Vector3 = p + dir * len * T[i + 1] - up * droop * T[i + 1] * T[i + 1]
		for s: float in [-1.0, 1.0]:
			var a1: Vector3 = a + side * s * W[i] + up * wide * 0.35 * W[i]; var b1: Vector3 = b + side * s * W[i + 1] + up * wide * 0.35 * W[i + 1]
			var nn := (n - side.normalized() * s * 0.35 + dir * 0.35).normalized()
			for tri in [[a, a1, b], [a1, b1, b]]:
				if tri[1] == tri[2] or (i == 2 and tri[0] == a1): continue
				for turn in 2:
					for k in ([0, 1, 2] if turn == 0 else [0, 2, 1]):
						st.set_color(Color(c, c, c)); st.set_normal(nn if turn == 0 else nn * 0.999); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(tri[k])

## A clump of leaves in the ball it replaces (1 across).
static func _leaves() -> Mesh:
	var st := J535._tool(); var g := RandomNumberGenerator.new(); g.seed = 577
	for i in 22:
		var y := 1.0 - 1.55 * (i + 0.5) / 22.0; var a := i * 2.399963; var r := sqrt(1.0 - y * y)
		var out := Vector3(cos(a) * r, y, sin(a) * r)
		var dir := (Vector3(cos(a), 0, sin(a)) * 0.9 + out * 0.5 + Vector3.UP * 0.25).normalized()
		var up := (out + Vector3.UP * 0.4 - dir * dir.dot(out + Vector3.UP * 0.4)).normalized()
		_blade(st, out * 0.2, dir, up, g.randf_range(0.42, 0.56), g.randf_range(0.12, 0.17), g.randf_range(0.03, 0.12), g.randf_range(0.82, 1.08))
	st.index(); return st.commit()

## An open flower facing up and out, two rings of petals round a button (1 across, the ball it replaces).
static func _bloom() -> Mesh:
	var st := J535._tool()
	for ring in 2:
		for i in 6:
			var a := TAU * (i + 0.5 * ring) / 6.0; var flat := Vector3(cos(a), 0, sin(a)); var lift := 0.25 + 0.75 * ring
			var dir := (flat + Vector3.UP * lift).normalized(); var up := (Vector3.UP - flat * lift).normalized()
			_petal(st, Vector3(0, -0.12, 0) + flat * 0.05, dir, up, 0.52 - 0.12 * ring, 0.2 - 0.03 * ring, 1.0 - 0.08 * ring)
	var b := SphereMesh.new(); b.radius = 0.13; b.height = 0.18; b.radial_segments = 10; b.rings = 4
	var arr := b.surface_get_arrays(0)
	for i: int in arr[Mesh.ARRAY_INDEX]:
		st.set_color(Color(0.62, 0.5, 0.3)); st.set_normal(arr[Mesh.ARRAY_NORMAL][i]); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(arr[Mesh.ARRAY_VERTEX][i] + Vector3(0, 0.02, 0))
	st.index(); return st.commit()

static func _petal(st: SurfaceTool, p: Vector3, dir: Vector3, up: Vector3, len: float, wide: float, c: float) -> void:
	const T := [0.0, 0.4, 0.8, 1.0]; const W := [0.3, 0.9, 1.0, 0.55]
	var side := dir.cross(up).normalized()
	for i in 3:
		var q: Array[Vector3] = []
		for e: int in [i, i + 1]:
			for s: float in [-1.0, 1.0]: q.append(p + dir * len * T[e] + side * s * wide * W[e] - up * len * 0.35 * T[e] * T[e])
		var t0: float = c * (0.72 + 0.28 * T[i]); var t1: float = c * (0.72 + 0.28 * T[i + 1])
		for turn in 2:
			for k in ([0, 1, 2, 1, 3, 2] if turn == 0 else [0, 2, 1, 1, 2, 3]):
				var t: float = t0 if k < 2 else t1
				st.set_color(Color(t, t, t)); st.set_normal((up + dir * 0.3 * (1.0 if turn == 0 else 0.99)).normalized()); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(q[k])

# ---------------------------------------------------------------- troughs, cart, crates
static func _trough(st: SurfaceTool) -> void:
	for s in [-1.0, 1.0]:
		for k in 3: J535._box(st, Vector3(1.14, 0.15, 0.03), Vector3(0, -0.17 + k * 0.158, 0.215 * s), 0.008)
		for k in 3: J535._box(st, Vector3(0.03, 0.15, 0.4), Vector3(0.565 * s, -0.17 + k * 0.158, 0), 0.008)
		for x: float in [-0.56, 0.56]: J535._box(st, Vector3(0.08, 0.56, 0.06), Vector3(x, 0, 0.22 * s), 0.01)
	J535._box(st, Vector3(1.12, 0.46, 0.4), Vector3(0, 0.0, 0), 0.01)
static func _trough_rim(st: SurfaceTool) -> void:
	for s in [-1.0, 1.0]:
		J535._box(st, Vector3(1.28, 0.05, 0.08), Vector3(0, 0, 0.24 * s), 0.012); J535._box(st, Vector3(0.08, 0.05, 0.4), Vector3(0.6 * s, 0, 0), 0.012)

static func _cart(st: SurfaceTool) -> void:
	for s in [-1.0, 1.0]:
		for k in 3: J535._box(st, Vector3(1.86, 0.128, 0.04), Vector3(0, -0.14 + k * 0.14, 0.47 * s), 0.01)
		for x: float in [-0.9, -0.3, 0.3, 0.9]: J535._box(st, Vector3(0.07, 0.42, 0.03), Vector3(x, 0, 0.485 * s), 0.008)
		for k in 3: J535._box(st, Vector3(0.04, 0.128, 0.92), Vector3(0.92 * s, -0.14 + k * 0.14, 0), 0.01)
		for x: float in [-0.9, -0.3, 0.3, 0.9]: for y: float in [-0.14, 0.14]: J535._bolt(st, Vector3(x, y, 0.5 * s), 0.014, 0.008, Vector3(0, 0, s))
	J535._box(st, Vector3(1.8, 0.36, 0.86), Vector3(0, 0, 0), 0.01)
static func _cart_bed(st: SurfaceTool) -> void:
	for k in 7: J535._box(st, Vector3(2.0, 0.05, 0.15), Vector3(0, -0.004 + 0.003 * (k % 2), -0.471 + k * 0.157), 0.01)

## Spokes, felloes and an iron tyre; lies flat (axle along Y).
static func _wheel(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0.33, 0.035), Vector2(0.345, 0.045), Vector2(0.395, 0.045), Vector2(0.4, 0.05), Vector2(0.415, 0.05), Vector2(0.42, 0.045), Vector2(0.42, -0.045), Vector2(0.415, -0.05), Vector2(0.4, -0.05), Vector2(0.395, -0.045), Vector2(0.345, -0.045), Vector2(0.33, -0.035), Vector2(0.33, 0.035)]))
	J535._put(st, K511._lathe([Vector2(0, 0.05), Vector2(0.07, 0.05), Vector2(0.085, 0.035), Vector2(0.085, -0.035), Vector2(0.07, -0.05), Vector2(0, -0.05)]))
	for i in 10:
		var d := Vector3(cos(TAU * i / 10), 0, sin(TAU * i / 10)); J535._rod(st, d * 0.07, d * 0.345, 0.02)

static func _crate(st: SurfaceTool) -> void:
	J535._box(st, Vector3(0.84, 0.84, 0.84), Vector3.ZERO, 0.01)
	for s in [-1.0, 1.0]:
		for x: float in [-0.4, 0.4]:
			J535._box(st, Vector3(0.1, 0.9, 0.03), Vector3(x, 0, 0.435 * s), 0.008); J535._box(st, Vector3(0.03, 0.9, 0.1), Vector3(0.435 * s, 0, x), 0.008)
			J535._box(st, Vector3(0.7, 0.1, 0.028), Vector3(0, x, 0.434 * s), 0.008); J535._box(st, Vector3(0.028, 0.1, 0.7), Vector3(0.434 * s, x, 0), 0.008)
		for x: float in [-0.4, 0.4]: for y: float in [-0.4, 0.4]:
			J535._bolt(st, Vector3(x, y, 0.45 * s), 0.014, 0.006, Vector3(0, 0, s)); J535._bolt(st, Vector3(0.45 * s, y, x), 0.014, 0.006, Vector3(s, 0, 0))

# ---------------------------------------------------------------- canopies and the crown
## The cart's awning, one stripe: bowed over its length, with a scalloped drop at both ends. 1 x 1 x 1 (0.04 high, 1.25 deep).
static func _canopy() -> Mesh:
	var st := J535._tool(); st.set_smooth_group(0); const N := 10
	var at := func(i: int, x: float) -> Vector3:
		var t := float(i) / N * 2.0 - 1.0
		return Vector3(x, 0.5 + 4.5 * (1.0 - t * t), t * 0.5)
	for i in N:
		var a: Vector3 = at.call(i, -0.5); var b: Vector3 = at.call(i, 0.5); var c: Vector3 = at.call(i + 1, -0.5); var d: Vector3 = at.call(i + 1, 0.5); var u := Vector3(0, 0.6, 0)
		for p in [a, b, c, b, d, c, a - u, c - u, b - u, b - u, c - u, d - u]: st.set_color(Color.WHITE); st.set_uv(Vector2(p.x, p.z)); st.add_vertex(p)
	for s: float in [-1.0, 1.0]:
		var top := 0.5
		for k in 8:
			var x0 := k / 8.0 - 0.5; var x1 := (k + 1) / 8.0 - 0.5
			var y0 := top - 2.2 - 2.4 * sin(PI * (x0 + 0.5)); var y1 := top - 2.2 - 2.4 * sin(PI * (x1 + 0.5))
			var a := Vector3(x0, top, 0.5 * s); var b := Vector3(x1, top, 0.5 * s); var c := Vector3(x0, y0, 0.505 * s); var d := Vector3(x1, y1, 0.505 * s)
			for p in [a, b, c, b, d, c, a, c, b, b, c, d]: st.set_color(Color(0.94, 0.94, 0.94)); st.set_uv(Vector2(p.x, p.y * 0.04)); st.add_vertex(p)
	st.index(); st.generate_normals(); return st.commit()

## A paper parasol: eight ribs, the paper sagging between them, a scalloped rim, a darker band and the ribs showing below.
## Fills the cone it replaces: 1 across, 1 high, tip up.
static func _parasol() -> Mesh:
	var st := J535._tool(); st.set_smooth_group(0); const N := 48; const R := 6
	var at := func(k: int, j: int) -> Vector3:
		var a := TAU * k / N; var t := float(j) / R; var rib := absf(sin(a * 4.0))                # 0 on a rib, 1 between two
		var r := 0.5 * t * (1.0 - 0.055 * rib * t)
		return Vector3(cos(a) * r, 0.5 - pow(t, 1.25) * 0.96 - 0.075 * rib * t * t, sin(a) * r)
	for turn in 2:                                                              # paper outside, a shade darker inside
		var off := Vector3(0, -0.012 * turn, 0)
		for j in R:
			for k in N:
				var q: Array[Vector3] = [at.call(k, j) + off, at.call(k + 1, j) + off, at.call(k, j + 1) + off, at.call(k + 1, j + 1) + off]
				var c := (0.8 if j == R - 1 else (0.9 if j == 2 else 1.0)) * (1.0 if turn == 0 else 0.86)
				for i in ([0, 2, 1, 1, 2, 3] if turn == 1 else [0, 1, 2, 1, 3, 2]):
					st.set_color(Color(c, c, c)); st.set_uv(Vector2(q[i].x, q[i].z)); st.add_vertex(q[i])
	st.index(); st.generate_normals()
	var out := J535._tool(); out.append_from(st.commit(), 0, Transform3D.IDENTITY)
	var ribs := J535._tool()
	for i in 8:
		var a := TAU * i / 8.0; var d := Vector3(cos(a), 0, sin(a))
		for j in 3:
			var t0 := j / 3.0; var t1 := (j + 1) / 3.0 * 1.01
			J535._rod(ribs, d * 0.5 * t0 + Vector3.UP * (0.46 - pow(t0, 1.25) * 0.96), d * 0.5 * t1 + Vector3.UP * (0.46 - pow(t1, 1.25) * 0.96), 0.006)
	var arr := ribs.commit().surface_get_arrays(0); var cl := PackedColorArray(); cl.resize(arr[Mesh.ARRAY_VERTEX].size()); cl.fill(Color(0.42, 0.33, 0.25)); arr[Mesh.ARRAY_COLOR] = cl
	var rm := ArrayMesh.new(); rm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.append_from(rm, 0, Transform3D.IDENTITY)
	return out.commit()

## Earth in a pot or trough, where the kit's fill was the pot's own colour or a closed lid.
static func soil(TK, xf: Transform3D, round_: bool) -> void:
	if not ON: return
	if not _kept.has("soil"):
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.2, 0.13, 0.09); m.roughness = 1.0; _kept["soil"] = m
	TK.add(TK.cyl_mesh(10) if round_ else TK.box_mesh(), _kept["soil"], xf, false)

## A kit block that is a crate: the same box to stand on, drawn as one (false when switched off).
static func crate(TK, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> bool:
	if not ON: return false
	TK.add(mesh("crate", null), TK.mat("wood"), TK.tf(pos, size, rot)); TK.solid(pos, size, Basis.from_euler(rot))
	return true

## The lantern crown's hoop: two bands with studs between, and a cross to hang it from.
static func _hoop() -> Mesh:
	var st := J535._tool()
	for y: float in [-0.06, 0.06]:
		var t := TorusMesh.new(); t.inner_radius = 1.07; t.outer_radius = 1.13; t.rings = 64; t.ring_segments = 8; J535._put(st, t, Vector3(0, y, 0))
	for i in 24:
		var d := Vector3(cos(TAU * i / 24), 0, sin(TAU * i / 24)); J535._rod(st, d * 1.1 - Vector3(0, 0.06, 0), d * 1.1 + Vector3(0, 0.06, 0), 0.022 if i % 3 == 0 else 0.012)
	for i in 4:
		var d := Vector3(cos(PI * i / 4), 0, sin(PI * i / 4)); J535._rod(st, d * -1.1, d * 1.1, 0.014)
	J535._put(st, K511._lathe([Vector2(0, 0.09), Vector2(0.03, 0.085), Vector2(0.06, 0.05), Vector2(0.1, 0.02), Vector2(0.1, -0.02), Vector2(0.05, -0.06), Vector2(0, -0.1)]))
	return st.commit()
