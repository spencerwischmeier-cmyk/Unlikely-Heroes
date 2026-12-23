extends RefCounted
## f999: room for the camera where Vesk wakes up after a knockout or a fall (`--no-f999` = off; `--fix343-spot-log` prints
## each change). fix343 picks the spot by the bots alone, and could stand him with a mast leg, a stall or a wall right behind
## his back: after half of the real knockouts in the Relay Pylon fight the camera sat at 2.3 to 2.6 m instead of 4 to 6, in the
## Market Terrace fight now and then, and some checkpoints are tight themselves (0.6 to 2.4 m for some ways he may face).
## When the spot has less than TIGHT m
## behind him, the best of the same ring spots (same floor, same walk and edge checks) with GOOD m is taken instead.
## NO SAFER, NO HARDER: its nearest bot is at most EVEN m farther and at most LESS m nearer than at the spot it replaces, never
## under the checkpoint's own distance less 0.5 m, and it is within the same 4.5 m of the checkpoint. If there is none, the
## spot stays. With no fight on (a fall between two fights) the same goes for the checkpoint itself, to the nearest spot with room.
## Costs up to 8 ms as he is put back, plus 27 ms the first time (the sign boards), under the black.
const TIGHT := 3.3
const GOOD := 3.9
const LONG := 4.3        # the rig's normal boom
const LONG_FIGHT := 5.8
const SIDE := 0.5
const EVEN := 0.25
const LESS := 2.0

static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-f999") else 1
	return _on == 1

## the way the camera will look from p: as it does now, turned by resp201 and then cpfeel404, which both run right after this
static func view(p: Vector3) -> float:
	var y: float = Game.cam.yaw
	var R := preload("res://scripts/level/resp201/resp201.gd")
	var f := R.fight_yaw(p) if R.on() else NAN
	if not is_nan(f) and absf(rad_to_deg(angle_difference(y, f))) > R.TURN: y = f
	var C := preload("res://scripts/level/cpfeel404/cpfeel404.gd")
	return C.look(Game.player, p, y) if C.ON else y

## a fall or a knockout with no fight on goes back to one of the level's checkpoints (jobs and set pieces put him back on their own spots)
static func at_cp(p: Vector3) -> bool:
	for c in Game.level.checkpoints:
		if (c.pos as Vector3).distance_squared_to(p) < 0.01: return true
	return false

## the camera's pivot over floor point p, and the way back from it to the lens
static func _line(p: Vector3) -> Array:
	var yaw := view(p)
	var right := Vector3(-cos(yaw), 0, sin(yaw))
	return [p + Vector3(0, 1.55, 0) - right * float(Game.cam.shoulder), Vector3(-sin(yaw), 0.08, -cos(yaw)).normalized()]

## nothing at all between the lens and his chest or head, not even a thin leg or a rail (the rig looks past those and fades them)
static func clear(ss: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var ln := _line(p)
	for hy in [1.0, 1.6]:
		if ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, hy, 0), ln[0] + ln[1] * LONG, 1, Game.cam._ex_b)): return false
	return true

## no sign board between him and the lens, out to the longest boom of a fight
static func no_board(p: Vector3) -> bool:
	var ln := _line(p)
	for hy in [1.0, 1.6]:
		for b in _boards():
			if b.intersects_segment(p + Vector3(0, hy, 0), ln[0] + ln[1] * LONG_FIGHT): return false
	return true

## every sign board's box, with 0.4 m round it: a board has no solid body, at most its posts. Looked up once a level.
static var _bx: Array[AABB] = []
static var _bx_l := 0
static func _boards() -> Array[AABB]:
	if _bx_l == Game.level.get_instance_id(): return _bx
	_bx_l = Game.level.get_instance_id(); _bx = []
	for n in Game.level.find_children("SignBoard", "", true, false):
		var box := AABB()
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = m.global_transform * m.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		if box.size != Vector3.ZERO: _bx.append(box.grow(0.4))
	return _bx

## metres free behind him at floor point p (`side`: the pivot this far to one side, where a fight's framing may push it): the rig's own probe and sight lines, small scenery left out as cam92 does
static func room(ss: PhysicsDirectSpaceState3D, p: Vector3, side := 0.0) -> float:
	var cam = Game.cam
	var ln := _line(p)
	var back: Vector3 = ln[1]
	var from: Vector3 = ln[0] + Vector3(back.z, 0, -back.x) * side
	var ex: Array[RID] = []
	ex.append_array(cam._ex_b)
	var free := _cast(ss, cam, cam._probe, from, back, ex, false)
	var wide := _cast(ss, cam, cam._soft, from, back, ex.duplicate(), true) + 0.1       # the rig's wide probe eases the lens in too
	free = minf(free, maxf(wide, minf(1.5, free)))
	# small scenery (left out above) still keeps the lens at 2.4 m when it's right behind him
	free = minf(free, maxf(_cast(ss, cam, cam._probe, from, back, cam._ex_b, false, false), minf(2.4, free)))
	# the rig's two sight lines (chest, head): a wall between the lens and him brings it in front, no closer than 2 m if one is clear
	var hit := [-1.0, -1.0]; var tot := [0.0, 0.0]
	for i in 2:
		var eye := p + Vector3(0, 1.0 if i == 0 else 1.6, 0)
		var at := from + back * free
		var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, 1, ex))
		tot[i] = eye.distance_to(at)
		if h: hit[i] = eye.distance_to(h.position)
	var far := 0 if hit[0] >= hit[1] else 1
	if hit[far] >= 0.0:
		var least := 2.0 if minf(hit[0], hit[1]) < 0.0 else clampf(hit[far] - 0.2, 0.7, 2.0)
		free = minf(free, maxf(free * hit[far] / maxf(tot[far], 0.01) - 0.35, minf(least, free)))
	return free

## room(), and where that is `need` or more also with the pivot SIDE m to the left and right: the least of the three
static func wide(ss: PhysicsDirectSpaceState3D, p: Vector3, need: float) -> float:
	var r := room(ss, p)
	return r if r < need else minf(r, minf(room(ss, p, SIDE), room(ss, p, -SIDE)))

## one of the rig's two probes from the pivot straight back; what cam92 leaves out goes into `ex` (the wide probe also passes low kerbs)
static func _cast(ss: PhysicsDirectSpaceState3D, cam: Node, shape: Shape3D, from: Vector3, back: Vector3, ex: Array[RID], wide: bool, pass_props := true) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape; q.collision_mask = 1
	var free := LONG
	for i in 12:
		q.exclude = ex
		q.transform = Transform3D(Basis(), from); q.motion = back * LONG
		var r := ss.cast_motion(q)
		if r.is_empty() or r[0] >= 1.0: return LONG
		free = LONG * r[0]
		if wide and cam._c92 != null: free = cam._c92.relax(cam, q, LONG, free)
		if not pass_props: return free
		q.transform = Transform3D(Basis(), from + back * minf(LONG * r[1] + 0.02, LONG)); q.motion = Vector3.ZERO
		var passed := false
		for h in ss.intersect_shape(q, 8):
			if _prop(cam, h.rid, h.collider) or (wide and cam._c92 != null and cam._c92._lows.has(h.rid)): ex.append(h.rid); passed = true
		if not passed: break
	return free

static func _prop(cam: Node, rid: RID, node: Object) -> bool:
	if cam._c92 == null: return false
	cam._c92._budget = 6
	return cam._c92.is_prop(rid, node)

## spots: [floor point, rate(), score] of every ring spot that passed; best: the one fix343 would use (or the checkpoint).
## Returns the spot to use.
static func pick(ss: PhysicsDirectSpaceState3D, spots: Array, best: Vector3, best_r: Vector2, cur: Vector2) -> Vector3:
	var r0 := wide(ss, best, TIGHT)
	if not no_board(best): r0 = 0.0       # (a sign board has no solid body: the lens stops behind it)
	if r0 >= TIGHT: return best
	var ok := spots.filter(func(s): return s[1].x <= best_r.x + EVEN and s[1].x >= maxf(best_r.x - LESS, cur.x - 0.5) and s[1].y >= best_r.y)
	ok.sort_custom(func(a, b): return a[2] > b[2])
	var alt: Array = []; var alt_r := r0 + 0.9       # no spot with GOOD m and a clear view of him: the roomiest, if it gives him a metre more
	for s in ok:
		var r := wide(ss, s[0], GOOD)
		if not no_board(s[0]): continue
		if r < GOOD or not clear(ss, s[0]):
			if r >= alt_r + 0.1: alt = s; alt_r = r
			continue
		alt = s; alt_r = r
		break
	if not alt.is_empty():
		if OS.get_cmdline_user_args().has("--fix343-spot-log"):
			print("[f999] %s has %.1f m behind him, nearest bot %.1f -> %s has %.1f m, nearest bot %.1f, facing %.0f" % [best.snapped(Vector3(0.1, 0.1, 0.1)), r0, best_r.x, (alt[0] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), alt_r, alt[1].x, rad_to_deg(view(alt[0]))])
		return alt[0]
	if OS.get_cmdline_user_args().has("--fix343-spot-log"): print("[f999] %s has %.1f m behind him, none of %d spots is better" % [best.snapped(Vector3(0.1, 0.1, 0.1)), r0, ok.size()])
	return best
