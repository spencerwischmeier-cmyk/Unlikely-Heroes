extends Node
## w654 check (dev). `--w654-test --no-title --no-bots --no-cutscenes --no-capture --save=x --liberate=all`, headless, --fixed-fps 60.
## Vesk is moved by hand (with the velocity he would have) and the birds and butterflies are measured from outside, so the
## same run with --no-w654 gives the "before" numbers (its PASS lines then fail: that is the difference).
## `--w654-shots=<dir>` (xvfb, --draw309-pc): stills of the pigeons, before and as he walks up.
const F := preload("res://scripts/level/flake265/flake265.gd")
const B377 := preload("res://scripts/level/birds377/birds377.gd")
var L
var _fails := 0
var _dir := ""

func _ok(n: String, ok: bool) -> void:
	print("[w654-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--w654-shots="): _dir = a.substr(13)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _dir != "": DirAccess.make_dir_recursive_absolute(_dir); RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _put(p: Vector3, v := Vector3.ZERO) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = v; pl.dash_t = 0.0; pl.since_dash = 9.0; pl.grounded = true

func _floor(p: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 3.0, 0), 1)
	q.exclude = [Game.player.get_rid()]
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else null

## Vesk goes from a to b at sp m/s; f(frame) is called every frame
func _walk(a: Vector3, b: Vector3, sp: float, f: Callable) -> void:
	var d := a.distance_to(b); var dir := (b - a) / d; var at := 0.0
	while at < d:
		_put(a + dir * at, dir * sp); at += sp / 60.0
		await _frames(1)
		f.call()
	_put(b)

func _run() -> void:
	var B
	for i in 6000:
		await _frames(1)
		B = B377.inst
		if B != null and B._built and B.t > 40.0: break
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	if B == null: print("[w654-test] FAIL birds377 is off"); get_tree().quit(1); return
	var W = L.get_node_or_null("W654")
	print("[w654-test] w654 ", "on" if W != null else "off", ", birds ", B.birds.size(), ", circling ", B.circ.map(func(c): return c.sys).reduce(func(a, x): a[x] = a.get(x, 0) + 1; return a, {}))
	await _group(B, W)
	if _dir != "": get_tree().quit(0); return
	await _flinches(B)
	await _flock(B, W)
	await _wind()
	await _butterflies(W)
	if W != null: print("[w654-test] ", W.stats)
	print("[w654-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

## the biggest groups on a floor: he walks up slowly to 3.2 m, stands, and goes away again
func _group(B, W) -> void:
	var gs: Array = []
	for b in B.birds:
		if b.st != B377.REST: continue
		var put := false
		for g in gs: if (g[0].pos as Vector3).distance_to(b.pos) < 5.0: g.append(b); put = true; break
		if not put: gs.append([b])
	gs.sort_custom(func(x, y): return x.size() > y.size())
	var tot := { n = 0, watch = 0, peck = 0, moved = 0, off = 0, flew = 0, back = 0, groups = 0 }
	for g in gs:
		if tot.groups >= 6: break
		var c := Vector3.ZERO
		for b in g: c += b.pos
		c /= g.size()
		var from = null; var way := Vector3.ZERO
		for k in 16:
			way = Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0))
			var f = _floor(c + way * 11.0); var f2 = _floor(c + way * 4.0)
			if f != null and f2 != null and absf(f.y - c.y) < 0.6 and absf(f2.y - c.y) < 0.6: from = f; break
		if from == null: continue
		tot.groups += 1
		_put(from); await _frames(60)
		if _dir != "" and tot.groups <= 3: await _still(g, "g%d_a" % tot.groups)
		var start: Array = g.map(func(b): return b.pos)
		var stop: Vector3 = c + way * 4.4; stop.y = from.y
		await _walk(from, stop, 1.6, func(): pass)
		if _dir != "" and tot.groups <= 3: await _still(g, "g%d_b" % tot.groups)
		await _frames(30)
		for i in g.size():
			var b: Dictionary = g[i]
			tot.n += 1
			if b.st != B377.REST: tot.flew += 1; continue
			var n: Node3D = b.n
			if (b.pos as Vector3).distance_to(start[i]) > 0.05: tot.moved += 1
			if (b.pos as Vector3).distance_to(start[i]) > 0.02 and not _stands(b): tot.off += 1
			var pecks := false; var ev := 0
			for k in 60:
				await _frames(1)
				if b.sys == "Pigeons" and n.rotation.x > 0.1: pecks = true
				var to: Vector3 = pl_pos() - n.global_position
				var f := atan2(to.x, to.z) if b.fwd > 0.0 else atan2(-to.x, -to.z)
				var hd: float = n.global_rotation.y + ((b.d.head as Node3D).rotation.y if b.sys == "Life163" else 0.0)
				if absf(angle_difference(hd, f)) < 0.75: ev += 1
			if pecks: tot.peck += 1
			if ev > 45: tot.watch += 1
		_put(from + way * 14.0 + Vector3(0, 0.0, 0)); await _frames(60 * 16)
		for i in g.size():
			if g[i].st == B377.REST and (g[i].pos as Vector3).distance_to(start[i]) < 0.2 and not g[i].has("w654"): tot.back += 1
	print("[w654-test] walking up to %d groups, %d birds: watching him %d, still pecking %d, sidled off %d (%d without floor), flew %d; back as they were after 16 s %d" %
		[tot.groups, tot.n, tot.watch, tot.peck, tot.moved, tot.off, tot.flew, tot.back])
	if _dir != "": return
	_ok("birds near him watch him", tot.n > 0 and tot.watch >= (tot.n - tot.flew) * 0.6)
	_ok("none of those pecks on", tot.peck == 0)
	_ok("some sidle off, all on their floor", tot.moved > 0 and tot.off == 0)
	_ok("they settle again", tot.back >= (tot.n - tot.flew) * 0.9)

func pl_pos() -> Vector3: return Game.player.global_position

func _stands(b: Dictionary) -> bool:
	var q := PhysicsRayQueryParameters3D.create(b.pos + Vector3(0, 0.2, 0), b.pos - Vector3(0, 0.12, 0), B377.SOLID)
	q.exclude = [Game.player.get_rid()]
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and absf((h.position as Vector3).y - b.pos.y) < 0.04

## a shot 16-20 m off: too far to fly from
func _flinches(B) -> void:
	var hit := 0; var n := 0; var flew := 0; var tries := 0
	for b in B.birds:
		if b.st != B377.REST or tries >= 6: continue
		tries += 1
		_put(b.pos + Vector3(17.0, 0, 0)); await _frames(20)
		var near: Array = B.birds.filter(func(o): return o.st == B377.REST and (o.pos as Vector3).distance_to(pl_pos()) < 20.0 and (o.pos as Vector3).distance_to(pl_pos()) > 15.0)
		var open := {}
		Game.player.combat.shots_fired += 1
		for k in 30:
			await _frames(1)
			for o in near: if o.fold < 0.9 and o.st == B377.REST: open[o.idx] = true
		n += near.size(); hit += open.size(); flew += near.filter(func(o): return o.st != B377.REST).size()
		await _frames(120)
	print("[w654-test] a shot 15-20 m from %d sitting birds: %d started, %d flew" % [n, hit, flew])
	_ok("a far shot makes them start", n > 0 and hit >= n * 0.6)

## shots under each circling flock: how far the birds leave the path they are on, and that they come back to it
func _flock(B, W) -> void:
	for sys in ["PlazaFlock", "TerraceLife", "GardenLife"]:
		var cs: Array = B.circ.filter(func(c): return c.sys == sys and is_instance_valid(c.n))
		if cs.is_empty(): print("[w654-test] no ", sys); continue
		var c: Dictionary = cs[0]
		var p: Vector3 = c.n.global_position
		var fl = _floor(p - Vector3(0, 8, 0))
		_put(Vector3(p.x, p.y - 9.0, p.z) if fl == null else fl); await _frames(60)
		_put(Vector3(c.n.global_position.x, c.n.global_position.y - 9.0, c.n.global_position.z)); await _frames(2)
		Game.player.combat.shots_fired += 1
		var most := 0.0; var jump := 0.0; var last := {}
		for k in 240:
			await _frames(1)
			for o in cs:
				var at: Vector3 = o.n.global_position
				if o.has("w654"): most = maxf(most, (o.w654.off as Vector3).length())
				if last.has(o.n.get_instance_id()): jump = maxf(jump, at.distance_to(last[o.n.get_instance_id()]))
				last[o.n.get_instance_id()] = at
		var left: int = cs.filter(func(o): return o.has("w654")).size()
		print("[w654-test] %s: a shot 9 m under: farthest off its path %.1f m, biggest step in a frame %.2f m, not back after 4 s: %d" % [sys, most, jump, left])
		_ok(sys + " flares and comes back", most > 2.0 and left == 0 and jump < 0.6)

func _wind() -> void:
	for nm in ["Air496", "Air499"]:
		var A = L.get_node_or_null(nm)
		var list: Array = [] if A == null else (A.gulls if nm == "Air496" else A.birds)
		if list.is_empty(): print("[w654-test] no birds in ", nm); continue
		var went := 0; var n := 0
		for g in list.slice(0, 6):
			_put(g.pos + Vector3(8.0, -2.0, 0)); await _frames(150)
			_put(g.pos + Vector3(8.0, -2.0, 0)); await _frames(1)
			for k in 200:      # (one that has just set off for another spot is left to it for 2 s)
				if A._t > g.beat: break
				g.t = 60.0; await _frames(1)
			_put(g.pos + Vector3(8.0, -2.0, 0))
			var was: int = g.to; g.t = 60.0
			Game.player.combat.shots_fired += 1
			var y0: float = g.pos.y; var up := 0.0
			for k in 60: await _frames(1); up = maxf(up, g.pos.y - y0)
			n += 1; went += int(g.to != was or up > 1.8)
		print("[w654-test] %s: a shot 8 m off: %d of %d left for another spot or lifted off" % [nm, went, n])
		_ok(nm + " birds leave from a shot", went >= n * 0.8)

func _butterflies(W) -> void:
	var life = L.find_child("GardenLife", true, false)
	var n := 0; var away := 0; var back := 0
	for b in life.butterflies.slice(0, 8):
		var p: Vector3 = b.n.global_position
		_put(p + Vector3(6, -0.9, 0)); await _frames(60)
		p = b.n.global_position
		var near := [INF]
		await _walk(p + Vector3(5, -0.9, 0), p + Vector3(-3, -0.9, 0), 8.0, func(): near[0] = minf(near[0], (b.n.global_position - pl_pos() - Vector3(0, 0.9, 0)).length()))
		n += 1; away += int(b.has("w654"))
		if near[0] < 0.35: print("[w654-test] a butterfly was run through: %.2f m" % near[0])
		await _frames(200)
		back += int(not b.has("w654"))
	print("[w654-test] running at %d butterflies: %d scattered, %d back on their way after" % [n, away, back])
	_ok("butterflies scatter and come back", away >= n - 1 and back == n)

# ---------------------------------------------------------------- stills
func _still(g: Array, nm: String) -> void:
	var c := Vector3.ZERO
	for b in g: c += b.n.global_position
	c /= g.size()
	var pp := pl_pos()
	var side := (pp - c); side.y = 0; side = side.normalized().rotated(Vector3.UP, 1.1)
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam)
	cam.fov = 40; cam.global_position = c + side * 4.2 + Vector3(0, 1.5, 0); cam.look_at(c + Vector3(0, 0.15, 0)); cam.make_current()
	RenderingServer.render_loop_enabled = true
	await _frames(2); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + "/" + nm + ".png")
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); await _frames(1)
	print("[w654-test] still ", nm)
