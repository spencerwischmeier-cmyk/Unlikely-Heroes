extends RefCounted
## i881 (level 1, PC tier; `--no-i881` = off): a shot that flies through a small prop without a collider (cases, cones, baskets, jars, stools,
## sacks, rugs) knocks chips and a sound out of the prop itself, where it goes in. Before, the prop only tipped, and all the chips came from the
## floor behind it. The shot flies on and still answers on what it ends on; damage, cover and colliders are untouched.
## The answer is the small one (a pellet's) of fx496 / impactfx336 for what the prop is made of (i798's list). Existing effects and sounds only.
## Report: /mnt/project-files/manager/i881/report.md.
const I798 := preload("res://scripts/level/i798/i798.gd")
const H381 := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
const I336 := preload("res://scripts/level/impactfx336/impactfx336.gd")
static var OFF: bool = OS.get_cmdline_user_args().has("--no-i881")
static func on() -> bool: return not OFF and I798.on()

const M319 := preload("res://scripts/level/mem319/mem319.gd")
## the small things a shot flies through -> what they are made of. The cases had no surface in i798's list
const KINDS := ["cone", "duffel", "sandbags", "sawhorse", "mk_jars", "mk_baskets", "mk_stools", "mk_crate_spill", "mk_crate_fruit", "mk_sacks", "mk_spice_sacks",
	"mk_rug_rolls", "mk_tarp_pile"]
const CASES := { "suitcase_teal": "cloth", "suitcase_coral": "cloth", "suitcase_mustard": "cloth" }
const PAUSE := 0.3              # s before the same prop throws chips again. Its own clock: a fast shot often grazes the box a step before it is in
const EVERY := 8                 # frames between two meshes read
static var _tris := {}           # a kind's name -> its triangles (TriangleMesh), read once
static var _todo: Array = []
static var _job: Array = []      # the one being built: [task, name, { tm, ok }]
const NEAR := 0.3                # m between a shot's path and the hit that ended it
static var _hits: Array = []     # the last hits on the world: [place, physics tick, answered as one of these props already]
static var _mine := false
static var stats := { through = 0, own = 0 }

## i656's shot(): a shot of his ended on the world here
static func ended(p: Vector3, as_prop: bool) -> void:
	_hits.append([p, Engine.get_physics_frames(), as_prop])
	if _hits.size() > 16: _hits.pop_front()

## where a shot that went out on the way from a to b really ended (INF = not on the world: it hit a bot or ran out)
static func end_of(a: Vector3, b: Vector3) -> Vector3:
	var f := Engine.get_physics_frames()
	for i in range(_hits.size() - 1, -1, -1):
		var h: Array = _hits[i]
		if f - int(h[1]) <= 2 and Geometry3D.get_closest_point_to_segment(h[0], a, b).distance_squared_to(h[0]) < NEAR * NEAR: _mine = h[2]; return h[0]
	return Vector3.INF

## a stretch a-b that a shot has flown; e = a thing whose box it crossed. e's own hit, if the shot ended on it, was answered already
static func through(r: Node, e: Dictionary, a: Vector3, b: Vector3, stop: bool) -> void:
	if not on(): return
	var s: String = CASES.get(e.name, I798.MADE.get(e.name, ""))
	if s == "" or not _tris.has(e.name) or float(e.get("i881", 0.0)) > r._clock: return
	if stop and _mine and r._dist(e, b) < I798.REACH: stats.own += 1; return
	var at := entry(e, a, b)
	if at.is_empty(): return
	stats.through += 1
	e.i881 = r._clock + PAUSE
	if not H381.play(at[0], at[1], s, "pellet"): I336.play(at[0], at[1], s, "pellet")

## where a-b goes into what is drawn: [place, the way that spot faces], [] = past it
static func entry(e: Dictionary, a: Vector3, b: Vector3) -> Array:
	var tm: TriangleMesh = _tris.get(e.name)
	if tm == null: return []
	var inv: Transform3D = e.inv; var p := inv * a; var q := inv * b
	var h := tm.intersect_segment(p, q)
	if h.is_empty(): return []
	var n := ((h.normal as Vector3) * inv.basis).normalized()       # (transposed inverse: right for a stretched prop too)
	return [inv.affine_inverse() * (h.position as Vector3), n if n.dot(a - b) >= 0.0 else -n]

## i656, once its list is ready: one kind's triangles every few frames, so nothing is read in play
static func list(things: Array) -> void:
	_todo.clear()
	if not on(): return
	var seen := {}
	for e: Dictionary in things:
		if seen.has(e.name) or _tris.has(e.name) or not (e.name in KINDS or CASES.has(e.name)): continue
		seen[e.name] = true; _todo.append([e.name, e.mm.mesh if e.has("mm") else e.mi.mesh])

static func read(frame: int) -> void:
	if not _job.is_empty():                                  # the last one's search tree, built on another thread (9 ms for the rugs)
		if not WorkerThreadPool.is_task_completed(_job[0]): return
		WorkerThreadPool.wait_for_task_completion(_job[0])
		if _job[2].ok: _tris[_job[1]] = _job[2].tm
		_job = []
	if _todo.is_empty() or frame % EVERY != 0: return
	var k: Array = _todo.pop_back(); var f: PackedVector3Array = M319.faces(k[1])
	if f.size() < 3: return
	var o := { tm = TriangleMesh.new(), ok = false }
	_job = [WorkerThreadPool.add_task(func(): o.ok = o.tm.create_from_faces(f)), k[0], o]
	var root := (Engine.get_main_loop() as SceneTree).root; var end := Callable(load("res://scripts/level/i881/i881.gd"), "_end")
	if preload("res://scripts/level/o1016/o1016.gd").ON and not root.tree_exited.is_connected(end): root.tree_exited.connect(end)

## o1016: the game closes: a job nobody comes back for is freed by the engine after GDScript itself is gone, and it crashes there
static func _end() -> void:
	if not _job.is_empty(): WorkerThreadPool.wait_for_task_completion(_job[0]); _job = []
