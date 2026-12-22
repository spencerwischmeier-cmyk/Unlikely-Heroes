extends SceneTree
## uv567 bench (test tool, no level): each machine at its real size, as it was (left) and with its fine layer (right).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-method gl_compatibility --resolution 1600x900 -s res://scripts/level/uv567/uv567_bench.gd -- --out=<dir> --no-load246 [--only=freighter_,...]
## (--no-load246: its threaded preload can freeze a no-level script on a machine with few cores. Forward+: add --rendering-driver vulkan)
const I := preload("res://scripts/level/img496/img496.gd")
const U := preload("res://scripts/level/uv567/uv567.gd")
const PROPS := {"freighter_": ["docks/freighter", 17.9, 14.0], "jib_crane_": ["docks/jib_crane", 8.15, 8.0], "airship_": ["docks/airship", 10.2, 12.0],
	"shuttle_": ["panic/shuttle", 7.9, 9.0], "dock_crane_": ["docks/dock_crane", 6.83, 8.0], "smelter_": ["yard/smelter", 6.14, 9.0], "fuel_tanks_": ["docks/fuel_tanks", 2.36, 5.0],
	"truss_": ["docks/truss", 20.0, 14.0], "pipes_": ["docks/pipes", 1.89, 4.0], "tea_house_": ["terrace/tea_house", 4.27, 7.0]}
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var out := "/tmp"; var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	var w := Node3D.new(); root.add_child(w)
	var we := WorldEnvironment.new(); var e := Environment.new(); we.environment = e; w.add_child(we)
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.74, 0.86); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.82, 1.0); e.ambient_light_energy = 0.45
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.6, 0.7, 0.0); sun.light_energy = 1.6; sun.light_color = Color(1.0, 0.9, 0.76); w.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 58.0; cam.far = 400.0; w.add_child(cam); cam.current = true
	var tool: Node = I.new()
	for k in ["grit", "paint", "plate"]: tool._tex[k] = ImageTexture.create_from_image(I.draw(k))
	(tool._tex["plate"] as ImageTexture).get_image().save_png(out + "/plate_tex.png")
	for k: String in PROPS:
		if not only.is_empty() and not only.has(k): continue
		if not ResourceLoader.exists("res://models/%s.glb" % PROPS[k][0]): print("none ", k); continue
		var s: Node3D = (load("res://models/%s.glb" % PROPS[k][0]) as PackedScene).instantiate(); w.add_child(s); s.scale = Vector3.ONE * PROPS[k][1]
		var box := AABB(); var ms := s.find_children("*", "MeshInstance3D", true, false)
		for m: MeshInstance3D in ms: box = m.global_transform * m.get_aabb() if box.size == Vector3.ZERO else box.merge(m.global_transform * m.get_aabb())
		var c := box.get_center(); var d := Vector3(0.62, 0.25, 0.75).normalized()
		cam.position = c + d * (float(PROPS[k][2]) + (box.size * 0.5).dot(d.abs()) * 0.6); cam.look_at(c)
		for side in 2:
			for m: MeshInstance3D in ms:
				for q in m.mesh.get_surface_count():
					var b := m.get_active_material(q) as StandardMaterial3D
					if side and b: print(k, " -> ", I.pick(b, "/x"), " odd: ", I.odd(b)); m.set_surface_override_material(q, tool._copy(b, k, null))
			for i in 5: await process_frame
			root.get_texture().get_image().save_png("%s/%s%d.png" % [out, k, side])
		s.free()
	tool.free(); quit()
