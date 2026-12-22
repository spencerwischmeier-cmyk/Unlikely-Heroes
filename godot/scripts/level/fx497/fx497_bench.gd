extends "res://scripts/level/fx496/fx496_bench.gd"
## fx497 range bench (dev): the fx496 set seen from 20-40 m, every frame drawn (TAA needs its history). The window is a
## crop of a 1080p game frame: 640x360 at a 20.9 degree lens has the same pixels to a metre as 1920x1080 at the game's 58.
##   ... --resolution 640x360 --fixed-fps 60 res://scripts/level/fx497/fx497_bench.tscn -- --fx497-out=/tmp/fx/a
##   [--fx497-dist=20,30,40] [--fx497-kinds=hit,surf,wrench,roller,crate,puff] [--fx497-frames=40] [--fx497-ref] [--fx497-pan=0.25] [--no-fx497]
## `--fx497-ref`: no TAA, drawn at twice the size and averaged down: what the frame should look like. frames go in one strip.
## `--fx497-stack` (headless): three fights at once for 12 s, counts what is alive, on and off in turn.
const RANGE_KINDS := "hit,surf,wrench,roller,crate,puff"

func _ready() -> void:
	super()
	cam.fov = 20.9
	if OS.get_cmdline_user_args().has("--fx497-stack"): cam.fov = 58.0; _stack.call_deferred()

func _run() -> void:
	var out := _arg("--fx497-out", "/tmp/fx/a")
	var ref := OS.get_cmdline_user_args().has("--fx497-ref")
	var n := int(_arg("--fx497-frames", "40"))
	var pan := float(_arg("--fx497-pan", "0"))     # degrees a frame
	var vp := get_viewport()
	vp.use_taa = not ref; vp.msaa_3d = Viewport.MSAA_DISABLED
	if ref: vp.scaling_3d_scale = 2.0
	vp.disable_3d = true
	for i in 60: await get_tree().process_frame
	for d in _arg("--fx497-dist", "20,30,40").split(","):
		cam.global_position = Vector3(1.5, 3.2, float(d)); cam.look_at(Vector3(0, 1.3, 0))
		for kind in _arg("--fx497-kinds", RANGE_KINDS).split(","):
			vp.disable_3d = false
			cam.look_at(Vector3(0, 1.3, 0)); cam.rotate_y(deg_to_rad(-pan * 6.0))
			for i in (2 if ref else 12): await get_tree().process_frame     # the history settles on the empty set
			seed(7)
			await get_tree().physics_frame
			_range(kind)
			var strip := Image.create(640, 360 * (n + 1), false, Image.FORMAT_RGB8)
			for f in n + 1:
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
				strip.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(0, 360 * f))
				if pan != 0.0: cam.rotate_y(deg_to_rad(pan))
				await get_tree().process_frame
			strip.save_png("%s_%s_%s.png" % [out, kind, d])
			vp.disable_3d = true
			for i in 220: await get_tree().process_frame
			if X._cards:
				for s in X._cards.slots: s.node.visible = false
			print("[fx497-bench] %s %s m" % [kind, d])
	get_tree().quit()

func _range(kind: String) -> void:
	var paint := StandardMaterial3D.new(); paint.albedo_color = Color(0.85, 0.6, 0.15)
	match kind:
		"hit": for x in [-2.5, 0.0, 2.5]: FX.hit_sparks(Vector3(x, 1.2, 1.5), Vector3(0, 0, -1), Color(1, 0.8, 0.5), 9); fx59(Vector3(x, 1.2, 1.5))
		"surf": _fire("bolt")
		"wrench": _fire("wrench")
		"roller": _bot(Vector3(0, 0.8, 2), 0.8, paint)
		"crate": FX.explosion(Vector3(0, 0.8, 2), 0.6, [paint])
		"puff": FX.puff(Vector3(-2, 0.2, 2), Color(0.85, 0.75, 0.6)); FX.dust(Vector3(2, 0, 2), 12, 1.5)

## three plaza-sized fights at once, 12 m, 25 m and 38 m from the lens, for 12 s: a lot of everything, the same each round
func _stack() -> void:
	const F := preload("res://scripts/level/fx497/fx497.gd")
	cam.global_position = Vector3(0, 3, 12)
	for on in [false, true]:
		F.ON = on
		var rng := RandomNumberGenerator.new(); rng.seed = 497
		var peak_e := 0; var peak_p := 0; var sum := 0.0; var worst := 0.0; var us := 0; var bursts := 0
		var a := Mark.new(); a.process_priority = -100000; add_child(a)
		var z := Mark.new(); z.process_priority = 100000; add_child(z)
		for f in 720:
			await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for g in 3:
				var o := Vector3(0, 0.8, [0.0, -13.0, -26.0][g])
				var at := o + Vector3(rng.randf_range(-6, 6), rng.randf(), rng.randf_range(-3, 3))
				if rng.randf() < 0.16: FX.hit_sparks(at, Vector3.LEFT); fx59(at)                  # ~10 hits on bots a second
				if rng.randf() < 0.2:                                                             # ~12 on the scenery
					X._frame = -1; _hit(spots[rng.randi() % spots.size()], "bolt", at - o - Vector3(0, 0.8, 0) + Vector3(0, 0, o.z))
				if rng.randf() < 0.012: _bot(at, 0.8, null)                                       # a death every 1.4 s
				if rng.randf() < 0.006: FX.explosion(at, 0.9)
			us += Time.get_ticks_usec() - t0
			var e := 0; var n := 0
			for c in FX.get_children(): if c is CPUParticles3D and c.visible and c.emitting: e += 1; n += c.amount
			peak_e = maxi(peak_e, e); peak_p = maxi(peak_p, n); sum += n; bursts += e
			worst = maxf(worst, (z.at - a.at) / 1000.0)
		a.queue_free(); z.queue_free()
		print("[fx497-stack] %s: particles peak %d mean %.0f | emitters peak %d mean %.0f | spawn calls %.3f ms a frame | worst frame of node time %.2f ms" % ["on " if on else "off", peak_p, sum / 720.0, peak_e, bursts / 720.0, us / 720000.0, worst])
		for i in 300: await get_tree().process_frame
	print("[fx497-stack] ", F.stats)
	get_tree().quit()
