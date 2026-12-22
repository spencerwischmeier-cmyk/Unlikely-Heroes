extends RefCounted
## aim297: where a shot really goes against where the reticle points. `--no-aim297` turns it all off.
## The camera sits behind and beside Vesk, the blaster muzzle is a metre or so off to one side, so the two see
## different things. The shot already flies from the muzzle to the point the camera ray hits (parallax is solved
## by converging on it); what went wrong, found with aim297_probe.gd (`--aim297-probe`):
##  - the camera ray started a fixed 1 m from the lens, so a wall or rail between the lens and Vesk (behind the
##    muzzle) could become the aim point and the shot fired back at it or fell to the camera line;
##  - hugging a wall, at a corner or behind low cover the muzzle ray hit the wall / rail a hand in front of the
##    gun although the camera ray (higher, further back) showed a clear path: the bolt died on the cover;
## Now: if the camera ray's first hit is scenery behind the gun (between the lens and Vesk) the ray restarts level with the muzzle (that can never be the aim point), and when the
## muzzle -> aim point path is blocked before the point, the bolt leaves from the nearest clear point between the
## muzzle and the camera ray (half way first, then the camera ray itself), so it flies the way the reticle shows;
## the same when the point is beside or behind the gun (steeply down at the feet), where the old code fell back to
## firing parallel to the camera and missed the reticle by the shoulder offset.
## The muzzle flash stays on the gun (weapon_feel.on_fire reads `gun`); the bolt's trail grows in over 0.08 s when its
## start is more than 0.5 m from the gun, so it does not pop out of nowhere. The start is only moved along a path from the
## gun that crosses no solid (checked with a ray), never through a wall.
## Aim assist, mouse and stick feel, damage and fire rate are not touched. `close` is true while the aim point is
## within 1.6 m of the muzzle (the HUD dims the reticle a little: a wall point blank).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-aim297")
static var close := false
static var gun := Vector3.ZERO   # the real muzzle (the flash stays here; only the bolt's start moves)
static var shifted := 0.0      # metres the origin moved off the muzzle on the last resolve (probe / tracer checks)
const O637 := preload("res://scripts/level/o637/o637.gd")   # o637: the rays keep their query objects
static var _rays := {}         # layers -> PhysicsRayQueryParameters3D
static var _pr := RID()

static func _query(mask: int, pr: RID, a: Vector3, b: Vector3) -> PhysicsRayQueryParameters3D:
	if pr != _pr: _rays.clear(); _pr = pr
	var q: PhysicsRayQueryParameters3D = _rays.get(mask) if O637.ON else null
	if q == null:
		q = PhysicsRayQueryParameters3D.new(); q.collision_mask = mask; q.exclude = [pr]
		_rays[mask] = q
	q.from = a; q.to = b
	return q
const FAR := 150.0
const TOL := 0.3

static func _clear(space: PhysicsDirectSpaceState3D, pr: RID, o: Vector3, pt: Vector3) -> bool:
	var q := _query(1 | 4, pr, o, pt)
	var h := space.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).distance_to(pt) <= TOL

## a bolt from `o` reaches `pt` and leaves roughly the way the camera looks (not sideways or back at a point beside the gun)
static func _ok(space: PhysicsDirectSpaceState3D, pr: RID, o: Vector3, pt: Vector3, dir: Vector3) -> bool:
	return (pt - o).normalized().dot(dir) >= 0.3 and _clear(space, pr, o, pt)

## the straight line from the gun to the bolt's start crosses no wall, floor, thin wall or door (layer 1, like the bolts)
static func _solid_free(space: PhysicsDirectSpaceState3D, pr: RID, a: Vector3, b: Vector3) -> bool:
	var q := _query(1, pr, a, b)
	return space.intersect_ray(q).is_empty()

## -> { point = reticle world point, origin = where the bolt leaves from }
static func resolve(space: PhysicsDirectSpaceState3D, pr: RID, from: Vector3, dir: Vector3, mz: Vector3) -> Dictionary:
	var tm := (mz - from).dot(dir)
	var q := _query(1 | 4, pr, from + dir * 1.0, from + dir * FAR)
	var hit := space.intersect_ray(q)
	# scenery between the lens and the gun (behind the muzzle) is never the aim point; a bot beside Vesk still is
	if hit and (hit.position as Vector3).distance_to(from) < tm - 0.2 and not (hit.collider as Node).is_in_group("targets"):
		q.from = from + dir * maxf(1.0, tm)
		hit = space.intersect_ray(q)
	var pt: Vector3 = hit.position if hit else from + dir * FAR
	var o := mz
	shifted = 0.0; gun = mz
	if not _ok(space, pr, mz, pt, dir):
		var cam_pt := from + dir * clampf(tm, 0.5, maxf(0.5, pt.distance_to(from) - 0.5))
		for k in [0.25, 0.5, 0.75, 1.0]:
			var c := mz.lerp(cam_pt, k)
			if _ok(space, pr, c, pt, dir) and _solid_free(space, pr, mz, c): o = c; break
		shifted = o.distance_to(mz)
	close = pt.distance_to(o) < 1.6
	return { point = pt, origin = o }
