extends Node
## black481 probe (dev, `--black481-probe`; xvfb + gl_compatibility, with --no-dark479): Vesk goes far away (the docks
## haze stops), then he and the lens arrive in the Pier D canyon (dark479's dark1 view). Every few physics frames: the
## frame's mean brightness and Haze_docks' drawn instances read back from its multimesh (transform, colour), so the
## state of each sprite at the moment the frame goes black is printed. `--black481-pf=n` frames (default 240).
## `--black481-exp`: one change at a time on a fresh restart (hide, billboard off, vertex colour off, fades, opaque,
## no texture, look up, lens up / aside, small quad, only alive slots drawn, scissor, cull, preprocess = lifetime).
## `--black481-leave`: then Vesk leaves the docks and a camera 9 m off watches the stopped emitter's slots die.
## `--black481-shot=<prefix>` saves dark frames.
var _a := OS.get_cmdline_user_args()
var cam: Camera3D
const FAR := Vector3(0, 300, 700)
const VESK := Vector3(96, 4.0, 30)
const LENS := Vector3(96, 5.0, 30)
const TGT := Vector3(110, 3, 29)

func _ready() -> void: _run.call_deferred()
func _pf(n: int) -> void:
	for i in n: await get_tree().physics_frame
func _mean() -> float:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(64, 36)
	var t := 0.0
	for y in 36:
		for x in 64:
			var c := img.get_pixel(x, y); t += (c.r + c.g + c.b) / 3.0
	return t / (64.0 * 36.0) * 255.0

func _arg(k: String, d: String) -> String:
	for x in _a: if x.begins_with(k + "="): return x.substr(k.length() + 1)
	return d

## one line per drawn instance: origin, column lengths, colour; flags for NaN / huge / zero
func _dump(g: GeometryInstance3D, tag: String) -> void:
	var rid := g.get_base()
	var n := RenderingServer.multimesh_get_instance_count(rid)
	var buf := RenderingServer.multimesh_get_buffer(rid)
	var stride := buf.size() / maxi(n, 1)
	var vis := RenderingServer.multimesh_get_visible_instances(rid)
	print("[black481] %s instances %d visible %d stride %d bufsize %d emitter %s emitting %s" % [tag, n, vis, stride, buf.size(), g.global_position.snapped(Vector3.ONE * 0.1), g.get("emitting")])
	for i in n:
		var o := i * stride
		var f: Array = []
		for j in stride: f.append(buf[o + j])
		# 3D multimesh transform layout: 3 rows of 4 (basis row + origin component)
		var org := Vector3(f[3], f[7], f[11])
		var c0 := Vector3(f[0], f[4], f[8]); var c1 := Vector3(f[1], f[5], f[9]); var c2 := Vector3(f[2], f[6], f[10])
		var flags := ""
		for v in f:
			if is_nan(v): flags += " NaN"; break
			if is_inf(v) or absf(v) > 1e5: flags += " HUGE"; break
		var col := Color(f[12], f[13], f[14], f[15]) if stride >= 16 else Color()
		var cust := Color(f[16], f[17], f[18], f[19]) if stride >= 20 else Color()
		print("[black481]   #%d org %s |c| %.2f %.2f %.2f dist %.2f col %s cust %s%s" % [i, org.snapped(Vector3.ONE * 0.01), c0.length(), c1.length(), c2.length(), org.distance_to(cam.global_position), col, cust, flags])

func _run() -> void:
	while Game.player == null or Game.level == null: await get_tree().process_frame
	for i in 200: await get_tree().process_frame
	var L: Node = Game.level
	var h := L.get_node_or_null("Env396/Env396Air/Haze_docks") as CPUParticles3D
	print("[black481] renderer %s, haze %s" % [RenderingServer.get_current_rendering_method(), h])
	if h == null: get_tree().quit(); return
	var m := h.material_override as BaseMaterial3D
	print("[black481] haze material: transp %d blend %d shading %d billboard %d fade %d %.1f-%.1f vcol %s tex %s depth_draw %d no_depth %s" % [m.transparency, m.blend_mode, m.shading_mode, m.billboard_mode, m.distance_fade_mode, m.distance_fade_min_distance, m.distance_fade_max_distance, m.vertex_color_use_as_albedo, m.albedo_texture, m.depth_draw_mode, m.no_depth_test])
	print("[black481] haze emitter: amount %d life %.1f pre %.1f local %s fixed_fps %d interp %s draw_order %d box %s" % [h.amount, h.lifetime, h.preprocess, h.local_coords, h.fixed_fps, h.fract_delta, h.draw_order, h.emission_box_extents])
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 70.0; cam.far = 1500.0; L.add_child(cam); cam.current = true
	Game.player.visible = false
	Game.player.set_physics_process(false)
	Game.player.global_position = FAR; cam.global_position = FAR + Vector3(0, 1, 0)
	await _pf(6)
	_dump(h, "far")
	if _a.has("--black481-exp"): await _experiments(h); get_tree().quit(); return
	Game.player.global_position = VESK
	cam.global_position = LENS; cam.look_at(TGT)
	var pf := 0
	var total := int(_arg("--black481-pf", "240"))
	var dark_dumped := 0
	while pf < total:
		await _pf(4); pf += 4
		var mn: float = await _mean()
		var dark := mn < 60.0
		print("[black481] pf %d mean %.1f%s" % [pf, mn, " DARK" if dark else ""])
		if pf <= 8 or (dark and dark_dumped < 3) or (not dark and pf % 40 == 0):
			_dump(h, "pf %d mean %.1f" % [pf, mn])
			if dark: dark_dumped += 1
		if dark and _arg("--black481-shot", "") != "":
			get_viewport().get_texture().get_image().save_png(_arg("--black481-shot", "") + "_pf%d.png" % pf)
	if _a.has("--black481-leave"): await _leave(h)
	get_tree().quit()


## `--black481-exp`: each experiment is a fresh arrival (the haze restarts); dark is checked, one thing is changed, the
## frame is measured, the change is undone and the frame measured again
func _arrive(h: CPUParticles3D) -> float:
	Game.player.global_position = FAR; cam.global_position = FAR + Vector3(0, 1, 0)
	await _pf(6)
	Game.player.global_position = VESK
	cam.global_position = LENS; cam.look_at(TGT)
	await _pf(8)
	return await _mean()

func _active(h: CPUParticles3D) -> int:
	var rid := h.get_base()
	var n := RenderingServer.multimesh_get_instance_count(rid)
	var buf := RenderingServer.multimesh_get_buffer(rid)
	var st := buf.size() / maxi(n, 1)
	var k := 0
	for i in n:
		if Vector3(buf[i * st], buf[i * st + 4], buf[i * st + 8]).length() > 0.0: k += 1
	return k

func _experiments(h: CPUParticles3D) -> void:
	var m := h.material_override as BaseMaterial3D
	var rid := h.get_base()
	var names := ["hide", "billboard_off", "vcol_off", "fade_0.3-1.2", "fade_1.5-5", "opaque", "no_texture", "look_up", "cam_up_3m",
		"small_quad", "visible_instances_active", "inactive_alpha0", "scissor", "cull_disabled_off", "lens_far_from_emitter"]
	for nm in names:
		var a0: float = await _arrive(h)
		var act := _active(h)
		var undo := Callable()
		match nm:
			"hide": h.visible = false; undo = func(): h.visible = true
			"billboard_off": m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED; undo = func(): m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			"vcol_off": m.vertex_color_use_as_albedo = false; undo = func(): m.vertex_color_use_as_albedo = true
			"fade_0.3-1.2": m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 0.3; m.distance_fade_max_distance = 1.2; undo = func(): m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
			"fade_1.5-5": m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 1.5; m.distance_fade_max_distance = 5.0; undo = func(): m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
			"opaque": m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED; undo = func(): m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			"no_texture": var t := m.albedo_texture; m.albedo_texture = null; undo = func(): m.albedo_texture = t
			"look_up": cam.look_at(LENS + Vector3(14, 4, -1)); undo = func(): cam.look_at(TGT)
			"cam_up_3m": cam.global_position = LENS + Vector3(0, 3, 0); cam.look_at(TGT + Vector3(0, 3, 0)); undo = func(): cam.global_position = LENS; cam.look_at(TGT)
			"small_quad": var q := h.mesh; var q2 := QuadMesh.new(); q2.size = Vector2(0.5, 0.5); h.mesh = q2; undo = func(): h.mesh = q
			"visible_instances_active": RenderingServer.multimesh_set_visible_instances(rid, act); undo = func(): RenderingServer.multimesh_set_visible_instances(rid, -1)
			"inactive_alpha0": pass
			"scissor": m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; undo = func(): m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			"cull_disabled_off": m.cull_mode = BaseMaterial3D.CULL_BACK; undo = func(): m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"lens_far_from_emitter": cam.global_position = LENS + Vector3(-6, 0, 0); undo = func(): cam.global_position = LENS
		var a1 := 0.0
		if nm == "inactive_alpha0":
			# every frame, right after the particles' own update, the not-yet-born slots get alpha 0
			for f in 3:
				await get_tree().process_frame
				var n := RenderingServer.multimesh_get_instance_count(rid)
				var buf := RenderingServer.multimesh_get_buffer(rid)
				var st := buf.size() / maxi(n, 1)
				for i in n:
					if Vector3(buf[i * st], buf[i * st + 4], buf[i * st + 8]).length() == 0.0: buf[i * st + 15] = 0.0
				RenderingServer.multimesh_set_buffer(rid, buf)
			a1 = await _mean()
		else:
			await _pf(3)
			a1 = await _mean()
		if undo.is_valid(): undo.call()
		await _pf(3)
		var a2: float = await _mean()
		print("[black481] exp %-26s active %d/%d  arrive %.1f  changed %.1f  undone %.1f" % [nm, act, h.amount, a0, a1, a2])
	# the candidate fix at the cause: preprocess a whole lifetime, so no slot is still unborn after a restart
	h.preprocess = h.lifetime
	var b0: float = await _arrive(h)
	var lo := b0
	for i in 20:
		await _pf(8)
		lo = minf(lo, await _mean())
	print("[black481] exp preprocess=lifetime active %d/%d arrive %.1f darkest over 160 pf %.1f" % [_active(h), h.amount, b0, lo])


## `--black481-leave`: Vesk walks out of the docks haze's area once every slot is alive; the emitter stops where he left
## it and its sprites die one by one. A camera 9 m off looks at where the emitter stopped: mean of the middle of the frame
## every 8 physics frames, and a still at the darkest (`--black481-shot=<prefix>`).
func _leave(h: CPUParticles3D) -> void:
	Game.player.global_position = VESK; cam.global_position = LENS; cam.look_at(TGT)
	await _pf(220)
	var stop := h.global_position
	Game.player.global_position = Vector3(96, 4.0, 90)   # out of the docks rectangle: emitting stops, the emitter stays
	var eye := stop + Vector3(-9, 1.5, 0)
	cam.global_position = eye; cam.look_at(stop)
	var lo := 1e9; var lo_pf := 0; var row := ""
	var pf := 0
	while pf < 960:
		await _pf(40); pf += 40
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var w := img.get_width(); var hh := img.get_height()
		var crop := img.get_region(Rect2i(w * 3 / 8, hh * 3 / 8, w / 4, hh / 4))
		crop.resize(16, 9)
		var t := 0.0
		for y in 9:
			for x in 16:
				var c := crop.get_pixel(x, y); t += (c.r + c.g + c.b) / 3.0
		var mc := t / 144.0 * 255.0
		row += " %d:%.0f(%d)" % [pf, mc, _active(h)]
		if mc < lo:
			lo = mc; lo_pf = pf
			if _arg("--black481-shot", "") != "": img.save_png(_arg("--black481-shot", "") + "_leave.png")
	print("[black481] leave: emitter stopped at %s, emitting %s; centre mean (alive slots) by pf:%s" % [stop.snapped(Vector3.ONE * 0.1), h.emitting, row])
	print("[black481] leave: darkest centre %.1f at pf %d" % [lo, lo_pf])
