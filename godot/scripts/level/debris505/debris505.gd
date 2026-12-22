extends RefCounted
## debris505 (`--no-debris505` leaves it out; PC only): the small hard parts of the bots were bare engine boxes: the kit
## bolted to them (the night shift's toolbox, the Plated Roller's brow and cheeks, antenna brackets), the panel that
## hangs off a battered bot and the hook block they are lowered on. Up close their edges were razor sharp and never
## caught the light. The boxes get a small rounded edge, the hanging panel is a bent sheet with bolts, the hook block has
## cheek plates and bolts. Same sizes, places, materials, counts and motion. Meshes are built once and shared; nothing
## here can be hit or stood on.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-debris505") and preload("res://scripts/device.gd").tier() == "pc"

static var _kept := {}      # size or name -> mesh

## A box of `sz` with rounded edges (54 to 60 vertices in all, no more surfaces than before).
static func box(sz: Vector3) -> Mesh:     # load614: kept on disk between launches
	if not _kept.has(sz): _kept[sz] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("d505 box " + preload("res://scripts/level/load614/load614_mesh.gd").hex([sz]), func() -> Mesh: return _box614(sz))
	return _kept[sz]
static func _box614(sz: Vector3) -> Mesh:
	if _kept.has(sz): return _kept[sz]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, sz, Transform3D.IDENTITY)
	return _done(sz, st)

static func _done(key: Variant, st: SurfaceTool) -> Mesh:
	st.index(); st.generate_tangents()
	var m := st.commit()
	_kept[key] = m
	return m

## `uv` is how much of the texture one box spans: 1 on plain paint, small on a bot's own skin (a whole skin squeezed
## onto a hand-sized panel read as noise).
static func _add_box(st: SurfaceTool, sz: Vector3, x: Transform3D, bev := -1.0, uv := 1.0) -> void:
	var h := sz * 0.5
	var b := bev if bev >= 0.0 else clampf(minf(sz.x, minf(sz.y, sz.z)) * 0.22, 0.003, 0.03)
	# corner point of the face looking along `ax` at the corner with signs `s`
	var p := func(s: Vector3, ax: int) -> Vector3:
		var v := (h - Vector3.ONE * b) * s
		v[ax] = h[ax] * s[ax]
		return v
	var n := func(s: Vector3, ax: int) -> Vector3:
		var v := Vector3.ZERO; v[ax] = s[ax]
		return v
	var tri := func(c: Array) -> void:      # c: three [corner signs, axis]; wound to face outwards
		var a: Vector3 = p.call(c[0][0], c[0][1]); var d: Vector3 = p.call(c[1][0], c[1][1]); var e: Vector3 = p.call(c[2][0], c[2][1])
		if (d - a).cross(e - a).dot(a + d + e) > 0.0: c = [c[0], c[2], c[1]]
		for k in c:
			var q: Vector3 = p.call(k[0], k[1])
			st.set_normal((x.basis * (n.call(k[0], k[1]) as Vector3)).normalized())
			st.set_uv(Vector2(0.5, 0.5) + Vector2(q.x / sz.x, q.z / maxf(sz.x, sz.z) * 0.5 - q.y / sz.y) * uv)
			st.add_vertex(x * q)
	for ax in 3:
		var u := (ax + 1) % 3; var w := (ax + 2) % 3
		for s1 in [-1.0, 1.0]:
			var c: Array = []
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s := Vector3.ZERO; s[ax] = s1; s[u] = q.x; s[w] = q.y
				c.append(s)
			tri.call([[c[0], ax], [c[1], ax], [c[2], ax]]); tri.call([[c[0], ax], [c[2], ax], [c[3], ax]])
			for s2 in [-1.0, 1.0]:          # the edge between faces u and w, running along ax
				if s1 < 0.0: continue
				for s3 in [-1.0, 1.0]:
					var a := Vector3.ZERO; a[ax] = -1.0; a[u] = s2; a[w] = s3
					var d := a; d[ax] = 1.0
					tri.call([[a, u], [d, u], [d, w]]); tri.call([[a, u], [d, w], [a, w]])
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz_ in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz_)
				tri.call([[s, 0], [s, 1], [s, 2]])

## A flat bolt head on the +Z side.
static func _add_bolt(st: SurfaceTool, at: Vector3, r: float, hi: float, toward := Vector3.BACK) -> void:
	var bs := Basis(Quaternion(Vector3.BACK, toward))
	for i in 6:
		var a0 := TAU * i / 6.0; var a1 := TAU * (i + 1) / 6.0
		var o0 := Vector3(cos(a0) * r, sin(a0) * r, 0); var o1 := Vector3(cos(a1) * r, sin(a1) * r, 0)
		var t0 := o0 * 0.8 + Vector3(0, 0, hi); var t1 := o1 * 0.8 + Vector3(0, 0, hi)
		for f in [[Vector3(0, 0, hi), t1, t0, Vector3.BACK], [t0, t1, o1, (o0 + o1).normalized()], [t0, o1, o0, (o0 + o1).normalized()]]:
			for k in 3:
				st.set_normal(bs * (f[3] as Vector3)); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(at + bs * (f[k] as Vector3))

## The torn-loose panel (0.24 x 0.2 x 0.035): two leaves folded along a crease, bolts along the hinge side.
static func panel(sz: Vector3) -> Mesh:     # load614: kept on disk between launches
	if not _kept.has("panel"): _kept["panel"] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("d505 panel " + preload("res://scripts/level/load614/load614_mesh.gd").hex([sz]), func() -> Mesh: return _panel614(sz))
	return _kept["panel"]
static func _panel614(sz: Vector3) -> Mesh:
	if _kept.has("panel"): return _kept["panel"]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t := sz.z * 0.45
	_add_box(st, Vector3(sz.x * 0.62, sz.y, t), Transform3D(Basis.IDENTITY, Vector3(-sz.x * 0.19, 0, 0)), -1.0, 0.09)
	_add_box(st, Vector3(sz.x * 0.44, sz.y * 0.9, t), Transform3D(Basis(Vector3.UP, -0.42), Vector3(sz.x * 0.29, -sz.y * 0.02, sz.z * 0.42)), -1.0, 0.09)
	_add_box(st, Vector3(sz.x * 0.05, sz.y * 0.84, t * 2.0), Transform3D(Basis.IDENTITY, Vector3(-sz.x * 0.02, 0, 0)), -1.0, 0.09)       # stiffening rib
	for y in [-0.34, 0.0, 0.34]: _add_bolt(st, Vector3(-sz.x * 0.41, sz.y * y, t * 0.5), 0.013, 0.008)
	return _done("panel", st)

## The hook block bots are lowered on (0.36 x 0.3 x 0.2): a body between two cheek plates, with an axle bolt.
static func block(sz: Vector3) -> Mesh:     # load614: kept on disk between launches
	if not _kept.has("block"): _kept["block"] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("d505 block " + preload("res://scripts/level/load614/load614_mesh.gd").hex([sz]), func() -> Mesh: return _block614(sz))
	return _kept["block"]
static func _block614(sz: Vector3) -> Mesh:
	if _kept.has("block"): return _kept["block"]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(sz.x * 0.86, sz.y * 0.9, sz.z * 0.62), Transform3D.IDENTITY, 0.03)
	for s in [-1.0, 1.0]:
		_add_box(st, Vector3(sz.x, sz.y, sz.z * 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 0, s * sz.z * 0.4)), 0.015)
		_add_bolt(st, Vector3(0, sz.y * 0.3, s * sz.z * 0.5), 0.034, 0.02, Vector3.BACK * s)
		for x in [-0.38, 0.38]:
			for y in [-0.36, 0.36]: _add_bolt(st, Vector3(sz.x * x, sz.y * y, s * sz.z * 0.5), 0.016, 0.012, Vector3.BACK * s)
	return _done("block", st)
