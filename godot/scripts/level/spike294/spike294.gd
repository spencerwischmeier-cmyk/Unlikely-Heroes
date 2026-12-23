extends Node
## spike294 (2026-12-11): frame spikes in fights. Found with spike294_log.gd (`--spike294-log`), perf193's
## `--p193-spike` and spike294_spawn.gd (`--spike294-spawn`), in all eight level 1 fights. `--no-spike294` = all off.
##   PREWARM  the first bot of a kind cost 85-140 ms to spawn (its model's first load), the first fight theme 280 ms
##            (music file load in Snd.set_track) and each sound's first play its file load. They load here on worker
##            threads once the level is up, and are held (keyed by path), so the game's own load() calls find them
##            in the resource cache: the same resources, nothing played or spawned, nothing else changes.
##   CLIP231  clip231's one-off crowd-grid build waits while a fight is on (bots close to Vesk) and goes on after.
##   CHAOS    perf193's list of the level's Chaos_* groups (the docks forklift asks for it 4x a second) is kept from
##            node_added instead of a whole-level find_children every 5 s (a 15-27 ms frame each time).
static var ON := not OS.get_cmdline_user_args().has("--no-spike294")
## `--spike294-check`: the kept Chaos_* list against the old search every 5 s (counts printed by the logger at exit)
static var CHECK := OS.get_cmdline_user_args().has("--spike294-check")
static var checks := 0
static var misses := 0
static var _chk_t := 0
const V176 := preload("res://scripts/level/voice176/voice176.gd")

## clip231: hold the grid build for now?
static func hold_build() -> bool:
	return ON and V176.fight_on()

# ---------------------------------------------------------------- prewarm
static var _held := {}          # path -> Resource (by path: one entry whatever the reloads)
var _todo: Array = []
var _wait: Array = []
var log_on := OS.get_cmdline_user_args().has("--spike294-log") or Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--spike294-log="))
var _t0 := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_t0 = Time.get_ticks_msec()
	# models only with a real renderer: Godot 4.7.2's headless dummy renderer loses meshes on threaded loads (flake265)
	if DisplayServer.get_name() != "headless":
		for p in ["res://models/roller.glb", "res://models/hornet.glb", "res://models/crew_roller.glb"]:
			_todo.append(Model54.path(p))
		_todo.append("res://models/chars/crew_riveter.glb")
	_todo.append_array(["res://scripts/enemy_crew.gd", "res://scripts/enemy_crew_roller.gd"])
	for t in ["combat_a", "combat_b", "combat_c", "boss", "boss_b", "boss_chief"]:
		for ext in [".ogg", ".mp3"]:
			if ResourceLoader.exists(Snd.MUSIC_DIR + t + ext): _todo.append(Snd.MUSIC_DIR + t + ext); break
	_todo.append_array(preload("res://scripts/level/music495/music495.gd").files())   # music495: the themes' layers
	_todo.append_array(preload("res://scripts/level/warm500/warm500.gd").files())   # warm500: area music, citizens and set pieces first met in play
	for n in Snd.streams:
		var v = Snd.streams[n]
		if v is String: _todo.append(v)
	_todo = _todo.filter(func(p): return not _held.has(p) and not preload("res://scripts/level/o1052/o1052.gd").later(p) and ResourceLoader.exists(p))

func _process(_dt: float) -> void:
	# a few requests at a time; collect what has finished
	while _wait.size() < 4 and not _todo.is_empty():
		var p: String = _todo.pop_front()
		if preload("res://scripts/level/o838/o838.gd").ask(p) == OK: _wait.append(p)
	for p in _wait.duplicate():
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		if st == ResourceLoader.THREAD_LOAD_LOADED: _held[p] = ResourceLoader.load_threaded_get(p)
		_wait.erase(p)
	if _todo.is_empty() and _wait.is_empty():
		if log_on: print("[spike294] prewarm: %d resources held, %d ms" % [_held.size(), Time.get_ticks_msec() - _t0])
		queue_free()

# ---------------------------------------------------------------- Chaos_* groups
static var _chaos: Array = []
static var _chaos_on := false
static func chaos_groups(L: Node) -> Array:
	if not _chaos_on or not is_instance_valid(_chaos_root) or _chaos_root != L:
		_chaos_on = true; _chaos_root = L
		_chaos = preload("res://scripts/level/boot299/boot299.gd").kept(L, "chaos").duplicate() if preload("res://scripts/level/o952/o952.gd").ON and preload("res://scripts/level/boot299/boot299.gd").ON else L.find_children("Chaos_*", "Node3D", true, false)
		var tree := L.get_tree()
		if tree and not tree.node_added.is_connected(_chaos_added): tree.node_added.connect(_chaos_added)
	if _chaos.any(func(n): return not is_instance_valid(n) or not n.is_inside_tree()):
		_chaos = _chaos.filter(func(n): return is_instance_valid(n) and n.is_inside_tree())
	if CHECK:
		var now := Time.get_ticks_msec()
		if now - _chk_t > 5000:
			_chk_t = now
			var old := L.find_children("Chaos_*", "Node3D", true, false)
			checks += 1
			if old.size() != _chaos.size() or old.any(func(n): return not _chaos.has(n)): misses += 1; print("[spike294] chaos list differs: tree %d, kept %d" % [old.size(), _chaos.size()])
	return _chaos
static var _chaos_root: Node
static func _chaos_added(n: Node) -> void:
	if n is Node3D and String(n.name).begins_with("Chaos_") and is_instance_valid(_chaos_root) and _chaos_root.is_ancestor_of(n) and not _chaos.has(n): _chaos.append(n)
