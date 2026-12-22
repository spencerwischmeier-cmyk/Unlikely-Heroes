extends Node
## air496 checks (dev). Run with `--no-title --no-bots --no-cutscenes --no-capture --save=x` and one of:
##   `--air496-test`: every part is there; litter lies on real floor, moves downwind in a gust, rests in the lulls and in a
##       fight, stays out of walls and is kicked by Vesk; gulls keep clear of everything solid and face the wind; what drifts
##       drifts downwind; no collider. Also lists every emitter in the level that still pulls sideways off the wind.
##   `--air496-cost`: script time a frame in the plaza, on the docks and in the yard.
##   `--air496-rate`: how often gusts set litter off, how long it lay and how long it moved (a minute in three places).
##   `--air496-gulls`: only the gull part of the test.
##   `--air496-shots=<prefix>` (xvfb, gl_compatibility, --fixed-fps 30, --draw309-pc): stills.
const F := preload("res://scripts/level/flake265/flake265.gd")
var A: Node3D
var L
var _fails := 0
var _prefix := ""
var _gt := 0.0
var _told := 0
var cam: Camera3D

func _process(dt: float) -> void: _gt += dt
func _check(n: String, ok: bool) -> void:
	print("[air496-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1
func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--air496-shots="): _prefix = a.substr(15)
	if _prefix != "": get_viewport().disable_3d = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	A = L.get_node_or_null("Air496")
	if A == null and _prefix == "": print("[air496-test] FAIL air496 is off"); get_tree().quit(1); return
	await _frames(200)
	for i in 3000:
		if A == null or (A._f > 440 and A._walk == null and A._gulls_in): break
		await _frames(1)
	if _prefix != "": await _shots()
	elif OS.get_cmdline_user_args().has("--air496-cost"): await _cost()
	elif OS.get_cmdline_user_args().has("--air496-rate"): await _rate()
	elif OS.get_cmdline_user_args().has("--air496-gulls"): await _gulls()
	else: await _test()
	get_tree().quit(1 if _fails > 0 else 0)

func _hold(p: Vector3) -> void:
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	Game.cam.snap(pl)

## a floor point near the middle of an island
func _spot(nm: String, off := Vector2.ZERO) -> Vector3:
	var c: Vector2 = (L.islands[nm] as Rect2).get_center() + off
	return Vector3(c.x, float(L.heights.get(nm, 0.0)) + 0.1, c.y)

func _live() -> Array: return A.bits.filter(func(b): return b.st != A.OFF)

func _test() -> void:
	for h in A.HUBS: if not L.islands.has(h): print("[air496-test] note: no island called ", h)
	_check("litter on %d open floors" % A._hubs.size(), A._hubs.size() >= 8)
	print("[air496-test] stations ", A.stations.map(func(q): return q.snapped(Vector3.ONE)))
	_check("gulls %d, stations %d" % [A.gulls.size(), A.stations.size()], A.gulls.size() == A.N_GULLS and A.stations.size() >= 8)
	_check("shimmer over %d Depot 7 vents" % A.heats.size(), A.heats.size() >= 2)
	print("[air496-test] sunbeams given dust: ", A.shafts.size(), " ", A.shafts.map(func(s): return s.position.snapped(Vector3.ONE)))
	_check("aligned drifters: %d" % A.aligned.size(), A.aligned.size() > 0)
	_check("no collider, light or label in the pass", A.find_children("*", "CollisionObject3D", true, false).is_empty() and A.find_children("*", "Light3D", true, false).is_empty() and A.find_children("*", "Label3D", true, false).is_empty())
	var wd: Vector2 = A._wd
	# litter, one place at a time
	for nm in ["plaza", "pier_a", "terrace"]:
		_hold(_spot(nm)); await _frames(40)
		var go := 0; var lie := 0; var down := 0.0; var bad := 0; var high := 0.0; var n0: int = A.stats.launched; var inside := 0
		var seen := [0, 0, 0]      # of those in the picture: looks, moving, inside something
		for i in 900:
			await _frames(1)
			for b in _live():
				var shown: bool = get_viewport().get_camera_3d().is_position_in_frustum(b.pos)
				if shown: seen[0] += 1; seen[1] += int(b.st == A.GO)
				high = maxf(high, b.h if b.st == A.GO else 0.0)
				if b.st == A.GO: go += 1; down += b.vel.dot(wd)
				elif b.st == A.LIE:
					lie += 1
					if i % 60 == 0:
						var h: Dictionary = A._ray(b.pos + Vector3(0, 0.3, 0), b.pos + Vector3(0, -0.3, 0))
						if h.is_empty() or absf(h.position.y - b.pos.y) > 0.05: bad += 1
				if i % 60 == 0 and not b.gone and not _free(b.pos + Vector3(0, b.h + 0.09, 0), 0.04): inside += 1; seen[2] += int(shown)
		print("[air496-test] %s: live %d, moving %d%% of the time, mean downwind speed %.2f, highest hop %.2f, set off %d; %s" % [nm, _live().size(), 100 * go / maxi(go + lie, 1), down / maxf(go, 1), high, A.stats.launched - n0, A.stats])
		print("[air496-test] %s, in the picture: moving %d%% of the time, %d inside something" % [nm, 100 * seen[1] / maxi(seen[0], 1), seen[2]])
		_check(nm + ": there is litter", _live().size() >= 6)
		_check(nm + ": it lies on the floor (%d off it)" % bad, bad == 0)
		_check(nm + ": (nearly) none inside something: %d of %d looks" % [inside, _live().size() * 15], inside <= 5)      # one caught in something shrinks away within half a second
		_check(nm + ": it moves downwind, and rests too", go > 0 and lie > 0 and down / maxf(go, 1) > 0.3)
	# Vesk runs through one
	var k0: int = A.stats.kicked
	for i in 10:
		for b in _live():
			if b.st != A.LIE or b.k < 1.0 or b.gone: continue
			Game.player.global_position = b.pos + Vector3(0.6, 0.1, 0); Game.player.velocity = Vector3(-7, 0, 0); await _frames(6); Game.player.velocity = Vector3.ZERO
			break
		if A.stats.kicked > k0: break
		await _frames(30)
	_check("Vesk kicks it up", A.stats.kicked > k0)
	# a fight: everything settles, nothing new sets off
	A.set_physics_process(true)
	var fr = Game.main.get_node_or_null("FightReward")
	if fr != null and "in_fight" in fr:
		fr.set_process(false); fr.set_physics_process(false); fr.in_fight = true; await _frames(240)
		var l0: int = A.stats.launched + A.stats.spawned; await _frames(300)
		_check("in a fight it lies still", A.stats.launched + A.stats.spawned == l0 and _live().all(func(b): return b.st != A.GO))
		fr.in_fight = false; fr.set_process(true); fr.set_physics_process(true)
	await _gulls()
	# what pulls sideways, and which way
	var off_wind := {}; var with := 0
	for p in L.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (p is GPUParticles3D or p is CPUParticles3D): continue
		var g: Vector3
		if p is GPUParticles3D:
			if not (p.process_material is ParticleProcessMaterial): continue
			g = p.process_material.gravity
		else: g = p.gravity
		if p.local_coords: g = p.global_transform.basis.orthonormalized() * g
		var s := Vector2(g.x, g.z)
		if s.length() < 0.05: continue
		if s.normalized().dot(wd) > 0.9: with += 1
		else:
			var mt := preload("res://scripts/level/keep494/keep494.gd").mat_of(p)
			var key := "%s %s life %.1f add %s" % [p.get_parent().name, g.snapped(Vector3.ONE * 0.01), p.lifetime, mt is BaseMaterial3D and (mt as BaseMaterial3D).blend_mode == 1]
			off_wind[key] = int(off_wind.get(key, 0)) + 1
	print("[air496-test] emitters pulling with the wind: %d; not:" % with)
	for k in off_wind: print("[air496-test]    %d x %s" % [off_wind[k], k])
	_check("the drifters this pass took over follow the wind", A.aligned.all(func(a): return Vector2(a[0].gravity.x, a[0].gravity.z).normalized().dot(wd) > 0.99))
	print("[air496-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)

func _free(p: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = r
	q.shape = s; q.transform = Transform3D(Basis.IDENTITY, p); q.collision_mask = A.SOLID
	var h: Array = A.get_world_3d().direct_space_state.intersect_shape(q, 1)
	if h.is_empty(): return true
	if _told < 12: _told += 1; print("[air496-test] in the way at %s: %s" % [p.snapped(Vector3.ONE * 0.1), (h[0].collider as Node).get_path()])
	return false

func _cost() -> void:
	A.timed = true
	for nm in ["plaza", "pier_a", "yard_row"]:
		_hold(_spot(nm)); await _frames(200)
		var v: Array = []; A.us_tick = 0
		for i in 900: A.us = 0; await _frames(1); v.append(A.us)
		v.sort()
		print("[air496-cost] %s: mean %.0f us, median %d, p99 %d; physics ticks %.0f of it" % [nm, v.reduce(func(a, b): return a + b, 0) / 900.0, v[450], v[891], A.us_tick / 900.0])

func _rate() -> void:
	for nm in ["plaza", "pier_a", "terrace"]:
		_hold(_spot(nm)); await _frames(600)
		var was := {}; var since := {}       # by index in bits
		var rests: Array = []; var runs: Array = []; var walled := 0; var shown := [0, 0]; var sp0: int = A.stats.spawned; var n0: int = A.stats.launched; var go := 0; var all := 0
		for f in 3600:
			await _frames(1)
			for i in A.bits.size():
				var b = A.bits[i]
				if b.st != A.OFF:
					all += 1; go += int(b.st == A.GO)
					if get_viewport().get_camera_3d().is_position_in_frustum(b.pos): shown[0] += 1; shown[1] += int(b.st == A.GO and was.get(i, -1) == A.LIE)
				if b.st == was.get(i, -1): continue
				if b.st == A.GO and was.get(i, -1) == A.LIE: rests.append(f - since[i]); walled += int(b.wall != Vector2.ZERO)
				elif was.get(i, -1) == A.GO: runs.append(f - since[i])
				was[i] = b.st; since[i] = f
		rests.sort(); runs.sort()
		print("[air496-rate] %s: set off %d in 60 s (%d seen between frames), %d of them at a wall; moving %d%%; spawned %d; in the picture %.1f a minute per bit" % [nm, A.stats.launched - n0, rests.size(), walled, 100 * go / maxi(all, 1), A.stats.spawned - sp0, 3600.0 * shown[1] / maxi(shown[0], 1)])
		print("[air496-rate]    lay (frames) %s; moved (frames) %s; lay under 15 frames: %d" % [_tens(rests), _tens(runs), rests.filter(func(x): return x < 15).size()])

func _tens(v: Array) -> Array: return [] if v.is_empty() else [0.1, 0.25, 0.5, 0.75, 0.9].map(func(q): return v[int(q * (v.size() - 1))])

func _gulls() -> void:
	var wd: Vector2 = A._wd
	_hold(_spot("pier_a")); await _frames(60)
	var hits := 0; var into := 0.0; var n := 0; var trips := 0; var gone := {}; var to: Array = A.gulls.map(func(g): return g.to); var top := 0.0
	for i in 1800:
		await _frames(1)
		for k in A.gulls.size():
			var g = A.gulls[k]
			if g.to != to[k]: trips += 1; gone[k] = true; to[k] = g.to
			top = maxf(top, g.vel.length())
			if i % 6 == 0 and (not _free(g.pos, 0.5) or A._seen_at(g.pos, 0.4)):
				hits += 1
				if hits < 5: print("[air496-test] gull in something at ", g.pos)
			if g.vel.length() < 1.5: into += Vector2(-sin(g.yaw), -cos(g.yaw)).dot(-wd); n += 1
	_check("gulls keep clear of everything (%d)" % hits, hits == 0)
	_check("hanging gulls face the wind (%.2f), top speed %.1f, %d of 6 changed spot, %d trips" % [into / maxf(n, 1), top, gone.size(), trips], n > 0 and into / maxf(n, 1) > 0.8 and trips >= 3)      # (trips, not gulls: one can go off and come back, or be boxed in for a while)

# ------------------------------------------------------------------ stills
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
	cam = Camera3D.new(); cam.fov = 60.0; L.add_child(cam)
	for nm in ["plaza", "pier_a", "terrace"]:
		var p := _spot(nm, Vector2(9, 6) if nm == "plaza" else Vector2.ZERO); _hold(p); Game.player.visible = true
		var wd := Vector3(A._wd.x, 0, A._wd.y)
		await _frames(150)
		# wait for a gust with a few bits on the move
		for i in 600:
			if A.bits.filter(func(b): return b.st == A.GO and b.h > 0.1).size() >= 4: break
			await _frames(1)
		var c := p; var m := -1
		for b in _live():
			var k := 0
			for o in _live(): if o.st == A.GO and (o.pos as Vector3).distance_to(b.pos) < 5.0: k += 1
			if k > m: m = k; c = b.pos
		var best := c + Vector3(3, 1.5, 3)
		for i in 16:
			var o := Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * 4.5 + Vector3(0, 1.5, 0)
			if A._ray(c + Vector3(0, 0.3, 0), c + o * 1.15).is_empty(): best = c + o; break
		cam.global_position = best; cam.look_at(c + Vector3(0, 0.5, 0)); cam.make_current()
		await _save("litter_" + nm)
		print("[air496-shots] %s: %d moving near %s" % [nm, m, c])
	_hold(_spot("pier_a")); await _frames(200)
	var g = A.gulls[0]
	for x in A.gulls: if (x.pos as Vector3).distance_to(Game.player.global_position) < (g.pos as Vector3).distance_to(Game.player.global_position): g = x
	cam.global_position = _spot("pier_a") + Vector3(0, 1.8, 0); cam.look_at(g.pos); cam.make_current(); await _save("gulls_wide")
	cam.global_position = g.pos + Vector3(1.9, 0.9, 1.4); cam.look_at(g.pos); await _save("gull_close")
	if not A.heats.is_empty():
		var h: Node3D = A.heats[0]; var out: Vector3 = Vector3(-1, 0, 0) if h.position.x < 125.0 else Vector3(0, 0, 1)
		_hold(h.position + out * 6.0 - Vector3(0, 5.0, 0)); cam.global_position = h.position + out * 2.6 + Vector3(0, -0.3, 0.9); cam.look_at(h.position); cam.make_current(); await _frames(40)
		await _save("heat_on"); h.visible = false; await _save("heat_off"); h.visible = true
	if not A.shafts.is_empty():
		var s: Node3D = A.shafts[0]; _hold(s.position + Vector3(4, -2.9, 0)); await _frames(120)
		cam.global_position = s.position + Vector3(4.5, -1.2, 1.5); cam.look_at(s.position + Vector3(0, -0.8, 0)); cam.make_current(); await _save("shaft")
	print("[air496-shots] done")
