extends Node
## sph557 (2026-12-22): far versions for plain spheres (SphereMesh). `--no-sph557` = off. PC only.
## A sphere made in code is 4,224 triangles unless told otherwise, at any distance: lamp globes, balloons and things in the sky were
## up to 770,000 triangles in one view. Once the level has settled, every sphere's renderer mesh is filled again with the very same
## vertices plus the simpler far versions that model files get, picked by the same rule (an error under the player's detail
## setting, 1 pixel on High). The SphereMesh stays the same object, so scripts that hold it or read its radius notice nothing;
## one that changes its size makes the engine build it again, without far versions, as before.
## The vertices are worked out here (the engine's own recipe) instead of being read back from the graphics card.
## Left alone: inside-out spheres and ones with a second UV set. A thing whose shader moves the vertices (swaying leaves) needs them
## all: when it shares its sphere with others it gets a full copy of its own.
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-sph557")
const WAIT := 34.0            # s: after lod500 has taken its groups
const MIN_TRIS := 300
var t := 0.0
var stack: Array = []
var _begun := false
var found := {}               # mesh id -> may it be done
var todo: Array = []
const Work := preload("res://scripts/level/sph557/sph557_mesh.gd")
const Cap584 := preload("res://scripts/level/cap584/cap584.gd")
var kinds := {}               # size and segments -> its place in made
var _keys: Array = []
var _made: Array = []         # [vertices, far versions] of each size, worked out on worker threads
var _task := -1
var swaying := {}             # mesh id -> the nodes that draw it with a shader that moves vertices
var _moves := {}              # shader id -> does it move vertices
var stats := { spheres = 0, kinds = 0, left = 0, own = 0, worst_ms = 0.0, ms = 0.0 }
var log_on := OS.get_cmdline_user_args().has("--sph557-log")

static func wanted() -> bool: return ON and L511.on()

func _process(dt: float) -> void:
	t += dt
	if t < WAIT or Game.level == null: return
	var t0 := Time.get_ticks_usec()
	if not _begun: _begun = true; stack = [Game.level]
	if not stack.is_empty():
		for k in 500:
			if stack.is_empty(): break
			var n = stack.pop_back()
			if not is_instance_valid(n): continue
			stack.append_array(n.get_children())
			if n is MeshInstance3D or n is MultiMeshInstance3D: _look(n)
		if stack.is_empty(): _start()
	elif _task >= 0:
		if WorkerThreadPool.is_group_task_completed(_task): _wait()
	elif todo.is_empty():
		stats.kinds = kinds.size(); stats.left = found.size() - stats.spheres; swaying.clear()
		if log_on: print("[sph557] %s" % str(stats))
		set_process(false); kinds.clear(); _keys.clear(); _made.clear(); found.clear(); return
	else:
		while not todo.is_empty() and Time.get_ticks_usec() - t0 < 1000:
			var m := instance_from_id(int(todo.pop_back())) as PrimitiveMesh
			if m == null: continue
			var at: int = kinds.get(Work.key(m), -1)      # -1: its size changed since it was found
			if at >= 0 and Work.fill(m, _made[at]): stats.spheres += 1
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	stats.worst_ms = maxf(stats.worst_ms, ms); stats.ms += ms

func _start() -> void:
	for id in found.keys():
		var m := instance_from_id(int(id)) as PrimitiveMesh
		if m == null or not found[id]: continue
		if swaying.has(id):        # they keep a full sphere of their own
			var own := m.duplicate() as PrimitiveMesh
			for gid in swaying[id]:
				var g := instance_from_id(int(gid))
				if g is MeshInstance3D: g.mesh = own; stats.own += 1
				elif g is MultiMeshInstance3D: g.multimesh.mesh = own; stats.own += 1
		todo.append(id)
		var k := Work.key(m)
		if not kinds.has(k): kinds[k] = _keys.size(); _keys.append(k)
	_made.resize(_keys.size())
	if not _keys.is_empty(): _task = WorkerThreadPool.add_group_task(preload("res://scripts/level/f1148/f1148.gd").first(&"sph557", func(i: int) -> void: _made[i] = Work.make(_keys[i])), _keys.size(), -1, false, "sph557")

func _wait() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
func _exit_tree() -> void: _wait()      # the workers read this node

func _look(g: GeometryInstance3D) -> void:
	var mm: MultiMesh = g.multimesh if g is MultiMeshInstance3D else null
	var m := (mm.mesh if mm else null) as PrimitiveMesh if g is MultiMeshInstance3D else g.mesh as PrimitiveMesh
	if m == null or not (m is SphereMesh or Cap584.takes(m)): return      # cap584: capsules and rings too
	var id := m.get_instance_id()
	var ok: bool = not m.flip_faces and not m.add_uv2 and (m.radial_segments * (m.rings + 1) * 2 >= MIN_TRIS and m.radius > 0.0 and m.height > 0.0 if m is SphereMesh else Cap584.big_enough(m))
	if not ok: found[id] = false; return
	var sway := false
	for x in [g.material_override, g.get_surface_override_material(0) if g is MeshInstance3D else null, g.material_overlay, m.material]: sway = sway or _moving(x)
	if sway:
		if not swaying.has(id): swaying[id] = []
		swaying[id].append(g.get_instance_id())
	elif not found.has(id): found[id] = true

func _moving(x: Material) -> bool:
	while x:
		if x is ShaderMaterial and x.shader:
			var id: int = x.shader.get_instance_id()
			if not _moves.has(id):
				var r := RegEx.create_from_string("\\b(VERTEX|POSITION)\\b\\s*(\\.\\w+\\s*)?[-+*/]?=[^=]")
				_moves[id] = r.search(x.shader.code) != null or x.shader.code.contains("#include")
			if _moves[id]: return true
		elif x is BaseMaterial3D and x.grow: return true
		x = x.next_pass
	return false
