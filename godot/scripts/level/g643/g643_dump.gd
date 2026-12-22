extends SceneTree
## g643 (dev only): writes every triangle of the new close-up shapes to a text file, for g643_check.py, which looks for two different
## paints in one plane inside a shape (the level-wide probe, --zfight240-probe, only compares whole pieces with each other):
##   godot --headless --path godot -s res://scripts/level/g643/g643_dump.gd -- --quality=pc --g643-out=<file>
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var path := "/tmp/g643.txt"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g643-out="): path = a.get_slice("=", 1)
	var RL = load("res://scripts/level/routes/routes_look.gd"); var CH = load("res://scripts/level/layout/chaos.gd"); var W = load("res://scripts/level/wire606/wire606.gd"); var M5 = load("res://scripts/level/mat500/mat500.gd")
	var f := FileAccess.open(path, FileAccess.WRITE)
	for k in ["rt_garden_lamp", "rt_flowers_a", "rt_flowers_b", "rt_lantern_gate", "rt_lamp_twin", "rt_flood_mast", "rt_poster_board", "rt_sign_gantry", "res://models/kit/planter.glb"]:
		_put(f, String(k).get_file().get_basename(), [[RL.kit(k).mesh, Transform3D()]])
	for k in ["rubble", "sandbags"]: _put(f, k, [[CH.mesh_of(k), Transform3D()]])
	_put(f, "leaf_small", [[M5.puff(false), Transform3D()]])
	_put(f, "conduit", [[W._conduit(3.4), Transform3D()]]); _put(f, "kerb", [[W._kerb(true), Transform3D()]]); _put(f, "plate", [[W._plate(), Transform3D()]])
	_put(f, "drain", [[W._drain(4.4), Transform3D()], [W._shoe(), Transform3D()]])
	var at := Transform3D(Basis(), Vector3(0, -0.22, 0.3)); _put(f, "wall_lamp", [[W._arm(), Transform3D()], [W._globe(), at], [W._cage(), at], [W._cap(), at]])
	f.close(); quit()

func _put(f: FileAccess, name_: String, parts: Array) -> void:
	var n := 0; var look := 0
	for p in parts:
		var m: Mesh = p[0]
		if m == null: print("[g643] no mesh ", name_); return
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c = a[Mesh.ARRAY_COLOR]
			var ix = a[Mesh.ARRAY_INDEX]
			if ix == null or ix.is_empty(): ix = PackedInt32Array(range(v.size()))
			var mt := m.surface_get_material(s)
			for t in range(0, ix.size(), 3):
				var row := PackedStringArray([name_, str(look), String(mt.resource_name).replace(" ", "_") if mt and mt.resource_name != "" else "-"])
				var col := Color(0, 0, 0)
				for k in 3:
					var q: Vector3 = p[1] * v[ix[t + k]]; row.append("%.6f %.6f %.6f" % [q.x, q.y, q.z])
					if c != null and not c.is_empty(): col += c[ix[t + k]] / 3.0
				row.append("%.3f %.3f %.3f" % [col.r, col.g, col.b]); f.store_line(" ".join(row)); n += 1
			look += 1
	print("[g643] %s: %d surfaces, %d triangles" % [name_, look, n])
