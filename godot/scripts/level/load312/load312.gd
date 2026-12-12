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
static var _req: PackedStringArray = []
static var _t0 := 0

static func start() -> void:
	if not ON or not FileAccess.file_exists(LIST): return
	if preload("res://scripts/level/flake265/flake265.gd").no_threaded_loads(): return   # flake265: headless dummy renderer races
	_t0 = Time.get_ticks_msec()
	for p in FileAccess.get_file_as_string(LIST).split("\n", false):
		if not ResourceLoader.exists(p) or ResourceLoader.has_cached(p): continue
		if ResourceLoader.load_threaded_request(p, "", false) == OK: _req.append(p)
	if LOG: print("[load312] %d script compiles requested in %d ms" % [_req.size(), Time.get_ticks_msec() - _t0])

static func at_title() -> void:
	if not ON: return
	var waited := 0
	for p in _req:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_LOADED: waited += 1
		ResourceLoader.load_threaded_get(p)
	if LOG: print("[load312] %d script requests released at the title (%d still loading then)" % [_req.size(), waited])
	_req.clear()
	var out := PackedStringArray()
	_walk("res://scripts", out)
	DirAccess.make_dir_recursive_absolute(LIST.get_base_dir())
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	if f: f.store_string("\n".join(out)); f.close()
	if LOG: print("[load312] %d scripts loaded at the title written for next launch" % out.size())

static func _walk(dir: String, out: PackedStringArray) -> void:
	for d in DirAccess.get_directories_at(dir): _walk(dir.path_join(d), out)
	for f in DirAccess.get_files_at(dir):
		f = f.trim_suffix(".remap")
		if f.get_extension() != "gd": continue
		var p := dir.path_join(f)
		if ResourceLoader.has_cached(p): out.append(p)
