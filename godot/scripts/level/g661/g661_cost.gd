extends SceneTree
## g661 first-use cost (test tool): the looks the level really has, drawn plain, then changed to g661's one after the other in view,
## as happens some 35 s into the level. How long does the picture stop, and how many pipelines are made?
##   godot --headless --path . --quit-after 6000 -- --no-title --no-bots --no-cutscenes --quality=pc --g661-force --img496-force --g661-test --g661-dump=/tmp/looks   (writes them)
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 320x180 -s res://scripts/level/g661/g661_cost.gd -- --looks=/tmp/looks [--warm]
## --warm: g661's looks go through a small view first, as warm500 does behind the title. For a first launch ever, start with an
## empty XDG_DATA_HOME and XDG_CACHE_HOME (the engine's and the driver's shader caches).
const INFO := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]

func _count() -> Array: return INFO.map(func(i: int) -> int: return RenderingServer.get_rendering_info(i))

func _initialize() -> void: _run.call_deferred()

func _make(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = code
	return m

func _frames(n: int) -> float:       # the longest of the next n, ms
	var worst := 0.0
	for i in n:
		var t := Time.get_ticks_usec(); await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	return worst

func _view(vp: Viewport, at: Vector3) -> Node3D:
	vp.use_taa = true; vp.msaa_3d = Viewport.MSAA_2X
	var n := Node3D.new(); n.position = at; vp.add_child(n)
	var cam := Camera3D.new(); cam.position.z = 6.0; n.add_child(cam); cam.current = true
	return n

func _put(root: Node3D, me: Mesh, m: Material, i: int) -> MeshInstance3D:
	var g := MeshInstance3D.new(); g.mesh = me; g.material_override = m
	var b := me.get_aabb(); var k := 1.0 / maxf(0.01, b.get_longest_axis_size())
	g.scale = Vector3.ONE * k; g.position = Vector3(-3.2 + 1.3 * (i % 6), 1.4 - 1.3 * (i / 6), 0) - b.get_center() * k
	root.add_child(g); return g

func _run() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--looks="): dir = a.get_slice("=", 1)
	load("res://scripts/level/g661/g661.gd").ready_param()
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.4; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.shadow_enabled = true; root.add_child(sun)
	var world := _view(root, Vector3.ZERO)
	var list: Array = str_to_var(FileAccess.get_file_as_string(dir + "/list.txt"))      # [plain text, g661's text]
	var meshes := []; var shown := []; var mats := {}
	for i in list.size():
		meshes.append(load("%s/%d.res" % [dir, i]))
		var p: Material = _make(list[i][0]) if list[i][0] != "" else load("%s/m%d.res" % [dir, i])
		shown.append(_put(world, meshes[i], p, i))
	await _frames(60)
	print("[g661-cost] %d looks, %d shaders; still picture: longest of 60 frames %.0f ms" % [list.size(), _texts(list), await _frames(60)])
	if "--warm" in OS.get_cmdline_user_args():
		var was := _count(); var t := Time.get_ticks_msec()
		var vp := SubViewport.new(); vp.size = Vector2i(96, 96); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
		var far := _view(vp, Vector3(40, -3000, 0)); var longest := 0.0
		for i in list.size():
			var t0 := Time.get_ticks_usec()
			if not mats.has(list[i][1]): mats[list[i][1]] = _make(list[i][1])
			var g := _put(far, meshes[i], mats[list[i][1]], i % 6)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			longest = maxf(longest, ms + await _frames(1)); await _frames(3); g.queue_free()
		vp.queue_free(); var now := _count()
		print("[g661-cost] behind the title: %d ms in all, longest frame %.0f ms, pipelines mesh/surface/draw/special %s" % [Time.get_ticks_msec() - t, longest, _less(now, was)])
		await _frames(60)
	var was := _count(); var o := []
	for i in list.size():
		var t0 := Time.get_ticks_usec()
		if not mats.has(list[i][1]): mats[list[i][1]] = _make(list[i][1])
		shown[i].material_override = mats[list[i][1]]
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		o.append(snappedf(ms + await _frames(1), 1.0)); await _frames(5)
	var sum := 0.0; for x: float in o: sum += x
	print("[g661-cost] in view: frames of the change %s ms, sum %.0f, longest %.0f, pipelines mesh/surface/draw/special %s" % [o, sum, o.max(), _less(_count(), was)])
	await _frames(10); print("[g661-cost] after: longest of 60 frames %.0f ms" % await _frames(60))
	quit()

func _less(a: Array, b: Array) -> Array:
	var o := []; for i in a.size(): o.append(a[i] - b[i])
	return o

func _texts(list: Array) -> int:
	var d := {}; for x: Array in list: d[x[1]] = true
	return d.size()

## the level's looks to `dir`: list.txt, <n>.res (mesh), m<n>.res (a standard material)
static func dump(level: Node, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var G = load("res://scripts/level/g661/g661.gd"); var s: Node = G.new(); var st: Array[Node] = [level]
	while not st.is_empty():
		var n: Node = st.pop_back(); st.append_array(n.get_children()); s._look_at(n)
	var list := []; var n := 0
	for x: Array in s.looks(level):
		var from: Material = null
		for id: int in s._held: if s._held[id] == x[0]: from = instance_from_id(id)
		ResourceSaver.save(x[1].duplicate() if x[1] is ArrayMesh else x[1], "%s/%d.res" % [dir, n])
		if from is ShaderMaterial: list.append([from.shader.code, x[0].shader.code])
		else: list.append(["", x[0].shader.code]); ResourceSaver.save(from, "%s/m%d.res" % [dir, n])
		n += 1
	FileAccess.open(dir + "/list.txt", FileAccess.WRITE).store_string(var_to_str(list)); s.free()
	print("[g661-cost] wrote %d looks" % n)
