extends "res://scripts/level/roam496/roam496_probe.gd"
## roam499 probe: what the objective, the Ping and LEVEL PROGRESS say from "everything found, no run tried" to "all five run".
## `--auto-continue --no-cutscenes --no-capture --save=<copy of a finished save> --roam499-probe`. Four runs are put in the save by hand, the
## fifth is really run (and then beaten). `--no-roam499` beside it is the control: the checks fail.
## `--roam499-probe=ending`, with a save where all is found but "roam495:all" is not set (a quit right after the last find): the ending
## still plays, once, and the objective moves on to the runs.
const FAR := Vector3(98, 6.2, -38)       # Pier C, 30 m from every pad
var said: Array = []

func _ready() -> void:
	mode = "ending" if OS.get_cmdline_user_args().has("--roam499-probe=ending") else "499"
	Game.objective_set.connect(func(id, tx): said.append([id, tx]))
	process_physics_priority = -55
	_run.call_deferred()

func _run() -> void:
	var ms := Time.get_ticks_msec()
	while R.inst == null or R.inst.pads.is_empty():
		await get_tree().physics_frame
		if Time.get_ticks_msec() - ms > 900000: _check(false, "the pads never came"); _end(); return
	if mode == "ending": await _ending(); _end(); return
	P.inst.bake_now()
	Game.data[R.KEY] = {}
	for it in R495.left():
		match it.kind:
			"job": Game.main.get_node("SideJobs")._set_record(it.id, { done = true, gold = true, best = 4.84 } if it.id != "cams" else { done = true, gold = true })
			"find": Game.data.collected[it.key] = true
			_: Game.collect(it.kind, it.id)
	Game.main.get_node("Collectibles").refresh()
	_go(FAR); await _wait(8.0)
	_check(Game.data.collected.get(R495.DONE_KEY, false), "START everything found")
	_texts("0 of 5")
	_check(R.objective(-1, "Skyharbor") == "5 City Runs left to try", "NONE on Continue: '%s'" % R.objective(-1, "Skyharbor"))
	_check(R.objective(0, "Junkyard").begins_with("5 City Runs left. Next: "), "NONE the junkyard has only side jobs, so it names the next run: '%s'" % R.objective(0, "Junkyard"))
	# four of five: only the plaza's is left
	for r in R.RUNS: if r.id != "plaza": _put(r.id, 20.0)
	await _wait(1.2)
	_texts("4 of 5")
	var plaza: Vector3 = R.def("plaza").pad
	_check(R495.ping_target(FAR) == plaza, "FOUR a Ping on Pier C, by the docks' pad, leads to the plaza's: %s" % [R495.ping_target(FAR)])
	_check(R.objective(2, "Cargo Docks") == "1 City Run left. Next: Plaza Lap", "FOUR at the docks: '%s'" % R.objective(2, "Cargo Docks"))
	_check(R.objective(1, "Skyharbor Plaza") == "Skyharbor Plaza: try the Plaza Lap", "FOUR in the plaza: '%s'" % R.objective(1, "Skyharbor Plaza"))
	_check(String(R.rows()[0].desc).contains("Plaza Lap, not run yet") and R.rows()[0].count == "4/5", "FOUR the progress page: %s | %s" % [R.rows()[0].count, R.rows()[0].desc])
	_check(not Game.data.collected.get(R.ALL_KEY, false), "FOUR nothing about all of them yet")
	var dp: Node = Game.main.get_node("DodgerPing")
	_go(FAR); await _wait(1.0); dp.charge = dp.MAX; dp.try_ping(); await _wait(2.0)
	ms = Time.get_ticks_msec()
	while not (dp.pend as Dictionary).is_empty() and Time.get_ticks_msec() - ms < 20000: await get_tree().physics_frame
	_check(dp.trail.filter(func(m): return m.visible).size() > 0, "FOUR that Ping really lays its trail: %d dots" % dp.trail.filter(func(m): return m.visible).size())
	# the fifth, for real
	var pl: Dictionary = R.def("plaza")
	_go(plaza + Vector3(5, 0.5, 0)); await _wait(4.0)
	await _once(pl)
	var b1 := float(R.record("plaza").get("best", 0.0))
	_check(b1 > 0.0, "FIFTH the Plaza Lap is run in %.2f" % b1)
	_check(not Game.data.collected.get(R.ALL_KEY, false), "FIFTH the card waits for the run's own")
	await _wait(6.0)
	_check(Game.data.collected.get(R.ALL_KEY, false), "FIFTH then all five are said to be done")
	_check(said.size() > 0 and String(said[-1][1]).ends_with("beat %s, Plaza Lap" % R.Jobs.fmt_time(b1)), "FIFTH the objective takes the new time: '%s'" % [said[-1][1] if said else "-"])
	_texts("5 of 5")
	_check(R.objective(-1, "Skyharbor") == "All City Runs done. Beat your best times", "ALL on Continue: '%s'" % R.objective(-1, "Skyharbor"))
	var to = R495.ping_target(plaza)
	_check(to != null and to != plaza, "ALL a Ping on the plaza's pad leads on to another: %s" % [to])
	# every one in turn: a Ping after each never points back at it, and all of them come up
	var seen := {}
	var at := plaza
	for i in 12:
		var n = R495.ping_target(at)
		if n == null: break
		if seen.has(n): break
		for r in R.replays(): if r.pos == n: seen[n] = r.name; R.inst._ran_it(r.name)
		at = n
	_row("  a tour by Ping alone: %s" % [seen.values()])
	_check(seen.size() >= 4, "ALL following the Ping goes round the city, not back and forth (%d places)" % seen.size())
	# beaten: the objective takes the new time, the card for all of them doesn't come again
	Game.data[R.KEY].plaza.best = b1 + 5.0; await _wait(1.2)
	var n0 := said.size()
	await _once(pl); await _wait(6.0)
	var b2 := float(R.record("plaza").get("best", 0.0))
	_check(b2 < b1 + 5.0 and said.size() == n0 + 1 and String(said[-1][1]).contains(R.Jobs.fmt_time(b2)), "BEATEN one new objective, with the new time: %d, '%s'" % [said.size() - n0, said[-1][1]])
	var t0 := said.size(); await _wait(6.0)
	_check(said.size() == t0, "QUIET it isn't said again while nothing changes")
	R.inst.run = { id = "plaza", phase = "go", t = 0.0, next = 0, splits = [] }
	_check(R.ping_target(FAR) == null, "RUNNING a Ping in the middle of a run lays no trail elsewhere")
	R.inst.run = {}
	var us := Time.get_ticks_usec()
	for i in 200: R.inst._bests = {}; R.inst._after()
	_row("COST one look %.3f ms, twice a second" % ((Time.get_ticks_usec() - us) / 200000.0))
	# finds still out there: the runs stay out of the objective
	var k: String = R495.all().filter(func(it): return it.kind == "find")[0].key
	Game.data.collected.erase(k)
	n0 = said.size(); R495.inst.refresh_objective()
	_check(said.size() == n0, "FINDS with something still to find, a run doesn't touch the objective")
	_end()

func _ending() -> void:
	_check(R495.left().is_empty(), "ENDING the save has nothing left to find")
	var early: bool = Game.data.collected.get(R495.DONE_KEY, false)
	await _wait(20.0)
	var words: Array = said.map(func(a): return a[1])
	_check(not early and Game.data.collected.get(R495.DONE_KEY, false), "ENDING it was owed, and it played")
	_check(R495.inst._finish_t < 0.0 and R495.inst._runs_t < 0.0, "ENDING once, nothing still waiting")
	_check(words.any(func(w): return w.contains("you found it all")) and (String(words[-1]).contains("City Run") or String(words[-1]).contains(": try") or String(words[-1]).contains(": beat")), "ENDING the objective moves on to the runs: %s" % [words])

func _put(id: String, best: float) -> void:
	Game.data[R.KEY][id] = { best = best, splits = [] }

func _once(r: Dictionary) -> void:
	await _drive(r, R.course(r), 0); await _wait(0.2)

func _texts(when: String) -> void:
	var f: Font = Game.hud.body
	for i in range(-1, 7):
		var o := R.objective(i, R495.area_name(i))
		var w := f.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x; var w2 := f.get_string_size(o, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_check(o != "" and w <= 540.0 and w2 <= 400.0, "TEXT %s, area %d: '%s' (%d/540, %d/400)" % [when, i, o, w, w2])
	var d: String = R.rows()[0].desc
	_check(f.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x <= 662.0, "TEXT %s, progress page: '%s'" % [when, d])
