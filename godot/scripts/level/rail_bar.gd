extends Node3D
## A striped boom bar across a locked grind rail's mouth (geo23, built by areas/x_geo23.gd: the dish rail on the
## Signal Mast dish deck, the Gardens Express on the Roof Gardens).
## While the rail is locked (the dish fight) the bar is down and solid, so a strafe or a back-step through the
## railing gap no longer drops Vesk off the deck; the moment the rail unlocks it swings up out of the way and
## its collider goes. Watches the rail's `locked` flag, so a loaded save or the traversal test works too.

var level: Node
var rail := -1
var arm: Node3D
var body: CollisionShape3D
var up_t := -1.0

func _physics_process(dt: float) -> void:
	if level == null or rail < 0 or rail >= level.rails.size(): return
	var locked: bool = level.rails[rail].locked
	if locked:
		if up_t >= 0.0:     # locked again (a story replay): drop it back down
			up_t = -1.0; arm.rotation.z = 0.0; body.disabled = false
		return
	if up_t < 0.0:
		up_t = 0.0; body.disabled = true
	up_t = minf(up_t + dt, 0.7)
	# swings up past vertical and settles back (a little cartoon bounce)
	var k := up_t / 0.7
	arm.rotation.z = -lerpf(0.0, PI * 0.5, 1.0 - pow(1.0 - k, 3.0)) - sin(k * PI) * 0.18
