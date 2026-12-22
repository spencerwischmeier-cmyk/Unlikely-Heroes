extends Node
## eanim496 (2026-12-22): no foot sliding on the balls and no head snap on the Work Crew. `--no-eanim496` turns it off.
## Drawn motion only: speeds, hitboxes, timings and AI are untouched.
##   Ball     a ball hangs under the bot's model, so every lean, recoil and brake wobble of the model turned the ball with it and
##            its floor contact skidded (worst while a roller brakes and lights its fuse). On the floor the ball now keeps
##            its own turn in the world and rolls by the ground its own centre covers; in the air it goes with the body.
##   Notice   (hook in foes228.gd) a crew that notices Vesk behind it turned its heads twice a tick, once without a speed limit
##            (up to 2100 deg/s, 36 to 55 degrees in a frame). The crew's own capped turn does it alone now.
## Logger and driver: eanim496_log.gd.
const B355 := preload("res://scripts/level/botmove355/botmove355.gd")
const O696 := preload("res://scripts/level/o696/o696.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-eanim496")

var st := {}                  # bot instance id -> { b, bm, o, q }

func _ready() -> void:
	process_physics_priority = 1200      # after everything that leans or moves the model, before eground328 seats the ball
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _physics_process(dt: float) -> void:
	if dt <= 0.0: return
	var bots := get_tree().get_nodes_in_group("bots")
	for b in bots:
		var ball := b.get("ball") as Node3D
		if ball == null or b.get("model") == null or b.get("dead") == true or not (b is CharacterBody3D): continue
		var id: int = b.get_instance_id()
		var s: Dictionary = st.get(id, {})
		if s.is_empty():
			s = { bm = B355.ball_mesh(ball), o = ball.global_position, q = _turn(ball) }
			if s.bm: st[id] = s
			continue
		if O696.ON and b.react_mass < 2.0 and O696.hidden(b.global_position): s.o = ball.global_position; continue      # o696: nobody sees it roll
		_ball(b, ball, s)
	if st.size() > bots.size():
		var live := {}
		for b in bots: live[b.get_instance_id()] = true
		for id in st.keys(): if not live.has(id): st.erase(id)

## The height of the ball's centre over its floor contact, as drawn: a squashed ball is lower, so it turns further per metre.
## (botmove355's radius reads the mesh's own x axis, which swells and shrinks as a squashed ball rolls over)
static func height(b: Node, bm: MeshInstance3D) -> float:
	var mb: Basis = (b.get("model") as Node3D).global_basis
	var ab: AABB = bm.get_aabb()
	return maxf(ab.size.x, ab.size.z) * 0.5 * (mb.inverse() * bm.global_basis).get_scale().x * mb.y.length()

## the ball's turn in the world, apart from the model's squash (which skews its global basis)
static func _turn(ball: Node3D) -> Quaternion:
	return (ball.get_parent() as Node3D).global_basis.get_rotation_quaternion() * ball.basis.get_rotation_quaternion()

func _ball(b: CharacterBody3D, ball: Node3D, s: Dictionary) -> void:
	var o := ball.global_position
	var mv: Vector3 = o - (s.o as Vector3); mv.y = 0.0
	s.o = o
	var d := mv.length()
	if d < 1.0 and b.is_on_floor():
		var q: Quaternion = s.q
		var r := height(b, s.bm)
		if d > 0.0002 and r > 0.05: q = (Quaternion(Vector3(mv.z, 0, -mv.x) / d, d / r) * q).normalized()
		var pq := (ball.get_parent() as Node3D).global_basis.get_rotation_quaternion()
		ball.basis = Basis(pq.inverse() * q).scaled_local(ball.basis.get_scale())
		s.q = q
	else: s.q = _turn(ball)
