extends Node
## o1053: a prop with several materials casts its sun shadow in one draw instead of one per material. PC tier only (made next to o738).
## `--no-o1053` turns it off, `--o1053-log` prints what it did.
##
## The shadow pass draws every surface of a mesh on its own, and a shadow has no colour. draw506 joins them for props placed as MultiMeshes,
## draw498 for small single pieces, o738 for the loot crates; the other single props (lamp posts, barrels, crane parts, bought
## models) still cast surface by surface. Here such a piece casts from one mesh with its surfaces joined, positions only, one surface per cull mode.
##   - The points stay as they are, and every far version the surfaces have is joined too, at the same distances: the same triangles are drawn.
##   - Only plain, opaque materials: a piece with a cut-out, glass or a moving surface is left alone. So is everything that dresses a sign.
##   - A piece that cast for itself gets a shadows-only child; a script that changes the piece's mesh or shadow later gets the piece back as it was.
const Device := preload("res://scripts/device.gd")
const D498 := preload("res://scripts/level/draw498/draw498.gd")
const O738 := preload("res://scripts/level/o738/o738.gd")
const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
const LEAVE := ["Traffic", "Vesk", "DodgerDrone"]     # changed or moved about all the time
const SLICE_US := 700
static var _a := OS.get_cmdline_user_args()
static var USE := not _a.has("--no-o1053")
static var _shaders := {}        # Shader -> its cull mode, or -1: not plain
var done := false
var stats := { pieces = 0, twins = 0, meshes = 0, before = 0, after = 0, most_us = 0, given_back = 0 }
var _log := _a.has("--o1053-log")
var _t := 0.0
var _state := 0                  # 0 wait for o738, 1 list, 2 read, 3 put up, 4 on duty
var _stack: Array[int] = []
var _want := {}                  # key -> [Mesh, cull mode per surface, instance ids]
var _keys: Array = []
var _s := 0                      # the surface to read next
var _parts: Array = []           # [points, indices, far versions: [[edge length, indices], ..]] per surface
var _made := {}                  # key -> the joined mesh
var _todo: Array = []            # [instance id, key]
var _rows: Array = []            # [piece, its mesh, its shadow child]
var _at := 0

static func wanted() -> bool:
	return Device.tier() == "pc" and USE and O738.wanted()

func _physics_process(dt: float) -> void:
	if _state == 4: _look(); return
	var t0 := Time.get_ticks_usec()
	match _state:
		0:
			_t += dt
			var o := get_parent().get_node_or_null("O738")
			if _t < 20.0 or (o != null and not o.done and _t < 300.0): return
			_stack = [get_parent().get_instance_id()]
			_state = 1
		1:
			while not _stack.is_empty() and Time.get_ticks_usec() - t0 < SLICE_US: _list()
			if _stack.is_empty(): _keys = _want.keys(); _state = 2
		2: _read()
		3:
			while not _todo.is_empty() and Time.get_ticks_usec() - t0 < SLICE_US: _put_up(_todo.pop_back())
			if _todo.is_empty():
				_want.clear(); _made.clear(); done = true; _state = 4
				if _log: print("[o1053] %s" % stats)
	stats.most_us = maxi(stats.most_us, Time.get_ticks_usec() - t0)

func _list() -> void:
	var n := instance_from_id(_stack.pop_back()) as Node
	if n == null or not n.is_inside_tree() or String(n.name) in LEAVE or n is CharacterBody3D or n is Skeleton3D or n is Label3D or String(n.name).begins_with("Sign"): return
	for c in n.get_children(): _stack.append(c.get_instance_id())
	if not (n is MeshInstance3D) or n.get_script() != null or n.has_meta(&"draw498"): return
	var g := n as MeshInstance3D
	var m := g.mesh as ArrayMesh
	if m == null or m.get_surface_count() < 2 or m.get_blend_shape_count() > 0 or g.skin != null or g.material_overlay != null: return
	if g.cast_shadow == ON:
		if g.visibility_range_begin > 0.0 or not g.visibility_parent.is_empty() or g.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED \
			or g.transparency > 0.0 or g.get_node_or_null("P222Shadow") != null: return
	elif g.cast_shadow != ONLY: return
	var culls := []
	for i in m.get_surface_count():
		var c := cull(g.get_active_material(i))
		if c < 0 or m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			if _log: print("[o1053]   left alone (surface %d): %s" % [i, get_parent().get_path_to(g)])
			return
		culls.append(c)
	var k := [m, culls]
	var kinds := {}
	for c in culls: kinds[c] = true
	if kinds.size() == culls.size(): return
	if not _want.has(k): _want[k] = []
	_want[k].append(g.get_instance_id())

## the cull mode of a material whose shadow is just the mesh's own shape, else -1
static func cull(m: Material) -> int:
	if m == null: return 0
	if m is ShaderMaterial:
		if m.shader == null or m.next_pass != null: return -1
		if not _shaders.has(m.shader):
			var c := D498.plain_code(m.shader.code)
			_shaders[m.shader] = c if c < D498.DITHERS else -1
		return _shaders[m.shader]
	if not (m is StandardMaterial3D) or m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or m.no_depth_test: return -1
	return O738._cull(m)

## one surface a tick: each read waits for the graphics card. The joining is done on a worker thread
var _tid := -1
var _job: Array = []             # [surfaces, cull modes, out: [cull mode, arrays, far versions] ..]
func _read() -> void:
	if _tid >= 0:
		if not WorkerThreadPool.is_task_completed(_tid): return
		WorkerThreadPool.wait_for_task_completion(_tid); _tid = -1
		var am := ArrayMesh.new()
		for o in _job[2]:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o[1], [], o[2])
			var mat := StandardMaterial3D.new(); mat.cull_mode = o[0]
			am.surface_set_material(am.get_surface_count() - 1, mat)
		_made[_keys.pop_back()] = am
		stats.meshes += 1
		return
	if _keys.is_empty():
		for k in _made: for id in _want[k]: _todo.append([id, k])
		_state = 3
		return
	var k: Array = _keys.back()
	var m: ArrayMesh = k[0]
	var a := m.surface_get_arrays(_s)
	if a.size() <= Mesh.ARRAY_INDEX or not (a[Mesh.ARRAY_VERTEX] is PackedVector3Array):      # nothing to read (headless)
		_s = 0; _parts.clear(); _keys.pop_back(); return
	_parts.append([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX], RenderingServer.mesh_get_surface(m.get_rid(), _s).get("lods", [])])
	_s += 1
	if _s < m.get_surface_count(): return
	_job = [_parts, k[1], []]
	_parts = []; _s = 0
	_tid = WorkerThreadPool.add_task(join.bind(_job), false, "o1053")

func _exit_tree() -> void:
	if _tid >= 0: WorkerThreadPool.wait_for_task_completion(_tid); _tid = -1

## the surfaces with the same cull mode as one; a far version for every distance at which one of them changes to one of its own
static func join(job: Array) -> void:
	var parts := []; var culls: Array = job[1]; var kinds := {}
	for p in job[0]: parts.append(_far(p))
	for c in culls: kinds[c] = true
	for c in kinds:
		var v := PackedVector3Array(); var from := []; var edges := {}
		for i in parts.size():
			from.append(v.size())
			if culls[i] != c: continue
			v.append_array(parts[i][0])
			for l in parts[i][2]: edges[l[0]] = true
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_INDEX] = _at_edge(parts, culls, c, from, -1.0)
		var lods := {}
		for e in edges: lods[e] = _at_edge(parts, culls, c, from, e)
		job[2].append([c, a, lods])

## a surface as read, with its indices as numbers: [points, indices, [[edge length, indices], ..] nearest first]
static func _far(p: Array) -> Array:
	var v: PackedVector3Array = p[0]
	var ix := PackedInt32Array()
	if p[1] is PackedInt32Array: ix = p[1]
	if ix.is_empty():
		ix.resize(v.size() - v.size() % 3)
		for i in ix.size(): ix[i] = i
	var far := []
	for l in p[2]:
		var b: PackedByteArray = l.index_data
		var li := PackedInt32Array()
		if v.size() > 65536: li = b.to_int32_array()
		else:
			li.resize(b.size() / 2)
			for i in li.size(): li[i] = b.decode_u16(i * 2)
		far.append([float(l.edge_length), li])
	far.sort_custom(func(x, y): return x[0] < y[0])
	return [v, ix, far]

static func _at_edge(parts: Array, culls: Array, c: int, from: Array, e: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in parts.size():
		if culls[i] != c: continue
		var ix: PackedInt32Array = parts[i][1]
		for l in parts[i][2]:
			if l[0] <= e: ix = l[1]
		var n := out.size(); var f: int = from[i]
		out.resize(n + ix.size())
		for j in ix.size(): out[n + j] = ix[j] + f
	return out

func _put_up(r: Array) -> void:
	var g := instance_from_id(r[0]) as MeshInstance3D
	var m: ArrayMesh = _made[r[1]]
	if g == null or not g.is_inside_tree() or g.mesh != r[1][0]: return
	stats.before += g.mesh.get_surface_count(); stats.after += m.get_surface_count()
	if g.cast_shadow == ONLY:
		g.material_override = null
		g.mesh = m
		for i in g.get_surface_override_material_count(): g.set_surface_override_material(i, null)
		stats.twins += 1
		return
	if g.cast_shadow != ON: return
	var t := MeshInstance3D.new()
	t.name = "P222Shadow"            # (other passes leave a piece with one alone)
	t.mesh = m
	t.cast_shadow = ONLY
	t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	t.layers = g.layers              # set before it enters the tree (pc-crash rule)
	t.custom_aabb = g.custom_aabb
	t.extra_cull_margin = g.extra_cull_margin
	t.lod_bias = g.lod_bias
	t.visibility_range_end = g.visibility_range_end
	t.visibility_range_end_margin = g.visibility_range_end_margin
	g.cast_shadow = OFF
	g.add_child(t)
	_rows.append([g, g.mesh, t])
	stats.pieces += 1

## one piece a tick: did a script give it another mesh, or its shadow back?
func _look() -> void:
	if _rows.is_empty(): set_physics_process(false); return
	_at = (_at + 1) % _rows.size()
	var r: Array = _rows[_at]
	if is_instance_valid(r[0]) and is_instance_valid(r[2]):
		if r[0].mesh == r[1] and r[0].cast_shadow == OFF: return
		if r[0].cast_shadow == OFF: r[0].cast_shadow = ON
		r[2].queue_free()
		stats.given_back += 1
		if _log: print("[o1053] given back: %s" % get_parent().get_path_to(r[0]))
	_rows.remove_at(_at)
