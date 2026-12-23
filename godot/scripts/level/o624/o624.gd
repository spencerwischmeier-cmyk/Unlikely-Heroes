extends Node
## o624 (2026-12-22): the Crane Bot's arrival no longer freezes the picture. Measured in the Container Row and Crane Bot
## fights with spike294's logger and a script profiler that stops on every slow frame. `--no-o624` = off; PC only.
##   PARTS  the frame he arrives in made every one-off mesh of his (rig514's jacks and jib mount, boss543's frames and roof
##          lamps, mag515's two magnet posts) and drew their materials' textures in. Their own makers keep them by key, so
##          asking for them here, one a few frames, as Vesk comes near the yard, leaves only the lookups for that frame.
##   RAYS   the first camera ray at a big mesh sorts its triangles in that frame (cam187 at the magnet posts just after he
##          lands, cam269 at his cab, base and magnet when the lens first comes near). A worker thread sorts them ahead,
##          and the two cameras find them in their own lists.
##   COATS  his jib is 140 pieces in 5 materials and every piece got its own copy (13 ms there, and 140 glow writes every
##          physics step of the fight). One copy per material now: all of his copies are always set together.
## Nothing is spawned or drawn early, no random number is used, and a part that is asked for first is made on the spot as before.
## `--o624-log` prints each step's time; `--o624-check` compares every kept triangle set with the engine's own.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const Look := preload("res://scripts/level/hazards/look.gd")
const R514 := preload("res://scripts/level/rig514/rig514.gd")
const B543 := preload("res://scripts/level/boss543/boss543.gd")
const M515 := preload("res://scripts/level/mag515/mag515.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const Finale := preload("res://scripts/chars/crane_finale.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o624") and Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--o624-check")
static var LOG := CHECK or OS.get_cmdline_user_args().has("--o624-log")
const NEAR := 110.0          # m from the arena's middle
const GAP := 6               # frames between two parts
const BIG := 500             # triangles: a smaller mesh is not worth a thread
## the boxes mag515's post is put together from (its costliest part): made a few at a time first
const BOXES := [Vector3(0.42, 8.0, 0.42), Vector3(0.11, 8.0, 0.11), Vector3(0.53, 0.3, 0.53), Vector3(0.54, 0.34, 0.54), Vector3(0.9, 0.12, 0.9), Vector3(0.07, 0.42, 0.16), Vector3(3.9, 0.07, 0.36), Vector3(3.86, 0.26, 0.08), Vector3(0.09, 0.25, 0.3), Vector3(0.09, 0.42, 0.42), Vector3(0.6, 0.14, 0.6), Vector3(0.24, 0.24, 0.24), Vector3(0.52, 1.0, 0.8), Vector3(0.62, 0.09, 0.88), Vector3(0.5, 0.12, 0.74), Vector3(0.05, 0.86, 0.68), Vector3(0.06, 0.06, 0.66), Vector3(0.06, 0.44, 0.06), Vector3(0.03, 0.03, 0.4), Vector3(0.1, 0.06, 0.16), Vector3(0.34, 0.26, 0.3)]
const MODELS := ["res://models/chars/crane_base.glb", "res://models/chars/crane_cab.glb", "res://models/chars/crane_magnet.glb", "res://models/chars/crane_boom.glb"]

var _keep: Array = []        # the models, so they stay in memory until he comes
var _rays: Array[Mesh] = []  # meshes to sort
var _task := -1
var _faces: Array = []       # the surfaces of the one being sorted
var _out: TriangleMesh = null

func _ready() -> void:
	_run()

func _run() -> void:
	if not await F.wait(self, 0.5): return      # (Game.level is set once the level is built)
	var arena: Rect2 = Game.level.islands.get("arena", Rect2()) if Game.level else Rect2()
	if arena.size.x <= 0.0: queue_free(); return
	var c := arena.get_center()
	while true:
		if not await F.wait(self, 0.5): return
		var p: Node3D = Game.player
		if p != null and Vector2(p.global_position.x, p.global_position.z).distance_to(c) < NEAR and not V176.fight_on(): break
	for step in _parts():
		for i in GAP: if not await F.frame(self): return
		var t0 := Time.get_ticks_usec()
		(step[1] as Callable).call()
		if LOG: print("[o624] %s %.1f ms" % [step[0], (Time.get_ticks_usec() - t0) / 1000.0])
	for m in _rays:
		if not await F.frame(self): return
		await _sort(m)
		if not is_inside_tree(): return
	_rays.clear()

## o731: the same parts made with the level, before the title (the models stay with _run); _run then finds them made
static func draw_all() -> void:
	if not ON: return
	var w: Node = new()
	for step in w._parts():
		if String(step[0]).ends_with(".glb"): continue
		var t0 := Time.get_ticks_usec()
		(step[1] as Callable).call()
		if LOG: print("[o624] with the level: %s %.1f ms" % [step[0], (Time.get_ticks_usec() - t0) / 1000.0])
	w.free()

func _parts() -> Array:
	var out: Array = [["worn paint", _paint]]
	for s in [-1.0, 1.0]:
		if R514.ON: out.append(["jack %d" % s, func(): _throw(func(o): R514.build(o, s))])
	if R514.ON: out.append(["jib mount", func(): _throw(func(o): R514.mount(o))])
	if B543.ON:
		out.append(["visor frame", func(): _glow(Vector3(0.62, 0.2, 0.08), 0)])
		out.append(["port frame", func(): _glow(Vector3(1.0, 0.22, 0.06), 6)])
		out.append(["roof lamp", _lamp])
	if M515.ON and not Finale.off():
		for k in [M515.YELLOW, M515.RED, M515.DARK, M515.BLACK, M515.BRIGHT, "hazard"]: out.append([k, func(): Look.mat(k)])
		out.append(["magnet head", func(): _big(M515._part("head", 0.0, M515._head)); _want(M515._coil())])
		for i in range(0, BOXES.size(), 6): out.append(["post boxes", func(): for b in BOXES.slice(i, i + 6): D505.box(b)])
		for s in [-1.0, 1.0]:
			var post := Vector3(3.2 * s, 0, 0)      # (as crane_finale's MagnetPost places them)
			out.append(["magnet post %d" % s, func(): _big(M515._part("post", s, func(b): M515._post(b, post, post - Vector3(0.65 * s, 0, 0), s)))])
	for p in MODELS: if ResourceLoader.exists(p): out.append([p.get_file(), func(): _model(p)])
	return out

func _paint() -> void:
	var m := StandardMaterial3D.new(); preload("res://scripts/level/metal507/metal507.gd").wear(m, 1.0); _keep.append(m)

## runs a maker that hangs its part on a node, then drops the node: the mesh stays in the maker's list
func _throw(f: Callable) -> void:
	var o := Node3D.new(); f.call(o); o.free()

func _glow(size: Vector3, slats: int) -> void:
	var g := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; g.mesh = b
	B543.frame(g, slats); g.free()

func _lamp() -> void:
	var g := MeshInstance3D.new(); g.material_override = StandardMaterial3D.new()
	B543.lamp(g); g.free()

func _big(parts: Array) -> void:
	for p in parts: Look.mat(p[1]); _want(p[0])

func _want(m: Mesh) -> void:
	var n := 0
	for s in m.get_surface_count(): n += _count(m, s)
	if m is ArrayMesh and n >= BIG and not _rays.has(m): _rays.append(m)

func _count(m: Mesh, s: int) -> int:
	if not (m is ArrayMesh) or (m as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return 0
	var ix := (m as ArrayMesh).surface_get_array_index_len(s)
	return (ix if ix > 0 else (m as ArrayMesh).surface_get_array_len(s)) / 3

## (hitch200 has them in memory on a real renderer; headless they are read here, not in his arrival frame)
func _model(path: String) -> void:
	var ps: PackedScene = load(path)
	if ps == null: return
	_keep.append(ps)
	var st := ps.get_state()
	for i in st.get_node_count():
		for k in st.get_node_property_count(i):
			var v = st.get_node_property_value(i, k)
			if v is Mesh: _want(v)

# ---------------------------------------------------------------- RAYS
func _sort(m: Mesh) -> void:
	var cams: Array = []
	for n in ["Cam187", "Cam269"]:
		var c: Node = Game.level.get_node_or_null(n)
		if c != null and c.get("_tris") is Dictionary and not (c._tris as Dictionary).has(m): cams.append(c)
	if cams.is_empty(): return
	_faces = []; _out = null
	for s in m.get_surface_count(): if _count(m, s) > 0: _faces.append(m.surface_get_arrays(s))
	_task = WorkerThreadPool.add_task(_make, false, "o624 triangles")
	while not WorkerThreadPool.is_task_completed(_task):
		if not await F.frame(self): return
	WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	_faces = []
	if _out == null: return
	if CHECK: _check(m, _out)
	for c in cams:
		if is_instance_valid(c) and not (c._tris as Dictionary).has(m): c._tris[m] = _out
	if LOG: print("[o624] triangles of %s ready (%d)" % [m.resource_name if m.resource_name != "" else str(m.get_instance_id()), _out.get_faces().size() / 3])

func _make() -> void:
	var f := PackedVector3Array()
	for a in _faces:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_INDEX] is PackedInt32Array and not (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			for i in (a[Mesh.ARRAY_INDEX] as PackedInt32Array): f.append(v[i].snappedf(0.0001))     # (snapped as the engine does)
		else:
			for p in v: f.append(p.snappedf(0.0001))
	var tm := TriangleMesh.new()
	if not f.is_empty() and tm.create_from_faces(f): _out = tm

func _exit_tree() -> void:
	if _task != -1: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

func _check(m: Mesh, tm: TriangleMesh) -> void:
	var g := m.generate_triangle_mesh()
	var b := m.get_aabb().grow(0.5)
	var r := RandomNumberGenerator.new(); r.seed = 624
	var bad := 0
	for i in 200:
		var o := b.position + b.size * Vector3(r.randf(), r.randf(), r.randf())
		var d := (b.position + b.size * Vector3(r.randf(), r.randf(), r.randf()) - o).normalized()
		var x := tm.intersect_ray(o, d); var y := g.intersect_ray(o, d)
		if x.is_empty() != y.is_empty() or (not x.is_empty() and (x.position as Vector3).distance_to(y.position) > 0.001): bad += 1
	print("[o624-check] %s: %d of 200 rays differ" % [m.resource_name, bad])
