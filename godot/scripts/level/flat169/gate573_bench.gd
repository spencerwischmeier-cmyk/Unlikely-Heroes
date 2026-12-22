extends SceneTree
## gate573 bench (test tool, no level): the hold field from one spot, the view turned in steps, its own drift stopped. The same
## spots on the field are read in every picture: a pattern that stands on the field reads the same each time.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 -s res://scripts/level/flat169/gate573_bench.gd -- --out=<dir>
const G := preload("res://scripts/level/flat169/gate_field.gd")
const YAW := [-24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0]
var out := "/tmp/o/gate"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _run() -> void:
	var w := Node3D.new(); root.add_child(w)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.26, 0.34); we.environment = e; w.add_child(we)
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(10, 4, 0.3); mi.mesh = b; mi.position = Vector3(0, 2, 0); w.add_child(mi)
	var cam := Camera3D.new(); cam.fov = 70.0; w.add_child(cam); cam.current = true
	for fixed: bool in [false, true]:
		var sh := Shader.new(); sh.code = G.code(fixed).replace("TIME", "3.0")     # (its own drift stopped)
		var m := ShaderMaterial.new(); m.shader = sh; mi.material_override = m
		var reads := {}
		for yaw: float in YAW:
			cam.position = Vector3(0, 1.8, 6.5); cam.rotation_degrees = Vector3(yaw * 0.4, yaw, 0)
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.save_png("%s/%s_%+03d.png" % [out, "fixed" if fixed else "old", int(yaw)])
			for x in 13:
				for y in 7:
					var p := Vector3(-3.6 + x * 0.6, 0.6 + y * 0.45, 0.15)
					var s := cam.unproject_position(p) * Vector2(im.get_size()) / root.get_visible_rect().size     # (the project scales its window)
					if not Rect2(4, 4, im.get_width() - 8, im.get_height() - 8).has_point(s) or cam.is_position_behind(p): continue
					var l := 0.0
					for dx in 3: for dy in 3: l += im.get_pixelv(Vector2i(s) + Vector2i(dx - 1, dy - 1)).get_luminance() / 9.0
					(reads.get_or_add(Vector2i(x, y), []) as Array).append(l)
		var spread := 0.0; var n := 0
		for k in reads:
			var r: Array = reads[k]
			if r.size() < 4: continue
			spread += float(r.max()) - float(r.min()); n += 1
		print("[gate573] %s: the same spot changes by %.4f on average as the view turns (%d spots)" % ["fixed" if fixed else "old", spread / maxi(n, 1), n])
	quit()
