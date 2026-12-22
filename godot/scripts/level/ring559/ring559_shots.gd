extends Node
## `--ring559-shots=<dir>` (xvfb, --no-title --no-bots --no-cutscenes --no-capture --quality=pc --draw309-pc): stills of the side jobs'
## rings, pads and stamps and the turbines' lamp cables, the same views with and without --no-ring559, then quits.
var dir := ""
var _show: Array = []

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(24.0).timeout
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 50.0; cam.far = 2000.0; Game.level.add_child(cam)
	DirAccess.make_dir_recursive_absolute(dir)
	Game.player.set_physics_process(false)
	var J: Node = Game.main.get_node("SideJobs"); var S: Node = null
	for n in Game.main.get_children(): if "tb" in n and "ring_mm" in n: S = n
	var R: Node = null
	for n in Game.main.find_children("*", "", true, false) + Game.level.get_children(): if "gates" in n and "pads" in n and n != J: R = n
	J.set_process(false); J.set_physics_process(false)
	var pad: Vector3 = (J.pads.sprint.node as Node3D).global_position
	var g: Node3D = J.rings[0]; g.visible = true; (J.rings[1] as Node3D).visible = true
	(g.get_child(0) as MeshInstance3D).material_override = J.mats.ring
	var gc := g.global_position; var gz := g.global_basis.z; var gx := g.global_basis.x
	var views := [            # name, what to look at, from where
		["pad", pad + Vector3(0, 0.9, 0), pad + Vector3(1.6, 2.6, 4.2)],
		["pad_near", pad + Vector3(0.7, 0.1, 0.5), pad + Vector3(1.5, 1.1, 2.0)],
		["token", pad + Vector3(0, 2.4, 0), pad + Vector3(0.5, 2.7, 1.6)],
		["gate", gc, gc + gz * 6.0 + gx * 2.0 + Vector3(0, 0.4, 0)],
		["gate_near", gc + gx * 1.7, gc + gx * 1.6 + gz * 1.7 + Vector3(0, 0.5, 0)]]
	if J.plates.size():
		var p: Vector3 = J.plates[0].pos
		views.append(["stamp", p + Vector3(0, 0.15, 0), p + Vector3(1.0, 1.6, 2.2)]); views.append(["arrow", p + Vector3(0, 3.0, 0), p + Vector3(0.9, 3.2, 1.9)])
	if S and S.tb.size():
		var t: Dictionary = S.tb[0]; var n: int = t.pts.size()
		for k in n: t.mm.set_instance_color(k, S.C_ON if k % 6 < 3 else S.C_OFF)
		var a: Vector3 = t.pts[0]; var m: Vector3 = t.pts[mini(4, n - 1)]; var top: Vector3 = t.pts[n - 1]; var out := (a - m); out.y = 0.0; out = out.normalized()
		var side := out.cross(Vector3.UP)
		views.append(["cable", a.lerp(m, 0.5), a.lerp(m, 0.5) + side * 1.3 + out * 0.5 + Vector3(0, 0.9, 0)])
		views.append(["cable_up", Vector3(top.x, a.y + 2.2, top.z), Vector3(top.x, a.y + 2.4, top.z) + out * 1.5 + side * 0.9])
		views.append(["breaker", t.spot, t.spot + side * 5.0 + out * 4.0 + Vector3(0, 3.2, 0)])
	if R and R.pads.is_empty(): R._build(); await get_tree().process_frame         # in play the pads come with free roam
	if R and R.pads.size():
		var q: Vector3 = (R.pads.values()[0].node as Node3D).global_position
		views.append(["city_pad", q + Vector3(0, 0.9, 0), q + Vector3(1.6, 2.4, 4.2)])
	print("[ring559-shots] jobs ", J != null, " sky ", S != null, " runs ", R != null)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ring559-only="): views = views.filter(func(v): return v[0] in a.substr(15).split(","))
	RenderingServer.frame_pre_draw.connect(func():       # the game hides what stands between Vesk and its camera
		for m in J.root.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).layers = 1)
	for v in views:
		RenderingServer.render_loop_enabled = false
		Game.player.global_position = (v[1] as Vector3) + ((v[2] as Vector3) - (v[1] as Vector3)) * Vector3(4, 0, 4) + Vector3(0, 7, 0)
		await get_tree().create_timer(2.0).timeout
		RenderingServer.render_loop_enabled = true
		cam.global_position = v[2]; cam.look_at(v[1], Vector3.UP); cam.make_current()
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, v[0]])
		print("[ring559-shots] ", v[0], " ", v[1])
	get_tree().quit()
