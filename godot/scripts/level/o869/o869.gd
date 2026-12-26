extends RefCounted
## o869 (2026-12-23): the frames while the picture comes back after Continue and New Game. PC only, `--no-o869` turns it off.
## Same walk grid, same people at the same spots, less on the main thread:
##  - SCAN    the crowd's grid asks the physics for the floor under each of ~120,000 cells. The questions stay; what was round
##            them (a dictionary look-up for every number, the belt check asked again for the same floor) is gone.
##  - FINISH  the edge marks and path grids made from those answers are pure sums: worker threads make them, one per layer.
## `--o869-check` does both the old way as well, compares every cell and prints the times.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o869") and preload("res://scripts/device.gd").tier() == "pc" and not OS.has_feature("web")
static var CHECK: bool = OS.get_cmdline_user_args().has("--o869-check")
const Belt := preload("res://scripts/level/belt295/belt295.gd")

static var _us := [0, 0, 0, 0]      # check: scan new, scan old, cells, cells that differ

## crowd._scan for one layer: up to `budget` cells from ly.scan on; returns what is left of the budget
static func scan(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, ly: Dictionary, budget: int, cell: float) -> int:
	var w: int = ly.w
	var from: int = ly.scan
	var to := mini(from + budget, w * int(ly.h))
	var y: float = ly.y
	var x0: float = ly.rect.position.x; var z0: float = ly.rect.position.y
	var walk: PackedByteArray = ly.walk; var hgt: PackedFloat32Array = ly.hgt
	ly.walk = null; ly.hgt = null      # (the only holders now: writing copies nothing)
	var t0 := Time.get_ticks_usec()
	var up := y + 2.2; var down := y - 0.8
	var last := 0; var last_ok := true      # the belt check's answer for the body met last
	for i in range(from, to):
		var x := x0 + (i % w + 0.5) * cell
		var z := z0 + (i / w + 0.5) * cell
		ray.from = Vector3(x, up, z); ray.to = Vector3(x, down, z)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.85:
			var hy: float = (hit.position as Vector3).y
			if absf(hy - y) < 0.45:
				var id: int = hit.collider_id
				if id != last: last = id; last_ok = Belt.walkable(hit)
				if last_ok:
					walk[i] = 1; hgt[i] = hy
					continue
		walk[i] = 0; hgt[i] = y
	ly.walk = walk; ly.hgt = hgt; ly.scan = to
	if CHECK: _check(space, ray, ly, from, to, cell, Time.get_ticks_usec() - t0)
	return budget - (to - from)

## the old loop's body
static func _check(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, ly: Dictionary, from: int, to: int, CELL: float, us: int) -> void:
	var t0 := Time.get_ticks_usec(); var bad := 0
	for i in range(from, to):
		var cx := i % int(ly.w); var cz := i / int(ly.w)
		var x: float = ly.rect.position.x + (cx + 0.5) * CELL
		var z: float = ly.rect.position.y + (cz + 0.5) * CELL
		ray.from = Vector3(x, ly.y + 2.2, z); ray.to = Vector3(x, ly.y - 0.8, z)
		var hit := space.intersect_ray(ray)
		var ok := false
		if hit and hit.normal.y > 0.85 and absf(hit.position.y - ly.y) < 0.45: ok = true
		if ok and not Belt.walkable(hit): ok = false
		var h32 := PackedFloat32Array([hit.position.y if ok else ly.y])
		if ly.walk[i] != (1 if ok else 0) or ly.hgt[i] != h32[0]: bad += 1
	_us[0] += us; _us[1] += Time.get_ticks_usec() - t0; _us[2] += to - from; _us[3] += bad

# ---------------------------------------------------------------- FINISH
static var _task := -1
static var _jobs: Array = []

## true once every layer has its path grid; starts the threads on the first call
static func finish(crowd: Node) -> bool:
	if _task == -1:
		_jobs = []
		for ly: Dictionary in crowd.layers:
			if ly.astar == null: _jobs.append({ w = ly.w, h = ly.h, walk = (ly.walk as PackedByteArray).duplicate(), astar = null, of = ly })
		if _jobs.is_empty(): return true
		var jobs := _jobs
		_task = WorkerThreadPool.add_group_task(preload("res://scripts/level/f1148/f1148.gd").first(&"o869", func(k: int): crowd._finish_layer(jobs[k])), jobs.size(), -1, true, "o869 walk grid")
		return false
	if not WorkerThreadPool.is_group_task_completed(_task): return false
	WorkerThreadPool.wait_for_group_task_completion(_task); _task = -1
	for j: Dictionary in _jobs:
		var ly: Dictionary = j.of
		if CHECK: _same(crowd, ly, j)
		ly.walk = j.walk; ly.astar = j.astar
		if j.has("patch"): ly.patch = j.patch
	_jobs = []
	if CHECK: print("[o869-check] %d cells: scan %.1f ms, the old way %.1f ms, %d differ" % [_us[2], _us[0] / 1000.0, _us[1] / 1000.0, _us[3]])
	return true

## crowd._exit_tree: its node must not go while a thread uses it
static func stop() -> void:
	if CHECK and _task != -1: print("[o869-check] closed with the threads still at work")
	if _task != -1: WorkerThreadPool.wait_for_group_task_completion(_task); _task = -1
	_jobs = []

static func _same(crowd: Node, ly: Dictionary, j: Dictionary) -> void:
	var o := { w = ly.w, h = ly.h, walk = (ly.walk as PackedByteArray).duplicate(), astar = null }
	var t0 := Time.get_ticks_usec(); crowd._finish_layer(o); var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var bad := 0
	if o.walk != j.walk or o.get("patch") != j.get("patch"): bad += 1
	var a: Array = o.astar if o.astar is Array else [o.astar]; var b: Array = j.astar if j.astar is Array else [j.astar]
	if a.size() != b.size(): bad += 1
	else:
		for k in a.size():
			if a[k] == null: if b[k] != null: bad += 1
			elif a[k].region != b[k].region: bad += 1
			else:
				var r: Rect2i = a[k].region
				for z in range(r.position.y, r.end.y):
					for x in range(r.position.x, r.end.x):
						var c := Vector2i(x, z)
						if a[k].is_point_solid(c) != b[k].is_point_solid(c) or a[k].get_point_weight_scale(c) != b[k].get_point_weight_scale(c): bad += 1
	print("[o869-check] layer %s: %d grids, %.1f ms the old way, %d differ" % [ly.name, a.size(), ms, bad])
