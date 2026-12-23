extends RefCounted
## compile459 (H259, 2026-12-15): scripts compiled on first use during play, and the first frame.
## `--no-compile459` turns every fix off; `--compile459-log` prints each script that compiles after the title (the
## probe: which ones still compile on the main thread in play, when, and how long that frame took).
## Fixes (each described where it is):
##  - PLAY SCRIPTS  scripts first loaded after the title compile on the loader threads at the title (below).
##  - WELDER        main.gd no longer preloads the Spot Welder's script: level 1's roster never fields one (it loads at
##                  a welder's first spawn, e.g. with --no-foes41), and load312's list leaves it out (drop_off). The
##                  Scrap Hoarder's script was already loaded only at a hoarder's spawn, so level 1 never loads it.
##  - FIRST FRAME   cam187's first-frame work measured; left as it was (below: why).
## `--compile459-check` compares each with the old way and prints "[compile459-check] N checks, M differences {...}".
static var ON: bool = not OS.get_cmdline_user_args().has("--no-compile459") and not OS.has_feature("web")
static var LOG: bool = OS.get_cmdline_user_args().has("--compile459-log")
static var CHECK: bool = OS.get_cmdline_user_args().has("--compile459-check")

# ------------------------------------------------------------------ probe (--compile459-log)
static var _all := PackedStringArray()      # every res://scripts .gd
static var _was := {}                       # path -> true: cached at the last look
static var _t_title := 0
static var _f := 0
static var _last_us := 0
static var _late: Array = []                # [path, s after the title, frame ms]

static var _listed_at_launch := PackedStringArray()     # (check) off-bot scripts that load312's list asked for this launch
static func start(tree: SceneTree) -> void:
	if CHECK and FileAccess.file_exists("user://load312/scripts.txt"):
		var l := FileAccess.get_file_as_string("user://load312/scripts.txt").split("\n", false)
		for k in OFF_BOTS:
			for p in OFF_BOTS[k]:
				if l.has(p): _listed_at_launch.append(p)
	if LOG: tree.process_frame.connect(func(): _poll(tree), CONNECT_ONE_SHOT)
	if ON: tree.process_frame.connect(func(): at_title(tree), CONNECT_ONE_SHOT)

# ------------------------------------------------------------------ play-time scripts, compiled on the loader threads
## load312 compiles on the loader threads the scripts that were loaded by the title (its list is written at the first
## frame). The ones first loaded after that compiled on the main thread the first time they were used, in play:
## env361 / env396 / env402's area dressing files (built a frame each from ~1.5 s after the title), dock180's
## forklifts, the Work Crew (and its barricade) at the first crew spawn, and each cutscene's scene file when it starts.
## At the first frame (the title) they are asked of the loader threads, for this level and tier only (a layer that is
## off, a bot the level's roster leaves out, nothing is asked), and kept once compiled so the game's own load() of
## each, and a Quit to Title rebuild, take the compiled script from the cache. Same scripts, same build order; only
## where the compile happens changes (none of them has a static initialiser that reads game state; they and their
## preloads hold only flags and lazily made meshes). Skipped where load312 is (headless: flake265; web).
static var _req: PackedStringArray = []
static var _pins: Array = []               # the compiled scripts (kept so the cache keeps them; a script is not an Object key)
static var _pin_paths: PackedStringArray = []

static func play_scripts() -> PackedStringArray:
	var out := PackedStringArray()
	var args := OS.get_cmdline_user_args()
	var envs := [["env361", "e361"], ["env396", "e396"], ["env402", "e402"]]
	if not args.has("--no-load496"):     # load496 (2026-12-22): the later dressing layers too, and the light survey lights226 runs ~40 s into play
		envs.append_array([["env422", "e422"], ["env451", "e451"], ["env477", "e477"]])
		if not args.has("--no-lights226"): out.append("res://scripts/level/lights226/lights226_probe.gd")
	for e in envs:      # (load(): all of them are compiled by the title)
		var E: Script = load("res://scripts/level/%s/%s.gd" % [e[0], e[0]])
		if not E.on(): continue
		for a in E.AREAS:
			if not args.has("--no-%s-%s" % [e[0], a]): out.append("res://scripts/level/%s/areas/%s_%s.gd" % [e[0], e[1], a])
	out.append("res://scripts/level/dock180/dock180_forklift.gd")
	var R: Script = load("res://scripts/level/enemy_roster.gd")
	for k in BOTS:
		if R.allowed(k): out.append(BOTS[k])
	if not args.has("--no-cutscenes"):
		var C: Script = load("res://scripts/systems/cutscenes.gd")
		for id in C.SCENES: if not args.has("--no-cut-" + id): out.append(C.SCENES[id])
		for id in C.extra_scenes: if not args.has("--no-cut-" + id): out.append(C.extra_scenes[id])
	var keep := PackedStringArray()
	for p in out: if ResourceLoader.exists(p) and not keep.has(p): keep.append(p)
	return keep
## load312's list (written at the title from what is compiled by then) without the scripts of bots the level's roster
## leaves out: once listed (an older build preloaded the welder with main.gd), load312's own request kept the welder
## compiled at every title, so it stayed on the list for good
const OFF_BOTS := { welder = ["res://scripts/enemy_welder.gd", "res://scripts/weld_seam.gd"], hoarder = ["res://scripts/enemy_hoarder.gd"] }
static func drop_off(list: PackedStringArray) -> PackedStringArray:
	if not ON: return list
	var R: Script = load("res://scripts/level/enemy_roster.gd")
	for k in OFF_BOTS:
		if R.allowed(k): continue
		for p in OFF_BOTS[k]:
			if list.has(p): list.remove_at(list.find(p))
	return list
const BOTS := { crew = "res://scripts/enemy_crew.gd", hoarder = "res://scripts/enemy_hoarder.gd" }   # main.spawn_bot's load()s

static func at_title(tree: SceneTree) -> void:
	if OS.get_cmdline_user_args().has("--compile459-time"):     # (dev: what each costs on the main thread, compiled here one by one)
		var tot := 0
		for p in play_scripts():
			var t := Time.get_ticks_usec()
			if ResourceLoader.has_cached(p): continue
			load(p)
			tot += Time.get_ticks_usec() - t
			print("[compile459] main-thread compile %6.1f ms  %s" % [(Time.get_ticks_usec() - t) / 1000.0, p])
		print("[compile459] main-thread compile total %.0f ms" % (tot / 1000.0))
	if CHECK:
		tree.root.tree_exiting.connect(_final_checks)
		if FileAccess.file_exists("user://load312/scripts.txt") and preload("res://scripts/level/load312/load312.gd").ON:   # (load312 wrote it just now, this same frame)
			var l := FileAccess.get_file_as_string("user://load312/scripts.txt").split("\n", false)
			var R: Script = load("res://scripts/level/enemy_roster.gd")
			for k in OFF_BOTS:
				if R.allowed(k): continue
				for p in OFF_BOTS[k]: check("off bot left off load312's list", not l.has(p), p)
	if preload("res://scripts/level/flake265/flake265.gd").no_threaded_loads(): return   # flake265: headless dummy renderer races
	var t0 := Time.get_ticks_usec()
	for p in play_scripts():
		if ResourceLoader.has_cached(p): _pins.append(load(p)); _pin_paths.append(p); continue
		if preload("res://scripts/level/o838/o838.gd").ON: _req.append(p); continue      # o838: on a thread of its own, below
		if preload("res://scripts/level/o838/o838.gd").ask(p, "", false) == OK: _req.append(p)
	if LOG: print("[compile459] %d play-time scripts asked of the loader threads at the title (%d already compiled) in %.1f ms" % [_req.size(), _pins.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	if preload("res://scripts/level/o838/o838.gd").ON and not _req.is_empty():
		_quit = false
		_thread = preload("res://scripts/level/o838/o838.gd").run(_compile.bind(_req.duplicate()), func(): _quit = true)
	if not _req.is_empty(): tree.process_frame.connect(_collect)

## --compile459-check, at the quit: a bot the level's roster leaves out was never spawned, so its script was never
## loaded (the welder's was, with main.gd, before compile459)
static func _final_checks() -> void:
	if not _pin_paths.is_empty() or not _req.is_empty(): _check_pins()
	var R: Script = load("res://scripts/level/enemy_roster.gd")
	for k in ["welder", "hoarder"]:
		if not R.allowed(k):     # (unless an older build's load312 list asked for it at launch: drop_off takes it off for the next)
			var p: String = OFF_BOTS[k][0]
			check("%s script never loaded" % k, not ResourceLoader.has_cached(p) or _listed_at_launch.has(p), "listed at launch: %s" % _listed_at_launch.has(p))
	if not _listed_at_launch.is_empty(): print("[compile459-check] off-bot scripts on load312's list at launch (an older build's): %s" % _listed_at_launch)
	print("[compile459-check] %d checks, %d differences %s" % [checks, diffs, str(_kinds)])

## o838: one thread instead of the engine's loader threads (it compiles one script at a time either way): a file that a script preloads
## there left a small object behind at the quit
static var _thread: Thread = null
static var _quit := false
static var _got := {}      # path -> script or null; read once the thread is done
static func _compile(list: PackedStringArray) -> void:
	for p in list:
		if _quit: return
		_got[p] = load(p)

## each frame: keep the ones done (load_threaded_get of a finished request does not wait)
static func _collect() -> void:
	if _thread:
		if _thread.is_alive(): return
		if _thread.is_started(): _thread.wait_to_finish()
		_thread = null
		for p in _req:
			if _got.get(p) != null: _pins.append(_got[p]); _pin_paths.append(p)
			elif LOG or CHECK: print("[compile459] threaded compile failed: %s" % p)
			if LOG: print("[compile459] compiled on its own thread: %s by %d ms" % [p, Time.get_ticks_msec()])
		_got = {}; _req.clear()
	for i in range(_req.size() - 1, -1, -1):
		var p := _req[i]
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var r = ResourceLoader.load_threaded_get(p) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		if r != null: _pins.append(r); _pin_paths.append(p)
		elif LOG or CHECK: print("[compile459] threaded compile failed: %s (status %d)" % [p, st])
		_req.remove_at(i)
		if LOG: print("[compile459] compiled on a loader thread: %s at %d ms" % [p, Time.get_ticks_msec()])
	if _req.is_empty(): (Engine.get_main_loop() as SceneTree).process_frame.disconnect(_collect)

## --compile459-check: every kept script is the one the game's load() hands out (the same compiled script) and can run
static func _check_pins() -> void:
	for i in _pins.size():
		var s: Script = _pins[i]
		check("play script cached", ResourceLoader.has_cached(_pin_paths[i]) and load(_pin_paths[i]) == s and s.can_instantiate(), _pin_paths[i])
	check("no request left", _req.is_empty(), str(_req))

## first frame (the title, or play with --no-title): note what is compiled, then look every frame for new ones
static func _poll(tree: SceneTree) -> void:
	_all = preload("res://scripts/level/phone495/res_dir.gd").walk("res://scripts", ["gd"])
	for p in _all: if ResourceLoader.has_cached(p): _was[p] = true
	_t_title = Time.get_ticks_msec()
	print("[compile459] %d of %d scripts compiled at the first frame" % [_was.size(), _all.size()])
	_last_us = Time.get_ticks_usec()
	tree.process_frame.connect(func(): _look())
	tree.root.tree_exiting.connect(func(): _report())

static func _look() -> void:
	_f += 1
	var now := Time.get_ticks_usec()
	var ms := (now - _last_us) / 1000.0
	_last_us = now
	if _f % 3 != 0 and ms < 30.0: return     # (every 3rd frame, and every slow one)
	for p in _all:
		if not _was.has(p) and ResourceLoader.has_cached(p):
			_was[p] = true
			_late.append([p, (Time.get_ticks_msec() - _t_title) / 1000.0, ms])
			print("[compile459] compiled in play: %s at +%.1f s (frame %.0f ms)%s" % [p, _late.back()[1], ms, " (asked of the loader threads)" if _req.has(p) or _pin_paths.has(p) else ""])

static func _report() -> void:
	print("[compile459] %d scripts compiled after the first frame: %s" % [_late.size(), str(_late.map(func(e): return e[0].get_file()))])

# ------------------------------------------------------------------ cam187's first frame: left as it is
## Measured (headless, cloud box): cam187's first _process is ~50-70 ms, ~45 of it fix371_lip._find (two walks over
## every MeshInstance3D of the level for the arena's hidden cover blocks and the glowing lips on them), the rest its
## unit refresh (~10) and perf193's near-unit pass (~7). The search runs again ~2 s after Continue (the rebuild frees
## the lips). Neither way to cut it gives the same result:
##  - sliced over frames, it found 10 lips where the search at its end found 14 (meshes turn visible / hidden while
##    the level settles, so the answer depends on the moment it is taken);
##  - one walk instead of two (same lips, checked 4 of 4) saved only ~10-20 % (31 vs 41 ms, 44 vs 49 ...), inside
##    the run-to-run noise; not worth a change to fix371.
## So cam187 / fix371 are unchanged.

# ------------------------------------------------------------------ check (--compile459-check)
static var checks := 0
static var diffs := 0
static var _kinds := {}
static func check(what: String, same: bool, detail := "") -> void:
	checks += 1
	_kinds[what] = int(_kinds.get(what, 0)) + 1
	if not same:
		diffs += 1
		print("[compile459-check] DIFF %s %s" % [what, detail])
