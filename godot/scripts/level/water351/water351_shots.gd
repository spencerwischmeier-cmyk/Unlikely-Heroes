extends Node
## `--water351-shots=<dir>` (xvfb GL, --no-title --no-bots --no-cutscenes --no-capture): low-angle stills of a few water pieces
## (fixed spots, the same with and without --no-water351), then quits.
const W := preload("res://scripts/level/water351/water351.gd")
var dir := ""
const VIEWS := [
	["plaza_puddle", Vector3(-8.7, 0.0, 25.9), Vector3(2.6, 0.9, 1.6)],
	["docks_crate8", Vector3(61.5, 0.0, 41.9), Vector3(3.0, 1.2, -2.2)],
	["docks_crate12", Vector3(82.1, 4.0, -9.7), Vector3(3.0, 1.2, 2.0)],
	["docks_step", Vector3(78.3, 0.0, 29.3), Vector3(-3.0, 1.4, 2.4)],
	["berth_roof", Vector3(158.1, 0.0, 35.5), Vector3(3.4, 1.6, -3.0)],
	["row_puddle", Vector3(-49.5, 0.0, -113.5), Vector3(2.8, 1.0, 2.0)],
	["row_ring", Vector3(-55.0, 0.0, -131.5), Vector3(3.0, 1.3, 2.4)],
	["garden_channel", Vector3(-76.6, 9.0, -36.5), Vector3(2.4, 1.2, 2.4)],
	["koi_pond", Vector3(-71.5, 9.1, -43.0), Vector3(3.2, 1.5, 3.2)],
	["fountain", Vector3(0.0, 0.9, 28.0), Vector3(5.0, 2.0, 4.0)],
]

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		if W.ON and W.inst != null and W.inst.ready_done and Time.get_ticks_msec() - t0 > 20000: break
		if not await F.frame(self, true): return
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0
	Game.level.add_child(cam)
	DirAccess.make_dir_recursive_absolute(dir)
	var pl = Game.player
	if pl: pl.set_physics_process(false); pl.global_position = Vector3(0, 0.2, 300)
	for v in VIEWS:
		var at: Vector3 = v[1]
		cam.global_position = at + (v[2] as Vector3)
		cam.look_at(at, Vector3.UP)
		cam.make_current()
		for i in 40:
			if not await F.frame(self, true): return
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [dir, v[0]])
		print("[water351-shots] ", v[0])
	get_tree().quit(0)
