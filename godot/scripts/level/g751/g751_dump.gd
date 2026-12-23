extends Node
## `--g751-dump=<file>` (dev): writes the sky, fog, grade and sun of this moment for g751_bench.gd, `--g751-dump-at` seconds in (default 30).
func _ready() -> void:
	var to := ""; var at := 30.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g751-dump="): to = a.get_slice("=", 1)
		if a.begins_with("--g751-dump-at="): at = float(a.get_slice("=", 1))
	await get_tree().create_timer(at, false).timeout
	for a in OS.get_cmdline_user_args():      # `--g751-stand=x,y,z`: from there
		if a.begins_with("--g751-stand="):
			var q := a.get_slice("=", 1).split_floats(","); var t := 0
			while t < 240: Game.player.global_position = Vector3(q[0], q[1], q[2]); t += 1; await get_tree().process_frame
	var env: Environment = Game.main.env; var sun: DirectionalLight3D = Game.main.sun; var d := { env = {}, sky = {}, sun_color = sun.light_color, sun_energy = sun.light_energy, sun_basis = sun.global_basis }
	for p in env.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_COLOR] and p.name != "background_mode": d.env[p.name] = env.get(p.name)
	var sm: ShaderMaterial = env.sky.sky_material
	for u in sm.shader.get_shader_uniform_list():
		var v = sm.get_shader_parameter(u.name)
		if v != null and not v is Object: d.sky[u.name] = v
	FileAccess.open(to, FileAccess.WRITE).store_string(var_to_str(d))
	print("[g751] light written, Vesk at ", Game.player.global_position, " camera ", get_viewport().get_camera_3d().global_position)
	get_tree().quit()
