extends Node
## move499 probe (dev): `--move499-kick=x,y,z[;x,y,z...]` with --no-title --no-cutscenes --no-bots --no-capture
## --move498-log. Around each spot (on the floor, 1.2-3 m out) Vesk runs in from 16 sides with a jump, a double jump and
## the wall kick as soon as the game offers it. One line per kick (where, off what, how far from the wall he got in
## 0.25 s, what stopped him) and a sum per spot; "NOT MOVING" = he ends up unable to leave (8 ways, a jump each).
var p: CharacterBody3D
var rng := RandomNumberGenerator.new()

func _ready() -> void: _go.call_deferred()

func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, p.collision_mask, [p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(q)

func _solid(at: Vector3) -> bool:
	for up in [0.3, 1.0, 1.5]:
		var q := PhysicsPointQueryParameters3D.new(); q.position = at + Vector3(0, up, 0); q.collision_mask = p.collision_mask; q.exclude = [p.get_rid()]
		if not p.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty(): return true
	return false

func _go() -> void:
	var spots: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--move499-kick="): spots = a.substr(15).split(";")
	await _ticks(1700)
	p = Game.player; rng.seed = 499
	for s in spots:
		var v := s.split_floats(","); var c := Vector3(v[0], v[1], v[2])
		var n := 0; var kicks := 0; var short := 0; var hang := 0; var cling := 0
		for d in 16:
			var a := TAU * d / 16.0; var at := Vector3.INF
			for tr in 6:
				var r := rng.randf_range(1.4, 3.0)
				var h := _ray(c + Vector3(sin(a) * r, 0.7, cos(a) * r), c + Vector3(sin(a) * r, -1.2, cos(a) * r))
				if h.is_empty() or (h.normal as Vector3).y < 0.9: continue
				var f: Vector3 = (h.position as Vector3) + Vector3(0, 0.03, 0)
				if _solid(f) or p.test_move(Transform3D(Basis(), f + Vector3(0, 0.05, 0)), Vector3(0, 0.02, 0)): continue
				at = f; break
			if at == Vector3.INF: continue
			n += 1
			var yaw := atan2(c.x - at.x, c.z - at.z) + rng.randf_range(-0.5, 0.5)
			p.velocity = Vector3.ZERO; p.global_position = at; p.respawn_pos = at; p.ledge_used = false
			p.face_yaw = yaw; Game.cam.yaw = yaw
			await _ticks(30)
			Input.action_press("move_forward"); Input.action_press("jump"); await _ticks(20)
			Input.action_release("jump"); await _ticks(rng.randi_range(10, 24)); Input.action_press("jump"); await _ticks(4); Input.action_release("jump")
			var still := 0
			for k in 220:
				await get_tree().physics_frame
				if p.wall_t > 0.0 and p.jumps >= 2 and p.kick_n == Vector3.ZERO:
					Input.action_press("jump"); await _ticks(2); Input.action_release("jump")
					if p.kick_n == Vector3.ZERO: continue
					Input.action_release("move_forward")
					var wn: Vector3 = p.kick_n; var from := p.global_position
					var by := ""
					for j in 30:
						await get_tree().physics_frame
						for i in p.get_slide_collision_count():
							var col := p.get_slide_collision(i)
							if col.get_normal().dot(wn) < -0.5 and by == "": by = String((col.get_collider() as Node).get_path()).right(60)
					var out := (p.global_position - from).dot(wn)
					kicks += 1
					if out < 0.9: short += 1
					print("[move499] kick at %.1v off %.2v: %.2f m out%s" % [from, wn, out, " SHORT " + by if out < 0.9 else ""])
					Input.action_press("move_forward")
				if not p.grounded and p.velocity.y < -2.0 and p.is_on_wall() and p.get_position_delta().y > p.velocity.y / 120.0 * 0.3: still += 1
			if still > 8: cling += 1; print("[move499] hung %.2f s near %.2v" % [still / 120.0, p.global_position])
			Input.action_release("move_forward"); await _ticks(20)
			var end := p.global_position; var best := 0.0
			for q in 8:
				if best > 1.0: break
				Game.cam.yaw = TAU * q / 8.0; Input.action_press("move_forward"); Input.action_press("jump"); await _ticks(20); Input.action_release("jump"); await _ticks(70)
				best = maxf(best, end.distance_to(p.global_position)); Input.action_release("move_forward")
			if best <= 1.0: hang += 1; print("[move499] NOT MOVING at %.2v" % end)
		print("[move499] spot %s: runs %d, kicks %d, short %d, hung %d, not moving %d" % [s, n, kicks, short, cling, hang])
	get_tree().quit()
