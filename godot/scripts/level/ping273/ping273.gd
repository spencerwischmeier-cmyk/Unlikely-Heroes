extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## ping273 (`--no-ping273` = off): the Dodger Ping's trail follows a real route instead of a straight line.
## Before: dodger_ping.gd laid its dots on a straight line toward the find / objective, so over a gap, a lagoon or a drop the
## dots hung in the air (pass 42: the trails to w_gd2 and yard_w2 had 8 and 7 dots over a drop; 8 of 17 finds had some).
## Now: a walk graph of the level is baked once from the physics world, a few ms a frame (cells of 1 m, up to 8 standable
## surfaces per cell, none inside solid props; `--ping273-probe` measures it). A* runs over it, on a worker thread, with the moves
## Vesk really has: walk and ramps, step / double-jump up (<= 2.7 m), drops (<= 14 m), jumps and glides over a gap from a cliff edge
## (each hop is checked with a ray before it is used), the grind rails (both ways, only unlocked ones) and the swing hooks (hook to
## hook, hook to the ground under it).
## The trail's dots then sit on that route (first ~24 m of it, each on the floor; none are drawn in mid-air over a gap).
## When the graph is not ready, the goal is not reachable in it or the platform is a phone, the old straight line is used.
## The bake costs about 3 ms of a frame for a few seconds after the Ping is unlocked, a search runs off the main thread (about
## half a second; the trail appears when it is done). No new nodes in the scene, no lights, no instance uniforms.
const Device := preload("res://scripts/device.gd")
static var on := not OS.get_cmdline_user_args().has("--no-ping273")
static var inst: Node = null

const CELL := 1.0
const ORG_X := -136.0
const ORG_Z := -142.0
const W := 300
const H := 300
const PENDING := "pending"        # dots(): a search is running, ask again next frame
const K := 8                      # surfaces kept per cell, highest first
const TOP := 60.0
const BOT := -8.0
const WALK_SLOPE := 0.7           # a rise up to this much per metre is walked (ramps, kerbs)
const UP_JUMP := 2.7              # (double) jump up
const DROP_MAX := 14.0
const GAP_RANGE := 20.0           # m of a jump / glide over level ground
const BUDGET_US := 3000

const DX := [1, -1, 0, 0, 1, 1, -1, -1]
const DZ := [0, 0, 1, -1, 1, -1, 1, -1]

var ys := PackedFloat32Array()
var cnt := PackedByteArray()
var blk := PackedByteArray()      # per node: bit0 the +x neighbour at the same level is walled off, bit1 the +z one
var stage := 0                    # 0 columns, 1 walls, 2 links, 3 ready
var cur := 0
var ready_ := false
var links := {}                   # node -> Array of [node, cost]
var _ray := PhysicsRayQueryParameters3D.new()
var _sph := SphereShape3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _wait := 0.0
var surfaces := 0
var bake_ms := 0

# search scratch. mem616: made for a search and let go after it (6 MB that lay idle between Pings)
static var M616: bool = preload("res://scripts/level/mem616/mem616.gd").ON
var _g := PackedFloat32Array()
var _par := PackedInt32Array()
var _seen := PackedByteArray()
var _hn := PackedInt32Array()     # binary heap
var _hf := PackedFloat32Array()
var _hs := 0
var _en := PackedInt32Array()
var _ec := PackedFloat32Array()
var _ne := 0
var last_expanded := 0
var partial := false           # the last search ended at last_best short of the goal (no way on in the graph)
var last_best := -1            # the node nearest the goal that the last search reached (where a failed search got stuck)

func _ready() -> void:
	inst = self
	if not on or (Device.phone() and not OS.get_cmdline_user_args().has("--ping273-phone")): set_process(false); return
	_ray.collision_mask = 1
	_sph.radius = 0.4
	_sq.shape = _sph; _sq.collision_mask = 1
	ys.resize(W * H * K); cnt.resize(W * H); blk.resize(W * H * K)

func _exit_tree() -> void:
	if inst == self: inst = null
	if _task >= 0 and F756.ON: _stop = true; WorkerThreadPool.wait_for_task_completion(_task); _task = -1     # f756: the search reads this node

func _process(dt: float) -> void:
	if ready_: _watch_gates(dt); return
	if Game.player == null or Game.level == null: return
	var dp = Game.main.get_node_or_null("DodgerPing") if Game.main else null
	if dp == null or not dp.get("unlocked"): return
	if Game.input_locked: return
	_wait -= dt
	if _wait > 0.0: return
	_bake(BUDGET_US)

## the whole bake at once (probe, tests)
func bake_now() -> void:
	if not on: return
	if ys.is_empty(): _ready()
	while not ready_: _bake(1000000)

func _bake(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	var space := Game.level.get_world_3d().direct_space_state
	var n := W * H
	if stage == 0:
		while cur < n:
			_scan_col(cur, space); cur += 1
			if (cur & 15) == 0 and Time.get_ticks_usec() - t0 > budget_us: bake_ms += (Time.get_ticks_usec() - t0) / 1000; return
		stage = 1; cur = 0
	if stage == 1:
		while cur < n:
			_walls(cur, space); cur += 1
			if (cur & 15) == 0 and Time.get_ticks_usec() - t0 > budget_us: bake_ms += (Time.get_ticks_usec() - t0) / 1000; return
		stage = 2
	if stage == 2:
		_strip_movers()
		_note_gates()
		_build_links()
		stage = 3; ready_ = true
		if OS.get_cmdline_user_args().has("--ping273-dbg"): print("[ping273] graph ready: %d surfaces, %d links, %d ms of baking" % [surfaces, links.size(), bake_ms])
		if not M616: _g.resize(W * H * K); _par.resize(W * H * K); _seen.resize(W * H * K)
		_en.resize(1200); _ec.resize(1200)
	bake_ms += (Time.get_ticks_usec() - t0) / 1000

func _scan_col(c: int, space: PhysicsDirectSpaceState3D) -> void:
	var x := ORG_X + ((c % W) + 0.5) * CELL
	var z := ORG_Z + ((c / W) + 0.5) * CELL
	var from_y := TOP
	var n := 0
	var prev := 1e9
	for it in 16:
		_ray.from = Vector3(x, from_y, z); _ray.to = Vector3(x, BOT, z)
		var hit := space.intersect_ray(_ray)
		if hit.is_empty(): break
		var hy: float = (hit.position as Vector3).y
		if (hit.normal as Vector3).y >= 0.7 and n < K and prev - hy > 0.3:
			_sq.transform = Transform3D(Basis(), Vector3(x, hy + 0.75, z))
			if space.intersect_shape(_sq, 1).is_empty():
				ys[c * K + n] = hy; n += 1; prev = hy
		from_y = hy - 0.12
	cnt[c] = n
	surfaces += n

## a walked step at the same level that a wall / fence / rail stands across: bit0 toward +x, bit1 toward +z
func _walls(c: int, space: PhysicsDirectSpaceState3D) -> void:
	var m: int = cnt[c]
	if m == 0: return
	var cx := c % W; var cz := c / W
	for k in m:
		var y := ys[c * K + k]
		var bits := 0
		for d in 2:
			var nx := cx + (1 if d == 0 else 0); var nz := cz + (1 if d == 1 else 0)
			if nx >= W or nz >= H: continue
			var j := _near(nz * W + nx, y, 0.6)
			if j < 0: continue
			var y2 := ys[(nz * W + nx) * K + j]
			var x := ORG_X + (cx + 0.5) * CELL; var z := ORG_Z + (cz + 0.5) * CELL
			_ray.from = Vector3(x, y + 0.8, z)
			_ray.to = Vector3(x + (CELL if d == 0 else 0.0), y2 + 0.8, z + (CELL if d == 1 else 0.0))
			if not space.intersect_ray(_ray).is_empty(): bits |= (1 << d)
		blk[c * K + k] = bits

## index of the surface of column c closest to y within tol, or -1
func _near(c: int, y: float, tol: float) -> int:
	var best := -1; var bd := tol
	for k in cnt[c]:
		var d := absf(ys[c * K + k] - y)
		if d <= bd: bd = d; best = k
	return best

func _pos(a: int) -> Vector3:
	var c := a / K
	return Vector3(ORG_X + ((c % W) + 0.5) * CELL, ys[a], ORG_Z + ((c / W) + 0.5) * CELL)

## nearest node to p: same column first, then rings out to `rings` cells; y within [-dn, +up] of p.y when possible
func node_near(p: Vector3, rings := 3, dn := 2.5, up := 3.0) -> int:
	var cx := int(floorf((p.x - ORG_X) / CELL)); var cz := int(floorf((p.z - ORG_Z) / CELL))
	var best := -1; var bd := 1e9
	for r in rings + 1:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r: continue
				var nx := cx + dx; var nz := cz + dz
				if nx < 0 or nz < 0 or nx >= W or nz >= H: continue
				var c := nz * W + nx
				for k in cnt[c]:
					var a := c * K + k
					var q := _pos(a)
					if q.y > p.y + up or q.y < p.y - dn: continue
					var d := q.distance_squared_to(p)
					if d < bd: bd = d; best = a
		if best >= 0 and r >= 1: break
	return best

# ---------------------------------------------------------------- links: rails and hooks
func _add_link(a: int, b: int, cost: float) -> void:
	if a < 0 or b < 0 or a == b: return
	if not links.has(a): links[a] = []
	(links[a] as Array).append([b, cost])

func _build_links() -> void:
	links.clear()
	var L = Game.level
	if L == null: return
	for r in L.get("rails"):
		var cv: Curve3D = r.curve
		var xf := Transform3D()
		if is_instance_valid(r.path): xf = (r.path as Node3D).global_transform if (r.path as Node3D).is_inside_tree() else (r.path as Node3D).transform
		var a := xf * cv.get_point_position(0)
		var b := xf * cv.get_point_position(cv.point_count - 1)
		var na := node_near(a, 4, 3.0, 4.0); var nb := node_near(b, 4, 3.0, 4.0)
		var len := float(r.get("length", a.distance_to(b)))
		_add_link(na, nb, len * 0.35 + 2.0); _add_link(nb, na, len * 0.35 + 2.0)
		if not r.get("locked", false) or na < 0 or nb < 0: continue
		# a rail still locked (its zone not cleared) is skipped at search time, while it stays locked
		(links[na] as Array).back().append(r); (links[nb] as Array).back().append(r)
	for m in movers_baked:
		var na := node_near(m.stop_a, 4, 3.0, 3.0); var nb := node_near(m.stop_b, 4, 3.0, 3.0)
		var cost := float(m.stop_a.distance_to(m.stop_b)) * 0.6 + 8.0
		for pr in [[na, nb], [nb, na]]:
			if pr[0] < 0 or pr[1] < 0 or pr[0] == pr[1]: continue
			_add_link(pr[0], pr[1], cost)
			(links[pr[0]] as Array).back().append(m.ref)      # a ride: only while the lift is powered
	var hs: Array = L.get("hooks").filter(func(h): return is_instance_valid(h) and (h as Node3D).is_inside_tree())
	var hn := []
	for h in hs:
		var hp: Vector3 = (h as Node3D).global_position
		hn.append(node_near(hp - Vector3(0, 6.0, 0), 5, 14.0, 4.0))
	for i in hs.size():
		for j in hs.size():
			if i == j: continue
			var d := ((hs[i] as Node3D).global_position).distance_to((hs[j] as Node3D).global_position)
			if d <= 22.0: _add_link(hn[i], hn[j], d * 0.8 + 3.0)

# ---------------------------------------------------------------- gates and lifts
## the lifts (L.movers) were baked where they stood: their decks come out of the graph, and their two stops are linked as a ride that
## counts only while the lift is powered. The shut force-field gates (L.gates) were baked as walls; when one opens its cells are rebaked.
var movers_baked: Array = []      # { ref (the level's mover dict), stop_a, stop_b } (world)
var gates_baked := {}             # id -> { node, rect: Rect2 (xz), y0, y1 }
var _gate_t := 0.0
var gate_col := PackedByteArray()  # 1 in the cells of a shut gate: nothing walks, jumps or glides through them

func _strip_movers() -> void:
	movers_baked.clear()
	var L = Game.level
	for m in L.get("movers"):
		var body: Node3D = F1167.here(m.body)
		if not is_instance_valid(body) or not body.is_inside_tree(): continue
		var cs := body.get_child(0) as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D): continue
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var u := 0.5 - 0.5 * cos(float(m.t) / float(m.period) * TAU) if m.powered else 0.0
		var off: Vector3 = body.global_position - (m.a as Vector3).lerp(m.b, u)
		var top := body.global_position.y + sz.y * 0.5
		_erase_rect(Rect2(body.global_position.x - sz.x * 0.5 - 0.5, body.global_position.z - sz.z * 0.5 - 0.5, sz.x + 1.0, sz.z + 1.0), top - 0.5, top + 0.5)
		movers_baked.append({ ref = m, stop_a = (m.a as Vector3) + off + Vector3(0, sz.y * 0.5, 0), stop_b = (m.b as Vector3) + off + Vector3(0, sz.y * 0.5, 0) })

func _cells(r: Rect2) -> Rect2i:
	var x0 := clampi(int(floorf((r.position.x - ORG_X) / CELL)), 0, W - 1); var z0 := clampi(int(floorf((r.position.y - ORG_Z) / CELL)), 0, H - 1)
	var x1 := clampi(int(floorf((r.end.x - ORG_X) / CELL)), 0, W - 1); var z1 := clampi(int(floorf((r.end.y - ORG_Z) / CELL)), 0, H - 1)
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)

## take the surfaces between y0 and y1 out of the cells under r
func _erase_rect(r: Rect2, y0: float, y1: float) -> void:
	var cr := _cells(r)
	for cz in range(cr.position.y, cr.end.y):
		for cx in range(cr.position.x, cr.end.x):
			var c := cz * W + cx
			var keep := []
			for k in cnt[c]:
				var y := ys[c * K + k]
				if y < y0 or y > y1: keep.append(y)
			for i in keep.size(): ys[c * K + i] = keep[i]
			surfaces -= cnt[c] - keep.size()
			cnt[c] = keep.size()

func _note_gates() -> void:
	gates_baked.clear()
	gate_col.resize(W * H); gate_col.fill(0)
	var gs = Game.level.get("gates")
	if not (gs is Dictionary): return
	for id in gs:
		var n: Node3D = gs[id]
		if not is_instance_valid(n) or not n.is_inside_tree(): continue
		var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
		for sb in n.find_children("*", "StaticBody3D", true, false):
			for cs in (sb as Node).get_children():
				if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
					var sz: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size
					var xf := (cs as CollisionShape3D).global_transform
					for sx in [-0.5, 0.5]: for sy in [-0.5, 0.5]: for sz2 in [-0.5, 0.5]:
						var q: Vector3 = xf * (Vector3(sx, sy, sz2) * sz)
						lo = lo.min(q); hi = hi.max(q)
		if lo.x > hi.x: continue
		_mark_gate(Rect2(lo.x - 0.3, lo.z - 0.3, hi.x - lo.x + 0.6, hi.z - lo.z + 0.6), 1)
		gates_baked[id] = { node = n, rect = Rect2(lo.x - 1.0, lo.z - 1.0, hi.x - lo.x + 2.0, hi.z - lo.z + 2.0), y0 = lo.y - 0.5, y1 = hi.y + 0.5 }

func _mark_gate(r: Rect2, v: int) -> void:
	var cr := _cells(r)
	for cz in range(cr.position.y, cr.end.y):
		for cx in range(cr.position.x, cr.end.x): gate_col[cz * W + cx] = v

## a gate that has opened: its cells are scanned again once its field is gone (a worker search is never running meanwhile)
func _watch_gates(dt: float) -> void:
	_gate_t -= dt
	if _gate_t > 0.0: return
	_gate_t = 0.5
	var gs = Game.level.get("gates") if Game.level else null
	for id in gates_baked.keys():
		if gs is Dictionary and gs.has(id): continue      # still shut
		if _task >= 0: return
		var gr: Rect2 = gates_baked[id].rect
		_mark_gate(gr.grow(-0.7), 0)
		_rebake_rect(gr)
		gates_baked.erase(id)

func _rebake_rect(r: Rect2) -> void:
	var space := Game.level.get_world_3d().direct_space_state
	var cr := _cells(r)
	var surf0 := 0
	for cz in range(cr.position.y, cr.end.y):
		for cx in range(cr.position.x, cr.end.x):
			surf0 += cnt[cz * W + cx]
			surfaces -= cnt[cz * W + cx]
			_scan_col(cz * W + cx, space)
	for cz in range(maxi(cr.position.y - 1, 0), mini(cr.end.y + 1, H)):
		for cx in range(maxi(cr.position.x - 1, 0), mini(cr.end.x + 1, W)): _walls(cz * W + cx, space)
	_cache.clear()
	if OS.get_cmdline_user_args().has("--ping273-dbg"): print("[ping273] gate opened: rebaked %d cells" % (cr.size.x * cr.size.y))

## is p inside a shut gate (a route must not run through one)
func in_shut_gate(p: Vector3) -> bool:
	for id in gates_baked:
		var g: Dictionary = gates_baked[id]
		if (g.rect as Rect2).has_point(Vector2(p.x, p.z)) and p.y > g.y0 and p.y < g.y1: return true
	return false

# ---------------------------------------------------------------- search
func _locked_rail(e: Array) -> bool:
	if e.size() < 3: return false
	var r: Dictionary = e[2]
	if r.has("powered"): return not r.powered      # a lift ride (its stops are linked): only while it runs
	return r.get("locked", false)

func _heap_push(n: int, f: float) -> void:
	var i := _hs
	_hs += 1
	if _hn.size() < _hs: _hn.resize(_hs * 2); _hf.resize(_hs * 2)
	while i > 0:
		var p := (i - 1) >> 1
		if _hf[p] <= f: break
		_hn[i] = _hn[p]; _hf[i] = _hf[p]; i = p
	_hn[i] = n; _hf[i] = f

func _heap_pop() -> int:
	var top := _hn[0]
	_hs -= 1
	if _hs > 0:
		var n := _hn[_hs]; var f := _hf[_hs]
		var i := 0
		while true:
			var l := i * 2 + 1
			if l >= _hs: break
			if l + 1 < _hs and _hf[l + 1] < _hf[l]: l += 1
			if _hf[l] >= f: break
			_hn[i] = _hn[l]; _hf[i] = _hf[l]; i = l
		_hn[i] = n; _hf[i] = f
	return top

var _cur := -1
func _emit(b: int, cost: float) -> void:
	if not _banned.is_empty() and _banned.has(_cur * 1048576 + b): return
	if _ne >= _en.size(): _en.resize(_ne * 2); _ec.resize(_ne * 2)
	_en[_ne] = b; _ec[_ne] = cost; _ne += 1

## the moves out of node a into _en / _ec
func _expand(a: int) -> void:
	_ne = 0; _cur = a
	var c := a / K
	var cx := c % W; var cz := c / W
	var y := ys[a]
	for di in 8:
		var dxx: int = DX[di]; var dzz: int = DZ[di]
		var nx := cx + dxx; var nz := cz + dzz
		if nx < 0 or nz < 0 or nx >= W or nz >= H: continue
		var dist := CELL if di < 4 else CELL * 1.4142
		var wk := WALK_SLOPE * dist
		var nc := nz * W + nx
		if gate_col[nc] != 0: continue
		var way := false            # a way on at this level or a jump up: not a cliff
		for j in cnt[nc]:
			var dy := ys[nc * K + j] - y
			if dy > UP_JUMP: continue
			var b := nc * K + j
			if dy >= -wk:
				way = true
				if dy <= wk:
					if absf(dy) < 0.6 and _walled(a, dxx, dzz, nc, j): continue
					if di >= 4 and not _diag_ok(cx, cz, dxx, dzz, y): continue
					_emit(b, dist * (1.0 + 0.12 * absf(dy)))
				else:
					_emit(b, dist + 2.0 + 2.0 * dy)
			else:
				if dy >= -DROP_MAX and (di < 4 or _diag_ok(cx, cz, dxx, dzz, y)): _emit(b, dist + 0.5 + 0.35 * (-dy))
				break
		if not way: _gaps(a, cx, cz, y, dxx, dzz, dist)
	if links.has(a):
		for e in links[a]:
			if _locked_rail(e): continue
			_emit(e[0], e[1])

func _walled(a: int, dxx: int, dzz: int, nc: int, j: int) -> bool:
	if dxx != 0 and dzz != 0: return false
	if dxx == 1: return (blk[a] & 1) != 0
	if dzz == 1: return (blk[a] & 2) != 0
	if dxx == -1: return (blk[nc * K + j] & 1) != 0
	return (blk[nc * K + j] & 2) != 0

## a diagonal step needs both sides open at about this level (no cutting a corner over a drop or through a wall)
func _diag_ok(cx: int, cz: int, dxx: int, dzz: int, y: float) -> bool:
	return _near(cz * W + cx + dxx, y, 0.7) >= 0 and _near((cz + dzz) * W + cx, y, 0.7) >= 0

## from a cliff: the first ground a jump / glide reaches along this direction (about level, up to 1 m higher, a few m lower)
func _gaps(a: int, cx: int, cz: int, y: float, dxx: int, dzz: int, dist: float) -> void:
	var rmax := int(24.0 / dist)
	var r := 1
	var low_done := false         # the first lower ground is taken (a drop with a run-up); the search goes on for level ground
	while r < rmax:
		r += 1 if r < 8 else 2
		var nx := cx + dxx * r; var nz := cz + dzz * r
		if nx < 0 or nz < 0 or nx >= W or nz >= H: return
		var d := dist * r
		var nc := nz * W + nx
		if gate_col[nc] != 0: return
		var found := false
		for j in cnt[nc]:
			var y2 := ys[nc * K + j]
			var dy := y2 - y
			if dy > 2.4 or dy < -4.0: continue
			var cap := GAP_RANGE + 2.5 * maxf(-dy, 0.0) - (4.0 * dy if dy > 0.0 else 0.0)
			if d > cap: continue
			if _banned.has(a * 1048576 + (nc * K + j)): continue
			if dy < -1.0 and low_done: continue
			if _corridor_blocked(cx, cz, dxx, dzz, r, minf(y, y2) + 1.0, maxf(y, y2) + 3.0): continue
			_emit(nc * K + j, d * 1.6 + 6.0)
			if dy < -1.0: low_done = true
			else: found = true
		if found: return

func _corridor_blocked(cx: int, cz: int, dxx: int, dzz: int, r: int, lo: float, hi: float) -> bool:
	for i in range(1, r):
		var c := (cz + dzz * i) * W + (cx + dxx * i)
		if gate_col[c] != 0: return true
		for k in cnt[c]:
			var yy := ys[c * K + k]
			if yy > lo and yy < hi: return true
	return false

## the node path from a to b (including both), or an empty array
func find_path(a: int, b: int, max_exp := 30000, want_partial := true) -> PackedInt32Array:
	if not ready_ or a < 0 or b < 0: return PackedInt32Array()
	if M616: _g.resize(W * H * K); _par.resize(W * H * K); _seen.resize(W * H * K)
	var out := _find(a, b, max_exp, want_partial)
	if M616: _g = PackedFloat32Array(); _par = PackedInt32Array(); _seen = PackedByteArray()
	return out

func _find(a: int, b: int, max_exp: int, want_partial: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	_g.fill(INF); _seen.fill(0)
	_hs = 0
	_g[a] = 0.0; _par[a] = -1
	var pb := _pos(b)
	_heap_push(a, _pos(a).distance_to(pb) * HW)
	var ex := 0
	var bestd := 1e9
	var t_end := Time.get_ticks_msec() + 2500
	last_best = a
	while _hs > 0 and ex < max_exp:
		if (ex & 255) == 255 and (_stop or Time.get_ticks_msec() > t_end): break
		var u := _heap_pop()
		if _seen[u] != 0: continue
		_seen[u] = 1; ex += 1
		var du := _pos(u).distance_squared_to(pb)
		if du < bestd: bestd = du; last_best = u
		if u == b: break
		_expand(u)
		var gu := _g[u]
		for i in _ne:
			var v := _en[i]
			var ng := gu + _ec[i]
			if ng < _g[v]:
				_g[v] = ng; _par[v] = u
				_heap_push(v, ng + _pos(v).distance_to(pb) * HW)
	last_expanded = ex
	partial = _seen[b] == 0
	if partial and (not want_partial or last_best == a): return out
	var n := b if not partial else last_best
	while n != -1:
		out.append(n); n = _par[n]
	out.reverse()
	return out

# ---------------------------------------------------------------- the trail
var _banned := {}                 # a * 1048576 + b: hops a ray found blocked
var _cache := {}                  # "a:b" -> PackedInt32Array (empty: no route)
var _task := -1
const F756 := preload("res://scripts/level/f756/f756.gd")
var _stop := false                # the level is going: end the search
var _job := ""
var _job_a := -1
var _job_b := -1
var _job_res := PackedInt32Array()
const HW := 1.6                   # search weight on the straight distance to the goal (greedy: a good route fast, not the shortest)

## a hop (jump / glide) must be clear: a ray at head height from take-off to landing
func _hop_ok(p: int, q: int) -> bool:
	var u := _pos(p); var v := _pos(q)
	if Vector2(u.x - v.x, u.z - v.z).length() < 1.6: return true
	if links.has(p):
		for e in links[p]: if e[0] == q: return true
	var top := maxf(u.y, v.y) + 1.1
	_ray.from = Vector3(u.x, top, u.z); _ray.to = Vector3(v.x, top, v.z)
	return Game.level.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()

func _search_job() -> void:
	_job_res = find_path(_job_a, _job_b)

## up to `n` dot positions (on the floor) along the route from `from` to `to`, `first` m out and `step` m apart. Returns the
## array, null when there is no route / no graph (the caller lays its straight line), or PENDING while a search is running
## (call again with the same arguments each frame). `sync` waits for the search (probe).
static func dots(from: Vector3, to: Vector3, n: int, first: float, step: float, sync := false) -> Variant:
	if not on or inst == null or not is_instance_valid(inst) or not (inst as Node).get("ready_"): return null
	return inst._dots(from, to, n, first, step, sync)

func _dots(from: Vector3, to: Vector3, n: int, first: float, step: float, sync: bool) -> Variant:
	var a := node_near(from, 3, 3.0, 2.0)
	var b := node_near(to, 2, 2.0, 3.0)
	if b < 0: b = _rail_goal(to)            # hanging over a rail: the way there is to the rail's start
	if b < 0: b = node_near(to, 6, 10.0, 3.0)
	if a < 0 or b < 0: return null
	var r: Variant = _route(a, b, sync)
	if r is String: return PENDING
	var path: PackedInt32Array = r
	if path.size() < 2: return null
	var pts: Array = [from]
	for p in path: pts.append(_pos(p))
	pts.append(to)
	return _along(pts, n, first, step)

var _tries := 0

## the start node of a rail that runs within 3 m of p (a find hung over a grind line), or -1
func _rail_goal(p: Vector3) -> int:
	for r in Game.level.get("rails"):
		var cv: Curve3D = r.curve
		if cv == null or not is_instance_valid(r.path): continue
		var xf: Transform3D = (r.path as Node3D).global_transform if (r.path as Node3D).is_inside_tree() else (r.path as Node3D).transform
		var len := cv.get_baked_length()
		var u := 0.0
		while u <= len:
			if (xf * cv.sample_baked(u)).distance_to(p) < 3.0: return node_near(xf * cv.get_point_position(0), 4, 3.0, 4.0)
			u += 1.0
	return -1

## the checked node path a -> b (cached), or PENDING while the worker thread is on it
func _route(a: int, b: int, sync: bool) -> Variant:
	var key := "%d:%d" % [a, b]
	if _cache.has(key): return _cache[key]
	if _task >= 0 and _job != key:       # busy with an older Ping's search: let it finish and drop it
		if not WorkerThreadPool.is_task_completed(_task) and not sync: return PENDING
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if _task < 0:
		_job = key; _job_a = a; _job_b = b; _tries = 0
		if not sync:
			_task = WorkerThreadPool.add_task(_search_job)
			return PENDING
		_job_res = find_path(a, b)
	else:
		if not sync and not WorkerThreadPool.is_task_completed(_task): return PENDING
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	while true:
		# the hops (jumps / glides) are checked with a ray; a blocked one is banned and the search runs again
		var bad := false
		var path := _job_res
		for i in range(1, path.size()):
			if not _hop_ok(path[i - 1], path[i]) or in_shut_gate(_pos(path[i])): _banned[path[i - 1] * 1048576 + path[i]] = true; bad = true
		if not bad or _tries >= 8: break
		_tries += 1
		if not sync:
			_task = WorkerThreadPool.add_task(_search_job)
			return PENDING
		_job_res = find_path(a, b)
	_cache[key] = _job_res
	return _job_res

## dots at arc length first, first+step... along the polyline; a long hop (jump / glide / rail) puts no dot in the air
func _along(pts: Array, n: int, first: float, step: float) -> Array:
	var out := []
	var want := first
	var acc := 0.0
	var total := 0.0
	for i in range(1, pts.size()): total += (pts[i] as Vector3).distance_to(pts[i - 1])
	for i in range(1, pts.size()):
		var p0: Vector3 = pts[i - 1]; var p1: Vector3 = pts[i]
		var seg := p0.distance_to(p1)
		var hz := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		var air := hz > 3.2 or absf(p1.y - p0.y) > 1.5
		while want <= acc + seg and out.size() < n:
			if want > total - 2.0: return out
			var f := (want - acc) / maxf(seg, 0.001)
			var q := p0.lerp(p1, f)
			if air: q = p0 if f < 0.5 else p1
			if out.is_empty() or (out[out.size() - 1] as Vector3).distance_to(q) > 0.5: out.append(q)
			want += step
		acc += seg
		if out.size() >= n: break
	return out
