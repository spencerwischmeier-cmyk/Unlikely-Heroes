extends Node
## save207 test (`--save207-test[=case,case]`, with --no-capture --save=<name>; NOT --no-title, NOT --no-bots: the
## test presses the title's buttons and the story has to run. Cutscene cases need the cutscenes on, so no
## --no-cutscenes either). Each case quits at an awkward moment and Continues, the way a player would:
##   soft quit = pause > Quit to Title (menus._quit_to_title: saves, rebuilds the scene);
##   hard quit = the game closed (nothing saved, the scene rebuilt from blank: the file is all that is left).
## Then Continue is pressed on the title and the test checks: nothing lost or doubled (sprockets, finds, washers, side
## jobs, cleared zones), Vesk lands on a checkpoint on solid floor with full hull and his controls back, and the story
## goes on from the right place. Cases:
##   fight      plaza fight, two bots scrapped, soft quit: the fight's sprockets don't stay paid (it is refought)
##   fight_hard plaza fight, a find picked up mid-fight (that saves), hard quit: the find stays, the fight pay doesn't
##   job        Scrapline Sprint mid-run, soft quit: the run is called off, nothing recorded, rings hidden
##   job_paid   Sprint finished on gold, hard quit 0.3 s later: record, washer and the first-clear sprockets all kept
##   lift       Tow Line cargo lift mid-ride, soft quit: back on the checkpoint, the lift back home, the piece restarts
##   fall       mid-fall high over the plaza, soft quit
##   ko         a knockout's fade, soft quit: time scale back to 1, controls free
##   shift      the shift cutscene after the turbines, hard quit: Continue plays it
##   outro      the Crane Bot down, the outro playing, hard quit: Continue doesn't start the boss fight again
##   intro      New Game's opening, hard quit: Continue plays the opening
##   old_min / old_gallery / old_types / old_spot / old_cut   old or broken save files (see old_saves())
## Prints PASS/FAIL per check and "[save207] ALL PASS" / "FAILED". State across rebuilds lives in Game's meta "s207".
const KEY := "s207"
const ALL := ["fight", "fight_hard", "job", "job_paid", "lift", "fall", "ko", "shift", "outro", "intro",
	"old_min", "old_gallery", "old_types", "old_spot", "old_cut"]
const PLAZA_DONE := ["junk_crash", "junkyard", "dodger_launch"]
var st: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _ok(name: String, ok: bool, extra := "") -> bool:
	print("[save207] %s %s: %s%s" % ["PASS" if ok else "FAIL", st.get("cur", "?"), name, ("  (" + extra + ")") if extra != "" else ""])
	if not ok: st.fails = int(st.fails) + 1; (st.failed as Array).append("%s: %s" % [st.get("cur", "?"), name])
	return ok

func _frames(n: int) -> void:
	for i in n:
		if not is_inside_tree(): return
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _secs(s: float) -> void:
	if not is_inside_tree(): return
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, s, true, false, true): return

func _wait_until(c: Callable, secs: float) -> bool:
	var t := 0.0     # (game time: a slow headless box runs the physics slower than the clock)
	while t < secs:
		if c.call(): return true
		if not is_inside_tree(): return false
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return c.call()

func _menus() -> Node: return Game.main.get_node("Menus")
func _cuts() -> Node: return Game.main.get_node_or_null("Cutscenes")
func _jobs() -> Node: return Game.main.get_node_or_null("SideJobs")
func _playing() -> String:
	var c := _cuts()
	return str(c.get("playing")) if c else ""

func _cases() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save207-test="): return Array(a.substr(15).split(",", false))
	return ALL

func _run() -> void:
	while not is_inside_tree() or Game.level == null or Game.player == null or Game.story == null or Game.main == null or Game.main.get_node_or_null("Menus") == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if Game.SAVE_PATH == "user://save.json": Game.SAVE_PATH = "user://save207_test.json"
	if not Game.has_meta(KEY): Game.set_meta(KEY, { i = 0, step = "setup", fails = 0, failed = [], t0 = Time.get_ticks_msec(), snap = {} })
	st = Game.get_meta(KEY)
	for i in 20:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var cs := _cases()
	if int(st.i) >= cs.size(): _finish(); return
	st.cur = cs[int(st.i)]
	print("[save207] ---- %s (%s)" % [st.cur, st.step])
	if _menus().state != "title": push_warning("save207 test: no title (run it without --no-title)")
	if st.step == "setup": await Callable(self, "_setup_fight" if st.cur == "fight_hard" else "_setup_" + str(st.cur)).call()
	else:
		await _continue()
		await Callable(self, "_check_" + str(st.cur)).call()
		_next()

func _next() -> void:
	st.i = int(st.i) + 1; st.step = "setup"; st.snap = {}
	_reload(false)

func _finish() -> void:
	var secs := (Time.get_ticks_msec() - int(st.t0)) / 1000.0
	print("[save207] %s: %d failed %s (%.0f s)" % ["ALL PASS" if int(st.fails) == 0 else "FAILED", int(st.fails), str(st.failed), secs])
	for p in [Game.SAVE_PATH, Game.SAVE_PATH + ".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Game.remove_meta(KEY)
	get_tree().quit(0 if int(st.fails) == 0 else 1)

## soft: pause > Quit to Title. hard: the game closed (nothing written), the scene rebuilt from blank.
func _quit(soft: bool) -> void:
	st.step = "check"
	st.snap.file = _file()
	print("[save207] %s quit; file: nuts %s, %d collected, %d completed" % ["soft" if soft else "hard", st.snap.file.get("nuts"),
		(st.snap.file.get("collected", {}) as Dictionary).size(), (st.snap.file.get("completed", {}) as Dictionary).size()])
	if soft:
		_menus()._quit_to_title()
		st.snap.file = _file()      # (what the quit wrote)
	else: _reload(true)

func _reload(hard: bool) -> void:
	if hard:
		Engine.time_scale = 1.0; get_tree().paused = false; Game.input_locked = false
		for n in Snd.loops: Snd.loop(n, false)
	preload("res://scripts/level/story152/story152.gd").drop_old_links()     # (as Quit to Title does: the old scene's autoload links go)
	Game.reset_data()
	preload("res://scripts/level/flake265/flake265.gd").reload.call_deferred(get_tree())   # flake265: the old scene goes at once

func _file() -> Dictionary:
	if not FileAccess.file_exists(Game.SAVE_PATH): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	return d if d is Dictionary else {}

## a save file as a player at that point would have it
func _write(d: Dictionary) -> void:
	var base := { nuts = 400, unlocked = { arc_lancer = true }, collected = {}, completed = {}, level = "skyharbor", checkpoint = -1 }
	base.merge(d, true)
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f.store_string(JSON.stringify(base, "\t")); f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH + ".tmp"))

func _done(ids: Array) -> Dictionary:
	var o := {}
	for z in Game.level.zones:
		o["skyharbor:" + z.id] = true
		if z.id in ids and z.id == ids[-1]: break
	return o

func _cp(i: int) -> Array:
	var p: Vector3 = Game.level.checkpoints[i].pos
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]

func _zi(id: String) -> int:
	for i in Game.level.zones.size(): if Game.level.zones[i].id == id: return i
	return -1

func _start_continue() -> void:
	var m := _menus()
	if m.state == "title": m._start(true)
	await _frames(30)

func _continue(fresh := true) -> void:
	if fresh: _ok("title offers Continue", not _menus().continue_btn.disabled)
	var line: String = _menus()._title_info_text()
	print("[save207] title line: %s" % line)
	await _start_continue()

func _into(zid: String) -> void:
	var z: Dictionary = Game.level.zones[_zi(zid)]
	var rc: Vector2 = z.rect.get_center()
	Game.player.global_position = Vector3(rc.x, float(z.get("y", 0.0)) + 0.3, rc.y); Game.player.velocity = Vector3.ZERO

# ---------------------------------------------------------------- the common checks after Continue
func _safe(tag := "", on_cp := true) -> void:
	var pl: CharacterBody3D = Game.player
	if _playing() != "": await _wait_until(func(): return _playing() == "", 240.0)
	var landed := await _wait_until(func(): return pl.grounded, 4.0)
	var p := pl.global_position
	var near_cp := INF
	for c in Game.level.checkpoints: near_cp = minf(near_cp, (c.pos as Vector3).distance_to(p))
	_ok("Vesk lands on solid floor%s" % tag, landed and not _inside_solid(p), "at %s" % p.snapped(Vector3(0.1, 0.1, 0.1)))
	if on_cp: _ok("on a checkpoint%s" % tag, near_cp < 1.5, "%.1f m from the nearest" % near_cp)
	var free := await _wait_until(func(): return not Game.input_locked and not get_tree().paused, 10.0)
	_ok("controls free, full hull, normal speed%s" % tag, free and Game.combat.hull == Game.combat.max_hull and is_equal_approx(Engine.time_scale, 1.0),
		"locked %s hull %d/%d time %.2f" % [Game.input_locked, Game.combat.hull, Game.combat.max_hull, Engine.time_scale])
	await _secs(1.5)
	_ok("Vesk stays put (no fall after landing)%s" % tag, pl.global_position.distance_to(p) < 2.0 and pl.global_position.y > -20.0, "now %s" % pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)))

func _inside_solid(p: Vector3) -> bool:
	var sh := SphereShape3D.new(); sh.radius = 0.35
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0))
	return not Game.main.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()

## nothing the file had at the quit is gone, nothing is counted twice, the counts fit their totals
func _kept(want_nuts: int) -> void:
	var f: Dictionary = st.snap.get("file", {})
	var lost: Array = []
	for k in f.get("collected", {}): if not Game.data.collected.has(k): lost.append(k)
	for k in f.get("completed", {}): if not Game.data.completed.has(k): lost.append(k)
	_ok("finds / washers / cleared zones all kept", lost.is_empty(), str(lost))
	_ok("sprockets %d" % want_nuts, Game.nuts() == want_nuts, "have %d" % Game.nuts())
	_counts()

func _counts() -> void:
	var bad: Array = []
	for r in preload("res://scripts/systems/progress39.gd").rows({ finds = func(): return _menus()._finds(-1) }):
		if int(r.total) > 0 and int(r.have) > int(r.total): bad.append("%s %d/%d" % [r.title, r.have, r.total])
	var fa: Vector2i = _menus()._finds(-1)
	if fa.x > fa.y: bad.append("finds %d/%d" % [fa.x, fa.y])
	var sj := preload("res://scripts/systems/side_jobs.gd")
	var dc: Vector2i = sj.done_count()
	if dc.x > dc.y: bad.append("side jobs %d/%d" % [dc.x, dc.y])
	for r in sj.rows(): if not (r is Dictionary): bad.append("side job row " + str(r))
	_ok("progress counts fit their totals", bad.is_empty(), str(bad))

# ---------------------------------------------------------------- fight
func _setup_fight() -> void:
	_write({ nuts = 500, completed = _done(PLAZA_DONE), checkpoint_pos = _cp(1) })
	await _start_continue()
	_into("plaza")
	var story: Node = Game.story
	var up := await _wait_until(func(): return story.active and story.alive.size() > 0, 20.0)
	_ok("plaza fight starts", up)
	var killed := 0
	for b in story.alive.duplicate():
		if killed >= 2: break
		if is_instance_valid(b) and not b.dead:
			Game.player.global_position = b.global_position + Vector3(0, 0.5, 0)
			b.die(); killed += 1
			await _secs(0.3)
	await _wait_until(func(): return Game.nuts() > 500 and Game.combat.pickups.filter(func(p): return p.kind == "nut").is_empty(), 8.0)
	st.snap.paid = Game.nuts() - 500
	print("[save207] fight paid %d so far (wallet %d)" % [st.snap.paid, Game.nuts()])
	if st.cur == "fight_hard":
		Game.collect("find", "s207_test_find")      # (any save mid-fight: a checkpoint, a find, a washer)
		_quit(false)
	else: _quit(true)

func _check_fight() -> void:
	_ok("the fight had paid something", int(st.snap.get("paid", 0)) > 0, str(st.snap.get("paid")))
	await _safe()
	_kept(500)
	var story: Node = Game.story
	_ok("the story is back at the plaza fight", story.index == _zi("plaza"), "index %d active %s" % [story.index, story.active])
	_into("plaza")
	_ok("walking in starts the fight again", await _wait_until(func(): return story.active, 15.0))
	_counts()

func _check_fight_hard() -> void:
	await _check_fight()
	_ok("the find picked up mid-fight is kept", Game.is_collected("find", "s207_test_find"))

# ---------------------------------------------------------------- side jobs
func _setup_job() -> void:
	_write({ nuts = 300, completed = _done(PLAZA_DONE), checkpoint_pos = _cp(26) })
	await _start_continue()
	var sj := _jobs()
	if not _ok("side jobs are built", sj != null and sj.pads.has("sprint")): _quit(true); return
	Game.player.global_position = sj.pads.sprint.pos + Vector3(0, 0.3, 0)
	sj._start("sprint")
	var go := await _wait_until(func(): Game.player.global_position = sj.pads.sprint.pos + Vector3(0, 0.3, 0); return sj.run.get("phase", "") == "go", 8.0)
	_ok("the sprint is running", go, str(sj.run))
	await _secs(1.0)
	_quit(true)

func _check_job() -> void:
	await _safe()
	_kept(300)
	var sj := _jobs()
	var SJ := preload("res://scripts/systems/side_jobs.gd")
	_ok("no run carried over, nothing recorded", sj.run.is_empty() and SJ.record("sprint").is_empty(), "run %s record %s" % [sj.run, SJ.record("sprint")])
	var shown := 0
	for r in sj.rings: if r.visible: shown += 1
	_ok("the sprint's rings are hidden", shown == 0, "%d visible" % shown)

func _setup_job_paid() -> void:
	_write({ nuts = 300, completed = _done(PLAZA_DONE), checkpoint_pos = _cp(26) })
	await _start_continue()
	var sj := _jobs()
	Game.player.global_position = sj.pads.sprint.pos + Vector3(0, 0.3, 0)
	sj._start("sprint")
	await _wait_until(func(): Game.player.global_position = sj.pads.sprint.pos + Vector3(0, 0.3, 0); return sj.run.get("phase", "") == "go", 8.0)
	sj._finish_time("sprint", 5.0)
	await _secs(0.3)
	st.snap.pay = int(preload("res://scripts/systems/side_jobs.gd").job("sprint").nuts) * 10
	_quit(false)

func _check_job_paid() -> void:
	await _safe()
	var SJ := preload("res://scripts/systems/side_jobs.gd")
	var r := SJ.record("sprint")
	_ok("the gold run is recorded", r.get("done", false) and r.get("gold", false), str(r))
	_ok("its washer is in the save once", Game.is_collected("washer", "job_sprint"))
	_kept(300 + int(st.snap.get("pay", 60)))

# ---------------------------------------------------------------- lift / fall / knockout
func _setup_lift() -> void:
	_write({ nuts = 700, completed = _done(["turbines"]), checkpoint_pos = _cp(9) })
	await _start_continue()
	var sp: Node = Game.main.get_node_or_null("Setpieces")
	_into("sp_lift")
	var on := await _wait_until(func(): return sp != null and sp.run.get("id", "") == "lift", 10.0)
	_ok("the Tow Line piece starts", on)
	if on:
		var bd: Node3D = sp.lift_m.body
		await _wait_until(func(): return sp.run.get("phase", "") == "ride", 8.0)
		for i in 60:     # ride along on the deck
			Game.player.global_position = bd.global_position + Vector3(0, 1.2, 0); Game.player.velocity = Vector3.ZERO
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		st.snap.u = float(sp.run.get("u", 0.0))
		print("[save207] lift %s, u %.2f" % [sp.run.get("phase"), st.snap.u])
	_quit(true)

func _check_lift() -> void:
	await _safe()
	_kept(700)
	var story: Node = Game.story
	_ok("the story is at the Tow Line", story.index == _zi("sp_lift"), "index %d" % story.index)
	var sp: Node = Game.main.get_node_or_null("Setpieces")
	_ok("no ride carried over", sp != null and not sp.running())
	_into("sp_lift")
	_ok("walking in starts the ride again", await _wait_until(func(): return sp.run.get("id", "") == "lift", 10.0))

func _setup_fall() -> void:
	_write({ nuts = 650, completed = _done(["plaza"]), checkpoint_pos = _cp(1) })
	await _start_continue()
	await _wait_until(func(): return Game.player.grounded, 3.0)
	Game.player.global_position += Vector3(0, 35, 0); Game.player.velocity = Vector3(0, -2, 0)
	await _secs(0.6)
	_ok("Vesk is mid-fall", not Game.player.grounded and Game.player.velocity.y < -2.0, "vy %.1f" % Game.player.velocity.y)
	_menus().open_pause()
	await _frames(3)
	_quit(true)

func _check_fall() -> void:
	await _safe()
	_kept(650)

func _setup_ko() -> void:
	_write({ nuts = 650, completed = _done(["plaza"]), checkpoint_pos = _cp(1) })
	await _start_continue()
	await _wait_until(func(): return Game.player.grounded, 3.0)
	Game.player.global_position += Vector3(5, 0.3, 0)
	Game.combat.hull = 0
	Game.player_downed.emit()
	await _secs(0.3)
	_ok("the knockout fade is on", Engine.time_scale < 0.99, "time %.2f" % Engine.time_scale)
	_menus().open_pause()
	await _frames(3)
	_quit(true)

func _check_ko() -> void:
	await _safe()
	_kept(650)

# ---------------------------------------------------------------- cutscenes
func _setup_shift() -> void:
	_write({ nuts = 900, completed = _done(["docks"]), checkpoint_pos = _cp(7) })
	await _start_continue()
	var story: Node = Game.story
	_ok("the story is at the turbines", story.index == _zi("turbines"), "index %d" % story.index)
	_into("turbines")
	await _wait_until(func(): return story.active, 10.0)
	story.active = true
	story._clear(Game.level.zones[_zi("turbines")])
	var on := await _wait_until(func(): return _playing() == "shift", 8.0)
	if not _ok("the shift cutscene plays (cutscenes on?)", on, "playing '%s'" % _playing()): _quit(false); return
	await _secs(2.0)
	_ok("the shift cutscene is still playing at the quit", _playing() == "shift", "playing '%s'" % _playing())
	_quit(false)

func _check_shift() -> void:
	var on := await _wait_until(func(): return _playing() == "shift", 8.0)
	_ok("Continue plays the shift cutscene that was cut off", on, "playing '%s'" % _playing())
	await _safe(" after it", not on)     # (the cutscene leaves Vesk where its last shot put him)
	_kept(900)
	_ok("the story goes on after the turbines", Game.story.index > _zi("turbines"), "index %d" % Game.story.index)
	_ok("the save no longer waits on it", not _file().has("s207_cut"))

func _setup_outro() -> void:
	_write({ nuts = 2000, completed = _done(["yard_row"]), checkpoint_pos = _cp(15) })
	await _start_continue()
	var story: Node = Game.story
	var bi := _zi("yard")
	_ok("the story is at the Crane Bot", story.index == bi, "index %d" % story.index)
	story._boss_down(Game.level.zones[bi], Game.player.global_position + Vector3(0, 1, 3))
	var on := await _wait_until(func(): return _playing() == "outro", 12.0)
	_ok("the outro plays", on, "playing '%s'" % _playing())
	await _secs(2.0)
	_ok("the outro is still playing at the quit", _playing() == "outro", "playing '%s' (save397: a broken outro ends at once)" % _playing())
	st.snap.pile = 300
	_quit(false)

func _check_outro() -> void:
	var story: Node = Game.story
	var on := await _wait_until(func(): return _playing() == "outro", 8.0)
	_ok("Continue plays the outro that was cut off", on, "playing '%s'" % _playing())
	await _safe(" after it", not on)
	_kept(2000 + int(st.snap.get("pile", 0)))
	_into("yard")
	await _secs(4.0)
	_ok("walking into the arena doesn't start the Crane Bot again", not story.active and not story.boss_dropped,
		"active %s finished %s index %d" % [story.active, story.finished, story.index])

func _setup_intro() -> void:
	Game.reset_save()
	_menus()._start(false)
	var on := await _wait_until(func(): return _playing() == "intro", 10.0)
	if not _ok("New Game plays the opening (cutscenes on?)", on): _quit(false); return
	await _secs(2.0)
	_quit(false)

func _check_intro() -> void:
	var on := await _wait_until(func(): return _playing() == "intro", 8.0)
	_ok("Continue plays the opening that was cut off", on, "playing '%s'" % _playing())
	if on: _cuts()._skip()
	await _safe()
	_kept(0)
	_ok("the story starts at the first zone", Game.story.index == 0, "index %d" % Game.story.index)
	_ok("the save no longer waits on the opening", not _file().has("s207_intro"))

# ---------------------------------------------------------------- old save files
## (written straight to the file, then Continue)
func _setup_old_min() -> void: await _old({ nuts = 1240, collected = { "skyharbor:washer:w1": true, "skyharbor:find:plaza:fountain": true }, completed = _done(["plaza"]) })
func _setup_old_gallery() -> void:
	await _old({ nuts = 1240.0, collected = { "skyharbor:washer:job_gallery": true, "skyharbor:washer:w2": true },
		completed = _done(["docks"]), checkpoint_pos = _cp(7), side_jobs = { gallery = { done = true, gold = true, best = 12 }, sprint = { done = true, best = 6.1 }, cams_hit = [0, 2] } })
func _setup_old_types() -> void:
	await _old({ nuts = "350", completed = _done(["plaza"]).keys(), collected = [], side_jobs = [], checkpoint_pos = [1, 2], locks = "x", mods = 3, s207_unknown = { a = 1 } }, true)
func _setup_old_spot() -> void: await _old({ nuts = 90, completed = _done(["plaza"]), checkpoint_pos = [0.0, 0.1, 999.0] })
func _setup_old_cut() -> void:
	_write({ nuts = 77, completed = _done(["plaza"]), checkpoint_pos = _cp(1) })
	var good := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f.store_string(good.substr(0, good.length() / 2)); f.close()
	st.snap.file = {}
	st.step = "check"; await _old_check()

func _old(d: Dictionary, raw := false) -> void:
	if raw:
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	else: _write(d)
	st.snap.file = _file() if not raw else {}
	st.step = "check"
	await _old_check()

func _old_check() -> void:
	await _continue(false)
	await Callable(self, "_check_" + str(st.cur)).call()
	_next()

func _check_old_min() -> void:
	await _safe()
	_kept(1240)
	_ok("the story resumes after the plaza", Game.story.index > _zi("plaza"), "index %d" % Game.story.index)
func _check_old_gallery() -> void:
	await _safe()
	_kept(1240)
	var SJ := preload("res://scripts/systems/side_jobs.gd")
	_ok("old side job records read", SJ.record("sprint").get("done", false) and _jobs() != null and _jobs()._cams_hit().size() == 2)
	_ok("the gallery (off in level 1) isn't listed", SJ.rows().filter(func(r): return str(r.get("name", r.get("title", ""))).contains("GALLERY")).is_empty())
func _check_old_types() -> void:
	await _safe()
	_ok("odd types mended", Game.data.completed is Dictionary and Game.data.collected is Dictionary and Game.nuts() == 350 and (not Game.data.has("checkpoint_pos") or (Game.data.checkpoint_pos is Array and Game.data.checkpoint_pos.size() == 3)),
		"nuts %s completed %s" % [Game.data.nuts, typeof(Game.data.completed)])
	_ok("the story resumes after the plaza", Game.story.index > _zi("plaza"), "index %d" % Game.story.index)
	_counts()
func _check_old_spot() -> void:
	await _safe()
	_kept(90)
func _check_old_cut() -> void:
	await _safe(" (cut-short file)")
	_counts()

## (menus' --continue-test) the old-save mending without a rebuild: each kind of old file read, the counts sane
static func old_save_checks(m: Node) -> int:
	var S := preload("res://scripts/level/save207/save207.gd")
	var fails := 0
	var cases := {
		"types": { nuts = "350", completed = ["skyharbor:plaza"], collected = [], side_jobs = [], checkpoint_pos = [1, 2], locks = "x" },
		"gallery": { nuts = 1240.0, collected = { "skyharbor:washer:job_gallery": true }, side_jobs = { gallery = { done = true, gold = true, best = 12 }, cams_hit = "x" } },
		"spot": { nuts = 5, checkpoint_pos = [0.0, 0.1, 999.0] },
	}
	for k in cases:
		var d: Dictionary = S.mend(cases[k].duplicate(true))
		var ok: bool = d.completed is Dictionary and d.collected is Dictionary and d.unlocked is Dictionary and d.nuts is int and (not d.has("side_jobs") or d.side_jobs is Dictionary)
		if k == "types": ok = ok and d.nuts == 350 and d.completed.has("skyharbor:plaza") and not d.has("checkpoint_pos") and not d.has("locks")
		if k == "gallery": ok = ok and d.nuts == 1240 and not d.side_jobs.has("cams_hit")
		if k == "spot": ok = ok and S.safe_spot(m, Vector3(0, 0.1, 999)) != Vector3(0, 0.1, 999)
		if not ok: fails += 1
		print("[continue-test] %s old save (%s): %s" % ["PASS" if ok else "FAIL", k, d])
	return fails
