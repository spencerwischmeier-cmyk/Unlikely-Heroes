extends Node
## QA checks for how the systems meet (save / Continue / New Game, knockouts inside set pieces and side jobs,
## the pause menu with things running, leaks). Idle unless one of these flags is given (use with --no-title
## and a --save=qa* name); each prints `[qa] <name> PASS|FAIL ...` and quits:
##   --qa-newgame    progress from a session, Quit to Title, NEW GAME: nothing of the old save survives
##                   (side-job records, trick hints, smashed spy cams, liberated areas)
##   --qa-continue   a save with smashed spy cams, CONTINUE from the title: those cams stay smashed
##   --qa-ko=<drum|gate|job>   knocked out mid set piece / mid side job: the run resets, its loops stop,
##                   input and time scale come back
##   --qa-gate-hazards  a fuel can used up in HOLD THE GATE is back for the next try / wave
## gal191: the job these use is the Pop-Up Gallery with --no-gal191, else the Scrapline Sprint (a stand-in run for --qa-tip-job)
##   --qa-tip-job   (with --liberate=docks) no grateful-citizen tip walks into the Pop-Up Gallery while it runs
##   --qa-restart-job  pause menu > Restart from checkpoint during the Pop-Up Gallery calls the job off
##   --qa-boss-ko   (with --story-from=yard --at=arena) knocked out three times in the Crane Bot fight: the fight,
##                  its finale kit and the node count hold steady
##   --qa-quit-loops  grinding a rail during HOLD THE GATE, pause, Quit to Title: no held loop (grind, weld)
##                  plays on in the pause menu or on the title screen
##   --qa-continue-sp  (with --title --auto-continue) a save left at the Runaway Drum's checkpoint: Continue picks
##                  the story up there (drum runs, Dodger flies, ping on, plaza liberated, cams as saved)
##   --qa-job-wayfind  standing still on the Pop-Up Gallery pad mid run: no story beacon, HUD marker or Dodger
##                  "this way!" glance pulls away from the job
##   --qa-pause      the pause menu (all pages) opened during HOLD THE GATE: the weld loop goes quiet
## rails31: --qa-job-wayfind, --qa-tip-job and --qa-boss-ko turn the cutscenes off themselves (as --fund-test
## does), so --no-cutscenes is optional for them (`--no-rails31-tests` turns that off: then pass it yourself).
## polish32 (`--no-polish32-tests`): the checks no longer depend on their companion flags. A --qa-* flag skips
## the title by itself (as --no-title; pass --title to see it), --qa-tip-job liberates the docks itself when
## --liberate= is left off, and --qa-boss-ko without --story-from starts at the Crane Bot and walks into the arena
## (as --story-from=yard --at=arena did). Without them they failed on "docks liberated" / "boss fight on".
## `--qa-nodes` (any run, e.g. with --story-auto): samples the node / orphan / 3D-sound counts every 10 s and
## prints the trend at exit (leak watch).

const R31 := preload("res://scripts/systems/rails31.gd")
const P32 := preload("res://scripts/polish32.gd")
var _boss_self := false      # --qa-boss-ko set its own start (no --story-from)
var args := OS.get_cmdline_user_args()
var fails: Array = []
var nodes_on := args.has("--qa-nodes")
var samples: Array = []
var sample_t := 0.0
var t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# rails31: these three wait on input and the story, which the opening (and the boss intro) cutscene holds
	# locked; turn the cutscenes off as --no-cutscenes would (Cutscenes is set up first, story asks it too)
	if R31.on("tests") and (args.has("--qa-job-wayfind") or args.has("--qa-tip-job") or args.has("--qa-boss-ko")):
		var cs: Node = get_parent().get_node_or_null("Cutscenes")
		if cs and cs.get("start_args") is Dictionary: cs.start_args["no-cutscenes"] = true
	if P32.on("tests") and args.has("--qa-boss-ko") and not Array(args).any(func(a): return a.begins_with("--story-from=")) \
			and Game.level and Game.data:
		# as --story-from=yard: every zone before the boss counts as done (story.start runs after the systems)
		for z in Game.level.zones:
			if z.id == "yard": break
			(Game.data.completed as Dictionary)["%s:%s" % [Game.data.level, z.id]] = true
		_boss_self = true
	if args.has("--qa-quit-loops") and int(Game.get_meta("qa_stage", 0)) == 1:
		Game.set_meta("qa_loops_at_title", (Snd.loops.keys() as Array).filter(func(n): return _loop_on(n) and not n in ["wind_loop", "city_loop"]))
	for a in args:
		match a.get_slice("=", 0):
			"--qa-newgame": _run.call_deferred(_newgame)
			"--qa-continue": _run.call_deferred(_continue)
			"--qa-ko": _run.call_deferred(_ko.bind(a.get_slice("=", 1)))
			"--qa-pause": _run.call_deferred(_pause)
			"--qa-gate-hazards": _run.call_deferred(_gate_hazards)
			"--qa-tip-job": _run.call_deferred(_tip_job)
			"--qa-restart-job": _run.call_deferred(_restart_job)
			"--qa-boss-ko": _run.call_deferred(_boss_ko)
			"--qa-quit-loops": _run.call_deferred(_quit_loops)
			"--qa-job-wayfind": _run.call_deferred(_job_wayfind)
			"--qa-continue-sp": _continue_sp_save(); _run.call_deferred(_continue_sp)

func _run(fn: Callable) -> void:
	await _wait(1.5)
	await fn.call()
	if not is_inside_tree(): return      # (--qa-newgame: the scene reloaded under us)
	print("[qa] %s %s %s" % [str(fn.get_method()).trim_prefix("_"), "PASS" if fails.is_empty() else "FAIL", fails])
	get_tree().quit(0 if fails.is_empty() else 1)

func _check(ok: bool, what: String) -> void:
	print("[qa]   %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok: fails.append(what)

func _wait(secs: float) -> void:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _until(cond: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end: return false
		await get_tree().physics_frame
	return true

func _sys(n: String) -> Node:
	return Game.main.get_node_or_null(n) if Game.main else null

func _loop_on(n: String) -> bool:
	var p: AudioStreamPlayer = Snd.loops.get(n)
	return p != null and p.playing and bool(p.get_meta("on", false))

# ---------------------------------------------------------------- New Game after a session
func _newgame() -> void:
	var stage := int(Game.get_meta("qa_stage", 0))
	var jobs := _sys("SideJobs")
	if stage == 0:
		# a played session: side jobs, cams, a trick hint, liberated areas, an upgrade
		Game.data["side_jobs"] = { sprint = { done = true, gold = false, best = 6.1 }, cams_hit = [0, 1] }
		Game.data["sec_hints"] = { scatter = true }
		Game.data.completed["skyharbor:plaza"] = true; Game.data.completed["skyharbor:junkyard"] = true
		Game.data.unlocked["hull_plate"] = true; Game.data.nuts = 777
		Game.save()
		Game.set_meta("qa_stage", 1)
		_sys("Menus")._quit_to_title()
		return
	await _until(func(): return jobs != null and jobs.cams.size() > 0, 5.0)
	_sys("Menus")._start(false)
	await _wait(3.0)
	var keys := (Game.data.keys() as Array).filter(func(k): return not k in ["nuts", "unlocked", "collected", "completed", "level", "checkpoint", "weapons", "weapon"])
	_check(keys.is_empty(), "no leftover save keys after NEW GAME (got %s)" % [keys])
	_check(Game.nuts() == 0 and not Game.has("hull_plate"), "sprockets and upgrades reset")
	if jobs: _check(jobs.cams.all(func(c): return not c.dead), "spy cams all standing again")
	var lib := _sys("Liberation")
	if lib: _check((lib.get("lib") as Dictionary).is_empty(), "no area liberated (got %s)" % [lib.get("lib")])
	var f := FileAccess.get_file_as_string(Game.SAVE_PATH)
	_check(not f.contains("cams_hit") and not f.contains("sec_hints"), "save file on disk is clean")

# ---------------------------------------------------------------- Continue from the title
func _continue() -> void:
	var jobs := _sys("SideJobs")
	await _until(func(): return jobs != null and jobs.cams.size() > 0, 5.0)
	# the save on disk (as a previous session left it); the scene was built before Continue loads it
	var saved := Game.data.duplicate(true)
	saved["side_jobs"] = { cams_hit = [0, 2, 4] }
	var fa := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); fa.store_string(JSON.stringify(saved)); fa.close()
	_sys("Menus")._start(true)
	await _wait(1.0)
	var dead := []
	for c in jobs.cams: if c.dead: dead.append(c.index)
	_check(dead == [0, 2, 4], "smashed cams stay smashed after Continue (dead %s)" % [dead])
	var tgt := []
	for c in jobs.cams: if c.is_in_group("targets"): tgt.append(c.index)
	_check(tgt == [1, 3, 5], "only standing cams are targets (%s)" % [tgt])
	# a cam smashed in this session counts once, on top of the saved floats
	jobs.cams[1].damage(1.0, jobs.cams[1].center(), Vector3.ZERO)
	var n: int = jobs._cams_hit().size()
	_check(n == 4 and not jobs.record("cams").get("done", false), "4/6 after one more smash (got %d, done %s)" % [n, jobs.record("cams").get("done", false)])

# ---------------------------------------------------------------- knocked out mid piece / job
func _knock_out() -> void:
	var c := Game.combat
	c.invuln = 0.0
	c.hurt_player(c.hull + 5, null, true)

func _ko(which: String) -> void:
	var sp := _sys("Setpieces")
	var knock := _sys("Knockout")
	if which == "job":
		var jobs := _sys("SideJobs")
		var jid := _job_id(jobs)
		await _until(func(): return jobs.pads.has(jid) and (jid != "gallery" or jobs.popups.size() > 0), 5.0)
		var pad: Vector3 = jobs.pads[jid].pos
		Game.player.respawn_pos = pad + Vector3(0, 0.3, 0); Game.player.respawn()
		await _wait(0.3)
		jobs._start(jid); jobs.run.phase = "go"
		if jid == "gallery": jobs.run.next_pop = 0.0
		await _wait(1.0)
		if jid == "gallery": _check(jobs.popups.any(func(q): return q.want > 0.5), "a pop-up is up")
		else: _check(not jobs.run.is_empty(), "the %s job is running" % jid)
		_knock_out()
		await _until(func(): return knock.busy, 2.0)
		await _until(func(): return not knock.busy, 5.0)
		_check(jobs.run.is_empty(), "job called off")
		await _wait(1.0)
		if jid == "gallery": _check(jobs.popups.all(func(q): return q.want < 0.5), "pop-ups folded away")
		else: _check(jobs.rings.all(func(r): return not r.visible), "course rings put away")
	else:
		var zid: String = { drum = "sp_drum", gate = "yard_gate" }.get(which, "")
		var z: Dictionary = sp._goto_zone(zid)
		if which == "drum": sp._tp(sp.lay.drum.start, PI / 2)
		else:
			var isl: Rect2 = sp.lay.gate.rect
			sp._tp(Vector3(isl.get_center().x + 2.0, 0.1, isl.get_center().y), -PI / 2)
		var ok := await _until(func(): return sp.run.get("phase", "") in ["hold", "run", "chase"] or sp.run.get("unfrozen", false), 14.0)
		_check(ok, "%s running (%s)" % [which, sp.run.get("phase", "")])
		await _wait(1.5)
		if which == "gate": _check(_loop_on("weld_bead_run"), "weld loop on while the cut runs")
		var bots_before: int = sp.run.get("bots", []).filter(func(b): return is_instance_valid(b) and not b.dead).size()
		_knock_out()
		await _until(func(): return knock.busy, 2.0)
		await _until(func(): return not knock.busy, 5.0)
		await _wait(0.5)
		_check(sp.run.is_empty() or sp.run.get("try", 0) >= 1, "piece reset (try %d)" % int(sp.run.get("try", 0)))
		_check(not _loop_on("weld_bead_run"), "weld loop stopped")
		_check(sp.tries.get(z.get("piece", ""), 0) >= 1, "failed try counted")
		if which == "gate":
			var left := get_tree().get_nodes_in_group("bots").filter(func(b): return not b.get("dead"))
			print("[qa]   gate bots before ko %d, alive after %d, story alive %d" % [bots_before, left.size(), Game.story.alive.size()])
	_check(not Game.input_locked, "input unlocked")
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale back to 1 (%.2f)" % Engine.time_scale)
	_check(Game.combat.hull == Game.combat.max_hull, "hull full after revive")

## gal191: the side job these tests run is the Pop-Up Gallery with --no-gal191, else the Scrapline Sprint (level 1's gallery is off)
func _job_id(jobs: Node) -> String:
	return "gallery" if jobs.enabled("gallery") else "sprint"

## keep a running job on while Vesk stands still (no pop-ups / the sprint clock never runs out)
func _job_hold(jobs: Node, jid: String) -> void:
	if jid == "gallery": jobs.run.next_pop = 99.0
	else: jobs.run.t = 0.0

# ---------------------------------------------------------------- wayfinding vs a side job
func _job_wayfind() -> void:
	var jobs := _sys("SideJobs")
	var wf := _sys("Wayfinding")
	var jid := _job_id(jobs)
	await _until(func(): return jobs.pads.has(jid) and (jid != "gallery" or jobs.popups.size() > 0), 5.0)
	_check(wf.target() != null, "a story goal outside the job")
	var pad: Vector3 = jobs.pads[jid].pos
	Game.player.respawn_pos = pad + Vector3(0, 0.3, 0); Game.player.respawn()
	await _wait(0.5)
	jobs._start(jid); jobs.run.phase = "go"
	var latched := false; var glanced := 0.0
	var end := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < end and not jobs.run.is_empty():
		_job_hold(jobs, jid)
		latched = latched or wf.hud_latch; glanced = maxf(glanced, float(wf.glance))
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check(not jobs.run.is_empty(), "job still on after 10 s standing still")
	_check(wf.target() == null, "no story goal shown during the job")
	_check(not latched and glanced < 0.05, "no HUD marker (%s) or Dodger glance (%.2f) during the job" % [latched, glanced])

# ---------------------------------------------------------------- Continue into a set piece
func _continue_sp_save() -> void:
	var d := Game.FRESH.duplicate(true)
	for z in ["junk_crash", "junkyard", "dodger_launch", "plaza"]: d.completed["skyharbor:" + z] = true
	var c: Vector3 = preload("res://scripts/level/areas/w_setpieces.gd").DRUM_START
	d["checkpoint_pos"] = [c.x, c.y, c.z]; d["checkpoint_yaw"] = PI / 2
	d["side_jobs"] = { cams_hit = [3] }; d.nuts = 120
	var fa := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); fa.store_string(JSON.stringify(d)); fa.close()

func _continue_sp() -> void:
	await _until(func(): return _sys("Menus").state == "", 10.0)
	await _wait(4.0)
	var st := Game.story
	_check(st.current_id() == "sp_drum", "story picked up at the drum (%s)" % st.current_id())
	var ok := await _until(func(): return _sys("Setpieces").run.get("id", "") == "drum", 10.0)
	_check(ok, "the drum set piece runs")
	_check(_sys("Dodger").get("state") == "follow", "Dodger flying (%s)" % _sys("Dodger").get("state"))
	_check(_sys("DodgerPing").is_unlocked(), "ping unlocked")
	var lib: Dictionary = _sys("Liberation").lib
	await _until(func(): return lib.has("plaza"), 6.0)
	_check(lib.has("junkyard") and lib.has("plaza") and not lib.has("docks"), "junkyard + plaza liberated (%s)" % [lib.keys()])
	_check(_sys("SideJobs").cams.filter(func(c): return c.dead).size() == 1, "one spy cam smashed")
	_check(Game.nuts() == 120, "sprockets from the save (%d)" % Game.nuts())

# ---------------------------------------------------------------- held loops vs pause / Quit to Title
func _quit_loops() -> void:
	var menus := _sys("Menus")
	if int(Game.get_meta("qa_stage", 0)) == 1:
		fails.append_array(Game.get_meta("qa_fails", []))
		# (checked in _ready, before anything in the new scene runs: what the title screen would hear)
		var on: Array = Game.get_meta("qa_loops_at_title", [])
		_check(on.is_empty(), "no held loop left on after Quit to Title (%s)" % [on])
		return
	var sp := _sys("Setpieces")
	sp._goto_zone("yard_gate")
	var isl: Rect2 = sp.lay.gate.rect
	sp._tp(Vector3(isl.get_center().x + 2.0, 0.1, isl.get_center().y), -PI / 2)
	await _until(func(): return sp.run.get("phase", "") == "hold", 14.0)
	await _wait(1.0)
	Snd.loop("grind_loop", true, -6)      # as player.gd holds it while riding a rail (it stops updating once paused)
	Game.player.set_physics_process(false)
	await _wait(0.3)
	_check(_loop_on("weld_bead_run") and _loop_on("grind_loop"), "weld and grind loops on")
	menus.open_pause()
	await _wait(1.0)
	var on := (Snd.loops.keys() as Array).filter(func(n): return _loop_on(n) and not n in ["wind_loop", "city_loop"])
	_check(on.is_empty(), "held loops quiet in the pause menu (%s)" % [on])
	Game.set_meta("qa_stage", 1); Game.set_meta("qa_fails", fails.duplicate())
	menus._quit_to_title()

# ---------------------------------------------------------------- knocked out in the boss fight
func _boss_ko() -> void:
	var st := Game.story
	if _boss_self:
		# as --at=arena: walk him in once the story is at the boss zone
		await _until(func(): return st.index >= 0 and st.index < st.zones.size() and st.zones[st.index].id == "yard", 20.0)
		var spot = Game.level.debug_spots.get("arena") if "debug_spots" in Game.level else null
		var z: Dictionary = st.zones[st.index] if st.index >= 0 else {}
		Game.player.respawn_pos = (spot[0] as Vector3) if spot is Array else z.get("boss_pos", Game.player.global_position) + Vector3(0, 0.2, 8)
		Game.player.respawn()
	var ok := await _until(func(): return st.boss != null and is_instance_valid(st.boss) and st.boss.get("state") not in ["intro", ""] and st.boss.get("fin") != null, 40.0)
	_check(ok, "boss fight on with its finale kit")
	if not ok: return
	var boss: Node3D = st.boss
	await _wait(4.0)
	var n0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for i in 3:
		_knock_out()
		await _until(func(): return _sys("Knockout").busy, 2.0)
		await _until(func(): return not _sys("Knockout").busy, 6.0)
		await _wait(3.0)
		# walk back in: the arena spot
		Game.player.respawn_pos = st.zones[st.index].boss_pos + Vector3(0, 0.2, 8); Game.player.respawn()
		await _wait(3.0)
	var fins := Game.main.find_children("*", "Node3D", false, false).filter(func(n): return n.get_script() == preload("res://scripts/chars/crane_finale.gd"))
	_check(is_instance_valid(boss) and not boss.dead and st.active and st.boss == boss, "same boss fight still on")
	_check(fins.size() == 1, "one finale kit (%d)" % fins.size())
	_check(not Game.input_locked and is_equal_approx(Engine.time_scale, 1.0), "input and time scale back")
	var n1 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("[qa]   nodes %d -> %d after 3 knockouts" % [n0, n1])
	_check(n1 - n0 < 300, "no node pile-up (%+d)" % (n1 - n0))

# ---------------------------------------------------------------- Restart from checkpoint mid job
func _restart_job() -> void:
	var jobs := _sys("SideJobs")
	var jid := _job_id(jobs)
	await _until(func(): return jobs.pads.has(jid) and (jid != "gallery" or jobs.popups.size() > 0), 5.0)
	var pad: Vector3 = jobs.pads[jid].pos
	Game.player.respawn_pos = pad + Vector3(0, 0.3, 0); Game.player.respawn()
	await _wait(0.3)
	Game.player.respawn_pos = pad + Vector3(6, 0.3, 0)      # a checkpoint close by (inside the job's leash)
	jobs._start(jid); jobs.run.phase = "go"
	await _wait(1.0)
	_sys("Menus").open_pause(); await _wait(0.2)
	_sys("Menus")._restart_checkpoint()
	await _wait(0.5)
	_check(jobs.run.is_empty(), "job called off by Restart from checkpoint")

# ---------------------------------------------------------------- liberation tip vs a side job
func _tip_job() -> void:
	var lib := _sys("Liberation")
	var jobs := _sys("SideJobs")
	if P32.on("tests") and not Array(args).any(func(a): return a.begins_with("--liberate=")):
		await _until(func(): return lib.crowd != null and lib.crowd.get("ready_") == true, 20.0)
		if not lib.lib.has("docks"): lib._liberate("docks", false)      # (as --liberate=docks)
	var gal: bool = jobs.enabled("gallery")
	await _until(func(): return lib.lib.has("docks") and (jobs.popups.size() > 0 or not gal) and lib.crowd != null and lib.crowd.get("ready_") == true, 20.0)
	_check(lib.lib.has("docks"), "docks liberated")
	# (gallery off in level 1: a stand-in run, which no job code ticks, parked where the gallery pad was in the docks)
	var pad: Vector3 = jobs.pads.gallery.pos if gal else jobs.lay.gallery.pad
	Game.player.respawn_pos = pad + Vector3(0, 0.3, 0); Game.player.respawn()
	await _wait(9.0)      # (a tip waits 8 s after the area is freed)
	if gal: jobs._start("gallery"); jobs.run.phase = "go"
	else: jobs.run = { id = "qa_hold", phase = "go", t = 0.0 }
	var tipped := false
	var end := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < end and not jobs.run.is_empty():
		if gal: jobs.run.next_pop = 99.0     # (no pop-ups: the run just stays on)
		if not lib.tipping.is_empty(): tipped = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check(not tipped, "no tip started during the gallery run")
	jobs._abort("")
	var ok := await _until(func(): return not lib.tipping.is_empty() or lib.tipped("docks"), 20.0)
	_check(ok, "the tip comes once the job is over")

# ---------------------------------------------------------------- hazards inside a set piece
func _gate_hazards() -> void:
	var sp := _sys("Setpieces")
	var hz := _sys("Hazards")
	var e: Dictionary = hz.zones.get("yard_gate", {})
	_check(not e.is_empty(), "yard gate has hazards")
	if e.is_empty(): return
	var barrels: Array = e.items.filter(func(h): return h.get_script() == preload("res://scripts/level/hazards/kinds.gd").VoltBarrel)
	_check(not barrels.is_empty(), "yard gate has fuel cans")
	if barrels.is_empty(): return
	sp._goto_zone("yard_gate")
	var isl: Rect2 = sp.lay.gate.rect
	sp._tp(Vector3(isl.get_center().x + 2.0, 0.1, isl.get_center().y), -PI / 2)
	await _until(func(): return sp.run.get("phase", "") == "hold", 14.0)
	var b: Node3D = barrels[0]
	b.damage(5.0, b.global_position, Vector3.ZERO)
	await _wait(2.0)
	_check(b.used_up(), "fuel can went up")
	_knock_out()
	await _until(func(): return sp.run.is_empty(), 4.0)
	await _wait(2.5)
	sp._tp(Vector3(isl.get_center().x + 2.0, 0.1, isl.get_center().y), -PI / 2)
	await _until(func(): return sp.run.get("phase", "") == "hold", 14.0)
	await _wait(0.5)
	_check(not b.used_up(), "fuel can back for the retry (try %d)" % int(sp.run.get("try", 0)))

# ---------------------------------------------------------------- pause menu while a piece runs
func _pause() -> void:
	var sp := _sys("Setpieces")
	var menus := _sys("Menus")
	sp._goto_zone("yard_gate")
	var isl: Rect2 = sp.lay.gate.rect
	sp._tp(Vector3(isl.get_center().x + 2.0, 0.1, isl.get_center().y), -PI / 2)
	await _until(func(): return sp.run.get("phase", "") == "hold", 14.0)
	await _wait(1.0)
	_check(_loop_on("weld_bead_run"), "weld loop on while the cut runs")
	menus.open_pause()
	await _wait(1.0)
	_check(not _loop_on("weld_bead_run"), "weld loop quiet in the pause menu")
	menus._open_moves()
	for tab in ["bots", "jobs", "moves"]:
		menus._moves_show(tab); await _wait(0.3)
	menus._close_moves()
	menus._open_settings(); await _wait(0.3); menus._close_settings()
	menus.close_pause()
	await _wait(1.0)
	_check(_loop_on("weld_bead_run") or sp.run.get("stall", false), "weld loop back after the pause")

# ---------------------------------------------------------------- leak watch
func _process(dt: float) -> void:
	if not nodes_on: return
	t += dt; sample_t -= dt
	if sample_t > 0.0: return
	sample_t = 10.0
	var s := { t = int(Time.get_ticks_msec() / 1000.0), nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		objects = int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		snd3 = get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false).size(),
		zone = Game.story.current_id() if Game.story else "" }
	var T = preload("res://scripts/systems/teach.gd").inst
	if T and not T.queue.is_empty():
		print("[qa-nodes] teach queue: %s" % [T.queue.map(func(q): return "%s (%.0f s old)" % [q.key, T.t - float(q.born)])])
	samples.append(s)
	if args.has("--qa-nodes-where"): _where()
	print("[qa-nodes] %4ds %-12s nodes %6d orphans %5d objects %7d 3d-snd %4d" % [s.t, s.zone, s.nodes, s.orphans, s.objects, s.snd3])

## `--qa-nodes-where`: with --qa-nodes, the parents whose child counts grew most since the last sample
var _where_last := {}
func _where() -> void:
	var counts := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var k := "%s/%s" % [n.get_parent().name if n.get_parent() else "", n.name]
		counts[k] = n.get_child_count()
		if n.get_child_count() < 400: stack.append_array(n.get_children())
	var d: Array = []
	for k in counts:
		var g: int = counts[k] - int(_where_last.get(k, 0))
		if g > 8: d.append([g, k, counts[k]])
	d.sort_custom(func(x, y): return x[0] > y[0])
	if not _where_last.is_empty():
		for e in d.slice(0, 6): print("[qa-nodes]   +%d under %s (%d)" % e)
		if not d.is_empty():
			var top: Node = null
			for n in get_tree().root.find_children(String(d[0][1]).get_slice("/", 1), "", true, false): top = n
			if top and top.get_child_count() > 0:
				var c: Node = top.get_child(top.get_child_count() - 1)
				print("[qa-nodes]   newest there: %s (%s) script %s" % [c.name, c.get_class(), c.get_script().resource_path if c.get_script() else "-"])
	_where_last = counts

func _exit_tree() -> void:
	if not nodes_on or samples.size() < 2: return

	var a: Dictionary = samples[0]; var b: Dictionary = samples[-1]
	var peak := 0
	for s in samples: peak = maxi(peak, int(s.nodes))
	print("[qa-nodes] summary: %d samples, nodes %d -> %d (peak %d), orphans %d -> %d, 3d-snd %d -> %d" % [samples.size(),
		a.nodes, b.nodes, peak, a.orphans, b.orphans, a.snd3, b.snd3])
