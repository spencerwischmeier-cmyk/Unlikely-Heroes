extends Node
## `--pond505-shots=<dir>` (xvfb, --no-title --no-bots --no-cutscenes --no-capture --quality=pc --draw309-pc): stills of the plaza
## fountain's pool, the same views with and without --no-pond505, then quits.
const C := Vector3(0, 0, 28)
const VIEWS := [["edge", Vector3(5.0, 2.1, 29.2), Vector3(2.9, 0.8, 28.0)], ["low", Vector3(4.6, 1.35, 31.0), Vector3(1.6, 0.9, 30.4)],
	["down", Vector3(3.6, 2.6, 30.6), Vector3(2.0, 0.9, 30.2)], ["player", Vector3(7.5, 2.4, 33.5), Vector3(0.6, 1.2, 28.6)],
	["wide", Vector3(9.5, 4.5, 24.0), Vector3(0, 1.6, 28)], ["basin", Vector3(2.8, 4.0, 24.4), Vector3(1.0, 1.8, 26.6)]]
var dir := ""

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(24.0).timeout
	RenderingServer.render_loop_enabled = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0; Game.level.add_child(cam)
	DirAccess.make_dir_recursive_absolute(dir)
	Game.player.set_physics_process(false); Game.player.global_position = Vector3(0, 0.2, 300)
	for v in VIEWS:
		cam.global_position = v[1]; cam.look_at(v[2], Vector3.UP); cam.make_current()
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, v[0]])
	get_tree().quit()
