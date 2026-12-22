extends "res://scripts/level/save496/save496_test.gd"
## save497 (`--save497-test=<case,case>`, with --no-capture --save=<name>; NOT --no-title, --no-bots or --no-cutscenes;
## --fixed-fps 60 before the `--`): saves made before 12-21, and the keys added since.
##   file:<path>   a save an older build wrote: Continue keeps all of it and the story stands where it did; then something new
##                 is done (a City Run in free roam, laid sprockets in the docks once they are free), quit, Continue again:
##                 both the old and the new are there
##   bad           (no files needed) the new keys present but wrong, in free roam: no error, the readable part kept
##   badmend       the same, every key and kind of wrong, through save207.mend alone
## `--save497-dir=<folder>` adds a file case for every .json in it. Row per case: "[save497] ROW ...".

func _cases() -> Array:
	var out: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save497-test="): out = Array(a.substr(15).split(",", false))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save497-dir="):
			for f in DirAccess.get_files_at(a.substr(14)): if f.ends_with(".json"): out.append("file:" + a.substr(14).path_join(f))
	return out if not out.is_empty() else ["bad", "badmend"]

func _read(p: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}

## all that the old file had is in the data
func _old_kept(o: Dictionary) -> void:
	var lost: Array = []
	for k in ["completed", "collected", "unlocked"]:
		for e in o.get(k, {}): if o[k][e] and not Game.data[k].get(e, false): lost.append("%s %s" % [k, e])
	var oj: Dictionary = o.get("side_jobs", {})
	for id in oj:
		if id == "cams_hit":
			if SJ._cams_hit().size() != (oj[id] as Array).size(): lost.append("cameras %s" % str(SJ._cams_hit()))
		else:
			for f in oj[id]: if str(SJ.record(id).get(f)) != str(oj[id][f]): lost.append("job %s %s" % [id, f])
	var nibs := func(d: Dictionary): return int(d.get("nibs", 0)) + int(d.get("chrome_nibs", 0))
	if nibs.call(o) != nibs.call(Game.data): lost.append("nibs %d of %d" % [nibs.call(Game.data), nibs.call(o)])
	for w in o.get("weapons", {}): if Game.combat.wdata.has(w) and int(Game.combat.wdata[w].xp) < int(o.weapons[w].get("xp", 0)): lost.append("%s xp" % w)
	_ok("all of the old save is there", lost.is_empty(), str(lost))

func _first_open() -> int:
	for i in Game.level.zones.size(): if not Game.is_complete(Game.level.zones[i].id): return i
	return Game.level.zones.size()

func _setup_file() -> void:
	var o := _read(arg)
	if not _ok("the old save reads", not o.is_empty(), arg): _quit(false); return
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f.store_string(FileAccess.get_file_as_string(arg)); f.close()
	st.snap.file = o
	st.snap.new_keys = ["city_runs", "laid", "roam495_pa"].filter(func(k): return o.has(k))
	await _continue(false)
	await _story_ready()
	await _safe(" (old save)", false)
	S495.note_laid()
	var by := 0
	for k in Game.data.get("laid", []): by += int(S495._laid_value.get(k, 0))
	_kept(int(o.get("nuts", 0)) + by)
	_old_kept(o)
	var zi := _first_open()
	_ok("the story stands where it did", Game.story.index == zi, "index %d, first zone not done %d" % [Game.story.index, zi])
	if Game.story.finished and _roam() != null:
		var r5 := load("res://scripts/level/roam495/roam495.gd")
		if await _wait_until(func(): return r5.inst != null and r5.inst.free, 12.0) and r5.left().is_empty():
			_ok("all found long ago: the ending plays now", await _wait_until(func(): return Game.data.collected.get("roam495:all", false), 10.0))
	# something new
	st.snap.did = []
	Game.combat.invuln = 999.0
	if Game.story.finished and await _pads_up():
		_ok("a City Run starts", await _start_run("yard"))
		await _rings(99); await _secs(0.3)
		_ok("its time is kept", R496.record("yard").has("best"), str(Game.data.get("city_runs")))
		st.snap.did.append("city_runs")
	if Game.is_complete("docks") and not Game.story.active:
		await _take("DocksAnim", 3); await _secs(0.3)
		S495.note_laid()
		_ok("laid sprockets picked up", (Game.data.get("laid", []) as Array).size() > 0)
		st.snap.did.append("laid")
	st.snap.data = Game.data.duplicate(true)
	st.snap.index = Game.story.index
	_leave()

func _check_file() -> void:
	var o := _read(arg)
	await _story_ready()
	await _safe("", false)
	if not Game.story.active and st.snap.did.size() > 0: _kept(_want())
	else: _counts()
	_old_kept(o)
	_idle()
	for k in st.snap.did:
		if k == "laid": _ok("laid still remembered", (Game.data.get(k, []) as Array).size() >= (st.snap.data[k] as Array).size())
		else: _ok("%s still remembered" % k, JSON.stringify(Game.data.get(k)) == JSON.stringify(st.snap.data[k]), "%s, before %s" % [Game.data.get(k), st.snap.data[k]])
	_ok("the story is where it was", Game.story.index == int(st.snap.index), "index %d, before %d" % [Game.story.index, int(st.snap.index)])
	print("[save497] ROW file %s: %d zones, nuts %d, new keys before %s, done since %s, %s quit" % [arg.get_file(), (o.get("completed", {}) as Dictionary).size(), int(o.get("nuts", 0)), st.snap.new_keys, st.snap.did, st.snap.how])

# ---------------------------------------------------------------- the new keys, wrong
const BAD := {
	"city_runs": [[], "x", 3, null, { yard = null }, { yard = 12.0 }, { yard = {} }, { yard = { best = null, splits = [1.0] } }, { yard = { best = "9.5" } }, { yard = { best = 40.0, splits = "x" } }, { yard = { best = 40.0, splits = [1, null, {}] } }, { gone = { best = 5.0, splits = [] } }],
	"laid": [{}, "x", 7, null, [null, 3, {}], ["Gone:1,2,3", 4]],
	"roam495_pa": ["x", [], null, {}, -3.0, 1e9],
	"side_jobs": [{ sprint = { done = true, best = null } }, { sprint = { done = true, best = 7.0, splits = {} } }, { stamps = { done = true, best = 9.0, splits = [null] } }],
}

func _setup_badmend() -> void:
	const S207 := preload("res://scripts/level/save207/save207.gd")
	var n := 0
	for k: String in BAD:
		for v in BAD[k]:
			var d := { "nuts": 5, "completed": {}, "collected": {}, "unlocked": {}, k: v.duplicate(true) if v is Dictionary or v is Array else v }
			S207.mend(d)
			var ok := true
			if d.has("city_runs"): ok = d.city_runs is Dictionary and d.city_runs.values().all(func(r): return r is Dictionary and (r.best is float or r.best is int) and (not r.has("splits") or (r.splits is Array and not r.splits.has(null))))
			if d.has("laid"): ok = ok and d.laid is Array and d.laid.all(func(x): return x is String)
			if d.has("roam495_pa"): ok = ok and (d.roam495_pa is float or d.roam495_pa is int)
			if k == "side_jobs": for id in d.side_jobs: ok = ok and d.side_jobs[id].get("done") and (not d.side_jobs[id].has("best") or d.side_jobs[id].best != null) and (not d.side_jobs[id].has("splits") or (d.side_jobs[id].splits is Array and not d.side_jobs[id].splits.has(null)))
			_ok("%s = %s" % [k, str(v)], ok, str(d.get(k))); n += 1
	var good := { city_runs = { yard = { best = 40.0, splits = [1.0, 40.0] } }, laid = ["DocksAnim:1,2,3"], roam495_pa = 4.0, side_jobs = { sprint = { done = true, best = 7.0, splits = [1.0, 7.0] }, cams_hit = [0.0] } }
	var g: Dictionary = S207.mend(good.duplicate(true))
	_ok("a good one is left alone", good.keys().all(func(k): return str(g[k]) == str(good[k])), str(g))
	print("[save497] ROW badmend %d kinds" % n)
	_next()

func _setup_bad() -> void:
	await _finished({ city_runs = { yard = { best = null, splits = [null, {}, "x"] }, docks = { best = 31.5, splits = "x" }, plaza = 4 }, laid = [null, 3, "Gone:1,2,3"], roam495_pa = "x",
		side_jobs = { sprint = { done = true, best = null, splits = {} }, cams_hit = "x" } })
	st.snap.file = {}
	await _safe()
	_kept(500)
	_ok("the pads are up", await _pads_up())
	_ok("the time that can be read is kept", is_equal_approx(float(R496.record("docks").get("best", 0.0)), 31.5), str(Game.data.get("city_runs")))
	_ok("a City Run starts and ends", await _start_run("yard") and await _rings(99) and float(R496.record("yard").get("best", 0.0)) > 0.0, str(Game.data.get("city_runs")))
	_ok("the progress page fills", R496.rows().size() == 1 and SJ.rows().size() > 0)
	_roam_pa()
	_ok("the speakers' count is a number again", Game.data.get("roam495_pa") is int and int(Game.data.roam495_pa) == 1, str(Game.data.get("roam495_pa")))
	_ok("the sprint starts", await _go("sprint"))
	st.snap.did = []
	_leave()

## the speakers' next line, now
func _roam_pa() -> void:
	var r5: Node = load("res://scripts/level/roam495/roam495.gd").inst
	var p: AudioStreamPlayer3D = r5._panic().get("pa_player")
	r5._pa_line = r5._line_due()
	p.stream = load("res://audio/voice/free_pa_%d.ogg" % r5._pa_line); p.play()
	r5._pa_started()

func _check_bad() -> void:
	await _safe()
	_idle()
	_ok("both times are there", float(R496.record("yard").get("best", 0.0)) > 0.0 and is_equal_approx(float(R496.record("docks").get("best", 0.0)), 31.5), str(Game.data.get("city_runs")))
	print("[save497] ROW bad")
