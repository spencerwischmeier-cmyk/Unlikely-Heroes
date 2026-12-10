extends RefCounted
## focus213: late file. Pause, focus loss and alt-tab on PC. Fixes: level/focus213/focus213.gd (`--no-focus213` = off).
## `--focus213-check` runs the pause / focus-loss probe through story-auto (level/focus213/focus213_check.gd).

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--focus213-check"):
		var n: Node = load("res://scripts/level/focus213/focus213_check.gd").new(); n.name = "Focus213Check"; L.add_child(n)
	if not OS.get_cmdline_user_args().has("--no-focus213"):
		var f: Node = load("res://scripts/level/focus213/focus213.gd").new(); f.name = "Focus213"; L.add_child(f)
