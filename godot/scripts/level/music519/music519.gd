extends Node
## music519: a theme's first play in a fight doesn't stall (PC). Setting up a theme's three compressed layers takes a few
## ms, on the frame a fight starts. While the title is up, each area and fight theme is set up here once its files are
## loaded (on worker threads: spike294 does the fight themes and the layers, this asks for the area themes), silent, and
## parked by music518 at its start; one every GAP s. Whatever isn't ready when the player presses Play is set up at its first use, as before. `--no-music519` = off (off too with --no-music518).
const M518 := preload("res://scripts/level/music518/music518.gd")
const M495 := preload("res://scripts/level/music495/music495.gd")
const Device := preload("res://scripts/device.gd")
const GAP := 0.12
static var ON: bool = M518.ON and Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-music519")
var log_on := OS.get_cmdline_user_args().has("--music519-log")
var todo: Array = []
var wait := 0.0
var asked := {}            # path -> its AudioStream once loaded, else null
var seen_title := false
var t0 := 0
var no_title := 0.0      # s of frames without the title
var made := 0
var worst := 0
var mem := 0
var done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	t0 = Time.get_ticks_msec()
	todo = M495.BPM.keys().filter(func(t): return not Snd.tracks.has(t) and Snd.has_music(t) and not preload("res://scripts/level/o1052/o1052.gd").mine(t))   # o1052 sets the area themes up
	# the fight themes first: they start on the busiest frame
	todo.sort_custom(func(a, b): return a.begins_with("combat_") and not b.begins_with("combat_"))

func _process(dt: float) -> void:
	if done: _end(); return
	var mn: Node = Game.main.get_node_or_null("Menus") if Game.main and is_instance_valid(Game.main) else null
	var title: bool = mn != null and str(mn.get("state")) == "title"
	if title: seen_title = true
	else:
		no_title += minf(dt, 0.1)
		if seen_title or no_title > 3.0: _end(); return     # Play was pressed, or there is no title
	if todo.is_empty(): _end(); return
	wait -= dt
	if not title or wait > 0.0: return
	for t in todo:
		if Snd.tracks.has(t): todo.erase(t); return
		if not _loaded(t): continue
		todo.erase(t); wait = GAP
		var u := Time.get_ticks_usec(); var m := OS.get_static_memory_usage()
		Snd.ready_track(t)
		worst = maxi(worst, Time.get_ticks_usec() - u); mem += OS.get_static_memory_usage() - m; made += 1
		return

func _loaded(t: String) -> bool:
	var main: String = Snd.MUSIC_DIR + t + ".ogg"
	for p in [M495.STEMS + t + "_r.ogg", M495.STEMS + t + "_m.ogg", main]:
		if not ResourceLoader.exists(p) or ResourceLoader.has_cached(p): continue
		if p != main or t.begins_with("combat_"): return false     # spike294 is on it
		if not asked.has(p):
			if preload("res://scripts/level/o838/o838.gd").ask(p) == OK: asked[p] = null
			return false
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_LOADED: return false
		asked[p] = ResourceLoader.load_threaded_get(p)
	return true

func _end() -> void:
	if not done and log_on: print("[music519] %d themes set up under the title, %d left, %d ms after the load, worst %.1f ms, %.1f MB" % [made, todo.size(), Time.get_ticks_msec() - t0, worst / 1000.0, mem / 1048576.0])
	done = true
	for p in asked:     # a file still on its worker thread is collected once it is in: no waiting for it here
		if asked[p] != null: continue
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		asked[p] = true
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED: ResourceLoader.load_threaded_get(p)
	queue_free()
