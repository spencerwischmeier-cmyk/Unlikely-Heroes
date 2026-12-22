extends RefCounted
## react496: late file. The city is used, and answers (scripts/level/react496/react496.gd). `--no-react496` = off.
## Dev: `--react496-test`, `--react496-shots=<prefix>`, `--react496-cost`, `--react496-log`.
static func build(L) -> void:
	var R = load("res://scripts/level/react496/react496.gd")
	if R.on():
		var n: Node = R.new(); n.name = "React496"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--react496-test" or a == "--react496-cost" or a.begins_with("--react496-shots="):
			var t: Node = load("res://scripts/level/react496/react496_test.gd").new(); t.name = "React496Test"; L.add_child(t); break
