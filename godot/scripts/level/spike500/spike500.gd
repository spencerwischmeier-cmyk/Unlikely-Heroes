extends RefCounted
## spike500 (2026-12-22): hitches as Vesk moves from area to area. Seventeen checkpoints in turn, two runs: cam187 (the pass
## that hides what blocks the camera) was over 11 ms in one frame at 15 of them, on the cloud box. PC only, `--no-spike500`.
##   List     cam187's list of ~600 units, made in one frame every 2 s (6-19 ms): phase500 makes it a slice a frame. Here a
##            new list's boxes and its near units are worked out before it is swapped in, also a slice a frame.
##   Near     the units near the lens (perf193's and perf238's lists) were picked again 2-4 times a second in one frame
##            (2-5 ms). Now a slice a frame, begun early enough that the margins hold; a camera cut still picks at once.
##   Tris     the first ray at a big mesh sorted all its triangles in that frame (11-22 ms): a worker thread does it as
##            Vesk walks up. cam149 and cam269 take theirs from the same place
##   words    Snd reads its table of spoken lines as the level loads, not at the first line said (small; the first line's 20 ms was
##            lines210's search, see spike531)
## What cam187 does with a unit is untouched. `--spike500-check` looks every frame for a unit in reach of the lens that the near list doesn't have.
const S498 := preload("res://scripts/level/spike498/spike498.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const O898 := preload("res://scripts/level/o898/o898.gd")
const O636 := preload("res://scripts/level/o636/o636.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spike500") and S498.Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--spike500-check")

const PICK := 350        # us a frame for the near list
const AHEAD := 700       # us a frame for the boxes and near list of a list that is about to come in


## the units whose box, grown by what cam187 looks at plus MARGIN, holds the lens
class Near extends RefCounted:
	const EVERY := 250           # ms between two picks (perf193's own)
	const MARGIN := 12.0         # m on top of cam187's reach
	const EARLY := 2.0           # m the lens may move before the next pick begins,
	const LATE := 6.0            # and before it is made at once (a camera cut, a respawn)
	const WIDE := 30.0           # m: beyond this a unit's kept box is good enough to leave it out (perf238's coarse list)
	var list: Array = []
	var _next: Array = []
	var _src: Array = []         # the units being gone through
	var _b := 0                  # ahead(): boxes done
	var _i := -1                 # -1: no pick going on
	var _t := -100000
	var _way := 0.0              # o636: its `way` when the pick began
	var _at := Vector3.INF       # where the lens was when `list` was begun
	var _at2 := Vector3.INF

	## works through a list that is about to come in, a slice a frame: first the boxes nobody asked for yet, then which units
	## are near. True once cam187 can swap to it. (Done after the swap, its new units would be missing for those frames.)
	func ahead(units: Array, lens: Vector3, reach: float) -> bool:
		var end := Time.get_ticks_usec() + AHEAD
		while _b < units.size():
			var u: Dictionary = units[_b]
			_b += 1
			if u.has("_p193bx") or u.has("mm"): continue
			P193.unit_box(u)
			if Time.get_ticks_usec() >= end: return false
		if _i < 0 or _at2.distance_to(lens) > EARLY: _begin(units, lens)
		return _go(end, reach)

	func pick(units: Array, lens: Vector3, reach: float) -> Array:
		var now := Time.get_ticks_msec()
		var moved := _at.distance_to(lens) if _at.is_finite() else INF
		if moved > LATE:
			_begin(units, lens); _go(-1, reach)
			return list
		if _i < 0 and (now - _t > EVERY or moved > EARLY): _begin(units, lens)
		if _i >= 0: _go(Time.get_ticks_usec() + PICK, reach)
		return list

	func _begin(units: Array, lens: Vector3) -> void:
		_way = O636.way
		_i = 0; _t = Time.get_ticks_msec(); _at2 = lens; _next = []; _src = units.duplicate()

	## its kept box is from where it is now (a thrown crate crosses the arena between two looks)
	static func _still(u: Dictionary) -> bool:
		if u.has("mm") or not u.has("_p193xf"): return true
		var m = u.ms[0]
		return is_instance_valid(m) and m.is_inside_tree() and (m as Node3D).global_position == (u._p193xf as Transform3D).origin

	## on through the units until `end` (-1: to the last one)
	func _go(end: int, reach: float) -> bool:
		while _i < _src.size():
			var u: Dictionary = _src[_i]
			_i += 1
			if O636.ON and float(u.get("_o6n", 0.0)) > _way: continue      # o636: it can't be near yet
			var kept = u.get("_p193bx", u.get("box"))
			if kept is AABB and (kept as AABB).size != Vector3.ZERO and not (kept as AABB).grow(WIDE).has_point(_at2) and _still(u):
				if O636.ON and not u.has("_o6m"): u._o6n = _way + minf(O636.gap(kept, reach + MARGIN, _at2), O636.FAR)
				continue
			var bx := O898.kept(u) if O898.ON else AABB()      # o898: it is where it was
			if bx.size == Vector3.ZERO or u.get("box") != bx:
				bx = P193.unit_box(u)
				if O636.ON: O636.moved(u, bx)
				u.box = bx
			if bx.size != Vector3.ZERO and bx.grow(reach + MARGIN).has_point(_at2): _next.append(u)
			elif O636.ON and bx.size != Vector3.ZERO and not u.has("_o6m"): u._o6n = _way + minf(O636.gap(bx, reach + MARGIN, _at2), O636.FAR)
			if end >= 0 and Time.get_ticks_usec() >= end: return false
		_i = -1; list = _next; _next = []; _src = []; _at = _at2
		return true


## The triangles of a mesh, for the camera passes' ray tests. generate_triangle_mesh sorts them in the frame the first ray
## asks (11-22 ms for a big one). Here the units a few metres outside cam187's reach hand their meshes in: the frame only
## fetches the arrays, a worker thread does the rest. One that is asked for too early is made on the spot, as before.
class Tris extends RefCounted:
	const AHEAD := 4.0           # m outside a unit's reach
	const SMALL := 500           # triangles: not worth a thread
	# o718 (`--no-o718`): a set of triangles takes ~170 bytes a triangle, and hardly one in ten is ever asked for. One whose
	# units were all left behind some 20 s ago is let go. Its corner points stay (a tenth of that), so when Vesk comes back
	# the worker thread makes it again and nothing is read back from the graphics card. One a ray asked for stays.
	static var LETGO: bool = not OS.get_cmdline_user_args().has("--no-o718")
	const PASS := 5.0            # s between two looks at which units are still near,
	const PASSES := 4            # looks a set may be left behind for
	const LOOK := 30             # units a frame
	const LEFT := 6.0            # m beyond AHEAD that count as left behind
	var _near := {}              # mesh instance id -> the last look that had one of its units near
	var _pts := {}               # mesh instance id -> its surfaces' corner points and indices
	var _used := {}              # mesh instance id -> true
	var _look := 0
	var _wait := 0.0
	var _li := -1
	var _lu: Array = []
	var _go: Array = []          # ids to let go, two a frame
	var done := {}               # mesh instance id -> [mesh, TriangleMesh]
	var _seen := {}              # mesh instance id -> true
	var _queue: Array[Mesh] = []
	var _task := -1
	var _mesh: Mesh = null       # the one being made,
	var _arr: Array = []         # its surfaces,
	var _out: TriangleMesh = null
	var stats := { made = 0, tris = 0, asked = 0, used = 0, late = 0, gone = 0, again = 0 }

	func want(u: Dictionary) -> void:
		u._q500 = true
		for m in u.get("ms", []): if is_instance_valid(m) and m is MeshInstance3D: _add((m as MeshInstance3D).mesh)
		for e in u.get("mm", []): if is_instance_valid(e.n) and (e.n as MultiMeshInstance3D).multimesh != null: _add((e.n as MultiMeshInstance3D).multimesh.mesh)

	func _add(mesh: Mesh) -> void:
		if not (mesh is ArrayMesh): return
		var id := mesh.get_instance_id()
		if _seen.has(id):
			if _near.has(id): _near[id] = _look
			if LETGO and _pts.has(id) and not done.has(id) and mesh != _mesh and not _queue.has(mesh): _queue.append(mesh); stats.again += 1
			return
		_seen[id] = true
		var n := 0
		for s in mesh.get_surface_count():
			var am := mesh as ArrayMesh
			if am.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLE_STRIP: return     # (left to the engine)
			if am.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES: n += maxi(am.surface_get_array_index_len(s), am.surface_get_array_len(s) if am.surface_get_array_index_len(s) <= 0 else 0) / 3
		if n >= SMALL: _queue.append(mesh); stats.tris += n; _near[id] = _look

	## once a frame: one mesh handed over, one taken back
	func step() -> void:
		if _task != -1:
			if not WorkerThreadPool.is_task_completed(_task): return
			_finish()
		if _queue.is_empty(): return
		_mesh = _queue.pop_front()
		_arr = _pts.get(_mesh.get_instance_id(), [])
		if _arr.is_empty():
			for s in _mesh.get_surface_count():
				if (_mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
				var a := _mesh.surface_get_arrays(s)
				_arr.append([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX]])
			if LETGO: _pts[_mesh.get_instance_id()] = _arr
		_task = WorkerThreadPool.add_task(_make, false, "spike500 triangles")

	func _make() -> void:
		var f := PackedVector3Array()
		for a in _arr:
			var v: PackedVector3Array = a[0]
			if a[1] is PackedInt32Array and not (a[1] as PackedInt32Array).is_empty():
				var ix: PackedInt32Array = a[1]
				for i in ix.size() - ix.size() % 3: f.append(v[ix[i]].snappedf(0.0001))     # (snapped as the engine does)
			else:
				for i in v.size() - v.size() % 3: f.append(v[i].snappedf(0.0001))
		var tm := TriangleMesh.new()
		if not f.is_empty() and tm.create_from_faces(f): _out = tm

	func _finish() -> void:
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
		if _out != null: done[_mesh.get_instance_id()] = [_mesh, _out]; stats.made += 1
		_mesh = null; _arr = []; _out = null

	## null: not here, the caller makes it
	func of(mesh: Mesh) -> TriangleMesh:
		if _task != -1 and _mesh == mesh: _finish(); stats.late += 1     # half done already: quicker than starting over
		var e = done.get(mesh.get_instance_id())
		stats.asked += 1
		if e != null: stats.used += 1; _used[mesh.get_instance_id()] = true; _pts.erase(mesh.get_instance_id())
		return e[1] if e != null else null

	## o718, once a frame: which of cam187's units are still near, and the sets nobody has been near for a while
	func tidy(units: Array, lens: Vector3, near: float, dt: float) -> void:
		if not LETGO: return
		for k in 2:
			if _go.is_empty(): break
			var id: int = _go.pop_back()
			if _used.has(id) or _look - int(_near.get(id, 0)) < PASSES: continue
			if done.erase(id): stats.gone += 1
			if not is_instance_id_valid(id): _pts.erase(id); _near.erase(id); _seen.erase(id)
		if _li < 0:
			_wait += dt
			if _wait < PASS: return
			_wait = 0.0; _look += 1; _li = 0; _lu = units.duplicate()
		var to := mini(_li + LOOK, _lu.size())
		while _li < to:
			var u: Dictionary = _lu[_li]
			_li += 1
			if not u.has("_q500"): continue
			var bx = u.get("_p193bx", u.get("box"))
			if bx is AABB and (bx as AABB).grow(float(u.get("near", near)) + AHEAD + LEFT).has_point(lens): _touch(u)
			else: u.erase("_q500")      # handed in again when he comes back
		if _li < _lu.size(): return
		_li = -1; _lu = []
		_go = []
		for id in done: if not _used.has(id) and _look - int(_near.get(id, 0)) >= PASSES: _go.append(id)

	func _touch(u: Dictionary) -> void:
		for m in u.get("ms", []): if is_instance_valid(m) and m is MeshInstance3D and (m as MeshInstance3D).mesh != null: _mark((m as MeshInstance3D).mesh.get_instance_id())
		for e in u.get("mm", []): if is_instance_valid(e.n) and (e.n as MultiMeshInstance3D).multimesh != null and (e.n as MultiMeshInstance3D).multimesh.mesh != null: _mark((e.n as MultiMeshInstance3D).multimesh.mesh.get_instance_id())

	func _mark(id: int) -> void: if _near.has(id): _near[id] = _look

	func close() -> void:
		if _task != -1: _finish()
		_queue.clear(); done.clear(); _pts.clear(); _lu = []; _go = []

static var tris: Tris = null     # the running level's (cam187 makes and closes it)
static func tri(mesh: Mesh) -> TriangleMesh:
	var tm: TriangleMesh = tris.of(mesh) if tris != null and mesh != null else null
	if tm == null: return mesh.generate_triangle_mesh()
	if CHECK: check_tri(mesh, tm)
	return tm


# ------------------------------------------------------------------ check
static var checks := 0
static var diffs := 0
static var _hooked := false
static func check(what: String, same: bool) -> void:
	checks += 1
	if not same: diffs += 1; if diffs < 60: print("[spike500-check] DIFFERENT %s" % what)
	if not _hooked:
		_hooked = true
		(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(func(): print("[spike500-check] %d checks, %d differences" % [checks, diffs]))

static func check_near(list: Array, units: Array, lens: Vector3, near: float) -> void:
	var miss := ""
	for u in units:
		var bx := _box_now(u)
		if bx.size == Vector3.ZERO or not bx.grow(u.get("near", near)).has_point(lens): continue
		var got := false
		for v in list: if is_same(u, v): got = true; break
		if not got: miss += " " + String(u.name)
	check("near:" + miss, miss == "")

## unit_box without touching the kept box (so the check doesn't mend what it is looking for)
static func _box_now(u: Dictionary) -> AABB:
	if u.has("mm"): return u.box
	var box := AABB()
	for m in u.ms:
		if not is_instance_valid(m) or not m.is_inside_tree(): continue
		var bx: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		box = bx if box.size == Vector3.ZERO else box.merge(bx)
	return box

## the same rays against the engine's own triangles
static func check_tri(mesh: Mesh, tm: TriangleMesh) -> void:
	var g := mesh.generate_triangle_mesh()
	var b := mesh.get_aabb().grow(0.5)
	var bad := 0
	for i in 60:
		var o := b.position + b.size * Vector3(randf(), randf(), randf())
		var d := (b.position + b.size * Vector3(randf(), randf(), randf()) - o).normalized()
		var x := tm.intersect_ray(o, d)
		var y := g.intersect_ray(o, d) if g != null else {}
		if x.is_empty() != y.is_empty() or (not x.is_empty() and (x.position as Vector3).distance_to(y.position) > 0.001): bad += 1
	check("triangles of %s: %d of 60 rays" % [mesh.resource_path, bad], bad == 0)
