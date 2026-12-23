extends Node
## use371 (2026-12-13): calm citizens use the props around them. Existing props, clips and crowd people only.
## Before this, no citizen ever used a prop: crowd.gd's calm and freed people (liberation.gd) walk between random
## cells of their home and stop to idle, look, wave or hop wherever they end up.
##
## Now, when a calm or freed crowd person picks somewhere to go, they sometimes (USE_P) pick a free "use spot" by a
## prop in their home area instead:
##   rail      railings, parapets, lantern rails   stand at the rail on the walkable side and look out (look / idle)
##   fountain  the plaza fountain                  stand at the rim facing the water (idle / look)
##   stall     market, spice, fish stalls, kiosks, handcarts   browse at the counter (look / idle, quicker turns)
##   vending   the drinks machines                 one uses it, up to two wait in line behind; the user hops when done
## The spots are found once the crowd's walk grids are scanned: every side of each prop with a walkable cell
## 0.5-0.7 m off its edge, a straight walk in, and nobody else's spot within MIN_GAP (calm172 spaces people 1.15 m).
## A person walks the crowd path to the spot's cell, then the last stretch onto the spot itself, turns to the prop,
## and stays for a random time per kind. Each spot rests a while after use, and the pick is random among the free
## spots within reach, so the same few spots don't fill up.
## Yield: a user leaves at once (a short look at him first) when Vesk comes within 2.4 m on the move, when danger364
## sees danger near, or when the city panics again; while bots are near, crowd.gd's own threat reactions take over.
## Benches: there is no sit clip on the citizen rigs, so benches stay unused (flagged in the report).
## Global RNG rule (idle367): everything random here comes from this node's own RandomNumberGenerator.
## Off: `--no-use371`. Logger: use371_log.gd (`--use371-log=<dir>/<tag>`).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-use371")
static var inst: Node = null
static var DBG: bool = OS.get_cmdline_user_args().has("--use371-debug")
const L1083 := preload("res://scripts/level/l1083/l1083.gd")
const L827 := preload("res://scripts/level/l827/l827.gd")
const L916 := preload("res://scripts/level/l916/l916.gd")   # l916: only places that can be walked to
static var T1012: bool = not OS.get_cmdline_user_args().has("--no-t1012") and not preload("res://scripts/device.gd").phone()
const T1012_R := 1.5          # m: the middle of the spot's cell is at most 0.7 m off it
const USE_P := 0.4              # chance a calm person heads for a prop rather than a random cell
const REACH := 26.0             # m: spots further than this from the person are not picked
const MIN_GAP := 1.25
static var KINDS := {          # (sitlean373 adds bench and lean entries)
	rail = { dur = Vector2(9, 24), clips = ["look", "idle", "idle"], every = Vector2(3.0, 6.0), rest = Vector2(8, 20) },
	fountain = { dur = Vector2(8, 20), clips = ["idle", "look"], every = Vector2(3.0, 6.0), rest = Vector2(6, 16) },
	stall = { dur = Vector2(5, 13), clips = ["look", "idle", "look"], every = Vector2(1.6, 3.2), rest = Vector2(6, 18) },
	vending = { dur = Vector2(3, 6), clips = ["idle"], every = Vector2(9.0, 9.0), rest = Vector2(1, 3) },
}

var crowd: Node = null
var rng := RandomNumberGenerator.new()
var props: Array = []           # { kind, name, c: Vector3, ax: Vector3 (unit, local x), az: Vector3, hx, hz }
var spots: Array = []           # { kind, prop, pos, face: Vector3, layer, cell, who: Dictionary|null, rest_until, q: int (0 user, 1.. queue), head: int }
var ready_ := false
var t := 0.0
var tick := 0.0
var built_t := -1.0
var n_try := 0
var _ball := SphereShape3D.new()
var _ball2 := SphereShape3D.new()     # a slim body for the cells round a spot
var _vlast := Vector3.INF

func _ready() -> void:
	inst = self
	rng.seed = 371
	_ball.radius = 0.3      # a body and a little room: users must not brush the prop
	_ball2.radius = 0.2
	process_physics_priority = 5      # after the crowd's own step

static func find_crowd(tree: SceneTree) -> Node:
	var m := tree.root.get_node_or_null("Main")
	var c: Node = null
	if m: c = preload("res://scripts/level/o1051/o1051.gd").named(Game.level, "Crowd") if is_instance_valid(Game.level) and m.is_ancestor_of(Game.level) else m.find_child("Crowd", true, false)      # o1051
	return c if c and c.get("people") != null else null

# ------------------------------------------------------------------ props (also used by the logger)
## every prop a citizen could use, from the built level: named nodes and multimesh instances
static func find_props(tree: SceneTree) -> Array:
	var cand: Array = tree.root.find_children("*", "MultiMeshInstance3D", true, false)
	for pat in NAMED: cand.append_array(tree.root.find_children(pat, "Node3D", true, false))
	return props_from(cand)

const NAMED := ["React_vending*", "fountain", "spice_stall", "bench", "Piece_bench"]

## would this node be a prop candidate (the same test as find_props' searches)
static func is_cand(n: Node) -> bool:
	if n is MultiMeshInstance3D: return true
	if not (n is Node3D): return false
	var nm := String(n.name)
	return nm == "fountain" or nm == "spice_stall" or nm == "bench" or nm == "Piece_bench" or nm.begins_with("React_vending")

static func props_from(cand: Array) -> Array:
	var out: Array = []
	for n in cand:
		if not is_instance_valid(n): continue
		var nm := String(n.name).to_lower()
		if n is MultiMeshInstance3D:
			var k := _kind_mm(nm)
			if k == "": continue
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null: continue
			var ab: AABB = mm.mesh.get_aabb()
			var gt: Transform3D = (n as Node3D).global_transform
			# the headless (dummy) renderer reads every instance back as identity: there, the builder's note of them
			var xs = null
			if DisplayServer.get_name() == "headless":
				xs = n.get_meta("xforms") if n.has_meta("xforms") else (n.get_meta("xfs") if n.has_meta("xfs") else n.get_meta(&"use371_xfs", null))
				if not (xs is Array) or (xs as Array).size() != mm.instance_count: continue
			for i in mm.instance_count:
				_add_prop(out, k, nm, gt * (xs[i] as Transform3D if xs is Array else mm.get_instance_transform(i)), ab)
		else:
			var k2 := _kind_node(nm, n)
			if k2 == "": continue
			var ab2 := _node_aabb(n as Node3D)
			# a bench whose mesh went into a batch keeps only its node: the kit bench's own box
			if ab2.size == Vector3.ZERO and k2 == "bench": ab2 = AABB(Vector3(-0.98, 0, -0.367), Vector3(1.96, 0.96, 0.647))
			if ab2.size == Vector3.ZERO: continue
			_add_prop(out, k2, nm, (n as Node3D).global_transform, ab2)
	# the same prop is often found as a node, its "<name>2" child and its mesh: keep one per place
	var kept: Array = []
	var seen := {}
	for p in out:
		var key := [p.kind, Vector3i(((p.c as Vector3) / 0.5).round())]
		if seen.has(key): continue
		seen[key] = true; kept.append(p)
	return kept

static func _kind_mm(nm: String) -> String:
	if nm.contains("wreck") or nm.contains("collapsed") or nm.contains("tipped") or nm.contains("_post") or nm.contains("chaos"): return ""
	if nm.contains("railing_2m") or nm.contains("rt_parapet") or nm.contains("rt_rail_lacquer") or nm.contains("rt_rail_freight"): return "rail"
	if nm.contains("stall") or nm.contains("ms_kiosk") or nm.contains("handcart"): return "stall"
	if nm.contains("kit_bench"): return "bench"
	return ""

static func _kind_node(nm: String, n: Node) -> String:
	if nm.begins_with("react_vending"): return "vending"
	if nm == "fountain": return "fountain"
	if nm == "spice_stall": return "stall"
	if (nm == "bench" or nm == "piece_bench") and not nm.contains("work"): return "bench"
	return ""

## the merged local AABB of a node's meshes, in the node's own space
static func _node_aabb(n: Node3D) -> AABB:
	var ab := AABB(); var first := true
	var inv := n.global_transform.affine_inverse()
	var ms: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: ms.append(n)
	for m in ms:
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var b: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		if first: ab = b; first = false
		else: ab = ab.merge(b)
	return ab

static func _add_prop(out: Array, k: String, nm: String, gt: Transform3D, ab: AABB) -> void:
	var c: Vector3 = gt * ab.get_center()
	var ax: Vector3 = gt.basis.x; var az: Vector3 = gt.basis.z
	var hx: float = ab.size.x * 0.5 * ax.length(); var hz: float = ab.size.z * 0.5 * az.length()
	ax.y = 0; az.y = 0
	if ax.length() < 0.01 or az.length() < 0.01: return
	if hx < 0.02 or hz < 0.02 or hx > 12.0 or hz > 12.0: return
	out.append({ kind = k, name = nm, c = c, base_y = (gt * ab.position).y, ax = ax.normalized(), az = az.normalized(), hx = hx, hz = hz })

## how far p is inside a prop's footprint (> 0 = inside by that much, in m)
static func inside(pr: Dictionary, p: Vector3, r := 0.0) -> float:
	var d: Vector3 = p - (pr.c as Vector3); d.y = 0
	var lx: float = absf(d.dot(pr.ax)) - float(pr.hx) - r
	var lz: float = absf(d.dot(pr.az)) - float(pr.hz) - r
	return -maxf(lx, lz)

## the nearest point of a prop's footprint to p
static func nearest_on(pr: Dictionary, p: Vector3) -> Vector3:
	var d: Vector3 = p - (pr.c as Vector3); d.y = 0
	var x: float = clampf(d.dot(pr.ax), -float(pr.hx), float(pr.hx))
	var z: float = clampf(d.dot(pr.az), -float(pr.hz), float(pr.hz))
	return (pr.c as Vector3) + (pr.ax as Vector3) * x + (pr.az as Vector3) * z

# ------------------------------------------------------------------ spots
func _layer_at(p: Vector3) -> int:
	var best := -1; var bd := 0.8
	for i in crowd.layers.size():
		var ly: Dictionary = crowd.layers[i]
		if not (ly.rect as Rect2).has_point(Vector2(p.x, p.z)): continue
		var c: Vector2i = crowd._cell(ly, p)
		if crowd._walk_at(ly, c) == 0: continue
		var d: float = absf(float(ly.hgt[c.y * ly.w + c.x]) - p.y)
		if d < bd: bd = d; best = i
	return best

## the drinks machines have no body on the crowd's layer, so the walk grid scanned straight through them and people
## walked through the machine: their cells are closed (walk grid and path grids) before any spot is made
func _close_cells(pr: Dictionary) -> int:
	var n := 0
	var li := -1; var bd := 1.0
	for i in crowd.layers.size():
		var ly0: Dictionary = crowd.layers[i]
		if (ly0.rect as Rect2).has_point(Vector2(pr.c.x, pr.c.z)) and absf(float(ly0.y) - float(pr.base_y)) < bd: bd = absf(float(ly0.y) - float(pr.base_y)); li = i
	if li < 0: return 0
	var ly: Dictionary = crowd.layers[li]
	var c0: Vector2i = crowd._cell(ly, pr.c)
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var c := Vector2i(c0.x + dx, c0.y + dz)
			if crowd._walk_at(ly, c) == 0: continue
			if inside(pr, crowd._world(ly, c), 0.3) <= 0.0: continue
			ly.walk[c.y * ly.w + c.x] = 0; n += 1
			var gs: Array = ly.astar if ly.astar is Array else [ly.astar]
			for g in gs:
				if g is AStarGrid2D and (g as AStarGrid2D).is_in_boundsv(c): (g as AStarGrid2D).set_point_solid(c, true)
	return n

## people already walking a path planned before the machines' cells were closed plan again (it158 fix-back: crowd145-test
## found path points on closed cells)
func _replan_closed() -> void:
	for p in crowd.people:
		if p.state != "walk" or p.want_path or p.get("u371_last", false): continue
		var ly: Dictionary = crowd.layers[p.layer]
		for k in range(p.pi, p.path.size()):
			if crowd._walk_at(ly, crowd._cell(ly, p.path[k])) == 0: p.want_path = true; break

const F265 := preload("res://scripts/level/flake265/flake265.gd")
var building := false
var find_ms := 0.0
var build_ms := 0.0             # the longest single step of the build (it is spread over frames)

func _build() -> void:
	building = true
	var us := Time.get_ticks_usec()
	# walk the level a slice at a time (one engine search over the whole level is a 60-90 ms frame)
	var stack: Array = [get_tree().root]
	var cand: Array = []
	var step0 := Time.get_ticks_usec()
	var nodes := 0
	while not stack.is_empty():
		if Time.get_ticks_usec() - step0 > 1500:
			build_ms = maxf(build_ms, (Time.get_ticks_usec() - step0) / 1000.0)
			if not await preload("res://scripts/level/o870/o870.gd").frame(self, true): return
			step0 = Time.get_ticks_usec()
		if not is_inside_tree() or is_queued_for_deletion(): return     # the level is being freed (a reload): stop
		var n = stack.pop_back()          # (untyped: a node in the stack may have been freed between slices)
		if not is_instance_valid(n): continue
		nodes += 1
		if is_cand(n): cand.append(n)
		stack.append_array(n.get_children())
	find_ms = (Time.get_ticks_usec() - us) / 1000.0
	if not await F265.frame(self, true): return
	step0 = Time.get_ticks_usec()
	props = props_from(cand)
	build_ms = maxf(build_ms, (Time.get_ticks_usec() - step0) / 1000.0)
	if not await F265.frame(self, true): return
	step0 = Time.get_ticks_usec()
	var closed := 0
	for pr in props:
		if pr.kind == "vending": closed += _close_cells(pr)
	if closed > 0: _replan_closed()
	for pr in props:
		if pr.kind == "bench": continue
		# a little at a time: no frame spends more than ~1.5 ms on this
		if Time.get_ticks_usec() - step0 > 1500:
			build_ms = maxf(build_ms, (Time.get_ticks_usec() - step0) / 1000.0)
			if not await preload("res://scripts/level/o870/o870.gd").frame(self, true): return
			step0 = Time.get_ticks_usec()
		var cands: Array = []          # [pos, face]
		var long_x: bool = float(pr.hx) >= float(pr.hz)
		for s in [-1.0, 1.0]:
			for along_x in [true, false]:
				var nrm: Vector3 = (pr.az if along_x else pr.ax) * s          # out of this side
				var half_n: float = float(pr.hz) if along_x else float(pr.hx)
				var half_l: float = float(pr.hx) if along_x else float(pr.hz)
				var dir_l: Vector3 = pr.ax if along_x else pr.az
				if pr.kind == "rail" and along_x != long_x: continue      # the long sides of a rail only
				var n_along := 1
				if pr.kind == "rail": n_along = maxi(1, int(floor(half_l * 2.0 / 1.6)))
				for k in n_along:
					var u: float = 0.0 if n_along == 1 else (-half_l + (float(k) + 0.5) * half_l * 2.0 / float(n_along))
					var off := 0.55 if pr.kind != "vending" else 0.6
					var pos: Vector3 = (pr.c as Vector3) + dir_l * u + nrm * (half_n + off)
					pos.y = float(pr.base_y)
					cands.append([pos, -nrm])
		var made := 0
		var space := get_viewport().get_world_3d().direct_space_state
		for cd in cands:
			var pos: Vector3 = cd[0]
			# stand an arm's length off the real counter / rail (the mesh box includes awnings and overhangs)
			var fdir: Vector3 = cd[1]
			var a: Vector3 = pos - fdir * 0.6 + Vector3(0, 0.75, 0)
			if pr.kind != "vending":      # (a drinks machine has no body to hit: its box is right)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + fdir * 3.5, 1))
				if hit.is_empty(): continue
				var hp: Vector3 = hit.position
				pos = Vector3(hp.x, pos.y, hp.z) - fdir * (0.55 if pr.kind != "rail" and preload("res://scripts/level/g652/g652.gd").ON else 0.42)      # g652: out of their own hands' reach
			var ck := check_stand(pos, cd[1], float(pr.base_y), space)
			if ck.is_empty(): continue
			pos = ck.pos
			var li: int = ck.layer
			var cell: Vector2i = ck.cell
			var ly: Dictionary = crowd.layers[li]
			var sp := { kind = pr.kind, prop = pr, pos = pos, face = cd[1], layer = li, cell = cell, who = null, rest_until = 0.0, q = 0, head = -1 }
			spots.append(sp); made += 1
			if pr.kind == "vending":
				# a short line behind the machine's user
				var head := spots.size() - 1
				for qi in 2:
					var qp: Vector3 = pos - (cd[1] as Vector3) * (1.25 * float(qi + 1))
					var qc: Vector2i = crowd._cell(ly, qp)
					if crowd._walk_at(ly, qc) == 0: break
					qp.y = float(ly.hgt[qc.y * ly.w + qc.x])
					spots.append({ kind = "queue", prop = pr, pos = qp, face = cd[1], layer = li, cell = qc, who = null, rest_until = 0.0, q = qi + 1, head = head })
				break        # one front per machine
			if pr.kind == "stall" and made >= 2: break
			if pr.kind == "fountain" and made >= 4: break
	built_t = t
	ready_ = true
	if DBG:
		for sp in spots:
			if sp.kind in ["stall", "vending", "queue"]: print("[use371-dbg] spot %s %s at %s face %s cell %s" % [sp.kind, sp.prop.name, str(sp.pos.snapped(Vector3.ONE * 0.1)), str(sp.face.snapped(Vector3.ONE * 0.01)), str(crowd._world(crowd.layers[sp.layer], sp.cell).snapped(Vector3.ONE * 0.1))])
	var by := {}
	for sp in spots: by[sp.kind] = int(by.get(sp.kind, 0)) + 1
	print("[use371] %d props, %d use spots %s, %d walk cells closed under drinks machines, built over %.0f ms, longest step %.1f ms (the level walk took %.0f ms)" % [props.size(), spots.size(), str(by), closed, (Time.get_ticks_usec() - us) / 1000.0, build_ms, find_ms])

## a place for a body to stand at `pos`, facing `fdir` (toward the prop): on a crowd layer, walked into from the
## open side, with room round it and off every other spot by `gap`. Returns { pos (on the floor), layer, cell }, or {}.
## (also sitlean373's bench spots)
## (open_back: cells on the prop's side of the spot are not checked for room, as nobody walks in from there; benches)
func check_stand(pos: Vector3, fdir: Vector3, base_y: float, space: PhysicsDirectSpaceState3D, gap := MIN_GAP, open_back := false) -> Dictionary:
	var li := _layer_at(pos)
	if li < 0: return _no(1)
	var ly: Dictionary = crowd.layers[li]
	var cell: Vector2i = crowd._cell(ly, pos)
	pos.y = float(ly.hgt[cell.y * ly.w + cell.x])
	if absf(pos.y - base_y) > 1.0: return _no(2)
	# the walk in from the cell behind (away from the prop) must be open too
	var back: Vector3 = pos - fdir * 1.0
	if crowd._walk_at(ly, crowd._cell(ly, back)) == 0: return _no(3)
	# the last stretch from the cell's middle onto the spot must miss the prop (no brushing through a corner)
	var cc: Vector3 = crowd._world(ly, cell)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = 1
	q.transform = Transform3D(Basis(), Vector3(cc.x, pos.y + 0.6, cc.z))
	if not space.intersect_shape(q, 1).is_empty(): return _no(4)        # the cell's middle itself already touches it
	q.motion = Vector3(pos.x - cc.x, 0, pos.z - cc.z)
	if q.motion.length() > 0.02 and space.cast_motion(q)[0] < 0.999: return _no(5)
	# and the ways in: every open cell round it has room for a body too (crowd paths hug props otherwise)
	var tight := false
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var nc := Vector2i(cell.x + dx, cell.y + dz)
			if (dx == 0 and dz == 0) or crowd._walk_at(ly, nc) == 0: continue
			var nw: Vector3 = crowd._world(ly, nc)
			if open_back and (nw - pos).dot(fdir) > 0.2: continue
			q.motion = Vector3.ZERO; q.transform = Transform3D(Basis(), Vector3(nw.x, pos.y + 0.6, nw.z))
			q.shape = _ball2
			if not space.intersect_shape(q, 1).is_empty(): tight = true
			q.shape = _ball
	if tight: return _no(6)
	q.motion = Vector3(pos.x - cc.x, 0, pos.z - cc.z)
	q.transform = Transform3D(Basis(), pos + Vector3(0, 0.6, 0)); q.motion = Vector3.ZERO
	if not space.intersect_shape(q, 1).is_empty(): return _no(7)
	var clash := false
	for o in spots:
		if (o.pos as Vector3).distance_to(pos) < gap: clash = true; break
	if clash: return _no(8)
	return { pos = pos, layer = li, cell = cell }

var why := 0          # (debug: which check_stand test failed last)
func _no(w: int) -> Dictionary:
	why = w
	return {}

# ------------------------------------------------------------------ crowd hooks
## crowd._go: maybe head for a free spot. Returns its walk cell, or (-1, -1) to go on as before.
static func go(c: Node, p: Dictionary) -> Vector2i:
	_release(p)
	if not ON or inst == null or not inst.ready_: return Vector2i(-1, -1)
	if not (c.calm or p.get("lib", false)) or p.role == "evac" or p.get("keeper", false) or p.get("tipper", false): return Vector2i(-1, -1)
	if p.flee_from != Vector3.ZERO or p.get("creep", false): return Vector2i(-1, -1)
	if p.has("l495c"): return Vector2i(-1, -1)      # life495: carrying a crate (life495_cargo.gd)
	return inst._pick(p)

func _pick(p: Dictionary) -> Vector2i:
	if rng.randf() > USE_P: return Vector2i(-1, -1)
	if DBG: n_try += 1
	if D364().danger_at(crowd, p.pos) != Vector3.INF: return Vector2i(-1, -1)
	var home: Rect2 = (p.home as Rect2).grow(2.0)
	var free: Array = []
	for i in spots.size():
		var s: Dictionary = spots[i]
		if s.who != null or s.layer != p.layer or t < float(s.rest_until): continue
		if s.kind == "queue": continue
		if T1012 and crowd._walk_at(crowd.layers[p.layer], s.cell) == 0: continue      # t1012: closed since the spots were made
		if not home.has_point(Vector2(s.pos.x, s.pos.z)): continue
		if (s.pos as Vector3).distance_to(p.pos) > REACH: continue
		if L827.taken(crowd, p, s): continue      # l827: somebody stands right beside it
		if crowd._piece > 0 and not L916.ok(crowd.layers[p.layer], crowd._piece, s.cell): continue
		free.append(i)
	# a busy vending machine: join its line instead
	for i in spots.size():
		var q: Dictionary = spots[i]
		if q.kind != "queue" or q.who != null or q.layer != p.layer: continue
		var h: Dictionary = spots[q.head]
		if h.who == null: continue
		if q.q > 1 and spots[i - 1].who == null: continue
		if not home.has_point(Vector2(q.pos.x, q.pos.z)) or (q.pos as Vector3).distance_to(p.pos) > REACH: continue
		if crowd._piece > 0 and not L916.ok(crowd.layers[p.layer], crowd._piece, q.cell): continue
		free.append(i)
	if free.is_empty(): return Vector2i(-1, -1)
	var i2: int = free[rng.randi() % free.size()]
	if DBG: print("[use371-dbg] pick %s for %s at %s (%d free)" % [spots[i2].kind, str(p.node.get_instance_id()), str(p.pos.snapped(Vector3.ONE * 0.1)), free.size()])
	var s2: Dictionary = spots[i2]
	s2.who = p
	p.u371 = i2; p.u371_on = false
	return s2.cell

## crowd._follow, at the end of a path: walk the last stretch onto the spot, then use the prop. True when handled.
static func arrive(c: Node, p: Dictionary) -> bool:
	if not p.has("u371") or inst == null: return false
	var s: Dictionary = inst.spots[int(p.u371)]
	if s.who != p: p.erase("u371"); return false
	var to: Vector3 = (s.pos as Vector3) - p.pos; to.y = 0
	# t1012: the walk ended short of the spot (its cell was closed since, or lies on another piece of floor): leave it.
	# They used to sit down from where they stood, and the body slid up to 19 m to the seat
	if T1012 and to.length() > T1012_R: _release(p); return false
	if to.length() > 0.12 and not p.get("u371_last", false):
		# through the cell's middle, then the stretch to the spot that was checked clear of the prop
		var ly: Dictionary = c.layers[int(s.layer)]
		var cc: Vector3 = c._world(ly, s.cell)
		p.path = PackedVector3Array([cc, s.pos]) if Vector2(cc.x - p.pos.x, cc.z - p.pos.z).length() > 0.15 else PackedVector3Array([s.pos])
		p.pi = 0; p.u371_last = true
		return true
	p.erase("u371_last")
	if L1083.astray(p, to.length()): _release(p); return false
	if SL().ON and SL().arrive(c, p, s): return true        # sitlean373: sit on a bench, lean on a rail
	var kd: Dictionary = KINDS.get(s.kind if s.kind != "queue" else "vending")
	var dur: float = inst.rng.randf_range(kd.dur.x, kd.dur.y)
	if s.kind == "queue": dur = 60.0          # until the line moves up
	c._react(p, (kd.clips as Array)[inst.rng.randi() % (kd.clips as Array).size()], dur)
	p.u371_on = true; p.u371_t = inst.rng.randf_range(kd.every.x, kd.every.y)
	return true

## crowd's react facing: users face their prop
static func face(p: Dictionary, dir: Vector3) -> Vector3:
	if (p.get("u371_on", false) or p.has("sl")) and inst != null and p.state == "react" and p.has("u371"):
		return p.get("sl_face", inst.spots[int(p.u371)].face)
	if p.has("l949"): return preload("res://scripts/level/l949/l949.gd").face(p, dir)      # l949: who they wave to
	return dir

static func _release(p: Dictionary) -> void:
	if p.has("sl"): SL().clear(p)
	if not p.has("u371"): return
	if inst != null:
		var s: Dictionary = inst.spots[int(p.u371)]
		if s.who == p:
			s.who = null
			var kd: Dictionary = KINDS.get(s.kind if s.kind != "queue" else "vending")
			s.rest_until = inst.t + inst.rng.randf_range(kd.rest.x, kd.rest.y)
	p.erase("u371"); p.erase("u371_on"); p.erase("u371_last")

static func D364() -> GDScript: return preload("res://scripts/level/danger364/danger364.gd")
static var _sl: GDScript = null
static func SL() -> GDScript:
	if _sl == null: _sl = load("res://scripts/level/sitlean373/sitlean373.gd")
	return _sl

# ------------------------------------------------------------------ per frame: clips, the line, yielding
func _physics_process(dt: float) -> void:
	if not ON: return
	t += dt
	if crowd == null or not is_instance_valid(crowd):
		crowd = find_crowd(get_tree()); return
	if not ready_:
		for ly in crowd.layers:
			if int(ly.scan) < int(ly.w) * int(ly.h): return
		if t > 2.0 and not building: _build()
		return
	tick -= dt
	if tick > 0.0: return
	tick = 0.2
	var vesk: Node3D = Game.player if Game.player and is_instance_valid(Game.player) else null
	var vp: Vector3 = vesk.global_position if vesk else Vector3.INF
	# his speed from where he was a tick ago (rides, rails and lifts move him without his own velocity)
	var vv: float = 0.0
	if vesk:
		if _vlast != Vector3.INF: vv = Vector2(vp.x - _vlast.x, vp.z - _vlast.z).length() / 0.2
		_vlast = vp
	for i in spots.size():
		var s: Dictionary = spots[i]
		var p = s.who
		if p == null: continue
		var pd: Dictionary = p
		# a person who went off somewhere else (fled, cowered, was moved on) gives the spot back
		if not pd.has("u371") or int(pd.u371) != i or pd.state == "gone" or pd.state == "cower" \
				or (pd.state != "walk" and pd.state != "react"):
			if pd.get("u371", -1) == i: _release(pd)
			else: s.who = null
			continue
		if pd.state == "walk" and not pd.u371_on:
			# on the way there: give it up if danger turns up by the spot or by them
			if D364().danger_at(crowd, s.pos) != Vector3.INF or D364().danger_at(crowd, pd.pos) != Vector3.INF:
				_release(pd)
				crowd._react(pd, "look", rng.randf_range(0.3, 0.6))
			continue
		if pd.state != "react": continue
		if not pd.u371_on: continue
		# yield: Vesk close and moving, danger near, or the city panicking again
		var dv: float = Vector2(vp.x - pd.pos.x, vp.z - pd.pos.z).length() if vp != Vector3.INF else 99.0
		var bad: bool = (dv < 2.4 and vv > 1.5) or D364().danger_at(crowd, pd.pos) != Vector3.INF \
				or not (crowd.calm or pd.get("lib", false))
		if bad:
			if pd.has("sl") and SL().stand(pd, true): continue      # sitlean373: up off the seat first (quickly)
			_release(pd)
			crowd._react(pd, "look", rng.randf_range(0.3, 0.7))
			continue
		# the line moves up when the machine is free
		if s.kind == "queue":
			var ahead: Dictionary = spots[i - 1] if s.q > 1 else spots[s.head]
			if ahead.who == null and t >= float(ahead.get("rest_until", 0.0)) - 0.5:
				var j: int = i - 1 if s.q > 1 else int(s.head)
				s.who = null; ahead.who = pd; pd.u371 = j; pd.u371_on = false
				pd.u371_last = true
				pd.state = "walk"; pd.path = PackedVector3Array([ahead.pos]); pd.pi = 0; pd.want_path = false
				crowd._play(pd, "run2", 0.25, 0.4)
			continue
		if pd.has("sl"): continue        # sitlean373 runs its own clips
		# their own small round of clips while they stay
		pd.u371_t = float(pd.u371_t) - 0.2
		if float(pd.u371_t) <= 0.0:
			var kd: Dictionary = KINDS[s.kind]
			pd.u371_t = rng.randf_range(kd.every.x, kd.every.y)
			crowd._play(pd, (kd.clips as Array)[rng.randi() % (kd.clips as Array).size()])
		if s.kind == "vending" and float(pd.t) < 0.6 and pd.anim != "hop": crowd._play(pd, "hop")
