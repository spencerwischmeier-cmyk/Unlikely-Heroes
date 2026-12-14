extends RefCounted
## marker369: world markers and pings sit right and never jitter (`--no-marker369` restores the old behaviour).
## Measured with marker369_probe.gd (`--marker369-probe`, see /mnt/project-files/manager/marker369/report.md). Existing markers only:
##  OBJECTIVE  hud.gd's objective marker read the camera in the HUD's _process, before pc127/jitter263 posed it for the frame,
##             and glided after its target at 14/s: on a brisk mouse pan it sat 70-90 px off the goal (60-240 fps). It is now
##             placed when it is drawn, on the frame's camera, and glued to the target while on screen (0 px); the glide is
##             kept for the screen-edge pin and for 0.25 s when it moves between the edge and the target. (PC: TRACK)
##  ON THE BOT Dodger Ping's corner brackets, the HUD's off-screen threat arrows and the Seeker Hive lock brackets read the
##             bot's last-tick position; between 120 Hz ticks the body is drawn elsewhere (2-4 px off, shaking 1-2 px a
##             frame). They use at() now (0 px). The lock brackets also skip a bot far off the side (huge coordinates).
##  STEPPING   3D markers animated per drawn frame while physics-interpolated (wayfinding beacons' bob/spin/pulse, the Ping's
##             radar rings and trail dots, the washers' and pages' spin and bob) moved in 120 Hz steps a frame late on a
##             faster screen and a re-laid trail dot slid across from its old spot: per_frame() takes them out. (PC: TRACK)
##  BEACONS    three goal spots fell inside something (the plaza centre's fountain block, the mast column, a Container Row
##             stack): beacon_spot() stands the beacon on the nearest open floor at the same height (1.5-3.5 m away).
##  TRAIL      the Ping trail's straight-line fallback (no route: phone, or none found) left dots inside walls and in mid-air
##             over gaps; those dots are left out.
##  PINS       a find pin mostly on top of a nearer one is drawn tucked (smaller, fainter, no ring or distance) under it.
const Device := preload("res://scripts/device.gd")
static var _args := OS.get_cmdline_user_args()
static var ON: bool = not _args.has("--no-marker369")
## the per-frame tracking parts follow jitter263's PC camera (drawn per frame, out of interpolation)
static var TRACK: bool = ON and Device.tier() == "pc"

## Where a world point that rides on `n` (a bot's head, Vesk) is DRAWN this frame: the node's tick-time point moved by its
## physics-interpolation offset. Between 120 Hz ticks at 144-240 Hz the drawn body sits between two ticks while
## global_position holds the last tick, so a 2D marker read off global_position steps against the body it frames.
static func at(n, p: Vector3) -> Vector3:
	if not TRACK or n == null or not (n is Node3D) or not is_instance_valid(n) or not n.is_inside_tree(): return p
	if not (n as Node3D).is_physics_interpolated_and_enabled(): return p
	return p + ((n as Node3D).get_global_transform_interpolated().origin - (n as Node3D).global_position)

## A 3D marker that its script animates every drawn frame (_process / an idle tween: bob, spin, pulse, pop-in) is taken
## out of physics interpolation, so it is drawn where it is put this frame. Left interpolated, the engine drew it at its
## last-tick pose: it moved in 120 Hz steps on a 144-240 Hz screen, a frame late, and a re-placed one (a new Ping trail)
## slid across from its old spot for a tick. Children inherit the mode.
static func per_frame(n: Node) -> void:
	if TRACK and n: n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## a ball of radius `r` at `p` overlaps solid level geometry (collision layer 1)
static func solid(space: PhysicsDirectSpaceState3D, p: Vector3, r: float, ex: Array = []) -> bool:
	var sh := SphereShape3D.new(); sh.radius = r
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis(), p); q.collision_mask = 1; q.exclude = ex
	return not space.intersect_shape(q, 1).is_empty()

## Where a wayfinding beacon for goal point `g` (ground level) stands. Most goals are open floor and keep their spot. A few
## zone centres fall inside something (the plaza centre's fountain block, a stacked container on Container Row, the mast's
## own column): the ring was under the raised floor, the gem inside the prop and the shaft came up through its top. Those
## move to the nearest open floor at the same height within 6 m. Switches keep theirs (the beacon stands on the switch).
static var _spots := {}
static func beacon_spot(g: Vector3, keep: bool) -> Vector3:
	if not ON or keep or Game.level == null: return g
	var key := Vector3i(roundi(g.x * 10.0), roundi(g.y * 10.0), roundi(g.z * 10.0))
	if _spots.has(key): return _spots[key]
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var ex: Array = [Game.player.get_rid()] if Game.player else []
	var best := g
	if _blocked(space, g, ex):
		var found := false
		for rad in [1.5, 2.5, 3.5, 4.5, 6.0]:
			for k in 16:
				var a := TAU * k / 16.0
				var c: Vector3 = g + Vector3(cos(a), 0, sin(a)) * float(rad)
				var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, g.y + 1.2, c.z), Vector3(c.x, g.y - 1.0, c.z), 1); q.exclude = ex
				var h := space.intersect_ray(q)
				if h.is_empty(): continue
				var fy: float = (h.position as Vector3).y
				if absf(fy - g.y) > 0.6: continue
				c.y = fy
				if _blocked(space, c, ex): continue
				best = c; found = true; break
			if found: break
	_spots[key] = best
	if best != g and OS.get_cmdline_user_args().has("--marker369-log"): print("[marker369] beacon ", g, " -> ", best)
	return best

## the beacon's foot is inside something, the floor over it is higher than the goal, or the gem would sit in a prop
static func _blocked(space: PhysicsDirectSpaceState3D, p: Vector3, ex: Array) -> bool:
	for y in [0.3, 1.0, 2.0]:
		var pq := PhysicsPointQueryParameters3D.new(); pq.position = p + Vector3(0, y, 0); pq.collision_mask = 1; pq.exclude = ex
		if not space.intersect_point(pq, 1).is_empty(): return true
	if solid(space, p + Vector3(0, 4.0, 0), 0.6, ex): return true
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 0.5, 0), 1); q.exclude = ex
	var h := space.intersect_ray(q)
	return not h.is_empty() and (h.position as Vector3).y > p.y + 0.3
