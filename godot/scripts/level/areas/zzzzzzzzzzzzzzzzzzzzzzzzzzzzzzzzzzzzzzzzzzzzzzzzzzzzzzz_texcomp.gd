extends RefCounted
## texcomp: dev-only look-comparison stills (`--texcomp-shots=<prefix>`, see scripts/level/texcomp/texcomp_shots.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--texcomp-shots="):
			var sh: Node = load("res://scripts/level/texcomp/texcomp_shots.gd").new(); L.add_child(sh)
