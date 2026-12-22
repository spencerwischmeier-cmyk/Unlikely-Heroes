extends SceneTree
## Bakes hoop502's props from the shipped models: godot --headless --path . -s res://scripts/level/hoop502/hoop502_bake.gd
## Run it again if a market .glb changes. `-- --list` only prints what it would turn.
const C := preload("res://scripts/level/hoop502/hoop502.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const HANDLES := ["mk_baskets", "mk_produce_table", "mk_stall_fruit", "mk_jars", "mk_house_c", "mk_house_d"]
## sacks lying on their side: foot, lean, height (art/market_kit.py); their neck and tie were left standing in the air
const LEAN := { "mk_sacks": [Vector3(-0.05, 0.08, 0.42), -1.35, 0.5], "mk_stall_collapsed": [Vector3(0.2, 0.1, 1.8), 1.4, 0.5],
	"mk_handcart_tipped": [Vector3(0.1, 0.1, 1.95), 1.45, 0.55] }

func _initialize() -> void:
	var list := OS.get_cmdline_user_args().has("--list")
	for k: String in C.MODELS:
		var m := C.mesh_of(k); var ch := {}; var did := {}
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s); var hit := false
			for part: PackedInt32Array in parts(a):
				var t := fix(k, a[Mesh.ARRAY_VERTEX], part)
				if t.is_empty(): continue
				did[t[0]] = int(did.get(t[0], 0)) + 1; hit = true
				move(a, part, t[1])
			if not hit: continue
			var n := ArrayMesh.new(); var was: Dictionary = m.get("_surfaces")[s]
			n.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, int(was.format) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			var now: Dictionary = n.get("_surfaces")[0]
			if int(was.format) != int(now.format) or was.vertex_data.size() != now.vertex_data.size() or was.get("uv_scale") != now.get("uv_scale"): print("  BAD surface ", s)
			ch[s] = [now.vertex_data, now.aabb]
		var r := Resource.new(); r.set_meta("print", C.print_of(m)); r.set_meta("surfaces", ch)
		print("%-20s %s %s" % [k, did, "" if list else error_string(ResourceSaver.save(r, C.DIR % k, ResourceSaver.FLAG_COMPRESS))])
	quit()

## [what, transform] for a part that stands wrong, or []
static func fix(k: String, v: PackedVector3Array, part: PackedInt32Array) -> Array:
	var b := AABB(v[part[0]], Vector3.ZERO)
	for i in part: b = b.expand(v[i])
	var c := b.get_center(); var e := b.size; var ax := e.min_axis_index()
	if LEAN.has(k):
		var l: Array = LEAN[k]; var d: Vector3 = c - l[0]
		if Vector2(d.x, d.z).length() < 0.02 and d.y > l[2] * 0.85 and e.y < 0.2:
			return ["neck", about(l[0], Basis(X, l[1])) * about(c, Basis(X, PI / 2) if ax == 2 else Basis.IDENTITY)]
	if k == "mk_barrel" and e.y > 0.75 and maxf(e.x, e.z) < 0.03: return ["stave line off", Transform3D(Basis.from_scale(Vector3.ZERO), c)]
	if k == "mk_lamp_post" and ax == 1 and e.y > 0.02 and absf(c.y - 3.32) < 0.03 and absf(c.x) > 0.15 and e.x > 0.12 and e.x < 0.25 and e.y < 0.04:
		return ["loose bracket off", Transform3D(Basis.from_scale(Vector3.ZERO), c)]
	var big := maxf(e.x, maxf(e.y, e.z))
	if e[ax] > 0.3 * big or e[ax] < 0.004: return []
	if ax == 2 and minf(e.x, e.y) > 0.9 * big:             # a whole ring standing upright, facing front
		var lo := INF; var hi := 0.0
		for i in part:
			var r := Vector2(v[i].x - c.x, v[i].y - c.y).length(); lo = minf(lo, r); hi = maxf(hi, r)
		if absf(hi - lo - e.z) > 0.35 * e.z: return []
		if big > 0.8: return ["wheel rim", about(c, Basis(Y, PI / 2))]
		if k == "mk_rug_rolls":                                  # the ties go round their own leaning roll
			var i := roundi((c.x + 0.8) / 0.38); var lean := 0.1 * (i - 2); var mid := 0.9 + (i % 3) * 0.1
			var to := Vector3(c.x - (c.y - mid) * tan(lean), c.y, c.z)
			return ["tie", Transform3D(Basis.IDENTITY, to) * Transform3D(Basis(Vector3.BACK, lean) * Basis(X, PI / 2), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c)]
		return ["ring", about(c, Basis(X, PI / 2))]
	if ax == 1 and k in HANDLES and part.size() > 60 and e.z > 0.4 * e.x and e.z < 0.7 * e.x:   # a half ring lying flat
		return ["arch", about(Vector3(c.x, c.y, b.position.z), Basis(X, -PI / 2))]
	return []

static func about(p: Vector3, r: Basis) -> Transform3D: return Transform3D(r, p - r * p)

static func move(a: Array, part: PackedInt32Array, t: Transform3D) -> void:
	var gone := absf(t.basis.determinant()) < 0.5
	var tg = a[Mesh.ARRAY_TANGENT]
	for i in part:
		if gone: a[Mesh.ARRAY_VERTEX][i] = t.origin; continue
		a[Mesh.ARRAY_VERTEX][i] = t * (a[Mesh.ARRAY_VERTEX][i] as Vector3)
		a[Mesh.ARRAY_NORMAL][i] = t.basis * (a[Mesh.ARRAY_NORMAL][i] as Vector3)
		if tg != null:
			var q := t.basis * Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])
			tg[i * 4] = q.x; tg[i * 4 + 1] = q.y; tg[i * 4 + 2] = q.z
	if tg != null: a[Mesh.ARRAY_TANGENT] = tg

## the surface's separate pieces, as lists of corners
static func parts(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var up := PackedInt32Array(); up.resize(v.size())
	for i in up.size(): up[i] = i
	var top := func(i: int) -> int:
		while up[i] != i: i = up[i]
		return i
	var at := {}
	for i in v.size():
		var q := Vector3i((v[i] * 5000.0).round())
		if at.has(q): up[top.call(i)] = top.call(at[q])
		else: at[q] = i
	for t in range(0, idx.size(), 3):
		up[top.call(idx[t])] = top.call(idx[t + 1]); up[top.call(idx[t + 1])] = top.call(idx[t + 2])
	var g := {}
	for i in v.size():
		var r: int = top.call(i)
		if not g.has(r): g[r] = PackedInt32Array()
		g[r].append(i)
	return g.values()
