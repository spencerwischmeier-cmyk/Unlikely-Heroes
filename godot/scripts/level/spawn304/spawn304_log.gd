extends Node
## spawn304 logger (`--spawn304-log`, test-only): what each enemy spawn costs on its frame.
## main.spawn_bot is timed (the synchronous part: instantiate, _ready, model, materials, colliders, hooks) with the
## nodes it added; every frame's length is kept, so each spawn row also shows its frame and the next two against
## the median frame. At the quit (or `--s304-report-at=<s>`) it prints per kind (first spawn / later ones) and per
## wave (spawns within 1 s of each other). Rows "[spawn304] ...".
static var LOG := OS.get_cmdline_user_args().has("--spawn304-log")
static var me: Node
var spawns: Array = []      # { kind, us, nodes, frame, t, first, wave }
var frames := {}            # process frame -> ms
var _last := 0
var _seen := {}
var _nodes := 0
var _wave := -1
var _wave_t := -100.0
var _t := 0.0

static func timed(main: Node, kind: String, pos: Vector3, zone: Rect2) -> Node3D:
	if me == null:
		me = load("res://scripts/level/spawn304/spawn304_log.gd").new(); me.name = "Spawn304Log"
		main.get_tree().root.add_child(me)
	return me._timed(main, kind, pos, zone)

func _timed(main: Node, kind: String, pos: Vector3, zone: Rect2) -> Node3D:
	_nodes = 0
	var t0 := Time.get_ticks_usec()
	var b: Node3D = main._spawn_bot(kind, pos, zone)
	var us := Time.get_ticks_usec() - t0
	var k := kind
	if b != null and b.get_script(): k = (b.get_script() as Script).resource_path.get_file().get_basename().replace("enemy_", "")
	if b != null and "plated" in b and b.get("plated"): k += "(plated)"
	if _t - _wave_t > 1.0: _wave += 1
	_wave_t = _t
	var first := not _seen.has(k); _seen[k] = true
	if b != null and "flash_mats" in b: _look.call_deferred(b, k)
	spawns.append({ kind = k, us = us, nodes = _nodes, frame = Engine.get_process_frames(), t = _t, first = first, wave = _wave, ms = Time.get_ticks_msec(), zone = str(Game.story.zones[Game.story.index].id) if Game.story and "index" in Game.story and Game.story.index >= 0 and Game.story.index < Game.story.zones.size() else "?" })
	return b

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -2000000000
	get_tree().node_added.connect(func(_n): _nodes += 1)
	_last = Time.get_ticks_usec()
	if OS.get_cmdline_user_args().has("--s304-hold"):   # mirror the PC: spike294 holds the enemy models there (headless skips its threaded loads)
		for p in ["res://models/roller.glb", "res://models/hornet.glb", "res://models/crew_roller.glb"]: _held.append(load(Model54.path(p)))
		for p in ["res://models/chars/crew_riveter.glb"]: if ResourceLoader.exists(p): _held.append(load(p))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--s304-report-at="): get_tree().create_timer(float(a.substr(17)), true, false, true).timeout.connect(report)
		if a.begins_with("--s304-every="): _every = float(a.substr(13))

func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	frames[Engine.get_process_frames() - 1] = (now - _last) / 1000.0
	_last = now
	_t += dt
	if _every > 0.0 and int(_t / _every) != int((_t - dt) / _every): _done = false; report()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST: report()

var _done := false
var looks := {}   # kind -> { "flash/surfaces/variant": count } (the look each spawn got: same with and without spawn304)
func _look(b: Node, k: String) -> void:
	if not is_instance_valid(b): return
	var tot := 0; var fl := 0
	var fm: Array = b.get("flash_mats")
	var st: Array = [b]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			for si in (n as MeshInstance3D).mesh.get_surface_count():
				tot += 1
				if (n as MeshInstance3D).get_active_material(si) in fm: fl += 1
	var key := "%d/%d v%s" % [fl, tot, str(b.get("variant"))]
	if not looks.has(k): looks[k] = {}
	looks[k][key] = int(looks[k].get(key, 0)) + 1
var _held: Array = []
var _every := 0.0
func report() -> void:
	if _done or spawns.is_empty(): return
	_done = true
	var fl: Array = frames.values(); fl.sort()
	var med: float = fl[fl.size() / 2] if fl.size() > 0 else 0.0
	print("[spawn304] %d spawns in %d waves; median frame %.1f ms" % [spawns.size(), _wave + 1, med])
	var by := {}
	for s in spawns:
		if not by.has(s.kind): by[s.kind] = { first = [], later = [], fr = [], nodes = 0, n = 0 }
		var e: Dictionary = by[s.kind]
		(e.first if s.first else e.later).append(s.us / 1000.0)
		e.nodes += s.nodes; e.n += 1
	for k in by:
		var e: Dictionary = by[k]
		var lt: Array = e.later.duplicate(); lt.sort()
		print("[spawn304] KIND %-14s n %3d  first %6.1f ms  later median %6.1f max %6.1f ms  nodes/spawn %d" % [k, e.n, e.first[0] if e.first.size() else 0.0,
			lt[lt.size() / 2] if lt.size() else 0.0, lt.back() if lt.size() else 0.0, e.nodes / maxi(e.n, 1)])
	var waves := {}
	for s in spawns:
		if not waves.has(s.wave): waves[s.wave] = { zone = s.zone, t = s.t, ms = s.ms, us = 0, kinds = {}, frames = {} }
		var w: Dictionary = waves[s.wave]
		w.us += s.us; w.kinds[s.kind] = int(w.kinds.get(s.kind, 0)) + 1
		for f in [s.frame - 1, s.frame, s.frame + 1]: w.frames[f] = frames.get(f, 0.0)
	var tot := 0.0; var worst_all := 0.0
	for wi in waves:
		var w: Dictionary = waves[wi]
		var worst: float = w.frames.values().max()
		tot += w.us / 1000.0; worst_all = maxf(worst_all, worst)
		print("[spawn304] WAVE %2d %-12s abs %7.2f t %6.1f s  spawn code %6.1f ms  worst frame %6.1f ms  %s" % [wi, w.zone, w.ms / 1000.0, w.t, w.us / 1000.0, worst, str(w.kinds)])
	for k in looks: print("[spawn304] LOOK %s %s" % [k, str(looks[k])])
	print("[spawn304] TOTAL spawn code %.1f ms; worst spawn-frame %.1f ms" % [tot, worst_all])
