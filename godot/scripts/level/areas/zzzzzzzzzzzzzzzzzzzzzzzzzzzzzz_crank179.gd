extends RefCounted
## crank179: dev-only hook for the crank stills (`--crank179-shots=<prefix>`). The crank rebuild itself lives in
## scripts/level/crank179/crank_prop.gd (called from switch_target.gd); `--no-crank179` restores the old lever box.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crank179-shots="):
			var sh: Node = load("res://scripts/level/crank179/crank179_shots.gd").new(); L.add_child(sh)
