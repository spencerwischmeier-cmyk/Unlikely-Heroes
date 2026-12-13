extends Node
## melee330 human-like wrench fighter (`--melee330-bot`, with --no-title --no-cutscenes --enemy-test=zone --story-from=<zone>
## --et-god, no --et-bot). Plays the way a player mashes the wrench: closes on the nearest bot to a random stopping range,
## strafes a little, starts swings at 2-4.6 m (some too early, some too late), mashes at 0.3-0.8 s intervals with a
## reaction delay on each new target, turns the camera toward the fight, and between bots hits the nearest crate or prop.
## Presses go through player.melee_buf exactly as a press would (so they keep the buffer / cool-down rules).

var p
var t := 0.0
var rng := RandomNumberGenerator.new()
var target: Node3D = null
var stand := 2.4
var react := 0.0
var next_press := 0.0
var strafe := 1.0
var strafe_t := 0.0
var retarget := 0.0
var prop_swings := 0

func _ready() -> void:
	process_physics_priority = -1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 330
	for a in OS.get_cmdline_user_args(): if a.begins_with("--melee330-seed="): rng.seed = int(a.get_slice("=", 1))

func _hold(a: String, v: float) -> void:
	if v > 0.05: Input.action_press(a, v)
	elif Input.is_action_pressed(a): Input.action_release(a)

func _pick() -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	var pp: Vector3 = p.global_position
	for b in get_tree().get_nodes_in_group("targets"):
		if not is_instance_valid(b) or b.dead or b.is_in_group("switches") or b.is_in_group("crate") or b.is_in_group("boss"): continue
		var d := Vector2(b.global_position.x - pp.x, b.global_position.z - pp.z).length()
		if absf(b.center().y - pp.y - 0.8) > 4.5: continue
		if d < bd: bd = d; best = b
	if best == null:
		# a prop to try the wrench on (crates, big or small), nearer than 14 m
		for b in get_tree().get_nodes_in_group("crate"):
			if not is_instance_valid(b) or b.dead: continue
			var d := Vector2(b.global_position.x - pp.x, b.global_position.z - pp.z).length()
			if absf(b.center().y - pp.y - 0.8) > 2.0 or d > 14.0: continue
			if d < bd: bd = d; best = b
	return best

func _physics_process(dt: float) -> void:
	t += dt
	if Game.player == null or Game.cam == null: return
	p = Game.player
	if Game.input_locked: return
	retarget -= dt; strafe_t -= dt
	if target == null or not is_instance_valid(target) or target.dead or retarget <= 0.0:
		var nt := _pick()
		if nt != target:
			react = rng.randf_range(0.12, 0.35)
			stand = rng.randf_range(1.6, 3.0)
		target = nt
		retarget = rng.randf_range(0.6, 1.6)
	if strafe_t <= 0.0: strafe = -strafe if rng.randf() < 0.5 else strafe; strafe_t = rng.randf_range(0.6, 1.8)
	if target == null:
		for a in ["move_forward", "move_back", "move_left", "move_right"]: _hold(a, 0.0)
		return
	var pp: Vector3 = p.global_position
	var to: Vector3 = target.global_position - pp
	to.y = 0
	var dist := to.length()
	var dir := to / maxf(dist, 0.01)
	# camera follows the fight
	var want_yaw := atan2(dir.x, dir.z)
	Game.cam.yaw = lerp_angle(Game.cam.yaw, want_yaw, minf(1.0, 2.2 * dt))
	var yaw: float = Game.cam.yaw
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(-cos(yaw), 0, sin(yaw))
	var move := Vector3.ZERO
	if dist > stand: move = dir
	elif dist < stand - 0.9: move = -dir * 0.6
	var side := Vector3(-dir.z, 0, dir.x) * strafe * 0.45
	if dist < 6.0: move += side
	if p.melee_t > 0.0: move *= 0.3
	_hold("move_forward", maxf(move.dot(fwd), 0.0)); _hold("move_back", maxf(-move.dot(fwd), 0.0))
	_hold("move_right", maxf(move.dot(right), 0.0)); _hold("move_left", maxf(-move.dot(right), 0.0))
	# swings
	react -= dt
	var range_ok := dist < (rng.randf_range(3.0, 4.6) if rng.randf() < 0.1 else 3.1)
	if target.is_in_group("crate"): range_ok = dist < 2.4
	if react <= 0.0 and range_ok and t >= next_press:
		p.melee_buf = 0.35
		next_press = t + rng.randf_range(0.3, 0.8)
		if target.is_in_group("crate"): prop_swings += 1
