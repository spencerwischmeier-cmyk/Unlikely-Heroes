extends SceneTree
## atmos495 dev check: one far plume (atmos495.far_plume) in an empty scene, 75 m from the camera, saved as a still.
## xvfb-run -a godot --path . --rendering-method gl_compatibility -s tools/atmos495/plume_test.gd -- <out.png>
func _initialize() -> void:
	var root := Node3D.new(); get_root().add_child(root)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.7, 0.9)
	env.environment.fog_enabled = true; env.environment.fog_light_color = Color(0.93, 0.84, 0.74); env.environment.fog_density = 0.004
	root.add_child(env)
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 10, float(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 75.0); cam.look_at(Vector3(0, 18, 0)); cam.current = true
	var A := load("res://scripts/level/atmos495/atmos495.gd")
	var e: CPUParticles3D = A.far_plume(Vector3(0, 5, 0), 0, Vector3(0.35, 0, 0.94))
	root.add_child(e)
	if OS.get_cmdline_user_args().size() > 2: pass
	print("quad ", (e.mesh as QuadMesh).size, " curve ", e.scale_amount_curve, " mat ", e.material_override)
	for i in 90: await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
