extends Node
## shadow613 (2026-12-22): cheaper sun shadows for the railings, posts and doors shadow498 switched on. `--no-shadow613` = off,
## `--shadow613-log` prints what it did. PC only (with shadow498).
## Those batches run along a whole route, up to 130 m, and the shadow pass drew each one whole and in full detail in every
## cascade it touched: the detail is picked by a batch's nearest point, and Vesk stands inside it. Here a batch's shadow is cast
## by one shadows-only MultiMesh per square of CELL m instead, so squares outside a cascade are skipped and far ones use the
## prop's simpler far versions (lod511's rule: an error under the player's detail setting). The square around the lens still casts
## in full. The patches come and go together, exactly where the batch did (zone585's stand-in).
## Only long, heavy batches are split (o635, counted at nine spots: 16 m squares, or splitting the short lantern, iron and parapet
## post rows, saved under a quarter for four or five times the draws). A short batch gets one caster, and only if its own has no
## far versions to use.
## Pieces stay put; a piece the camera hides for a moment (cam254) keeps its shadow on the floor.
const D498 := preload("res://scripts/level/draw498/draw498.gd")
const D506 := preload("res://scripts/level/draw506/draw506.gd")
const L572 := preload("res://scripts/level/lod572/lod572.gd")
const CELL := 32.0               # m
const LONG := 40.0               # m: a batch shorter than this isn't split
const SPLIT_TRIS := 20000        # nor one lighter than this
const MIN_TRIS := 9000           # a lighter batch isn't worth more draws
const MIN_R := 6.0               # m, half its box's diagonal
static var ON := not (OS.get_cmdline_user_args().has("--no-shadow613") or OS.get_cmdline_user_args().has("--no-o613"))
var log_on := OS.get_cmdline_user_args().has("--shadow613-log")
var rows: Array = []             # [batch, the node that cast for it, its cast flag, holder of the patches]
var done := false
## o985: the list is made once. With no batch worth splitting `rows` stayed empty, so the list was made again for ever, this
## script ticked to the end of the session and o738 waited its full 260 s for it. `--no-o985` = as before
static var O985 := not OS.get_cmdline_user_args().has("--no-o985")
var _listed := false
var stats := { batches = 0, patches = 0, tris = 0, worst_ms = 0.0 }
var _t := 0.0
var _todo: Array = []
var _job := {}
var _task := -1
var _mesh := {}                  # source mesh id -> shadow mesh
var _mats := {}
static var _empty: MultiMesh

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

func _physics_process(dt: float) -> void:
	_t += dt
	if _t < 24.0: return
	if not _listed and _todo.is_empty() and _job.is_empty() and rows.is_empty():
		for k in ["Pop222", "Draw506"]:          # they make the shadow twins this takes over
			var n := get_parent().get_node_or_null(k)
			if n != null and _t < 200.0 and (n.is_processing() if k == "Pop222" else n._state != 3): return
		var S := get_parent().get_node_or_null("Shadow498")
		if S != null: _todo = S.changed.filter(func(g): return is_instance_valid(g)).map(func(g): return g.get_instance_id())
		_listed = O985
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	var t0 := Time.get_ticks_usec()
	if not _job.is_empty(): _put_up()
	elif not _todo.is_empty(): _take(instance_from_id(_todo.pop_back()) as MultiMeshInstance3D)
	else:
		done = true; set_physics_process(false); _mesh.clear()
		if log_on: print("[shadow613] %s" % stats)
	stats.worst_ms = maxf(stats.worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)

func _take(g: MultiMeshInstance3D) -> void:
	if g == null or not g.is_inside_tree() or g.multimesh == null: return
	var src := g.get_node_or_null("P222Shadow") as MultiMeshInstance3D          # pop222's or draw506's shadow of it
	if src == null and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON: src = g
	if src == null or src.multimesh == null or src.multimesh.mesh == null: return
	var mm := src.multimesh; var m := mm.mesh as ArrayMesh
	if m == null or mm.visible_instance_count >= 0 or mm.buffer.is_empty() or mm.instance_count < 4: return      # (headless keeps no buffer)
	var tris := _tris(m)
	# draw506's shadow copy is joined in code and mostly has no far versions; the prop it was made from has them
	var from := m; var gm := g.multimesh.mesh as ArrayMesh
	if src != g and gm != null and gm != m and _tris(gm) == tris and _has_far(gm) and not _has_far(m): from = gm
	if tris * mm.instance_count < MIN_TRIS or (src.global_transform * src.get_aabb()).size.length() * 0.5 < MIN_R: return
	var sz := (src.global_transform * src.get_aabb()).size
	var split := maxf(sz.x, sz.z) >= LONG and tris * mm.instance_count >= SPLIT_TRIS
	if not split and _has_far(m): return
	stats.tris += tris * mm.instance_count
	_job = { g = g, src = src, mesh = m, buf = mm.buffer, parts = [], split = split }
	if _mesh.has(m.get_instance_id()): return
	# a mesh whose surfaces are all plain shapes to a shadow is joined, points only; any other is used as it is
	for i in from.get_surface_count():
		var c := D506._cull(src.material_override if src.material_override else from.surface_get_material(i))
		if c < 0: _job.parts.clear(); break
		var a := from.surface_get_arrays(i)
		_job.parts.append([c, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX], _far(from, i)])
	if not _job.parts.is_empty(): _task = WorkerThreadPool.add_task(_join.bind(_job), false, "shadow613")

static func _tris(m: ArrayMesh) -> int:
	var n := 0
	for i in m.get_surface_count(): n += maxi(m.surface_get_array_index_len(i), 0) / 3
	return n

static func _has_far(m: ArrayMesh) -> bool:
	for i in m.get_surface_count(): if not (RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []) as Array).is_empty(): return true
	return false

## the far versions a surface already has: [[edge length, indices], ...], finest first
static func _far(m: ArrayMesh, i: int) -> Array:
	var d := RenderingServer.mesh_get_surface(m.get_rid(), i); var out: Array = []
	for l: Dictionary in d.get("lods", []):
		var b: PackedByteArray = l.index_data; var ix := PackedInt32Array()
		if int(d.vertex_count) > 65536: ix = b.to_int32_array()
		else:
			ix.resize(b.size() / 2)
			for k in ix.size(): ix[k] = b.decode_u16(k * 2)
		out.append([float(l.edge_length), ix])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out

## the far versions of surfaces joined into one: at each step every surface is at the version it would show there itself
static func _join_far(parts: Array, bases: Array) -> Dictionary:
	var steps := {}; var out := {}
	for p: Array in parts: for l: Array in p[3]: steps[l[0]] = true
	var ks := steps.keys(); ks.sort()
	for e: float in ks:
		var ix := PackedInt32Array()
		for q in parts.size():
			var best = parts[q][2]
			for l: Array in parts[q][3]: if l[0] <= e: best = l[1]
			for k: int in best: ix.append(bases[q] + k)
		out[e] = ix
	return out

## on a worker thread: touches only its job
static func _join(job: Dictionary) -> void:
	var out: Array = []
	for c in 3:
		var v := PackedVector3Array(); var ix := PackedInt32Array()
		var mine: Array = job.parts.filter(func(p): return p[0] == c); var bases: Array = []; var has_far := false
		for p: Array in mine:
			var base := v.size(); v.append_array(p[1]); bases.append(base); has_far = has_far or not p[3].is_empty()
			if p[2] == null or (p[2] as PackedInt32Array).is_empty(): p[2] = PackedInt32Array(range((p[1] as PackedVector3Array).size()))
			for k: int in p[2]: ix.append(base + k)
		if ix.is_empty(): continue
		if has_far:                       # its own far versions, so a patch is never dearer than the batch was
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix
			out.append([c, a, _join_far(mine, bases)]); continue
		var w := D498.weld(v, ix)
		out.append([c, w, L572.lods(w)])
	job.out = out

func _put_up() -> void:
	var j := _job; _job = {}
	if not is_instance_valid(j.g) or not is_instance_valid(j.src) or not j.src.is_inside_tree(): return
	var g: MultiMeshInstance3D = j.g; var src: MultiMeshInstance3D = j.src; var mm := src.multimesh
	if mm == null or mm.mesh != j.mesh or mm.buffer != j.buf or mm.visible_instance_count >= 0: return
	var id: int = j.mesh.get_instance_id()
	if not _mesh.has(id):
		_mesh[id] = j.mesh
		if j.has("out"):
			var am := ArrayMesh.new()
			for e: Array in j.out:
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[1], [], e[2])
				if not _mats.has(e[0]): _mats[e[0]] = StandardMaterial3D.new(); _mats[e[0]].cull_mode = e[0]
				am.surface_set_material(am.get_surface_count() - 1, _mats[e[0]])
			_mesh[id] = am
	var own: bool = _mesh[id] == j.mesh
	var st: int = j.buf.size() / mm.instance_count
	var cells := {}
	for i in mm.instance_count:
		var o := src.global_transform * Vector3(j.buf[i * st + 3], j.buf[i * st + 7], j.buf[i * st + 11])
		var k := Vector2i(floori(o.x / CELL), floori(o.z / CELL)) if j.split else Vector2i.ZERO
		if not cells.has(k): cells[k] = PackedInt32Array()
		cells[k].append(i)
	if cells.size() < 2 and (own or not _has_far(_mesh[id])): return         # nothing to gain
	var hold := Node3D.new(); hold.name = "Shadow613"
	var past: MultiMeshInstance3D = null
	if src.visibility_range_end > 0.0:
		if _empty == null: _empty = MultiMesh.new(); _empty.transform_format = MultiMesh.TRANSFORM_3D
		past = MultiMeshInstance3D.new(); past.name = "Past"; past.multimesh = _empty
		past.custom_aabb = src.get_aabb(); past.layers = 0; past.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		past.visibility_range_begin = src.visibility_range_end; past.visibility_range_begin_margin = src.visibility_range_end_margin
		hold.add_child(past)
	for k in cells:
		var m2 := MultiMesh.new(); m2.transform_format = MultiMesh.TRANSFORM_3D
		m2.use_colors = mm.use_colors and own; m2.use_custom_data = mm.use_custom_data and own
		m2.mesh = _mesh[id]; m2.instance_count = cells[k].size()
		var b := PackedFloat32Array()
		for i: int in cells[k]: b.append_array(j.buf.slice(i * st, i * st + (st if own else 12)))
		m2.buffer = b
		var n := MultiMeshInstance3D.new(); n.name = "Patch%d_%d" % [k.x, k.y]
		n.multimesh = m2
		if own: n.material_override = src.material_override
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.layers = src.layers; n.extra_cull_margin = src.extra_cull_margin            # set before it enters the tree (pc-crash rule)
		hold.add_child(n)
		if past: n.visibility_parent = NodePath("../Past")
	var was := src.cast_shadow
	g.add_child(hold)
	if src != g: hold.transform = src.transform
	rows.append([g, src, was, hold])
	_cast(rows.back(), true)
	stats.batches += 1; stats.patches += cells.size()
	if log_on and j.has("out"): for e: Array in j.out: print("[shadow613]   side %d: %d tris, far %s" % [e[0], e[1][Mesh.ARRAY_INDEX].size() / 3, e[2].keys().map(func(k): return "%.4f:%d" % [k, e[2][k].size() / 3])])
	if log_on: print("[shadow613] %s x%d in %d patches%s" % [g.name, mm.instance_count, cells.size(), "" if own else ", joined"])

static func _cast(r: Array, patches: bool) -> void:
	(r[3] as Node3D).visible = patches
	if r[1] == r[0]: r[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if patches else r[2]
	else: r[1].visible = not patches                      # (the twin stays, hidden: draw506 keeps its books by it)

## for the stills and the counts: the patches, or the batches as before
func use(patches: bool) -> void:
	for r in rows: _cast(r, patches)
