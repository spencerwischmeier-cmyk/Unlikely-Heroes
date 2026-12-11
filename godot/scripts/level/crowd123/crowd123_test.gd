extends Node
## `--crowd123-test` (headless, with --no-title --no-bots --no-cutscenes --no-capture --save=<name>): checks
##  - POSTURE: the nearest people are put into the clips that bend the most (run, cower, idle, sneak ...) at several phases; the
##    hips-to-head line after the cap stays inside the caps (and the cap really had something to do on the bent clips)
##  - LENS: a person stood on the lens is hidden within a frame and shown again once the view is clear
##  - LENS (line): a person standing between the lens and Vesk is hidden; one beside the line is not

var D: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[crowd123-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

## is any of the person's meshes on a render layer?
func _drawn(n: Node) -> bool:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if (m as VisualInstance3D).layers != 0: return true
	return false

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

## each frame run `place`, until `cond` holds for 3 frames in a row (true) or 20 s of wall time pass (false)
func _until(place: Callable, cond: Callable) -> bool:
	var t0 := Time.get_ticks_msec()
	var ok := 0
	while Time.get_ticks_msec() - t0 < 20000:
		place.call()
		await get_tree().process_frame
		ok = ok + 1 if cond.call() else 0
		if ok >= 3: return true
	return false

func _run() -> void:
	for i in 3000:
		if D.crowd != null and D.crowd.get("ready_") == true and Game.player != null and D.crowd.people.size() >= 12: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _frames(30)
	var pl = Game.player
	Game.input_locked = true
	var crowd = D.crowd
	_check("crowd found (%d people)" % crowd.people.size(), crowd.people.size() >= 12)
	# put Vesk beside someone and let the camera settle
	var pick = null
	for p in crowd.people: if p.state != "gone" and is_instance_valid(p.node): pick = p; break
	pl.global_position = (pick.node as Node3D).global_position + Vector3(0, 0.1, 4.0)
	pl.velocity = Vector3.ZERO
	await _frames(120)
	# ---- posture
	crowd.paused = true
	var worst_p := 0.0; var worst_r := 0.0; var pre_p := 0.0; var pre_r := 0.0; var n_samples := 0
	var clips := ["run", "cower", "idle", "sneak", "run2", "shout", "hop", "carry", "look", "wave"]
	var spots: Array = []
	for p in crowd.people: if p.state != "gone" and is_instance_valid(p.node): spots.append(p)
	for hop in 4:
		var sp = spots[(hop * 9) % spots.size()]
		pl.global_position = (sp.node as Node3D).global_position + Vector3(0, 0.1, 3.0)
		await _frames(100)
		for round_ in 3:
			for e in D.mods:
				if e.m == null or not e.m.active or not is_instance_valid(e.n) or e.ap == null: continue
				e.m.probe = true
				var cn: String = clips[(round_ * 3 + int(e.n.get_instance_id())) % clips.size()]
				if e.p != null: e.p.anim = cn
				if e.ap.has_animation(cn):
					e.ap.play(cn); e.ap.seek(randf() * maxf(e.ap.current_animation_length, 0.1), true)
			await _frames(6)
			for e in D.mods:
				if e.m == null or not e.m.active or not is_instance_valid(e.n) or e.ap == null: continue
				var m = e.m
				var cower: bool = String(e.ap.current_animation) == "cower"
				n_samples += 1
				var pm: float = 0.55 if cower else 0.4
				var rm: float = 0.16 if cower else 0.1
				pre_p = maxf(pre_p, m.pitch); pre_r = maxf(pre_r, absf(m.roll))
				worst_p = maxf(worst_p, maxf(m.post_pitch - pm, -m.post_pitch - 0.22))
				worst_r = maxf(worst_r, absf(m.post_roll) - rm)
	print("[crowd123-test] posture samples %d, before max pitch %.2f roll %.2f, worst excess after: pitch %.3f roll %.3f" % [n_samples, pre_p, pre_r, worst_p, worst_r])
	_check("posture modifiers running (%d samples)" % n_samples, n_samples >= 8)
	_check("the cap had something to do (before: pitch %.2f roll %.2f)" % [pre_p, pre_r], pre_p > 0.4 or pre_r > 0.3)
	_check("forward pitch capped (excess %.3f <= 0.06)" % worst_p, worst_p <= 0.06)
	_check("side roll capped (excess %.3f <= 0.05)" % worst_r, worst_r <= 0.05)
	# ---- lens
	pl.global_position = (pick.node as Node3D).global_position + Vector3(0, 0.1, 4.0)
	await _frames(100)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var who = null
	for p in crowd.people:
		if p.state != "gone" and is_instance_valid(p.node) and p != pick: who = p; break
	crowd.paused = true
	who.state = "react"
	# conditions are waited on (wall-time cap 20 s), and the person is re-placed against the CURRENT lens every frame, so a slow
	# machine (camera and scans lagging) cannot flip a result
	var at_lens := func(): who.pos = D._lens + Vector3(0, -1.2, 0); who.node.global_position = who.pos
	var gone_far := func(): who.pos = D._lens + Vector3(14, -1.2, 0); who.node.global_position = who.pos
	var on_line := func():
		var m: Vector3 = (D._vesk + D._lens) * 0.5; m.y = D._vesk.y - 1.2
		who.pos = m; who.node.global_position = m
	var aside := func():
		var m: Vector3 = (D._vesk + D._lens) * 0.5; m.y = D._vesk.y - 1.2
		who.pos = m + (D._vesk - D._lens).cross(Vector3.UP).normalized() * 3.0; who.node.global_position = who.pos
	var hid_ok := await _until(at_lens, func(): return not _drawn(who.node))
	_check("a person on the lens is hidden", hid_ok)
	var shown_ok := await _until(gone_far, func(): return _drawn(who.node))
	_check("and shown again once the view is clear", shown_ok)
	var line_hidden := await _until(on_line, func(): return not _drawn(who.node))
	print("[crowd123-test] lens %s vesk %s who %s blocks %s cand %d vis %s" % [D._lens, D._vesk, who.node.global_position, D._blocks(who.node), D.cand.size(), _drawn(who.node)])
	var side_shown := await _until(aside, func(): return _drawn(who.node))
	_check("a person in the line to Vesk is hidden (hid %s) and one 3 m aside is not (%s)" % [line_hidden, side_shown], line_hidden and side_shown)
	crowd.paused = false
	print("[crowd123-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(1 if _fails > 0 else 0)
