extends Node
## g630: thin rods inside joined props stay whole lines under TAA on the PC (Forward+; phones and browsers unchanged).
## `--no-g630` = off, `--g630-log` prints what was done, `--g630-force` runs it on the compatibility renderer.
## Numbers and stills: manager/g630/report.md.
## aa280, img495 and img497 keep thin pieces a pixel wide, but only pieces that are a box or cylinder of their own. The
## shapes since 12-21 (post602's gantries, lamp601, gate599, posy596, tower593, wire606 and others) weld round tubes, bars
## and hoops of 1 to 8 cm into one mesh per prop, which no pass could see into: past 20 to 40 m they broke into dots.
## g630_thin.gd finds the rods in each mesh on a worker thread and notes the way out from their middle at every corner;
## the material's own shader then holds them at a pixel. Up close, in shadows and for colliders nothing changes.
## As in img495 the materials are swapped on the RenderingServer only, so scripts still read the originals.
const I496 := preload("res://scripts/level/img496/img496.gd")
const I497 := preload("res://scripts/level/img497/img497.gd")
const Thin := preload("res://scripts/level/g630/g630_thin.gd")
const Device := preload("res://scripts/device.gd")
const TAIL := """
	if (abs(PROJECTION_MATRIX[2][3]) > 0.5) VERTEX = g630_thin(VERTEX, CUSTOM0, MODEL_MATRIX, MODELVIEW_MATRIX, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
"""
static var _args := OS.get_cmdline_user_args()
static var log_on := _args.has("--g630-log")
var stats := {meshes = 0, surfaces = 0, corners = 0, ms = 0.0, worst = 0.0}
var left := {}                   # why a surface with rods was left alone -> how many
var _crisp: Node = null          # img496's shaders
var _own := false                # made here, not the level's
var _held := {}                  # material id -> ShaderMaterial or null
var _shaders := {}
var _undo := []                  # [mesh, surface, its own material]
var _keep := []

static func wanted() -> bool:
	if _args.has("--no-g630"): return false
	if _args.has("--g630-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

func _exit_tree() -> void:
	for e: Array in _undo: if (e[0] as Mesh).get_surface_count() > e[1]: RenderingServer.mesh_surface_set_material((e[0] as Mesh).get_rid(), e[1], (e[2] as Material).get_rid())
	_undo.clear()
	if _own and is_instance_valid(_crisp): _crisp.free()
	clear()
	# lod511_settle's _exit_tree runs after this one and hands over its last meshes (offer); on a quit nobody would wait for
	# those tasks, and the game then hung at exit. The root leaves the tree only on a quit: settle them there.
	var root := get_tree().root
	if not root.tree_exited.is_connected(Callable(get_script(), "clear")): root.tree_exited.connect(Callable(get_script(), "clear"))

# ------------------------------------------------------------------ one mesh
static var _jobs := {}           # mesh id -> {mesh, arrs, lods, found, task}: handed over while the level is built, until used
static var _rods := {}           # ids of the meshes filled in (they outlive a level)

## Called where a prop's joined mesh is made (lod511, routes_look, wire606), while its corners are still at hand: reading them
## back from the card later would stall a frame. The search runs on a worker. Returns the mesh.
static func offer(m: Mesh, arrs := [], lods := []) -> Mesh:
	var am := m as ArrayMesh
	if am == null or not wanted() or _jobs.has(am.get_instance_id()) or _rods.has(am.get_instance_id()): return m
	var job := {mesh = am, arrs = arrs, lods = lods, found = []}
	if arrs.is_empty() and not _read(job): return m
	for a: Array in job.arrs: if a[Mesh.ARRAY_CUSTOM0] != null or a[Mesh.ARRAY_BONES] != null: return m
	job.glow = []
	for i in mini(am.get_surface_count(), job.arrs.size()):
		var s := am.surface_get_material(i) as StandardMaterial3D
		if s and s.emission_enabled: job.glow.append(i)      # (glowing rods can't be redrawn either: see _drawable)
	job.task = WorkerThreadPool.add_task(_look.bind(job), false, "g630")
	_jobs[am.get_instance_id()] = job
	return m

static func _read(job: Dictionary) -> bool:
	var m: ArrayMesh = job.mesh
	if m.get_blend_shape_count() > 0: return false
	for i in m.get_surface_count():
		if m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: return false
		job.arrs.append(m.surface_get_arrays(i))
		var lods := {}
		for l: Dictionary in RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []):
			var raw: PackedByteArray = l.index_data; var ix := PackedInt32Array()
			if m.surface_get_array_len(i) > 65536: ix = raw.to_int32_array()
			else:
				ix.resize(raw.size() / 2)
				for k in ix.size(): ix[k] = raw.decode_u16(k * 2)
			lods[l.edge_length] = ix
		job.lods.append(lods)
	return true

## on a worker thread: touches only its job
static func _look(job: Dictionary) -> void:
	var glow := {}
	for i: int in job.glow: Thin.cells(job.arrs[i][Mesh.ARRAY_VERTEX], glow)
	for i in job.arrs.size():
		var a: Array = job.arrs[i]; var n: int = a[Mesh.ARRAY_VERTEX].size()
		job.found.append([] if i in job.glow else Thin.find(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(n)), glow))

## puts what was found into the mesh: the same object, filled again with its far versions and materials as they were
func fill(job: Dictionary) -> void:
	var m: ArrayMesh = job.mesh
	if job.found.all(func(f: Array) -> bool: return f.is_empty()): return
	if m.get_surface_count() != job.arrs.size(): left["changed since"] = int(left.get("changed since", 0)) + 1; return
	for i in job.arrs.size():
		if m.surface_get_array_len(i) != (job.arrs[i][Mesh.ARRAY_VERTEX] as PackedVector3Array).size(): left["changed since"] = int(left.get("changed since", 0)) + 1; return
	var was := []
	for i in m.get_surface_count(): was.append([m.surface_get_material(i), m.surface_get_name(i), m.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES])
	m.clear_surfaces()
	for i in was.size():
		var a: Array = job.arrs[i]; var flags: int = was[i][2]
		if not job.found[i].is_empty():
			a[Mesh.ARRAY_CUSTOM0] = job.found[i][0]; flags |= Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			stats.surfaces += 1; stats.corners += job.found[i][1]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], job.lods[i] if i < job.lods.size() else {}, flags)
		m.surface_set_material(i, was[i][0])
		if was[i][1] != "": m.surface_set_name(i, was[i][1])
	_rods[m.get_instance_id()] = true
	stats.meshes += 1

# ------------------------------------------------------------------ materials
func dress(g: GeometryInstance3D, m: ArrayMesh) -> void:
	if g.has_meta(&"draw498"): return                              # g1034: a batch's old shadow copy, emptied once draw498 joined the shadows: nothing to draw
	if g is MeshInstance3D and (g as MeshInstance3D).mesh != m: return      # it draws another mesh since it was listed (o1053's joined shadow copy)
	for i in m.get_surface_count():
		if m.surface_get_format(i) & Mesh.ARRAY_FORMAT_CUSTOM0 == 0: continue
		var src: Material = g.material_override
		if src == null and g is MeshInstance3D: src = (g as MeshInstance3D).get_active_material(i)
		if src == null: src = m.surface_get_material(i)
		var held := _hold(src, g)
		if _tell: _say(held if held != null else src, m, i, g)
		if held == null: continue
		if _tell: g.set_meta("g630_%d" % i, true)
		if g.material_override:
			if m.get_surface_count() == 1: RenderingServer.instance_geometry_set_material_override(g.get_instance(), held.get_rid())
			return
		if g is MeshInstance3D: RenderingServer.instance_set_surface_override_material(g.get_instance(), i, held.get_rid())
		else:                                                          # a MultiMesh has no override per surface
			RenderingServer.mesh_surface_set_material(m.get_rid(), i, held.get_rid()); _undo.append([m, i, src])

## `--warm500-log`: its scan can't see what is set on the RenderingServer, so the looks drawn from here on are listed in its form
static var _tell := _args.has("--warm500-log")
var _told := {}
func _say(d: Material, m: ArrayMesh, i: int, g: Node) -> void:
	var W := preload("res://scripts/level/warm500/warm500.gd")
	var k := "%s @%s" % [W.LOG.key(d), W.layout(m, i)]
	if not _told.has(k): _told[k] = true; print("[warm500] LATE %.1f s  %s  | rods %s | g630.gd" % [_t, k, g.name])

func _hold(src: Material, g: Node) -> ShaderMaterial:
	if src == null: return null
	var id := src.get_instance_id()
	if not _held.has(id):
		_held[id] = _made(src)
		if _held[id] == null: _keep.append(src)
	if _held[id] == null:
		var why := I496.odd(src) if src is StandardMaterial3D else "own shader"
		if log_on and src is StandardMaterial3D: print("[g630] left alone: %s, %s; detail %s blend %d uv %d mask %s, normal %s, rim %s coat %s ao %s next %s" % [src.resource_name, why, src.detail_enabled, src.detail_blend_mode, src.detail_uv_layer, src.detail_mask, src.normal_enabled, src.rim_enabled, src.clearcoat_enabled, src.ao_enabled, src.next_pass])
		if src is StandardMaterial3D and src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: why = "see-through"
		left[why] = int(left.get(why, 0)) + 1
	return _held[id]

func _made(src: Material) -> ShaderMaterial:
	if src is StandardMaterial3D:
		if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or not _drawable(src): return null
		if _crisp == null: _crisp = I496.new(); _own = true
		var m: ShaderMaterial = _crisp.plain(src, null)
		for k: String in _crisp._mats: if k.begins_with("%d|" % src.get_instance_id()) and _crisp._mats[k]: m = _crisp._mats[k].duplicate()     # with its close-up layer
		m.shader = _with_rods(m.shader.code)
		return m
	var sm := src as ShaderMaterial
	if sm == null or sm.shader == null: return null
	var sh := _with_rods(sm.shader.code)
	if sh == null: return null
	var c := sm.duplicate() as ShaderMaterial
	c.shader = sh
	for u in sm.shader.get_shader_uniform_list(): c.set_shader_parameter(u.name, sm.get_shader_parameter(u.name))
	return c

## what img497 can draw, and clearcoat paint
static func _drawable(s: StandardMaterial3D) -> bool:
	if not s.clearcoat_enabled: return I497._drawable(s)
	if s.clearcoat_texture: return false
	var bare := s.duplicate() as StandardMaterial3D; bare.clearcoat_enabled = false
	return I497._drawable(bare)

func _with_rods(code: String) -> Shader:
	var h := code.hash()
	if _shaders.has(h): return _shaders[h]
	_shaders[h] = null
	var out := ""
	if code.contains(I496.CODE): out = code.replace("#include", "#define RODS\n#include")
	else:
		var at := code.find("void vertex()")
		if at < 0: at = code.find("void fragment()"); code = code.substr(0, at) + "void vertex() {\n}\n" + code.substr(at) if at >= 0 else code
		if at < 0 or code.contains("g630_thin") or code.contains("CUSTOM0") or code.substr(at).contains("MODELVIEW_MATRIX ="): return null
		var depth := 0
		for i in range(code.find("{", at), code.length()):
			if code[i] == "{": depth += 1
			elif code[i] == "}":
				depth -= 1
				if depth == 0: out = code.substr(0, at) + "#include \"res://scripts/level/g630/g630_thin.gdshaderinc\"\n" + code.substr(at, i - at) + TAIL + code.substr(i); break
	if out == "": return null
	var sh := Shader.new(); sh.code = out; _shaders[h] = sh
	return sh

# ------------------------------------------------------------------ the level
var _t := 0.0
var _stack: Array[int] = []
var _users := {}                 # mesh id -> [mesh, ids of what draws it]
var _stage := 0

## after the other line passes (img495, img497, img496); then one mesh a frame at most
func _process(dt: float) -> void:
	_t += dt
	var t0 := Time.get_ticks_usec()
	if _stage == 0:
		var i496 := get_parent().get_node_or_null("Img496")
		if _t < 6.0 or (_t < 200.0 and i496 != null and i496.is_processing()): return
		_crisp = i496; _stack = [get_parent().get_instance_id()]; _stage = 1
	elif _stage == 1:
		while not _stack.is_empty() and Time.get_ticks_usec() - t0 < 1000:
			var n := instance_from_id(_stack.pop_back()) as Node
			if n == null: continue
			for c in n.get_children(): _stack.append(c.get_instance_id())
			var m := mesh_of(n)
			if m == null or not (_jobs.has(m.get_instance_id()) or _rods.has(m.get_instance_id())): continue
			if not _users.has(m.get_instance_id()): _users[m.get_instance_id()] = [m]
			_users[m.get_instance_id()].append(n.get_instance_id())
		if _stack.is_empty(): _stage = 2
	elif not _users.is_empty():
		var id: int = _users.keys()[0]
		if _jobs.has(id) and not WorkerThreadPool.is_task_completed(_jobs[id].task): return
		var u: Array = _users[id]; _users.erase(id)
		_finish(id)
		for k in range(1, u.size()):
			var g := instance_from_id(u[k]) as GeometryInstance3D
			if g and g.is_inside_tree(): dress(g, u[0])
	else:
		set_process(false); clear()
		if log_on: print("[g630] done at %.0f s: %s; left alone %s" % [_t, stats, left])
	stats.ms += (Time.get_ticks_usec() - t0) / 1000.0
	stats.worst = maxf(stats.worst, (Time.get_ticks_usec() - t0) / 1000.0)

func _finish(id: int) -> void:
	if not _jobs.has(id): return
	var job: Dictionary = _jobs[id]; _jobs.erase(id)
	WorkerThreadPool.wait_for_task_completion(job.task)
	fill(job)

## what nobody in the level draws
static func clear() -> void:
	for job: Dictionary in _jobs.values(): WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()

## everything under a node at once (the bench)
func sweep(n: Node) -> void:
	var m := mesh_of(n)
	if m:
		offer(m); _finish(m.get_instance_id())
		if _rods.has(m.get_instance_id()): dress(n as GeometryInstance3D, m)
	for c in n.get_children(): sweep(c)

static func mesh_of(g: Node) -> ArrayMesh:
	if g is MultiMeshInstance3D: return (g.multimesh.mesh if g.multimesh else null) as ArrayMesh
	return ((g as MeshInstance3D).mesh if g is MeshInstance3D else null) as ArrayMesh
