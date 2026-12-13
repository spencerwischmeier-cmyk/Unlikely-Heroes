extends RefCounted
## climbcam370: no lens snap into Vesk's head when he climbs onto a ledge (ledge359 finding). `--no-climbcam370` turns it off.
## Traced: in the air the rig's height follow (camera_rig.cam_y) holds at the take-off height until he is 1.5 m above it and then
## follows at rate 3, so on a ledge catch or a vault onto a high top the pivot (cam_y + 1.55) is still level with his feet when
## he moves in over the top. The pivot then sits inside the block under him, the boom cast starts inside it, the boom snaps
## 3-4 m -> 0.05 m in one frame (lens in his ear) and eases back out half a second later.
## foot() fixes the follow, not the boom: while he is in the air over a floor that is higher than the height being followed
## (the top he is climbing onto, found by a short ray down from his chest), the follow aims at that floor, quickly (rate 14),
## so the pivot rises clear of the top before it moves in over it. Ordinary jumps (floor under him = cam_y) are unchanged.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-climbcam370")
const RATE := 14.0
const MARGIN := 0.25     # floor this much over the followed height counts as a top he is getting onto
static var _rq := PhysicsRayQueryParameters3D.new()

## Returns Vector2(foot, rate) for camera_rig's height follow.
static func follow(rig: Node3D, p: Node3D, pos: Vector3, foot: float, rate: float, cam_y: float, ex: Array[RID]) -> Vector2:
	if not ON or p.get("grounded") or p.get("riding"): return Vector2(foot, rate)
	if pos.y < cam_y + MARGIN: return Vector2(foot, rate)
	# under him, and a step ahead the way he is going (a catch's push, or his run): start rising before he is over it
	var ahead := Vector3.ZERO
	var ld: Vector3 = p.get("ledge_dir")
	var v: Vector3 = p.get("velocity")
	if float(p.get("ledge_t")) > 0.0 and ld.length() > 0.01: ahead = Vector3(ld.x, 0, ld.z).normalized() * 0.6
	elif Vector2(v.x, v.z).length() > 0.5: ahead = Vector3(v.x, 0, v.z).normalized() * 0.6
	var best := -INF
	for o in ([Vector3.ZERO, ahead] if ahead != Vector3.ZERO else [Vector3.ZERO]):
		_rq.from = pos + o + Vector3(0, 0.9, 0); _rq.to = pos + o + Vector3(0, -0.6, 0)
		_rq.collision_mask = 1; _rq.exclude = ex
		var h := rig.get_world_3d().direct_space_state.intersect_ray(_rq)
		if h.is_empty(): continue
		var fy: float = (h.position as Vector3).y
		if (h.normal as Vector3).y < 0.7 or fy < cam_y + MARGIN or fy > pos.y + 0.9: continue
		best = maxf(best, fy)
	if best == -INF: return Vector2(foot, rate)
	return Vector2(maxf(foot, minf(best, pos.y)), maxf(rate, RATE))
