extends Node
## react495 dev checks (with --no-title --no-bots --no-cutscenes --no-capture --save=<x>), quits when done:
##   `--react495-test` (headless): the shaders carry the touch push; Vesk's body, a landing, a dash and a shot reach them; each kind of
##       hanging thing swings when a shot passes through it, stays under its cap and comes back to rest where it was;
##       nothing has a collider.
##   `--react495-shots=<prefix>` (xvfb, gl_compatibility, --fixed-fps 30, --draw309-pc): pairs of stills, still / answering.
##   `--react495-cost`: the pass's own script time a frame, idle, running through the gardens and under rapid fire.
const F := preload("res://scripts/level/flake265/flake265.gd")
var R: Node
var L: Node
var _fails := 0
var _prefix := ""

func _check(n: String, ok: bool) -> void:
	print("[react495-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--react495-shots="): _prefix = a.substr(17)
	if _prefix != "": get_viewport().disable_3d = true       # software GL draws a frame a second: only the frames that are saved are drawn
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return

var _gt := 0.0
func _process(dt: float) -> void: _gt += dt
## game seconds (flake277: frames run at any speed headless)
func _secs(t: float) -> void:
	var t0 := _gt
	while _gt - t0 < t:
		if not await F.frame(self): return

func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	L = get_parent(); R = L.get_node_or_null("React495")
	if R == null and _prefix == "":
		print("[react495-test] FAIL react495 is off"); get_tree().quit(1); return
	for i in 6000:
		if R == null and i > 700: break
		if R != null and R.stats.ready: break
		if not await F.frame(self): return
	await _frames(30)
	if _prefix != "": await _shots()
	elif OS.get_cmdline_user_args().has("--react495-cost"): await _cost()
	else: await _test()
	get_tree().quit(1 if _fails > 0 else 0)

func _hold(p: Vector3) -> void:
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	Game.cam.snap(pl)

func _test() -> void:
	var pl = Game.player
	print("[react495-test] ", R.stats, " ", R.patched)
	for f in ["leaf_clump", "grass_tuft", "garden_foliage", "terrace_cloth", "life144", "life147", "route_pennant", "mast_flag"]:
		var n := int(R.patched.get(f, 0))
		if f == "garden_foliage" and n == 0: n = int(preload("res://scripts/level/i659/i659.gd")._shaders.has("g636"))      # g636's plants took their place; i659 gives those the push
		_check("touch: %s shaders patched" % f, n > 0)
	_check("no wind225 shader text failed", (load("res://scripts/level/wind225/wind225.gd").failed as Dictionary).is_empty())
	_check("no collider in the pass", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	# body, landing, dash
	var home: Vector3 = pl.global_position
	pl.velocity = Vector3(8, 0, 0); pl.set_physics_process(false); Game.input_locked = true
	await _secs(0.5)
	_check("body: pushes %.2f m and leans" % R.body_amp, R.body_amp > 0.2 and R._lean.x > 0.05)
	pl.velocity = Vector3.ZERO
	var n0: int = R.stats.pulses
	pl.grounded = false; pl.velocity = Vector3(0, -14, 0)
	await _frames(3)
	pl.grounded = true; pl.velocity = Vector3.ZERO
	await _frames(3)
	_check("landing: a pulse", R.stats.pulses > n0)
	n0 = R.stats.pulses
	pl.velocity = Vector3(20, 0, 0); pl.dash_t = 0.2
	await _frames(2)
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
	_check("dash: a pulse", R.stats.pulses > n0)
	await _secs(1.4)
	_check("pulses die away", R.pulses.all(func(s): return float(s.age) >= R.PULSE_LIFE))
	# one of each hanging kind
	var kinds := {}
	for e in R.things: kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
	print("[react495-test] things ", kinds)
	for k in ["goods", "washing", "load", "chime", "kite", "flag", "sock", "cups"]:
		_check("found: %s (%d)" % [k, int(kinds.get(k, 0))], int(kinds.get(k, 0)) > 0)
		var e = null
		for x in R.things: if x.kind == k: e = x; break
		if e == null: continue
		_hold(R._low(e) + Vector3(6, 0, 0))
		await _secs(0.6)
		var c: Vector3 = R._low(e)
		# a real pellet through combat's own list, from 2.5 m off. The market is busy and a townsfolk or a post can stop one shot,
		# so a side whose line is blocked (or a shot that never arrived) is reported and the next side is tried
		var peak := 0.0
		for side: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]:
			var from := c + side * 2.5
			var hit := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, c))
			if not hit.is_empty() and (hit.position as Vector3).distance_to(c) > float(e.r) * 0.8: print("[react495-test] %s: side %s blocked by %s" % [k, side, hit.collider]); continue
			var nd := Node3D.new(); L.add_child(nd); nd.global_position = from
			Game.combat.bolts.append({ node = nd, vel = side * -75.0, life = 0.5, dmg = 0.1, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = from })
			var t0 := _gt
			while _gt - t0 < 1.0:
				await _frames(1)
				peak = maxf(peak, (e.a as Vector2).length() if k != "cups" else (e.v as Vector2).length())
			if peak > 0.012: break
			print("[react495-test] %s: the shot from %s never arrived" % [k, side])
		_check("%s: a shot swings it (peak %.3f, cap %.2f)" % [k, peak, e.cap], peak > 0.012 and peak <= float(e.cap) + 0.001)
		var t1 := _gt
		while _gt - t1 < 12.0:
			if not e.live: break
			await _frames(1)
		_check("%s: comes back to rest" % k, not e.live and (e.a as Vector2) == Vector2.ZERO)
	_hold(home)
	print("[react495-test] ", R.stats, " kicked ", R.kicked_kinds)
	print("[react495-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)

func _cost() -> void:
	var pl = Game.player
	for w in [["idle", 0], ["running in the gardens", 1], ["rapid fire in the market", 2]]:
		var e = null
		for x in R.things: if x.kind == "goods": e = x; break
		var c: Vector3 = Vector3(-72, 9.0, -50) if int(w[1]) == 1 else (R._low(e) + Vector3(5, 0, 0) if e else pl.global_position)
		_hold(c); await _frames(60)
		var us: Array = []
		for i in 600:
			if int(w[1]) == 1:
				pl.velocity = Vector3(8.4, 0, 0).rotated(Vector3.UP, i * 0.01); pl.global_position = c + Vector3(sin(i * 0.02) * 8, 0, cos(i * 0.02) * 8)
			elif int(w[1]) == 2 and i % 6 == 0:
				var nd := Node3D.new(); L.add_child(nd); nd.global_position = c + Vector3(0, randf_range(-1, 1), randf_range(-3, 3))
				Game.combat.bolts.append({ node = nd, vel = Vector3(-75, 0, 0), life = 0.4, dmg = 0.1, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
			await _frames(1)
			us.append(R.us)
		us.sort()
		print("[react495-cost] %s: mean %.0f us, median %d, p99 %d" % [w[0], us.reduce(func(a, b): return a + b, 0) / float(us.size()), us[300], us[594]])

# ------------------------------------------------------------------ stills
var cam: Camera3D
func _save(tag: String) -> void:
	get_viewport().disable_3d = false
	get_tree().paused = true                    # the pose holds while the picture is drawn (this node keeps running)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
	img.save_png("%s_%s.png" % [_prefix, tag])
	get_tree().paused = false
	get_viewport().disable_3d = true

func _look(at: Vector3, off: Vector3) -> void:
	cam.global_position = at + off; cam.look_at(at)

## the spot of `kind` near `about` with the most others of its kind round it at walking height
func _busy(kind: int, rect: Rect2) -> Vector3:
	var best := Vector3.INF; var bn := 0
	var ids: Array = []
	for i in R._sp.size():
		if R._sk[i] == kind and rect.has_point(Vector2(R._sp[i].x, R._sp[i].z)): ids.append(i)
	for i in ids:
		var n := 0
		for j in ids: if R._sp[i].distance_squared_to(R._sp[j]) < 2.6: n += 1
		if n > bn: bn = n; best = R._sp[i]
	print("[react495-shots] busiest ", kind, " ", best, " with ", bn, " of ", ids.size())
	return best

func _shots() -> void:
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): (cl as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 50.0; L.add_child(cam)
	var pl = Game.player
	print("[react495-shots] ", R.stats, " ", R.patched)
	# 1 a bed: empty, then with him standing in it, then just after he has run through
	var bed := _busy(0, Rect2(-120, -110, 90, 100))
	var q := PhysicsRayQueryParameters3D.create(bed + Vector3(0, 3, 0), bed + Vector3(0, -4, 0), 1)
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	var fl: Vector3 = bed if h.is_empty() else h.position
	_hold(fl + Vector3(14, 0, 0)); cam.current = true; _look(bed, Vector3(2.4, 2.6, 2.6)); await _frames(60)
	await _save("bed_1_before")
	_hold(fl); pl.visible = true; cam.current = true; pl.velocity = Vector3(8, 0, 0); await _frames(20)
	if "model" in pl: pl.model.visible = false
	await _save("bed_2_body")
	if "model" in pl: pl.model.visible = true
	await _save("bed_3_body_vesk"); pl.velocity = Vector3.ZERO
	# 2 the goods under a stall, and a chime
	for k in ["goods", "chime", "flag"]:
		var e = null
		for x in R.things: if x.kind == k: e = x; break
		if e == null: continue
		var c: Vector3 = R._low(e)
		_hold(c + Vector3(5, -2, 5)); cam.current = true; _look(c, Vector3(2.0, 0.2, 2.0) * (1.0 if k != "flag" else 2.2)); await _frames(60)
		await _save(k + "_1_before")
		R._flight(c + Vector3(-1, 0, 1), c + Vector3(1, 0, -1), Vector3(53, 0, -53), false)
		await _frames(6); await _save(k + "_2_hit")
	# 3 cloth: a shot through a canopy or bunting
	var cl := _busy(1, Rect2(-110, 0, 70, 60))
	_hold(cl + Vector3(6, -2, 6)); cam.current = true; _look(cl, Vector3(2.6, 0.8, 2.6)); await _frames(60)
	await _save("cloth_1_before")
	R.pulse(cl, 1.6, Vector3(0, -0.5, 0), 0.3); await _frames(3); await _save("cloth_2_hit")
	print("[react495-shots] done ", R.stats)
