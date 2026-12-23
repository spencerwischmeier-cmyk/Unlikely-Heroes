extends RefCounted
## market547: the Market Terrace's and Roof Gardens' wall dressing (look46) on PC, `--no-market547` turns it off.
##  - It lies on the walls you see. look46 finds walls with physics rays, and a stall, a cart or a round house has a plain box
##    for a collider, so posters, pots, pipes and stains hung up to a metre from anything drawn. They are held back while
##    look46 builds (no random number is skipped, so everything else lands where it did; none of them has a collider), and
##    `Fit` puts them up over the next frames: stains are bent over the rock or wall behind them, posters, pipes, pots and lamps
##    are moved and tilted onto it, up to 0.7 m sideways. What has no drawn surface at all is left out.
##  - The goods strung along the stalls (cones, balls and discs) are chillies, garlic, fish, pans and herbs on one rope;
##    posters are paper; the barrels have staves and the sacks a tied neck.
const T530 := preload("res://scripts/level/trim530/trim530.gd")
const Bags := preload("res://scripts/level/bags514/bags514.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")
const Device := preload("res://scripts/device.gd")
const G1076 := preload("res://scripts/level/g1076/g1076.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-market547")
static var _jobs: Array = []          # pieces waiting for their wall: { T, at, flat, parts = [[mesh, material, place, colour, shadow]] }
static var _job = null
static var _late: Array = []          # shaped goods to add once their meshes are made

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

# ------------------------------------------------------------------ is there a wall?
static func begin() -> void:
	_jobs = []; _job = null; _late = []

static func later(add: Callable) -> void:
	_late.append(add)

## what look46 adds from here to let_go() is one piece on the wall T. `at`: points it touches the wall at (none for a stain);
## `flat`: it lies flat against it
static func hold(T: Transform3D, at: Array, flat := false) -> void:
	if on() and DisplayServer.get_name() != "headless": _job = { T = T, at = at, flat = flat, parts = [] }      # (headless has no mesh data to read)

static func take(mesh: Mesh, mat: Material, xf: Transform3D, col: Color, shadow: bool) -> bool:
	if _job == null: return false
	_job.parts.append([mesh, mat, xf, col, shadow]); return true

## g990: the piece in hand is not put up
static func drop() -> void: _job = null

static func let_go() -> void:
	if _job != null: _jobs.append(_job)
	_job = null

## `by`: the pass whose pieces these are (its _add and _flush put them up)
static func end(L: Node3D, root: Node3D, areas: Array, by := Fit.Look46) -> void:
	if _jobs.is_empty() and _late.is_empty(): return
	var f := Fit.new(); f.name = "Market547"; f.jobs = _jobs; f.late = _late; f.make = make_one if by == Fit.Look46 else (func() -> bool: return false); f.by = by; f.root = root; f.areas = areas
	_jobs = []; _late = []
	L.add_child(f)

## the next goods mesh that is not made yet, one a frame. false: all are there
static func make_one() -> bool:
	for w: Array in [["chillies", _chillies], ["garlic", _garlic], ["fish", _fish], ["pan", _pan], ["herbs", _herbs], ["cask", _cask], ["cask_hoops", _hoops], ["cask_lid", _lid], ["full_sack", _sack]]:
		if not T530._made.has(w[0]): T530._once(w[0], w[1]); return true
	return false

## puts the held pieces up: reads the drawn walls a little each frame, works out the places in a thread, then adds them
class Fit extends Node:
	const REACH := 0.6            # how far in front of or behind the collider's face a drawn wall is looked for
	const SLICE := 1500           # usec a frame
	const CELL := 24.0            # bent stains are joined per square of this size
	static var G961Log: bool = OS.get_cmdline_user_args().has("--g961-log")
	const Look46 := "res://scripts/level/look46/look46.gd"
	var jobs: Array = []
	var late: Array = []
	var make: Callable            # make_one
	var by := Look46              # g961: or look68
	var root: Node3D
	var areas: Array = []
	var stats := { stay = 0, move = 0, out = 0 }
	var _stage := 0
	var _i := 0
	var _task := -1
	var _nodes: Array = []
	var _near: Array = []         # [mesh id, its global transform, its box in the level grown by REACH]
	var _mesh := {}               # mesh id -> mesh
	var _need: Array = []
	var _raw := {}                # mesh id -> [[vertices, indices], ...]
	var _tri := {}                # mesh id -> TriangleMesh
	var _clear := {}              # g1076: ids of meshes that are glass all over
	var _pane := {}               # g1076: mesh id -> TriangleMesh of its glass
	var _solid: Array = []        # [mesh, material, place, colour, shadow] ready to add
	var _bent := {}               # material and square -> { mat, v, n, uv, c, i }
	var _frames := 0
	var panes := 0                # g1076: bits of stain left off windows
	var _slow := 0                # usec, the longest frame of its own

	func _ready() -> void:
		add_to_group(&"only_reads")            # o628: _nodes is every drawn piece of the level; without this the batcher took them all for movers and joined nothing
		if jobs.is_empty(): _stage = 4; return
		_nodes = get_parent().find_children("*", "GeometryInstance3D", true, false)

	func _exit_tree() -> void:
		if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

	func _process(_dt: float) -> void:
		var t := Time.get_ticks_usec()
		_step(t + SLICE)
		_frames += 1; _slow = maxi(_slow, Time.get_ticks_usec() - t)
		if _stage == 6: _tell(); queue_free()

	func _step(till: int) -> void:
		match _stage:
			0:
				while _i < _nodes.size() and Time.get_ticks_usec() < till:
					if is_instance_valid(_nodes[_i]): _look_at(_nodes[_i])
					_i += 1
				if _i >= _nodes.size(): _nodes = []; _i = 0; _stage = 1; _task = WorkerThreadPool.add_task(_pick)
			1, 3:
				if not WorkerThreadPool.is_task_completed(_task): return
				WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _stage += 1
			2:
				while _i < _need.size() and Time.get_ticks_usec() < till: _read(_need[_i]); _i += 1
				if _i >= _need.size(): _mesh = {}; _stage = 3; _task = WorkerThreadPool.add_task(_work)
			4: if not make.call(): _stage = 5
			5: _put_up(); _stage = 6

	func _look_at(g: GeometryInstance3D) -> void:
		if not g.is_visible_in_tree(): return
		if G1076.ON and g.material_override != null and G1076.glass(g.material_override):
			if g is MeshInstance3D and (g as MeshInstance3D).mesh: _clear[(g as MeshInstance3D).mesh.get_instance_id()] = true
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh: _clear[(g as MultiMeshInstance3D).multimesh.mesh.get_instance_id()] = true
		if g is MeshInstance3D and (g as MeshInstance3D).mesh: _stand((g as MeshInstance3D).mesh, g.global_transform)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm.transform_format != MultiMesh.TRANSFORM_3D: return
			for i in mm.instance_count: _stand(mm.mesh, g.global_transform * mm.get_instance_transform(i))

	func _stand(m: Mesh, t: Transform3D) -> void:
		if absf(t.basis.determinant()) < 1e-9: return
		var b := (t * m.get_aabb()).abs()
		if b.size.y < 0.5: return                       # floors, rugs, stains
		for a: Rect2 in areas:
			if a.intersects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z)):
				_near.append([m.get_instance_id(), t, b.grow(REACH)]); _mesh[m.get_instance_id()] = m; return

	func _pick() -> void:
		var want := {}
		for j in jobs:
			var b := AABB((j.parts[0][2] as Transform3D).origin, Vector3.ZERO)
			for p in j.parts: b = b.merge((p[2] as Transform3D) * (AABB(Vector3(-0.5, -1, 0), Vector3(1, 1, 0))))
			b = b.grow(0.8); var l := []
			for e in _near: if (e[2] as AABB).intersects(b): l.append(e); want[e[0]] = true
			j["near"] = l
		_need = want.keys()

	## (Mesh.get_faces() would keep a copy on every mesh for good, see mem319)
	func _read(id: int) -> void:
		var m: Mesh = _mesh[id]; var out := []
		for s in m.get_surface_count():
			if m is ArrayMesh and (m as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
			var ar := m.surface_get_arrays(s)
			if not ar.is_empty() and ar[Mesh.ARRAY_VERTEX] != null: out.append([ar[Mesh.ARRAY_VERTEX], ar[Mesh.ARRAY_INDEX], G1076.ON and (_clear.has(id) or G1076.glass(m.surface_get_material(s)))])
		_raw[id] = out

	# ---- in the thread
	func _work() -> void:
		for id in _raw:
			var f := PackedVector3Array(); var glass := PackedVector3Array()
			for r in _raw[id]:
				var v: PackedVector3Array = r[0]; var from := f.size()
				if r[1] == null: f.append_array(v)
				else:
					var ix: PackedInt32Array = r[1]; f.resize(from + ix.size())
					for i in ix.size(): f[from + i] = v[ix[i]]
				if r[2]: glass.append_array(f.slice(from))
			if f.is_empty(): continue
			var tm := TriangleMesh.new()
			if tm.create_from_faces(f): _tri[id] = tm
			if glass.is_empty(): continue
			var gm := TriangleMesh.new()
			if gm.create_from_faces(glass): _pane[id] = gm
		_raw = {}
		for j in jobs: _seat(j)
		_tri = {}; _pane = {}

	## how far the drawn wall stands out from the wall T at (x, y), INF when there is none
	func _depth(j: Dictionary, T: Transform3D, x: float, y: float) -> float: return _front(j, T, x, y, _tri)

	## g1076: is the wall drawn at (x, y), `z` out from T, a window? (some panes lie 8 mm before an older plate)
	func _on_pane(j: Dictionary, T: Transform3D, x: float, y: float, z: float) -> bool:
		if _pane.is_empty() or z == INF: return false
		var g := _front(j, T, x, y, _pane)
		return g != INF and g > z - 0.012

	func _front(j: Dictionary, T: Transform3D, x: float, y: float, tri: Dictionary) -> float:
		var mid := T * Vector3(x, y, 0); var n := T.basis.z.normalized() * REACH; var best := INF
		for e in j.near:
			if not tri.has(e[0]) or not (e[2] as AABB).has_point(mid): continue
			var h: Dictionary = (tri[e[0]] as TriangleMesh).intersect_segment((e[1] as Transform3D).affine_inverse() * (mid + n), (e[1] as Transform3D).affine_inverse() * (mid - n))
			if h.is_empty(): continue
			var z := ((e[1] as Transform3D) * (h.position as Vector3) - mid).dot(n) / REACH
			if best == INF or z > best: best = z                 # the face nearest to the viewer
		return best

	func _seat(j: Dictionary) -> void:
		var T: Transform3D = j.T; var back := T.affine_inverse(); var go = Transform3D()
		if not (j.at as Array).is_empty(): go = _place(j, T)
		if go == null: stats.out += 1; _where(j, "out", T); return
		var any := false; var moved: bool = (go as Transform3D) != Transform3D()
		for p in j.parts:
			var by: Transform3D = go
			if p[0] is PlaneMesh and not p[0] is QuadMesh: by = Transform3D(Basis(), Vector3((go as Transform3D).origin.x, 0, (go as Transform3D).origin.z))      # the wet patch stays on the floor
			var xf := T * by * back * (p[2] as Transform3D)
			if p[0] is QuadMesh:
				var how := _bend(j, T, xf, p[1], p[3])
				any = any or how > 0; moved = moved or how > 1
			else: _solid.append([p[0], p[1], xf, p[3], p[4]]); any = true
		var how2 := "out" if not any else ("move" if moved else "stay")
		stats[how2] += 1; _where(j, how2, T * (go as Transform3D))

	## `--g961-log`
	func _where(j: Dictionary, how: String, T: Transform3D) -> void:
		if j.has("tag") and G961Log: print("[g961] ", j.tag, " ", (j.T as Transform3D).origin.snappedf(0.01), " n ", (j.T as Transform3D).basis.z.snappedf(0.1), " ", how, " by ", (T.origin - (j.T as Transform3D).origin).snappedf(0.01), " parts ", j.parts.size(), " at ", (j.parts[0][2] as Transform3D).origin.snappedf(0.01))

	## the place of a stiff piece on its wall: slid sideways if it must, moved out or in, tilted with the wall. null: no wall
	func _place(j: Dictionary, T: Transform3D):
		var best = null; var least := INF
		for o: Vector2 in [Vector2.ZERO, Vector2(0.35, 0), Vector2(-0.35, 0), Vector2(0, -0.3), Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0.35, -0.3), Vector2(-0.35, -0.3)]:
			if o.y != 0.0 and not j.flat: continue
			var q: Array = []                                     # points that have a wall
			for a: Vector2 in j.at:
				var z := _depth(j, T, a.x + o.x, a.y + o.y)
				if z != INF: q.append(Vector3(a.x + o.x, a.y + o.y, z))
			if q.is_empty() or (j.flat and q.size() < j.at.size()): continue
			# the wall's lean: z = mid.z + kx (x - mid.x) + ky (y - mid.y)
			var mid := Vector3.ZERO
			for v: Vector3 in q: mid += v / q.size()
			var xx := 0.0; var yy := 0.0; var xz := 0.0; var yz := 0.0
			for v: Vector3 in q: var d := v - mid; xx += d.x * d.x; yy += d.y * d.y; xz += d.x * d.z; yz += d.y * d.z
			var kx := clampf(xz / xx, -0.7, 0.7) if xx > 0.001 and j.flat else 0.0; var ky := clampf(yz / yy, -0.7, 0.7) if yy > 0.001 and q.size() > 1 else 0.0
			if not j.flat: ky = clampf(ky, -0.12, 0.12)
			var rough := 0.0; var out := -INF
			for v: Vector3 in q:
				var e := v.z - (mid.z + kx * (v.x - mid.x) + ky * (v.y - mid.y)); rough = maxf(rough, absf(e)); out = maxf(out, e)
			var bad: float = rough + 0.12 * o.length() + 0.4 * (j.at.size() - q.size())
			if bad >= least: continue
			least = bad
			if o == Vector2.ZERO and absf(mid.z) < 0.02 and rough < 0.02 and absf(kx) < 0.03 and absf(ky) < 0.03: return Transform3D()
			var c := Vector3(mid.x, mid.y, mid.z + minf(out, 0.1))
			var from := Vector3(mid.x - o.x, mid.y - o.y, 0)
			best = Transform3D(Basis(Vector3.UP, -atan(kx)) * Basis(Vector3.RIGHT, atan(ky)), c) * Transform3D(Basis(), -from)
			if o == Vector2.ZERO and rough < 0.04 and q.size() == j.at.size(): break
		return best

	## a stain bent over what is behind it. 0: nothing there, 1: the wall was where it lay, 2: bent
	func _bend(j: Dictionary, T: Transform3D, xf: Transform3D, mat: Material, col: Color) -> int:
		var nx := clampi(ceili(xf.basis.x.length() / 0.2), 2, 14); var ny := clampi(ceili(xf.basis.y.length() / 0.2), 2, 20)
		var back := T.affine_inverse(); var P := PackedVector3Array(); var Z := PackedFloat32Array(); var flat := true; var on: Array[bool] = []
		for a in ny + 1:
			for b in nx + 1:
				var q := back * (xf * Vector3(float(b) / nx - 0.5, -float(a) / ny, 0))
				var z := _depth(j, T, q.x, q.y)
				if z == INF or absf(z) > 0.02: flat = false
				Z.append(z); P.append(Vector3(q.x, q.y, 0.0 if z == INF else z)); on.append(_on_pane(j, T, q.x, q.y, z))
		var at := xf.origin
		var key := "%d_%d_%d" % [mat.get_instance_id(), floori(at.x / CELL), floori(at.z / CELL)]
		if not _bent.has(key): _bent[key] = { mat = mat, v = PackedVector3Array(), n = PackedVector3Array(), uv = PackedVector2Array(), c = PackedColorArray(), i = PackedInt32Array() }
		var o: Dictionary = _bent[key]; var from: int = o.v.size(); var got := false
		var w := nx + 1
		for a in ny:
			for b in nx:
				var k := a * w + b; var lo := INF; var hi := -INF
				for m in [k, k + 1, k + w, k + w + 1]: lo = minf(lo, Z[m]); hi = maxf(hi, Z[m])
				if hi == INF or hi - lo > 0.3: continue                       # past the edge of the wall, or over a step
				if on[k] and on[k + 1] and on[k + w] and on[k + w + 1]: panes += 1; continue
				var c := (P[k] + P[k + w + 1]) * 0.5
				if not _pane.is_empty() and _on_pane(j, T, c.x, c.y, _depth(j, T, c.x, c.y)): panes += 1; continue
				got = true
				for m in [k, k + 1, k + w, k + 1, k + w + 1, k + w]: o.i.append(from + m)
		if not got: return 0
		for a in ny + 1:
			for b in nx + 1:
				var k := a * w + b
				var l := k - 1 if b > 0 and Z[k - 1] != INF else k; var r := k + 1 if b < nx and Z[k + 1] != INF else k
				var u := k - w if a > 0 and Z[k - w] != INF else k; var d := k + w if a < ny and Z[k + w] != INF else k
				var n := (P[r] - P[l]).cross(P[u] - P[d])
				n = Vector3(0, 0, 1) if n.length_squared() < 1e-9 or Z[k] == INF else n.normalized()
				if n.z < 0.0: n = -n
				o.v.append(T * (P[k] + n * 0.018)); o.n.append(T.basis * n); o.uv.append(Vector2(float(b) / nx, float(a) / ny)); o.c.append(Color(col, 0.0) if on[k] else col)
		return 1 if flat else 2

	# ---- back on the main thread
	func _put_up() -> void:
		if not is_instance_valid(root): return
		var L46: Script = load(by)
		for f: Callable in late: f.call()
		for p in _solid: L46._add(p[0], p[1], p[2], p[3], p[4])
		L46._flush(root)
		for k in _bent:
			var o: Dictionary = _bent[k]
			if o.i.is_empty(): continue
			var ar := []; ar.resize(Mesh.ARRAY_MAX)
			ar[Mesh.ARRAY_VERTEX] = o.v; ar[Mesh.ARRAY_NORMAL] = o.n; ar[Mesh.ARRAY_TEX_UV] = o.uv; ar[Mesh.ARRAY_COLOR] = o.c; ar[Mesh.ARRAY_INDEX] = o.i
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
			var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = o.mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 110.0; mi.visibility_range_end_margin = 8.0
			root.add_child(mi)

	func _tell() -> void:
		if G1076.LOG: print("[g1076] %d bits of stain kept off glass (%s)" % [panes, by.get_file()])
		if OS.get_cmdline_user_args().has("--look46-stats") or G961Log:
			print("[market547] of %d pieces %d stay, %d moved or bent onto the wall, %d left out; %d meshes read, %d nodes, up after %d frames, longest %.1f ms" % [jobs.size(), stats.stay, stats.move, stats.out, _need.size(), root.get_child_count(), _frames, _slow / 1000.0])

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
