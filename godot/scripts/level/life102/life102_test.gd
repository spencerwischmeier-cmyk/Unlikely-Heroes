extends Node
## `--life102-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): life102's actors spawn (litter
## pieces in the shader lanes, the luggage porter bot, pigeons, gated crew), the porter actually moves, and the crew stays
## hidden until their zone is done and then shows.

var D: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[life102-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 1500:
		if Game.player != null and Engine.get_physics_frames() > 200: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
		# walk Vesk to the Halt so everything wakes, and let the jobs finish (one per frame)
	pl.global_position = Vector3(0, 0.2, 103); pl.velocity = Vector3.ZERO
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var porter = null
	for it in D.items:
		if it.k == "bot" and (it.pos as Vector3).z > 90.0: porter = it; break
	_check("luggage porter at the Halt", porter != null)
	var birds := 0
	for it in D.items:
		if it.k == "bird" and (it.pos as Vector3).z > 88.0: birds += 1
	_check("pigeons spawned (%d)" % birds, birds >= 1)
	if porter != null:
		var p0: Vector3 = (porter.n as Node3D).position
		var best := 0.0
		for i in 240:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			best = maxf(best, ((porter.n as Node3D).position - p0).length())
		_check("porter moves (%.1f m)" % best, best > 0.5)
	var crew := 0
	for it in D.gated:
		if it.zone in ["junkyard", "yard"]: crew += 1
	_check("gated crew exists (%d)" % crew, crew >= 2)
	for it in D.gated: if it.zone == "junkyard": _check("crew hidden before the zone is done", not (it.n as Node3D).visible); break
	Game.data.completed["%s:junkyard" % Game.data.level] = true
	pl.global_position = Vector3(0, 0.2, 103)
	for i in 150:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var shown := 0
	for it in D.gated: if it.zone == "junkyard" and (it.n as Node3D).visible: shown += 1
	_check("crew shows once the Junkyard is cleared (%d)" % shown, shown >= 1)
	print("[life102-test] %s" % ("ALL PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(_fails)
