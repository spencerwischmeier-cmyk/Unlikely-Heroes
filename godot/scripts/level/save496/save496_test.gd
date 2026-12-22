extends "res://scripts/level/save495/save495_test.gd"
## save496 (`--save496-test=<case,case>`, with --no-capture --save=<name>; NOT --no-title, --no-bots or --no-cutscenes;
## --fixed-fps 60 before the `--`): the save207 / save495 quits in the middle of what can be done outside a fight.
##   run:<id>      a City Run two rings in, quit: called off, no time kept, nothing paid; its pad starts it again after Continue
##   runcount      quit in a City Run's 3-2-1
##   runkeep       a rerun of a City Run that has a time, two rings in: the old time and splits are kept
##   runbest       a City Run finished faster than before, hard quit 0.2 s later: the new time is kept
##   job:<id>      a side job under way (sprint, courier: racing; stamps: two stamped; cams: two smashed), quit
##   jobdone       every side job on gold in the save: their pads look done after Continue (needs jobs496, batch-37)
##   rail:<i>      riding rail i with the level done, quit
##   railst:<i>    the same just after the zone that opens it (0, 6, 9)
## `run`, `job` and `rail` alone run every one. The quit is soft for even cases, the window closed for odd ones;
## `--save496-quit=soft|close|hard` makes it the same for all. Row per case: "[save496] ROW ...".
const S495 := preload("res://scripts/level/save495/save495.gd")
const SJ := preload("res://scripts/systems/side_jobs.gd")
const R496_PATH := "res://scripts/level/roam496/roam496.gd"
const RAIL_ZONES := { 0: "docks", 6: "gardens", 9: "mast" }

var R496: Script = load(R496_PATH) if ResourceLoader.exists(R496_PATH) else null

func _cases() -> Array:
	var want: Array = ["run", "runcount", "runkeep", "runbest", "job", "jobdone", "rail", "railst"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save496-test="): want = Array(a.substr(15).split(",", false))
	var out: Array = []
	for w: String in want:
		match w:
			"run": for r in (R496.RUNS if R496 else []): out.append("run:" + r.id)
			"job": for id in ["sprint", "courier", "stamps", "cams"]: out.append("job:" + id)
			"rail": for i in Game.level.rails.size(): out.append("rail:%d" % i)
			"railst": for i in RAIL_ZONES: out.append("railst:%d" % i)
			_:
				if w.begins_with("rail:") and w.contains("-"):
					for i in range(int(w.substr(5).get_slice("-", 0)), mini(int(w.get_slice("-", 1)) + 1, Game.level.rails.size())): out.append("rail:%d" % i)
				else: out.append(w)
	return out

# ---------------------------------------------------------------- helpers
func _everything() -> Dictionary:
	var all := {}
	for z in Game.level.zones: all["skyharbor:" + z.id] = true
	return all

func _roam() -> Node:
	return R496.inst if R496 else null

func _how() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--save496-quit="): return a.substr(15)
	return "soft" if int(st.i) % 2 == 0 else "close"

func _leave() -> void:
	st.snap.how = _how()
	S495.note_laid()
	st.snap.laid0 = (Game.data.get("laid", []) as Array).size()
	st.snap.want = Game.nuts() + _air()
	if st.snap.how == "close":
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_quit(st.snap.how == "soft")

## the wallet at the quit, and what he still rode over while the picture faded (a laid sprocket: remembered, so paid once)
func _want() -> int:
	var n := int(st.snap.want)
	var have: Array = st.snap.file.get("laid", []) if st.snap.how != "soft" else _file().get("laid", [])
	for i in range(int(st.snap.laid0), have.size()): n += int(S495._laid_value.get(have[i], 0))
	return n

func _put(at: Vector3) -> void:
	Game.player.global_position = at; Game.player.velocity = Vector3.ZERO

## the level done, everything still to find
func _finished(extra := {}) -> void:
	var d := { nuts = 500, completed = _everything(), checkpoint_pos = _cp(0) }
	d.merge(extra, true)
	_write(d)
	await _start_continue()
	await _story_ready()

## nothing of what Vesk was in the middle of is still going
func _idle() -> void:
	var pl: CharacterBody3D = Game.player
	var bad: Array = []
	if pl.riding or pl.get("swing_hook") != null: bad.append("still on a rail or hook")
	for n in ["grind_loop"]:
		var p: AudioStreamPlayer = Snd.loops.get(n)
		if p and p.get_meta("on", false): bad.append("sound %s still on" % n)
	var sj := _jobs()
	if not (sj.run as Dictionary).is_empty(): bad.append("side job %s" % sj.run)
	if float(sj.result.get("t", 0.0)) > 0.0: bad.append("job card %s" % sj.result.get("title"))
	for r in sj.rings: if r.visible: bad.append("a sprint ring shows")
	for pl_ in sj.plates: if pl_.lit: bad.append("a stamp is still lit")
	if sj.drone_snd and is_instance_valid(sj.drone_snd) and sj.drone_snd.volume_db > -5.0: bad.append("the courier still races")
	var r6 := _roam()
	if r6:
		if not (r6.run as Dictionary).is_empty() or not (r6.gates as Array).is_empty(): bad.append("city run %s" % r6.run)
		if float(r6.card.get("t", 0.0)) > 0.0: bad.append("run card %s" % r6.card)
	if Game.cam.camera.global_position.distance_to(pl.global_position) > 12.0: bad.append("camera %.0f m away" % Game.cam.camera.global_position.distance_to(pl.global_position))
	_ok("nothing still going", bad.is_empty(), str(bad))

# ---------------------------------------------------------------- City Runs
func _pads_up() -> bool:
	return await _wait_until(func(): return _roam() != null and not (_roam().pads as Dictionary).is_empty(), 12.0)

## off the pad, then on it, as a player would
func _start_run(id: String) -> bool:
	var pad: Vector3 = (_roam().pads[id].node as Node3D).global_position
	_put(pad + Vector3(4.0, 0.3, 0)); await _secs(0.4)
	return await _wait_until(func():
		if _roam().run.is_empty() and Game.player.global_position.distance_to(pad) > 1.0: _put(pad + Vector3(0, 0.1, 0))
		return _roam().run.get("id", "") == id, 12.0)

func _rings(n: int) -> bool:
	var r := _roam()
	return await _wait_until(func():
		if r.run.get("phase", "") == "go" and int(r.run.next) < n: _put(r.gates[r.run.next].pos - Vector3(0, 0.9, 0))
		return r.run.is_empty() or int(r.run.get("next", 0)) >= n, 20.0)

func _setup_run() -> void:
	await _finished(st.snap.get("extra", {}))
	_ok("the City Run pads are there", await _pads_up())
	_ok("stepping on the pad starts it", await _start_run(arg))
	await _rings(2)
	_ok("two rings in at the quit", int(_roam().run.get("next", 0)) >= 2, str(_roam().run))
	st.snap.was = R496.record(arg).duplicate(true)
	st.snap.riding = Game.player.riding
	_leave()

func _check_run() -> void:
	await _story_ready()
	await _safe()
	_kept(_want())
	_idle()
	_ok("no time kept from a run cut off", str(R496.record(arg)) == str(st.snap.was), "%s, before %s" % [R496.record(arg), st.snap.was])
	_ok("the pads are back", await _pads_up() and _roam().pads.size() == R496.RUNS.size())
	_ok("it starts again", await _start_run(arg))
	print("[save496] ROW run %s, %s quit, on a rail %s, record %s" % [arg, st.snap.how, st.snap.riding, R496.record(arg)])

func _setup_runkeep() -> void:
	arg = "docks"
	st.snap.extra = { city_runs = { docks = { best = 31.5, splits = [5.0, 9.0, 14.0, 20.0, 26.0, 31.5] } } }
	await _setup_run()
func _check_runkeep() -> void:
	arg = "docks"
	await _check_run()
	_ok("the old time is still the one to beat", is_equal_approx(float(R496.record("docks").get("best", 0.0)), 31.5))

func _setup_runcount() -> void:
	await _finished()
	await _pads_up()
	_ok("the countdown is on", await _start_run("yard") and _roam().run.phase == "count")
	_leave()
func _check_runcount() -> void:
	arg = "yard"; st.snap.was = {}; st.snap.riding = false
	await _check_run()

func _setup_runbest() -> void:
	await _finished({ city_runs = { yard = { best = 80.0, splits = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 80.0] } } })
	await _pads_up()
	await _start_run("yard")
	await _rings(99)
	await _secs(0.2)
	st.snap.best = float(R496.record("yard").get("best", 0.0))
	_ok("a new best", float(st.snap.best) < 80.0 and float(st.snap.best) > 0.0, str(st.snap.best))
	st.snap.want = Game.nuts() + _air()
	_quit(false)
func _check_runbest() -> void:
	await _safe()
	_kept(int(st.snap.want))
	_idle()
	var r: Dictionary = R496.record("yard")
	_ok("the new best is in the save", is_equal_approx(float(r.get("best", 0.0)), float(st.snap.best)) and (r.get("splits", []) as Array).size() == 7, str(r))

# ---------------------------------------------------------------- side jobs
func _go(id: String) -> bool:
	var sj := _jobs()
	var at: Vector3 = sj.pads[id].pos + Vector3(0, 0.3, 0)
	_put(at); sj._start(id)
	return await _wait_until(func(): _put(at); return sj.run.get("phase", "") == "go", 8.0)

func _setup_job() -> void:
	await _finished()
	var sj := _jobs()
	match arg:
		"sprint":
			_ok("the sprint is on", await _go("sprint"))
			await _wait_until(func():
				if not sj.run.is_empty() and int(sj.run.next) < 2: _put(sj.lay.sprint.rings[sj.run.next].pos - Vector3(0, 0.9, 0))
				return sj.run.is_empty() or int(sj.run.next) >= 2, 5.0)
			_ok("two gates in at the quit", int(sj.run.get("next", 0)) >= 2)
		"courier":
			_ok("the race is on", await _go("courier"))
			await _secs(1.5)
			_ok("still racing at the quit", sj.run.get("id", "") == "courier")
		"stamps":
			for i in 2:
				_put(sj.plates[i].pos + Vector3(0, 0.2, 0)); sj._on_slam(true)
				await _secs(0.4)
			_ok("two stamps in at the quit", int(sj.run.get("lit", 0)) == 2, str(sj.run))
		"cams":
			for i in 2:
				(sj.cams[i] as Node).damage(5.0, sj.cams[i].center(), Vector3.FORWARD)
				await _secs(0.2)
			_ok("two cameras down", SJ._cams_hit().size() == 2)
	st.snap.was = str(SJ.record(arg)) if arg != "cams" else ""
	_leave()

func _check_job() -> void:
	await _story_ready()
	await _safe()
	_kept(_want())
	_idle()
	var sj := _jobs()
	if arg == "cams":
		_ok("the two cameras stay down", SJ._cams_hit().size() == 2 and sj.cams.filter(func(c): return c.dead).size() == 2, str(SJ._cams_hit()))
	else:
		_ok("nothing recorded from a job cut off", SJ.record(arg).is_empty(), str(SJ.record(arg)))
		if arg == "stamps":
			_put(sj.plates[0].pos + Vector3(0, 0.2, 0)); sj._on_slam(true); await _frames(3)
			_ok("it starts again", sj.run.get("id", "") == "stamps" and int(sj.run.get("lit", 0)) == 1, str(sj.run))
		else: _ok("it starts again", await _go(arg))
	print("[save496] ROW job %s, %s quit" % [arg, st.snap.how])

func _setup_jobdone() -> void:
	_write({ nuts = 500, completed = _everything(), checkpoint_pos = _cp(0), side_jobs = { sprint = { done = true, gold = true, best = 9.5 }, courier = { done = true, gold = true, best = 11.0 },
		stamps = { done = true, gold = true, best = 9.0 }, cams = { done = true, gold = true, best = 6 }, cams_hit = [0, 1, 2, 3, 4, 5] } })
	st.snap.file = _file(); st.step = "check"
	await _continue(false)
	await _safe()
	_kept(500)
	var sj := _jobs()
	for id in ["sprint", "courier"]:
		_ok("the %s pad looks done" % id, (sj.pads[id].face as MeshInstance3D).material_override == sj.mats.pad_done)
	_next()

# ---------------------------------------------------------------- rails
func _on_rail(i: int) -> bool:
	var r: Dictionary = Game.level.rails[i]
	if not _ok("rail %d is open" % i, not r.locked): return false
	Game.combat.invuln = 999.0
	var L: float = r.length
	var on := await _wait_until(func():
		if not Game.player.riding:
			_put(r.path.to_global(r.curve.sample_baked(L * 0.3)) + Vector3(0, 0.3, 0))
			Game.player.velocity = (r.path.global_transform.basis * (r.curve.sample_baked(L * 0.3 + 0.5) - r.curve.sample_baked(L * 0.3))).normalized() * 8.0
		return Game.player.riding, 4.0)
	await _secs(minf(0.5, L * 0.3 / 20.0))
	return _ok("riding rail %d at the quit" % i, on and Game.player.riding, "%.0f m long" % L)

func _setup_rail() -> void:
	await _finished()
	await _on_rail(int(arg))
	_leave()

func _check_rail() -> void:
	await _story_ready()
	await _safe()
	_kept(_want())
	_idle()
	print("[save496] ROW rail %s, %s quit" % [arg, st.snap.how])

func _setup_railst() -> void:
	var done := _before(RAIL_ZONES[int(arg)])
	done["skyharbor:" + RAIL_ZONES[int(arg)]] = true
	_write({ nuts = 500, completed = done, checkpoint_pos = _near_cp(RAIL_ZONES[int(arg)]) })
	await _start_continue()
	await _story_ready()
	st.snap.index = Game.story.index
	await _on_rail(int(arg))
	st.snap.done = Game.data.completed.size()
	st.snap.fight = Game.story.active
	_leave()

func _check_railst() -> void:
	await _story_ready()
	await _safe()
	_kept(_want())
	_idle()
	_ok("the story is where it was", Game.story.index == int(st.snap.index), "index %d, before %d" % [Game.story.index, int(st.snap.index)])
	print("[save496] ROW railst %s, %s quit, fight %s" % [arg, st.snap.how, st.snap.fight])
