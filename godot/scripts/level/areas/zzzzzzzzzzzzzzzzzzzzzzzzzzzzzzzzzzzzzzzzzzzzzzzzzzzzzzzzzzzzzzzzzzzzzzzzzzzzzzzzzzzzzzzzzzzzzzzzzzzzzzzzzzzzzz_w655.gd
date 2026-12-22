extends RefCounted
## w655: the Cargo Docks back at work once the Crane Bot is down (scripts/level/w655/w655.gd; PC only, `--no-w655` = off).
## Dev: `--w655-test` runs the check (w655_test.gd), `--w655-shots=<dir>` its stills.
static func build(L) -> void:
	var W := load("res://scripts/level/w655/w655.gd")
	if W.ON:
		var n: Node = W.new(); n.name = "W655"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--w655-test" or a.begins_with("--w655-shots="):
			var t: Node = load("res://scripts/level/w655/w655_test.gd").new(); t.name = "W655Test"; t.L = L; L.add_child(t)
			return
