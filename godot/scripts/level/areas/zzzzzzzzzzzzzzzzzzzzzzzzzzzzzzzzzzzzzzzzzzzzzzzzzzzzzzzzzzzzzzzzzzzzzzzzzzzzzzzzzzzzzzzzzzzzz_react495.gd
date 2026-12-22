extends RefCounted
## react495: late file. Soft and hanging things give way to Vesk (scripts/level/react495/react495.gd). `--no-react495` = off.
## Dev: `--react495-test`, `--react495-shots=<prefix>`, `--react495-cost`, `--react495-log`.
static func build(L) -> void:
	var R = load("res://scripts/level/react495/react495.gd")
	if R.on():
		var n: Node = R.new(); n.name = "React495"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--react495-test" or a == "--react495-cost" or a.begins_with("--react495-shots="):
			var t: Node = load("res://scripts/level/react495/react495_test.gd").new(); t.name = "React495Test"; L.add_child(t); break
