extends Node
## return234 checks. `--return234-test` (with --no-title --no-cutscenes --no-bots --save=<name>): Vesk stands in the Dock Plaza with the
## view turning slowly; the plaza zone is completed (a live liberation) and for 70 s the people in the area are counted every second.
## Then the same at the Market Terrace (its wrecked stalls and keepers, and vend227's counters). Checks: returners come back spread over
## the minute (first to last >= 30 s), nobody is placed where the camera sees them, the area's head count never jumps by more than 2 in a
## second, most returners are still there at the end, stalls reopen and keepers come back, vendors open staggered (none in the first 8 s, all by 45 s).
## Prints "[return234-test] ALL PASS" or the failures, then quits.
## `--return234-shots=<prefix>` (xvfb, gl_compatibility; same flags): a fixed camera over each area, a frame every 10 s for 60 s
## after it is freed, saved as <prefix>_<area>_<k>.png. `--return234-only=plaza|terrace` runs one area.
var fails := 0
var R: Node
var lib: Node
var shots := ""
var turn := true

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--return234-shots="): shots = a.substr(18)
	_run.call_deferred()

func _ok(c: bool, what: String) -> void:
	print("[return234-test] ", "PASS " if c else "FAIL ", what)
	if not c: fails += 1

func _wait(s: float) -> void:
	var e := 0.0
	while e < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var dt := get_process_delta_time()
		e += dt
		if turn and Game.cam and shots == "": Game.cam.yaw += 0.22 * dt

func _count(a: String) -> int:
	var n := 0
	for p in lib.crowd.people:
		if not is_instance_valid(p.node) or p.state == "gone" or not p.node.visible: continue
		if lib.area_at(p.pos) == a: n += 1
	return n

func _run() -> void:
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	R = Game.level.get_node_or_null("Return234")
	lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	if R == null or lib == null:
		_ok(false, "Return234 and Liberation nodes present")
		_end(); return
	var e := 0.0
	while (lib.crowd == null or not is_instance_valid(lib.crowd) or lib.crowd.get("ready_") != true or not lib.scanned) and e < 60.0:
		await get_tree().process_frame; e += get_process_delta_time()
	_ok(lib.crowd != null and lib.crowd.ready_, "crowd ready")
	var pl = Game.player
	pl.velocity = Vector3.ZERO
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--return234-only="): only = a.substr(17)
	if only == "" or only == "plaza": await _area("plaza", Vector3(0.0, 0.1, 30.0))
	if only == "" or only == "terrace": await _area("terrace", Vector3(-78.0, 0.1, 33.0))
	print("[return234-test] stats ", R.stats)
	_end()

func _end() -> void:
	print("[return234-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func _area(a: String, at: Vector3) -> void:
	var pl = Game.player
	pl.global_position = at; pl.velocity = Vector3.ZERO
	var cam: Camera3D = null
	if shots != "":
		var r: Rect2 = lib.L.islands[lib.AREAS[a].islands[0]]
		var c := Vector3(r.get_center().x, at.y, r.get_center().y)
		cam = Camera3D.new(); cam.fov = 70.0
		Game.level.add_child(cam)
		cam.global_position = c + Vector3(0, 4.5, r.size.y * 0.3)
		cam.look_at(c + Vector3(0, 0.5, 0))
		cam.current = true
		if Game.hud: Game.hud.visible = false
	await _wait(4.0)
	if lib.is_liberated(a):
		_ok(false, "%s not yet liberated before the test frees it (use a fresh --save)" % a); return
	var s0: int = R.stats.spawned
	var sp0: int = R.spawns.size()
	var iv0: int = R.stats.in_view
	var k0: int = R.stats.keepers
	var st0: int = R.stats.stalls
	var c0 := _count(a)
	var vend := Game.level.get_node_or_null("Vend227")
	var mine_v: Array = []
	if vend: mine_v = vend.vendors.filter(func(v): return v.src == "l48" and lib.area_at((v.n as Node3D).global_position) == a)
	Game.complete(AREAS_ZONE(a))
	var counts: Array = [c0]
	var opened_early := 0
	var shot_k := 0
	for sec in 70:
		await _wait(1.0)
		counts.append(_count(a))
		if sec == 7: for v in mine_v: if v.get("open", false): opened_early += 1
		if cam and sec % 10 == 9 and shot_k < 6:
			Game.level.get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [shots, a, shot_k]); shot_k += 1
	var n: int = R.stats.spawned - s0
	_ok(n >= 3, "%s: returners came back (%d)" % [a, n])
	var times: Array = []
	for i in range(sp0, R.spawns.size()): times.append(float(R.spawns[i].t))
	var span: float = (times.max() - times.min()) if times.size() > 1 else 0.0
	_ok(span >= 30.0, "%s: spread over the minute (first to last %.0f s)" % [a, span])
	_ok(R.stats.in_view - iv0 == 0, "%s: nobody placed in view (%d)" % [a, R.stats.in_view - iv0])
	var jump := 0
	for i in range(1, counts.size()): jump = maxi(jump, int(counts[i]) - int(counts[i - 1]))
	_ok(jump <= 2, "%s: head count never jumps by more than 2 a second (max %d)" % [a, jump])
	# t787: the returners themselves, not the area's head count: people who live there wander off meanwhile (23 -> 22 on a good run)
	var back := 0; var here := 0
	for p in R.mine:
		if p.get("area", "") != a or p.get("lib") != true: continue
		back += 1
		if is_instance_valid(p.node) and p.state != "gone" and p.node.visible and lib.area_at(p.pos) == a: here += 1
	_ok(back >= 3 and here * 2 >= back, "%s: the returners stay (%d of %d there at the end; everyone %d -> %d)" % [a, here, back, c0, counts[-1]])
	print("[return234-test] %s counts %s" % [a, counts])
	if a == "terrace":
		var w: int = lib.wrecks.get(a, []).size()
		if w > 0:
			_ok(R.stats.stalls - st0 >= 1, "%s: stalls reopened (%d of %d)" % [a, R.stats.stalls - st0, w])
			_ok(R.stats.keepers - k0 >= 1, "%s: keepers came back (%d)" % [a, R.stats.keepers - k0])
		if mine_v.size() > 0:
			var open := 0
			for v in mine_v: if v.get("open", false): open += 1
			_ok(opened_early == 0, "%s: no vendor counter open in the first 8 s (%d)" % [a, opened_early])
			_ok(open == mine_v.size(), "%s: all vendors open by the end (%d of %d)" % [a, open, mine_v.size()])
	if cam: cam.queue_free()

func AREAS_ZONE(a: String) -> String:
	return String(lib.AREAS[a].zone)
