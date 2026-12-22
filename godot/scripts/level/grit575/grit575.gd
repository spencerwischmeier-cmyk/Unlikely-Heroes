extends RefCounted
## grit575 (PC only, `--no-grit575` leaves it out): the loose bits lying on the floors of every area (level/ground/ground.gd
## _dress). Pebbles were 7-sided balls, nuts solid six-sided discs, offcuts plain boxes, leaves and petals two flat
## triangles, papers flat blank sheets, weeds seven straight spikes, rope rings a low torus. Same places, sizes, colours
## and batches; only the unit shapes change.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-grit575") and preload("res://scripts/device.gd").tier() == "pc"

## The shape for ground.gd's `kind`, in the same unit size as `old`; `old` where nothing changes.
static func mesh(kind: String, old: Mesh) -> Mesh:
	if not ON: return old
	match kind:
		"pebble": return _pebble()
		"nut": return _nut()
		"bolt": return _bolt_head()
		"scrap": return _offcut()
		"leaf": return _leaf()
		"petal": return _petal()
		"paper": return _paper()
		"tuft": return _tuft()
		"rope": return _coil()
	return old

static func _tool(smooth: bool) -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0 if smooth else -1); return st

static func _done(st: SurfaceTool) -> Mesh:
	st.index(); st.generate_normals(); return st.commit()

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tone := 1.0) -> void:
	st.set_color(Color(tone, tone, tone)); st.add_vertex(a)
	st.set_color(Color(tone, tone, tone)); st.add_vertex(b)
	st.set_color(Color(tone, tone, tone)); st.add_vertex(c)

## Turns `line` (radius, height; top to bottom) round Y with `n` sides; the outside faces out.
static func _turn(st: SurfaceTool, line: Array, n: int, tone := 1.0) -> void:
	for i in line.size() - 1:
		for k in n:
			var q: Array[Vector3] = []
			for e: Vector2 in [line[i], line[i + 1]]:
				for a in [TAU * k / n, TAU * (k + 1) / n]: q.append(Vector3(cos(a) * e.x, e.y, sin(a) * e.x))
			if line[i].x > 0.0: _tri(st, q[0], q[2], q[1], tone)
			if line[i + 1].x > 0.0: _tri(st, q[1], q[2], q[3], tone)

## A stone: a ball split fine, cut by a few flat breaks, a little rough, resting on a flat side.
static func _pebble() -> Mesh:
	var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 10; s.rings = 5
	var a := s.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new(); n.seed = 575; n.frequency = 1.3
	var cuts := [Plane(Vector3(0.7, 0.6, 0.2).normalized(), 0.39), Plane(Vector3(-0.5, 0.55, 0.6).normalized(), 0.4), Plane(Vector3(-0.3, 0.5, -0.8).normalized(), 0.37),
		Plane(Vector3(0.9, -0.1, -0.6).normalized(), 0.42), Plane(Vector3(-0.95, 0.1, -0.1).normalized(), 0.41), Plane(Vector3(0.1, 1.0, -0.1).normalized(), 0.4), Plane(Vector3.DOWN, 0.36)]
	for i in v.size():
		var p := v[i] * (1.0 + 0.16 * n.get_noise_3dv(v[i]))
		for c: Plane in cuts:
			var over := c.distance_to(p)
			if over > 0.0: p -= c.normal * over * 0.92
		v[i] = p
	var st := _tool(true)
	for i: int in a[Mesh.ARRAY_INDEX]:
		var t := 0.94 + 0.35 * n.get_noise_3dv(v[i] * 4.0) + 0.1 * v[i].y
		st.set_color(Color(t, t, t)); st.add_vertex(v[i])
	return _done(st)

## A hex nut: chamfered corners, a threaded hole right through. 1 across, 0.5 high.
static func _nut() -> Mesh:
	var st := _tool(false)
	for s in [1.0, -1.0]:
		for k in 12:
			var a0 := TAU * k / 12; var a1 := TAU * (k + 1) / 12
			var r0 := 0.5 if k % 2 == 0 else 0.433; var r1 := 0.433 if k % 2 == 0 else 0.5           # corner, middle of a flat
			var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
			var y0 := 0.25 - (0.05 if k % 2 == 0 else 0.0); var y1 := 0.25 - (0.0 if k % 2 == 0 else 0.05)  # the chamfer dips at the corners
			var rows := [[d0 * 0.23 + Vector3.UP * 0.2 * s, d1 * 0.23 + Vector3.UP * 0.2 * s, 0.6], [d0 * 0.29 + Vector3.UP * 0.25 * s, d1 * 0.29 + Vector3.UP * 0.25 * s, 1.05],
				[d0 * 0.42 + Vector3.UP * 0.25 * s, d1 * 0.42 + Vector3.UP * 0.25 * s, 1.1], [d0 * r0 + Vector3.UP * y0 * s, d1 * r1 + Vector3.UP * y1 * s, 1.0], [d0 * r0, d1 * r1, 0.95]]
			for i in range(0 if s > 0.0 else 3, rows.size() - 1):                                      # the side it lies on is never seen
				var q := [rows[i][0], rows[i][1], rows[i + 1][0], rows[i + 1][1]]; var t: float = rows[i][2]
				if s < 0.0: _tri(st, q[0], q[1], q[2], t); _tri(st, q[1], q[3], q[2], t)
				else: _tri(st, q[0], q[2], q[1], t); _tri(st, q[1], q[2], q[3], t)
	for i in 2:                                                                                         # the thread, seen from inside
		for k in 12:
			var y0 := 0.2 - 0.2 * i; var y1 := y0 - 0.2; var r0 := 0.23 if i == 0 else 0.19; var r1 := 0.19 if i == 0 else 0.23
			var d0 := Vector3(cos(TAU * k / 12), 0, sin(TAU * k / 12)); var d1 := Vector3(cos(TAU * (k + 1) / 12), 0, sin(TAU * (k + 1) / 12))
			var u := Vector3.UP
			_tri(st, d0 * r0 + u * y0, d1 * r0 + u * y0, d0 * r1 + u * y1, 0.45); _tri(st, d1 * r0 + u * y0, d1 * r1 + u * y1, d0 * r1 + u * y1, 0.45)
	return _done(st)

## The bolts along the steel plates between two floors: a washer and a hex head. In the 1 x 1 x 1 box they were.
static func _bolt_head() -> Mesh:
	var st := _tool(false)
	_turn(st, [Vector2(0.46, -0.3), Vector2(0.5, -0.36), Vector2(0.5, -0.5)], 16)
	_turn(st, [Vector2(0.0, -0.3), Vector2(0.46, -0.3)], 16)
	_turn(st, [Vector2(0.0, 0.5), Vector2(0.3, 0.5), Vector2(0.38, 0.32), Vector2(0.38, -0.3)], 6)
	return _done(st)

## An offcut of sheet metal: torn outline, a bent end, two drilled holes' dark spots, a bright cut edge. 1 x 1 x 1.
static func _offcut() -> Mesh:
	const NX := 8; const NZ := 3
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / NX - 0.5; var w := float(j) / NZ - 0.5
		var x := u; var z := w * (0.95 + 0.05 * sin(i * 1.1 + 0.6))
		if i == 0: x += 0.05 * ((j * 3) % 4) / 3.0
		if i == NX: x -= 0.1 * ((j * 2 + 1) % 5) / 4.0
		var y := 1.5 * pow(maxf(0.0, u - 0.18) / 0.32, 1.7) * (0.75 + 0.5 * (w + 0.5)) + 0.14 * sin(u * 7.0) * w
		return Vector3(x, y, z)
	var st := _tool(true); var d := Vector3(0, -0.6, 0)
	for i in NX:
		for j in NZ:
			var a: Vector3 = at.call(i, j); var b: Vector3 = at.call(i + 1, j); var c: Vector3 = at.call(i, j + 1); var e: Vector3 = at.call(i + 1, j + 1)
			var t := 0.92 + 0.16 * float((i * 7 + j * 5) % 4) / 3.0
			_tri(st, a, b, c, t); _tri(st, b, e, c, t)
			if i >= NX - 3: _tri(st, a + d, c + d, b + d, 0.6); _tri(st, b + d, c + d, e + d, 0.6)      # only the lifted end shows its back
	var plate := _done(st)
	st = _tool(false)
	var side := func(tool: SurfaceTool, a: Vector3, b: Vector3) -> void: _tri(tool, a, a + d, b, 1.35); _tri(tool, b, a + d, b + d, 1.35)
	for i in NX: side.call(st, at.call(i + 1, 0), at.call(i, 0)); side.call(st, at.call(i, NZ), at.call(i + 1, NZ))
	for j in NZ: side.call(st, at.call(0, j), at.call(0, j + 1)); side.call(st, at.call(NX, j + 1), at.call(NX, j))
	for h: Vector2 in [Vector2(-0.32, -0.16), Vector2(-0.32, 0.2)]:
		for k in 10:
			var p: Array[Vector3] = [Vector3(h.x, 0.0, h.y)]
			for q in 2: var an := TAU * (k + q) / 10; p.append(Vector3(h.x + cos(an) * 0.035, 0.0, h.y + sin(an) * 0.08))
			for q in 3: p[q].y = 0.14 * sin(p[q].x * 7.0) * p[q].z + 0.1
			_tri(st, p[0], p[1], p[2], 0.25)
	var out := SurfaceTool.new(); out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.append_from(plate, 0, Transform3D.IDENTITY); out.append_from(_done(st), 0, Transform3D.IDENTITY)
	return out.commit()

## A sheet of `rows` x 4 quads through `at` (along 0..1, across -1..1). Both sides are drawn by the material.
static func _sheet(at: Callable, rows: int, tone: Callable) -> Mesh:
	var st := _tool(true)
	for i in rows:
		for j in 4:
			var q: Array = []
			for e in [[i, j], [i, j + 1], [i + 1, j], [i + 1, j + 1]]:
				var t := float(e[0]) / rows; var w := float(e[1]) / 2.0 - 1.0
				q.append([at.call(t, w), tone.call(t, w)])
			for k in [0, 1, 2, 1, 3, 2]:
				var c: float = q[k][1]; st.set_color(Color(c, c, c)); st.add_vertex(q[k][0])
	return _done(st)

## A dry leaf: pointed, folded along its rib, tip curled up, with a stalk.
static func _leaf() -> Mesh:
	return _sheet(func(t: float, w: float) -> Vector3:
		var wide := 0.004 if t < 0.2 else 0.004 + 0.044 * pow(sin(PI * pow((t - 0.2) / 0.8, 0.75)), 0.8) * (1.0 + 0.1 * sin(t * 40.0))
		return Vector3(w * wide, 0.004 + absf(w) * wide * 0.45 + 0.05 * maxf(0.0, t - 0.55) * (1.0 + 0.6 * w), 0.115 - t * 0.21), 10,
		func(_t: float, w: float) -> float: return 0.72 if w == 0.0 else (1.04 if absf(w) < 0.9 else 0.88))

## A petal: broad, cupped, notched at the tip.
static func _petal() -> Mesh:
	return _sheet(func(t: float, w: float) -> Vector3:
		var wide := 0.012 + 0.042 * sin(PI * minf(t * 0.62, 1.0)) 
		var notch := 0.022 * (1.0 - absf(w)) * smoothstep(0.7, 1.0, t)
		return Vector3(w * wide * (1.0 if t < 0.95 else 0.82), 0.004 + 0.022 * w * w * t + 0.02 * t * t, 0.09 - t * 0.17 + notch), 6,
		func(t: float, w: float) -> float: return 0.82 + 0.2 * t - 0.05 * (1.0 - absf(w)))

## A dropped sheet: it never lies quite flat, one corner is turned over, and something is printed on it.
static func _paper() -> Mesh:
	const NX := 6; const NZ := 8
	var at := func(x: float, z: float) -> Vector3:
		var curl := 0.03 * pow(maxf(0.0, x + z * 0.6 - 0.05) / 0.12, 2.0)
		return Vector3(x, 0.003 + 0.004 * (1.0 + sin(x * 38.0 + z * 21.0)) + 0.006 * absf(z) / 0.12 + minf(curl, 0.035), z)
	var st := _tool(true)
	for i in NX:
		for j in NZ:
			var q: Array[Vector3] = []
			for e in [[0, 0], [1, 0], [0, 1], [1, 1]]: q.append(at.call(-0.09 + 0.18 * (i + e[0]) / NX, -0.12 + 0.24 * (j + e[1]) / NZ))
			_tri(st, q[0], q[1], q[2]); _tri(st, q[1], q[3], q[2])
	for r in 7:                 # a heading and six lines of text
		var z0 := -0.1 + 0.027 * r; var h := 0.013 if r == 0 else 0.005; var end := 0.02 if r == 0 else (0.03 if r == 6 else 0.062)
		var n := maxi(1, int((end + 0.07) / 0.03))
		for i in n:
			var x0 := lerpf(-0.07, end, float(i) / n); var x1 := lerpf(-0.07, end, float(i + 1) / n); var u := Vector3(0, 0.0014, 0)
			var a: Vector3 = at.call(x0, z0) + u; var b: Vector3 = at.call(x1, z0) + u; var c: Vector3 = at.call(x0, z0 + h) + u; var d: Vector3 = at.call(x1, z0 + h) + u
			_tri(st, a, b, c, 0.3 if r == 0 else 0.5); _tri(st, b, d, c, 0.3 if r == 0 else 0.5)
	return _done(st)

## A weed: blades that taper and hang over, dark at the root.
static func _tuft() -> Mesh:
	var g := RandomNumberGenerator.new(); g.seed = 77
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 15:
		var a := k * TAU / 15 + g.randf() * 0.5; var dir := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a))
		var h := g.randf_range(0.17, 0.36); var reach := g.randf_range(0.05, 0.15); var wide := g.randf_range(0.009, 0.014); var root := dir * g.randf_range(0.0, 0.03)
		var nrm := dir.lerp(Vector3.UP, 0.6).normalized()
		for i in 4:
			var t0 := i / 4.0; var t1 := (i + 1) / 4.0
			var p0 := root + dir * reach * t0 * t0 + Vector3.UP * h * (t0 - 0.22 * t0 * t0); var p1 := root + dir * reach * t1 * t1 + Vector3.UP * h * (t1 - 0.22 * t1 * t1)
			var w0 := side * wide * (1.0 - pow(t0, 1.6)); var w1 := side * wide * (1.0 - pow(t1, 1.6))
			var tris := [[p0 + w0, t0], [p0 - w0, t0], [p1 + w1, t1], [p0 - w0, t0], [p1 - w1, t1], [p1 + w1, t1]]
			for e in tris.slice(0, 3 if i == 3 else 6):                # the last piece runs out to a point
				var c: float = 0.5 + 0.62 * e[1]
				st.set_color(Color(c, c, c)); st.set_normal(nrm); st.add_vertex(e[0])
	return st.commit()

## A coil of laid rope: two and a half turns, the last one riding up on the others, ends cut.
static func _coil() -> Mesh:
	const N := 60; const R := 5
	var st := _tool(true)
	var ring := func(i: int, k: int) -> Array:
		var t := float(i) / N; var a := t * TAU * 2.6
		var turn := a / TAU
		var r := 0.225 - 0.028 * minf(turn, 1.9) + 0.004 * sin(a * 3.0)
		var y := -0.02 + 0.045 * smoothstep(1.7, 2.1, turn) + 0.004 * sin(a * 2.0 + 1.0)
		var c := Vector3(cos(a) * r, y, sin(a) * r); var out := Vector3(cos(a), 0, sin(a))
		var w := TAU * k / R; var lay := cos(3.0 * w - i * 2.05); var rr := 0.019 + 0.0035 * lay
		return [c + out * cos(w) * rr + Vector3.UP * sin(w) * rr * 1.5, 0.85 + 0.25 * lay]
	for i in N:
		for k in R:
			var q := [ring.call(i, k), ring.call(i + 1, k), ring.call(i, (k + 1) % R), ring.call(i + 1, (k + 1) % R)]
			for e in [0, 1, 2, 1, 3, 2]:
				var c: float = q[e][1]; st.set_color(Color(c, c, c)); st.add_vertex(q[e][0])
	return _done(st)
