extends Node
## `--wet502-shots=<dir>` (xvfb, --no-title --no-bots --no-cutscenes --no-capture --quality=pc --draw309-pc): stills of puddles of each
## kind (the same places with and without --no-wet502), near and from the player's eye, then quits.
const W := preload("res://scripts/level/water351/water351.gd")
const X := preload("res://scripts/level/wet502/wet502.gd")
const TAKE := { "react": 4, "look64": 4, "row52": 2 }
var dir := ""

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	while W.inst == null or not W.inst.ready_done or (X.inst != null and not X.inst.done): await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(20.0).timeout
	RenderingServer.render_loop_enabled = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0; Game.level.add_child(cam)
	DirAccess.make_dir_recursive_absolute(dir)
	Game.player.set_physics_process(false); Game.player.global_position = Vector3(0, 0.2, 300)
	var by := {}
	for s in W.spots:
		if not by.has(s.src): by[s.src] = []
		by[s.src].append(s)
	for src in TAKE:
		var l: Array = by.get(src, [])
		l.sort_custom(func(a, b): return a.c.x * 7.0 + a.c.z < b.c.x * 7.0 + b.c.z)
		var step: int = maxi(1, l.size() / int(TAKE[src]))
		for k in mini(TAKE[src], l.size()):
			var s: Dictionary = l[k * step]
			for v in [["eye", 4.2, 1.9]]:
				# from the side with the most open air
				var best := Vector3.ZERO; var bd := -1.0
				var sp := (Game.level as Node3D).get_world_3d().direct_space_state
				for i in 12:
					var a := TAU * i / 12.0; var to: Vector3 = s.c + Vector3(cos(a) * v[1], v[2], sin(a) * v[1])
					var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(s.c + Vector3(0, 0.3, 0), to + (to - s.c) * 0.3))
					var d := 99.0 if h.is_empty() else (h.position as Vector3).distance_to(s.c)
					if d > bd + 0.01: bd = d; best = to
				cam.global_position = best; cam.look_at(s.c, Vector3.UP); cam.make_current()
				for i in 4: await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s%d_%s.png" % [dir, src, k, v[0]])
			print("[wet502-shots] %s%d %s at %s" % [src, k, s.kind, (s.c as Vector3).snapped(Vector3.ONE * 0.1)])
	get_tree().quit()
