extends RefCounted
## w723 (2026-12-22, PC / web, `--no-w723` = off): with his back to a tall wall the boom has no room and the lens hangs at the pivot, right by
## Vesk's head. The pivot keeps to the floor he left while he jumps, so his chest came up into the lens (0.1-0.5 m, up to 0.3 s a time, on the plaza
## roof and at any other wall). w680 cured the same thing on the scrap pile only. Here, wherever the squeezed lens is about to be nearer than
## ROOM to his chest, the whole view goes up over his head, as far as there is space above, and comes back down once he is clear.
## camera_rig calls lift() last thing each tick, with the final boom, and takes the last tick's lift off again before it works out the next one.
## Dev: `--w723-probe` (w723_probe.gd).
## f758 (2026-12-23, `--no-f758` = off): up twice as fast, and further (measured along the traversal routes, f758_probe.gd).
const Device := preload("res://scripts/device.gd")
static var F758: bool = not OS.get_cmdline_user_args().has("--no-f758")
const F1040 := preload("res://scripts/level/f1040/f1040.gd")
const ROOM := 0.72         # m from his chest to the lens
const CHEST := 1.2         # m over his feet
const AHEAD := 0.1        # s of his rise looked ahead
const SHORT := 2.0         # m: a longer boom ends behind him even when the pivot leans ahead (his run, a fight)
static var UP := 60.0 if F758 else 30.0      # 1/s
const DOWN := 6.0
static var MOST := 3.2 if F758 else 2.0       # m; the pivot stays low while he climbs or hops up, so 2 m was short
static var ON: bool = not OS.get_cmdline_user_args().has("--no-w723") and not Device.phone()

static var _ball := SphereShape3D.new()
static var _q := PhysicsShapeQueryParameters3D.new()

## `now` = the lift in hand; returns the next one
static func lift(rig: Node3D, p: Node3D, vy: float, boom: float, now: float, dt: float, ex: Array[RID]) -> float:
	var want := 0.0; var least := 0.0
	var lens: Vector3 = rig.global_position + (rig.pitch_node as Node3D).global_basis.z * boom
	if boom < SHORT:
		var chest := p.global_position + Vector3(0, CHEST + maxf(vy, 0.0) * AHEAD, 0)
		var side2 := Vector2(lens.x - chest.x, lens.z - chest.z).length_squared()
		if side2 < ROOM * ROOM: want = clampf(chest.y + sqrt(ROOM * ROOM - side2) - lens.y, 0.0, MOST)
		least = minf(F1040.at_once(side2, chest.y - lens.y), want)      # f1040
	if want <= 0.0 and now < 0.002: return 0.0
	var next := lerpf(now, want, 1.0 - exp(-(UP if want > now else DOWN) * dt))
	next = maxf(next, least)
	# never up into anything, the way back down included (he may have moved under a roof by then)
	_ball.radius = 0.16
	_q.shape = _ball; _q.collision_mask = 1; _q.exclude = ex
	_q.transform = Transform3D(Basis(), lens); _q.motion = Vector3(0, next, 0)
	var r := rig.get_world_3d().direct_space_state.cast_motion(_q)
	return next * r[0] if r.size() > 0 else next
