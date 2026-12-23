extends Node
## o738: a small piece stops casting its sun shadow where that shadow is too small to see. PC tier only (made next to pop222).
## `--no-o738` turns it off, `--o738-log` prints what it did, `--o738-px=<n>` another limit than PX.
##
## The sun's two far cascades (16 to 160 m, blended) hold most of the shadow pass, and many of the pieces drawn there are bolts, handles,
## thin rails and little boxes whose shadow is a pixel or two wide. A shadow is as wide as the piece's middle dimension, so that gives the
## distance where it falls under PX pixels at the game's lens. From there on the piece casts nothing; the piece itself is drawn as before.
##   - Only a shadows-only stand-in can have a distance of its own (pop222's, draw506's, shadow613's, o641's). A MultiMesh that still casts
##     for itself gets one here, on the same MultiMesh, so nothing has to be kept in step.
##   - The engine measures to the middle of a node's box, so a group's distance reaches its furthest copy.
##   - The shadow can land nearer to the camera than the piece hangs: how far it falls along the sun is added.
## Breakable crates (about 75, never batched because they wobble and break) drew seven shadows each: five surfaces with materials of their own for
## the hit flash, and two brass badges lying flat on the sides. They cast from one shared mesh now, and the badges not at all.
## In draw506.gd: market stalls, the fish stall and suitcases it had left casting surface by surface.
## Left alone: draw498's merged batches (a batch reaches as far as its largest piece) and single pieces that cast for themselves (few draws).
const Device := preload("res://scripts/device.gd")
const D498 := preload("res://scripts/level/draw498/draw498.gd")
const O628 := preload("res://scripts/level/o628/o628.gd")
const L572 := preload("res://scripts/level/lod572/lod572.gd")
const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
const PX := 2.0                  # pixels, at 1080 lines or the screen's own if it has more
const FOV := 58.0                # camera_rig's lens
const NEAR := 15.0               # m: no shadow ends closer than this
const SLACK := 5.0
const NO_FLOOR := 60.0           # m a shadow is taken to fall where no floor is found
const RAYS := 12                 # copies of a group whose fall is looked up
const SLICE_US := 1200
static var _a := OS.get_cmdline_user_args()
var done := false
var stats := { stand_ins = 0, groups = 0, crates = 0, most_us = 0, us = 0 }
var _t := 0.0
var _started := false
var _stack: Array[int] = []
var _k := 0.0                    # metres of distance per metre of width
var _max := 160.0                # the sun's shadow distance
var _dir := Vector3.DOWN
var _log := _a.has("--o738-log")
var _q := PhysicsRayQueryParameters3D.new()

static var USE := not _a.has("--no-o738")
static func wanted() -> bool:
	return Device.tier() == "pc" and USE and not _a.has("--no-pop222") \
		and (RenderingServer.get_current_rendering_method() == "forward_plus" or _a.has("--pop222-force"))

func _physics_process(dt: float) -> void:      # (rays, and MultiMeshes are read in physics ticks)
	_t += dt
	if not _started:
		if _t < 20.0 or (_t < 260.0 and not _ready_for_us()): return
		_start()
		return
	if _crates(): return
	var t0 := Time.get_ticks_usec()
	while not _stack.is_empty() and Time.get_ticks_usec() - t0 < SLICE_US:
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null or not n.is_inside_tree() or n.name == "SkyWorld" or n.name == "Traffic": continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is MeshInstance3D or n is MultiMeshInstance3D: _look(n)
	var us := Time.get_ticks_usec() - t0
	stats.us += us; stats.most_us = maxi(stats.most_us, us)
	if _stack.is_empty():
		done = true; set_physics_process(false)
		if _log: print("[o738] %s" % stats)

## everything that makes stand-ins or sets draw distances has finished
func _ready_for_us() -> bool:
	var p := get_parent()
	var d := p.get_node_or_null("Draw506")
	if d != null and d._state != 3: return false
	for s in ["O641", "Shadow613", "O634", "Zone585"]:
		var n := p.get_node_or_null(s)
		if n != null and not n.done: return false
	return true

func _start() -> void:
	_started = true
	var sun: DirectionalLight3D = Game.main.get("sun") if Game.main else null
	if sun == null: set_physics_process(false); return
	_max = sun.directional_shadow_max_distance
	_dir = -sun.global_basis.z.normalized()
	var px := PX
	for s in _a: if s.begins_with("--o738-px="): px = maxf(0.1, s.get_slice("=", 1).to_float())
	_k = maxf(1080.0, DisplayServer.screen_get_size().y) * 0.5 / tan(deg_to_rad(FOV * 0.5)) / px
	_q.collision_mask = 1
	_stack = [get_parent().get_instance_id()]

## the crates first; true while there is work left. One mesh is read a tick, its far versions are made on a worker thread
static var _boxes := {}              # name of the crate's mesh node -> its shadow mesh (null: can't be joined)
var _bodies = null
var _tid := -1
var _job: Array = []                 # [name, points and indices, joined arrays, far versions]
func _crates() -> bool:
	if _bodies == null:
		_bodies = []
		for c in get_tree().get_nodes_in_group("crate"):
			if c.get("model") == null or not String(c.name).begins_with("Crate"): continue
			for b in (c.model as Node).find_children("*_body", "MeshInstance3D", true, false):
				if b.cast_shadow == ON and b.mesh is ArrayMesh and b.skin == null and b.get_node_or_null("P222Shadow") == null: _bodies.append(b)
	if _tid >= 0:
		if not WorkerThreadPool.is_task_completed(_tid): return true
		WorkerThreadPool.wait_for_task_completion(_tid); _tid = -1
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _job[2], [], _job[3])
		am.surface_set_material(0, StandardMaterial3D.new())
		_boxes[_job[0]] = am
	while not (_bodies as Array).is_empty():
		var b = _bodies.back()
		if not is_instance_valid(b) or not (b as Node).is_inside_tree(): _bodies.pop_back(); continue
		if not _boxes.has(b.name):
			_boxes[b.name] = null
			var a: Array = []
			var same := true
			for s in b.mesh.get_surface_count(): same = same and _cull(b.get_active_material(s)) == 0
			if same: a = O628.read(b.mesh)
			if a.is_empty(): continue
			_job = [b.name, a, null, null]
			_tid = WorkerThreadPool.add_task(_join.bind(_job), false, "o738")
			return true
		_bodies.pop_back()
		if _boxes[b.name] == null: continue
		var t := MeshInstance3D.new()
		t.name = "P222Shadow"
		t.mesh = _boxes[b.name]
		t.cast_shadow = ONLY
		t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		t.layers = b.layers
		b.cast_shadow = OFF
		b.add_child(t)
		stats.crates += 1
		var c: Node = b
		while c != null and not c.is_in_group("crate"): c = c.get_parent()
		if c != null: for k in c.get_children(): if k is MeshInstance3D: k.cast_shadow = OFF      # the badges
	return false

## as draw506's rule, for the crates' plain materials
static func _cull(m: Material) -> int:
	if not (m is StandardMaterial3D) or m.next_pass != null or m.grow or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return -1
	return m.cull_mode

static func _join(j: Array) -> void:
	j[2] = D498.weld(j[1][0], j[1][1])
	j[3] = L572.lods(j[2])

func _exit_tree() -> void:
	if _tid >= 0: WorkerThreadPool.wait_for_task_completion(_tid); _tid = -1

func _look(g: GeometryInstance3D) -> void:
	if g.has_meta(&"draw498") or g.get_script() != null or g.visibility_range_begin > 0.0 or not g.visibility_parent.is_empty(): return
	var mm: MultiMesh = null
	var mesh: Mesh = null
	if g is MultiMeshInstance3D:
		mm = (g as MultiMeshInstance3D).multimesh
		if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D: return
		mesh = mm.mesh
	else:
		if (g as MeshInstance3D).skin != null: return
		mesh = (g as MeshInstance3D).mesh
	if mesh == null or not (g.cast_shadow == ONLY or (g.cast_shadow == ON and mm != null)): return
	var end := _end(g, mesh.get_aabb(), mm)
	if end <= 0.0 or (g.visibility_range_end > 0.0 and end >= g.visibility_range_end): return
	if g.cast_shadow == ONLY:
		_limit(g, end); stats.stand_ins += 1
	elif _plain(g) and end < _max * 0.9:
		var t := MultiMeshInstance3D.new()
		t.name = "P222Shadow"            # (other passes leave a piece with one alone)
		t.multimesh = mm
		t.material_override = g.material_override
		t.cast_shadow = ONLY
		t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		t.layers = g.layers              # set before it enters the tree (pc-crash rule)
		t.custom_aabb = g.custom_aabb
		t.extra_cull_margin = g.extra_cull_margin
		_limit(t, end)
		g.cast_shadow = OFF
		g.add_child(t)
		stats.groups += 1
	if _log: print("[o738]   %.0f m %s" % [end, get_parent().get_path_to(g)])

static func _limit(g: GeometryInstance3D, end: float) -> void:
	g.set_meta(&"o738", [g.visibility_range_end, g.visibility_range_end_margin, g.visibility_range_fade_mode])     # as it was (draw506 leaves a stand-in with this alone)
	g.visibility_range_end = end
	g.visibility_range_end_margin = 1.0
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

## nothing the stand-in would have to copy and keep in step
static func _plain(g: GeometryInstance3D) -> bool:
	if g.material_overlay != null or g.get_node_or_null("P222Shadow") != null: return false
	for p in g.get_property_list():
		if (p.name as String).begins_with("instance_shader_parameters/") and g.get(p.name) != null: return false
	return true

## the distance from the middle of g's box where its last shadow is under the limit; 0: past the sun's reach anyway
func _end(g: GeometryInstance3D, ab: AABB, mm: MultiMesh) -> float:
	if mm == null:
		var r := _reach(g.global_transform, ab)
		return 0.0 if r >= _max else r + _fall(g.global_transform * ab.get_center())
	var n := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	if n == 0: return 0.0
	var mid := g.global_transform * g.get_aabb().get_center()
	var far := 0.0; var fall := 0.0
	var step := maxi(1, n / RAYS)
	for i in n:
		var x := g.global_transform * mm.get_instance_transform(i)
		var r := _reach(x, ab)
		if r >= _max: return 0.0
		var c := x * ab.get_center()
		far = maxf(far, r + c.distance_to(mid))
		if i % step == 0: fall = maxf(fall, _fall(c))
	return far + fall

func _reach(x: Transform3D, ab: AABB) -> float:
	var s := x.basis.get_scale().abs() * ab.size
	var width := s.x + s.y + s.z - maxf(s.x, maxf(s.y, s.z)) - minf(s.x, minf(s.y, s.z))
	return maxf(NEAR, width * _k)

## how far a shadow falls from here: along the sun to what it meets first, or to the floor below if that is further
func _fall(from: Vector3) -> float:
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state
	_q.from = from; _q.to = from + _dir * _max
	var h := space.intersect_ray(_q)
	var d: float = NO_FLOOR if h.is_empty() else from.distance_to(h.position)
	_q.to = from + Vector3.DOWN * _max
	h = space.intersect_ray(_q)
	if not h.is_empty(): d = maxf(d, (from.y - h.position.y) / maxf(0.1, -_dir.y))
	return d + SLACK
