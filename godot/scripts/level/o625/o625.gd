extends Node
## o625 (2026-12-22): the first five minutes. Played from the real intro, two frames right after the first plaza fight froze
## the picture, both because shapes drawn in code were made in the frame they were first needed. `--no-o625` = off; PC only.
##   KIDS   the kids and their pet come back out when the plaza calms down: the pet alone (life513) is 5,800 triangles, and
##          the kids' own walk was not among the ones citlook496 makes while the level loads. The other street-life props
##          (ladder, rod, bucket, hoist...) are made the same way, the first time Vesk comes near one.
##   DRUM   the runaway drum (piece506) is 30,000 triangles; the tow barge's winch and claws later on are made likewise.
##          A worker thread works these out; only the finished meshes are handed over in the game's own thread.
## Their own makers keep every shape by key, so asking for it here, a few frames apart while the intro plays, leaves only a
## lookup for later. Same shapes. Nothing is spawned early, no random number is used, and what is asked for sooner than
## this gets to it is made on the spot as before.
## `--o625-log` prints each step's time and any kit that was still made on the spot; `--o625-check` also draws each kit again
## in the game's own thread and compares the two.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const O638 := preload("res://scripts/level/o638/o638.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o625") and Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--o625-check")
static var LOG := CHECK or OS.get_cmdline_user_args().has("--o625-log")
const WAIT := 6.0            # s after the level is built (its own late builders come first)
const GAP := 6               # frames between two steps
static var listing := false  # piece506's makers are being listed, not run
static var _makers := {}     # kit id -> what draws it

var _task := -1

## piece506 asks this first: true = the maker was only noted down (see _kits)
static func note(id: String, make: Callable) -> bool:
	if not listing:
		if LOG: print("[o625] %s made on the spot" % id)
		return false
	_makers[id] = make
	return true

## stands in for setpieces.gd while piece506's makers are listed
class Stand extends RefCounted:
	func _mat(_key: String) -> Material: return null
	func _mi(_mesh: Mesh, _m: Material, _pos: Vector3, parent: Node3D) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); parent.add_child(mi); return mi

func _ready() -> void:
	_run()

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	_makers.clear()      # (the static list still held piece506's callables at engine shutdown: heap corruption on quit, Tester S)

func _run() -> void:
	if not await F.wait(self, WAIT): return
	for step in _steps():
		if not await _gap(): return
		var t0 := Time.get_ticks_usec()
		(step[1] as Callable).call()
		if LOG: print("[o625] %s %.1f ms" % [step[0], (Time.get_ticks_usec() - t0) / 1000.0])
	await _kits()
	if is_inside_tree(): queue_free()

func _gap() -> bool:
	for i in GAP: if not await F.frame(self): return false
	while V176.fight_on(): if not await F.frame(self): return false
	return true

func _steps() -> Array:
	var P: GDScript = load("res://scripts/level/life/life_props.gd")
	var out: Array = []
	for m in ["pet", "tail", "cart", "awning", "broom", "ladder", "rod", "line", "bucket", "plank", "hoist_mast", "hoist_boom", "pole"]:
		if O638.ON and m in O638.SPREAD: continue      # o638 makes these a part a frame
		out.append([m, func(): (P.call(m) as Node).free()])
	var C: GDScript = load("res://scripts/level/citlook496/citlook496.gd")
	if C.ON:
		for sp in ["cit_frog", "cit_bird", "cit_mole", "cit_goat"]: out.append([sp + " kid", func(): C._lib(sp, "k")])
	return out

func _kits() -> void:
	var P: GDScript = load("res://scripts/level/piece506/piece506.gd")
	if not P.ON: return
	var S: GDScript = load("res://scripts/systems/setpieces.gd")
	var hub := Node3D.new(); var st := Stand.new()
	listing = true
	P.drum(st, hub, S.DRUM_R, S.DRUM_W); P.winch(st, hub, 1.0); P.claw(st, hub, 1.0)
	listing = false
	hub.free()
	for id in _makers:
		if not await _gap(): return
		if P._kits.has(id): continue
		var s = preload("res://scripts/level/jobs500/jobs500.gd").Shapes500.new()
		_task = WorkerThreadPool.add_task(_makers[id].bind(s), false, "o625")
		while not WorkerThreadPool.is_task_completed(_task): if not await F.frame(self): return
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
		if P._kits.has(id): continue
		var t0 := Time.get_ticks_usec()
		P._kits[id] = s.meshes()
		if LOG: print("[o625] %s handed over %.1f ms" % [id, (Time.get_ticks_usec() - t0) / 1000.0])
		if CHECK: _check(id, P._kits[id])
	_makers.clear()

func _check(id: String, made: Dictionary) -> void:
	var s = preload("res://scripts/level/jobs500/jobs500.gd").Shapes500.new()
	_makers[id].call(s)
	var again: Dictionary = s.meshes()
	var same := again.keys() == made.keys(); var n := 0
	for k in again:
		same = same and made.has(k) and var_to_bytes(again[k].surface_get_arrays(0)) == var_to_bytes(made[k].surface_get_arrays(0))
		n += again[k].surface_get_array_index_len(0) / 3
	print("[o625-check] %s %s: %d materials, %d triangles" % ["PASS" if same else "FAIL", id, again.size(), n])
