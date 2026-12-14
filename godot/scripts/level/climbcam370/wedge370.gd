extends Node
## climbcam370 (wedge part): traps the re-aimed wedge350 walker found (its "aimed" phase used to point away from the target,
## so walk-in coverage was weak). Same kind of filler as wedge350: a box on snag320's Vesk-only layer 24, nothing visible,
## placed only where a floor-check ray still finds the floor at the expected height and the gap is still open.
## Plaza market stalls (plaza.gd stall()): wedge350 filled the counter-to-back-wall V of PROP-POPS; SKY-FRUIT and HATS FOR
## HEADS are the same stall (0.65 m V between counter and back wall, under the roof slats, he hangs on the counter edge).
## `--no-climbcam370` leaves them out (with the rest of climbcam370).
const LAYER := 1 << 23
const C370 := preload("res://scripts/level/climbcam370/climbcam370.gd")
## [centre, size, floor check point, floor height, (yaw)]
const FILLS := [
	[Vector3(4.5, 1.25, 16.425), Vector3(3.0, 2.5, 1.55), Vector3(4.5, 1.6, 16.0), 0.0],          # SKY-FRUIT stall V (twin of wedge350's PROP-POPS)
	[Vector3(15.5, 1.25, 34.975), Vector3(3.0, 2.5, 1.55), Vector3(15.5, 1.6, 35.4), 0.0],        # HATS FOR HEADS stall V (turned PI)
]
var _f := 0
var placed := 0
var _built := false
static var _args := OS.get_cmdline_user_args()

func _physics_process(_dt: float) -> void:
	_f += 1
	if not _built and _f >= 12: _built = true; _build()
	if _f >= 12 and Game.player != null and is_instance_valid(Game.player):
		Game.player.collision_mask |= LAYER
	if _built and _f > 600: set_physics_process(false)

func _build() -> void:
	var space := get_viewport().get_world_3d().direct_space_state
	for f in FILLS:
		var c: Vector3 = f[0]; var sz: Vector3 = f[1]; var chk: Vector3 = f[2]; var fy: float = f[3]
		var q := PhysicsRayQueryParameters3D.create(chk, chk - Vector3(0, 2.0, 0)); q.collision_mask = 1
		var h := space.intersect_ray(q)
		var pq := PhysicsPointQueryParameters3D.new(); pq.position = chk; pq.collision_mask = 1
		if h.is_empty() or absf((h.position as Vector3).y - fy) > 0.1 or not space.intersect_point(pq, 1).is_empty():
			if "--wedge370-log" in _args: print("[wedge370] skipped %s" % c)
			continue
		var sb := StaticBody3D.new(); sb.name = "Wedge370Fill"
		sb.collision_layer = LAYER; sb.collision_mask = 0
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz; cs.shape = bx
		sb.add_child(cs); add_child(sb)
		sb.global_position = c
		if f.size() > 4: sb.rotation.y = f[4]
		placed += 1
	if "--wedge370-log" in _args: print("[wedge370] placed %d of %d fillers" % [placed, FILLS.size()])
