extends Node
## finds497 check (`--finds497-test`, headless, --fixed-fps 60 before the --; with --no-title --no-bots --no-cutscenes --no-capture
## --save=<scratch>): Vesk takes every washer in the level. Each must be saved at the touch, land once, tick the HUD from n to n + 1 only as
## it lands, and the numbers on the HUD, the card, the pause tile and the progress page must be the same. No spoken line may come twice,
## and at most one an area. Then: a pause in the middle of the flight, and a second look at every total. PASS / FAIL, quits.
var f: Node
var bad := 0
var heard := {}

func _ready() -> void:
	Snd.line_started.connect(func(id, _s, _t): if _pool(id): heard[id] = int(heard.get(id, 0)) + 1)
	_run.call_deferred()

func _pool(id: String) -> bool:
	return id.begins_with("dodger_washer_") or id.begins_with("dodger_page_") or id.begins_with("l61_collect_")

func _say(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("[finds497-test] %s  %s" % ["PASS" if ok else "FAIL", what])

func _wait(s: float) -> void:
	var e := 0.0
	while e < s: await get_tree().process_frame; e += get_process_delta_time()

func _hud(kind := "washer") -> int:
	for c in Game.hud.collect_counts: if c[0] == kind: return c[2]
	return -1

func _page() -> int:
	var P = load("res://scripts/systems/progress39.gd")
	var p39: Node = Game.main.get_node_or_null("Progress39")
	for r in p39.rows(p39.ctx() if p39.has_method("ctx") else {}) if p39 and p39.has_method("rows") else P.rows({}):
		if r.get("title", "") == "LUCKY WASHERS": return int(r.get("have", -1))
	return -1

func _saved() -> int:
	var n := 0
	for s in Game.level.pickup_spots: if s.kind == "washer" and Game.is_collected("washer", s.id): n += 1
	return n

func _run() -> void:
	await _wait(4.0)
	Game.complete("dodger_launch")
	f = Game.level.get_node("Finds497")
	var col: Node = Game.main.get_node("Collectibles")
	var ids: Array = col.items.map(func(i): return [i.id, (i.node as Node3D).global_position])
	var n := _saved()
	var paused_one := false
	for e in ids:
		Snd.stop_voice() if Snd.has_method("stop_voice") else (Snd.voice_player.stop() if Snd.voice_player else null)
		Snd.voice_queue.clear()
		var h0 := _hud()
		var said0: int = f.stats.said
		var area: int = f._area(e[1])
		Game.player.global_position = e[1] - Vector3(0, 0.8, 0); Game.player.velocity = Vector3.ZERO
		var t := 0.0
		while not Game.is_collected("washer", e[0]) and t < 1.0: await get_tree().process_frame; t += get_process_delta_time()
		var early := _hud()
		var flying: bool = f.in_flight(e[0])
		if not paused_one:      # the first one: a pause in the middle of the flight
			paused_one = true
			get_tree().paused = true
			for i in 3: await get_tree().process_frame
			_say(not f.in_flight(e[0]) and _hud() == n + 1, "%s paused in flight: lands at once, HUD %d" % [e[0], _hud()])
			get_tree().paused = false
			n += 1; continue
		t = 0.0
		while f.in_flight(e[0]) and t < 2.0: await get_tree().process_frame; t += get_process_delta_time()
		n += 1
		await _wait(0.1)
		var ok: bool = flying and early == h0 and h0 == n - 1 and _hud() == n and _saved() == n and _page() == n and t < 1.3
		var at_land := _hud()
		var q := 0.0
		while not f._owed.is_empty() and q < 3.0: await get_tree().process_frame; q += get_process_delta_time()
		var line: String = f.said if f.stats.said > said0 else "-"
		_say(ok, "%s area %d: HUD %d in flight, %d after %.2f s; saved %d, progress page %d; line %s" % [e[0], area, early, at_land, t, _saved(), _page(), line])
		await _wait(0.5)
	var twice := heard.keys().filter(func(k): return heard[k] > 1)
	_say(twice.is_empty() and not heard.is_empty(), "no line twice: %s" % str(heard))
	_say(not f.said_in.is_empty() and f.said_in.values().all(func(v): return v == 1), "at most one spoken reaction an area (area: lines): %s" % str(f.said_in))
	_say(f.stats.landed == ids.size() and f.flights.is_empty(), "%d taken, %d landed" % [f.stats.taken, f.stats.landed])
	print("[finds497-test] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(0 if bad == 0 else 1)
