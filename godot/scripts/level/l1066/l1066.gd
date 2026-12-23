extends RefCounted
## l1066 (`--no-l1066` = off, PC only): in calm play Dodger doesn't cross in front of Vesk.
## His spot beside Vesk is right, but it goes round Vesk with the view. On a quick look round (100-250 degrees in a second) it is
## suddenly 2-3 m away, and his spring took him there the short way: between the lens and Vesk, for 0.2-1.1 s, almost twice
## a minute of walking. In fights, on swings and on rails dodger497 already carries him round; this is the same for calm play:
##   turn   the part of a turn that is faster than SLOW carries him round Vesk with it. Slow turns still leave him his easy float.
##   edge   carried round while he trails Vesk on a run, he would sit just outside the picture: near its edge he makes for his spot quicker.
##   slip   when he is over Vesk in the picture all the same, he slides off sideways, to the side his spot is on.
## All three are only a push on his move for this frame: dodger_life's and fix354's checks still keep him out of everything.
const SLOW := deg_to_rad(50.0)   # rad/s
const TURN := 0.8                # share of what is over SLOW
const MAX := 12.0                # m/s
const SLIP := 5.0                # m/s
const EDGE := 6.0                # m/s
const WIDE := 0.42               # m off the line from the lens to Vesk at which he covers nothing any more
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1066") and preload("res://scripts/device.gd").tier() == "pc"
static var _yaw := INF
static var _f := -9

## busy = dodger497's share (it does the same work in fights)
static func step(life: RefCounted, p: Vector3, head: Vector3, goal: Vector3, dt: float, busy: float) -> Vector3:
	if not ON or dt <= 0.0 or Game.cam == null or Game.cam.get("camera") == null: return Vector3.ZERO
	var cam: Camera3D = Game.cam.camera
	var z := cam.global_basis.z
	var yaw := atan2(z.x, z.z)
	var f := Engine.get_process_frames()
	var dy := angle_difference(_yaw, yaw) if f == _f + 1 else 0.0
	_yaw = yaw; _f = f
	var calm := (1.0 - busy) * (1.0 - float(life.out_k)) * (1.0 - float(life.hide_k))
	if calm <= 0.0 or absf(dy) > 0.6: return Vector3.ZERO           # (a cut or a respawn turns the view at once)
	var rel := p - head
	if rel.length() > 3.5: return Vector3.ZERO
	var turn := signf(dy) * maxf(absf(dy) - SLOW * dt, 0.0) * TURN * calm
	return (rel.rotated(Vector3.UP, turn) - rel + (_slip(cam, p, head, goal) + _edge(cam, p, goal)) * calm * dt).limit_length(MAX * dt)

## past the edge of the picture (carried round while he trails Vesk on a run, he would stay there): on to his spot quicker
static func _edge(cam: Camera3D, p: Vector3, goal: Vector3) -> Vector3:
	var l := cam.global_transform.affine_inverse() * p
	var half := -l.z * tan(deg_to_rad(cam.fov) * 0.5) * 16.0 / 9.0
	var k := 1.0 if half < 0.2 else clampf((absf(l.x) / half - 0.75) / 0.25, 0.0, 1.0)
	return (goal - p).limit_length(1.0) * EDGE * k

static func _slip(cam: Camera3D, p: Vector3, head: Vector3, goal: Vector3) -> Vector3:
	var c := cam.global_position
	var out := Vector3.ZERO
	for low: float in [0.0, 0.65]:                                  # his head, his chest
		var s := head - Vector3(0, low, 0) - c
		var l2 := s.length_squared()
		if l2 < 0.25: continue
		var u := (p - c).dot(s) / l2
		if u <= 0.05 or u >= 0.97: continue
		var off := p - (c + s * u)
		var k := 1.0 - off.length() / WIDE
		if k <= 0.0: continue
		var side := cam.global_basis.x * signf((goal - (c + s * u)).dot(cam.global_basis.x) + 0.0001)     # sideways, not up or down across his face
		out = side * SLIP * minf(k * 2.5, 1.0)
	return out
