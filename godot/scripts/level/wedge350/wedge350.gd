extends Node
## wedge350 (2026-12-13): Vesk can never get wedged anywhere. Collision only, on Vesk's own layer (snag320's filler layer
## 24, which only he collides with): nothing visible changes, bots, crowds, shots and the camera are untouched.
## Found with wedge350_probe.gd (scan of every floor for corners / slots / low gaps / death perches, a jumping, dashing,
## sliding monkey hammering each, an escape test of 8 directions x 3 s). Five traps held him (no way out with normal input):
##   terrace stall   the 0.46 m strip on the stall's plinth between its back and the edge fence, under the awning's overhang
##                   (2.7 m): no room to jump, the fence and plinth lip pin him. Filled from the plinth to the awning.
##   gardens tree    the corner of the Roof Gardens approach deck: the 0.5 m strips between the tree trunk's collider and
##                   the two corner rails (rails66 + the rails31 guard over them). Filled to the trunk's top.
##   plaza stall     the 0.65 m V between the counter and the back wall, under the roof slats: he hangs on the counter edge.
##   mast deck       the 0.68 m strip between a crate and the edge rail (he hangs on the rail's lower edge).
##   mast lower walk the corner between a turned crate and the two rails (a box in the crate's own frame).
## The first two were only found by dropping him in; the last three a walker reached from open floor (1 in ~100 tries).
## Each filler is placed only where the level still matches (a ray finds the plinth / deck floor at the expected height and
## the gap is still there), so a layout change can't leave a stray wall. `--no-wedge350` leaves them out.
const LAYER := 1 << 23     # snag320's slot-filler layer (Vesk-only)

static var _args := OS.get_cmdline_user_args()
static func on() -> bool: return not _args.has("--no-wedge350")

## [centre, size, floor check point, floor height, (yaw)]
const FILLS := [
	[Vector3(-94.475, 1.75, 53.6475), Vector3(4.77, 1.89, 0.455), Vector3(-94.475, 1.5, 53.65), 0.807],   # terrace stall back
	[Vector3(-82.2475, 5.7, -25.4475), Vector3(2.895, 3.4, 0.495), Vector3(-82.0, 4.6, -25.45), 4.0],      # gardens tree, south strip
	[Vector3(-83.4475, 5.7, -24.2475), Vector3(0.495, 3.4, 2.895), Vector3(-83.45, 4.6, -24.0), 4.0],      # gardens tree, west strip
	[Vector3(10.0, 1.25, 16.425), Vector3(3.0, 2.5, 1.55), Vector3(10.0, 1.6, 16.0), 0.0],               # plaza stall: counter-to-back-wall V + under the slats
	[Vector3(45.55, 13.8, -70.5375), Vector3(1.3, 1.6, 0.675), Vector3(45.55, 14.45, -70.54), 13.0],      # mast deck: crate vs edge rail strip
	[Vector3(30.889, 3.55, -53.803), Vector3(1.6, 1.1, 0.5), Vector3(30.6, 3.9, -53.55), 3.0, 0.3],       # mast lower walk: turned crate vs rail corner
]
var _f := 0
var placed := 0
var _built := false

func _batched() -> bool:
	var bt = Game.main.get_node_or_null("ZzzBatcher") if Game.main != null else null
	return bt == null or not ("done" in bt) or bool(bt.done)

func _physics_process(_dt: float) -> void:
	_f += 1
	if not _built and _f >= 10 and (_f >= 900 or _batched()): _built = true; _build()   # the stall plinth is built late
	if _f >= 10 and Game.player != null and is_instance_valid(Game.player):
		Game.player.collision_mask |= LAYER     # (a respawn may rebuild him; snag320 does the same)
	if _built and _f > 600: set_physics_process(false)

func _build() -> void:
	var space := get_viewport().get_world_3d().direct_space_state
	for f in FILLS:
		var c: Vector3 = f[0]; var sz: Vector3 = f[1]; var chk: Vector3 = f[2]; var fy: float = f[3]
		var q := PhysicsRayQueryParameters3D.create(chk, chk - Vector3(0, 2.0, 0)); q.collision_mask = 1
		var h := space.intersect_ray(q)
		if h.is_empty() or absf((h.position as Vector3).y - fy) > 0.1:      # the level changed here: leave it
			if " --wedge350" in " " + " ".join(_args): print("[wedge350] skipped %s: floor %s" % [c, h.get("position")])
			continue
		var pq := PhysicsPointQueryParameters3D.new(); pq.position = chk; pq.collision_mask = 1
		if not space.intersect_point(pq, 1).is_empty():                    # the gap is gone already
			if " --wedge350" in " " + " ".join(_args): print("[wedge350] skipped %s: no gap" % c)
			continue
		var sb := StaticBody3D.new(); sb.name = "Wedge350Fill"
		sb.collision_layer = LAYER; sb.collision_mask = 0
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz; cs.shape = bx
		sb.add_child(cs)
		add_child(sb)
		sb.global_position = c
		if f.size() > 4: sb.rotation.y = f[4]
		placed += 1
	if " --wedge350" in " " + " ".join(_args): print("[wedge350] placed %d of %d fillers" % [placed, FILLS.size()])
