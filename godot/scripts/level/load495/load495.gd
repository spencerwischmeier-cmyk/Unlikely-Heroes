extends RefCounted
## load495 (H321, 2026-12-21): load time to the title. `--no-load495` turns it off; `--load495-log` prints what it did.
##  - READ ONCE  compiling the game's ~1,175 scripts is ~11 s of the ~17 s to the title on the cloud box, and the engine
##               compiles one script at a time however many threads ask (load312's threads wait for each other). About
##               a third of that was repeat work: to compile a script the engine first reads every script it mentions
##               (game.gd, snd.gd, player.gd ...), and throws those readings away as soon as that script is done, so
##               game.gd was read again for each of the ~450 scripts that use it. Here load312's list is written as a
##               small script that preloads them (user://load495/part_N.gd). While it compiles, every reading is kept,
##               so each script is read once. It loads on a worker thread, in load312's place.
##  - EARLY      it starts when the first autoload (shot.gd) is made, not at Game._ready: by then the engine had
##               already compiled the autoloads, main.gd and all they preload (~270 scripts) one by one.
##  - TWO PARTS  the systems (built after the level) are a second part, so they compile while the main thread builds
##               the level. More parts would read the shared scripts again for each (25 scripts a part is as slow as
##               one by one), and splitting the areas made the build wait for the later parts.
##  - CAM146     its start-up pass looked through every multimesh piece of the fight areas for each body with no mesh
##               of its own (~0.35 s at the title and on every reload); it now looks in the 1 m cells around the body.
## The parts are kept until the game closes, never dropped: the engine clears the scripts a freed script was the only one
## to preload, even while nodes still use them. (It also means Quit to Title finds every script compiled.)
## Skipped where load312 is (first launch: no list yet; web; headless: flake265). `--load495-headless` runs it in a
## headless run too, on the main thread (the title came up ~1.8 s sooner here).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-load495") and not OS.has_feature("web")
static var HEADLESS: bool = OS.get_cmdline_user_args().has("--load495-headless")
static var LOG: bool = OS.get_cmdline_user_args().has("--load495-log")
const O838 := preload("res://scripts/level/o838/o838.gd")
const DIR := "user://load495/"
static var _hubs: Array = []         # the compiled parts, kept (see above)
static var _files: PackedStringArray = []
static var _task := -1
static var _thread: Thread = null     # o838: in place of the pool task
static var _t0 := 0
static var _ms: PackedInt32Array = []

## which part a script goes in (its own preloads come along with it whichever that is)
static func _part(p: String) -> int:
	return 1 if p.begins_with("res://scripts/systems/") else 0

## load312.start: compile its list in parts. False = not done here, load312 asks for them one by one as before.
static func start(list: PackedStringArray) -> bool:
	if not ON or list.is_empty(): return false
	_t0 = Time.get_ticks_msec()
	var src := ["extends RefCounted\n", "extends RefCounted\n"]
	if preload("res://scripts/level/o739/o739.gd").ON:     # o739: lines first, glued once
		var lines := [PackedStringArray(["extends RefCounted"]), PackedStringArray(["extends RefCounted"])]
		for i in list.size():
			if ResourceLoader.exists(list[i]): lines[_part(list[i])].append("const S%d = preload(\"%s\")" % [i, list[i]])
		for k in 2: src[k] = "\n".join(lines[k]) + "\n"
	else:
		for i in list.size():
			if ResourceLoader.exists(list[i]): src[_part(list[i])] += "const S%d = preload(\"%s\")\n" % [i, list[i]]     # (a renamed or deleted script is left out)
	DirAccess.make_dir_recursive_absolute(DIR)
	_files.clear()
	for k in src.size():
		var path := DIR + "part_%d.gd" % k
		if not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path) != src[k]:
			var tmp := "%s.%d" % [path, OS.get_process_id()]     # (written aside, then swapped in: test runs share user://)
			var f := FileAccess.open(tmp, FileAccess.WRITE)
			if f == null or not f.store_string(src[k]): _files.clear(); return false
			f.close()
			if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK: _files.clear(); return false
		_files.append(path)
	if DisplayServer.get_name() == "headless": _compile(); return true     # (--load495-headless: no loader threads there, flake265)
	if O838.ON: _thread = O838.run(_compile)
	else: _task = WorkerThreadPool.add_task(_compile, true, "load495")
	if LOG: print("[load495] %d scripts asked for in %d parts at %d ms" % [list.size(), _files.size(), _t0])
	return true

static func _compile() -> void:
	for p in _files:
		_hubs.append(load(p))
		_ms.append(Time.get_ticks_msec() - _t0)

## load312.at_title: wait for the last part (done long before, normally). False = a listed script no longer compiles.
static func at_title() -> bool:
	if _files.is_empty(): return true
	var early := not _thread.is_alive() if _thread else _task < 0 or WorkerThreadPool.is_task_completed(_task)
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	if _thread and _thread.is_started(): _thread.wait_to_finish()
	_task = -1; _thread = null
	_files.clear()     # (after the wait: the worker reads it)
	var ok := _hubs.all(func(h): return h != null and h.can_instantiate())
	if LOG: print("[load495] parts %s by %s ms%s" % ["compiled" if ok else "FAILED", str(_ms), "" if early else " (still going at the title)"])
	return ok

# ------------------------------------------------------------------ cam146's piece search
static var _cells := {}              # Vector2i (1 m cell) -> indices into the list, for one pass (near_done drops it)
static var _cells_n := -1
## the entries of cam146's piece list ([multimesh, index, transform, world place]) that can be within 0.9 m of `at` on
## the ground, in the list's own order (it keeps the first four it finds)
static func near(list: Array, at: Vector3) -> Array:
	if _cells_n != list.size():
		_cells.clear(); _cells_n = list.size()
		for i in list.size():
			var w: Vector3 = list[i][3]
			var c := Vector2i(floori(w.x), floori(w.z))
			if not _cells.has(c): _cells[c] = PackedInt32Array()
			_cells[c].append(i)
	var ids := PackedInt32Array()
	var c0 := Vector2i(floori(at.x), floori(at.z))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			ids.append_array(_cells.get(c0 + Vector2i(dx, dz), PackedInt32Array()))
	ids.sort()
	var out: Array = []
	for i in ids: out.append(list[i])
	return out
static func near_done() -> void:
	_cells = {}; _cells_n = -1
