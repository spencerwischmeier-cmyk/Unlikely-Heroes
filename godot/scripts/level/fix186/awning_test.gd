extends Node
## fix186 dev test: `--fix186-test` (headless, with --no-title --no-cutscenes --no-bots). Teleports Vesk to the AUNTIE COG'S stall and measures
## jump heights under and over the awning slab: (1) pressed against the counter, (2) on the counter top, (3) rising from the counter at high
## speed so he passes up through the slab, then (4) lands on top of it. Prints PASS or FAIL. Run once with and once with --no-fix186 to compare.
var step := 0
var t := 0.0
var res := {}
var shots := ""                          # `--fix186-shots=<prefix>`: also saves stills of the three moments (run under xvfb, not headless)
var cam: Camera3D
var T := Transform3D()                   # the stall's frame (found from its awning slab)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix186-shots="): shots = a.substr(15)
	_run.call_deferred()

func _wait(sec: float) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, sec, true, true): return

func _tp(p: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO
	await _wait(1.0)

func _shot(nm: String, cam_at: Vector3, look_at: Vector3) -> void:
	if shots == "": return
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	if cam == null:
		cam = Camera3D.new(); cam.fov = 50; get_tree().current_scene.add_child(cam)
	cam.global_position = T * cam_at
	cam.look_at(T * look_at)
	cam.current = true
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shots, nm])
	print("[fix186-test] saved ", shots, "_", nm)

func _jump_apex(v := 9.4) -> float:
	var pl = Game.player
	var y0: float = pl.global_position.y
	pl.velocity.y = v
	var top := y0
	for i in 70:
		await get_tree().physics_frame
		top = maxf(top, pl.global_position.y)
	return top - y0

func _run() -> void:
	await _wait(12.0)
	var pl = Game.player
	Game.input_locked = false
	var fails: Array = []
	var slabs := get_tree().get_nodes_in_group("awning_slab178")
	if slabs.is_empty(): print("[fix186-test] FAIL no awning slabs"); get_tree().quit(1); return
	var sb: Node3D = slabs[0]
	var bs: Basis = sb.global_transform.basis * Basis.from_euler(Vector3(-0.2, 0, 0)).inverse()
	T = Transform3D(bs, sb.global_position - bs * Vector3(0, 2.95, -0.1))
	print("[fix186-test] ", slabs.size(), " slabs; testing the stall at ", T.origin, " yaw ", bs.get_euler().y)
	# 1) on the ground pressed against the counter front (counter front at local z 0.75 -> world z base.z - 0.75; capsule radius 0.38)
	await _tp(T * Vector3(0, 0.05, 1.15))
	res.ground_press = await _jump_apex()
	# 2) standing on the counter top (1.2 m), mid counter (local z 0.1 -> world z base.z - 0.1)
	await _tp(T * Vector3(0, 1.3, 0.1))
	res.counter_grounded = pl.is_on_floor(); res.counter_y = pl.global_position.y
	await _shot("counter_standing", Vector3(4.6, 2.3, 0.6), Vector3(0, 2.3, 0.1))
	res.counter_jump = await _jump_apex()
	# 3) rise through the slab from the counter top, then come down on it
	await _tp(T * Vector3(0, 1.3, 0.1))
	pl.velocity.y = 18.0
	var top := 0.0
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		top = maxf(top, pl.global_position.y)
	res.rise_top = top
	await _wait(1.5)
	res.final_y = pl.global_position.y; res.final_floor = pl.is_on_floor()
	# 4) drop from high above onto the awning
	await _tp(T * Vector3(0, 7.0, 0.4))
	await _wait(1.5)
	res.drop_y = pl.global_position.y; res.drop_floor = pl.is_on_floor()
	await _shot("on_awning", Vector3(5.5, 4.6, 0.8), Vector3(0, 3.6, 0.4))
	# the apex of a jump from the counter, up through the cloth
	await _tp(T * Vector3(0, 1.3, 0.1))
	pl.velocity.y = 9.4
	for i in 17:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _shot("counter_jump_apex", Vector3(4.6, 2.9, 0.6), Vector3(0, 2.9, 0.1))
	if res.ground_press < 1.45: fails.append("jump pressed on the counter only %.2f m" % res.ground_press)
	if res.counter_jump < 1.45: fails.append("jump from the counter top only %.2f m" % res.counter_jump)
	if res.rise_top < T.origin.y + 4.0: fails.append("did not rise through the awning (top %.2f)" % res.rise_top)
	if not res.final_floor or res.final_y < T.origin.y + 2.6: fails.append("did not land on the awning after the rise (y %.2f floor %s)" % [res.final_y, str(res.final_floor)])
	if not res.drop_floor or res.drop_y < T.origin.y + 2.6: fails.append("did not land on the awning dropping from above (y %.2f)" % res.drop_y)
	print("[fix186-test] ", res)
	print("[fix186-test] %s %s" % ["PASS" if fails.is_empty() else "FAIL", "; ".join(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)
