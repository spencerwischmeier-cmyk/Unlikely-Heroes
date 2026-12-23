extends SceneTree
## g937 rail bench (test tool), real Forward+ on software Vulkan, without the level: do the shadows of thin rails break up or crawl?
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 \
##     -s res://scripts/level/g937/g937_bench.gd -- --out=/tmp/l9/bench [--taa] [--atlas=8192] [--soft=3] [--thick=0.05] [--frames=12]
## The game's sun over a pale floor. At each distance stands a rail 1 m up, 12 m long, across the view, and one along it. Points
## along the middle of each shadow are followed on the floor while the camera walks (8 cm a frame), turns (0.5 degrees) and changes its
## field of view (0.5 degrees, a sprint). For each: DEPTH = how dark the shadow is against the floor beside it (0..1), GAPS = share of points under
## a third of that, CRAWL = mean change of a point from one frame to the next, against the depth.
var args := OS.get_cmdline_user_args()
var cam: Camera3D
var sun: DirectionalLight3D
const H := 1.0

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var r := Node3D.new(); root.add_child(r)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.6, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.55, 0.65); env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; we.environment = env; r.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_energy = 1.2; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_normal_bias = 1.2; sun.shadow_enabled = true; sun.shadow_blur = 1.5; sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_blend_splits = true; sun.rotation_degrees = Vector3(-30, 150, 0); r.add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(int(_a("--atlas", "8192")), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(_a("--soft", "3")))
	root.msaa_3d = Viewport.MSAA_DISABLED; root.use_taa = args.has("--taa"); root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_box(r, Vector3(0, -0.2, -80), Vector3(300, 0.4, 400), Color(0.62, 0.6, 0.57))
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 600.0; r.add_child(cam); cam.current = true
	_run.call_deferred(r)

func _box(r: Node3D, at: Vector3, size: Vector3, c: Color) -> Node3D:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; m.mesh = b; m.position = at
	var s := StandardMaterial3D.new(); s.albedo_color = c; s.roughness = 1.0; m.material_override = s; r.add_child(m); return m

func _shot() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _lum(im: Image, p: Vector3) -> float:
	var s := cam.unproject_position(p) - Vector2(0.5, 0.5)
	if s.x < 1 or s.y < 1 or s.x > im.get_width() - 3 or s.y > im.get_height() - 3 or cam.is_position_behind(p): return -1.0
	var i := Vector2i(s.floor()); var f := s - s.floor()
	return lerpf(lerpf(im.get_pixel(i.x, i.y).g, im.get_pixel(i.x + 1, i.y).g, f.x), lerpf(im.get_pixel(i.x, i.y + 1).g, im.get_pixel(i.x + 1, i.y + 1).g, f.x), f.y)

func _run(r: Node3D) -> void:
	var out := _a("--out", "/tmp/l9/bench"); var th := float(_a("--thick", "0.05")); var n := int(_a("--frames", "12"))
	var d := -sun.global_basis.z; var off := d * (H / -d.y)
	if RenderingServer.get_current_rendering_method() != "forward_plus": print("[g937] NOT Forward+ (no Vulkan driver? apt: mesa-vulkan-drivers): these numbers would not count"); quit(1); return
	root.use_taa = args.has("--taa"); root.msaa_3d = Viewport.MSAA_2X if args.has("--msaa") else Viewport.MSAA_DISABLED      # (again: the project's own settings come after _initialize)
	print("[g937] taa %s msaa %d scale mode %d" % [root.use_taa, root.msaa_3d, root.scaling_3d_mode])
	for dist: float in Array(_a("--dist", "8,22,50,100").split(",")).map(func(x): return float(x)):
		for along in [false, true]:
			var dir := Vector3(0, 0, -1) if along else Vector3(1, 0, 0)
			var mid := Vector3(0.0 if not along else 2.0, H, -dist)
			var rail := _box(r, mid, Vector3(th, th, 12.0) if along else Vector3(12.0, th, th), Color(0.3, 0.3, 0.3))
			var pts: Array[Vector3] = []; var side: Array[Vector3] = []
			var across := dir.cross(Vector3.UP)
			for i in 90:
				var p := mid + dir * lerpf(-4.5, 4.5, i / 89.0) + off; p.y = 0.0
				pts.append(p); side.append(p + across * 0.6)
			for move in ["walk", "turn", "fov"]:
				var last: Array = []; var crawl := 0.0; var depth := 0.0; var gaps := 0; var nd := 0; var nc := 0; var all: Array = []
				cam.position = Vector3(0, 3.0, 0); cam.fov = 70.0; cam.look_at(Vector3(off.x * 0.5, 0.0, -dist + off.z * 0.5))
				var b0 := cam.basis
				for f in 6: await _shot()
				for f in n:
					match move:
						"walk": cam.position = Vector3(0, 3.0, -0.08 * f)
						"turn": cam.basis = Basis(Vector3.UP, deg_to_rad(0.5 * f)) * b0
						"fov": cam.fov = 70.0 + 0.5 * f
					var im := await _shot()
					if f == 0: im.save_png("%s_%d_%s.png" % [out, int(dist), "along" if along else "across"])
					var now: Array = []
					for i in pts.size():
						var a := _lum(im, pts[i]); var b := _lum(im, side[i])
						now.append(1.0 - a / b if a >= 0.0 and b > 0.0 else NAN)
					for i in now.size():
						if is_nan(now[i]): continue
						depth += now[i]; nd += 1; all.append(now[i])
						if not last.is_empty() and not is_nan(last[i]): crawl += absf(now[i] - last[i]); nc += 1
					last = now
				depth /= maxi(nd, 1)
				for v in all: if v < depth / 3.0: gaps += 1
				print("[g937] %3d m %-6s %-4s depth %.3f gaps %4.1f%% crawl %4.1f%%" % [int(dist), "along" if along else "across", move, depth, 100.0 * gaps / maxi(nd, 1), 100.0 * crawl / maxi(nc, 1) / maxf(depth, 0.001)])
			rail.free()
	quit()
