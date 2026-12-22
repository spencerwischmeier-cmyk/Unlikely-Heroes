extends RefCounted
## cam285: the lens dropping low behind Vesk while the view pitches up (cam269's "close-below"; docks fight, beta pass 42).
## `--no-cam285` turns it off.
## Traced with cam285_probe's live mode in the docks fight: every close-below tick was Vesk aiming (aim_hold) while the view
## swung up fast (pitch 0.36 -> 0.55 in about 0.15 s) with the boom at 2.6 m. cam220's boom cap never goes below BOOM_MIN (2.6 m)
## and leaves the rest to cam187's pivot lift, but that lift follows at rate 5 (about 0.2 s behind), so for those ticks the lens
## sank to 0.25-0.7 m above his feet (lift 0.04-0.2 of the 0.7 needed). A container or crane leg behind him (boom squeezed) was
## not part of it: standing poses with the boom squeezed keep the lens at 0.89 m.
## floor() lifts the camera pivot at once, by the shortfall only, so the lens never sits under cam220's LENS_MIN while the
## view is pitched up; the eased lift then catches up and takes over. Only the pivot moves (straight up): yaw, pitch, the
## boom, aim direction, mouse266 / stick270 turning are untouched. The pivot is not lifted into a ceiling (a short cast up).
const C220 := preload("res://scripts/level/cam220/cam220.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam285")
static var _q := PhysicsShapeQueryParameters3D.new()
static var _s := SphereShape3D.new()

## base_y: the height the rig follows (camera_rig.cam_y, his feet smoothed). Returns the pivot height to use.
static func floor_y(rig: Node3D, base_y: float, pitch_x: float, boom: float, ex: Array[RID]) -> float:
	var y := rig.global_position.y
	if not ON or not C220.ON: return y
	var s := sin(maxf(pitch_x, 0.0))
	if s < preload("res://scripts/level/cam495/cam495.gd").floor_from(rig): return y   # cam495
	var need := base_y + preload("res://scripts/level/cam444/cam444.gd").lens_min(C220.LENS_MIN) + s * boom   # cam444
	if y >= need: return y
	_s.radius = 0.25
	_q.shape = _s; _q.collision_mask = 1; _q.exclude = ex
	_q.transform = Transform3D(Basis(), rig.global_position); _q.motion = Vector3(0, need - y, 0)
	var r := rig.get_world_3d().direct_space_state.cast_motion(_q)
	var k: float = r[0] if r.size() > 0 else 1.0
	return y + (need - y) * k
