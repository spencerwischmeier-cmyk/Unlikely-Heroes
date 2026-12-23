extends Node
## dock180 forklifts (Depot 7): the two looping forklifts drove tail-first (the model's load sits at its -X end, the
## loops pointed +X) and one lane ran straight through the crashed, burning sky car. Now:
##  - they drive load-first (yaw offset flipped), the pallet of cargo rides ahead on the forks,
##  - each loop is re-planned round whatever is in the way: static colliders (swept-box queries) and the crashed sky car
##    models the panic scatter drops (they have no collider), with an A* detour on a 0.5 m grid and string-pulling. The
##    plan is redone whenever a new wreck appears; with nothing in the way the loop stays the old rectangle.
## f1064 (`--no-f1064` = off): the three little dock bots too. Two of them drove through crates and a counter on their way.
## `--no-dock180` leaves it out (built by dock180.gd).
static var F1064 := not OS.get_cmdline_user_args().has("--no-f1064")
const BIG := [Vector3(1.5, 1.5, 1.5), 1.0]         # what must be free round a forklift, and the height of its middle
const SMALL := [Vector3(1.2, 0.8, 1.2), 0.7]       # and round a dock bot
const Anim := preload("res://scripts/level/docks/anim.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const CELL := 0.5
const CAR_R := 3.0          # a wreck: the 4.2 m car, its rubble and flames
var A: Node
var L: Node3D
var recs: Array = []        # { r: looper record, base: Array[Vector3] world points of the original loop }
var _shape := BoxShape3D.new()
var _ex: Array[RID] = []
var _circles: Array = []    # [Vector2 centre, radius]
var _sig := ""
var _frame := 0

func _ready() -> void:
	for r in A.get("loopers"):
		var n: Node3D = r.node
		var bot: bool = F1064 and n.find_child("D_dock_bot", false, false) != null and n.get_children().any(func(c: Node) -> bool: return c is AnimatableBody3D)
		if n.find_child("D_forklift", false, false) == null and not bot: continue
		if not bot: r["yaw_off"] = PI / 2.0        # the model's forks and load are at -X: forward is -X
		var par := n.get_parent() as Node3D
		var base := []
		for p in (r.pts as PackedVector3Array): base.append(par.global_transform * p)
		recs.append({ r = r, base = base, room = SMALL if bot else BIG })
	set_physics_process(not recs.is_empty())

func _physics_process(_dt: float) -> void:
	_frame += 1
	if _busy: return
	if _frame < 4 or _frame % 30 != 0: return
	var circles := _wrecks()
	var sig := str(circles)
	if sig == _sig and _frame > 4: return
	_sig = sig; _circles = circles
	_ex.clear()
	for r in A.get("loopers"):
		for c in (r.node as Node).get_children():
			if c is CollisionObject3D: _ex.append((c as CollisionObject3D).get_rid())
	if Game.player is CollisionObject3D: _ex.append((Game.player as CollisionObject3D).get_rid())
	var t0 := Time.get_ticks_msec()
	_busy = true; _t0 = Time.get_ticks_usec()
	var detours := 0
	var per := []
	for rec in recs:
		var dn: int = await _plan(rec)
		if _gone: return
		detours += dn; per.append(dn)
	_busy = false
	print("[dock180] forklifts re-planned: %d wreck(s) %s, detour points per forklift %s, %d ms" % [circles.size(), str(circles), str(per), Time.get_ticks_msec() - t0])

## crashed sky cars dropped by the panic scatter / chaos pass (scene models, no collider)
const O1020 := preload("res://scripts/level/o1020/o1020.gd")
var _cars := {}       # a chaos group's id -> [how many children it had, the ids of the sky cars among them]
func _wrecks() -> Array:
	if not O1020.ON: return _wrecks_all()
	var out := []
	for ch: Node in (P193.chaos_groups(L) if P193.ON else L.find_children("Chaos_*", "Node3D", true, false)):
		var e: Array = _cars.get(ch.get_instance_id(), [-1, []])
		if e[0] != ch.get_child_count():
			e = [ch.get_child_count(), []]
			for c in ch.get_children(): if c is Node3D and (c as Node3D).scene_file_path.ends_with("skycar.glb"): e[1].append(c.get_instance_id())
			_cars[ch.get_instance_id()] = e
		for id: int in e[1]:
			var c := instance_from_id(id) as Node3D
			if c == null or not c.is_visible_in_tree(): continue
			out.append([snappedf(c.global_position.x, 0.1), snappedf(c.global_position.z, 0.1)])
	if O1020.CHECK: O1020.count("dock180", out == _wrecks_all())
	return out

func _wrecks_all() -> Array:
	var out := []
	for ch in (P193.chaos_groups(L) if P193.ON else L.find_children("Chaos_*", "Node3D", true, false)):
		for c in ch.get_children():
			if c is Node3D and (c as Node3D).scene_file_path.ends_with("skycar.glb") and (c as Node3D).is_visible_in_tree():
				var p := (c as Node3D).global_position
				out.append([snappedf(p.x, 0.1), snappedf(p.z, 0.1)])
	return out

## o952: the plan goes on in a later tick once a slice is used up; false = the level went meanwhile
const O952 := preload("res://scripts/level/o952/o952.gd")
var _busy := false
var _gone := false
var _t0 := 0
func _on() -> bool:
	if not O952.ON or Time.get_ticks_usec() - _t0 < O952.SLICE_US: return not _gone
	if _gone or not await O952.O870.frame(self, true): _gone = true; return false
	_t0 = Time.get_ticks_usec()
	return true

var _mid := 1.0
func _blocked(p: Vector2) -> bool:
	if _gone: return false      # (the level is going: run out quickly, nothing is kept)
	for c in _circles:
		if p.distance_to(Vector2(c[0], c[1])) < CAR_R + 0.8: return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape; q.transform = Transform3D(Basis(), Vector3(p.x, _mid, p.y)); q.exclude = _ex
	q.collide_with_areas = false
	return not (A as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _line_free(a: Vector2, b: Vector2) -> bool:
	var n := int(ceil(a.distance_to(b) / 0.3))
	for i in n + 1:
		if i % 8 == 7 and not await _on(): return true
		if _blocked(a.lerp(b, float(i) / maxf(n, 1))): return false
	return true

func _near_free(p: Vector2) -> Vector2:
	if not _blocked(p): return p
	for ring in range(1, 10):
		if not await _on(): return p
		for k in 16:
			var q := p + Vector2.from_angle(TAU * k / 16.0) * ring * 0.5
			if not _blocked(q): return q
	return p

## a path from a to b (without a), straight when the line is free, else around the obstacles
func _route(a: Vector2, b: Vector2) -> Array:
	if await _line_free(a, b): return [b]
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(6, 6)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(6, 6)
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, int(ceil((hi.x - lo.x) / CELL)), int(ceil((hi.y - lo.y) / CELL)))
	g.cell_size = Vector2(CELL, CELL); g.offset = lo
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for x in g.region.size.x:
		for y in g.region.size.y:
			if y % 8 == 0 and not await _on(): return [b]
			if _blocked(lo + Vector2(x + 0.5, y + 0.5) * CELL): g.set_point_solid(Vector2i(x, y))
	var ia := Vector2i(((a - lo) / CELL).floor()); var ib := Vector2i(((b - lo) / CELL).floor())
	g.set_point_solid(ia, false); g.set_point_solid(ib, false)
	var ids := g.get_id_path(ia, ib)
	if ids.is_empty(): return [b]
	var pts: Array = [a]
	for id in ids: pts.append(lo + (Vector2(id) + Vector2(0.5, 0.5)) * CELL)
	pts[pts.size() - 1] = b
	# string-pull: skip every point the next free line can reach
	var out := []
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not await _line_free(pts[i], pts[j]): j -= 1
		out.append(pts[j]); i = j
	return out

func _plan(rec: Dictionary) -> int:
	var r: Dictionary = rec.r
	_shape.size = rec.room[0]; _mid = rec.room[1]
	var n: Node3D = r.node
	var par := n.get_parent() as Node3D
	var base: Array = rec.base
	var corners := []
	for p in base: corners.append(await _near_free(Vector2(p.x, p.z)))
	var loop := []
	var detours := 0
	for i in corners.size():
		var a: Vector2 = corners[i]; var b: Vector2 = corners[(i + 1) % corners.size()]
		loop.append(a)
		var mid: Array = await _route(a, b)
		if _gone: return 0
		mid.pop_back()   # b is the next leg's start
		detours += mid.size(); loop.append_array(mid)
	var pts := PackedVector3Array()
	for p: Vector2 in loop: pts.append(par.global_transform.affine_inverse() * Vector3(p.x, (base[0] as Vector3).y, p.y))
	# keep the forklift where it is along the new loop
	var me := n.position
	var best := 1e9; var d_at := 0.0; var acc := 0.0
	for i in pts.size():
		var a := pts[i]; var b := pts[(i + 1) % pts.size()]
		var ab := b - a; var l := ab.length()
		var u := clampf((me - a).dot(ab) / maxf(l * l, 0.0001), 0.0, 1.0)
		var dist := me.distance_to(a + ab * u)
		if dist < best: best = dist; d_at = acc + u * l
		acc += l
	r["pts"] = pts; r["len"] = Anim.loop_len(pts); r["d"] = d_at
	return detours
