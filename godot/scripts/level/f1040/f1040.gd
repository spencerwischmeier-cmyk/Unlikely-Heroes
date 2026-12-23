extends RefCounted
## f1040 (2026-12-23, PC / web, `--no-f1040` = off): what was left of the lens in Vesk's chest after w723 and f758, measured with the f758 probe.
##  1. Coming up over his head took three or four ticks, and the first one still showed the inside of his mask: at_once() starts that high.
##  2. Under a deck or a lintel there is nothing to go up into (mast ring under ledge 4, the plaza roof's gate: up to 0.4 s at 0.4 m).
##     aside() slides the view past his shoulder instead, to the side with room, and back once he is clear.
const Device := preload("res://scripts/device.gd")
const CHEST := 1.2         # m over his feet, and
const SHORT := 2.0         # m of boom: as in w723 (which loads this file, so not the other way round)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-w723") and not Device.phone() and not OS.get_cmdline_user_args().has("--no-f1040")
const NEAR := 0.62          # m from his chest to the lens
const SIDE := 0.72         # the same, for the slide (it eases in)
const IN := 30.0           # 1/s
const OUT := 6.0
const AHEAD := 0.06        # s of his rise looked ahead
const R := 0.16

static var _ball := SphereShape3D.new()
static var _q := PhysicsShapeQueryParameters3D.new()

## the least lift that leaves NEAR between them (`side2` = level distance squared, `up` = chest over lens)
static func at_once(side2: float, up: float) -> float:
	return up + sqrt(NEAR * NEAR - side2) if ON and side2 < NEAR * NEAR else 0.0

## `now` = the slide in hand (level); returns the next one. Called after the lift, which is already in the rig's position.
static func aside(rig: Node3D, p: Node3D, vy: float, boom: float, now: Vector3, dt: float, ex: Array[RID]) -> Vector3:
	if not ON: return Vector3.ZERO
	var idle := now.length_squared() < 1e-5
	if idle and boom >= SHORT: return Vector3.ZERO
	var lens: Vector3 = rig.global_position + (rig.pitch_node as Node3D).global_basis.z * boom
	var off := lens - (p.global_position + Vector3(0, CHEST + maxf(vy, 0.0) * AHEAD, 0))
	var want := Vector3.ZERO
	var flat := SIDE * SIDE - off.y * off.y      # what the level distance squared has to be
	off.y = 0.0
	if boom < SHORT and flat > off.length_squared():
		var right := rig.global_basis.x; right.y = 0.0; right = right.normalized()
		# to the side it is on already, unless the other one has more room
		var first := right if (off.dot(right) if idle else now.dot(right)) >= 0.0 else -right
		var best := -1.0
		for d: Vector3 in [first, -first]:
			var along := off.dot(d)
			var need := -along + sqrt(maxf(along * along + flat - off.length_squared(), 0.0))
			var got := need * _free(rig, lens, d * need, ex)
			var gap := (off + d * got).length()
			if gap > best + 0.05: best = gap; want = d * got
			if got > need - 0.02: break
	elif idle: return Vector3.ZERO
	var next := now.lerp(want, 1.0 - exp(-(IN if want.length_squared() > now.length_squared() else OUT) * dt))
	return next * _free(rig, lens, next, ex)

## how much of the way is free, 0..1
static func _free(rig: Node3D, from: Vector3, way: Vector3, ex: Array[RID]) -> float:
	_ball.radius = R
	_q.shape = _ball; _q.collision_mask = 1; _q.exclude = ex
	_q.transform = Transform3D(Basis(), from); _q.motion = way
	var r := rig.get_world_3d().direct_space_state.cast_motion(_q)
	return r[0] if r.size() > 0 else 1.0
