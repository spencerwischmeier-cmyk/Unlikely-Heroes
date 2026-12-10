extends RefCounted
## cam188 (`--no-cam188` = off; PC / web only, run by cam187.gd every frame after the camera rig): the lens never sits inside the plaza fountain.
## Beta pass 40: about 12 s into the plaza fight one frame was solid dark blue (water streaks, the pool's paving at the edge). Vesk circles the
## fountain on the floor (r about 3.8 m) and the boom, pulled short by the rim collider, puts the lens OVER the rim inside the fountain's upper bowl
## and its water, which the rim collider (a solid disc 1.15 m high) does not keep out. The fountain is one textured mesh, so it cannot be hidden
## in part; instead the boom is shortened (camera_rig.gd calls `limit` right after it sets the spring length) so the lens is pulled back toward the pivot (Vesk's head) until it clears the bowl's outline (a cone, r 2.5 to 3.15 m about
## the mesh's axis, 1.15 to 2.1 m up, grown 0.2 m) and the pool. Nothing moves in the world; the boom is simply shorter for those frames, and a lens that
## is not near the fountain costs two comparisons.
static var _c := Vector3.ZERO          # axis (x, floor y, z)
static var ready := false
## the fountain mesh's outline (measured from outside at heights above the floor: [height, radius]), 0.2 m grown for the lens
const BOWL := [[1.15, 2.55], [1.4, 2.55], [1.6, 2.95], [1.8, 3.0], [1.95, 3.15], [2.12, 3.15]]
const POOL_R := 3.7                    # the lower pool and rim below 1.15 m (its collider is r 3.5, so only a lens that got through it)

static func setup(L: Node) -> void:
	ready = false
	for m in L.find_children("Mesh_0", "MeshInstance3D", true, false):
		if not String(L.get_path_to(m)).contains("fountain"): continue
		var bx: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		if bx.size.x < 6.5 or bx.size.x > 8.5 or bx.size.y < 5.0: continue         # (the 7.4 m model the plaza builds)
		_c = Vector3(bx.get_center().x, bx.position.y, bx.get_center().z)
		ready = true
		return

static func inside(p: Vector3) -> bool:
	var dy := p.y - _c.y
	if dy < -0.2 or dy > BOWL[BOWL.size() - 1][0]: return false
	var rad := Vector2(p.x - _c.x, p.z - _c.z).length()
	if dy < BOWL[0][0]: return rad < POOL_R - 0.25
	for i in BOWL.size() - 1:
		var a: Array = BOWL[i]
		var b: Array = BOWL[i + 1]
		if dy <= b[0]: return rad < lerpf(a[1], b[1], (dy - a[0]) / (b[0] - a[0]))
	return false

## camera_rig.gd calls this right after it sets the boom: the spring length, shortened along the boom until the lens is out of the zone.
## (Physics interpolation is on, so the lens is never moved from a render frame; only the arm's length changes, inside the rig's own update.)
static func limit(arm: SpringArm3D, length: float) -> float:
	if not ready: return length
	var piv := arm.global_position
	var lens: Vector3 = arm.global_transform * Vector3(0, 0, length)
	if not inside(lens) or inside(piv): return length
	var lo := 0.0                       # (0 = the pivot, outside; 1 = the lens, inside)
	var hi := 1.0
	for i in 8:
		var mid := (lo + hi) * 0.5
		if inside(piv.lerp(lens, mid)): hi = mid
		else: lo = mid
	return length * lo
