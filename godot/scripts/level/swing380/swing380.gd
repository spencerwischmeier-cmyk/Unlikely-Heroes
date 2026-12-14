extends RefCounted
## swing380 (`--no-swing380` = off): swinging reads smoothly. Probe: swing380_probe.gd (`--swing380-probe`).
## Measured (4 hook chains x 9 human-like variants x 3 jittered reps): the first swing of every chain except the gardens one starts
## on a deck or ledge, and player.gd flies the arc by SETTING the position (a pendulum from the hook, no collision). A pendulum
## first swings DOWN, so for the first ~0.1-0.3 of the arc Vesk's body sinks into the deck he launched from (legs through the floor,
## 15% of all swing frames), the rope's hand end goes below the deck edge so the line cuts through it, and the camera's pivot (it
## follows his body) ends up inside the deck: the boom cast starts inside a solid, returns 0 and the lens collapses into his head
## (boom 0.11 m, lens jumps of 2-5 m in one frame, mast and docks chains).
## Fix (player.gd _step_swing, 2 lines): in the first half of the arc a ball the width of his body is dropped from 3 m above the
## arc point; if it lands on a floor above the arc point his body rides that floor instead (so it leaves a deck edge on a curve
## instead of sinking through the corner). When the floor ends the lift eases away at LIFT_EASE m/s (never a one-frame drop, which
## the camera follows) and is always gone by K_GONE, before the release at 0.8. The arc itself, its timing, the release point and
## the release speed are unchanged (the position is recomputed from the arc every frame), so routes, reach and difficulty stay the
## same (paired: all 108 attempts end at the same spot). The rope now leaves from the DRAWN body's hand (it left from the logical
## body, so while the swing carry's vis_off eased out the line hung up to 1.6 m off his hand).
## Tried and dropped: pushing the body out of deck SIDES (jittered him sideways: more lens jumps), leaving the solid the camera
## pivot sits in out of the boom cast, and a look-ahead boom cast (neither changed the snaps). The snaps left are the docks and
## mast arcs passing under a deck lip / beside the mast pylon (route geometry; see the report).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing380")
const LIFT_MAX := 3.0     # never lift the body more than this (a floor further above the arc point is not the launch deck)
const K_MAX := 0.5        # only look for a floor in the first half of the arc (the downswing)
const R := 0.38           # body radius (player.gd capsule)
const K_GONE := 0.65      # the lift is always fully gone by here (release is at 0.8)
const LIFT_EASE := 6.0    # m/s: how fast the lift goes away once the floor ends
static var _q: PhysicsShapeQueryParameters3D = null

## the body position for this swing frame: the arc point, or the floor it would sink into
static func ride(p: CharacterBody3D, at: Vector3, k: float) -> Vector3:
	if not ON: return at
	var want := 0.0
	if k <= K_MAX:
		if _q == null:
			_q = PhysicsShapeQueryParameters3D.new(); _q.collision_mask = 1
			var sp := SphereShape3D.new(); sp.radius = R; _q.shape = sp
		_q.transform = Transform3D(Basis(), at + Vector3(0, R + LIFT_MAX, 0)); _q.motion = Vector3(0, -LIFT_MAX - 0.02, 0)
		_q.exclude = [p.get_rid()]
		var ss := p.get_world_3d().direct_space_state
		var f := ss.cast_motion(_q)
		# f[0] == 0: the ball starts inside something (a wall or beam above the arc point): not a floor under him
		if f.size() == 2 and f[0] > 0.0 and f[0] < 1.0: want = maxf(0.0, LIFT_MAX - f[0] * (LIFT_MAX + 0.02) + 0.02)
	var was: float = p.get_meta(&"s380_lift", 0.0)
	if k < float(p.get_meta(&"s380_k", 0.0)) - 0.001 or (p.get_meta(&"s380_h") if p.has_meta(&"s380_h") else null) != p.swing_hook: was = 0.0   # a new swing
	p.set_meta(&"s380_k", k); p.set_meta(&"s380_h", p.swing_hook)
	var lift := maxf(want, was - LIFT_EASE * p.get_physics_process_delta_time())
	lift = clampf(lift, 0.0, LIFT_MAX * clampf((K_GONE - k) / 0.25, 0.0, 1.0))   # always gone by K_GONE: the release (k 0.8) is never moved
	if lift != was: p.set_meta(&"s380_lift", lift)
	return at + Vector3(0, lift, 0)

## the rope's hand end: the drawn body's hand (the body is drawn at vis_off while a snap eases out), not the logical one
static func hand(p) -> Vector3:
	var hd: Vector3 = p.global_position + Vector3(0, 1.2, 0)
	if not ON: return hd
	return hd + (p.vis_off as Vector3)
