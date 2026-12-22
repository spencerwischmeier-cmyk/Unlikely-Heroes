extends RefCounted
## spike500 (2026-12-22): hitches as Vesk moves from area to area. Seventeen checkpoints in turn, two runs: cam187 (the pass
## that hides what blocks the camera) was over 11 ms in one frame at 15 of them, on the cloud box. PC only, `--no-spike500`.
##   Refresh  cam187 rebuilt its list of ~600 units every 2 s in one frame (6-19 ms; over half of it cam331 asking every
##            child of the level for its name). The same list, in the same order, is now put together over ~15 frames and
##            swapped in when it is whole. New units have their boxes worked out before the swap. The first one after a
##            load is still built at once.
##   Near     the units near the lens (perf193's and perf238's lists) were picked again 2-4 times a second in one frame
##            (2-5 ms). Now a slice a frame, begun early enough that the margins hold; a camera cut still picks at once.
##   Tris     the first ray at a big mesh sorted all its triangles in that frame (11-22 ms): a worker thread does it as
##            Vesk walks up. cam149 and cam269 take theirs from the same place
##   words    Snd read its table of spoken lines (20 ms) when the first line was said: read as the level loads
## What cam187 does with a unit is untouched. `--spike500-check` compares each new list with one built the old way, and
## every frame looks for a unit in reach of the lens that the near list doesn't have.
const S498 := preload("res://scripts/level/spike498/spike498.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const C331 := preload("res://scripts/level/cam331/cam331.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spike500") and S498.Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--spike500-check")

const BUDGET := 700      # us a frame for the list
const PICK := 350        # us a frame for the near list


## cam187._refresh's list, a slice a frame
class Refresh extends RefCounted:
	var out: Array = []
	var steps: Array = []        # Callables; each gives true when it is finished
	var i := 0
	var _at := 0
	var _src: Array = []

	func add(f: Callable) -> void: steps.append(f)

	## true once `out` is whole
	func step() -> bool:
		var end := Time.get_ticks_usec() + BUDGET
		while steps.size() > 0:
			if steps[0].call(end): steps.pop_front(); _at = 0; _src = []
			if Time.get_ticks_usec() >= end: break
		return steps.is_empty()

	## cam331.units: the Gizmart keepers among the level's children, then the crates
	func keepers(end: int, L: Node) -> bool:
		if not C331.ON or L == null: return true
		if _at == 0: _src = L.get_children()
		while _at < _src.size():
			var k = _src[_at]
			_at += 1
			if is_instance_valid(k):
				var u := C331.keeper(k)
				if not u.is_empty(): out.append(u)
			if _at % 32 == 0 and Time.get_ticks_usec() >= end: return _at >= _src.size()
		return true

	var _keep := {}
	func crates(end: int, L: Node) -> bool:
		if not C331.ON or L == null: return true
		if _at == 0: _src = L.get_tree().get_nodes_in_group("crate"); _keep = {}
		while _at < _src.size():
			var c = _src[_at]
			_at += 1
			if is_instance_valid(c):
				var u := C331.crate(c, _keep)
				if not u.is_empty(): out.append(u)
			if Time.get_ticks_usec() >= end: return false
		if C331.P420.ON: C331._crates = _keep
		return true

	## cam146's blocks; `f` gives the unit of one
	func blocks(end: int, bl: Dictionary, f: Callable) -> bool:
		if _at == 0: _src = bl.keys()
		while _at < _src.size():
			var rid = _src[_at]
			_at += 1
			if bl.has(rid):
				var u: Dictionary = f.call(rid, bl[rid])
				if not u.is_empty(): out.append(u)
			if _at % 16 == 0 and Time.get_ticks_usec() >= end: return _at >= _src.size()
		return true

	## a unit's box is worked out the first time it is asked for: before the list is used, not all in one frame after
	func boxes(end: int, near: Near, lens: Callable, reach: float) -> bool:
		while _at < out.size():
			var u: Dictionary = out[_at]
			_at += 1
			if not u.has("_p193bx") and not u.has("mm"):
				P193.unit_box(u)
				if Time.get_ticks_usec() >= end: return false
		return near.ahead(end, out, lens.call(), reach)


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
	var _from: Array = []        # and the list they are from
	var _i := -1                 # -1: no pick going on
	var _t := -100000
	var _at := Vector3.INF       # where the lens was when `list` was begun
	var _at2 := Vector3.INF

	## picks from a list that is about to come in, a slice a frame; true once `take` can swap to it. (Picked after the
	## swap, its new units would be missing for the frames that takes.)
	func ahead(end: int, units: Array, lens: Vector3, reach: float) -> bool:
		if _i < 0 or not is_same(_from, units) or _at2.distance_to(lens) > EARLY: _begin(units, lens)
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
		_i = 0; _t = Time.get_ticks_msec(); _at2 = lens; _next = []; _from = units; _src = units.duplicate()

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
			var kept = u.get("_p193bx", u.get("box"))
			if kept is AABB and (kept as AABB).size != Vector3.ZERO and not (kept as AABB).grow(WIDE).has_point(_at2) and _still(u): continue
			var bx := P193.unit_box(u)
			u.box = bx
			if bx.size != Vector3.ZERO and bx.grow(reach + MARGIN).has_point(_at2): _next.append(u)
			if end >= 0 and Time.get_ticks_usec() >= end: return false
		_i = -1; list = _next; _next = []; _src = []; _from = []; _at = _at2
		return true


## The triangles of a mesh, for the camera passes' ray tests. generate_triangle_mesh sorts them in the frame the first ray
## asks (11-22 ms for a big one). Here the units a few metres outside cam187's reach hand their meshes in: the frame only
## fetches the arrays, a worker thread does the rest. One that is asked for too early is made on the spot, as before.
class Tris extends RefCounted:
	const AHEAD := 4.0           # m outside a unit's reach
	const SMALL := 500           # triangles: not worth a thread
	var done := {}               # mesh instance id -> [mesh, TriangleMesh]
	var _seen := {}              # mesh instance id -> true
	var _queue: Array[Mesh] = []
	var _task := -1
	var _mesh: Mesh = null       # the one being made,
	var _arr: Array = []         # its surfaces,
	var _out: TriangleMesh = null
	var stats := { made = 0, tris = 0, asked = 0, used = 0, late = 0 }

	func want(u: Dictionary) -> void:
		u._q500 = true
		for m in u.get("ms", []): if is_instance_valid(m) and m is MeshInstance3D: _add((m as MeshInstance3D).mesh)
		for e in u.get("mm", []): if is_instance_valid(e.n) and (e.n as MultiMeshInstance3D).multimesh != null: _add((e.n as MultiMeshInstance3D).multimesh.mesh)

	func _add(mesh: Mesh) -> void:
		if not (mesh is ArrayMesh) or _seen.has(mesh.get_instance_id()): return
		_seen[mesh.get_instance_id()] = true
		var n := 0
		for s in mesh.get_surface_count():
			var am := mesh as ArrayMesh
			if am.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLE_STRIP: return     # (left to the engine)
			if am.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES: n += maxi(am.surface_get_array_index_len(s), am.surface_get_array_len(s) if am.surface_get_array_index_len(s) <= 0 else 0) / 3
		if n >= SMALL: _queue.append(mesh); stats.tris += n

	## once a frame: one mesh handed over, one taken back
	func step() -> void:
		if _task != -1:
			if not WorkerThreadPool.is_task_completed(_task): return
			_finish()
		if _queue.is_empty(): return
		_mesh = _queue.pop_front()
		_arr = []
		for s in _mesh.get_surface_count():
			if (_mesh as ArrayMesh).surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES: _arr.append(_mesh.surface_get_arrays(s))
		_task = WorkerThreadPool.add_task(_make, false, "spike500 triangles")

	func _make() -> void:
		var f := PackedVector3Array()
		for a in _arr:
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if a[Mesh.ARRAY_INDEX] is PackedInt32Array and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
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
		if e != null: stats.used += 1
		return e[1] if e != null else null

	func close() -> void:
		if _task != -1: _finish()
		_queue.clear(); done.clear()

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

## the new list against one built at once now, unit by unit. cam220 lists what is within its NEAR_R of Vesk, and he has moved
## a little since the new list was begun: units on that far edge may differ, nothing within EDGE of him may.
const EDGE := 20.0
static func check_list(new: Array, old: Array) -> void:
	var at: Vector3 = Game.player.global_position if Game.player != null else Vector3.INF
	var bad := ""
	var crates := 0      # broken or dropped in those few frames
	for pair in [[old, new, "missing"], [new, old, "extra"]]:
		var have := {}
		for u in pair[1]: have[_id(u)] = true
		for u in pair[0]:
			if have.has(_id(u)): continue
			if String(u.name).begins_with("c220") and not _box_now(u).grow(EDGE).has_point(at): continue
			if String(u.name).begins_with("crate331") and crates < 4: crates += 1; continue
			bad += " %s %s" % [pair[2], u.name]
	check("list %d/%d:%s" % [new.size(), old.size(), bad.left(300)], bad == "")

static func _id(u: Dictionary) -> String:
	var ms: Array = u.get("ms", [])
	var mm: Array = u.get("mm", [])
	var first := 0
	if not ms.is_empty() and is_instance_valid(ms[0]): first = (ms[0] as Object).get_instance_id()
	elif not mm.is_empty() and is_instance_valid(mm[0].n): first = (mm[0].n as Object).get_instance_id() * 1000 + int(mm[0].i)
	return "%s %d" % [u.name, first]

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
