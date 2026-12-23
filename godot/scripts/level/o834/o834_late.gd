extends Node
## o834b (`--no-o834b` = off, `--o834b-log`; PC only): lighter versions for the shapes made in code that nobody gave any. Some 40 close-up layers
## make their meshes themselves, and every one of those was drawn in full at any distance: 2.3 million triangles a view from 15 m on.
## Once the level has settled and lod500 is through, every mesh worth it (its triangles times its copies) goes through lod511's
## simplifier on a worker thread, one mesh a frame, and is filled in again as the same object with its versions. The near version, materials,
## places and shadows stay. Left alone: model files (the import has done what it can), meshes a script is still changing, shaders with
## values per node, bones, blend shapes and extra corner data.
## A MultiMesh's versions are picked without its copies' own scale, so a group whose mesh got versions here takes that scale as lod_bias.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
const O894 := preload("res://scripts/level/o894/shapes894.gd")      # o894: the engine's own round shapes too
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o834b") and not OS.get_cmdline_user_args().has("--no-o834")
const WORTH := 3000      # triangles x copies
const STILL := 6.0       # s a mesh must stay the same
var log_on := OS.get_cmdline_user_args().has("--o834b-log")
var t := 0.0
var done := false
var stats := { meshes = 0, versions = 0, groups = 0, moved = 0, own = 0, shapes = 0, worst_ms = 0.0 }
var given: Array = []      # the meshes that got versions (for the checks)
var _step := 0             # 0 wait, 1 walk, 2 wait for the still ones, 3 hand over and fill in
var _stack: Array = []     # node ids: nodes may go between frames
var _use := {}             # mesh id -> [copies, [node ids], mark]
var _todo: Array = []
var _jobs: Array = []
var _groups: Array = []    # [node id, waiting for its scale]
var _at := 0.0
var _lod500: Node = null

static func wanted() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

func _process(dt: float) -> void:
	t += dt
	if Game.level == null: return
	var t0 := Time.get_ticks_usec()
	match _step:
		0:
			if t < 30.0: return
			if _lod500 == null: _lod500 = Game.level.find_child("Lod500", true, false)
			if _lod500 != null and not _lod500.done and t < 120.0: return
			_step = 1; _stack = [Game.level.get_instance_id()]
		1:
			while not _stack.is_empty() and Time.get_ticks_usec() - t0 < 700: _look(instance_from_id(_stack.pop_back()))
			if _stack.is_empty():
				for id in _use: if _use[id][0] * _use[id][3] >= WORTH: _todo.append(id)
				_step = 2; _at = t + STILL
		2: if t >= _at: _step = 3
		3:
			if not _jobs.is_empty() and WorkerThreadPool.is_task_completed(_jobs[0].task):
				var j: Dictionary = _jobs.pop_front(); WorkerThreadPool.wait_for_task_completion(j.task); _fill(j)
			elif not _todo.is_empty() and _jobs.size() < 4: _hand(_todo.pop_back())
			elif not _groups.is_empty(): _scale(_groups.pop_back())
			elif _todo.is_empty() and _jobs.is_empty():
				done = true; _use.clear(); _seen.clear(); set_process(false)
				if log_on: print("[o834b] done at %.1f s: %s" % [t, str(stats)])
	stats.worst_ms = maxf(stats.worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)

func _exit_tree() -> void:      # nothing is left running when the level goes
	for j in _jobs: WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs.clear()

func _look(n: Object) -> void:
	if not n is Node: return
	for c in n.get_children(): _stack.append(c.get_instance_id())
	var m: Mesh = null; var k := 1
	if n is MeshInstance3D: m = n.mesh
	elif n is MultiMeshInstance3D and n.multimesh: m = n.multimesh.mesh; k = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
	if m == null or k == 0 or n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and not O894.ON or n is MeshInstance3D and n.skin != null: return
	var id := m.get_instance_id()
	if not _use.has(id):
		if not m is ArrayMesh:
			var s := O894.recipe(m) if O894.ON else []
			_use[id] = [0, [], hash(s), O894.count(s)] if not s.is_empty() else [0, [], 0, 0]
			if s.is_empty(): return
		elif m.resource_path.contains(".glb") or m.resource_path.contains(".gltf") or m.get_blend_shape_count() > 0 or L511.made.has(id): _use[id] = [0, [], 0, 0]; return
		else:
			var tr := 0
			for i in m.get_surface_count():
				if m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: tr = 0; break
				var x: int = m.surface_get_array_index_len(i); tr += (x if x > 0 else m.surface_get_array_len(i)) / 3
			_use[id] = [0, [], _mark(m), tr]
	_use[id][0] += k; _use[id][1].append(n.get_instance_id())

static func _mark(m: Mesh) -> int:
	if not m is ArrayMesh: return hash(O894.recipe(m))
	var a := [m.get_aabb(), m.get_surface_count()]
	for i in m.get_surface_count(): a.append(m.surface_get_array_len(i))
	return hash(a)

func _hand(id: int) -> void:
	var m := instance_from_id(id) as Mesh
	if m == null: return
	if _mark(m) != _use[id][2]: stats.moved += 1; return
	for nid in _use[id][1]:
		var n := instance_from_id(nid) as GeometryInstance3D
		if n and _own_values(n.material_override) or n is MeshInstance3D and n.mesh == m and range(n.get_surface_override_material_count()).any(func(i): return _own_values(n.get_surface_override_material(i))): stats.own += 1; return
	if not m is ArrayMesh:
		if _own_values(m.material): stats.own += 1; return
		var recipe := O894.recipe(m)
		var shape := { id = id, arrs = [], lods = [], any = false, task = -1, old = [] }
		shape.task = WorkerThreadPool.add_task(func() -> void: shape.arrs = [O894.make(recipe)]; L511._simplify(shape), false, "o894"); _jobs.append(shape); stats.meshes += 1
		return
	var arrs := []
	for i in m.get_surface_count():
		if not (RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []) as Array).is_empty(): return
		if _own_values(m.surface_get_material(i)): stats.own += 1; return
		var a: Array = m.surface_get_arrays(i)
		for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES]: if a[c] != null: return
		arrs.append(a)
	var job := { id = id, arrs = arrs, lods = [], any = false, task = -1, old = [] }
	job.task = WorkerThreadPool.add_task(L511._simplify.bind(job), false, "o834b"); _jobs.append(job); stats.meshes += 1

## a shader with values per node: they are handed out again when the mesh is filled in, and the engine can trip over that
var _seen := {}
func _own_values(m: Material) -> bool:
	while m:
		if m is ShaderMaterial and m.shader:
			var id: int = m.shader.get_instance_id()
			if not _seen.has(id): _seen[id] = m.shader.code.contains("instance uniform")
			if _seen[id]: return true
		m = m.next_pass
	return false

func _fill(j: Dictionary) -> void:
	var m := instance_from_id(j.id) as Mesh
	if m == null or not j.any or m.get_surface_count() != j.lods.size() or _mark(m) != _use[j.id][2]: return
	var own := []       # materials set on the nodes themselves go when their mesh is emptied
	for id in _use[j.id][1]:
		var n := instance_from_id(id) as GeometryInstance3D
		if n is MeshInstance3D and n.mesh == m:
			for i in n.get_surface_override_material_count(): if n.get_surface_override_material(i): own.append([n, i, n.get_surface_override_material(i)])
		elif n is MultiMeshInstance3D and n.lod_bias == 1.0: _groups.append(id)
	if m is PrimitiveMesh: O894.fill(m, j); stats.versions += 1; stats.shapes += 1; given.append(weakref(m)); return
	var keep := []; var box: AABB = m.custom_aabb; var sh: Mesh = m.shadow_mesh
	for i in j.lods.size(): keep.append([m.surface_get_material(i), m.surface_get_name(i), m.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES])
	m.clear_surfaces()
	for i in j.lods.size():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, j.arrs[i], [], j.lods[i], keep[i][2]); m.surface_set_material(i, keep[i][0])
		if keep[i][1] != "": m.surface_set_name(i, keep[i][1])
	m.custom_aabb = box; m.shadow_mesh = sh
	for e in own: e[0].set_surface_override_material(e[1], e[2])
	L511.made[j.id] = true; stats.versions += 1; given.append(weakref(m))

func _scale(id: int) -> void:
	var n := instance_from_id(id) as MultiMeshInstance3D
	if n == null or n.multimesh == null or n.multimesh.transform_format != MultiMesh.TRANSFORM_3D or n.multimesh.instance_count == 0: return
	var b := n.multimesh.buffer; var st := b.size() / n.multimesh.instance_count; var big := 0.0
	if st < 12: return      # (headless keeps no copies)
	for i in range(0, b.size(), st):
		for c in 3: big = maxf(big, b[i + c] * b[i + c] + b[i + 4 + c] * b[i + 4 + c] + b[i + 8 + c] * b[i + 8 + c])
	if big > 0.0: n.lod_bias = clampf(sqrt(big), 0.1, 16.0); stats.groups += 1
