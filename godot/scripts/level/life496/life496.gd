extends Node
## life496 (2026-12-22, `--no-life496` = off): the crowd's walk grid no longer walks through thin props.
## crowd.gd marks a 1 m cell blocked only when one ray down its middle hits something above the floor; clip231's grid
## pass adds cells under visible meshes. A collider thinner than a cell that misses both (a rail, a post, a bollard, a
## fence, an invisible partition) leaves its cells walkable and the step between them open, so people walked through it
## and stood in it (life495 found the freight rail at (-2, 0, -30): a 0.25 m box between two cell middles).
## As soon as the crowd's grid is in, one pass over every walkable cell, a slice a frame (clip231's own mesh pass can
## take minutes of slices on a slow machine; when it rebuilds a layer's path grid, the blocks made here are put back in):
##   BOX   a 0.5 x 0.5 m box round the cell's middle, from 0.35 to 1.5 m above its floor, against static bodies on
##         layer 1 (what the crowd's own scan uses): something within ~0.25 m of where a body stands.
##   STEP  a ray at knee and chest height from the cell's middle to each walkable neighbour's (straight and diagonal):
##         something between them. The cell nearer the hit is the one to block (on a tie, the more shut-in one).
## Only blocks are added, and only where a block keeps the grid in one piece: a cell is blocked only when its open
## neighbours stay joined round it (a "simple" cell: its open sides form one run round the ring), applied one at a time
## so a line of blocks can never cut a lane, a doorway or a stair across. Nothing is moved or reopened.
## Then: people standing in a newly blocked cell step to the nearest open cell they can reach without crossing a
## collider (no stepping out through the wall), walkers whose path crosses a new block plan again, and use371 spots
## (rails, stalls, benches ...) on a blocked cell are retired. One-off: a few hundred ms of slices at load; after it, only a
## check twice a second whether a layer's path grid was swapped.
## `--life496-log` prints the counts, the colliders behind the blocks and crowd145-test's path check every 30 s.

const T1128 := preload("res://scripts/level/t1128/t1128.gd")
const L1083 := preload("res://scripts/level/l1083/l1083.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-life496")
const BUDGET_US := 1500
const LO := 0.35
const HI := 1.5
const HALF := 0.25
const HS := [0.5, 1.05]
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]

var crowd: Node = null
var stage := 0                  # 0 wait, 1 test, 2 block, 3 people + spots, 4 done
var li := 0
var i := 0
var cand := PackedInt32Array()  # this layer's cells to block, in order
var mark := PackedByteArray()
var stats := {box = 0, step = 0, blocked = 0, kept = 0, moved = 0, stuck = 0, replanned = 0, spots = 0}
var blocked: Array = []         # per layer: PackedInt32Array of the cells blocked here
var us := 0
var long_us := 0
var frames := 0
var t := 0.0
var log_on := OS.get_cmdline_user_args().has("--life496-log")
var _box := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _spot_n := 0
var _spot_t := 0.0
var _mem0 := 0
var mem_peak := 0               # (--life496-log) static memory over the pass, above where it started

func _ready() -> void:
	if log_on:
		var wn := Watch.new(); wn.l6 = self; wn.name = "Watch"; add_child(wn)
	var b := BoxShape3D.new(); b.size = Vector3(HALF * 2.0, HI - LO, HALF * 2.0)
	_box.shape = b; _box.collision_mask = 1; _box.collide_with_areas = false
	_ray.collision_mask = 1; _ray.collide_with_areas = false

func _process(dt: float) -> void:
	t += dt
	if stage == 4:
		_keep_t -= dt
		if _keep_t <= 0.0: _keep_t = 0.5; _keep()
		_spot_t -= dt
		if _spot_t <= 0.0: _spot_t = 2.0; _retire_spots()      # (sitlean373 adds bench spots after use371)
		return
	if stage == 0:
		if not _grid_final(): return
		stage = 1
		if log_on:
			var c2: Node = Game.level.get_node_or_null("Clip231") if Game.level else null
			print("[life496] pass starts at %.1f s (engine %.1f s), clip231 stage %s" % [t, Time.get_ticks_msec() / 1000.0, str(c2.get("stage")) if c2 else "none"])
		_mem0 = OS.get_static_memory_usage()
		blocked.resize(crowd.layers.size())
		for k in blocked.size(): blocked[k] = PackedInt32Array()
		_begin_layer()
	var t0 := Time.get_ticks_usec()
	var until := t0 + BUDGET_US
	var space := (crowd as Node3D).get_world_3d().direct_space_state
	while Time.get_ticks_usec() < until and stage < 4:
		if stage == 1:
			var ly: Dictionary = crowd.layers[li]
			var n: int = ly.w * ly.h
			while i < n and Time.get_ticks_usec() < until:
				_test(space, ly, i); i += 1
			if i >= n: stage = 2; i = 0
		elif stage == 2:
			var b0: int = stats.blocked
			var done_l := _apply(crowd.layers[li], until)
			if stats.blocked > b0: _replan(li)          # (walkers through a cell blocked just now plan again at once)
			if not done_l: continue
			ai = 0
			li += 1
			if li < crowd.layers.size(): stage = 1; _begin_layer()
			else: stage = 3
		elif stage == 3:
			_people(space)
			_retire_spots()
			stage = 4; _done_t = t
			_grids.resize(crowd.layers.size())
			for k in crowd.layers.size(): _grids[k] = crowd.layers[k].astar
			cand = PackedInt32Array(); mark = PackedByteArray()
			if log_on:
				var ks := by_what.keys(); ks.sort_custom(func(x, y): return int(by_what[x]) > int(by_what[y]))
				var top := []
				for k in ks.slice(0, 25): top.append("%s %d" % [k, by_what[k]])
				print("[life496] hits by collider: %s" % str(top))
				print("[life496] memory: peak +%.0f KB during the pass, +%.0f KB kept after it" % [mem_peak / 1024.0, (OS.get_static_memory_usage() - _mem0) / 1024.0])
				var per := []
				for k in blocked.size(): per.append((blocked[k] as PackedInt32Array).size())
				print("[life496] walk grid: %s (blocked per layer %s), %.0f ms of work over %d frames, longest slice %.1f ms, at %.1f s" % [str(stats), str(per), us / 1000.0, frames + 1, long_us / 1000.0, t])
	if log_on: mem_peak = maxi(mem_peak, OS.get_static_memory_usage() - _mem0)
	var d := Time.get_ticks_usec() - t0
	us += d; long_us = maxi(long_us, d); frames += 1

## the crowd's grid is in (clip231's own pass may still be under way: see _keep)
func _grid_final() -> bool:
	if crowd == null:
		crowd = U371.find_crowd(get_tree())
		if crowd == null: return false
	if not crowd.ready_: return false
	for ly in crowd.layers:
		if ly.astar == null: return false
	return true

func _begin_layer() -> void:
	var ly: Dictionary = crowd.layers[li]
	cand = PackedInt32Array()
	mark = PackedByteArray(); mark.resize(int(ly.w) * int(ly.h))
	i = 0

func _add(idx: int) -> void:
	if mark[idx] != 0: return
	mark[idx] = 1; cand.append(idx)

func _test(space: PhysicsDirectSpaceState3D, ly: Dictionary, idx: int) -> void:
	var wk: PackedByteArray = ly.walk
	if wk[idx] == 0: return
	var w: int = ly.w
	var c := Vector2i(idx % w, idx / w)
	var a: Vector3 = crowd._world(ly, c)
	var ya: float = ly.hgt[idx]
	# BOX: something solid right where a body stands
	_box.transform = Transform3D(Basis(), Vector3(a.x, ya + (LO + HI) * 0.5, a.z))
	for r in space.intersect_shape(_box, 4):
		if _solid(r.collider):
			stats.box += 1; _note(r.collider); _add(idx); return
	# STEP: something between this cell's middle and a neighbour's
	for d in DIRS:
		var nb: Vector2i = c + d
		if nb.x < 0 or nb.y < 0 or nb.x >= w or nb.y >= ly.h: continue
		var j: int = nb.y * w + nb.x
		if wk[j] == 0: continue
		var yb: float = ly.hgt[j]
		if absf(ya - yb) > 0.3: continue
		var b: Vector3 = crowd._world(ly, nb)
		for h in HS:
			_ray.from = Vector3(a.x, ya + h, a.z); _ray.to = Vector3(b.x, yb + h, b.z)
			var r := space.intersect_ray(_ray)
			if r.is_empty() or not _solid(r.collider): continue
			stats.step += 1; _note(r.collider)
			var da := Vector2(r.position.x - a.x, r.position.z - a.z).length()
			var db := Vector2(r.position.x - b.x, r.position.z - b.z).length()
			if absf(da - db) < 0.08: _add(idx if _open_round(ly, c) <= _open_round(ly, nb) else j)
			elif da < db: _add(idx)
			else: _add(j)
			break

var by_what := {}               # (--life496-log) collider path start -> cells
func _note(col: Object) -> void:
	if not log_on: return
	var k := str((col as Node).get_path()).get_slice("/", 3) + "/" + str((col as Node).get_path()).get_slice("/", 4)
	by_what[k] = int(by_what.get(k, 0)) + 1

static func _solid(col: Object) -> bool:
	return col != null and col is StaticBody3D and col != Game.player and not (T1128.ON and T1128.passing(col))      # t1128: gone after the fight

func _open_round(ly: Dictionary, c: Vector2i) -> int:
	var n := 0
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if (dx != 0 or dz != 0) and crowd._walk_at(ly, c + Vector2i(dx, dz)) != 0: n += 1
	return n

## a cell whose open sides form one run round its ring of 8: blocking it splits nothing (4-way moves; a diagonal
## corner only joins two sides when it is open itself)
func _simple(ly: Dictionary, c: Vector2i) -> bool:
	var ring := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
	var o := []
	for k in 8: o.append(crowd._walk_at(ly, c + ring[k]) != 0)
	# runs of joined open sides: a side (even k) is joined to the next side through the corner between them
	var sides := 0
	var runs := 0
	for k in [0, 2, 4, 6]:
		if not o[k]: continue
		sides += 1
		var prev: int = (k + 6) % 8
		if not (o[prev] and o[(k + 7) % 8]): runs += 1       # (the side before it is not joined to it)
	if sides == 0: return false                               # (a cell on its own: leave it be)
	if runs == 0: runs = 1                                    # (all four sides joined round)
	return runs == 1

var ai := 0                     # where _apply is in this layer's candidates
func _apply(ly: Dictionary, until: int) -> bool:
	var gs: Array = ly.astar if ly.astar is Array else [ly.astar]
	var w: int = ly.w
	var out: PackedInt32Array = blocked[li]
	while ai < cand.size():
		if Time.get_ticks_usec() > until:
			blocked[li] = out
			return false
		var idx: int = cand[ai]; ai += 1
		if ly.walk[idx] == 0: continue
		var c := Vector2i(idx % w, idx / w)
		if not _simple(ly, c): stats.kept += 1; continue
		ly.walk[idx] = 0
		for g in gs:
			if g is AStarGrid2D and (g as AStarGrid2D).is_in_boundsv(c): (g as AStarGrid2D).set_point_solid(c, true)
		out.append(idx)
		stats.blocked += 1
	blocked[li] = out
	return true

## clip231's grid pass (sliced over minutes on a slow machine) rebuilds a layer's path grid from a copy of the walk grid
## it took before the blocks here: when a layer's grid object changes, the blocks go back in (walk 0, solid) and
## walkers through them plan again
var _grids: Array = []          # per layer: the path grid (AStarGrid2D or the phone's Array of them) the blocks are in
var _keep_t := 0.0
var reapplied := 0
var _c231_seen := false
var lost := 0                   # (log) blocks found undone when clip231's pass ended
func _keep() -> void:
	var all := false
	if not _c231_seen:
		var c: Node = Game.level.get_node_or_null("Clip231") if Game.level else null
		if c == null or int(c.get("stage")) == 4: _c231_seen = true; all = true      # (its pass is over: check every layer once)
	var changed := false
	for k in crowd.layers.size():
		var ly: Dictionary = crowd.layers[k]
		if ly.astar == null: continue
		if not all and is_same(ly.astar, _grids[k]): continue
		_grids[k] = ly.astar
		var bl: PackedInt32Array = blocked[k]
		if bl.is_empty(): continue
		var gs: Array = ly.astar if ly.astar is Array else [ly.astar]
		var w: int = ly.w
		var n0 := 0
		for idx in bl:
			var c := Vector2i(idx % w, idx / w)
			var undone: bool = ly.walk[idx] != 0
			ly.walk[idx] = 0
			for g in gs:
				if g is AStarGrid2D and (g as AStarGrid2D).is_in_boundsv(c):
					if not (g as AStarGrid2D).is_point_solid(c): undone = true
					(g as AStarGrid2D).set_point_solid(c, true)
			if undone: n0 += 1
		lost += n0
		if n0 > 0: reapplied += 1; changed = true
	if changed:
		_people((crowd as Node3D).get_world_3d().direct_space_state)
	if (changed or all) and log_on: print("[life496] blocks checked after a grid rebuild at %.1f s: %d found undone and put back (%d layer grids)" % [t, lost, reapplied])

## people in a newly blocked cell step out on their own side; walkers through one plan again
func _people(space: PhysicsDirectSpaceState3D) -> void:
	for p in crowd.people:
		if p.state == "gone" or p.state == "board" or L1083.at_spot(p): continue
		var ly: Dictionary = crowd.layers[p.layer]
		if (blocked[p.layer] as PackedInt32Array).is_empty(): continue
		var c: Vector2i = crowd._cell(ly, p.pos)
		if crowd._walk_at(ly, c) == 0 and _was_blocked(p.layer, c):
			var to := _step_out(space, ly, p.pos, c)
			if to.x >= 0:
				var wp: Vector3 = crowd._world(ly, to)
				p.pos = Vector3(wp.x, p.pos.y, wp.z)
				if is_instance_valid(p.node): (p.node as Node3D).position = p.pos
				stats.moved += 1
			else:
				stats.stuck += 1
			if p.state == "walk": p.want_path = true
			continue
		if p.state == "walk" and not p.want_path:
			var pts: PackedVector3Array = p.get("path", PackedVector3Array())
			var from: Vector3 = p.pos
			for k in range(int(p.pi), pts.size()):
				if _crosses(ly, from, pts[k]): p.want_path = true; stats.replanned += 1; break
				from = pts[k]

## walkers on a layer whose path ahead crosses a closed cell plan again
func _replan(layer: int) -> void:
	var ly: Dictionary = crowd.layers[layer]
	for p in crowd.people:
		if p.state != "walk" or p.want_path or int(p.layer) != layer: continue
		var pts: PackedVector3Array = p.get("path", PackedVector3Array())
		var from: Vector3 = p.pos
		for k in range(int(p.pi), pts.size()):
			if _crosses(ly, from, pts[k]): p.want_path = true; stats.replanned += 1; break
			from = pts[k]

func _was_blocked(layer: int, c: Vector2i) -> bool:
	var ly: Dictionary = crowd.layers[layer]
	return (blocked[layer] as PackedInt32Array).has(c.y * int(ly.w) + c.x)

## the nearest open cell (within 3) reached from p without a collider in between
func _step_out(space: PhysicsDirectSpaceState3D, ly: Dictionary, p: Vector3, c: Vector2i) -> Vector2i:
	for r in range(1, 4):
		var best := Vector2i(-1, -1); var bd := 1e9
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r: continue
				var nc := c + Vector2i(dx, dz)
				if crowd._walk_at(ly, nc) == 0: continue
				var wp: Vector3 = crowd._world(ly, nc)
				var d := Vector2(wp.x - p.x, wp.z - p.z).length()
				if d >= bd: continue
				var ok := true
				for h in HS:
					_ray.from = p + Vector3(0, h, 0); _ray.to = Vector3(wp.x, p.y + h, wp.z)
					var hit := space.intersect_ray(_ray)
					if not hit.is_empty() and _solid(hit.collider): ok = false; break
				if ok: best = nc; bd = d
		if best.x >= 0: return best
	return Vector2i(-1, -1)

func _crosses(ly: Dictionary, a: Vector3, b: Vector3) -> bool:
	var v := b - a; v.y = 0
	var n := int(ceil(v.length() / 0.5))
	for k in range(1, n + 1):
		var q := a + v * (float(k) / float(n))
		if crowd._walk_at(ly, crowd._cell(ly, q)) == 0: return true
	return false

## use371 spots (and sitlean373's benches) standing on a blocked cell: nobody is sent there again
func _retire_spots() -> void:
	var u = U371.inst
	if u == null or not u.ready_: return
	var sp: Array = u.spots
	if sp.size() <= _spot_n or blocked.is_empty(): return
	for k in range(_spot_n, sp.size()):
		var s: Dictionary = sp[k]
		var ly: Dictionary = crowd.layers[int(s.layer)]
		if crowd._walk_at(ly, s.cell) == 0 and s.rest_until != INF and _was_blocked(int(s.layer), s.cell):
			s.rest_until = INF; stats.spots += 1
	_spot_n = sp.size()
	if log_on and stage == 4: print("[life496] use371 spots on blocked cells retired: %d of %d" % [stats.spots, _spot_n])

var _done_t := 0.0
var _w_seen := 0
## (--life496-log) crowd145-test's own check, every frame after everyone (a child at priority 205): a walker's path
## point on a closed cell, with what made it, and a count every 30 s

class Watch extends Node:
	var l6: Node
	func _ready() -> void: process_priority = 205
	var n_chk := 0
	var n_bad := 0
	var hb := 0.0
	func _process(dt: float) -> void:
		if l6.stage == 0: return
		hb += dt
		if hb > 30.0: hb = 0.0; print("[life496] watch: %d path points checked, %d on closed cells" % [n_chk, n_bad])
		var crowd: Node = l6.crowd
		for p in crowd.people:
			if not (p.has("c145") and p.state == "walk" and p.c145 == p.path and not p.want_path and not p.get("u371_last", false)): continue
			var ly: Dictionary = crowd.layers[p.layer]
			var pts: PackedVector3Array = p.path
			for k in range(p.pi, pts.size()):
				n_chk += 1
				var c: Vector2i = crowd._cell(ly, pts[k])
				if crowd._walk_at(ly, c) != 0: continue
				n_bad += 1
				if l6._w_seen >= 40: continue
				l6._w_seen += 1
				var gs: Array = ly.astar if ly.astar is Array else [ly.astar]
				var sol := []
				for g in gs: if g is AStarGrid2D and (g as AStarGrid2D).is_in_boundsv(c): sol.append((g as AStarGrid2D).is_point_solid(c))
				var keys := []
				for kk in p.keys():
					var ks := String(kk)
					if ks.begins_with("u371") or ks.begins_with("l495") or ks == "sl" or ks.begins_with("d364") or ks == "creep" or ks == "slot": keys.append(ks)
				var pstr := []
				for q in pts: pstr.append(str((q as Vector3).snapped(Vector3.ONE * 0.1)))
				print("[life496] frame %d point %d/%d on closed cell %s (ours %s, solid %s) pos %s cell %s walk %d role %s flee %s dest %s keys %s path %s" % [Engine.get_process_frames(), k, pts.size(), c, l6._was_blocked(p.layer, c), sol, (p.pos as Vector3).snapped(Vector3.ONE * 0.1), crowd._cell(ly, p.pos), crowd._walk_at(ly, crowd._cell(ly, p.pos)), p.role, p.flee_from != Vector3.ZERO, p.get("dest"), keys, pstr])
				break
