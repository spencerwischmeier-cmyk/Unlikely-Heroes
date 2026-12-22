extends SceneTree
## g653 (dev only): compares the shadow each saved mesh (g653_dump.gd) really draws on Forward+ with the true one, found by a ray to
## the sun from every pixel. The game's own sun; every piece turned as it stands in the level, on a bare floor, seen from two sides.
##   xvfb-run -a godot --path godot --rendering-method forward_plus -s res://scripts/level/g653/g653_bench.gd -- --quality=pc --in=<dir> --out=<dir> [--ids=a,b,..] [--part=0/3] [--far=<m>] [--bias=] [--normal=]
## Writes <id>_<view>.png (red = light that gets there, green = how far the face turns to the sun, blue = 1 on the piece) and
## <id>_<view>.ray (a byte per pixel: 0 sky, 1 floor lit, 2 floor in shadow, 3 piece lit, 4 piece in shadow). The rays also hit the back of one-sided faces, which the picture leaves out:
## an open shape shows up as a leak or gap even if a lid of another piece covers it in the level (g653_sun.gd tells). g653_judge.py reads them.
var SZ := Vector2i(800, 450)
const ST := 2
var src := ""; var out := ""
func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + k + "="): return a.substr(k.length() + 3)
	return d
func _initialize() -> void: _run.call_deferred()

func _shader(two: bool, piece: bool) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode ambient_light_disabled, specular_disabled, fog_disabled, %s;\nvoid fragment(){ ALBEDO=vec3(1.0); EMISSION=vec3(0.0,0.0,%s); }\nvoid light(){ if(LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += vec3(ATTENUATION, clamp(dot(NORMAL,LIGHT),0.0,1.0), 0.0) * 1.0; }" % ["cull_disabled" if two else "cull_back", "1.0" if piece else "0.0"]
	var m := ShaderMaterial.new(); m.shader = s; return m

func _run() -> void:
	src = _arg("in", ""); out = _arg("out", "/tmp"); DirAccess.make_dir_recursive_absolute(out)
	var far := float(_arg("far", "0")); if far > 0.0: SZ = Vector2i(1600, 900)      # --far=<m>: look from out there
	root.size = SZ; root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new(); mn._build_environment()
	var sun: DirectionalLight3D = mn.sun
	mn.remove_child(sun); w.add_child(sun); sun.directional_shadow_blend_splits = true; sun.light_energy = 1.0; sun.light_color = Color.WHITE
	sun.shadow_bias = float(_arg("bias", str(sun.shadow_bias))); sun.shadow_normal_bias = float(_arg("normal", str(sun.shadow_normal_bias)))
	print("[g653] sun bias %.3f normal %.2f blur %.2f" % [sun.shadow_bias, sun.shadow_normal_bias, sun.shadow_blur])
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK; env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var to_sun := sun.global_basis.z.normalized()
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 70.0
	var fl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(300, 1, 300); fl.mesh = bm; fl.position.y = -0.5; w.add_child(fl); fl.material_override = _shader(false, false)
	var one := _shader(false, true); var both := _shader(true, true)
	var hid := StandardMaterial3D.new(); hid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hid.albedo_color = Color(0, 0, 0, 0)
	var L: Array = JSON.parse_string(FileAccess.get_file_as_string(src + "/list.json"))
	var only := _arg("ids", "").split(",", false); var part := _arg("part", "0/1").split("/")
	var k := 0; var t0 := Time.get_ticks_msec()
	for e in L:
		if not only.is_empty():
			if not only.has(str(int(e.id))): continue
		k += 1
		if k % int(part[1]) != int(part[0]): continue
		var m: ArrayMesh = load("%s/%d.res" % [src, e.id])
		if m == null: continue
		var mi := MeshInstance3D.new(); w.add_child(mi)
		if int(e.cast) == 2: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		var faces := PackedVector3Array()
		var xf: Transform3D = str_to_var(e.xf); xf.origin = Vector3.ZERO
		if absf(xf.basis.determinant()) < 1e-9: xf = Transform3D()
		mi.mesh = m
		for i in m.get_surface_count():
			mi.set_surface_override_material(i, (both if e.two[i] else one) if e.solid[i] else hid)
			if not e.solid[i]: continue
			var a := m.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix = a[Mesh.ARRAY_INDEX]
			if ix == null or ix.is_empty(): for q in v: faces.append(xf * q)
			else: for j in ix: faces.append(xf * v[j])
		if faces.is_empty(): mi.queue_free(); continue
		var lo := Vector3.ONE * INF; var hi := -lo
		for q in faces: lo = lo.min(q); hi = hi.max(q)
		var c := (lo + hi) * 0.5; var up := Vector3(-c.x, -lo.y, -c.z)
		for j in faces.size(): faces[j] += up
		xf.origin = up; mi.transform = xf
		var tm := TriangleMesh.new(); tm.create_from_faces(faces)
		var sz := hi - lo; var r := sz.length() * 0.5
		var ctr := Vector3(0, minf(sz.y * 0.5, 6.0), 0)
		for view in 2:
			var dir := (Vector3(to_sun.x, 0, to_sun.z).normalized().rotated(Vector3.UP, 0.75) + Vector3.UP * 0.45).normalized() if view == 0 else (Vector3(to_sun.x, 0, to_sun.z).normalized().rotated(Vector3.UP, 1.9) + Vector3.UP * 0.35).normalized()
			cam.position = ctr + dir * (far if far > 0.0 else clampf(r * 1.75, 0.9, 14.0)); cam.look_at(ctr)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
			im.save_png("%s/%d_%d.png" % [out, e.id, view])
			var W := SZ.x / ST; var H := SZ.y / ST
			var b := PackedByteArray(); b.resize(W * H)
			var o := cam.position; var vr := root.get_visible_rect().size / Vector2(SZ)
			for y in H:
				for x in W:
					var d := cam.project_ray_normal(Vector2(x * ST + 0.5, y * ST + 0.5) * vr)
					var h := tm.intersect_ray(o, d)
					var p: Vector3; var piece := not h.is_empty()
					if d.y < -0.0001:
						var tf := -o.y / d.y
						if tf < 60.0 + far * 2.0 and (not piece or o.distance_to(h.position) > tf): p = o + d * tf; piece = false
						elif not piece: continue
						else: p = h.position
					elif piece: p = h.position
					else: continue
					var s := tm.intersect_ray(p + to_sun * 0.002, to_sun)
					b[y * W + x] = (3 if piece else 1) + int(not s.is_empty())
			var f := FileAccess.open("%s/%d_%d.ray" % [out, e.id, view], FileAccess.WRITE); f.store_buffer(b); f.close()
		mi.queue_free()
		if k % 60 < int(part[1]): print("[g653] %d, %d s" % [k, (Time.get_ticks_msec() - t0) / 1000])
	print("[g653] done %d in %d s" % [k, (Time.get_ticks_msec() - t0) / 1000]); mn.free(); quit()
