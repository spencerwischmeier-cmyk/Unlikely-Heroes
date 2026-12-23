extends Node
## hitch200: one-off frame spikes (area entry, fight start, first use of a weapon/effect).
## `--no-hitch200` turns it off. `--hitch-log[=ms]` prints every frame slower than ms (default 40) with
## the zone, node count change and who was new that frame (dev measurement; costs nothing otherwise).
## What it does: shortly after the level is up it draws one hidden copy of each distinct enemy/weapon material
## (spawned far below the map, a few frames, freed) so shaders compile and the first-use resource loads
## happen at the start, in small slices, not in the first fight. The work is one item per frame.

var _t_last := 0
var _log_ms := -1.0
var _nodes_last := 0
var _queue: Array = []
var _held: Array = []
var _state := 0
var _frames := 0
var _worst := 0.0
var _worst_where := ""
const FAR := Vector3(0, -4200, 0)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--hitch-log": _log_ms = 40.0
		elif a.begins_with("--hitch-log="): _log_ms = float(a.substr(12))
	_t_last = Time.get_ticks_usec()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if args.has("--hitch-probe"): _probe()
	if args.has("--no-hitch200"):
		if _log_ms < 0: set_process(false)
		return
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.2): return
	_build_queue()

## `--hitch-probe`: times the first and next spawns of each bot type (dev measurement; level 1 swaps welder/patch for hornets).
func _probe() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
	for kind in ["hornet", "roller", "plated", "crew", "chief", "hoarder", "hornet"]:
		var times := []
		for i in 3:
			var t0 := Time.get_ticks_usec()
			var b = Game.main.spawn_bot(kind, Vector3(0, -3000, 0))
			times.append((Time.get_ticks_usec() - t0) / 1000.0)
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if b: b.queue_free()
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		print("[probe] spawn %-8s first %7.1f ms  next %7.1f %7.1f ms" % [kind, times[0], times[1], times[2]])
	# in view: the same spawns next to Vesk; the longest of the next frames (draw included) in a rendered run
	if DisplayServer.get_name() != "headless":
		for kind in ["hornet", "roller", "crew"]:
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
			var p0: Vector3 = Game.player.global_position
			var b = Game.main.spawn_bot(kind, p0 + Vector3(3, 0, 3))
			var worst := 0.0
			var last := Time.get_ticks_usec()
			for k in 6:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				var now := Time.get_ticks_usec()
				worst = maxf(worst, (now - last) / 1000.0); last = now
			print("[probe] in-view %-7s slowest of the next 6 frames %.1f ms" % [kind, worst])
			if b: b.queue_free()
	get_tree().quit()

func _zone() -> String:
	var S = Game.get("story")
	if S == null and Game.level: S = Game.level.get("story")
	return str(S.index) if S != null and "index" in S else "?"

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _t_last) / 1000.0
	_t_last = now
	var n := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if _log_ms >= 0.0 and Engine.get_process_frames() > 30:
		if ms > _worst: _worst = ms; _worst_where = "frame %d zone %s" % [Engine.get_process_frames(), _zone()]
		if ms > _log_ms:
			print("[hitch] frame %d %.1f ms zone %s nodes %+d (%d) t=%.1f" % [Engine.get_process_frames(), ms, _zone(), n - _nodes_last, n, Time.get_ticks_msec() / 1000.0])
	_nodes_last = n
	_step()

## Bot models (what the first fight loads on the spot) and the pins that keep them resident.
const SCRIPTS := ["res://scripts/enemy_crew.gd", "res://scripts/enemy_crew_roller.gd"]   # loaded at the first Work Crew spawn
const MODELS := ["res://models/hornet.glb", "res://models/roller.glb", "res://models/crew_roller.glb"]
const EXTRA := ["res://models/chars/crew_riveter.glb", "res://models/chars/crane_cab.glb", "res://models/chars/crane_boom.glb", "res://models/chars/crane_base.glb", "res://models/chars/crane_magnet.glb"]   # Work Crew riveter, boss crane
var _pins: Array = []      # loaded PackedScenes, kept so a freed bot's model is not dropped from the cache

func _build_queue() -> void:
	# PC tier only: the phone build keeps its memory step as it is
	if preload("res://scripts/device.gd").tier() != "pc": return
	if preload("res://scripts/level/flake265/flake265.gd").no_threaded_loads(): return   # flake265: headless dummy renderer races
	for m in MODELS:
		var p: String = Model54.path(m)
		if ResourceLoader.exists(p):
			preload("res://scripts/level/o838/o838.gd").ask(p, "PackedScene")
			_queue.append(p)
	for e in EXTRA:
		if ResourceLoader.exists(e):
			preload("res://scripts/level/o838/o838.gd").ask(e, "PackedScene")
			_queue.append(e)
	for sp in SCRIPTS:
		preload("res://scripts/level/o838/o838.gd").ask(sp)
		_queue.append(sp)
	_state = 1

var _speck: Node3D
var _next := 0

func _step() -> void:
	if _state == 2: _draw_step(); return
	if _state != 1: return
	# one finished model per frame: take the loaded scene and instance it once, off-tree, so the textures and
	# the scene's resources are built before the first fight needs them
	for i in range(_queue.size() - 1, -1, -1):
		var p: String = _queue[i]
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			var res := ResourceLoader.load_threaded_get(p)
			if res is PackedScene: _pins.append(res); (res as PackedScene).instantiate().free()
			elif res: _pins.append(res)
			_queue.remove_at(i)
			return
	if _queue.is_empty():
		_state = 2; _frames = 0

## State 2: a speck-sized copy of each bot model sits inside Vesk for a few frames, one model at a time, so its
## textures and meshes are uploaded to the GPU (and its shaders compiled) while nothing is going on.
func _draw_step() -> void:
	_frames += 1
	if _speck and is_instance_valid(_speck):
		if _frames >= 4: _speck.queue_free(); _speck = null; _frames = 0
		return
	if _frames < 20: return   # a pause between models, so no two upload in the same stretch
	if _next >= _pins.size(): _state = 3; return
	var res = _pins[_next]; _next += 1
	if not (res is PackedScene) or Game.player == null: return
	var n = (res as PackedScene).instantiate()
	if not (n is Node3D): n.free(); return
	_speck = n
	_speck.scale = Vector3.ONE * 0.02
	Game.player.add_child(_speck)
	_speck.position = Vector3(0, 1.0, 0)
	_frames = 0

func _exit_tree() -> void:
	if _log_ms >= 0.0: print("[hitch] worst %.1f ms at %s" % [_worst, _worst_where])
