extends RefCounted
## g710 (`--no-g710` = off, and off with `--no-g652`; PC only): market people keep out of the stalls that are set back up.
## When an area is freed, systems/liberation.gd puts a stall where each wreck lay (no collision, like the wreck). The crowd's
## walk grid was made long before from colliders and what stood there then, so it had open floor under those counters: their
## keepers (always moles, at home within 2.5 m of the stall) and passers-by stopped in and right beside them, hands in the fruit.
## Here each such stall goes into the grid: cells a body does not fit in are closed, and cells from which hands would reach the
## counter are only walked through, never stopped in (the grid's own "edge" cells). A stall that would cut a lane closes nothing.
## Only cells are written, nothing is rebuilt; clip231's and crowd488's grids put in later are looked at again (check()).
const U371 := preload("res://scripts/level/use371/use371.gd")
static var ON: bool = preload("res://scripts/level/g652/g652.gd").ON and not OS.get_cmdline_user_args().has("--no-g710")
const BODY := 0.42              # m from the counter to a cell's middle: nearer than this there is no room for a body
const HANDS := 1.0              # m: people stop up to 0.45 m short of a cell's middle, and hands reach 0.55 m
static var _new: Array = []     # [stall, its counter's box in its own space], not in the grid yet
static var _in: Array = []      # per stall: {layer, shut: cells, edge: cells, grid: instance id of the path grid they are in}

## liberation.gd: this stall has just been put up (at its full size)
static func opened(n: Node3D) -> void:
	if not ON: return
	var inv := n.global_transform.affine_inverse(); var s := n.scale.y
	var box := AABB(); var any := false
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var x := inv * m.global_transform
		for v: Vector3 in m.mesh.get_faces():
			var p := x * v
			if p.y * s < 0.3 or p.y * s > 1.25: continue             # the counter and what lies on it, not the awning
			if any: box = box.expand(p)
			else: box = AABB(p, Vector3.ZERO); any = true
	if any: _new.append([n.global_transform, box])

## before anyone is sent to the stalls
static func settle(c: Node) -> void:
	for e in _new:
		var t0 := Time.get_ticks_usec()
		_shut(c, e[0], e[1])
		if OS.get_cmdline_user_args().has("--g652-log"): print("[g710] stall at %s: %.1f ms, %s" % [(e[0] as Transform3D).origin.snapped(Vector3.ONE * 0.1), (Time.get_ticks_usec() - t0) / 1000.0, "%d cells shut, %d for walking only" % [_in[-1].shut.size(), _in[-1].edge.size()] if not _in.is_empty() else "no floor"])
	_new.clear()

static func _shut(c: Node, xf: Transform3D, box: AABB) -> void:
	var li := -1
	for i in c.layers.size():
		var l: Dictionary = c.layers[i]
		if absf(float(l.y) - xf.origin.y) < 1.0 and (l.rect as Rect2).has_point(Vector2(xf.origin.x, xf.origin.z)) and (li < 0 or absf(float(l.y) - xf.origin.y) < absf(float(c.layers[li].y) - xf.origin.y)): li = i
	if li < 0 or not c.layers[li].astar is AStarGrid2D: return
	var ly: Dictionary = c.layers[li]; var w: int = ly.w
	var inv := xf.affine_inverse(); var sc := xf.basis.get_scale()
	var mid: Vector2i = c._cell(ly, xf * box.get_center())
	var shut := PackedInt32Array(); var edge := PackedInt32Array(); var rim: Array[Vector2i] = []
	for dz in range(-5, 6):
		for dx in range(-5, 6):
			var cl := mid + Vector2i(dx, dz)
			if c._walk_at(ly, cl) == 0: continue
			var p: Vector3 = inv * (c._world(ly, cl) as Vector3)
			var off := Vector2(maxf(maxf(box.position.x - p.x, p.x - box.end.x), 0.0) * sc.x, maxf(maxf(box.position.z - p.z, p.z - box.end.z), 0.0) * sc.z).length()
			if off < BODY: shut.append(cl.y * w + cl.x)
			elif off < HANDS: edge.append(cl.y * w + cl.x); rim.append(cl)
	var g: AStarGrid2D = ly.astar
	var were := rim.map(func(x): return not g.get_id_path(rim[0], x).is_empty())
	for i in shut: g.set_point_solid(Vector2i(i % w, i / w), true)
	for k in rim.size():
		if were[k] and g.get_id_path(rim[0], rim[k]).is_empty():       # the way round is closed: leave the floor as it was
			for i in shut: g.set_point_solid(Vector2i(i % w, i / w), false)
			edge.append_array(shut); shut.clear()
			break
	var r := {layer = li, shut = shut, edge = edge, grid = 0}
	_in.append(r)
	_put(ly, r)
	if U371.ON and U371.inst != null:
		for s in U371.inst.spots:
			if int(s.layer) == li and shut.has((s.cell as Vector2i).y * w + (s.cell as Vector2i).x): s.rest_until = 1e12
	for p in c.people:                                                # whoever stands there goes elsewhere now
		if int(p.layer) != li or p.state != "react" or p.has("sl"): continue
		var cl: Vector2i = c._cell(ly, p.pos)
		if shut.has(cl.y * w + cl.x): p.t = 0.0

static func _put(ly: Dictionary, r: Dictionary) -> void:
	var g: AStarGrid2D = ly.astar; var w: int = ly.w
	for i in r.shut: ly.walk[i] = 0; g.set_point_solid(Vector2i(i % w, i / w), true)
	for i in r.edge:
		if ly.walk[i] == 1: ly.walk[i] = 2; g.set_point_weight_scale(Vector2i(i % w, i / w), 4.0)
	r.grid = g.get_instance_id()

## g652.gd, twice a second: a path grid put in since then (clip231, crowd488) gets the stalls too
static func check(c: Node) -> void:
	for r in _in:
		var g = c.layers[r.layer].astar
		if g is AStarGrid2D and g.get_instance_id() != r.grid: _put(c.layers[r.layer], r)

static func reset() -> void:
	_new.clear(); _in.clear()
