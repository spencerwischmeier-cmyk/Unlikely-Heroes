extends Node
## fx482 story (dev, `--fx482-story`, with --story-auto and --spike294-log; headless is fine): which frames restart a
## looping level billboard emitter that preprocesses (black481), stamped with the real time (rt=; spike294's row for
## that frame has the next rt). An emitter restarts (and preprocesses) when it enters the tree emitting or turns
## emitting again. Prints one row per such frame, the
## worst first at the end, then quits a few seconds after story-auto stops at the boss (spike294 prints its summary).
var _known := {}      # emitter instance id -> was emitting last frame
var _hits: Array = [] # [ms measured in warm_restart this frame, row]
var _was_auto := false
var _quit_t := -1.0
var _t := 0.0
var _pending: Array = []
const B481 := preload("res://scripts/level/black481/black481.gd")
const X := preload("res://scripts/level/fx482/fx482.gd")

func _ready() -> void:
	process_priority = 2100000000   # last: this frame's emitters have stepped
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(func(n: Node): if n is CPUParticles3D: _pending.append(n.get_instance_id()))
	for n in get_tree().root.find_children("*", "CPUParticles3D", true, false): _pending.append(n.get_instance_id())

func _ok(p: CPUParticles3D) -> bool:
	return p != null and not p.one_shot and p.preprocess > 0.0 and B481._billboard(p)

func _process(d: float) -> void:
	_t += d
	var now: Array = []
	for id in _pending:
		var p := instance_from_id(id) as CPUParticles3D
		if _ok(p) and p.is_inside_tree() and not _known.has(id):
			_known[id] = p.emitting
			if p.emitting: now.append(p)
	_pending.clear()
	for id in _known.keys():
		var p := instance_from_id(id) as CPUParticles3D
		if p == null or not is_instance_valid(p): _known.erase(id); continue
		if p.emitting and not _known[id] and p.is_visible_in_tree(): now.append(p)
		_known[id] = p.emitting
	if not now.is_empty():
		var steps := 0
		var names: Array = []
		for p in now:
			steps += ceili(p.preprocess * 30.0) * p.amount
			if names.size() < 4: names.append("%s(%d x %.1fs)" % [p.name, p.amount, p.preprocess])
		var row := "rt=%.2f t=%.1f | %d restart(s), %d nominal particle-steps, %.2f ms in %d warm_restart call(s) | %s" % [Time.get_ticks_msec() / 1000.0, _t, now.size(), steps,
			X.stats.acc_ms, X.stats.acc_n, ", ".join(names)]
		_hits.append([X.stats.acc_ms, row])
		print("[fx482] RESTART ", row)
	X.stats.acc_ms = 0.0; X.stats.acc_n = 0
	var st: Node = Game.story if Game.story and is_instance_valid(Game.story) else null
	var auto: bool = st != null and bool(st.get("debug_auto"))
	if auto: _was_auto = true
	elif _was_auto and _quit_t < 0.0: _quit_t = _t + 5.0
	if _quit_t > 0.0 and _t >= _quit_t:
		_hits.sort_custom(func(x, y): return x[0] > y[0])
		print("[fx482] restart frames %d; the costliest first:" % _hits.size())
		for h in _hits.slice(0, 10): print("[fx482]   ", h[1])
		get_tree().quit()
