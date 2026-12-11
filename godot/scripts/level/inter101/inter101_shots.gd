extends Node
## `--inter101-shots=<prefix>` (xvfb, gl_compatibility, with --no-cutscenes --no-bots): a still of a startled gull flock. Dev helper.
var R: Node3D
var prefix := ""

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for i in 600:
		if not R._gulls.is_empty(): break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var g: Dictionary = R._gulls[0]
	(g.n as Node3D).visible = true
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	var gp: Vector3 = (g.n as Node3D).global_position
	pl.global_position = Vector3(gp.x - 12.0, 0.1, gp.z); pl.velocity = Vector3.ZERO
	var cam := Camera3D.new(); cam.fov = 60; get_parent().add_child(cam); cam.current = true
	for i in 20:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	R._startle(pl.global_position)
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	gp = (g.n as Node3D).global_position
	cam.global_position = gp + Vector3(-9, 2, 9); cam.look_at(gp)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_gulls.png" % prefix)
	get_tree().quit(0)
