extends RefCounted
## f852 (`--no-f852`): Vesk stays in the picture as he swings down off a deck (gardens and docks, k 0.35-0.50).
## swing380 lets the drawn pivot come down at 12 m/s at most, so the lens doesn't snap as the deck's edge passes. He falls at up to
## 26 m/s there, so the pivot ends 4 m over him and he is under the picture for up to 0.2 s. The further behind the pivot is, the
## faster it may now come down, up to TOP, and that speed itself builds up at RAMP, so nothing starts with a jerk.
## Yaw, pitch, aim, the hooks, the arc and his body are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f852")
const BASE := 12.0      # swing380's PIV_EASE
const TOP := 24.0       # m/s
const NEAR := 1.7       # m: the pivot this far over his feet is where it belongs
const GAIN := 8.0       # m/s for each metre more
const CUT := 30.0       # m/s sideways
const RAMP := 160.0     # m/s2

## how fast the pivot may drop this tick (the same answer however often it is asked)
static func rate(rig: Node3D) -> float:
	if not ON: return BASE
	var f := Engine.get_physics_frames()
	var at: int = rig.get_meta(&"f852_f", -100)
	var r: float = rig.get_meta(&"f852_r", BASE)
	if at == f: return r
	var t = rig.get("target")
	var want := BASE
	if t != null and t.get("swing_hook") != null:
		var over: float = rig.global_position.y - (t as Node3D).global_position.y - NEAR
		if over > 0.0: want = clampf(BASE + GAIN * over, BASE, TOP)
	r = move_toward(r if f - at <= 2 else BASE, want, RAMP * rig.get_physics_process_delta_time())
	rig.set_meta(&"f852_f", f); rig.set_meta(&"f852_r", r)
	return r

## swing471's slide past a deck's edge gives up when a railing post is in the way and takes the whole sideways cut in one tick (1 m
## at the docks). from: where the pivot would be with last tick's offset; to: where it was told to go. At most CUT a tick
static func cut(from: Vector3, to: Vector3, dt: float) -> Vector3:
	if not ON: return to
	var d := Vector3(to.x - from.x, 0, to.z - from.z)
	if d.length() <= CUT * dt: return to
	d = d.normalized() * CUT * dt
	return Vector3(from.x + d.x, to.y, from.z + d.z)
