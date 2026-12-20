extends Node
## small490: the plaza notice corner (health487 issue 7). The Freight Gangway notice board (story30's S30Notice at
## (20.6, 0, 35.4)) stands 0.65 m short of the wall behind it (@297, its face at z 36.75), and east of it the wall
## @303 runs north 0.62 m off the plaza's edge rail: two slots under Vesk's width (0.76 m) that held a run in 4 of 27
## (snag320's spot probe at (19.45, 38.35)). snag320's slot pass doesn't see them (the board's end is only 0.3 m wide,
## and the rail is no small box). Each gets a flat filler on snag320's filler layer (only Vesk's body collides with
## it: cameras, crowd, bots and every mask-1 ray never meet it), so he slides along one face instead of wedging.
## The board, its posts and every sign stay where they are. Found by rays at load, so a moved prop leaves no stray
## filler. `--small490-log` prints what it put.
const S := preload("res://scripts/level/snag320/snag320.gd")
const BOARD_AT := Vector3(20.6, 0.0, 35.4)
const RAIL_SLOT := Vector3(21.55, 0.5, 37.6)    # inside the slot between @303 and the rail
const WIDTH := 0.9                              # a gap under this is filled (Vesk is 0.76 m)
var _f := 0
var _log := OS.get_cmdline_user_args().has("--small490-log")

func _physics_process(_dt: float) -> void:
	_f += 1
	if _f < 10: return
	set_physics_process(false)
	if S.off: return
	var space := get_viewport().world_3d.direct_space_state
	var board: Node3D = null
	for n in get_parent().get_children():
		if String(n.name).begins_with("S30Notice") and n is Node3D and ((n as Node3D).global_position - BOARD_AT).length() < 1.0: board = n
	var made := 0
	if board != null:
		var xf := board.global_transform
		var ax := xf.basis.x.normalized()
		for sgn in [1.0, -1.0]:
			var end := xf * Vector3(0.7 * sgn, 0.5, -0.05)
			var d: Vector3 = ax * sgn
			var hit := _ray(space, end + d * 0.01, end + d * WIDTH, [board.get_rid()])
			if hit.is_empty(): continue
			var gap := ((hit.position as Vector3) - end).dot(d)
			if gap < 0.05 or gap >= WIDTH: continue
			var c := end + d * (gap * 0.5); c.y = xf.origin.y + 1.1
			_filler(Transform3D(xf.basis.orthonormalized(), c), Vector3(gap + 0.02, 2.2, 0.3)); made += 1
			if _log: print("[small490] notice end filler %.2f m at %s against %s" % [gap, c, (hit.collider as Node).get_path()])
	# the slot along the rail: find its two faces, then how far it runs north and south
	var w := _gap(space, RAIL_SLOT)
	if w.x > 0.0:
		var z0 := RAIL_SLOT.z; var z1 := RAIL_SLOT.z
		while z1 - RAIL_SLOT.z < 12.0 and _gap(space, Vector3(RAIL_SLOT.x, RAIL_SLOT.y, z1 + 0.25)).x > 0.0: z1 += 0.25
		while RAIL_SLOT.z - z0 < 4.0 and _gap(space, Vector3(RAIL_SLOT.x, RAIL_SLOT.y, z0 - 0.25)).x > 0.0: z0 -= 0.25
		var c := Vector3((w.x + w.y) * 0.5, 1.5, (z0 + z1) * 0.5)
		_filler(Transform3D(Basis(), c), Vector3(w.y - w.x + 0.02, 3.0, z1 - z0 + 0.25)); made += 1
		if _log: print("[small490] rail slot filler x %.2f..%.2f z %.2f..%.2f" % [w.x, w.y, z0 - 0.125, z1 + 0.125])
	if _log: print("[small490] notice corner: %d fillers (board %s)" % [made, board != null])

## the faces either side of p along x: Vector2(west face x, east face x), or (-1, -1) if not a slot under WIDTH
func _gap(space: PhysicsDirectSpaceState3D, p: Vector3) -> Vector2:
	var a := _ray(space, p, p - Vector3(WIDTH, 0, 0), [])
	var b := _ray(space, p, p + Vector3(WIDTH, 0, 0), [])
	if a.is_empty() or b.is_empty(): return Vector2(-1, -1)
	var xa: float = (a.position as Vector3).x; var xb: float = (b.position as Vector3).x
	if xb - xa >= WIDTH or xb - xa < 0.05: return Vector2(-1, -1)
	return Vector2(xa, xb)

func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, ex: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var ex2: Array[RID] = []
	for r in ex: ex2.append(r)
	if Game.player: ex2.append(Game.player.get_rid())
	q.exclude = ex2
	return space.intersect_ray(q)

func _filler(xf: Transform3D, size: Vector3) -> void:
	var b := StaticBody3D.new(); b.name = "Small490Fill"
	b.collision_layer = S.SLOT_LAYER; b.collision_mask = 0
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
	b.add_child(cs)
	get_parent().add_child(b)
	b.global_transform = xf
