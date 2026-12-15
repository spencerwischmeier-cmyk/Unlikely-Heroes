extends RefCounted
## shake430: camera shake and screen punch feel deliberate, not noisy. Off with --no-shake430 (logger: shake430_log.gd).
## Every shake still comes from its own source (FX.shake, 83 calls) and is still scaled by the Screen Shake setting;
## this is a small budget on top, applied where main.gd hands the frame's request to the camera:
##  - Distance: a small or mid shake (asked < 1.2) from something happening away from Vesk fades with distance: full
##    within 10 m, 40% from 35 m (a bot blowing up across the yard shook as hard as one at his feet; the nearest
##    effect FX drew in the same moment, explosion / burst / sparks / ring / puff / dust, gives the place).
##    Big moments (1.2 and up: boss slams, the intro landing, the rip, the dying blast) keep their full size.
##  - Repeats: a small jolt (< 0.7) within 1 s of the last small one is taken at 60%, so a run of kills or vents
##    reads as a few distinct knocks instead of a constant buzz, and big ones stand further apart from them.
##  - No late release: while the play camera isn't being updated (set-piece holds) a shake winds down as usual
##    instead of waiting and landing when control returns (the Bay 3 drum's 1.0 landed 1.3 s late).
##  - The aim never moves: the shot ray starts from and points along the unshaken lens (shake moved its start up to
##    ~20 cm), and the recoil kick lifts the lens instead of tilting it (it tilted the shot direction up to 1.25 deg
##    in a long burst while the crosshair stayed put), so what's under the crosshair is what gets hit.
##  - HUD: the hull meter's and boss bar's hit wobble follow the Screen Shake setting (they shook at 0%).

static var ON := not OS.get_cmdline_user_args().has("--no-shake430")
static var log_on := false
const LOG := preload("res://scripts/level/shake430/shake430_log.gd")

const BIG := 1.2            # asked size (before the setting) from which a shake is a big moment: no distance fade
const SMALL := 0.7          # below this a shake is a small jolt (repeat rule)
const NEAR := 10.0          # m: full size within this
const FAR := 35.0           # m: FAR_K from here on
const FAR_K := 0.4
const REPEAT := 1.0         # s
const REPEAT_K := 0.6
const PAIR_US := 2000       # an FX effect within 2 ms of a request is where it happened (same line of code)

static var _reqs: Array = []        # [usec, scaled n, raw n, src]
static var _pos: Array = []         # [usec, Vector3]
static var _last_small := -10.0
static var _rig_tick := -1
static var stats := { reqs = 0, faded = 0, damped = 0, held = 0.0 }

## FX.shake (after impact267 and the setting): note it; FX still folds the max into shake_request
static func req(n: float) -> float:
	if n <= 0.0: return n
	var raw := n / maxf(float(Game.shake_scale), 0.01)
	_reqs.append([Time.get_ticks_usec(), n, raw, LOG.source() if log_on else ""])
	if _reqs.size() > 64: _reqs.pop_front()
	return n

## FX effects: where something happened
static func at(pos: Vector3) -> void:
	_pos.append([Time.get_ticks_usec(), pos])
	if _pos.size() > 64: _pos.pop_front()

## main.gd: what the camera gets this frame (folded = FX.shake_request, which hurt298 may have halved)
static func resolve(folded: float) -> float:
	var out := folded
	if not _reqs.is_empty():
		var p = Game.player
		var now := Time.get_ticks_msec() / 1000.0
		var raw_max := 0.0
		for r in _reqs: raw_max = maxf(raw_max, float(r[1]))
		var ratio := folded / raw_max if raw_max > 0.0 else 1.0
		var best := 0.0
		var small_hit := false
		for r in _reqs:
			var n: float = r[1]
			var raw: float = r[2]
			var d := -1.0
			if p:
				for q in _pos:
					if absi(int(q[0]) - int(r[0])) <= PAIR_US:
						var dd: float = (q[1] as Vector3).distance_to(p.global_position)
						d = dd if d < 0.0 else minf(d, dd)
			var k := 1.0
			if ON and raw < BIG and d > NEAR:
				k = lerpf(1.0, FAR_K, smoothstep(NEAR, FAR, d)); stats.faded += 1
			if ON and raw < SMALL and now - _last_small < REPEAT:
				k *= REPEAT_K; stats.damped += 1
			if raw < SMALL: small_hit = true
			best = maxf(best, n * k)
			stats.reqs += 1
			if log_on: LOG.on_req(raw, n, n * k * ratio, str(r[3]), d)
		if small_hit: _last_small = now
		out = best * ratio if ON else folded
	_reqs.clear(); _pos.clear()
	return out

## camera_rig: it ran this tick (shake applied and decayed there)
static func rig_tick() -> void:
	_rig_tick = Engine.get_physics_frames()

## a late node: if the rig didn't run this tick (set-piece hold), the shake still winds down
static func hold_decay(cam, dt: float) -> void:
	if not ON or cam == null or _rig_tick == Engine.get_physics_frames(): return
	if float(cam.shake) > 0.0:
		stats.held += dt
		cam.shake = maxf(0.0, float(cam.shake) - dt * 3.0)

## camera_rig: the recoil kick as a lens lift (true) instead of a tilt (false)
static func kick_lift() -> bool:
	return ON

## the unshaken lens: the camera's parent (the camera's own local pose is only shake and recoil)
static func aim_basis(cam) -> Basis:
	return (cam.camera.get_parent() as Node3D).global_transform.basis if ON else cam.camera.global_transform.basis

static func aim_from(cam) -> Vector3:
	return (cam.camera.get_parent() as Node3D).global_position if ON else cam.camera.global_position

## hud.gd: hit wobble size
static func hud_k() -> float:
	return clampf(float(Game.shake_scale), 0.0, 1.0) if ON else 1.0

class Late extends Node:
	var cam
	func _physics_process(dt: float) -> void:
		if cam == null: cam = Game.cam
		preload("res://scripts/level/shake430/shake430.gd").hold_decay(cam, dt)
