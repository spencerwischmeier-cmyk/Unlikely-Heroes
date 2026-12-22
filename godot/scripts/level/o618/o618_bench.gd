extends SceneTree
## o618's bench (PC renderer, no level): `-s res://scripts/level/o618/o618_bench.gd -- --no-load246 --no-load312 <list>`: a line a look (`sh <file>` or a
## built-in material's switches, from o618_census's every.tsv). Hangs each on a box in turn, waits until it is drawn; prints time and pipelines.
func _init() -> void: _go.call_deferred()
func _go() -> void:
	for p in ["wind225/wind225", "blast393/blast393", "react495/react495", "snd148/snd148"]: load("res://scripts/level/%s.gd" % p).ensure()
	RenderingServer.global_shader_parameter_add("sky429_t", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	var r := Node3D.new(); root.add_child(r); var c := Camera3D.new(); c.position.z = 4.0; r.add_child(c); c.current = true
	var l := DirectionalLight3D.new(); l.shadow_enabled = true; r.add_child(l)
	var b := MeshInstance3D.new(); b.mesh = BoxMesh.new(); r.add_child(b)
	for i in 30: await process_frame
	var n0 := _pipes(); var a := Time.get_ticks_usec(); var n := 0
	var args := OS.get_cmdline_user_args(); var held: Array = []
	for row in FileAccess.get_file_as_string(args[args.size() - 1]).split("\n", false):
		var m: Material
		if row.begins_with("sh "):
			var sh := Shader.new(); sh.code = FileAccess.get_file_as_string(row.substr(3)); m = ShaderMaterial.new(); m.shader = sh
		else: m = load("res://scripts/level/warm500/warm500.gd")._from_key(row)
		var mi := MeshInstance3D.new(); mi.mesh = BoxMesh.new(); mi.material_override = m; mi.scale = Vector3.ONE * 0.2
		mi.position = Vector3(randf() - 0.5, randf() - 0.5, 0); r.add_child(mi); held.append(m); n += 1
		for i in 2: await process_frame
	print("[o618bench] %d looks, %.1f s until drawn, %d pipelines" % [n, (Time.get_ticks_usec() - a) / 1e6, _pipes() - n0])
	quit()
func _pipes() -> int:
	var t := 0
	for c in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]: t += int(Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", "PIPELINE_COMPILATIONS_" + c)))
	return t
