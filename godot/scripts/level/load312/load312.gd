extends RefCounted
## load312: load time after the warm-ups. `--no-load312` turns it all off; `--load312-log` prints what it did.
##  - SCRIPTS  compiling the game's scripts was ~7 s of the ~17 s to the title on the cloud box (738 scripts, every
##             launch: the game runs from its source files). At the title, the scripts loaded by then are written to
##             user://load312/scripts.txt; on the next launch Game asks the engine's loader threads to compile them
##             first thing, beside load246's model preload, so they compile on the other cores while the main thread
##             builds. A build step that needs one still compiling waits for it; one done comes from the cache.
##             Same scripts, same order of _ready / build; only where the compiling happens changes.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-load312") and not OS.has_feature("web")
static var LOG: bool = OS.get_cmdline_user_args().has("--load312-log")
const LIST := "user://load312/scripts.txt"
const L495 := preload("res://scripts/level/load495/load495.gd")
static var _req: PackedStringArray = []
static var _t0 := 0
static var _bad: PackedStringArray = []

static func start(early := false) -> void:     # load495: shot.gd calls it first (early), Game again for --no-load495
	if early != L495.ON: return
	if not ON or not FileAccess.file_exists(LIST): return
	if preload("res://scripts/level/flake265/flake265.gd").no_threaded_loads() and not (L495.ON and L495.HEADLESS): return   # flake265: headless dummy renderer races
	_t0 = Time.get_ticks_msec()
	if L495.start(FileAccess.get_file_as_string(LIST).split("\n", false)): return   # load495: read once, in two parts
	for p in FileAccess.get_file_as_string(LIST).split("\n", false):
		if not ResourceLoader.exists(p) or ResourceLoader.has_cached(p): continue
		if preload("res://scripts/level/o838/o838.gd").ask(p, "", false) == OK: _req.append(p)
	if LOG: print("[load312] %d script compiles requested in %d ms" % [_req.size(), Time.get_ticks_msec() - _t0])

static func at_title() -> void:
	preload("res://scripts/level/first615/first615.gd").shapes()   # first615: before load614 closes its book
	preload("res://scripts/level/load614/load614_mesh.gd").at_title()   # load614
	if not ON: return
	if not L495.at_title():     # load495: a part failed; find the scripts that no longer parse
		for p in FileAccess.get_file_as_string(LIST).split("\n", false):
			if ResourceLoader.has_cached(p) and not (load(p) as Script).can_instantiate(): _bad.append(p)
	var waited := 0
	var failed := 0
	for p in _req:
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: waited += 1
		elif st != ResourceLoader.THREAD_LOAD_LOADED: failed += 1
		var r = ResourceLoader.load_threaded_get(p)
		if r is Script and not (r as Script).can_instantiate(): _bad.append(p)   # a stale entry that no longer parses: off the list
	if LOG: print("[load312] %d script requests released at the title (%d still loading then, %d failed)" % [_req.size(), waited, failed])
	_req.clear()
	preload("res://scripts/level/o838/o838.gd").later(_write)     # load614: listing the folders and writing the file waits for no one

static func _write() -> void:
	var out := PackedStringArray()
	for p in preload("res://scripts/level/phone495/res_dir.gd").walk("res://scripts", ["gd"]):
		if ResourceLoader.has_cached(p): out.append(p)
	for p in _bad:
		if out.has(p): out.remove_at(out.find(p))
	out = preload("res://scripts/level/compile459/compile459.gd").drop_off(out)   # compile459: not the scripts of bots this level never fields
	out = preload("res://scripts/level/load614/load614.gd").drop_dev(out)   # load614: not the test scripts
	DirAccess.make_dir_recursive_absolute(LIST.get_base_dir())
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	if f: f.store_string("\n".join(out)); f.close()
	if LOG: print("[load312] %d scripts loaded at the title written for next launch" % out.size())
