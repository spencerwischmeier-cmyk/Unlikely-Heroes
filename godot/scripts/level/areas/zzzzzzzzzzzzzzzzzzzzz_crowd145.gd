extends RefCounted
## crowd145: townsfolk animation quality (scripts/level/crowd145/crowd145.gd). Late file. `--no-crowd145` leaves it out,
## `--crowd145-test` runs the headless check.
const C := preload("res://scripts/level/crowd145/crowd145.gd")
const Test := preload("res://scripts/level/crowd145/crowd145_test.gd")

static func build(L) -> void:
	if not C.on(): return
	var d: Node = C.new(); d.name = "Crowd145"
	L.add_child(d)
	if OS.get_cmdline_user_args().has("--crowd145-test"):
		var t: Node = Test.new(); t.name = "Crowd145Test"; t.D = d
		L.add_child(t)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--crowd145-shots="):
			d.keep_orig = true
			var sh: Node = load("res://scripts/level/crowd145/crowd145_shots.gd").new(); sh.name = "Crowd145Shots"
			sh.D = d; sh.prefix = x.substr(17)
			L.add_child(sh)
