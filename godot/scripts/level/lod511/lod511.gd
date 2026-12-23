extends RefCounted
## lod511 (2026-12-22): far versions for props whose parts are joined in code: the knocked-over things (layout/chaos.gd mesh_of) and
## the kits of the routes, docks, yard, mast (routes_look.gd kit) and market (market_look.gd kit). `--no-lod511` = off. PC only.
## A model file gets simpler versions for far away when it is imported; a mesh made in code has none and is drawn in full at
## 100 m. These props now have them too, made once while the level is built by the engine's own simplifier, and picked by the
## same rule (an error under the player's detail setting, 1 pixel on High). Up close nothing changes.
## A version that has lost more than a twentieth of the surface is left out, and all after it: that is how thin parts (handles,
## rails, bent bars) disappear, and it happens before the pixel rule notices.
const Device := preload("res://scripts/device.gd")
const G1028 := preload("res://scripts/level/g1028/g1028.gd")
const Flat := preload("res://scripts/level/g1028/g1028_flat.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-lod511")
static var KEEP := _keep()    # of each surface's area (`--lod511-keep=0.9` to compare, dev only)
const MIN_TRIS := 200         # a mesh lighter than this isn't worth it
static var made := {}          # instance ids of the meshes that got versions (for the checks)
static var stats := { meshes = 0, ms = 0.0 }

static func _keep() -> float:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lod511-keep="): return float(a.get_slice("=", 1))
	return 0.95

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

## Gives `m` far versions and returns it: the same object, filled again. The simplifying is done on a worker thread (lod511b, it was
## 0.3 s of the load on the main thread); lod511_settle.gd fills the mesh once that is done. Until then it is drawn in full.
static func far(m: ArrayMesh) -> ArrayMesh:
	if not on() or m == null or m.get_blend_shape_count() > 0: return m
	var t0 := Time.get_ticks_usec()
	var tris := 0
	var arrs: Array = []
	for i in m.get_surface_count():
		if m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: return m
		var a := m.surface_get_arrays(i)
		for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES]: if a[c] != null: return m
		tris += (a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX]).size() / 3
		arrs.append(a)
	if tris < MIN_TRIS: return m
	var job := { mesh = m, arrs = arrs, lods = [], any = false, task = -1, old = load("res://scripts/level/o612/o612.gd").old_of(m), o612 = load("res://scripts/level/o612/o612.gd") }   # o612
	if THREADED:
		job.task = WorkerThreadPool.add_task(_simplify.bind(job), false, "lod511")
		pending.append(job)
	else:
		_simplify(job); _fill(job)
	stats.meshes += 1; stats.ms += (Time.get_ticks_usec() - t0) / 1000.0
	return m

static var THREADED := not OS.get_cmdline_user_args().has("--no-lod511b")   # off = all on the main thread, as before
static var pending: Array = []        # jobs handed to the workers and not filled in yet

## on a worker thread: touches only its job's arrays
static func _simplify(job: Dictionary) -> void:
	var im := ImporterMesh.new()
	for a: Array in job.arrs:
		if a[Mesh.ARRAY_INDEX] == null:
			var s := SurfaceTool.new(); s.create_from_arrays(a); s.index(); a = s.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	for i in im.get_surface_count():
		var a: Array = im.get_surface_arrays(i)
		var full := area(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
		var lods := {}
		for l in im.get_surface_lod_count(i):
			var ix := im.get_surface_lod_indices(i, l)
			if area(a[Mesh.ARRAY_VERTEX], ix) < full * KEEP: break
			lods[im.get_surface_lod_size(i, l)] = ix; job.any = true
		if G1028.on(): Flat.mend(a, lods)      # g1028: a flat face stays flat when its rounded edges go
		if not job.old.is_empty(): job.o612.add_old(job.old, i, a, lods); job.any = true      # o612: the older model, further off
		job.arrs[i] = a; job.lods.append(lods)

## fills in the meshes whose far versions are ready, up to `us` microseconds of them; `all` waits for every one
static func settle(us := 1000, all := false) -> void:
	var t0 := Time.get_ticks_usec(); var k := 0
	while k < pending.size():
		var job: Dictionary = pending[k]
		if not all and not WorkerThreadPool.is_task_completed(job.task): k += 1; continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		pending.remove_at(k)
		_fill(job)
		if not all and Time.get_ticks_usec() - t0 > us: break
	stats.ms += (Time.get_ticks_usec() - t0) / 1000.0

static func _fill(job: Dictionary) -> void:
	var m: ArrayMesh = job.mesh
	if m.get_surface_count() == job.lods.size(): preload("res://scripts/level/g630/g630.gd").offer(m, job.arrs if job.any else [], job.lods if job.any else [])      # g630: thin rods stay a pixel wide
	if not job.any or m.get_surface_count() != job.lods.size(): return      # (somebody added to it meanwhile: it stays as it is)
	var keep: Array = []                 # materials and names as they are now, not as they were when it was handed over
	for i in job.lods.size(): keep.append([m.surface_get_material(i), m.surface_get_name(i), m.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES])
	m.clear_surfaces()                   # into the same mesh: draw506 knows a kit by the mesh it made
	for i in job.lods.size():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.arrs[i], [], job.lods[i], keep[i][2])
		m.surface_set_material(i, keep[i][0])
		if keep[i][1] != "": m.surface_set_name(i, keep[i][1])
	made[m.get_instance_id()] = true

static func area(v: PackedVector3Array, ix: PackedInt32Array) -> float:
	var s := 0.0
	for k in range(0, ix.size(), 3): s += (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]]).length()
	return s * 0.5
