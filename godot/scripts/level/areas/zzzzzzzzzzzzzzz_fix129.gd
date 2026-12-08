extends RefCounted
## fix129 (beta pass 24 fixes). Off switch: `--no-fix129` (it turns off the whole set: death flash, steam, props, hornet height, life rings).
##   --fix129-shots=<prefix>[,only=a,b]  still tool (see level/fix129/fix129_shots.gd)
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix129-shots="):
			var s: Node = load("res://scripts/level/fix129/fix129_shots.gd").new(); s.name = "Fix129Shots"
			s.spec = a.substr(15)
			L.add_child(s)
