extends Node
## i656 dev checks (with --no-title --no-bots --no-cutscenes --no-capture --save=<x>), quits when done.
##   `--i656-test` (headless): the models are found; a blow makes each kind answer, it moves, stays small and ends exactly where it
##       was; real shots, the wrench, a dash and a landing set things off; colliders don't move; a hidden piece stays hidden (xvfb only).
##   `--i656-cost`: script time a frame, idle and under rapid hits.   `--i656-shots=<prefix>` (xvfb): stills, before / answering.
const F := preload("res://scripts/level/flake265/flake265.gd")
var R: Node
var L: Node
var _fails := 0
var _prefix := ""
var _gt := 0.0

func _process(dt: float) -> void: _gt += dt
func _check(n: String, ok: bool) -> void:
	print("[i656-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1
func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return
func _secs(t: float) -> void:
	var t0 := _gt
	while _gt - t0 < t:
		if not await F.frame(self): return

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--i656-shots="): _prefix = a.substr(13)
	if DisplayServer.get_name() != "headless": get_viewport().disable_3d = true      # a whole-level frame is slow in software: only the saved ones are drawn
	_run.call_deferred()

func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	L = get_parent(); R = L.get_node_or_null("I656")
	if R == null: print("[i656-test] FAIL i656 is off"); get_tree().quit(1); return
	for i in 9000:
		if R.stats.ready: break
		if not await F.frame(self): return
	await _frames(30)
	if _prefix != "": await _shots()
	elif OS.get_cmdline_user_args().has("--i656-cost"): await _cost()
	else: await _test()
	get_tree().quit(1 if _fails > 0 else 0)

func _hold(p: Vector3) -> void:
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.grounded = true; pl.reset_physics_interpolation()
	Game.cam.snap(pl)

func _names() -> Array:
	var o: Array = R.ALL.keys() + R.LINE.keys()
	if R.I761.on(): for m: String in R.I761.MODELS: if not o.has(m.get_file().get_basename()): o.append(m.get_file().get_basename())
	var I1067 := preload("res://scripts/level/i1067/i1067.gd")
	if I1067.ON: o += I1067.ROW.keys()
	return o

## hold him there until the near list has him
func _go(p: Vector3) -> void:
	_hold(p); await _secs(0.35)
	for e in R.things: e.cd = 0.0

func _first(nm: String):
	for e in R.things: if e.name == nm: return e
	return null

## the first of its kind that the camera has not taken away from where he stands
func _drawn(nm: String):
	for e in R.things:
		if e.name != nm: continue
		for d: Vector3 in [Vector3(5, 0, 5), Vector3(-5, 0, -5)]:
			await _go((e.at as Vector3) + d)
			if not R._shrunk(_now(e)): return e
	return null

## where it is drawn now (headless can't read that back)
func _now(e: Dictionary) -> Transform3D:
	if e.has("mm") and DisplayServer.get_name() != "headless": return (e.mm as MultiMesh).get_instance_transform(e.i)
	if e.has("mi"): return (e.mi as Node3D).global_transform
	return (e.line as Node3D).global_transform if e.has("line") else e.x

## how far a corner of the thing is from its place, from the move i656 works out
func _off(e: Dictionary) -> float:
	var m: Transform3D
	if e.has("line"):
		var mid: Vector3 = (e.at as Vector3) - Vector3(0, e.low, 0)
		return ((e.line as Node3D).global_transform * (e.x as Transform3D).affine_inverse() * mid).distance_to(mid)
	var wx: Transform3D = e.x if e.has("mi") else (e.node as Node3D).global_transform * (e.x as Transform3D)
	m = R._move(e, wx) if e.live else Transform3D.IDENTITY
	var b: AABB = e.boxes[-1]; var d := 0.0
	for i in 8: d = maxf(d, (m * (wx * b.get_endpoint(i))).distance_to(wx * b.get_endpoint(i)))
	return d

func _test() -> void:
	var c: Dictionary = R.counts()
	print("[i656-test] things ", c)
	for e in R.things:
		if not c.has(e.name): continue
		if e.has("line"): print("[i656-test]   %s %s to %s, hangs %.2f m" % [e.name, e.a.snappedf(0.1), e.b.snappedf(0.1), e.low])
		else: print("[i656-test]   %s at %s box %s" % [e.name, e.at.snappedf(0.1), str(((e.boxes[0] as AABB).merge(e.boxes[-1])))]); c.erase(e.name)
	c = R.counts()
	for k in R.ALL: _check("found: %s (%d)" % [k, int(c.get(k, 0))], int(c.get(k, 0)) > 0)
	for k in R.I761.MODELS if R.I761.on() else {}: _check("found: %s (%d)" % [k.get_file(), int(c.get(k.get_file().get_basename(), 0))], int(c.get(k.get_file().get_basename(), 0)) > 0)
	for k in R.LINE: _check("found: %s (%d)" % [k, int(c.get(k, 0))], int(c.get(k, 0)) > 0)
	_check("no collider in the pass", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	for k in _names():
		var e = await _drawn(k)
		_check("%s: one of them is drawn" % k, e != null)
		if e == null: continue
		var x0: Transform3D = _now(e); var n0 := int(R.kicked.get(k, 0))
		R._answer(e, Vector3.RIGHT, 1.0, e.at)
		var peak := 0.0; var t0 := _gt; var t1 := 0.0
		while e.live and _gt - t0 < 4.0:
			await _frames(1); peak = maxf(peak, _off(e)); t1 = _gt - t0
		_check("%s: answers, moves %.3f m, over in %.1f s, back in place" % [k, peak, t1], int(R.kicked.get(k, 0)) == n0 + 1 and peak > 0.015 and peak < 0.45 and not e.live and t1 < 3.0 and _now(e).is_equal_approx(x0)
			and (not e.has("line") or (e.line as Node3D).global_transform.is_equal_approx(x0)))
	# the ends of a line stay put
	for k in R.LINE:
		var e = _first(k)
		if e == null: continue
		e.z = Vector2(1, 0); var m: Transform3D = R._belly(e); e.z = Vector2.ZERO
		_check("%s: its ends stay put" % k, (m * (e.a as Vector3)).distance_to(e.a) < 0.001 and (m * (e.b as Vector3)).distance_to(e.b) < 0.001)
	# real shots through combat's own list, from any of four sides (one can be blocked by what stands there)
	for k in _names():
		var n := 0; var got := 0
		for e in R.things:
			if e.name != k or n >= 3: continue
			n += 1
			var ct: Vector3 = e.at if not e.has("line") else (e.at as Vector3) - Vector3(0, e.low, 0)
			for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var from := ct + d * 4.0 + Vector3(0, 0.6, 0)
				await _go(from + d * 2.0)
				var k0: int = int(R.kicked.get(k, 0))
				var nd := Node3D.new(); L.add_child(nd); nd.global_position = from
				Game.combat.bolts.append({ node = nd, vel = (ct - from).normalized() * 75.0, life = 0.4, dmg = 0.1, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = from })
				await _secs(0.15)
				if int(R.kicked.get(k, 0)) > k0: got += 1; break
		_check("%s: a real shot reaches it (%d of %d)" % [k, got, n], n == 0 or got > 0)
	# the wrench, a dash, a landing
	var pl = Game.player
	for w in ["wrench", "dash", "landing"]:
		var e = _first("sandbags")
		await _go((e.at as Vector3) + Vector3(0, 0, -1.6 if w == "wrench" else -1.3)); pl.global_position.y = (e.x as Transform3D).origin.y
		var a0: int = R.stats.answers
		if w == "wrench": pl.face_yaw = 0.0; pl.melee_hit = 0.1; await _frames(3); pl.melee_hit = 0.0; await _frames(3)
		elif w == "dash": pl.dash_t = 0.2; pl.velocity = Vector3(0, 0, 12); await _frames(3); pl.dash_t = 0.0
		else: pl.grounded = false; pl.velocity = Vector3(0, -16, 0); await _frames(3); pl.grounded = true; pl.velocity = Vector3.ZERO; await _frames(3)
		_check("%s beside sandbags sets them off" % w, R.stats.answers > a0)
	# i798: a hit on one answers as what it is drawn as, also from far off; an enemy's shot tips what it ends on
	if R.I798.on():
		for k: String in R.I798.MADE:
			var e = _first(k)
			if e == null: continue
			var bx: AABB = e.boxes[0]; var top: Vector3 = (e.inv as Transform3D).affine_inverse() * (bx.get_center() + Vector3(0, bx.size.y * 0.5, 0))
			await _go((e.at as Vector3) + Vector3(5, 0, 0)); var a: String = R.made_of(top, Vector3.UP)
			await _go((e.at as Vector3) + Vector3(60, 0, 0)); var b: String = R.made_of(top, Vector3.UP)
			_check("%s is made of %s (%s near, %s far)" % [k, R.I798.MADE[k], a, b], a == R.I798.MADE[k] and b == a)
			_check("%s: its floor is not it" % k, R.made_of((e.at as Vector3) * Vector3(1, 0, 1) + Vector3(0, e.low_y, 0), Vector3.UP) == "")
		for k in ["mk_crate_stack", "mk_barrels", "barrels"]:
			var e = _first(k); var hit := false
			for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var from := (e.at as Vector3) + d * 3.0 + Vector3(0, 0.2, 0)
				await _go(from + d * 4.0); var k0: int = int(R.kicked.get(k, 0))
				var nd := MeshInstance3D.new(); L.add_child(nd); nd.global_position = from
				Game.combat.shots.append({ node = nd, vel = -d * 17.0, life = 3.0 })
				await _secs(0.35)
				if int(R.kicked.get(k, 0)) > k0: hit = true; break
			_check("%s: an enemy's shot tips it" % k, hit)
	# nothing near: nothing answers
	await _go(Vector3(0, 60, 0)); var a1: int = R.stats.answers
	R.shot(Vector3(0, 60, 0), Vector3.UP); R.flight(Vector3(0, 60, 0), Vector3(1, 60, 0), Vector3.RIGHT)
	_check("a hit nowhere near answers nothing", R.stats.answers == a1)
	if DisplayServer.get_name() != "headless":        # a piece the camera takes away in mid-swing, then gives back as it saw it
		var e = _first("cone"); await _go((e.at as Vector3) + Vector3(3, 0, 0))
		var mm: MultiMesh = e.mm; var x0: Transform3D = mm.get_instance_transform(e.i)
		R._answer(e, Vector3.RIGHT, 1.0, e.at); await _frames(4)
		var seen := mm.get_instance_transform(e.i)
		mm.set_instance_transform(e.i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), x0.origin)); await _frames(20)
		_check("hidden in mid-swing: stays hidden", mm.get_instance_transform(e.i).basis.x.length() < 0.01)
		mm.set_instance_transform(e.i, seen); await _frames(4)
		_check("given back: stands straight", mm.get_instance_transform(e.i).is_equal_approx(x0) and not seen.is_equal_approx(x0) and not e.live)
	print("[i656-test] ", R.stats, " ", R.kicked)
	print("[i656-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)

func _cost() -> void:
	var e = _first("sandbags")
	for w in ["idle", "ten hits a second", "a pellet through everything"]:
		await _go((e.at as Vector3) + Vector3(4, 0, 0)); await _frames(60)
		var v: Array = []
		for i in 600:
			var t0 := Time.get_ticks_usec()
			if w == "ten hits a second" and i % 6 == 0 and not R.near.is_empty(): R.shot(R.near[(i / 6) % R.near.size()].at, Vector3.RIGHT)
			elif w == "a pellet through everything": R.flight((e.at as Vector3) + Vector3(-1, 0, 0), (e.at as Vector3) + Vector3(1, 0, 0), Vector3.RIGHT)
			var u := Time.get_ticks_usec() - t0
			await _frames(1); v.append(R.us + u)
		v.sort()
		print("[i656-cost] %s: mean %.0f us, median %d, p99 %d (%d near of %d)" % [w, v.reduce(func(a, b): return a + b, 0) / 600.0, v[300], v[594], R.near.size(), R.things.size()])

# ------------------------------------------------------------------ stills
func _save(tag: String) -> void:
	get_viewport().disable_3d = false
	get_tree().paused = true
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
	img.save_jpg("%s_%s.jpg" % [_prefix, tag], 0.9)
	get_tree().paused = false
	get_viewport().disable_3d = true

func _shots() -> void:
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): (cl as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 45.0; cam.far = 45.0; L.add_child(cam)
	print("[i656-shots] ", R.counts())
	var list := [["rt_garden_lamp", 5], ["mk_lamp_post", 5], ["sandbags", 3], ["duffel", 6], ["cone", 4], ["rope", 2], ["cable", 2]]      # name, frames to the peak at 30 fps
	if OS.get_cmdline_user_args().has("--i761-shots"): list = [["crates", 3], ["barrels", 3], ["luggage_cart", 3], ["mk_jars", 3], ["mk_handcart", 4], ["dk_crates_b", 3], ["hazard_barrier", 3], ["ms_junction", 2]]
	if OS.get_cmdline_user_args().has("--i1067-shots"): list = [["garden_can", 3], ["garden_barrow", 3], ["garden_rake", 3], ["garden_sack", 3]]
	for w in list:
		var e = _first(w[0])
		if e == null: continue
		var c: Vector3 = e.at; var r := clampf(float(e.rad), 0.6, 4.0)
		var off := Vector3(0.75, 0.3, 0.75) * r * 2.4
		_hold(c + off * 1.6); Game.player.visible = false
		cam.global_position = c + off; cam.look_at(c); cam.make_current(); await _frames(25)
		await _save(w[0] + "_1_before")
		R._answer(e, off.cross(Vector3.UP), 1.0, c); await _frames(int(w[1])); await _save(w[0] + "_2_hit")
	print("[i656-shots] done")
