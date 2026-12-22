extends RefCounted
## w654: the level's birds and butterflies notice Vesk (scripts/level/w654/w654.gd; PC only, `--no-w654` = off).
## Dev: `--w654-test` runs the check (w654_test.gd), `--w654-shots=<dir>` its stills.
static func build(L) -> void:
	var W := load("res://scripts/level/w654/w654.gd")
	if W.ON:
		var n: Node = W.new(); n.name = "W654"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--w654-test" or a.begins_with("--w654-shots="):
			var t: Node = load("res://scripts/level/w654/w654_test.gd").new(); t.name = "W654Test"; t.L = L; L.add_child(t)
			return
