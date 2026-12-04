extends Node3D
## A striped boom bar across a locked grind rail's mouth (geo23, built by areas/x_geo23.gd: the dish rail on the
## Signal Mast dish deck, the Gardens Express on the Roof Gardens).
## While the rail is locked (the dish fight) the bar is down and solid, so a strafe or a back-step through the
## railing gap no longer drops Vesk off the deck; the moment the rail unlocks it swings up out of the way and
## its collider goes. Watches the rail's `locked` flag, so a loaded save or the traversal test works too.
## Lift mode (`mover` set): down unless the mover (the cargo lift) is within OPEN_R of its stop at `dock`.

var level: Node
var rail := -1
var arm: Node3D
var body: CollisionShape3D
var up_t := -1.0
var mover: Node3D = null
var dock := Vector3.ZERO
var w := 2.0                 # arm length (along local -x)
const OPEN_R := 2.0

func _physics_process(dt: float) -> void:
	var locked: bool
	if mover: locked = mover.global_position.distance_to(dock) > OPEN_R
	elif level == null or rail < 0 or rail >= level.rails.size(): return
	else: locked = level.rails[rail].locked
	if locked:
		if up_t >= 0.0 and not _player_in_line():     # locked again (a story replay; the lift leaving): swing back down
			up_t = -1.0; body.disabled = false
		elif up_t >= 0.0: return
		arm.rotation.z = minf(0.0, arm.rotation.z + get_physics_process_delta_time() * 4.0)
		return
	if up_t < 0.0:
		up_t = 0.0; body.disabled = true
	up_t = minf(up_t + dt, 0.7)
	# swings up past vertical and settles back (a little cartoon bounce)
	var k := up_t / 0.7
	arm.rotation.z = -lerpf(0.0, PI * 0.5, 1.0 - pow(1.0 - k, 3.0)) - sin(k * PI) * 0.18

## Vesk standing in the bar's line (crossing as it closes): wait, so the collider never springs up inside him
func _player_in_line() -> bool:
	var p: Node3D = Game.player
	if p == null: return false
	var l := to_local(p.global_position)
	return l.x > -w - 0.5 and l.x < 0.5 and absf(l.z) < 0.7 and absf(l.y) < 2.0
