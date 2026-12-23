extends Node
## lod500 (2026-12-22): the widest groups of small props are drawn a patch at a time, with far versions. `--no-lod500` = off. PC only.
## A MultiMesh is drawn whole, at one detail level picked by its nearest point. A group that spreads over the level (the rock
## spikes under the decks, the junkyard's scrap, the flowers) is therefore always drawn in full, detail that is
## under a pixel and pieces behind the camera included.
##   Patch     its instances go to one MultiMesh per square, so the renderer skips squares out of view and picks detail for each.
##             A square is as large as it must be to keep at least min_tris triangles a draw.
##   Versions  a mesh built in code gets the simpler far versions that the import gives every model file (the engine's own
##             simplifier, picked by the same rule: an error under the pixel limit of the player's detail setting).
## Left alone: groups with a draw distance (it is measured to the group's middle, so patches would come and go elsewhere), moving
## ones, thin wires and rings (TorusMesh), ones a script writes to or whose MultiMesh somebody else holds (cam254's camera pieces are pointed at the patches
## instead), and shaders that use the instance number. The first node stays where it is with no instances shown, and
## the patches are its children, so its owner can still hide or remove it.
## o896 (2026-12-23, `--no-o896` = off): a group that is left because the camera hides a piece of it, or because a piece came or went
## while it was looked at, was left for good, and stayed whole for the rest of the level. It now comes back until it can be taken.
## It also waits for seat109, which sets floating and sunk props on their floor some 900 frames after the build: at 30 frames a second
## that fell between the two looks (six market groups left whole every time, 500,000 triangles), at 20 after the cut, and was lost.
## o982 (`--no-o982`): a piece the camera is hiding no longer holds its group up, it is taken along as it is. A group without camera pieces
## that moved comes back twice too (the terrace's rocks, in some launches). And open237's camera pieces (Look68's scrap) are pointed at the squares
## like cam254's.
const Device := preload("res://scripts/device.gd")
const O732 := preload("res://scripts/level/o732/o732.gd")
static var AGAIN := not OS.get_cmdline_user_args().has("--no-o896")
static var ON := not OS.get_cmdline_user_args().has("--no-lod500")
static var O982 := not OS.get_cmdline_user_args().has("--no-o982")
var take_hidden := O982       # a piece the camera is hiding is taken along as it is, tiny; its handle puts it back in the square (o740 reads the copies' size: not there)
var min_tris := 4000          # (min_tris, wait_s, _range_ok, _far and _added are zone585's hooks)
const MAX_CELL := 200.0       # m
var max_cell := MAX_CELL       # (o740 counts the copies' own scale and may go wider)
var wait_s := 26.0            # s: after the level's look passes (mat362 waits for 24)
const STILL := 6.0            # s its transforms must stay the same before it is taken

var t := 0.0
var stack: Array = []
var cand: Array = []          # [node id, hash of its place and instances]
var _begun := false
var _at := 0.0
var _busy := false
var done := false
var _t0 := 0
var _bufs: Array[PackedFloat32Array] = []      # what the new patches hold (reading it back would wait for the graphics card)
var far := {}                 # mesh id -> [mesh, the mesh with far versions]
var stats := { groups = 0, patches = 0, cam = 0, tris = 0, held = 0, moved = 0, versions = 0, worst_ms = 0.0 }
var later: Array = []         # o896: groups to come back to: [node id, mark or null (to be taken anew), when, tries left]; done waits for them
var left := {}                # and why each one was left the last time: node id -> text (for o896_probe)
var _tries := 0               # those left for the group in hand
var _cam254: Node
var log_on := OS.get_cmdline_user_args().has("--lod500-log")

static func wanted() -> bool: return ON and not Device.phone()

func _process(dt: float) -> void:
	t += dt
	if t < wait_s or Game.level == null: return
	if not _begun and _settling(): return
	if not _begun: _begun = true; stack = [Game.level]
	if not stack.is_empty():
		for k in 500:
			if stack.is_empty(): break
			var n = stack.pop_back()
			if not is_instance_valid(n): continue
			stack.append_array(n.get_children())
			if n is MultiMeshInstance3D and _fits(n): cand.append([n.get_instance_id(), _mark(n)])
		_at = t + STILL
		return
	if t < _at or _busy: return
	if cand.is_empty() and not later.is_empty(): _come_back(); return
	if cand.is_empty():
		if log_on: print("[lod500] %s" % str(stats))
		set_process(false); far.clear(); done = true; return
	_t0 = Time.get_ticks_usec()
	var c: Array = cand.pop_back()
	_tries = int(c[2]) if c.size() > 2 else TRIES
	var g := instance_from_id(int(c[0])) as MultiMeshInstance3D
	if g and g.is_inside_tree() and _fits(g):
		if _mark(g) != int(c[1]):
				stats.moved += 1; _again(g, "moved")
				if log_on: print("[lod500] left, it moves: %s" % Game.level.get_path_to(g))
		else:
			_busy = true
			await _split(g)
			_busy = false
	stats.worst_ms = maxf(stats.worst_ms, (Time.get_ticks_usec() - _t0) / 1000.0)

## o896: seat109 has not put its props on the floor yet (it frees itself after that)
const SETTLE_MAX := 120.0     # s
func _settling() -> bool:
	return AGAIN and t < SETTLE_MAX and Game.level.has_node(^"Seat109")

const TRIES := 10
const BACK := 2.0             # s between two looks at a group a piece of which is hidden

## o896: this group could not be taken now. One of the camera's prop groups is looked at again (its pieces come and go with the camera),
## until it lay still or changed TRIES times. A group somebody else holds or moves is left for good, as before
func _again(g: MultiMeshInstance3D, why: String, back := true) -> void:
	left[g.get_instance_id()] = why
	if log_on: print("[lod500] left: %s (%s, %d x %d tris, %.0f s)" % [Game.level.get_path_to(g), why, g.multimesh.instance_count, _tris(g.multimesh.mesh), t])
	if AGAIN and back and (_tries > 1 and not _holders(g.multimesh).is_empty() or O982 and _tries > TRIES - 2): later.append([g.get_instance_id(), null, t + BACK, _tries - 1])

## the first group whose time has come: look at it, and if it lies still for STILL seconds it goes back in the queue. (Whether a piece is
## hidden is asked first: reading the instances waits for the graphics card.)
func _come_back() -> void:
	for i in later.size():
		var e: Array = later[i]
		if t < e[2]: continue
		var g := instance_from_id(int(e[0])) as MultiMeshInstance3D
		if g == null or not g.is_inside_tree(): later.remove_at(i); return
		if not g.is_visible_in_tree() or (not take_hidden and _holders(g.multimesh).any(func(h): return h[0].hid)): e[1] = null; e[2] = t + BACK; continue
		if e[1] == null: e[1] = _mark(g); e[2] = t + STILL; return
		later.remove_at(i); cand.append([e[0], e[1], e[3]]); return

## the work is spread over frames: true when this frame has had its share
func _over(ms := 1.0) -> bool: return Time.get_ticks_usec() - _t0 > ms * 1000.0
func _next() -> void:
	var ms := (Time.get_ticks_usec() - _t0) / 1000.0
	if log_on and ms > 4.0: print("[lod500] a step of %.1f ms (line %s)" % [ms, str(get_stack()[1].line) if get_stack().size() > 1 else "?"])
	stats.worst_ms = maxf(stats.worst_ms, ms)
	await get_tree().process_frame
	_t0 = Time.get_ticks_usec()

func _mark(g: MultiMeshInstance3D) -> int: return hash([g.global_transform, g.multimesh.buffer])

static func _tris(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		if m is ArrayMesh:
			var k: int = m.surface_get_array_index_len(i)
			n += (k if k > 0 else m.surface_get_array_len(i)) / 3
		else:
			var a := m.surface_get_arrays(i)
			n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n

func _fits(g: MultiMeshInstance3D) -> bool:
	var mm := g.multimesh
	if g.get_script() != null or mm == null or mm.mesh == null or not g.is_visible_in_tree(): return false
	if not _range_ok(g) or g.custom_aabb.has_volume(): return false
	if mm.transform_format != MultiMesh.TRANSFORM_3D or mm.visible_instance_count >= 0 or mm.instance_count < 8 or mm.custom_aabb.has_volume(): return false
	if DisplayServer.get_name() == "headless": return false       # (the dummy renderer keeps no instances)
	if _tris(mm.mesh) * mm.instance_count < min_tris * 4: return false
	for i in mm.mesh.get_surface_count():
		if mm.mesh is ArrayMesh and mm.mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: return false
		for m: Material in [g.material_override, g.material_overlay, mm.mesh.surface_get_material(i)]:
			while m:
				if m is ShaderMaterial and m.shader and m.shader.code.contains("INSTANCE_ID"): return false
				m = m.next_pass
	return true

func _range_ok(g: MultiMeshInstance3D) -> bool: return g.visibility_range_end <= 0.0 and g.visibility_range_begin <= 0.0 and g.visibility_parent.is_empty()
func _added(_g: MultiMeshInstance3D, made: Array[MultiMeshInstance3D]) -> void: O732.join(made, _bufs)      # far patches are drawn together

## its handles in cam254 (each holds the MultiMesh once), or [] when somebody else holds it too
func _holders(mm: MultiMesh) -> Array:
	var out: Array = []
	if not is_instance_valid(_cam254): _cam254 = Game.level.get("cam254") if Game.level.get("cam254") else Game.level.find_child("Cam254", true, false)
	var c = _cam254
	if c and c.get("handles") != null:
		for e in c.handles:
			for it in e.inst: if it[0] == mm: out.append([e, it])
	if O982:
		if _live == null: _live = Game.level.find_child("Open237Live", true, false)
		if _live: for e in _live._hs: for it in e.inst: if it[0] == mm: out.append([e, it])
	return out
var _live: Node = null

func _split(g: MultiMeshInstance3D) -> void:
	var mm := g.multimesh
	var hs := _holders(mm)
	for h in hs: if h[0].hid and not take_hidden: stats.held += 1; _again(g, "a piece is hidden"); return           # (by the camera, this moment)
	if mm.get_reference_count() > 2 + hs.size():      # the node, `mm`, and cam254's
		stats.held += 1; _again(g, "held by somebody", false)
		if log_on: print("[lod500] left, %d others hold it: %s" % [mm.get_reference_count() - 2 - hs.size(), Game.level.get_path_to(g)])
		return
	await _next()
	if not is_instance_valid(g) or not g.is_inside_tree(): return
	var place := g.global_transform
	var tr := _tris(mm.mesh)
	var buf := mm.buffer
	var st := buf.size() / mm.instance_count
	var pos := PackedVector2Array()
	for i in mm.instance_count:
		var o := place * Vector3(buf[i * st + 3], buf[i * st + 7], buf[i * st + 11])
		pos.append(Vector2(o.x, o.z))
	var size := 32.0
	var cells := {}
	while true:
		cells = {}
		for i in pos.size():
			var k := Vector2i((pos[i] / size).floor())
			if not cells.has(k): cells[k] = PackedInt32Array()
			cells[k].append(i)
		if cells.size() < 2 or tr * mm.instance_count / cells.size() >= min_tris: break
		size *= 1.4
	if size > max_cell: return                  # (the sky's domes and glowing rings: far versions broke the thin rings up)
	await _next()
	var mesh := _far(mm.mesh)
	await _next()
	if cells.size() < 2 and mesh == mm.mesh: return
	var inst: Array = g.get_property_list().map(func(p): return String(p.name)).filter(func(p): return p.begins_with("instance_shader_parameters/"))
	await _next()
	var made: Array[MultiMeshInstance3D] = []
	var bufs: Array[PackedFloat32Array] = []
	var spot := {}            # instance -> [MultiMesh, its number there]
	for k in cells:
		if _over(): await _next()
		if not is_instance_valid(g): break
		var ids: PackedInt32Array = cells[k]
		var m2 := MultiMesh.new()
		m2.transform_format = MultiMesh.TRANSFORM_3D; m2.use_colors = mm.use_colors; m2.use_custom_data = mm.use_custom_data
		m2.physics_interpolation_quality = mm.physics_interpolation_quality
		m2.mesh = mesh; m2.instance_count = ids.size()
		var b := PackedFloat32Array()
		for j in ids.size():
			b.append_array(buf.slice(ids[j] * st, (ids[j] + 1) * st))
			spot[ids[j]] = [m2, j, bufs.size()]
		m2.buffer = b; bufs.append(b)
		var n := MultiMeshInstance3D.new(); n.name = "Patch%d_%d" % [k.x, k.y]
		for p in ["layers", "cast_shadow", "material_override", "material_overlay", "transparency", "extra_cull_margin", "lod_bias", "gi_mode", "ignore_occlusion_culling", "sorting_offset", "sorting_use_aabb_center", "physics_interpolation_mode"]: n.set(p, g.get(p))
		for p in inst: n.set(p, g.get(p))
		n.multimesh = m2
		made.append(n)
	await _next()
	# (it may have been moved, hidden piece by piece or taken by somebody meanwhile)
	var ok := is_instance_valid(g) and g.is_inside_tree() and g.multimesh == mm and g.global_transform == place and mm.visible_instance_count < 0
	hs = _holders(mm)
	ok = ok and (take_hidden or not hs.any(func(h): return h[0].hid)) and mm.get_reference_count() <= 2 + hs.size() and hs.all(func(h): return spot.has(h[1][1])) and mm.buffer == buf
	if not ok:
		if log_on: print("[lod500] left, it changed meanwhile: %s" % Game.level.get_path_to(g))
		for n in made: n.free()
		stats.held += 1
		if is_instance_valid(g) and g.is_inside_tree() and g.multimesh == mm: _again(g, "changed while it was cut")
		return
	for n in made: g.add_child(n)
	for h in hs: if h[0].hid: _whole(bufs[spot[h[1][1]][2]], spot[h[1][1]][1] * st, h[1][2])
	_bufs = bufs; _added(g, made); _bufs = []
	for h in hs:
		var s: Array = spot[h[1][1]]
		stats.cam += 1
		h[1][0] = s[0]; h[1][1] = s[1]
	mm.visible_instance_count = 0
	left.erase(g.get_instance_id())
	stats.groups += 1; stats.patches += cells.size(); stats.tris += tr * mm.instance_count
	if log_on: print("[lod500] %s: %d x %d tris in %d patches of %.0f m%s" % [Game.level.get_path_to(g), mm.instance_count, tr, cells.size(), size, "" if mesh == mm.mesh else ", far versions made"])

## o982 beside o732: a piece the camera hides this moment is tiny in its square (its handle puts it back), but the stand-in for far away
## has no handle, so it gets the piece in full
static func _whole(b: PackedFloat32Array, at: int, x: Transform3D) -> void:
	for r in 3:
		b[at + r * 4] = x.basis.x[r]; b[at + r * 4 + 1] = x.basis.y[r]; b[at + r * 4 + 2] = x.basis.z[r]; b[at + r * 4 + 3] = x.origin[r]

## the same mesh with far versions (itself if it has them, or the simplifier finds none)
func _far(m: Mesh) -> Mesh:
	var id := m.get_instance_id()
	if far.has(id): return far[id][1]
	far[id] = [m, m]
	if _tris(m) < 24 or m is TorusMesh or (m is ArrayMesh and m.get_blend_shape_count() > 0): return m
	var im := ImporterMesh.new()
	for i in m.get_surface_count():
		if m is ArrayMesh and not RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []).is_empty(): return m
		var a := m.surface_get_arrays(i)
		for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES]: if a[c] != null: return m
		if a[Mesh.ARRAY_INDEX] == null:
			var s := SurfaceTool.new(); s.create_from_arrays(a); s.index(); a = s.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_material(i), "", m.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if m is ArrayMesh else 0)
	im.generate_lods(60.0, 25.0, [])
	var any := false
	for i in im.get_surface_count(): any = any or im.get_surface_lod_count(i) > 0
	if any: far[id][1] = im.get_mesh(); stats.versions += 1
	return far[id][1]
