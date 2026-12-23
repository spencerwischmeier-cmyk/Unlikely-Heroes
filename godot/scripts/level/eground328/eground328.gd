extends Node
## eground328 (H129, 2026-12-12): ground bots sit right on the ground. The logger (eground328_log.gd) found:
##  1. The rolling ball isn't round enough for its collider. A roller's ball mesh is 0.56 m tall but 0.59 m wide, so as it
##     rolls its wide side dips 2-4 cm under the floor (variants are scaled up, so 4-6 cm). The Plated Roller's six steel
##     plates ride on the ball, and as they turn under it their rims cut 8-13 cm into the floor almost every frame it rolls.
##     Fix: every physics frame (after the bots have moved), the model is raised or lowered so the lowest point of the
##     ball and everything on it (plates) meets the bottom of the bot's collider. That's the existing model offset: one cube-map
##     lookup per part (a precomputed lowest vertex for each direction), no rays.
##  2. A ball can stop on the edge of a crate, kerb or deck with its centre out over the drop (the collider counts the
##     edge as floor; Jolt even reports the top face's flat normal), so it sits up to 1.3 m in the air beside the edge.
##     Fix: when its floor contact is over 12 cm off from under its centre and the floor straight under its centre is
##     over 12 cm lower, it is eased off the edge (2 cm a frame, away from the contact) and drops like a ball would.
##  3. The Crew Chief's hoarding panel hangs off its head, and the head leans into the roll, so while it shoved forward
##     behind the panel the panel's foot went up to 19 cm into the deck. The lean is eased back just enough to keep
##     the panel's foot on top of the deck.
## Movement, steering and timing are unchanged. Hornets aren't touched. `--no-eground328` leaves it out.
const KINDS := ["enemy_roller.gd", "enemy_crew_roller.gd", "enemy_chief.gd"]
const N := 8
const PERCH_OFF := 0.12   # floor contact this far from under its centre
const PERCH_DROP := 0.12
const NUDGE := 0.02
const O696 := preload("res://scripts/level/o696/o696.gd")
var _kind_s := {}      # o696: script instance id -> one of KINDS
var hull := {}      # mesh -> support table (mesh space)
var by_key := {}
var parts := {}     # bot instance id -> [ball subtree MeshInstance3D]
var _q := PhysicsRayQueryParameters3D.new()
var nudged := 0
var lean := 0
var log_on := OS.get_cmdline_user_args().has("--eground328-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-eground328")

func _ready() -> void:
	process_physics_priority = 2000
	_q.collision_mask = 1
	if S435.ON: _prewarm()     # spike435
	if log_on: get_tree().root.tree_exiting.connect(func(): print("[eground328] perch nudges: %d frames, panel lean eased: %d frames, cost %.3f ms/frame" % [nudged, lean, _us / 1000.0 / maxf(1.0, _frames)]))

## support table: for each of 6 x N x N cube-map directions, the mesh vertex furthest that way (lowest point lookup
## in one step: about 5 mm off at worst on a 0.6 m ball). Built once per distinct mesh (same size + vertex count share).
func _support(m: Mesh) -> PackedVector3Array:
	if hull.has(m): return hull[m]
	var vs := PackedVector3Array()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array: vs.append_array(arr[Mesh.ARRAY_VERTEX])
	var key := "%s|%d" % [str(m.get_aabb()), vs.size()]
	if by_key.has(key):
		hull[m] = by_key[key]
		if S435.CHECK and _pre_keys.has(key) and not _pre_checked.has(key):    # spike435: a prewarmed table = this mesh's own
			_pre_checked[key] = true
			S435.check("eground328 table", _calc(vs, m.get_aabb().get_center()) == by_key[key], key)
		return hull[m]
	# fewer candidates: a vertex can only be a support point if it's on the outside, so keep the far ones
	var c := m.get_aabb().get_center()
	if vs.is_empty(): hull[m] = vs; return vs
	var out := _calc(vs, c)
	hull[m] = out; by_key[key] = out
	return out

## the table itself (no engine calls: spike435 runs it on a worker thread too)
static func _calc(vs: PackedVector3Array, c: Vector3) -> PackedVector3Array:
	var far := {}   # 6 x 12 x 12 direction buckets: the vertex furthest along each bucket's middle direction
	var best_k := {}
	for p in vs:
		var q := p - c
		var bi := _bin12(q)
		var f := bi / 144; var u := (bi / 12) % 12; var v := bi % 12
		var k := q.dot(_dir(f, (u + 0.5) / 6.0 - 1.0, (v + 0.5) / 6.0 - 1.0))
		if k > float(best_k.get(bi, -INF)): best_k[bi] = k; far[bi] = p
	var cand := PackedVector3Array(far.values())
	var out := PackedVector3Array(); out.resize(6 * N * N)
	for f in 6:
		for u in N:
			for v in N:
				var d := _dir(f, (u + 0.5) / N * 2.0 - 1.0, (v + 0.5) / N * 2.0 - 1.0)
				var best := cand[0]; var bd := -INF
				for p in cand:
					var k := (p - c).dot(d)
					if k > bd: bd = k; best = p
				out[(f * N + u) * N + v] = best
	return out

## spike435: the first roller of a fight built its table in its physics step (14-23 ms). While the level loads, the
## meshes of the roller models (roller.glb, crew_roller.glb: the Roller, Plated Roller, Work Crew and Crew Chief) are
## read once they are in memory, and their tables made on a worker thread, under the same key (mesh size and vertex
## count) the first bot then finds them by. Kept by that string key only.
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const PRE_MODELS := ["res://models/roller.glb", "res://models/crew_roller.glb"]
var _pre_keys := {}          # key -> true (prewarmed)
var _pre_checked := {}
var _pre_task := -1
var _pre_job: Array = []     # [[key, vs, c, out]] for the worker
func _prewarm() -> void:
	var t0 := Time.get_ticks_msec()
	var scenes: Array = []
	for p in PRE_MODELS:
		var q := Model54.path(p)
		if not ResourceLoader.exists(q): continue
		preload("res://scripts/level/o838/o838.gd").ask(q)      # (spike294 / spawn304 asked for them already: returns at once)
		while ResourceLoader.load_threaded_get_status(q) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if ResourceLoader.load_threaded_get_status(q) == ResourceLoader.THREAD_LOAD_LOADED: scenes.append(ResourceLoader.load_threaded_get(q))
	var seen := {}
	for sc in scenes:
		var st: SceneState = (sc as PackedScene).get_state()
		for i in st.get_node_count():
			if st.get_node_type(i) != &"MeshInstance3D": continue
			for j in st.get_node_property_count(i):
				if st.get_node_property_name(i, j) != &"mesh": continue
				var m = st.get_node_property_value(i, j)
				if not (m is Mesh): continue
				var vs := PackedVector3Array()
				for s in (m as Mesh).get_surface_count():
					var arr := (m as Mesh).surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array: vs.append_array(arr[Mesh.ARRAY_VERTEX])
				var key := "%s|%d" % [str((m as Mesh).get_aabb()), vs.size()]
				if vs.is_empty() or seen.has(key) or by_key.has(key): continue
				seen[key] = true
				_pre_job.append([key, vs, (m as Mesh).get_aabb().get_center(), null])
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if _pre_job.is_empty(): return
	var job := _pre_job
	_pre_task = WorkerThreadPool.add_task(func():
		for e in job: e[3] = _calc(e[1], e[2]), false, "eground328 tables")
	while not WorkerThreadPool.is_task_completed(_pre_task):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	WorkerThreadPool.wait_for_task_completion(_pre_task); _pre_task = -1
	for e in job:
		if not by_key.has(e[0]): by_key[e[0]] = e[3]; _pre_keys[e[0]] = true
	_pre_job = []
	if log_on: print("[eground328] spike435: %d tables made off the main thread, %d ms after the build (t=%.2f)" % [_pre_keys.size(), Time.get_ticks_msec() - t0, Time.get_ticks_msec() / 1000.0])

func _exit_tree() -> void:
	if _pre_task != -1: WorkerThreadPool.wait_for_task_completion(_pre_task); _pre_task = -1   # (pure maths: never waits on the main thread)

static func _dir(f: int, a: float, b: float) -> Vector3:
	match f:
		0: return Vector3(1, a, b).normalized()
		1: return Vector3(-1, a, b).normalized()
		2: return Vector3(a, 1, b).normalized()
		3: return Vector3(a, -1, b).normalized()
		4: return Vector3(a, b, 1).normalized()
	return Vector3(a, b, -1).normalized()

static func _bin12(d: Vector3) -> int:
	var ax := absf(d.x); var ay := absf(d.y); var az := absf(d.z)
	var m := maxf(ax, maxf(ay, az))
	if m <= 0.0: return 0
	var f := (0 if d.x > 0.0 else 1) if (ax >= ay and ax >= az) else ((2 if d.y > 0.0 else 3) if ay >= az else (4 if d.z > 0.0 else 5))
	var a := (d.y if f < 2 else d.x) / m; var b := (d.z if f < 4 else d.y) / m
	return (f * 12 + clampi(int((a + 1.0) * 6.0), 0, 11)) * 12 + clampi(int((b + 1.0) * 6.0), 0, 11)

static func _bin(d: Vector3) -> int:
	var ax := absf(d.x); var ay := absf(d.y); var az := absf(d.z)
	var f := 0; var a := 0.0; var b := 0.0
	if ax >= ay and ax >= az: f = 0 if d.x > 0.0 else 1; a = d.y / ax; b = d.z / ax
	elif ay >= az: f = 2 if d.y > 0.0 else 3; a = d.x / ay; b = d.z / ay
	else: f = 4 if d.z > 0.0 else 5; a = d.x / az; b = d.y / az
	var u := clampi(int((a + 1.0) * 0.5 * N), 0, N - 1); var v := clampi(int((b + 1.0) * 0.5 * N), 0, N - 1)
	return (f * N + u) * N + v

## phys499 (`--no-phys499`, `--phys499-check`): a ball has ~30 pieces and only the lowest counts. The ball itself is looked at
## first, then every piece whose farthest vertex can't come below that is passed over. The answer is the same.
static var P499: bool = not OS.get_cmdline_user_args().has("--no-phys499")
static var P499_CHECK: bool = OS.get_cmdline_user_args().has("--phys499-check")
var _far := {}          # mesh -> its farthest support vertex from its own origin, m
var _p499 := [0, 0]     # (check: pieces passed over, of them ones that did reach lower)

func _reach(m: Mesh) -> float:
	var r = _far.get(m)
	if r == null:
		r = 0.0
		for v in _support(m): r = maxf(r, v.length())
		r += 1e-4
		_far[m] = r
	return r

func _check_skip(g: MeshInstance3D, host: Node, lo: float) -> void:
	if not g.is_visible_in_tree() or not (g == host or host.is_ancestor_of(g)): return
	if _p499[0] == 0: get_tree().root.tree_exiting.connect(func(): print("[phys499-check] eground328 pieces passed over %d, lower than the one kept %d" % _p499))
	_p499[0] += 1
	var x := g.global_transform
	for v in _support(g.mesh): if (x * v).y < lo - 1e-4: _p499[1] += 1; break

func _parts(b: Node3D) -> Array:
	var id := b.get_instance_id()
	if parts.has(id):
		var ok := true
		for mi in parts[id]: if not is_instance_valid(mi): ok = false
		if ok: return parts[id]
	var host: Node = b.get("ball")
	if host == null: host = b.get("model")
	var out: Array = []
	if host:
		for mi in host.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			if g.mesh == null or g.top_level: continue
			out.append(g)
		if host is MeshInstance3D and (host as MeshInstance3D).mesh: out.append(host)
	if P499 and out.size() > 1:      # phys499: largest first (the ball)
		out.sort_custom(func(x, y): return (x as MeshInstance3D).get_aabb().size.length() > (y as MeshInstance3D).get_aabb().size.length())
	parts[id] = out
	return out

var _us := 0
var _frames := 0
func _physics_process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec() if log_on else 0
	_tick()
	if log_on: _us += Time.get_ticks_usec() - t0; _frames += 1

## the lowest drawn point of a bot's ball and what is fixed to it (INF: nothing to look at)
func _low_old(cb: CharacterBody3D, host: Node) -> float:
	var lo := INF
	for mi in _parts(cb):
		var g := mi as MeshInstance3D
		if P499 and lo < INF:      # phys499: a piece that can't reach as low as one already looked at (most of them)
			var gt := g.global_transform
			if gt.origin.y - _reach(g.mesh) * maxf(gt.basis.x.length(), maxf(gt.basis.y.length(), gt.basis.z.length())) >= lo:
				if P499_CHECK: _check_skip(g, host, lo)
				continue
		if not g.is_visible_in_tree() or not (g == host or host.is_ancestor_of(g)): continue   # (a cracked plate flies off as debris)
		var x := g.global_transform
		var tab := _support(g.mesh)
		if tab.is_empty(): continue
		var bi := _bin(x.basis.inverse() * Vector3.DOWN)
		if g.mesh.get_aabb().size.length() < 0.2:   # a rivet: one lookup is close enough
			lo = minf(lo, (x * tab[bi]).y); continue
		var f := bi / (N * N); var u := (bi / N) % N; var v := bi % N
		for du in [-1, 0, 1]:   # the bin and its neighbours: about 1 mm off
			for dv in [-1, 0, 1]:
				lo = minf(lo, (x * tab[(f * N + clampi(u + du, 0, N - 1)) * N + clampi(v + dv, 0, N - 1)]).y)
	return lo

## o696: the same, with each piece's reach, table and size kept beside it
var _seat := {}          # bot instance id -> [pieces, [reach], [table], [rivet?]]
func _low_new(cb: CharacterBody3D, host: Node) -> float:
	var ps := _parts(cb)
	var id := cb.get_instance_id()
	var e: Array = _seat.get(id, [])
	if e.is_empty() or not is_same(e[0], ps):
		if _seat.size() > 48: _seat.clear()
		e = [ps, ps.map(func(g): return _reach(g.mesh)), ps.map(func(g): return _support(g.mesh)), ps.map(func(g): return g.mesh.get_aabb().size.length() < 0.2)]
		_seat[id] = e
	var lo := INF
	for i in ps.size():
		var g: MeshInstance3D = ps[i]
		var x := g.global_transform
		if P499 and lo < INF and x.origin.y - float(e[1][i]) * maxf(x.basis.x.length(), maxf(x.basis.y.length(), x.basis.z.length())) >= lo: continue
		if not g.is_visible_in_tree() or not (g == host or host.is_ancestor_of(g)): continue
		var tab: PackedVector3Array = e[2][i]
		if tab.is_empty(): continue
		var bi := _bin(x.basis.inverse() * Vector3.DOWN)
		if e[3][i]: lo = minf(lo, (x * tab[bi]).y); continue
		var f := bi / (N * N) * N; var u := (bi / N) % N; var v := bi % N
		for uu: int in [maxi(u - 1, 0), u, mini(u + 1, N - 1)]:
			var row := (f + uu) * N
			lo = minf(lo, minf((x * tab[row + maxi(v - 1, 0)]).y, minf((x * tab[row + v]).y, (x * tab[row + mini(v + 1, N - 1)]).y)))
	return lo

func _tick() -> void:
	var space: PhysicsDirectSpaceState3D = null
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is CharacterBody3D) or b.get("dead"): continue
		var s: Script = b.get_script()
		if s == null: continue
		var known = _kind_s.get(s.get_instance_id())
		if known == null: known = KINDS.has(s.resource_path.get_file()); _kind_s[s.get_instance_id()] = known
		if not known: continue
		var cb := b as CharacterBody3D
		var model: Node3D = b.get("model")
		if model == null: continue
		# 1. lowest point of the ball and its plates onto the collider's bottom
		var lo := INF
		var host: Node = b.get("ball") if b.get("ball") else model
		if not O696.ON: lo = _low_old(cb, host)
		elif b.react_mass >= 2.0 or not O696.hidden(cb.global_position):
			lo = _low_new(cb, host)
			if O696.CHECK:
				var was := _low_old(cb, host)
				O696.note("seat", lo == was or absf(lo - was) < 1e-6, "%s, was %s" % [lo, was])
		if lo < INF:
			var want := model.position.y + (cb.global_position.y - lo)
			model.position.y = clampf(want, -0.06, 0.3)
		# 2. perched on an edge with its centre over the drop: ease it off, away from the side it rests on
		if cb.is_on_floor() and b.get("cable") == null:
			if space == null: space = cb.get_world_3d().direct_space_state
			var o := cb.global_position
			_q.exclude = [cb.get_rid()]
			_q.from = o + Vector3(0, 0.3, 0); _q.to = o - Vector3(0, 3.0, 0)
			var h := space.intersect_ray(_q)
			if h.is_empty() or o.y - (h.position as Vector3).y > PERCH_DROP:
				var r := 0.5 * float(b.get("model_scale") if b.get("model_scale") else 1.0)
				var held := Vector3.ZERO
				for i in 8:
					var d := Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0))
					_q.from = o + d * r + Vector3(0, 0.3, 0); _q.to = o + d * r - Vector3(0, 0.15, 0)
					if not space.intersect_ray(_q).is_empty(): held += d
				var n := cb.get_floor_normal()
				if held.length() < 0.01 and Vector2(n.x, n.z).length() > 0.2: held = -Vector3(n.x, 0, n.z)   # wedged on a lip: the contact's slope says which way is off
				if held.length() > 0.01:
					cb.global_position -= held.normalized() * NUDGE
					nudged += 1
		# 3. the Crew Chief's hoarding panel: its head leans into the roll and the panel's foot went into the deck
		var kit = b.get("kit")
		if kit and kit.get("pivot") and (kit.pivot as Node3D).visible and b.get("cap"):
			var plo := INF
			for mi in (kit.pivot as Node3D).find_children("*", "MeshInstance3D", true, false):
				var g := mi as MeshInstance3D
				var tab := _support(g.mesh)
				if tab.is_empty(): continue
				var x := g.global_transform
				plo = minf(plo, (x * tab[_bin(x.basis.inverse() * Vector3.DOWN)]).y)
			var short := cb.global_position.y + 0.03 - plo
			if short > 0.0:
				var cap: Node3D = b.get("cap")
				cap.rotation.x = maxf(cap.rotation.x - short / 1.1, -0.2)
				lean += 1
