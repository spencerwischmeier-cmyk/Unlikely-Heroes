extends RefCounted
## o639 (2026-12-22): g630's looks for the warm-up (PC). g630 refills the meshes that have thin rods in mid-play, with one more vertex
## channel (another layout) and its rods shader set on the RenderingServer, so each of those looks was built in play.
## Its search for rods runs on worker threads from the build on; behind the title this reads what it found and works out the same looks,
## with the very shader objects g630 will use. Off with `--no-o631`.
const G630 := preload("res://scripts/level/g630/g630.gd")
const FR := preload("res://scripts/level/flake265/flake265.gd")
const O1021 := preload("res://scripts/level/o1021/o1021.gd")
const LOD511 := preload("res://scripts/level/lod511/lod511.gd")
var _node: Node = null
var _pieces: Array = []      # [piece, mesh, may pop222 fade it]

func piece(w, g: GeometryInstance3D, me: Mesh) -> void:
	if _node == null and G630.wanted(): _node = w.L.get_node_or_null("G630")
	if _node == null or not me is ArrayMesh: return
	_pieces.append([g, me, g.visibility_range_end * w.WIDEN >= w.POP.MIN_END and g.visibility_range_begin <= 0.0])

func last(w) -> void:
	if _node == null: return
	var frames := 0; var t0 := Time.get_ticks_msec()
	while (frames < 900 or O1021.ON and Time.get_ticks_msec() - t0 < O1021.WAIT_MS) and not (LOD511.pending.is_empty() and G630._jobs.values().all(func(j: Dictionary) -> bool: return WorkerThreadPool.is_task_completed(j.task))):
		LOD511.settle()          # (it hands its meshes on to g630, and rests while the title is up)
		frames += 1
		if not await FR.frame(w): return
	if not is_instance_valid(_node): return
	_node._crisp = _node.get_parent().get_node_or_null("Img496")
	var pop: Node = _node.get_parent().get_node_or_null("Pop222")
	var met := {}
	if O1021.ON: _pieces = _pieces.filter(func(e: Array) -> bool: return typeof(e[0]) == TYPE_NIL or is_instance_valid(e[0]))      # (a piece freed meanwhile equals null, and stopped the whole pass with an error)
	for e: Array in _pieces: met[e[1].get_instance_id()] = true
	for id: int in G630._jobs: if not met.has(id): _pieces.append([null, G630._jobs[id].mesh, false])      # (hung up later)
	for e: Array in _pieces:
		var job = G630._jobs.get(e[1].get_instance_id())
		if job == null or not WorkerThreadPool.is_task_completed(job.task) or e[0] != null and not is_instance_valid(e[0]): continue
		for s in mini((e[1] as Mesh).get_surface_count(), job.found.size()):
			if job.found[s].is_empty(): continue
			var m: Material = e[0].material_override if e[0] != null else null
			if m == null: m = (e[0] as MeshInstance3D).get_active_material(s) if e[0] is MeshInstance3D else (e[1] as Mesh).surface_get_material(s)
			if m == null: continue
			var lay := "%d/3" % ((e[1] as ArrayMesh).surface_get_format(s) | Mesh.ARRAY_FORMAT_CUSTOM0 | (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
			_look(w, m, lay)
			if e[2] and pop != null: _look(w, _faded(m, pop, w), lay)
			if e[0] is MultiMeshInstance3D: _line(w, _faded(m, pop, w) if e[2] and pop != null else m, lay)
	_pieces.clear()
	if O1021.ON and is_instance_valid(_node): O1021.rods(w, _node)

func _look(w, m: Material, lay: String) -> void:
	if m == null: return
	var k := "rods %d@%s" % [m.get_instance_id(), lay]
	if w._seen.has(k): return
	w._seen[k] = true
	var held: Material = _node._made(m)      # (not _hold: its notes stay for the real pass)
	w._want(held if held != null else m, null, lay)

## img495 and img496 draw flat painted batches with thin pieces in the line version of the crisp shader
func _line(w, m: Material, lay: String) -> void:
	var sm := m as StandardMaterial3D
	if sm == null or not sm.vertex_color_use_as_albedo or sm.uv1_triplanar or sm.albedo_texture != null or _node._crisp == null or G630.I496.odd(sm) != "": return
	var line := ShaderMaterial.new(); line.shader = G630.I497.I495.LINE
	var c: ShaderMaterial = _node._crisp.plain(sm, line)
	c.shader = _node._with_rods(c.shader.code)
	if c.shader != null: w._want(c, null, lay)

var _fades := {}
## as pop222 will make it
func _faded(m: Material, pop: Node, w) -> Material:
	var id := m.get_instance_id()
	if _fades.has(id): return _fades[id]
	_fades[id] = null
	var sm := m as StandardMaterial3D
	if sm != null and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and sm.next_pass == null and sm.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED and not sm.emission_enabled:
		var d := sm.duplicate() as StandardMaterial3D
		d.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		d.distance_fade_min_distance = 200.0; d.distance_fade_max_distance = 100.0
		_fades[id] = d
	elif m is ShaderMaterial and (m as ShaderMaterial).shader != null and w.POP.SHADERS.has(String((m as ShaderMaterial).shader.resource_path).get_file()):
		_fades[id] = pop._copy_shader(m, 0.0, -1.0, -1.0, 0.0)
	return _fades[id]
