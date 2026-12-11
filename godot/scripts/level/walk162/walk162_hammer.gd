extends Node
## walk162 dev spot hammer (`--walk162-hammer=x,y,z;x,y,z --mk-secs=<s per trial, default 6> --mk-trials=<n per spot, default 12>`, with --no-title --no-cutscenes --no-capture --no-bots):
## the beta monkey (random stick, jumps, double jumps, dashes) restarted at each spot again and again, so a spot is hit hard instead of wandered away from.
## Each trial is seeded the same way, so before/after runs compare. Counts falls per spot; the last second of each fall's path is printed with --walk162-trail.
var spots: Array = []
var secs := 4.0
var trials := 12
var ts := 4.0
var rng := RandomNumberGenerator.new()
var base_hz := int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120))
var spec := ""
var seed_off := 0   # --mk-seed=<n>: a different set of trials (falls192 compares 3 seeds)
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mk-secs="): secs = float(a.substr(10))
		elif a.begins_with("--mk-seed="): seed_off = int(a.substr(10))
		elif a.begins_with("--mk-trials="): trials = int(a.substr(12))
	for s in spec.split(";"):
		var v := s.split_floats(",")
		if v.size() >= 3: spots.append(Vector3(v[0], v[1], v[2]))
	_go.call_deferred()
func _hold(a: String, on: bool) -> void:
	if on and not Input.is_action_pressed(a): Input.action_press(a)
	elif not on and Input.is_action_pressed(a): Input.action_release(a)
func _go() -> void:
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for i in 240:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var p: CharacterBody3D = Game.player
	if spec == "cps":   # falls192: every real checkpoint (--walk162-hammer=cps), each one as it respawns Vesk
		spots.clear()
		for c in Game.level.checkpoints:
			spots.append(c.pos); print("[hammer] cp ", spots.size() - 1, " ", c.pos)
	Game.input_locked = false
	Engine.time_scale = ts
	Engine.physics_ticks_per_second = roundi(base_hz * ts)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(ts * 6.0))
	var gdt := 1.0 / base_hz
	var total := 0
	for sp in spots:
		var falls := 0; var local := 0; var info: Array = []
		for tr in trials:
			rng.seed = 7000 + seed_off * 1000 + tr
			var yaw := rng.randf_range(0.0, TAU)
			p.global_position = sp; p.velocity = Vector3.ZERO; p.respawn_pos = sp; p.face_yaw = yaw; Game.cam.yaw = yaw
			for i in 10:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			var t := 0.0; var hold_t := 0.0; var jump_t := 0.0
			var trail: Array = []
			var fell := false
			var lastfl: Vector3 = sp
			while t < secs and not fell:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
				t += gdt
				if Game.combat: Game.combat.hull = Game.combat.max_hull
				if p.is_on_floor(): lastfl = p.global_position
				trail.append([t, p.global_position, p.velocity])
				if trail.size() > 480: trail.pop_front()
				hold_t -= gdt
				if hold_t <= 0.0:
					hold_t = rng.randf_range(0.3, 1.6)
					Game.cam.yaw += rng.randf_range(-2.4, 2.4)
					_hold("move_forward", rng.randf() < 0.85); _hold("move_left", rng.randf() < 0.2); _hold("move_right", rng.randf() < 0.2)
					_hold("dash", false)
					if rng.randf() < 0.15: Input.action_press("dash")
				jump_t -= gdt
				if jump_t <= 0.0:
					jump_t = rng.randf_range(0.25, 1.4)
					_hold("jump", false)
					if rng.randf() < 0.5: Input.action_press("jump")
				elif Input.is_action_pressed("jump") and rng.randf() < 0.04: Input.action_release("jump")
				if p.global_position.y < minf(sp.y, 0.0) - 6.0 and p.velocity.y < -12.0 or p.global_position.y < -25.0:
					fell = true
			if fell:
				falls += 1
				var near := Vector2(lastfl.x - sp.x, lastfl.z - sp.z).length() < 6.0
				if near: local += 1
				info.append("trial %d last floor %s %s" % [tr, lastfl.snapped(Vector3(.1, .1, .1)), "LOCAL" if near else "(far)"])
				if OS.get_cmdline_user_args().has("--walk162-trail"):
					for e in trail.slice(maxi(0, trail.size() - 240), trail.size(), 12): print("[hammer]    t%.2f %s v %s" % [e[0], (e[1] as Vector3).snapped(Vector3(.1, .1, .1)), (e[2] as Vector3).snapped(Vector3(.1, .1, .1))])
		print("[hammer] spot ", sp, " falls ", falls, " local ", local, " of ", trials)
		for s in info: print("[hammer]   ", s)
		total += local
	for a in ["move_forward", "move_left", "move_right", "dash", "jump"]: _hold(a, false)
	print("[hammer] TOTAL local falls ", total, " of ", spots.size() * trials)
	Engine.time_scale = 1.0
	get_tree().quit()
