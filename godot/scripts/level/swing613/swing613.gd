extends RefCounted
## swing613 (`--no-swing613` = off, look only): early in an arc Vesk's drawn body no longer passes through the deck, lift or
## pylon beside him. player.gd flies a swing by setting his position (no collision), and swing380's ride lifts the body onto
## the deck he launched from only while that deck is within LIFT_MAX (3 m) above the arc point.
## Measured (swing380 probe `--swing613-clips`, standard set, all 4 chains; the grove has none): 646 of 15810 swing frames
## clip (mast 7.0%, docks 8.8%, gardens 1.8%), all at k 0.25-0.52 and all while swing380's lift is up. The pendulum drops more
## than 3 m under the deck while he is still over it (the Pier C slab, the MastPylon top, the gardens walkway): swing380's
## floor cast then starts inside the slab and finds no floor, its lift eases off at 6 m/s, and the body sinks up to 1.5 m into
## the deck and leaves it through its side face. The parked cargo lift beside Pier C (0.6 m slab) is crossed the same way at
## k 0.35-0.52, and a Pier C railing for a few frames.
## Fix: only the MODEL moves (player.gd: model.position and the rope's hand end, 2 one-line hooks; the call in _step_swing).
## Each swing frame, if his capsule as drawn would overlap something (layer 1), the drawn body goes to the nearest clear
## height, continuing from last frame's (up first, or down under a lip), at most MAX_OFF, in STEP steps; the offset eases back
## at EASE m/s only as far as the way is clear, and is always gone by K_GONE. His logical position, the arc, its timing, the
## release (k 0.8) and its flight, his collisions and the camera (which follows his logical height) are all unchanged.
## (A first try moved the logical body, as swing380 does: clips 646 -> 0, but the camera followed and the probe's lens jumps
## went 0 -> 41-79.)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing613")
const MAX_OFF := 3.0      # m: never draw the body further than this off the arc
const STEP := 0.1
const K_MAX := 0.6        # only before this phase (the clips end by k 0.52)
const K_GONE := 0.65      # as swing380: fully gone here, well before the release at 0.8
const EASE := 6.0         # m/s back toward the arc once clear (swing380's LIFT_EASE)
static var _q: PhysicsShapeQueryParameters3D = null

## player.gd _step_swing, after the body is placed on the arc (and swing380's ride): where the model should be drawn
static func fix(p: CharacterBody3D, k: float) -> void:
	if not ON: return
	var was: float = p.get_meta(&"s613_off", 0.0)
	if k < float(p.get_meta(&"s613_k", 0.0)) - 0.001 or (p.get_meta(&"s613_h") if p.has_meta(&"s613_h") else null) != p.swing_hook: was = 0.0   # a new swing
	p.set_meta(&"s613_k", k); p.set_meta(&"s613_h", p.swing_hook)
	var dt := p.get_physics_process_delta_time()
	var cap := MAX_OFF * clampf((K_GONE - k) / 0.25, 0.0, 1.0)
	var at: Vector3 = p.global_position + (p.get("vis_off") as Vector3)
	var off := move_toward(was, 0.0, EASE * dt)
	# ease back toward the arc; while that is still in something, the nearest clear spot on the same side (no jumps)
	if k <= K_MAX and cap > 0.0 and not _free(p, at + Vector3(0, off, 0)): off = _clear_from(p, at, off, cap)
	off = clampf(off, -cap, cap)
	if off != was: p.set_meta(&"s613_off", off)

## the drawn body's extra offset (the model and the rope's hand end). With dt (the model update, every frame) it also eases
## a leftover offset out once he is off the hook
static func drawn(p, dt := -1.0) -> Vector3:
	if not ON: return Vector3.ZERO
	var off: float = p.get_meta(&"s613_off", 0.0)
	if off != 0.0 and dt >= 0.0 and p.swing_hook == null:
		off = move_toward(off, 0.0, EASE * dt); p.set_meta(&"s613_off", off)
	return Vector3(0, off, 0)

## from offset `from`, the nearest clear offset moving away from the arc on from's side first (up when from is 0), then the
## other side; `from` itself if nothing within cap is clear
static func _clear_from(p: CharacterBody3D, at: Vector3, from: float, cap: float) -> float:
	var side := -1.0 if from < 0.0 else 1.0
	var d := STEP
	while d <= 2.0 * cap + 0.001:
		var a := from + d * side
		if absf(a) <= cap and _free(p, at + Vector3(0, a, 0)): return a
		var b := from - d * side
		if absf(b) <= cap and signf(b) != side and _free(p, at + Vector3(0, b, 0)): return b
		d += STEP
	return from

static func _free(p: CharacterBody3D, pos: Vector3) -> bool:
	var cs = p.get("body_shape")
	if cs == null or not is_instance_valid(cs): return true
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new(); _q.collision_mask = 1; _q.margin = -0.05
	_q.shape = (cs as CollisionShape3D).shape
	_q.transform = Transform3D(p.global_transform.basis, pos) * (cs as CollisionShape3D).transform
	_q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(_q, 1).is_empty()
