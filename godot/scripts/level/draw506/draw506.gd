extends Node
## draw506: props drawn as MultiMeshes cast their sun shadow in one go. PC tier only (made next to pop222/draw498).
## `--no-draw506` turns it off, `--draw506-log` prints what it did.
##
## The look passes' kits (market, routes, docks, mast, yard, chaos clutter) join a prop into one mesh with a surface per
## material, 2 to 27 of them, and the shadow pass draws each surface on its own: about 900 draws in reach at the plaza.
## A shadow has no colour, so here a shadows-only MultiMesh beside each of those (a child, same draw distance and fade)
## draws the prop's surfaces joined by cull mode, positions only, and the visible one stops casting. A surface that is not
## plain (cut-outs, glass, cloth moved by its shader) stays a surface of its own with its own material.
##
## The kits hand over the arrays while they make a mesh (keep()) and the props they place (add()), so nothing is read back.
## Whoever moves or hides one instance while playing does it with put(). One prop batch a tick is also
## compared whole: a change nobody passed on is copied, and a batch whose mesh was swapped goes back to casting itself.
const G901 := preload("res://scripts/level/g901/g901.gd")
const O610 := preload("res://scripts/level/o610/o610.gd")
const D498 := preload("res://scripts/level/draw498/draw498.gd")
const L572 := preload("res://scripts/level/lod572/lod572.gd")   # far versions
const O1023 := preload("res://scripts/level/o1023/o1023.gd")
const O612 := preload("res://scripts/level/o612/o612.gd")
const Device := preload("res://scripts/device.gd")
static var _on := -1
static var _kept := {}               # Mesh -> per surface [points, indices, all arrays (null: a plain material)]
static var _made := {}               # Mesh -> its shadow mesh, or null: not worth one (the kits keep their meshes over a reload too)
static var _adds: Array[int] = []    # MultiMeshInstance3Ds the kits placed
static var n_swapped := 0            # draw607: kits whose placed mesh replaced the kept one
static var _twin := {}               # MultiMesh instance id -> its shadow MultiMesh

var _log := OS.get_cmdline_user_args().has("--draw506-log")
var _t := 0.0
var _state := 0                      # 0 wait for the level to settle, 1 join, 2 put up, 3 on duty
var _jobs: Array = []                # [source Mesh, surfaces to join, [cull or -1 per surface], out: arrays to add]
var _todo: Array = []                # those of them with a mesh still to join (worker threads)
var _tid := -1
var _rows: Array = []                # [source id, MultiMesh, Mesh, twin node]
var _at := 0
var n_before := 0
var n_after := 0
var n_synced := 0
var n_back := 0

## PC tier only, like pop222 (on phones and the web keep() and add() do nothing)
static func on() -> bool:
	if _on < 0:
		var a := OS.get_cmdline_user_args()
		_on = 1 if Device.tier() == "pc" and not a.has("--no-draw506") and not a.has("--no-pop222") \
			and (RenderingServer.get_current_rendering_method() == "forward_plus" or a.has("--pop222-force")) else 0
	return _on == 1

## called by a kit for each surface it commits to `m`, in order
static func keep(m: ArrayMesh, st: SurfaceTool, mat: Material) -> void:
	if not on(): return
	if not _kept.has(m): _kept[m] = []
	keep_more(m, st.commit_to_arrays(), mat)

## a surface added to a kit's mesh afterwards (front503's window panes)
static func keep_more(m: ArrayMesh, a: Array, mat: Material) -> void:
	if not _kept.has(m) or _kept[m] == null: return
	if F1005 and a[Mesh.ARRAY_CUSTOM0] is PackedByteArray and G630._rods.has(m.get_instance_id()):      # f1005: g630's own values: only its shaders read them, no shadow does
		a = a.duplicate(); a[Mesh.ARRAY_CUSTOM0] = null
	var plain: bool = mat is StandardMaterial3D and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	_kept[m].append([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX], null if plain else a])

## draw607 (`--no-draw607` = off): the kits reshape the mesh they kept after keep() (lamp601, post602, tower593, volt558, span571,
## cart578, cabin583, rugs585 ... return a new mesh), so _kept was keyed by a mesh that is never placed and those props kept
## casting every surface. The kit calls this once, with the mesh it kept and the one it places: the placed one is kept instead,
## its surfaces read back when the batches are planned (one kit's mesh is still changed in place after kit() returns: a shadow
## read at swap time came out 0.8 m narrower than the drawn prop).
static func swap(old: Mesh, now: Mesh) -> void:
	if not on() or OS.get_cmdline_user_args().has("--no-draw607") or old == null or now == null or old == now or not _kept.has(old): return
	if not (now is ArrayMesh): return
	_kept.erase(old); _kept[now] = null     # read when the batches are planned: a pass may still change the mesh in place after this
	n_swapped += 1

## a swapped-in mesh's surfaces, read as they are now (draw607)
static func _read(m: ArrayMesh) -> void:
	_kept[m] = []
	for i in m.get_surface_count(): keep_more(m, m.surface_get_arrays(i), m.surface_get_material(i))

static func add(g: MultiMeshInstance3D) -> void:
	if on(): _adds.append(g.get_instance_id())

## mm.set_instance_transform(), for the prop and its shadow
static func put(mm: MultiMesh, i: int, xf: Transform3D) -> void:
	mm.set_instance_transform(i, xf)
	var t = _twin.get(mm.get_instance_id())
	if t != null: (t as MultiMesh).set_instance_transform(i, xf)

func _exit_tree() -> void:
	O1023.codes_done()
	if _tid >= 0: WorkerThreadPool.wait_for_group_task_completion(_tid); _tid = -1
	if F1005: _hand_on()
	for r in _rows: _twin.erase((r[1] as MultiMesh).get_instance_id())

## f1005 (`--no-f1005` = off): the kits keep their meshes over a reload, but their corners were let go with the plan. A quit to the title
## before all shadow meshes were up left the rest of them out for good: those props cast surface by surface for the whole session.
static var F1005 := not OS.get_cmdline_user_args().has("--no-f1005")
const G630 := preload("res://scripts/level/g630/g630.gd")
func _hand_on() -> void:
	if _fill and _s > 0 and not _need.is_empty(): _kept[_need.back()] = null      # half read (_ahead): read again from its first surface
	for j: Array in _jobs:
		if j[3] == null or _made.has(j[0]): continue      # up already
		_kept[j[0]] = j[1]
		if not (j[5] as Array).is_empty(): O612._old[(j[0] as Mesh).get_instance_id()] = j[5]

func _physics_process(dt: float) -> void:     # (instances are written in physics ticks: warn419)
	match _state:
		0:
			_t += dt
			var d := get_parent().get_node_or_null("Draw498")
			if _t < 20.0 or (d != null and d._state != 3 and _t < 200.0): return
			if ON738: _list(); _state = 4; return
			_plan()
			_state = 1
		4:                           # o738: a mesh or two a tick
			if not _need.is_empty(): _ahead(); return
			if O1023.ON and not O1023.codes_ready(_adds): return      # o1023: the shaders read before the plan, a little a tick
			_plan()
			_state = 1
		1:
			if _tid >= 0:
				if not WorkerThreadPool.is_group_task_completed(_tid): return
				WorkerThreadPool.wait_for_group_task_completion(_tid); _tid = -1
			_state = 2
		2:
			var t0 := Time.get_ticks_usec()
			while Time.get_ticks_usec() - t0 < 1500:
				if _jobs.is_empty():
					_state = 3
					if _log: print("[draw506] %d prop batches: %d shadow surfaces -> %d (draw607: %d kit meshes swapped in%s)" % [_rows.size(), n_before, n_after, n_swapped, (", shape check %d meshes, %d differ" % [n_checked, n_bad]) if _check607 else ""])
					if _log: print("[draw506] kept meshes left after the plan: %d, shadow meshes made %d" % [_kept.size(), _made.size()])
					return
				_put_up()
		3: _look()

## o738: the placed meshes, to be looked at before the plan: a mesh a kit swapped in is read here, a little a tick, instead of all of them in one frame, and
## two kinds the plan would leave casting every surface are completed:
##   - a mesh reshaped without a swap() (suitcases, the fish stall): read as it is now
##   - a surface that got a shader of its own after it was kept (the wind in the stalls' cloth): its arrays are read back, so it stays a surface
##     of its own in the shadow mesh instead of keeping the whole prop out
static var ON738 := not OS.get_cmdline_user_args().has("--no-o738")
const CUSTOM := Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_CUSTOM2 | Mesh.ARRAY_FORMAT_CUSTOM3
const CUSTOM_PACKING := 0xFFF << Mesh.ARRAY_FORMAT_CUSTOM_BASE      # three bits each for the four custom channels
var _need: Array = []
func _list() -> void:
	var seen := {}
	for id in _adds:
		var g := instance_from_id(id) as MultiMeshInstance3D
		if g == null or g.multimesh == null or not (g.multimesh.mesh is ArrayMesh): continue
		var m := g.multimesh.mesh as ArrayMesh
		if seen.has(m) or _made.has(m): continue
		seen[m] = true
		if not _kept.has(m) and (m.get_surface_count() < 3 or m.get_blend_shape_count() > 0): continue
		_need.append(m)

## two surfaces a tick: each read waits for the graphics card
var _s := 0
var _fill := false
func _ahead() -> void:
	var m: ArrayMesh = _need.back()
	var n := m.get_surface_count()
	if _s == 0 and _kept.get(m) == null: _kept[m] = []; _fill = true
	if not _fill and (_kept[m] as Array).size() != n: _s = n
	var reads := 0
	while _s < n and reads < 2:
		if _fill or (_kept[m][_s][2] == null and _cull(m.surface_get_material(_s)) < 0 and m.surface_get_format(_s) & CUSTOM == 0):
			reads += 1
			var a := m.surface_get_arrays(_s)
			if a.size() <= Mesh.ARRAY_INDEX or not (a[Mesh.ARRAY_VERTEX] is PackedVector3Array): _s = n; break      # nothing to read (headless)
			if _fill: keep_more(m, a, m.surface_get_material(_s))
			else: _kept[m][_s][2] = a
		_s += 1
	if _s >= n: _need.pop_back(); _s = 0; _fill = false

## which meshes are worth it: at least two surfaces fewer
func _plan() -> void:
	var by := {}                     # Mesh -> its placed batches
	for id in _adds:
		var g := instance_from_id(id) as MultiMeshInstance3D
		if g == null or not g.is_inside_tree() or g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or g.material_override != null \
			or g.material_overlay != null or g.multimesh == null or g.multimesh.use_colors or g.multimesh.use_custom_data: continue
		var m := g.multimesh.mesh
		if _kept.get(m, []) == null: _read(m as ArrayMesh)   # draw607
		if _made.has(m):
			if _made[m] == null: continue
		elif not _kept.has(m) or (_kept[m] as Array).size() != m.get_surface_count(): continue
		if not by.has(m): by[m] = []
		by[m].append(id)
	_adds.clear()
	var todo := []
	for m: Mesh in by:
		if _made.has(m): _jobs.append([m, _made[m], null, null, by[m]]); continue
		var how := PackedInt32Array()
		var own := 0
		var seen := {}
		for s in m.get_surface_count():
			var c := _cull(m.surface_get_material(s))
			if c < 0 and _kept[m][s][2] == null: own = 999
			if c < 0: own += 1
			else: seen[c] = true
			how.append(c)
		if m.get_surface_count() - own - seen.size() < 2: _made[m] = null; continue
		todo.append([m, _kept[m], how, [], by[m], O612.old_of(m)])
	_kept.clear(); O612.forget(); O1023.codes_done()
	_todo = todo
	_jobs.append_array(todo)
	if not todo.is_empty(): _tid = WorkerThreadPool.add_group_task(preload("res://scripts/level/f1148/f1148.gd").first(&"draw506", _join), todo.size(), -1, false, "draw506")

## a material whose shadow is just the mesh's shape: its cull mode, else -1
static func _cull(m: Material) -> int:
	if m == null: return 0
	if m.next_pass != null: return -1
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or s.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED \
			or s.grow or s.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or s.no_depth_test: return -1
		return s.cull_mode
	if m is ShaderMaterial and m.shader != null:
		var c := O1023.code(m.shader.code) if O1023.ON else D498.plain_code(m.shader.code)
		return c if c < D498.DITHERS else -1
	return -1

## on a worker thread: the plain surfaces joined by cull mode, points at the same place made one
func _join(i: int) -> void:
	var j: Array = _todo[i]
	for c in 3:
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		for s in (j[2] as PackedInt32Array).size():
			if j[2][s] != c: continue
			var base := v.size()
			v.append_array(j[1][s][0])
			var si = j[1][s][1]
			if si == null or (si as PackedInt32Array).is_empty():
				for k in v.size() - base: ix.append(base + k)
			else:
				for k: int in si: ix.append(base + k)
		if not ix.is_empty():
			var w := D498.weld(v, ix)
			var far := L572.lods(w)
			O612.add_old_shadow(j[5], j[2], c, w, far, j[1])   # o612
			j[3].append([c, w, far])

func _put_up() -> void:
	var j: Array = _jobs.back()
	if j[3] != null:                 # first its shadow mesh, then its batches one by one
		var am := ArrayMesh.new()
		for e in j[3]:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[1], [], e[2])
			if e[0] != 0: am.surface_set_material(am.get_surface_count() - 1, _plain_mat(e[0]))
		for s in (j[2] as PackedInt32Array).size():
			if j[2][s] >= 0: continue
			# (g1029: the arrays alone don't say how a custom channel is packed, the planters' leaves have one)
			var packed: int = (j[0] as ArrayMesh).surface_get_format(s) & CUSTOM_PACKING if j[1][s][2][Mesh.ARRAY_CUSTOM0] != null else 0
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, j[1][s][2], [], {}, packed)
			am.surface_set_material(am.get_surface_count() - 1, (j[0] as Mesh).surface_get_material(s))
		j[1] = am; j[3] = null
		_made[j[0]] = am
		if _check607: _check(j[0], am)
		return
	if (j[4] as Array).is_empty(): _jobs.pop_back(); return
	var g := instance_from_id(j[4].pop_back()) as MultiMeshInstance3D
	if g == null or not g.is_inside_tree() or g.multimesh == null or g.multimesh.mesh != j[0]: return
	var a := g.multimesh
	var b := MultiMesh.new()
	b.transform_format = MultiMesh.TRANSFORM_3D
	b.mesh = j[1]
	b.instance_count = a.instance_count
	b.visible_instance_count = a.visible_instance_count
	b.custom_aabb = a.custom_aabb
	_copy(a, b)
	var t := MultiMeshInstance3D.new()
	t.name = "P222Shadow"            # (shadow253 leaves pieces with one alone)
	t.multimesh = b
	t.set_meta(&"draw506", true)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	t.layers = g.layers              # set before it enters the tree (pc-crash rule)
	t.custom_aabb = g.custom_aabb
	t.extra_cull_margin = g.extra_cull_margin
	t.visibility_range_begin = g.visibility_range_begin; t.visibility_range_begin_margin = g.visibility_range_begin_margin
	t.visibility_range_end = g.visibility_range_end; t.visibility_range_end_margin = g.visibility_range_end_margin
	t.visibility_range_fade_mode = g.visibility_range_fade_mode
	if g.has_meta(&"g901"): t.lod_bias = G901.BIAS      # g901: small goods cast from their simpler shapes
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(t)
	_twin[a.get_instance_id()] = b
	_rows.append([g.get_instance_id(), a, j[0], t])
	n_before += (j[0] as Mesh).get_surface_count(); n_after += (j[1] as Mesh).get_surface_count()

## draw607 (`--draw607-check`): the shadow mesh is the placed mesh's shape: same bounds of the points its triangles use (1 cm),
## same triangle count
static func _used(m: Mesh) -> AABB:
	var ab := AABB(); var first := true
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix = a[Mesh.ARRAY_INDEX]
		var idx: PackedInt32Array = ix if ix != null else PackedInt32Array(range(v.size()))
		for k in idx:
			if first: ab = AABB(v[k], Vector3.ZERO); first = false
			else: ab = ab.expand(v[k])
	return ab

var _check607 := OS.get_cmdline_user_args().has("--draw607-check")
var n_checked := 0
var n_bad := 0
func _check(src: Mesh, sh: ArrayMesh) -> void:
	var t_src := 0; var t_sh := 0
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		t_src += (a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX]).size() / 3
	for i in sh.get_surface_count():
		var a := sh.surface_get_arrays(i)
		t_sh += (a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX]).size() / 3
	var ab0 := _used(src); var ab1 := _used(sh)
	var ok := t_src == t_sh and ab0.position.distance_to(ab1.position) < 0.01 and ab0.size.distance_to(ab1.size) < 0.01
	n_checked += 1
	if not ok:
		n_bad += 1
		print("[draw607] check DIFF %s: tris %d vs shadow %d, aabb %s vs %s" % [src.resource_name, t_src, t_sh, ab0, ab1])

static func _copy(a: MultiMesh, b: MultiMesh) -> void:
	var buf := a.buffer
	if buf.size() == a.instance_count * 12: b.buffer = buf      # (empty on the headless renderer)

var _mats := {}
func _plain_mat(cull: int) -> StandardMaterial3D:
	if not _mats.has(cull):
		var m := StandardMaterial3D.new(); m.cull_mode = cull
		_mats[cull] = m
	return _mats[cull]

## one batch a tick
func _look() -> void:
	if _rows.is_empty(): set_physics_process(false); return
	_at = (_at + 1) % _rows.size()
	var r: Array = _rows[_at]
	var g := instance_from_id(r[0]) as MultiMeshInstance3D
	var a: MultiMesh = r[1]
	if g == null or not is_instance_valid(r[3]) or g.multimesh != a or a.mesh != r[2] or a.instance_count != ((r[3] as MultiMeshInstance3D).multimesh).instance_count:
		_twin.erase(a.get_instance_id())
		_rows.remove_at(_at)
		if g != null:
			if is_instance_valid(r[3]): r[3].queue_free()
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			n_back += 1
			if _log: print("[draw506] changed, casts for itself again: %s" % g.name)
		return
	var t: MultiMeshInstance3D = r[3]
	var b := t.multimesh
	if b.visible_instance_count != a.visible_instance_count: b.visible_instance_count = a.visible_instance_count
	if not t.has_meta(&"o738") and t.visibility_range_end != g.visibility_range_end: t.visibility_range_end = g.visibility_range_end
	if r.size() == 4 and O610.ON:      # o610: once per batch, so the engine keeps both in memory from here on
		if a.instance_count > 0: a.get_instance_transform(0); b.get_instance_transform(0)
		r.append(true)
	if a.buffer != b.buffer:
		_copy(a, b); n_synced += 1
		if _log: print("[draw506] caught up with a change to %s" % g.name)
