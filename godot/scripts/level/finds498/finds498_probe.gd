extends Node
## finds498 dev tool, headless, with --no-bots --no-cutscenes --no-capture --save=<name>:
##   `--no-title --finds498-make=story|all`   writes a finished save and quits. story: every zone done, nothing found. all: also every washer
##                                            this level has, its one-off finds, the Gripe and gold in the side jobs (the page stays behind the vault)
##   `--auto-continue --finds498-check`       Continue on that save: the lamps, the HUD, the pause tile and the progress page agree with it. PASS / FAIL.
##   `--no-title --finds498-cost`             what finds496 and finds497 add on this tier: nodes, lights, materials, script time a frame, a pickup's nodes
const P39 := preload("res://scripts/systems/progress39.gd")
var bad := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds498-make="): _make(a.substr(16))
		elif a == "--finds498-check": _check()
		elif a == "--finds498-cost": _cost()

func _say(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("[finds498] %s  %s" % ["PASS" if ok else "FAIL", what])

func _secs(s: float) -> void:
	var e := 0.0
	while e < s: await get_tree().process_frame; e += get_process_delta_time()

func _make(what: String) -> void:
	await _secs(3.0)
	for z in Game.level.zones: Game.complete(z.id)
	Game.complete("dodger_launch")
	for k in ["hint:dodger_ping", "seen:roller"]: Game.data.collected[k] = true
	if what == "all":
		for s in Game.level.pickup_spots: if s.kind == "washer": Game.collect("washer", s.id)
		for a in Game.main.get_node("Menus").FIND_AREAS:
			for k in (a.keys as Array) + (a.get("more", []) as Array): Game.data.collected[k] = true
		for i in 10: Game.main.get_node("Collectibles").add_gripe("return_to_sender")
		var jobs: Node = Game.main.get_node_or_null("SideJobs")
		if jobs: for j in jobs.active(): jobs._set_record(j.id, { done = true, gold = true })
	Game.save()
	print("[finds498] save '%s' written: %s" % [what, Game.SAVE_PATH]); get_tree().quit()

func _saved() -> int:
	return Game.level.pickup_spots.filter(func(s): return s.kind == "washer" and Game.is_collected("washer", s.id)).size()

func _check() -> void:
	await _secs(12.0)
	var menus: Node = Game.main.get_node("Menus")
	var n := _saved()
	_say(Game.is_complete("yard"), "the finished save is loaded (%d washers in it)" % n)
	var hud := -1
	for c in Game.hud.collect_counts: if c[0] == "washer": hud = c[2]
	var page := -1
	for r in P39.rows(menus.progress_ctx()): if r.title == "LUCKY WASHERS": page = r.have
	_say(hud == n and page == n, "HUD %d, progress page %d, save %d" % [hud, page, n])
	var f: Node = Game.level.get_node_or_null("Finds496")
	if f:
		var wrong: Array = f.spots.filter(func(s): return s.lit != Game.is_collected("washer", s.id)).map(func(s): return s.id)
		_say(wrong.is_empty(), "lamps lit %d, washers taken at lamps %d, wrong: %s" % [f.spots.filter(func(s): return s.lit).size(), f.spots.filter(func(s): return Game.is_collected("washer", s.id)).size(), wrong])
		_say(f.stats.beat == 0, "nothing played by itself: %s" % f.stats)
	print("[finds498] check %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad)); get_tree().quit(0 if bad == 0 else 1)

func _time(n: Node, args := [0.0]) -> float:
	if n == null: return 0.0
	var t0 := Time.get_ticks_usec()
	for i in 2000: n._process(args[0])
	return (Time.get_ticks_usec() - t0) / 2000.0

func _cost() -> void:
	await _secs(6.0)
	var D := preload("res://scripts/device.gd")
	var f: Node = Game.level.get_node_or_null("Finds496")
	var g: Node = Game.level.get_node_or_null("Finds497")
	print("[finds498] tier %s: finds496 %s, finds497 %s" % [D.tier(), f != null, g != null])
	if f:
		var geo := 0; var tris := 0
		for q in f.spots:
			var l: Node = Game.level.get_node_or_null("Lamp_" + str(q.id))
			if l == null or l.get_child_count() < 2: print("[finds498] lamp %s: its parts sit elsewhere (merged): %s" % [q.id, l.get_children() if l else "no node"])
		for l in Game.level.get_children():
			if String(l.name).begins_with("Lamp_"):
				for m in l.get_children(): if m is MeshInstance3D: geo += 1; tris += m.mesh.get_faces().size() / 3
		print("[finds498] finds496: %d lamps, %d mesh instances, %d triangles in all, real light: %s" % [f.spots.size(), geo, tris, f.light != null])
		var m0 := OS.get_static_memory_usage()
		var twin: Node = load("res://scripts/level/finds496/finds496.gd").new(); twin.setup(Game.level)
		print("[finds498] finds496 memory on the engine's side: %.0f KB" % ((OS.get_static_memory_usage() - m0) / 1024.0))
		twin.free()
	# (0.0165: a frame of play, so the ten-a-second look round is in the average)
	print("[finds498] script time a frame: finds496 %.2f us, finds497 %.2f us" % [_time(f, [0.0165]), _time(g, [0.0165])])
	get_tree().quit()
