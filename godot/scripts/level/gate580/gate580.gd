extends RefCounted
## gate580 (`--no-gate580` = off; PC only, phones and the web keep the plain blocks): the entrance gate of the Market Terrace
## (terrace/terrace_layout.gd _market_terrace). Its two piers were bare blank blocks 5 m high that everybody walks between, on a
## block for a base with a slab for a cap, and the lanterns hung in the air under straight sticks.
## The piers have corner stones, worn plaster with brick showing through, a stepped base and cap; the lantern arms are bent iron
## with a wall plate and a link down to the lantern; the ends of the beam have a carved panel.
## Same places, sizes, colours, colliders and number of draws. The sign, lanterns and bunting are untouched.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gate580")
static var _made := {}

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

## one pier with its base, cap and lantern arm; `at` is its foot. TK is terrace/tkit.gd, `side` = +1/-1 the outer end of the beam
static func pier(TK, at: Vector3, side: float) -> void:
	if _made.is_empty(): _build()
	var xf := Transform3D(Basis.IDENTITY, at)
	TK.add(_made.shaft, _made.mat, xf)
	TK.add(_made.base, TK.mat("terracotta"), xf)
	TK.add(_made.cap, TK.mat("brass"), xf, false)
	TK.add(_made.arm, TK.mat("brass"), xf, false)
	TK.add(_made.panel, TK.mat("brass"), Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), at + Vector3(0, 5.75, side * 0.7)), false)

static func _build() -> void:
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/gate580/gate580.gdshader"); _made.mat = m
	# the shaft: plaster body, corner stones long and short in turn, 3 cm proud (vertex colour red = stone)
	var st := _tool()
	_box(st, Vector3(0, 2.6, 0), Vector3(1.16, 5.2, 1.16), 0.01, Color(0, 0, 0))
	var n := 10; var h := 4.4 / n
	for i in n:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var long := (i % 2 == 0) == (sx * sz > 0.0)
				var s := Vector3(0.36 if long else 0.24, h - 0.018, 0.24 if long else 0.36)
				_box(st, Vector3(sx * (0.615 - s.x * 0.5), 0.8 + h * (i + 0.5), sz * (0.615 - s.z * 0.5)), s, 0.018, Color(1, _h(i * 4 + (sx + 1.0) + (sz + 1.0) * 0.5), 0))
	_made.shaft = st.commit()
	st = _tool()
	_ring(st, [Vector2(0.75, 0.0), Vector2(0.75, 0.5), Vector2(0.735, 0.525), Vector2(0.70, 0.55), Vector2(0.69, 0.60), Vector2(0.67, 0.66), Vector2(0.655, 0.72), Vector2(0.655, 0.78), Vector2(0.64, 0.80), Vector2(0.5, 0.80)])
	_made.base = st.commit()
	st = _tool()
	_ring(st, [Vector2(0.5, 5.02), Vector2(0.63, 5.02), Vector2(0.645, 5.035), Vector2(0.645, 5.08), Vector2(0.63, 5.095), Vector2(0.625, 5.14), Vector2(0.645, 5.18), Vector2(0.69, 5.21), Vector2(0.705, 5.24), Vector2(0.725, 5.255), Vector2(0.725, 5.37), Vector2(0.71, 5.4), Vector2(0.5, 5.4)])
	_made.cap = st.commit()
	# the lantern's arm, out to x 0.9 (the lantern's middle), its top at 3.61
	st = _tool()
	_box(st, Vector3(0.625, 3.86, 0), Vector3(0.05, 0.5, 0.14), 0.012, Color.WHITE)
	_rod(st, [Vector3(0.63, 4.0, 0), Vector3(0.75, 4.03, 0), Vector3(0.87, 4.02, 0), Vector3(0.95, 3.98, 0), Vector3(0.97, 3.92, 0), Vector3(0.94, 3.87, 0), Vector3(0.9, 3.87, 0)], 0.02)
	_rod(st, [Vector3(0.63, 3.70, 0), Vector3(0.70, 3.72, 0), Vector3(0.755, 3.78, 0), Vector3(0.78, 3.86, 0), Vector3(0.77, 3.95, 0), Vector3(0.735, 3.975, 0), Vector3(0.71, 3.95, 0), Vector3(0.72, 3.92, 0)], 0.015)
	_rod(st, [Vector3(0.9, 3.88, 0), Vector3(0.9, 3.62, 0)], 0.011)
	for y: float in [3.68, 4.05]:
		_box(st, Vector3(0.655, y, 0), Vector3(0.02, 0.035, 0.035), 0.008, Color.WHITE)
	_made.arm = st.commit()
	# the beam's end: a raised frame and a diamond on both faces and on the end (the beam is 1 m thick, 0.7 high, and ends 0.0 m out)
	st = _tool()
	for s: float in [-1.0, 1.0]:
		_frame(st, Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.5, 0, -0.36)), 0.62, 0.5)
	_made.panel = st.commit()

# ------------------------------------------------------------------ shapes
static func _h(x: float) -> float: return fposmod(sin(x * 12.9898) * 43758.5453, 1.0)

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _face(st: SurfaceTool, p: Array, n: Vector3, c := Color.WHITE) -> void:
	for k in range(1, p.size() - 1):
		var tri := [p[0], p[k], p[k + 1]]
		if ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0]).dot(n) > 0.0: tri.reverse()      # front faces run clockwise
		for v: Vector3 in tri: st.set_color(c); st.set_normal(n); st.set_uv(Vector2(v.x + v.z, v.y)); st.add_vertex(v)

## a box with its edges cut off by `b`
static func _box(st: SurfaceTool, mid: Vector3, size: Vector3, b: float, c: Color) -> void:
	var h := size * 0.5; var i := h - Vector3.ONE * b
	for a in 3:
		var u := (a + 1) % 3; var w := (a + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[a] = s
			var q := []
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var v := Vector3.ZERO; v[a] = s * h[a]; v[u] = e.x * i[u]; v[w] = e.y * i[w]; q.append(mid + v)
			_face(st, q, n, c)
			for t: float in [-1.0, 1.0]:      # the cut edge between this face and the next axis
				var p := []
				for k: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]:
					var v := Vector3.ZERO; v[w] = k.y * i[w]
					v[a] = s * (h[a] if k.x == 0.0 else i[a]); v[u] = t * (i[u] if k.x == 0.0 else h[u]); p.append(mid + v)
				var m := Vector3.ZERO; m[a] = s; m[u] = t
				_face(st, p, m.normalized(), c)

## a square profile (half width, height) turned round the pier
static func _ring(st: SurfaceTool, prof: Array) -> void:
	for k in 4:
		var bs := Basis(Vector3.UP, k * PI * 0.5)
		for i in prof.size() - 1:
			var a: Vector2 = prof[i]; var b: Vector2 = prof[i + 1]
			if a.distance_to(b) < 0.001: continue
			var d := b - a; var n := bs * Vector3(d.y, -d.x, 0).normalized()
			_face(st, [bs * Vector3(a.x, a.y, -a.x), bs * Vector3(a.x, a.y, a.x), bs * Vector3(b.x, b.y, b.x), bs * Vector3(b.x, b.y, -b.x)], n)

static func _rod(st: SurfaceTool, path: Array, r: float) -> void:
	const N := 8
	var rings := []; var x := Vector3.ZERO
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if x == Vector3.ZERO: x = d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.BACK).normalized()
		x = (x - d * x.dot(d)).normalized(); var y := d.cross(x); var ring := []
		for k in N: ring.append(x * cos(k * TAU / N) + y * sin(k * TAU / N))
		rings.append(ring)
	for i in path.size() - 1:
		for k in N:
			var j := (k + 1) % N
			var tri := [[i, k], [i, j], [i + 1, j], [i, k], [i + 1, j], [i + 1, k]]
			for t in 2:
				var q := []
				for e in 3: var c: Array = tri[t * 3 + e]; q.append([path[c[0]] + rings[c[0]][c[1]] * r, rings[c[0]][c[1]]])
				if ((q[1][0] - q[0][0]) as Vector3).cross(q[2][0] - q[0][0]).dot(q[0][1]) > 0.0: q.reverse()
				for v in q: st.set_color(Color.WHITE); st.set_normal(v[1]); st.set_uv(Vector2.ZERO); st.add_vertex(v[0])
	for e: int in [0, path.size() - 1]:
		var n: Vector3 = (path[e] - path[1 if e == 0 else e - 1]).normalized()
		_face(st, rings[e].map(func(v): return path[e] + v * r), n)

## a raised frame w x h with a diamond in the middle, lying on the plane z = 0 of `xf`, facing +z
static func _frame(st: SurfaceTool, xf: Transform3D, w: float, h: float) -> void:
	var put := func(size: Vector3, at: Vector3, roll := 0.0) -> void:
		var one := _tool(); _box(one, Vector3.ZERO, size, 0.01, Color.WHITE)
		st.append_from(one.commit(), 0, xf * Transform3D(Basis(Vector3.BACK, roll), at))
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(w, 0.035, 0.03), Vector3(0, s * (h * 0.5 - 0.0175), 0.013))
		put.call(Vector3(0.035, h - 0.07, 0.03), Vector3(s * (w * 0.5 - 0.0175), 0, 0.013))
	put.call(Vector3(0.17, 0.17, 0.035), Vector3(0, 0, 0.012), PI * 0.25)
