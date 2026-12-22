extends Node
## fix499 dev test, prints "[fix499] PASS/FAIL ..." and quits (`--no-fix499` shows the old state, and should FAIL):
##   `--fix499-test` with `--fixed-fps 240` before `--` and `--no-title --no-bots --no-cutscenes`
## The washing, fans, clouds and flocks are drawn where _process put them, not part-way back to the last physics tick.
var bad := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 4000
	if OS.get_cmdline_user_args().has("--fix499-test"): _run.call_deferred()

func _ok(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("[fix499] %s %s %s" % ["PASS" if ok else "FAIL", what, more])

func _run() -> void:
	var t := 0.0
	var need := ["Atmos495High", "Atmos495Flock", "Atmos496Laundry", "Atmos496Fans"]
	var got := {}
	while got.size() < need.size() and t < 40.0:
		for i in 60: await get_tree().process_frame; t += get_process_delta_time()
		for w in need:
			if got.has(w): continue
			var n := Game.main.find_child(w, true, false)
			if n: got[w] = n
	for w in need:
		_ok("%s is there" % w, got.has(w))
		if got.has(w): _ok("%s is not blended between ticks" % w, not (got[w] as Node).is_physics_interpolated())
	if got.has("Atmos495Flock"):
		var f: Node3D = got["Atmos495Flock"]
		for c in f.get_children(): _ok("the flock's birds follow it", not c.is_physics_interpolated())
		var worst := 0.0; var moved := 0.0; var was := f.global_position; var seen := 0
		for i in 480:
			await get_tree().process_frame
			if not f.visible: f.visible = true      # (out of range: still posed by hand here)
			f.global_position += Vector3(10.0 / 240.0, 0, 0)
			worst = maxf(worst, f.get_global_transform_interpolated().origin.distance_to(f.global_position))
			moved += was.distance_to(f.global_position); was = f.global_position; seen += 1
		_ok("a flock is drawn where it was put", worst < 0.001, "(%.1f cm off at most, %d frames)" % [worst * 100.0, seen])
	print("[fix499] done, %d failed" % bad); get_tree().quit(1 if bad else 0)
