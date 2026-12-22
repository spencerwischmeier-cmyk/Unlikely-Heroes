extends Node
## room615 dev stills: `--room615-shots=<prefix>` (with or without `--no-room615`, for before and after). Once the level has
## settled, a camera 3 m out from each window room615 changes (6 m for the gantry cab, which is 14 m up), a little to one side so
## the room's depth shows, saves <prefix>_<name>.png at the window size, prints where, and quits.
## Each line has the frame's draw calls and objects. The windows: env361's window batches (their instance transforms, kept as meta), the ticket booth's and the gantry's copies.
const PANES := { "Route_cableway_rt_ticket_booth": [Vector3(0, 1.49, 0.48), 3.0], "Yard_yd_goliath": [Vector3(7.25, 19.0, 1.24), 7.0] }
var prefix := ""
var t := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room615-shots="): prefix = a.substr(16)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	get_viewport().disable_3d = true
	await _frames(int(OS.get_environment("ROOM615_WARM")) if OS.get_environment("ROOM615_WARM") != "" else 330)
	get_viewport().disable_3d = false
	var L: Node = Game.level
	var views: Array = []      # [name, centre, outward normal, distance]
	var per := {}
	for mi in L.find_children("E361_win_*", "MultiMeshInstance3D", true, false):
		var host := String(mi.get_parent().name)
		var kept = mi.get_meta("xforms") if mi.has_meta("xforms") else []
		for i in (kept as Array).size():
			var k := "%s_%s" % [host, String(mi.name).trim_prefix("E361_")]
			per[k] = int(per.get(k, 0)) + 1
			if per[k] > 2: break
			var xf: Transform3D = (mi as Node3D).global_transform * (kept[i] as Transform3D)
			views.append(["%s_%d" % [k, i], xf.origin, xf.basis.z.normalized(), 3.0])
	for g in L.find_children("*", "MultiMeshInstance3D", true, false):
		if not PANES.has(String(g.name)): continue
		var mm := (g as MultiMeshInstance3D).multimesh
		for i in mini(mm.instance_count, 2):
			var xf: Transform3D = (g as Node3D).global_transform * mm.get_instance_transform(i)
			views.append(["%s_%d" % [g.name, i], xf * (PANES[String(g.name)][0] as Vector3), xf.basis.z.normalized(), PANES[String(g.name)][1]])
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 50.0; cam.far = 1500.0; L.add_child(cam); cam.current = true
	Game.player.visible = false
	for v in views:
		if FileAccess.file_exists("%s_%s.png" % [prefix, v[0]]): continue      # (a run cut short goes on where it stopped)
		var n: Vector3 = v[2]
		var r := Vector3.UP.cross(n).normalized()
		cam.global_position = (v[1] as Vector3) + n * float(v[3]) + r * float(v[3]) * 0.35 + Vector3.UP * 0.2
		cam.look_at(v[1])
		await _frames(30)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, v[0]])
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		print("[room615-shot] %s: window at %s facing %s, %d draws, %d objects" % [v[0], (v[1] as Vector3).snapped(Vector3.ONE * 0.1), n.snapped(Vector3.ONE * 0.01), dc, ob])
	get_tree().quit()
