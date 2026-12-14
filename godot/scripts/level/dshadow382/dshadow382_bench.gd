extends SceneTree
## dshadow382 feet/swim bench (test tool), Forward+ on software Vulkan, without the level (the full level runs out of memory
## on lavapipe). The game's sun as main.gd builds it (30 deg up, 4 splits to 160 m, normal bias 1.2, blur 1.5) over a plain
## floor and a flight of 0.18 m steps, with Vesk and a crowd goat standing in their idle pose.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 640x360 \
##     -s res://scripts/level/dshadow382/dshadow382_bench.gd -- --out=/tmp/ds/bench [--atlas=4096] [--bias=0.1] [--nbias=1.2]
##     [--blur=1.5] [--only=vesk,goat,stairs] [--h=4,12,30,60]
## Camera looks straight down at each character from h = 4, 12, 30, 60 m (the cascade in use goes with that depth).
## FEET  three renders per spot: lit, the character hidden, the character with the sun's shadow off. Shadow pixels = floor
##       darker than without the character; body pixels = what the character covers. Prints the gap (cm) between the body
##       and the start of its shadow: 0 = grounded, more = the shadow floats off the feet (peter-panning).
## SWIM  the camera slides sideways in whole-pixel steps over 12 frames; each frame is shifted back and the shadow masks
##       compared: pixels that change = shadow edges crawling while nothing moved.
## MSAA and TAA off (lavapipe's MSAA resolve is flat; TAA would blur the crawl). Saves the lit frames as <out>/<spot>.png.
var args := OS.get_cmdline_user_args()
var out := "/tmp/ds/bench"
var root3: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var chars := {}

func _a(k: String, d := "") -> String:
	for a in args:
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
		if a == k: return "1"
	return d

func _initialize() -> void:
	out = _a("--out", out)
	DirAccess.make_dir_recursive_absolute(out)
	root3 = Node3D.new(); root.add_child(root3)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.6, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.5, 0.55, 0.65); env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env; root3.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_energy = 2.6; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_normal_bias = float(_a("--nbias", "1.2")); sun.shadow_bias = float(_a("--bias", "0.1"))
	sun.shadow_enabled = true; sun.shadow_blur = float(_a("--blur", "1.5")); sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_blend_splits = true      # shadow253
	sun.rotation_degrees = Vector3(-30, 150, 0)
	root3.add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(int(_a("--atlas", "4096")), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	root.msaa_3d = Viewport.MSAA_DISABLED; root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	var floor_m := StandardMaterial3D.new(); floor_m.albedo_color = Color(0.75, 0.72, 0.68); floor_m.roughness = 0.9
	var fl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(400, 0.4, 400); fl.mesh = bm
	fl.material_override = floor_m; fl.position = Vector3(0, -0.2, 0); root3.add_child(fl)
	# steps going up toward -z at x = 20
	for i in 6:
		var st := MeshInstance3D.new(); var sb := BoxMesh.new(); sb.size = Vector3(4, 0.18 * (i + 1), 0.32); st.mesh = sb
		st.material_override = floor_m; st.position = Vector3(20, 0.09 * (i + 1), -0.32 * i); root3.add_child(st)
	chars.vesk = _model(load("res://scripts/hero_pick.gd").model(), Vector3(0, 0, 0), 0.9)
	chars.goat = _model("res://models/citizens/cit_goat.glb", Vector3(-8, 0, 0), 1.0)
	chars.stairs = _model(load("res://scripts/hero_pick.gd").model(), Vector3(20, 0.18 * 3, -0.32 * 2), 0.9)   # on the 3rd step
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 900.0; root3.add_child(cam); cam.current = true
	_run.call_deferred()

func _model(p: String, at: Vector3, sc: float) -> Node3D:
	var h: Node3D = (load(p) as PackedScene).instantiate(); h.scale = Vector3.ONE * sc
	var n := Node3D.new(); n.add_child(h); root3.add_child(n); n.position = at
	var ap: AnimationPlayer = h.find_child("AnimationPlayer", true, false)
	if ap:
		var idle := ""
		for a in ap.get_animation_list(): if String(a).to_lower().contains("idle"): idle = a; break
		if idle != "": ap.play(idle); ap.seek(0.3, true); ap.pause()
	for mi in h.find_children("*", "GeometryInstance3D", true, false): (mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

func _shot() -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _lum(img: Image) -> PackedFloat32Array:
	var w := img.get_width(); var h := img.get_height()
	var o := PackedFloat32Array(); o.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			o[y * w + x] = c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	return o

## body and shadow masks from where the camera is now: lit, character hidden, and both again with the sun's shadow off
func _masks(ch: Node3D) -> Array:
	var lit := await _shot()
	ch.visible = false
	var bare := await _shot()
	sun.shadow_enabled = false
	var bare_ns := await _shot()
	ch.visible = true
	var body_ns := await _shot()
	sun.shadow_enabled = true
	var L := _lum(lit); var B := _lum(bare); var BN := _lum(bare_ns); var N := _lum(body_ns)
	var n := L.size()
	var body := PackedByteArray(); body.resize(n)
	var shad := PackedByteArray(); shad.resize(n)
	for i in n:
		if absf(N[i] - BN[i]) > 0.02: body[i] = 1
		elif L[i] < B[i] * 0.85: shad[i] = 1
	return [lit, body, shad]

func _run() -> void:
	var res: Array = []
	for who in _a("--only", "vesk,goat,stairs").split(","):
		var ch: Node3D = chars[who]
		var foot: Vector3 = ch.global_position
		for h in Array(_a("--h", "4,12,30,60").split(",")).map(func(x): return float(x)):
			cam.global_position = foot + Vector3(0, h, 0)
			cam.look_at(foot, Vector3(0, 0, -1))
			var mk: Array = await _masks(ch)
			var lit: Image = mk[0]; var body: PackedByteArray = mk[1]; var shad: PackedByteArray = mk[2]
			lit.save_png("%s/%s_%d.png" % [out, who, int(h)])
			var w := lit.get_width(); var hh := lit.get_height()
			var px_m: float = 2.0 * h * tan(deg_to_rad(cam.fov) * 0.5) / hh      # metres per pixel at the floor
			var nb := 0; var ns := 0
			for i in w * hh:
				nb += body[i]; ns += shad[i]
			# gap: shortest pixel distance from the body's edge to a shadow pixel
			var gap := INF
			if nb > 0 and ns > 0:
				var R := int(ceil(0.6 / px_m)) + 2
				for y in hh:
					for x in w:
						if body[y * w + x] != 1: continue
						if not ((x > 0 and body[y * w + x - 1] == 0) or (x < w - 1 and body[y * w + x + 1] == 0) or (y > 0 and body[(y - 1) * w + x] == 0) or (y < hh - 1 and body[(y + 1) * w + x] == 0)): continue
						for dy in range(-R, R + 1):
							var yy: int = y + dy
							if yy < 0 or yy >= hh: continue
							for dx in range(-R, R + 1):
								var xx: int = x + dx
								if xx < 0 or xx >= w: continue
								if shad[yy * w + xx] == 1:
									gap = minf(gap, sqrt(float(dx * dx + dy * dy)))
			var line := "FEET\t%s\th=%d\tbody_px=%d\tshadow_px=%d\tpx=%.1fcm\tgap=%s" % [who, int(h), nb, ns, px_m * 100.0,
				"none" if gap == INF else "%.1fcm" % (maxf(0.0, gap - 1.0) * px_m * 100.0)]
			print("[dshadow382-bench] ", line); res.append(line)
			# swim: slide sideways 2 px a frame; the floor shadow (body excluded) shifted back should not change
			var prev := PackedByteArray(); var prevb := PackedByteArray(); var crawl := 0; var edge := 0
			for f in 8:
				cam.global_position = foot + Vector3(0, h, 0) + Vector3(f * 2.0 * px_m, 0, 0)
				var m2: Array = await _masks(ch)
				var bm: PackedByteArray = m2[1]; var sm: PackedByteArray = m2[2]
				if f > 0:
					for y in range(4, hh - 4):
						for x in range(4, w - 6):
							var i := y * w + x; var j := y * w + x + 2      # the floor moved 2 px left
							if bm[i] == 1 or prevb[j] == 1: continue
							if bm[i - 1] == 1 or bm[i + 1] == 1 or prevb[j - 1] == 1 or prevb[j + 1] == 1: continue
							if sm[i] != prev[j]: crawl += 1
							if sm[i] == 1 and sm[i + 1] == 0: edge += 1
				prev = sm; prevb = bm
			var sw := "SWIM\t%s\th=%d\tchanged_px_per_frame=%.1f\tedge_px=%.0f\tratio=%.3f" % [who, int(h), crawl / 7.0, edge / 7.0, float(crawl) / maxf(1.0, float(edge))]
			print("[dshadow382-bench] ", sw); res.append(sw)
	var fo := FileAccess.open(out + "/bench.txt", FileAccess.WRITE); fo.store_string("\n".join(res)); fo.close()
	quit()
