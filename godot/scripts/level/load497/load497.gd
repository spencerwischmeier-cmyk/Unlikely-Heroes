extends RefCounted
## load497: the 1.2 s freeze just after the title comes up (`--no-load497` = the old way; `--load497-dump` prints every body).
## walk156 finds the flat tops of ~25 big props by reading every triangle of their meshes, all in one frame (the freighter
## alone took 0.6 s on the cloud box). The reading is plain arithmetic on the triangles, so it now runs on the engine's
## worker threads while the title draws; the ray checks and the bodies stay on the main thread, in the same order, with the
## prop's place as it was when the work was handed over. The merge of near patches started over from the first pair after
## every merge; it now goes back only to the pairs the merge changed (same pairs, same order, same result).
static var ON := not OS.get_cmdline_user_args().has("--no-load497")
static var DUMP := OS.get_cmdline_user_args().has("--load497-dump")

var jobs: Array = []        # [mesh index, transform]; results in `out`, by the same index
var out: Array = []
var _mesh_ix := {}          # mesh -> index (in this pass only)
var _surf: Array = []       # per mesh: its surfaces' [vertices, indices]
var _faces: Array = []      # per mesh: flat triangle list
var _task := -1

## main thread: note one prop (its mesh's arrays are read once however many copies there are)
func add(mesh: Mesh, xf: Transform3D) -> void:
	if not _mesh_ix.has(mesh):
		_mesh_ix[mesh] = _surf.size()
		var ss: Array = []
		for s in mesh.get_surface_count():
			if mesh is PointMesh or (mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES): continue
			var a := mesh.surface_get_arrays(s)
			if not a.is_empty(): ss.append([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX]])
		_surf.append(ss)
	jobs.append([_mesh_ix[mesh], xf])

## hand the work to the worker threads, wait for it without holding up a frame; false when `n` left the tree
func run(n: Node) -> bool:
	if jobs.is_empty(): return true
	const F := preload("res://scripts/level/o838/o838.gd")      # o838: said at once when `n` leaves, so finish() still runs when the game closes
	_faces.resize(_surf.size()); out.resize(jobs.size())
	for step: Array in [[_read, _surf.size()], [_find, jobs.size()]]:
		_task = WorkerThreadPool.add_group_task(preload("res://scripts/level/f1148/f1148.gd").first(StringName("load497" + str((step[0] as Callable).get_method())), step[0]), step[1], -1, false, "load497")
		while not WorkerThreadPool.is_group_task_completed(_task):
			if not await F.frame(n): finish(); return false
		finish()
	return true

## the engine wants every task waited for (also when the level goes mid-way)
func finish() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_group_task_completion(_task); _task = -1

func _read(i: int) -> void:
	var f := PackedVector3Array()
	for s: Array in _surf[i]:       # as mem319.faces()
		var v: PackedVector3Array = s[0]
		var base := f.size()
		if s[1] is PackedInt32Array and (s[1] as PackedInt32Array).size() > 0:
			var ix: PackedInt32Array = s[1]
			var n := ix.size() - ix.size() % 3
			f.resize(base + n)
			for k in n: f[base + k] = v[ix[k]].snappedf(0.0001)
		else:
			var n := v.size() - v.size() % 3
			f.resize(base + n)
			for k in n: f[base + k] = v[k].snappedf(0.0001)
	_faces[i] = f

func _find(i: int) -> void:
	var f: PackedVector3Array = _faces[jobs[i][0]]
	out[i] = [] if f.size() < 3 or f.size() > 60000 else merge(patches(f, jobs[i][1]))

## walk156's flat upward patches of a triangle list (on or off: the same code)
static func patches(f: PackedVector3Array, xf: Transform3D) -> Array:
	var lv := {}      # key -> Array of {lo, hi, a, ya}
	for i in range(0, f.size(), 3):
		var p0 := xf * f[i]; var p1 := xf * f[i + 1]; var p2 := xf * f[i + 2]
		var nr := (p1 - p0).cross(p2 - p0)
		var ar := nr.length() * 0.5
		if ar < 0.0001 or nr.normalized().y < 0.95: continue
		var cy := (p0.y + p1.y + p2.y) / 3.0
		var k := int(round(cy * 10.0))
		var lo := p0.min(p1).min(p2); var hi := p0.max(p1).max(p2)
		var rl: Array = lv.get_or_add(k, [])
		var hit := -1
		for j in rl.size():
			var r: Dictionary = rl[j]
			if lo.x <= r.hi.x + 0.05 and hi.x >= r.lo.x - 0.05 and lo.z <= r.hi.z + 0.05 and hi.z >= r.lo.z - 0.05:
				hit = j; break
		if hit < 0: rl.append({lo = lo, hi = hi, a = ar, ya = cy * ar})
		else:
			var r2: Dictionary = rl[hit]; r2.lo = r2.lo.min(lo); r2.hi = r2.hi.max(hi); r2.a += ar; r2.ya += cy * ar
	var rs: Array = []
	for k in lv:
		for r in lv[k]:
			r.y = r.ya / r.a; rs.append(r)
	return rs

## walk156's merge of patches at one spot within 0.45 m of each other in height
static func merge(rs: Array) -> Array:
	var i := 0
	while i < rs.size():
		var p: Dictionary = rs[i]
		var j := i + 1
		while j < rs.size():
			var q: Dictionary = rs[j]
			if not _near(p, q): j += 1; continue
			_join(p, q); rs.remove_at(j)
			# only p changed: an earlier patch may touch it now (the old loop's next find)
			var k := 0
			while k < i:
				if _near(rs[k], p):
					_join(rs[k], p); rs.remove_at(i)
					i = k; p = rs[i]; k = 0
				else: k += 1
			j = i + 1
		i += 1
	return rs

static func _near(p: Dictionary, q: Dictionary) -> bool:
	return absf(p.y - q.y) < 0.45 and p.lo.x <= q.hi.x and p.hi.x >= q.lo.x and p.lo.z <= q.hi.z and p.hi.z >= q.lo.z

static func _join(p: Dictionary, q: Dictionary) -> void:
	p.y = (p.y * p.a + q.y * q.a) / (p.a + q.a); p.a += q.a
	p.lo = p.lo.min(q.lo); p.hi = p.hi.max(q.hi)
