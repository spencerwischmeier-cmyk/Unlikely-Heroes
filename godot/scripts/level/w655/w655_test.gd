extends Node
## w655 check (dev). `--w655-test --no-title --no-bots --no-cutscenes --no-capture --save=x`, headless, --fixed-fps 60. The level is set to
## finished (as a Continue after the Crane Bot), Vesk stands on Pier A for two and a half minutes, then in the depot. Measured from outside,
## so the same run with --no-w655 gives the "before" numbers (its PASS lines then fail: that is the difference).
## `--w655-shots=<dir>` (xvfb, --draw309-pc): stills of the pier while a shuttle is in.
const F := preload("res://scripts/level/flake265/flake265.gd")
var L
var _fails := 0
var _dir := ""

func _ok(n: String, ok: bool) -> void:
	print("[w655-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--w655-shots="): _dir = a.substr(13)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	if _dir != "": DirAccess.make_dir_recursive_absolute(_dir); RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _put(p: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation(); Game.cam.snap(pl)

func _run() -> void:
	await _frames(300)
	var W = L.get_node_or_null("W655")
	var crowd = L.get_node_or_null("Panic/Crowd"); var evac = L.get_node_or_null("Panic/Evac"); var A = L.find_child("DocksAnim", true, false)
	for i in 4000:
		if crowd.ready_: break
		await _frames(1)
	print("[w655-test] w655 ", "off" if W == null else "on", "; before the boss it does nothing: ", W == null or not W.on)
	_ok("asleep before the Crane Bot falls", W == null or not W.on)
	Game.story.finished = true
	L.get_node("Panic")._calm()      # (end242 does this in play)
	Game.player.set_physics_process(false); Game.input_locked = false
	var foot: Vector3 = evac.FOOT
	_put(foot + Vector3(5.0, 0.0, -7.0))
	var m: Array = []
	for r in A.loopers: if (r.pts.size() == 2 or (r.node as Node).get_children().any(func(c): return c is AnimatableBody3D)) and r.node.get_child_count() > 0: m.append(r)
	var still := {}; var touch := 0; var frames := 0
	var visits := 0; var was := ""; var off := {}; var alone := 0; var got := 0; var stuck := 0; var in_air := 0; var jump := 0.0; var others := 0; var rides := 0
	var last := {}
	var shots := 0
	for k in 60 * (150 if _dir == "" else 70):
		await _frames(1)
		frames += 1
		if evac.state != was:
			was = evac.state
			if was == "board": visits += 1; got = 0
			if was == "close" and got == 0: alone += 1
		for i in m.size():
			var p: Vector3 = m[i].node.global_position
			if last.has(i) and p.distance_to(last[i]) < 0.0015: still[i] = still.get(i, 0) + 1
			last[i] = p
		for i in crowd.people.size():
			var p: Dictionary = crowd.people[i]
			if not p.node.visible or not p.active: continue
			if was == "board" and p.state == "board" and off.get(i, 0) == 0: off[i] = 0; got += 1; rides += 1
			if off.has(i):
				off[i] = off[i] + 1 if p.state == "board" else 0      # frames of this way down
				var key := "p%d" % i      # (once down they are the crowd's: clip231, crowd488 and life496 may set anyone a cell aside)
				if last.get(key + "f", -9) == k - 1 and p.state == "board" and (p.pos as Vector3).distance_to(evac.HATCH) > 3.0: jump = _far(jump, p, last[key])
				last[key] = p.pos; last[key + "f"] = k
				if p.state == "board" and off[i] > 60 * 14: stuck += 1
			elif p.state == "walk":      # everyone else, for comparison: how big a step do other systems make people take?
				var key2 := "q%d" % i
				if last.get(key2 + "f", -9) == k - 1:
					var d2: float = (p.pos as Vector3).distance_to(last[key2])
					if d2 > 0.6: others += 1
				last[key2] = p.pos; last[key2 + "f"] = k
			for j in m.size():
				if m[j].pts.size() > 2 or i < 0:
					var d: Vector3 = p.pos - (m[j].node as Node3D).global_position
					if absf(d.y) < 1.0 and Vector2(d.x, d.z).length() < 0.8: touch += 1
		if _dir != "" and was == "board" and shots < 6 and k % 75 == 0 and evac.t < 17.0 and evac.t > 6.0:
			await _still(evac, "pier_%d" % shots); shots += 1
	if _dir != "": get_tree().quit(0); return
	var cases := 0
	for p in crowd.people: if p.luggage != null and p.luggage.visible and p.state != "walk" and p.state != "board" and p.state != "queue": cases += 1
	print("[w655-test] %d s on the pier: %d shuttles in, %d of them with nobody getting on or off, %d people came off, longest step in a frame on the way down %.2f m, stuck %d, standing about with a case at the end %d" % [frames / 60, visits, alone, rides, jump, stuck, cases])
	var st := []
	for i in m.size(): st.append("%s %d%%" % [_nm(m[i].node), 100 * still.get(i, 0) / frames])
	print("[w655-test] steps over 0.6 m in a frame by people who did not come off a shuttle: ", others)
	print("[w655-test] standing still: ", ", ".join(st), "; person-frames within 0.8 m of a machine's middle: ", touch)
	_ok("shuttles bring people home", visits > 0 and rides >= visits * 3 and alone == 0)
	_ok("nobody jumps or gets stuck", jump < 0.6 and stuck == 0 and cases == 0)
	_ok("every machine stops to load and still works", range(m.size()).all(func(i): return still.get(i, 0) > frames * 0.05 and still.get(i, 0) < frames * 0.75))
	# Vesk in front of each machine with a body: does it stop, and go on once he is gone?
	var gave := 0; var on := 0; var n := 0
	for r in m:
		if r.pts.size() == 2 and r.node.get_children().all(func(c): return not c is AnimatableBody3D): continue
		n += 1
		var a := Vector3.ZERO
		for go in 3:      # (it may turn a corner just as he is put there: then once more)
			a = r.node.global_position
			for i in 900:      # until it is on its way
				await _frames(1)
				var b: Vector3 = r.node.global_position
				if b.distance_to(a) > 0.018: break
				a = b
			a = r.node.global_position; await _frames(6)
			var dir: Vector3 = (r.node.global_position - a).normalized()
			_put(r.node.global_position + dir * 2.6 + Vector3(0, 0.05, 0)); await _frames(100)
			a = r.node.global_position; await _frames(60)
			if (r.node.global_position as Vector3).distance_to(a) < 0.05: gave += 1; break
			print("[w655-test] %s went on past him at %s, he is at %s" % [_nm(r.node), a.snapped(Vector3.ONE * 0.1), Game.player.global_position.snapped(Vector3.ONE * 0.1)])
			_put(foot + Vector3(5, 0, -7)); await _frames(60)
		_put(foot + Vector3(5, 0, -7))
		for i in 60 * 20:      # (it may be loading, or have people in front of it)
			await _frames(1)
			if (r.node.global_position as Vector3).distance_to(a) > 0.5: on += 1; break
	print("[w655-test] Vesk 2.6 m in front of %d machines: %d stopped for him, %d went on after" % [n, gave, on])
	_ok("they stop for Vesk and go on after", gave == n and on == n)
	if W != null: print("[w655-test] ", W.stats)
	print("[w655-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

func _far(jump: float, p: Dictionary, was: Vector3) -> float:
	var d := (p.pos as Vector3).distance_to(was)
	if d > 0.6: print("[w655-test] a step of %.2f m by a %s, %s, %s -> %s, Vesk at %s" % [d, p.species, p.state, was, p.pos, Game.player.global_position])
	return maxf(jump, d)

func _nm(n: Node) -> String:
	for c in n.get_children(): if String(c.name).begins_with("D_"): return String(c.name).substr(2)
	return "trolley"

func _still(evac, nm: String) -> void:
	var f: Vector3 = evac.FOOT
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam)
	cam.fov = 55; cam.global_position = f + Vector3(-1.8, 2.1, -5.0); cam.look_at(f + Vector3(0.1, 1.1, 1.5)); cam.make_current()
	RenderingServer.render_loop_enabled = true
	await _frames(2); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + "/" + nm + ".png")
	RenderingServer.render_loop_enabled = false
	cam.queue_free(); await _frames(1)
	print("[w655-test] still ", nm)
