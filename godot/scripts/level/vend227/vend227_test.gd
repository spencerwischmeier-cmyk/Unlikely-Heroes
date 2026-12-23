extends Node
## vend227 checks. `--vend227-test` (with --no-title --no-cutscenes --no-bots --life43-calm --liberate=terrace,plaza --save=<name>): Vesk
## stands ~10 m from the
## (without --liberate it only checks that nobody works while the market still panics)
## market stalls for 40 s, then at the Dock Plaza cart for 30 s; checks that each vendor runs its loop (several states, more than one
## clip, offsets under 0.5 m), that a bot (a stand-in node in the "bots" group) next to a vendor stops the work at once and the vendor
## ducks, and that it picks up again when the bot is gone. Prints "[vend227-test] ALL PASS" or the failures, then quits.
## `--vend227-shots=<prefix>` (xvfb, gl_compatibility; same flags): 4 frames 1.5 s apart of each terrace vendor and the plaza cart.
var fails := 0
var V: Node

func _ready() -> void:
	_run.call_deferred()

func _ok(c: bool, what: String) -> void:
	print("[vend227-test] ", "PASS " if c else "FAIL ", what)
	if not c: fails += 1

func _wait(s: float) -> void:
	var e := 0.0
	while e < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		e += get_process_delta_time()

func _put(p: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO

func _run() -> void:
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	V = Game.level.get_node_or_null("Vend227")
	var shots := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--vend227-shots="): shots = a.substr(16)
	if V == null:
		_ok(OS.get_cmdline_user_args().has("--no-vend227"), "Vend227 node present (absent only with --no-vend227)")
		print("[vend227-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails); get_tree().quit(1 if fails else 0); return
	_put(Vector3(-78.0, 0.1, 33.0))
	await _wait(3.0)
	if shots != "": await _shots(shots); get_tree().quit(); return
	var l48: Array = V.vendors.filter(func(v): return v.src == "l48")
	# life48 asks for three, but the goat's place (-104.6, 53.9) is on a 1.2 m wall since closeup392 moved him, so he is never built
	_ok(l48.size() >= 2, "market stall vendors found (%d of 3)" % l48.size())
	var lib_arg := false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--liberate="): lib_arg = true
	if not lib_arg:
		# the market still panics (stalls knocked over): nobody works a counter
		await _wait(15.0)
		var started := 0
		for v in l48: started += int(v.n_states)
		_ok(started == 0, "while the market still panics no vendor works (%d loop steps)" % started)
		print("[vend227-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails); get_tree().quit(1 if fails else 0); return
	var seen: Array = []
	var maxx := 0.0
	var n0: Array = []
	for v in l48: seen.append({}); n0.append(v.n_states)
	for k in 160:
		await _wait(0.25)
		for i in l48.size():
			seen[i][String(l48[i].rec.base)] = true
			maxx = maxf(maxx, absf(float(l48[i].x)))
	for i in l48.size():
		var v: Dictionary = l48[i]
		_ok(v.n_states - n0[i] >= 3, "%s vendor changed work %d times in 40 s" % [v.sp, v.n_states - n0[i]])
		_ok(seen[i].size() >= 2, "%s vendor used clips %s" % [v.sp, seen[i].keys()])
	_ok(maxx <= 0.45, "offset along the counter stays small (max %.2f m)" % maxx)
	# a bot next to the first vendor: work stops, the vendor ducks
	var v0: Dictionary = l48[0]
	var like := GDScript.new(); like.source_code = "extends Node3D\nvar dead := false\n"; like.reload()      # ears326 asks every bot if it is dead
	var fake := Node3D.new(); fake.set_script(like); fake.add_to_group("bots"); Game.level.add_child(fake)
	fake.global_position = (v0.n as Node3D).global_position + Vector3(3, 0, 0)
	await _wait(1.2)
	_ok(not v0.work and String(v0.rec.base) == "idle", "work stops with a bot 3 m away (work %s, base %s)" % [v0.work, v0.rec.base])
	_ok(String(v0.rec.clip) == "cower", "and the vendor ducks (life48 clip %s)" % v0.rec.clip)
	fake.queue_free()
	await _wait(6.0)
	_ok(v0.work, "work picks up again once the bot is gone")
	# a market that still panics: no work (checked through the same test the loop uses)
	# the Dock Plaza cart
	_put(Vector3(13.0, 0.1, 28.0))
	await _wait(4.0)
	var l43: Array = V.vendors.filter(func(v): return v.src == "l43")
	_ok(l43.size() >= 1, "Dock Plaza cart vendor found (%d)" % l43.size())
	if l43.size() >= 1:
		var c: Dictionary = l43[0]
		var n1: int = c.n_states
		var clips := {}
		for k in 100:
			await _wait(0.25)
			clips[String(c.rec.clip)] = true
		_ok(c.n_states - n1 >= 3, "cart vendor changed work %d times in 25 s" % (c.n_states - n1))
		_ok(clips.size() >= 2, "cart vendor used clips %s" % [clips.keys()])
	print("[vend227-test] stats ", V.stats)
	print("[vend227-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(1 if fails else 0)

func _shots(prefix: String) -> void:
	var cam := Camera3D.new(); Game.level.add_child(cam); cam.fov = 55.0
	var list: Array = []
	for v in V.vendors: list.append(v)
	for v in list:
		var n: Node3D = v.n
		var at := n.global_position
		var fwd := Vector3(sin(float(v.yaw_w)), 0, cos(float(v.yaw_w)))
		_put(at + fwd * 11.0 + fwd.cross(Vector3.UP) * 3.0)
		cam.global_position = at + fwd * 3.6 + Vector3(0, 1.7, 0) + fwd.cross(Vector3.UP) * 1.2
		cam.look_at(at + Vector3(0, 1.0, 0))
		cam.make_current()
		await _wait(2.0)
		for k in 4:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
			img.save_png("%s_%s_%s_%d.png" % [prefix, v.src, v.sp, k])
			print("[vend227-shots] %s %s frame %d: state %s clip %s x %.2f" % [v.src, v.sp, k, v.st, v.clip, v.x])
			await _wait(1.5)
