extends RefCounted
## life107: citizens move less robotically (scripts/level/life107/life107.gd): eased starts, stops and turns, strides that match
## the ground speed, lean and bank, weight shifts, glances at Vesk and at fights, chatters who nod and gesture.
## Late file: finds the people life43/48/70 and the panic crowd built. `--no-life107` leaves it out, `--life107-test` runs the
## headless check, `--life107-debug` prints counts.
const Life := preload("res://scripts/level/life107/life107.gd")
const Test := preload("res://scripts/level/life107/life107_test.gd")

static func build(L) -> void:
	if not Life.on(): return
	var d: Node3D = Life.new(); d.name = "Life107"
	L.add_child(d)
	if OS.get_cmdline_user_args().has("--life107-test"):
		var t: Node = Test.new(); t.name = "Life107Test"; t.D = d
		L.add_child(t)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life107-shots="):
			# look111: the stills now come from the free-camera tour (clear-sight camera, close, several chat pairs)
			var sh: Node = load("res://scripts/level/look111/look111_shots.gd").new(); sh.name = "Life107Shots"
			sh.spec = a.substr(16) + ",only=people"
			L.add_child(sh)
