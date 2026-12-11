extends Node
## fall2: the "beta monkey" spot test. `--fall2-monkey --no-bots --mk-secs=300 --mk-god --mk-place=x,y,z,yaw,pitch`
## puts Vesk at a spot and mashes random input (random stick direction, jumps, double jumps, dashes) for
## mk-secs game seconds (the game is sped up by --mk-ts=<n>, default 4), counting falls off the world.
## Prints "[monkey] falls N" with where each one started. No --mk-tour: he is never walked anywhere; after a fall he
## simply respawns and carries on, so the count is how often that spot and its respawn drop him.
var secs := 300.0
var god := false
var place := Vector3.ZERO
var yaw := 0.0
var has_place := false
var ts := 4.0
var t := 0.0
var falls := 0
var last_ground := Vector3.ZERO
var ground_log: Array = []
var fall_at: Array = []
var rng := RandomNumberGenerator.new()
var hold_t := 0.0
var jump_t := 0.0
var started := false
var base_hz := int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120))

func _ready() -> void:
	rng.seed = 12345
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mk-secs="): secs = float(a.substr(10))
		elif a == "--mk-god": god = true
		elif a.begins_with("--mk-ts="): ts = float(a.substr(8))
		elif a.begins_with("--mk-place="):
			var v := a.substr(11).split_floats(",")
			if v.size() >= 3:
				place = Vector3(v[0], v[1], v[2]); has_place = true
				if v.size() >= 4: yaw = deg_to_rad(v[3])
	_go.call_deferred()

func _go() -> void:
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for i in 240:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var p: CharacterBody3D = Game.player
	Game.input_locked = false
	if has_place:
		p.global_position = place; p.velocity = Vector3.ZERO; p.respawn_pos = place
		p.face_yaw = yaw; Game.cam.yaw = yaw
	Game.player_fell.connect(func():
		falls += 1; fall_at.append([snappedf(t, 0.1), last_ground]))
	Engine.time_scale = ts
	Engine.physics_ticks_per_second = roundi(base_hz * ts)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(ts * 6.0))
	started = true

func _hold(a: String, on: bool) -> void:
	if on and not Input.is_action_pressed(a): Input.action_press(a)
	elif not on and Input.is_action_pressed(a): Input.action_release(a)

func _physics_process(dt: float) -> void:
	if not started: return
	var game_dt := 1.0 / base_hz
	t += game_dt
	var p: CharacterBody3D = Game.player
	if god and Game.combat: Game.combat.hull = Game.combat.max_hull
	if p.is_on_floor(): last_ground = p.global_position
	hold_t -= game_dt
	if hold_t <= 0.0:
		hold_t = rng.randf_range(0.3, 1.6)
		Game.cam.yaw += rng.randf_range(-2.4, 2.4)
		_hold("move_forward", rng.randf() < 0.85)
		_hold("move_left", rng.randf() < 0.2)
		_hold("move_right", rng.randf() < 0.2)
		_hold("dash", false)
		if rng.randf() < 0.15: Input.action_press("dash")
	jump_t -= game_dt
	if jump_t <= 0.0:
		jump_t = rng.randf_range(0.25, 1.4)
		_hold("jump", false)
		if rng.randf() < 0.5: Input.action_press("jump")
	elif jump_t < jump_t + 1.0 and Input.is_action_pressed("jump") and rng.randf() < 0.04: Input.action_release("jump")
	if t >= secs:
		started = false
		Engine.time_scale = 1.0
		print("[monkey] falls %d in %.0f s" % [falls, t])
		for f in fall_at: print("[monkey]   fall at t=%s from %s" % [f[0], f[1]])
		get_tree().quit()
