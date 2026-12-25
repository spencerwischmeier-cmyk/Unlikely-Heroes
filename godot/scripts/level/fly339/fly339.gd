extends Node
## fly339 (H140, 2026-12-13): flying enemies never pass through things. Measured with fly339_log.gd (et-bot fights,
## paired with and without the flag, 3 runs a fight).
## ai212.fly_clear() steers a Tin Hornet round colliders on layer 1 only, and its line-of-sight check (before it asks
## for a shot) looks at layer 1 only. Much of what you see up at hornet height has no collider there: the terrace
## market's stalls and awnings (MarketTerrace / MarketBuildUpKit / TerraceLook, 1,017 frames inside and 75 passes in
## 3 runs of the terrace fight), the plaza antenna, flag poles and sign boards, the yard's containers, side-job pads on
## layer 3. So hornets flew through them and shot through them.
## This builds a light occupancy map of the still, visible level (VOX m cells kept as one 64-bit column mask per (x, z);
## cells from FLOOR_UP m over the ground under a piece, so floors and kerbs stay out). It is built in slices after the
## level's batcher is done, nearest Vesk first (the fight he is in is covered in about 7 s; usable while it builds).
## Then, through three lines in enemy_hornet.gd:
##   spot()   its circle point, turned along the circle (or a little up, down or closer) to the nearest spot that is
##            open in the map, clear of colliders and has a clear line to Vesk, when the point itself isn't (0.3 s)
##   steer()  before fly_clear: the same look-ahead (0.35 s, at least 1 m) against the map, taking the speed into a
##            blocked cell away and lifting it, and easing it out if it is inside one. fly_clear runs after it, so
##            nothing here can push a hornet into a real collider.
##   cover()  in its line-of-sight check: a layer-3 body that isn't a bot or a target (crane counterweight, hazard load)
##            counts as blocked. The map itself is not used there (see cover()).
## Thin long things (cables, bunting, strings, wires, ropes, flags) and see-through things are left out of the map.
## Speed, damage, counts and the shot timing are unchanged. PC only (Device.lite() leaves it out). `--no-fly339` off.
const F1132 := preload("res://scripts/level/f1132/f1132.gd")
const P496 := preload("res://scripts/level/perf496/perf496.gd")
const VOX := 0.75
const FLOOR_UP := 1.2        # m over a piece's lowest point before its cells count (floors, kerbs, low clutter out)
const R := 0.45              # the hornet's body, as clip231's skip rules and ai212's 0.55 ball are a little generous
const SLICE_US := 2500       # per frame while building
const SKIP_NAMES := ["grass", "lawn", "leaf", "decal", "puddle", "shadow", "glass", "beam", "fog", "dust", "mote", "rug",
	"mat_", "floor", "ground", "deck", "plank", "cable", "bunting", "string", "wire", "rope", "flag", "petal", "clump",
	"streak", "crack", "logo", "stain", "spark", "smoke", "cloud", "sky", "water", "light_cone", "halo"]
const SKIP_SHADERS := ["lawn", "grass", "leaf", "ground", "garden_surface", "deck_fill", "water", "cloud", "sky"]

const F968 := preload("res://scripts/level/f968/f968.gd")
static var me: Node = null
var cols := {}               # Vector2i(x, z) -> int: bit (y index + YOFF) set where a cell is taken
const YOFF := 16             # y index 0 is -12 m; 64 bits cover -12 m .. +36 m
var built := false
var queue: Array = []        # nodes to read
var todo: Array = []         # [mesh, transform, mesh aabb] to mark
var _sorted := false
var _n_todo := 0
var _faces := {}             # mesh -> its triangles while building
var _refs := {}              # mesh -> pieces of it still to mark
var _q := PhysicsRayQueryParameters3D.new()
var _cur: Array = []          # perf420: the piece whose triangles are being marked
const P420 := preload("res://scripts/level/perf420/perf420.gd")
const S427 := preload("res://scripts/level/spike427/spike427.gd")
const S438 := preload("res://scripts/level/spike438/spike438.gd")
var stats := { pieces = 0, cells = 0, steer = 0, out = 0, cover = 0, spot = 0, hold = 0, build_ms = 0.0 }
var _t0 := 0
var _started := false

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-fly339") and (not preload("res://scripts/device.gd").lite() or OS.get_cmdline_user_args().has("--fix354-pc"))   # (--fix354-pc: fix354's stills under xvfb)

func _ready() -> void:
	me = self; F968.clear()
	if OS.get_cmdline_user_args().has("--fly339-log"):
		get_tree().root.tree_exiting.connect(func(): print("[fly339] fix: %s" % str(stats)))

func _exit_tree() -> void:
	if _task != -1: _job.stop = true; WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if me == self: me = null

func _process(_dt: float) -> void:
	if not P496.LOG: _build(); return
	var t0 := Time.get_ticks_usec(); _build(); P496.spent("fly339 build", t0)

func _build() -> void:
	if built: set_process(false); return
	if not _started:
		var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
		if b != null and "done" in b and not b.done: return
		if Game.main == null: return
		_started = true; _t0 = Time.get_ticks_msec()
		queue = [Game.main]
		return
	var until := Time.get_ticks_usec() + SLICE_US
	# first gather the pieces (cheap), then mark them nearest Vesk first, so the fight he is in is covered at once
	while not queue.is_empty() and Time.get_ticks_usec() < until:
		_read(queue.pop_back())
	if not queue.is_empty(): return
	if not _sorted and S427.ON:
		if not _sort427(until): return
		_sorted = true; _n_todo = todo.size()
		return
	if not _sorted:
		_sorted = true
		_n_todo = todo.size()
		var pp: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
		todo.sort_custom(func(x, y): return (x[1] as Transform3D).origin.distance_squared_to(pp) > (y[1] as Transform3D).origin.distance_squared_to(pp))
		return
	if P496.THREAD:   # perf496: the triangles are marked on a worker thread
		if not _mark496(until): return
	if P420.ON:   # perf420: a big piece's triangles go over several frames, so the slice holds
		while (not todo.is_empty() or not _cur.is_empty()) and Time.get_ticks_usec() < until:
			if _cur.is_empty():
				var it: Array = todo.pop_back()
				_mark_begin(it[0], it[1], it[2])
			else: _mark_more(until)
			if _cur.is_empty() and stats.get("near_ms", 0) == 0 and todo.size() < _n_todo * 0.8: stats.near_ms = Time.get_ticks_msec() - _t0
		if not _cur.is_empty(): return
	while not todo.is_empty() and Time.get_ticks_usec() < until:
		var it: Array = todo.pop_back()
		_mark(it[0], it[1], it[2])
		if stats.get("near_ms", 0) == 0 and todo.size() < _n_todo * 0.8: stats.near_ms = Time.get_ticks_msec() - _t0   # the nearest fifth
	if todo.is_empty():
		built = true
		if P496.CHECK: P496.check("fly339 map (%d columns)" % cols.size(), cols == _cols_old)
		stats.cells = cols.size(); stats.build_ms = Time.get_ticks_msec() - _t0
		if _chk: print("[perf420-check] fly339 triangles %d, differing %d" % [chk.tris, chk.diff])
		if S438.CHECK or P496.CHECK:   # the finished map, to compare between a --no-spike438 run and a spike438 run
			var ks := cols.keys(); ks.sort()
			var h := 0
			for k in ks: h = hash([h, k, cols[k]])
			print("[spike438-check] fly339 map %d columns, hash %d" % [ks.size(), h])
		_faces.clear(); _refs.clear()

func _read(n) -> void:
	if not is_instance_valid(n): return
	if n.name == "SkyWorld" or n == Game.player or preload("res://scripts/level/fix354/fix354.gd").is_dodger(n): return   # (fix354: Dodger himself is no scenery)
	if n.is_in_group("bots") or n.is_in_group("citizens"): return
	if F1132.passing(n): return      # f1132: gone after the fight
	if n is CollisionObject3D and not (n is StaticBody3D): return    # things that move (react props, crates, bodies)
	if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"): return
	for c in n.get_children(): queue.append(c)
	if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree(): return
	if n is GPUParticles3D or n is CPUParticles3D or n is Label3D: return
	var g := n as GeometryInstance3D
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var mesh: Mesh = null
	var xfs: Array = []
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh; xfs = [g.global_transform]
		F968.flag(g)
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		var mm := (g as MultiMeshInstance3D).multimesh
		mesh = mm.mesh
		if mm.instance_count > 4000: return
		var kept = g.get_meta("xfs") if g.has_meta("xfs") else (g.get_meta("xforms") if g.has_meta("xforms") else null)
		if kept is Array:
			for xf in kept: if xf is Transform3D: xfs.append(g.global_transform * (xf as Transform3D))
		elif DisplayServer.get_name() != "headless":     # (the dummy renderer reads instances back as identity)
			for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count): xfs.append(g.global_transform * mm.get_instance_transform(i))
	if mesh == null or xfs.is_empty() or _skip(g, mesh): return
	var ab := mesh.get_aabb()
	if ab.size.length() > 400.0: return
	for xf: Transform3D in xfs:
		if absf(xf.basis.determinant()) < 1e-6: continue
		var gab := xf * ab
		if gab.size.y < FLOOR_UP * 0.5 and gab.position.y < 1.0: continue    # flat low things
		todo.append([mesh, xf, ab])
		_refs[mesh] = int(_refs.get(mesh, 0)) + 1

func _mark(mesh: Mesh, xf: Transform3D, ab: AABB) -> void:
	var gab := xf * ab
	var lo := gab.position.y + FLOOR_UP
	if maxf(gab.size.x, gab.size.z) < 8.0:
		# a piece standing on something (an awning on its posts, a sign over a stall): from FLOOR_UP over the ground
		# under it, not over its own lowest point, which may already be high up
		_q.from = gab.get_center() + Vector3(0, gab.size.y * 0.5 + 0.1, 0); _q.to = gab.get_center() - Vector3(0, 30, 0)
		_q.collision_mask = 1; _q.exclude = []; _q.collide_with_areas = false
		var hit := get_viewport().world_3d.direct_space_state.intersect_ray(_q)
		var gy: float = float(hit.position.y) if not hit.is_empty() and float(hit.position.y) < gab.position.y + 0.3 else gab.position.y
		lo = minf(lo, gy + FLOOR_UP)
	else: lo = preload("res://scripts/level/fix354/fix354.gd").floating_lo(self, gab, lo)   # fix354: a big canopy / roof hung over the ground is not a floor
	stats.pieces += 1
	if ab.size.x <= VOX * 2.0 and ab.size.y <= VOX * 3.0 and ab.size.z <= VOX * 2.0:
		_box(gab, lo); return
	var tris: PackedVector3Array = _faces.get(mesh, PackedVector3Array())
	if tris.is_empty():
		tris = preload("res://scripts/level/mem319/mem319.gd").faces(mesh)
		_faces[mesh] = tris
	for i in range(0, tris.size() - 2, 3):
		_tri(xf * tris[i], xf * tris[i + 1], xf * tris[i + 2], lo)
	_refs[mesh] = int(_refs.get(mesh, 1)) - 1
	if _refs[mesh] <= 0: _faces.erase(mesh); _refs.erase(mesh)     # (keep a mesh's triangles only while pieces of it are left)

## perf420: _mark in two parts. _mark_begin does the piece's floor ray and small boxes at once; a meshed piece's
## triangles (in world space) are left in _cur = [mesh, xf, triangles, next index, lo] for _mark_more, which stops when the
## slice is spent.
## where a piece's cells start: FLOOR_UP over the ground under it (see _mark)
func _lo(gab: AABB) -> float:
	var lo := gab.position.y + FLOOR_UP
	if maxf(gab.size.x, gab.size.z) >= 8.0: return preload("res://scripts/level/fix354/fix354.gd").floating_lo(self, gab, lo)
	_q.from = gab.get_center() + Vector3(0, gab.size.y * 0.5 + 0.1, 0); _q.to = gab.get_center() - Vector3(0, 30, 0)
	_q.collision_mask = 1; _q.exclude = []; _q.collide_with_areas = false
	var hit := get_viewport().world_3d.direct_space_state.intersect_ray(_q)
	var gy: float = float(hit.position.y) if not hit.is_empty() and float(hit.position.y) < gab.position.y + 0.3 else gab.position.y
	return minf(lo, gy + FLOOR_UP)

func _mark_begin(mesh: Mesh, xf: Transform3D, ab: AABB) -> void:
	var gab := xf * ab
	var lo := gab.position.y + FLOOR_UP
	if maxf(gab.size.x, gab.size.z) < 8.0:
		_q.from = gab.get_center() + Vector3(0, gab.size.y * 0.5 + 0.1, 0); _q.to = gab.get_center() - Vector3(0, 30, 0)
		_q.collision_mask = 1; _q.exclude = []; _q.collide_with_areas = false
		var hit := get_viewport().world_3d.direct_space_state.intersect_ray(_q)
		var gy: float = float(hit.position.y) if not hit.is_empty() and float(hit.position.y) < gab.position.y + 0.3 else gab.position.y
		lo = minf(lo, gy + FLOOR_UP)
	else: lo = preload("res://scripts/level/fix354/fix354.gd").floating_lo(self, gab, lo)
	stats.pieces += 1
	if ab.size.x <= VOX * 2.0 and ab.size.y <= VOX * 3.0 and ab.size.z <= VOX * 2.0:
		_box(gab, lo); return
	var tris: PackedVector3Array = _faces.get(mesh, PackedVector3Array())
	if tris.is_empty() and S427.ON:      # spike427: read a big mesh's triangles a slice at a time (_mark_more)
		_fs = [mesh, 0, 0, PackedVector3Array(), null, null, 0, 0]
		_cur = [mesh, xf, null, 0, lo, null]
		return
	if tris.is_empty():
		tris = preload("res://scripts/level/mem319/mem319.gd").faces(mesh)
		_faces[mesh] = tris
	_cur = [mesh, xf, xf * tris, 0, lo, tris]     # (the piece's triangles in world space, in one engine call)

func _mark_more(until: int) -> void:
	if _cur[2] == null:
		if not _faces_more(until): return
		var tris: PackedVector3Array = _fs[3]
		_fs = []
		_faces[_cur[0]] = tris
		_cur[2] = (_cur[1] as Transform3D) * tris; _cur[5] = tris
		if Time.get_ticks_usec() >= until: return
	var mesh: Mesh = _cur[0]; var wt: PackedVector3Array = _cur[2]
	var i: int = _cur[3]; var lo: float = _cur[4]
	var n := 0
	while i < wt.size() - 2:
		if _chk: _check(i, lo)
		else: _tri420(wt[i], wt[i + 1], wt[i + 2], lo)
		i += 3; n += 1
		if (S438.ON or n % 8 == 0) and Time.get_ticks_usec() >= until: _cur[3] = i; return   # spike438: every triangle (a big one is up to 820 samples)
	_cur = []
	_refs[mesh] = int(_refs.get(mesh, 1)) - 1
	if _refs[mesh] <= 0: _faces.erase(mesh); _refs.erase(mesh)

## perf496: the same pieces in the same nearest-first order, but only what needs the engine is done here (the floor ray, a
## mesh's arrays, once per mesh): the triangles of up to JOB_TRIS at a time are marked on a worker thread into a map of the
## job's own, which is then ORed into `cols`. Setting bits has no order, so the finished map is the same.
const JOB_TRIS := 4000
class Job extends RefCounted:
	var items: Array = []      # [box, lo] or [mesh id, its surfaces the first time (or null), transform, lo, last piece of it]
	var faces := {}            # mesh id -> its triangles: passed on from job to job, only the running one touches it
	var out := {}
	var stop := false
var _task := -1
var _job: Job = null
var _next: Array = []
var _next_tris := 0
var _tri_n := {}             # mesh id -> triangles, once its arrays were sent
var _w_faces := {}
var _mk: Array = []           # keys of the finished job still to be ORed in
var _mi := 0

## true when everything is in the map
func _mark496(until: int) -> bool:
	while true:
		while _mi < _mk.size():
			var k: Vector2i = _mk[_mi]
			cols[k] = int(cols.get(k, 0)) | int(_job.out[k])
			_mi += 1
			if _mi % 64 == 0 and Time.get_ticks_usec() >= until: return false
		if _task != -1 and WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task); _task = -1
			_mk = _job.out.keys(); _mi = 0
			continue
		while not todo.is_empty() and _next_tris < JOB_TRIS:
			_prep496(todo.pop_back())
			if stats.get("near_ms", 0) == 0 and todo.size() < _n_todo * 0.8: stats.near_ms = Time.get_ticks_msec() - _t0
			if Time.get_ticks_usec() >= until: break
		if _task == -1:
			if _next.is_empty(): _mk = []; _w_faces = {}; _job = null; return true
			_job = Job.new(); _job.items = _next; _job.faces = _w_faces
			_next = []; _next_tris = 0; _mk = []; _mi = 0
			_task = WorkerThreadPool.add_task(_run496.bind(_job), false, "fly339 map")
		return false
	return false

func _prep496(it: Array) -> void:
	var mesh: Mesh = it[0]; var xf: Transform3D = it[1]; var ab: AABB = it[2]
	if P496.CHECK: _old496(mesh, xf, ab)
	var gab := xf * ab
	var lo := _lo(gab)
	F968.piece(xf, ab, gab, lo - FLOOR_UP)     # f968: Dodger's list of small things
	stats.pieces += 1
	if ab.size.x <= VOX * 2.0 and ab.size.y <= VOX * 3.0 and ab.size.z <= VOX * 2.0:
		_next.append([gab, lo]); _next_tris += 20; return
	var id := mesh.get_instance_id()
	var raw: Variant = null
	if not _tri_n.has(id):
		raw = _raw496(mesh); var n := 0
		for s in raw: n += (s[1] if s[1] != null else s[0]).size() / 3
		_tri_n[id] = n
	_refs[mesh] = int(_refs.get(mesh, 1)) - 1
	var last: bool = _refs[mesh] <= 0
	if last: _refs.erase(mesh); _next_tris += int(_tri_n[id]); _tri_n.erase(id)
	else: _next_tris += int(_tri_n[id])
	_next.append([id, raw, xf, lo, last])

## `--perf496-check`: the piece marked the old way as well, into a map of its own, compared at the end
var _cols_old := {}
func _old496(mesh: Mesh, xf: Transform3D, ab: AABB) -> void:
	var keep := cols
	cols = _cols_old; stats.pieces -= 1
	_refs[mesh] = int(_refs.get(mesh, 0)) + 1      # (_mark takes it off again, or not for a small piece)
	var had := int(_refs[mesh])
	_mark(mesh, xf, ab)
	if int(_refs.get(mesh, 0)) == had: _refs[mesh] = had - 1
	_cols_old = cols; cols = keep

## the surfaces mem319.faces() reads: [vertices, indices or null] each
static func _raw496(mesh: Mesh) -> Array:
	var r: Array = []
	if mesh is PointMesh: return r
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var a := mesh.surface_get_arrays(s)
		if a.is_empty(): continue
		var idx = a[Mesh.ARRAY_INDEX]
		r.append([a[Mesh.ARRAY_VERTEX], idx if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0 else null])
	return r

## on the worker: packed arrays and numbers only, no nodes, no meshes
static func _run496(job: Job) -> void:
	for it: Array in job.items:
		if job.stop: return
		if it[0] is AABB: _box_into(job.out, it[0], it[1]); continue
		if it[1] != null: job.faces[it[0]] = _faces496(it[1])
		var wt: PackedVector3Array = (it[2] as Transform3D) * (job.faces[it[0]] as PackedVector3Array)
		var lo: float = it[3]
		for i in range(0, wt.size() - 2, 3): _tri_into(job.out, wt[i], wt[i + 1], wt[i + 2], lo)
		if it[4]: job.faces.erase(it[0])

static func _faces496(raw: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in raw:
		var v: PackedVector3Array = s[0]
		var base := out.size()
		if s[1] != null:
			var ix: PackedInt32Array = s[1]
			var n := ix.size() - ix.size() % 3
			out.resize(base + n)
			for i in n: out[base + i] = v[ix[i]].snappedf(0.0001)
		else:
			var n := v.size() - v.size() % 3
			out.resize(base + n)
			for i in n: out[base + i] = v[i].snappedf(0.0001)
	return out

## `--perf420-check`: every triangle marked both ways (_tri420 and the old _tri on the untransformed triangle) into
## maps of its own, compared, then the new one's cells kept. Prints the count at the end of the build.
var _chk := OS.get_cmdline_user_args().has("--perf420-check")
var chk := { tris = 0, diff = 0 }
func _check(i: int, lo: float) -> void:
	var keep := cols
	var xf: Transform3D = _cur[1]; var tris: PackedVector3Array = _cur[5]; var wt: PackedVector3Array = _cur[2]
	cols = {}; _tri420(wt[i], wt[i + 1], wt[i + 2], lo); var a := cols
	cols = {}; _tri(xf * tris[i], xf * tris[i + 1], xf * tris[i + 2], lo); var b := cols
	cols = keep
	chk.tris += 1
	if a != b: chk.diff += 1
	for k in a: cols[k] = int(cols.get(k, 0)) | int(a[k])

## perf420: _tri with _key / _put inlined, and a sample in the same cell as the one before it not written again
## (the same points, in the same order, by the same sums; setting a bit twice changes nothing)
func _tri420(a: Vector3, b: Vector3, c: Vector3, lo: float) -> void:
	_tri_into(cols, a, b, c, lo)

static func _tri_into(cols: Dictionary, a: Vector3, b: Vector3, c: Vector3, lo: float) -> void:
	if a.y < lo and b.y < lo and c.y < lo: return
	var l := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	var n := clampi(ceili(l / (VOX * 0.5)), 1, 40)
	var ab := b - a; var ac := c - a
	var lx := 0; var ly := -999999; var lz := 0
	for i in n + 1:
		var pa := a + ab * (float(i) / n)
		for j in n + 1 - i:
			var p := pa + ac * (float(j) / n)
			if p.y < lo: continue
			var x := floori(p.x / VOX); var y := floori(p.y / VOX); var z := floori(p.z / VOX)
			if y == ly and x == lx and z == lz: continue
			lx = x; ly = y; lz = z
			var bit := y + YOFF
			if bit < 0 or bit > 62: continue
			var col := Vector2i(x, z)
			cols[col] = int(cols.get(col, 0)) | (1 << bit)

## spike427: mem319.faces() (the same reads, the same snapping, in the same order) a slice at a time.
## _fs = [mesh, surface, index, out, vertices, indices or null, base, count]; true when the mesh is done
var _fs: Array = []
func _faces_more(until: int) -> bool:
	var mesh: Mesh = _fs[0]
	var out: PackedVector3Array = _fs[3]
	_fs[3] = PackedVector3Array()      # (one owner while it grows: no copy per slice)
	while int(_fs[1]) < mesh.get_surface_count():
		if _fs[4] == null:
			var s: int = _fs[1]
			if (mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES) or mesh is PointMesh:
				_fs[1] = s + 1; continue
			var a := mesh.surface_get_arrays(s)
			if a.is_empty(): _fs[1] = s + 1; continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx = a[Mesh.ARRAY_INDEX]
			var ix = idx if (idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0) else null
			var cnt: int = ((ix as PackedInt32Array).size() - (ix as PackedInt32Array).size() % 3) if ix != null else (v.size() - v.size() % 3)
			_fs[4] = v; _fs[5] = ix; _fs[6] = out.size(); _fs[7] = cnt; _fs[2] = 0
			out.resize(out.size() + cnt)
		var vv: PackedVector3Array = _fs[4]
		var base: int = _fs[6]; var n: int = _fs[7]; var i: int = _fs[2]
		if _fs[5] != null:
			var ixx: PackedInt32Array = _fs[5]
			while i < n:
				var e := mini(n, i + 2048)
				while i < e: out[base + i] = vv[ixx[i]].snappedf(0.0001); i += 1
				if i < n and Time.get_ticks_usec() >= until: _fs[2] = i; _fs[3] = out; return false
		else:
			while i < n:
				var e := mini(n, i + 2048)
				while i < e: out[base + i] = vv[i].snappedf(0.0001); i += 1
				if i < n and Time.get_ticks_usec() >= until: _fs[2] = i; _fs[3] = out; return false
		_fs[4] = null; _fs[5] = null; _fs[1] = int(_fs[1]) + 1
	_fs[3] = out
	if S427.CHECK: S427.check("fly339 faces", out == preload("res://scripts/level/mem319/mem319.gd").faces(mesh))
	return true

## spike427: the nearest-first order without a GDScript comparator: each piece's squared distance from Vesk (taken
## once, as before) is listed a slice at a time, the distances sorted natively, and the list rebuilt farthest first
## (pop_back takes the nearest). Pieces at exactly the same distance may come in another order among themselves.
var _sk := {}            # squared distance -> indices into todo
var _si := -1
var _spp := Vector3.ZERO
var _skeys := PackedFloat64Array()
var _sk_k := -1
var _sout: Array = []
func _sort427(until: int) -> bool:
	if _si < 0:
		_si = 0; _sk = {}
		_spp = Game.player.global_position if Game.player else Vector3.ZERO
	while _si < todo.size():
		var d: float = (todo[_si][1] as Transform3D).origin.distance_squared_to(_spp)
		var l = _sk.get(d)
		if l == null: _sk[d] = [_si]
		else: (l as Array).append(_si)
		_si += 1
		if _si % 256 == 0 and Time.get_ticks_usec() >= until: return false
	if _skeys.is_empty() and not _sk.is_empty():      # (the rebuild is a slice of its own, from the next frame)
		_skeys = PackedFloat64Array(_sk.keys()); _skeys.sort(); _sk_k = _skeys.size() - 1; _sout = []
		return false
	while _sk_k >= 0:
		for i in _sk[_skeys[_sk_k]]: _sout.append(todo[i])
		_sk_k -= 1
		if _sk_k % 128 == 0 and Time.get_ticks_usec() >= until: return false
	var out: Array = _sout
	if S427.CHECK:
		var ok := out.size() == todo.size()
		for k in range(1, out.size()):
			if (out[k][1] as Transform3D).origin.distance_squared_to(_spp) > (out[k - 1][1] as Transform3D).origin.distance_squared_to(_spp): ok = false; break
		S427.check("fly339 order", ok)
	todo = out; _sk = {}; _skeys = PackedFloat64Array(); _sout = []
	return true

func _skip(g: GeometryInstance3D, mesh: Mesh) -> bool:
	var nm := String(g.name).to_lower() + "|" + String(mesh.resource_name).to_lower() + "|" + String(g.get_parent().name).to_lower()
	for k in SKIP_NAMES: if nm.contains(k): return true
	var mats: Array = [g.material_override]
	for i in mesh.get_surface_count(): mats.append(mesh.surface_get_material(i))
	var solid := false       # f968: one see-through surface (a window, a lamp's glow) used to leave out the whole house
	for m in mats: if m != null and not (m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED): solid = F968.ON
	if g.material_override != null: solid = false
	for m in mats:
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			var f := String((m as ShaderMaterial).shader.resource_path).get_file()
			for k in SKIP_SHADERS: if f.contains(k): return true
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not solid: return true
	return false

static func _key(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / VOX), floori(p.y / VOX), floori(p.z / VOX))

func _put(k: Vector3i) -> void:
	var b := k.y + YOFF
	if b < 0 or b > 62: return
	var c := Vector2i(k.x, k.z)
	cols[c] = int(cols.get(c, 0)) | (1 << b)

func has(k: Vector3i) -> bool:
	var b := k.y + YOFF
	if b < 0 or b > 62: return false
	return (int(cols.get(Vector2i(k.x, k.z), 0)) >> b) & 1 == 1

func _box(b: AABB, lo: float) -> void:
	var a := _key(Vector3(b.position.x, maxf(b.position.y, lo), b.position.z)); var e := _key(b.end)
	if S438.ON:   # spike438: one OR of the box's y bits per column (a scaled-up small mesh can be 80,000 cells)
		if S438.CHECK:
			var keep := cols
			cols = {}; _box_cells(a, e); var old := cols
			cols = {}; _box_cols(a, e); var now := cols
			cols = keep
			S438.check("fly339 box", old == now and old.keys() == now.keys(), "%d columns" % now.size())
		_box_cols(a, e); return
	_box_cells(a, e)

static func _box_into(out: Dictionary, b: AABB, lo: float) -> void:
	_cols_into(out, _key(Vector3(b.position.x, maxf(b.position.y, lo), b.position.z)), _key(b.end))

func _box_cols(a: Vector3i, e: Vector3i) -> void: _cols_into(cols, a, e)

static func _cols_into(cols: Dictionary, a: Vector3i, e: Vector3i) -> void:
	var mask := 0
	for y in range(a.y, e.y + 1):
		var bit := y + YOFF
		if bit >= 0 and bit <= 62: mask |= 1 << bit
	if mask == 0: return
	for x in range(a.x, e.x + 1):
		for z in range(a.z, e.z + 1):
			var c := Vector2i(x, z)
			cols[c] = int(cols.get(c, 0)) | mask

func _box_cells(a: Vector3i, e: Vector3i) -> void:
	for x in range(a.x, e.x + 1):
		for y in range(a.y, e.y + 1):
			for z in range(a.z, e.z + 1): _put(Vector3i(x, y, z))

## mark the cells a triangle passes through (points on it no further apart than half a cell)
func _tri(a: Vector3, b: Vector3, c: Vector3, lo: float) -> void:
	if a.y < lo and b.y < lo and c.y < lo: return
	var l := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	var n := clampi(ceili(l / (VOX * 0.5)), 1, 40)
	for i in n + 1:
		for j in n + 1 - i:
			var u := float(i) / n; var v := float(j) / n
			var p := a + (b - a) * u + (c - a) * v
			if p.y >= lo: _put(_key(p))

# ---------------------------------------------------------------- queries
const O696 := preload("res://scripts/level/o696/o696.gd")
func blocked_at(p: Vector3, r: float) -> bool:
	if not O696.ON: return _blocked_old(p, r)
	var b := _blocked_new(p, r)
	if O696.CHECK: O696.note("map", b == _blocked_old(p, r), str(p))
	return b

## o696: the same seven points; the body is thinner than a cell, so most of them share the middle one's column
func _blocked_new(p: Vector3, r: float) -> bool:
	var y := floori(p.y / VOX) + YOFF
	var x := floori(p.x / VOX); var z := floori(p.z / VOX)
	var col: int = cols.get(Vector2i(x, z), 0)
	if col != 0:
		var y1 := floori((p.y - r) / VOX) + YOFF; var y2 := floori((p.y + r) / VOX) + YOFF
		if (y >= 0 and y <= 62 and (col >> y) & 1 == 1) or (y1 >= 0 and y1 <= 62 and (col >> y1) & 1 == 1) or (y2 >= 0 and y2 <= 62 and (col >> y2) & 1 == 1): return true
	if y < 0 or y > 62: return false
	var x1 := floori((p.x - r) / VOX); var x2 := floori((p.x + r) / VOX)
	if x1 != x and (int(cols.get(Vector2i(x1, z), 0)) >> y) & 1 == 1: return true
	if x2 != x and (int(cols.get(Vector2i(x2, z), 0)) >> y) & 1 == 1: return true
	var z1 := floori((p.z - r) / VOX); var z2 := floori((p.z + r) / VOX)
	if z1 != z and (int(cols.get(Vector2i(x, z1), 0)) >> y) & 1 == 1: return true
	return z2 != z and (int(cols.get(Vector2i(x, z2), 0)) >> y) & 1 == 1

func _blocked_old(p: Vector3, r: float) -> bool:
	if has(_key(p)): return true
	for o: Vector3 in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, r, 0), Vector3(0, -r, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		if has(_key(p + o)): return true
	return false

## open direction out of the map at p (the way with the fewest occupied cells, up first on a tie)
func _out_dir(p: Vector3) -> Vector3:
	var best := Vector3.UP; var bn := 99
	for d: Vector3 in [Vector3.UP, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0.7, 0.7, 0), Vector3(-0.7, 0.7, 0), Vector3(0, 0.7, 0.7), Vector3(0, 0.7, -0.7)]:
		var k := 0
		for s in [0.5, 1.0, 1.5, 2.0]: if has(_key(p + d * s)): k += 1
		if k < bn: bn = k; best = d
	return best

## the hornet's velocity after fly_clear, turned off visible things with no collider (see the top)
static func steer(h: Node3D, v: Vector3, dt: float) -> Vector3:
	if me == null or not me._sorted or h.get("dead"): return v    # (usable while it builds: the nearest pieces go first)
	var p := h.global_position
	if me.blocked_at(p, R * 0.6):
		var n: Vector3 = me._out_dir(p)
		# (the nudge moves it directly, past fly_clear's look-ahead: never into a collider; the speed still turns it)
		if not me._solid(h, p + n * maxf(4.0 * dt, 0.3)): h.global_position += n * 4.0 * dt
		var o1 := v.lerp(n * 6.0, 1.0 - exp(-10.0 * dt))
		if me._solid(h, p + o1 * 0.35): return v     # wedged by a collider that way: leave it to fly_clear
		me.stats.out += 1
		return o1
	var ahead := v * 0.35
	if ahead.length() < 1.0: ahead = (ahead.normalized() if ahead.length() > 0.01 else Vector3.ZERO) * 1.0
	if ahead == Vector3.ZERO: return v
	var steps := ceili(ahead.length() / 0.35)
	for i in range(1, steps + 1):
		var f := float(i) / steps
		var q := p + ahead * f
		if me.blocked_at(q, R) or (i == steps and me._hazard(h, q)):
			# away from the cells round the blocked point (their mean), never down, plus a climb like fly_clear
			var c: Vector3i = me._key(q)
			var push := Vector3.ZERO
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						if me.has(c + Vector3i(dx, dy, dz)): push -= Vector3(dx, dy, dz)
			push.y = maxf(push.y, 0.0)
			var n2 := push.normalized() if push.length() > 0.01 else -ahead.normalized()
			if n2.y < 0.0: n2.y = 0.0
			var into := v.dot(-n2)
			var out := v + n2 * maxf(0.0, into) * 1.1 + Vector3(0, 3.0, 0) * (1.0 - f)
			var o2 := v.lerp(out, 1.0 - exp(-14.0 * dt))
			if me._solid(h, p + o2 * 0.35): return v     # turning off the map would take it into a collider: fly_clear decides
			me.stats.steer += 1
			return o2
	return v

## its circle point, turned along the circle (and a little up or down) to the nearest spot that is open and has a clear
## line to Vesk, when the point itself is in the map or has no line (checked every 0.3 s; the turn is kept in between)
const TURNS := [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]
const LIFTS := [0.0, 1.0, -0.8, 2.0, -1.6]
const REACH := [1.0]         # its own circle only: a closer spot made the hornets easier to hit (review, paired runs)
static func spot(h: Node3D, want: Vector3, hp: Vector3, hero_c: Vector3) -> Vector3:
	if me == null or not me._sorted or h.get("dead"): return want
	var now := Time.get_ticks_msec()
	var keep: Array = h.get_meta("f339", [0.0, 0.0, 0, 1.0])
	if now - int(keep[2]) >= 300:
		keep = [0.0, 0.0, now, 1.0]
		var found := false
		for k in REACH:
			for lift in LIFTS:
				for turn in TURNS:
					var c := _turned(want, hp, turn, lift, k)
					if c.y < hp.y + 1.6 or me.blocked_at(c, R) or me._solid(h, c) or not me._clear(h, c, hero_c): continue
					keep = [turn, lift, now, k]; found = true; break
				if found: break
			if found: break
		if found and (keep[0] != 0.0 or keep[1] != 0.0 or keep[3] != 1.0): me.stats.spot += 1
		h.set_meta("f339", keep)
	return _turned(want, hp, keep[0], keep[1], keep[3])

static func _turned(want: Vector3, hp: Vector3, turn: float, lift: float, k := 1.0) -> Vector3:
	if turn == 0.0 and lift == 0.0 and k == 1.0: return want
	var o := want - hp
	var r := Vector3(o.x, 0, o.z).rotated(Vector3.UP, turn) * k
	return Vector3(hp.x + r.x, want.y + lift, hp.z + r.z)

var _ball: SphereShape3D
var _sq := PhysicsShapeQueryParameters3D.new()
## a collider on layer 1 where the spot is (fly_clear's 0.55 m ball)
func _solid(h: Node3D, c: Vector3) -> bool:
	if _ball == null: _ball = SphereShape3D.new(); _ball.radius = 0.55; _sq.shape = _ball
	_sq.collision_mask = 1
	_sq.transform = Transform3D(Basis(), c)
	_sq.exclude = [(h as CollisionObject3D).get_rid()] if h is CollisionObject3D else []
	return not h.get_world_3d().direct_space_state.intersect_shape(_sq, 1).is_empty()

## a layer-3 body that isn't a bot, target or crate where the hornet would be (side-job pads, crane hazard loads):
## fly_clear only knows layer 1
func _hazard(h: Node3D, c: Vector3) -> bool:
	if _ball == null: _ball = SphereShape3D.new(); _ball.radius = 0.55; _sq.shape = _ball
	_sq.transform = Transform3D(Basis(), c); _sq.collision_mask = 4
	_sq.exclude = [(h as CollisionObject3D).get_rid()] if h is CollisionObject3D else []
	var hit := false
	for r in h.get_world_3d().direct_space_state.intersect_shape(_sq, 6):
		var col = r.collider
		if col is Node and not (col is Area3D) and not (col as Node).is_in_group("bots") and not (col as Node).is_in_group("targets") and not (col as Node).is_in_group("crate") and not (col is CharacterBody3D):
			hit = true; break
	_sq.collision_mask = 1
	return hit

func _clear(h: Node3D, a: Vector3, b: Vector3) -> bool:
	var d := b - a
	var n := ceili(d.length() / (VOX * 0.5))
	for i in range(2, n - 1):
		if has(_key(a + d * (float(i) / n))): return false
	_q.from = a; _q.to = b; _q.collision_mask = 1; _q.collide_with_areas = false
	_q.exclude = [Game.player.get_rid()] if Game.player else []
	return h.get_world_3d().direct_space_state.intersect_ray(_q).is_empty()

## before it starts to aim: true (hold the shot, as for a blocked line) when the line to Vesk runs through scenery in the
## map: two cells in a row, more than 1.5 m from either end (so posts, lamps and sign edges, one cell thick, don't
## count, nor the stall right by Vesk). Its circle spot is looked for again at once.
static func hold(h: Node3D, hero_c: Vector3) -> bool:
	if me == null or not me._sorted: return false
	var a := h.global_position
	var d := hero_c - a
	var l := d.length()
	if l < 3.5: return false
	var step := VOX * 0.5
	var n := ceili(l / step)
	var run := 0
	for i in n:
		var x := float(i) * step
		if x < 1.5 or x > l - 1.5: run = 0; continue
		if me.has(me._key(a + d * (x / l))):
			run += 1
			if run >= 2:
				me.stats.hold += 1
				var keep: Array = h.get_meta("f339", [0.0, 0.0, 0, 1.0])
				keep[2] = 0; h.set_meta("f339", keep)
				return true
		else: run = 0
	return false

## true when the line from a to b crosses a layer-3 body that isn't a bot or a target (a crane counterweight, a hazard
## load): enemy shots fly through those, so it shouldn't shoot through them. (The map isn't used here: its cells make
## posts, lamps and sign edges 0.75 m thick, and in paired runs it halved the hornets' shots. The circle-point move in
## spot() is what finds it clear lines past the scenery.)
static func cover(h: Node3D, a: Vector3, b: Vector3) -> bool:
	if me == null or not me._sorted: return false
	var q: PhysicsRayQueryParameters3D = me._q
	q.from = a; q.to = b; q.collision_mask = 4; q.collide_with_areas = false
	var ex: Array = [Game.player.get_rid()] if Game.player else []
	if h is CollisionObject3D: ex.append((h as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := h.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.collider and not (hit.collider as Node).is_in_group("bots") and not (hit.collider as Node).is_in_group("targets"):
		me.stats.cover += 1
		return true
	return false
