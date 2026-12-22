extends Node
## move498 probe (dev): `--move498-drop=x,y,z[;x,y,z...]` with --no-title --no-cutscenes --no-bots --no-capture --move498-log.
## Vesk is dropped at each spot (feet at x,y,z; pick one over the gap), left alone for 1 s, then tries to leave in 8
## directions (stick, a jump at once and one 0.4 s later). One line per try: how he stood after the second (ground or
## hanging, height, fall speed) and how far he got in 2 s; "STUCK" = under 1 m. `--no-move498` for the before.
var p: CharacterBody3D

func _ready() -> void: _go.call_deferred()

func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _go() -> void:
	var spots: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--move498-drop="): spots = a.substr(15).split(";")
	await _ticks(1700)      # the level's own late work (piles, fillers) is done
	p = Game.player
	var stuck := 0; var hung := 0; var n := 0
	for s in spots:
		var v := s.split_floats(",")
		var at := Vector3(v[0], v[1], v[2])
		for d in 8:
			var yaw := TAU * d / 8.0
			p.velocity = Vector3.ZERO; p.global_position = at; p.respawn_pos = at; p.jumps = 0; p.ledge_used = false
			p.face_yaw = yaw; Game.cam.yaw = yaw
			await _ticks(120)
			var was := p.global_position; var g: bool = p.grounded; var vy := p.velocity.y
			Input.action_press("move_forward"); Input.action_press("jump"); await _ticks(20)
			Input.action_release("jump"); await _ticks(28)
			Input.action_press("jump"); await _ticks(20)
			Input.action_release("jump"); await _ticks(172)
			Input.action_release("move_forward")
			var got := Vector2(p.global_position.x - was.x, p.global_position.z - was.z).length()
			n += 1; stuck += int(got < 1.0); hung += int(not g)
			print("[move498] drop %s dir %d: %s at %.2v (fall speed %.1f), then went %.1f m%s" % [s, d * 45, "stands" if g else "HANGS", was, -vy, got, "" if got >= 1.0 else "  STUCK"])
	print("[move498] drops %d: hanging after 1 s %d, stuck %d" % [n, hung, stuck])
	get_tree().quit()
