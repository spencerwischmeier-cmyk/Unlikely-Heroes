extends RefCounted
## rope493 (H300, `--no-rope493` = off): fix399 bends the drawn swing rope round an edge it would cut, searching out from
## the cut along the two faces' normals up to 1.2 m. On hooks_docks Vesk swings under the docks' cargo platform (plat173,
## an AnimatableBody3D 5 x 0.6 x 5 m at (87.5, 5.7, -38)) on a hook above it: the straight rope goes up through the slab
## 1.5-2 m in from its edge. The cut's two faces are the slab's bottom and top, so their normals cancel and fix399 found
## no bend (its rope_left: 90 of 3594 swing frames on that chain, every one of the probe's rope_clip). Here, only when
## fix399 found nothing, the bend is searched square to the rope in 8 directions out to 2.4 m (0.3 m steps; the direction
## that worked last time first, so the bend holds still while the platform moves), and taken where both legs are clear.
## At most 64 points x 2 rays, only on those frames.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-rope493")
const STEP := 0.3
const MAX := 2.4
static var _last := -1

static func around(ss: PhysicsDirectSpaceState3D, hand: Vector3, tip: Vector3, mid: Vector3, d: Vector3, ex: Array) -> Vector3:
	if not ON: return Vector3.INF
	var ax := d.normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u).normalized()
	var order: Array = []
	if _last >= 0: order.append(_last)
	for k in 8: if k != _last: order.append(k)
	var s := STEP
	while s <= MAX + 0.001:
		for k in order:
			var a := TAU * float(k) / 8.0
			var b: Vector3 = mid + (u * cos(a) + v * sin(a)) * s
			if _clear(ss, hand, b, ex) and _clear(ss, b, tip, ex):
				_last = k
				return b
		s += STEP
	_last = -1
	return Vector3.INF

static func _clear(ss: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array) -> bool:
	var dd := b - a
	if dd.length() < 0.1: return true
	var n := dd.normalized() * 0.04
	var q := PhysicsRayQueryParameters3D.create(a + n, b - n); q.collision_mask = 1; q.exclude = ex
	return ss.intersect_ray(q).is_empty()
