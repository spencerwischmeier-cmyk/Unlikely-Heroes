extends RefCounted
## life134: townsfolk aware of Vesk: step aside, startle, watch a rail ride, follow after a liberation (scripts/level/life134/life134.gd).
## Late file. `--no-life134` leaves it out, `--life134-test` runs the headless check, `--life134-debug` prints counts.
const Life := preload("res://scripts/level/life134/life134.gd")
const Test := preload("res://scripts/level/life134/life134_test.gd")

static func build(L) -> void:
	if not Life.on(): return
	var d: Node3D = Life.new(); d.name = "Life134"
	L.add_child(d)
	if OS.get_cmdline_user_args().has("--life134-test"):
		var t: Node = Test.new(); t.name = "Life134Test"; t.D = d
		L.add_child(t)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life134-shots="):
			var sh: Node = load("res://scripts/level/life134/life134_shots.gd").new(); sh.name = "Life134Shots"
			sh.D = d; sh.prefix = a.substr(16)
			L.add_child(sh)
