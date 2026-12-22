extends Node
## react496 dev checks (with --no-title --no-bots --no-cutscenes --no-capture --save=<x>), quits when done:
##   `--react496-test` (headless): every kind is found and drawn pieces are bound to it; a blow (through weapon_feel's own
##       impact) makes it answer, it moves, and it is over in time; no colliders, no moved collider; real shots reach each kind.
##   `--react496-cost`: script time a frame, idle and under rapid hits.
##   `--react496-shots=<prefix>` (xvfb, gl_compatibility, --fixed-fps 30, --draw309-pc): stills, before / answering.
const F := preload("res://scripts/level/flake265/flake265.gd")
const REC := preload("res://scripts/level/react496/react496_rec.gd")
var R: Node
var L: Node
var _fails := 0
var _prefix := ""
var _gt := 0.0

func _process(dt: float) -> void: _gt += dt
func _check(n: String, ok: bool) -> void:
	print("[react496-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1
func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return
func _secs(t: float) -> void:
	var t0 := _gt
	while _gt - t0 < t:
		if not await F.frame(self): return

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--react496-shots="): _prefix = a.substr(17)
	if _prefix != "": get_viewport().disable_3d = true
	_run.call_deferred()

func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	L = get_parent(); R = L.get_node_or_null("React496")
	if R == null: print("[react496-test] FAIL react496 is off"); get_tree().quit(1); return
	for i in 6000:
		if R.stats.ready: break
		if not await F.frame(self): return
	await _frames(30)
	if _prefix != "": await _shots()
	elif OS.get_cmdline_user_args().has("--react496-cost"): await _cost()
	else: await _test()
	get_tree().quit(1 if _fails > 0 else 0)

func _hold(p: Vector3) -> void:
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	Game.cam.snap(pl)

func _mid(e: Dictionary) -> Vector3: return (e.a + e.b) * 0.5
## where the bay doors' colliders are
func _bodies() -> Dictionary:
	var o := {}
	for d in R._doors:
		if is_instance_valid(d.node):
			for b in d.node.find_children("*", "CollisionObject3D", true, false): o[b.get_instance_id()] = b.global_transform
	return o

func _test() -> void:
	var c: Dictionary = R.counts()
	print("[react496-test] things ", c)
	for k in ["pipe", "conduit", "valve", "gauge", "vent", "shutter", "bay", "bin", "bell"]: _check("found: %s (%d)" % [k, int(c.get(k, 0))], int(c.get(k, 0)) > 0)
	_check("no collider in the pass", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	_check("bead curtain stands", R.beads != null and is_instance_valid(R.beads) and R.beads.is_visible_in_tree())
	var WF = null
	for n in get_tree().root.find_children("*", "Node", true, false): if n.get_script() != null and n.has_method("impact") and "impacts" in n: WF = n; break
	_check("weapon_feel found", WF != null)
	var bodies := _bodies()
	for k in ["pipe", "conduit", "valve", "gauge", "vent", "shutter", "bay", "bin", "bell"]:
		var e = null
		for x in R.things: if x.kind == k and (not x.ps.is_empty() or k in ["pipe", "conduit", "bell", "bay"]): e = x; break
		if e == null: _check("%s: has drawn pieces" % k, false); continue
		var at: Vector3 = _mid(e) if k != "gauge" else e.c
		_hold(at + Vector3(4, 0, 4)); await _frames(3)
		var n0: int = int(R.kicked.get(k, 0)); var j0: int = R.stats.jets
		var out: Vector3 = e.n if e.n != Vector3.ZERO else Vector3.RIGHT
		WF.impact(at, out, null, "arc_lancer", "bolt", 1)
		_check("%s: a hit is answered" % k, int(R.kicked.get(k, 0)) == n0 + 1)
		if k in ["pipe", "valve"]: _check("%s: steam" % k, R.stats.jets == j0 + 1)
		if k == "bell": _check("bell: swings", float(R._bell_host.ring) > 0.9)
		var moving: bool = e.live      # read at the hit: the slats rest after 0.9 s, which 20 slow frames outlast
		if k == "bay":
			var peak := 0.0
			for i in 20:
				await _frames(1)
				for q in e.kids: peak = maxf(peak, (q[0] as Node3D).position.distance_to(q[1]))
			_check("bay: slats rattle (%.3f m)" % peak, peak > 0.003 and peak < 0.03)
		if k in ["valve", "gauge", "vent", "shutter", "bay", "bin"]:
			_check("%s: moving" % k, moving)
			var t0 := _gt
			while _gt - t0 < 4.0 and e.live: await _frames(1)
			_check("%s: over in %.1f s" % [k, _gt - t0], not e.live)
			if k == "bay": _check("bay: slats back in place", e.kids.all(func(q): return (q[0] as Node3D).position == q[1]))
	var same := true
	for id in bodies: if instance_from_id(id) == null or not (instance_from_id(id).global_transform as Transform3D).is_equal_approx(bodies[id]): same = false
	_check("no collider moved (%d looked at)" % bodies.size(), same)
	# each posed piece belongs to one thing, and to the right one
	var seen := {}; var dup := 0; var far := 0
	for e in R.things:
		for p in e.ps:
			var key := "%d_%d" % [(p[0] as MultiMesh).get_instance_id(), p[1]]
			if seen.has(key): dup += 1
			seen[key] = true
			if (p[2] as Transform3D).origin.distance_to(R._nearest(e, (p[2] as Transform3D).origin)) > 1.0: far += 1
	_check("pieces are bound once (%d pieces, %d twice, %d far off)" % [seen.size(), dup, far], dup == 0 and far == 0)
	_check("vents have a frame and five slats", R.things.all(func(e): return e.kind != "vent" or e.ps.is_empty() or e.ps.size() == 6))
	_check("shutters have a leaf and three slats", R.things.all(func(e): return e.kind != "shutter" or e.ps.is_empty() or e.ps.size() == 4))
	# a hit on a bare wall far from everything answers nothing
	var a0: int = R.stats.answers
	WF.impact(Vector3(0, 60, 0), Vector3.UP, null, "arc_lancer", "bolt", 1)
	_check("a hit nowhere near answers nothing", R.stats.answers == a0)
	# real shots through combat's own list, from in front, at up to four of each kind (one can be blocked by what stands there)
	for k in ["pipe", "conduit", "valve", "gauge", "vent", "shutter", "bay", "bin", "bell"]:
		var n := 0; var got := 0
		for e in R.things:
			if e.kind != k or n >= 4 or (k == "conduit" and _mid(e).y < 0.0): continue
			n += 1
			var ct: Vector3 = _mid(e) if k != "gauge" else e.c
			var ds: Array = [e.n] if e.n != Vector3.ZERO and k != "bin" else [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
			if k in ["bay", "valve"]: ds.append(-(e.n as Vector3))
			if k == "bell": ds = [Vector3(-22, -16.0, 11), Vector3(-17, -16.0, 5), Vector3(-10, -16.0, 14), Vector3(-9, -10.0, 13), Vector3(3.2, -3.6, 3.2)]      # from the plaza floor, the west roofs, the tower's own gallery
			for d: Vector3 in ds:
				for x in R.things: x.cd = 0.0
				var from := ct + (d if k == "bell" else d * 5.0 + Vector3(0, 0.6, 0))
				_hold(from + (d * 2.0 if k != "bell" else Vector3.ZERO))
				var k0: int = int(R.kicked.get(k, 0))
				var nd := Node3D.new(); L.add_child(nd); nd.global_position = from
				Game.combat.bolts.append({ node = nd, vel = (ct - from).normalized() * 75.0, life = 0.5, dmg = 0.1, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = from })
				await _secs(0.5)
				if k == "bell": print("[react496-test] bell from ", from.snapped(Vector3.ONE * 0.1), ": ", "rings" if int(R.kicked.get(k, 0)) > k0 else "stopped on the way")
				if int(R.kicked.get(k, 0)) > k0: got += 1; break
		_check("%s: a real shot reaches it (%d of %d)" % [k, got, n], got > 0)
	# a landing beside a shutter or a vent
	for e in R.things: e.cd = 0.0
	var v = null
	for e in R.things: if e.kind in ["vent", "shutter"] and _mid(e).y < 2.4: v = e; break
	var pl = Game.player
	_hold(_mid(v) + (v.n if v.n != Vector3.ZERO else Vector3.RIGHT) * 0.9 - Vector3(0, 1.0, 0))
	a0 = R.stats.answers
	pl.grounded = false; pl.velocity = Vector3(0, -16, 0); await _frames(3)
	pl.grounded = true; pl.velocity = Vector3.ZERO; await _frames(3)
	_check("a hard landing beside a %s shakes it" % v.kind, R.stats.answers > a0)
	# through the beads: at a post he touches them, in the middle he passes under
	var z0: float = R.beads.position.z; var b0: int = R.stats.brushes
	_hold(Vector3(R.beads.position.x, 0, z0)); pl.velocity = Vector3(8, 0, 0); await _frames(4)
	_check("beads: clear in the middle", R.stats.brushes == b0)
	_hold(Vector3(R.beads.position.x, 0, z0 + 3.2)); pl.velocity = Vector3(8, 0, 0); await _frames(4)
	_check("beads: he brushes through at the side", R.stats.brushes > b0)
	pl.velocity = Vector3.ZERO
	# birds
	var B = R.B377.inst
	if B != null:
		var b = null
		for x in B.birds: if int(x.st) == B.REST and x.sys != "Life163": b = x; break
		_hold((b.pos as Vector3) + Vector3(9.5, 0, 0)); await _secs(1.2)
		var h0: int = R.stats.hops
		R._birds((b.pos as Vector3) + Vector3(8, 0, 0), 6.0, 11.0)
		_check("birds: a near one hops (%d)" % (R.stats.hops - h0), R.stats.hops > h0)
		await _secs(0.8)
		_check("birds: hop over, back on the perch", R._hops.is_empty() and (int(b.st) != B.REST or (b.n as Node3D).global_position.distance_to(b.pos) < 0.06))
	print("[react496-test] ", R.stats, " ", R.kicked)
	print("[react496-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)

func _cost() -> void:
	for w in ["idle", "ten hits a second"]:
		var e = null
		for x in R.things: if x.kind == "vent" and not x.ps.is_empty(): e = x; break
		_hold(_mid(e) + Vector3(4, 0, 0)); await _frames(60)
		var v: Array = []
		for i in 600:
			if w != "idle" and i % 6 == 0: R.shot(_mid(R.things[(i / 6) % R.things.size()]), Vector3.RIGHT)
			await _frames(1); v.append(R.us)
		v.sort()
		print("[react496-cost] %s: mean %.0f us, median %d, p99 %d" % [w, v.reduce(func(a, b): return a + b, 0) / 600.0, v[300], v[594]])

# ------------------------------------------------------------------ stills
var cam: Camera3D
func _save(tag: String) -> void:
	get_viewport().disable_3d = false
	get_tree().paused = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
	img.save_jpg("%s_%s.jpg" % [_prefix, tag], 0.9)
	get_tree().paused = false
	get_viewport().disable_3d = true

func _shots() -> void:
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): (cl as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 50.0; L.add_child(cam)
	print("[react496-shots] ", R.counts())
	for w in [["pipe", 12, 2.6], ["vent", 8, 1.8], ["shutter", 6, 2.4]]:
		var e = null
		for x in R.things: if x.kind == w[0] and (not x.ps.is_empty() or w[0] == "pipe"): e = x; break
		if e == null: continue
		var c := _mid(e); if w[0] == "bin": c = e.b
		var side: Vector3 = (e.n as Vector3).cross(Vector3.UP)
		var off: Vector3 = (e.n * 1.0 + side * 0.7 + Vector3(0, 0.25, 0)) * float(w[2]) if w[0] != "bin" else Vector3(1, 0.7, 0) * 2.0
		_hold(c + off * 2.0); cam.global_position = c + off; cam.look_at(c); cam.make_current(); await _frames(20)
		await _save(w[0] + "_1_before")
		R._answer(e, c, 1.0, e.n); await _frames(int(w[1]) + (6 if w[0] in ["pipe", "vent"] else 0)); await _save(w[0] + "_2_hit")
	var bp: Vector3 = R.beads.position
	_hold(bp + Vector3(9, 0, 3.0)); Game.player.visible = true
	cam.global_position = bp + Vector3(7.5, 2.4, 1.0); cam.look_at(bp + Vector3(0, 2.4, 0)); cam.make_current(); await _frames(20)
	await _save("beads_1_before")
	_hold(bp + Vector3(0, 0, 2.6)); Game.player.velocity = Vector3(-8, 0, 0); cam.make_current(); await _frames(20)
	await _save("beads_2_through")
	cam.global_position = bp + Vector3(3.2, 1.6, 3.2); cam.look_at(bp + Vector3(0, 1.3, 2.4)); await _frames(2)
	await _save("beads_3_close")
	print("[react496-shots] done")
