extends RefCounted
## arena495: fight arenas read clearly, round 2 (scripts/level/arena495/). Late file. `--no-arena495` turns it off.
## Dev: `--arena495-census=<file>`, `--arena495-hide=<file>`, `--arena495-shots=<dir>` (arena495_log.gd).
static func build(L) -> void:
	preload("res://scripts/level/arena495/arena495.gd").solid(L)
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--arena495-")):
		var p: Node = load("res://scripts/level/arena495/arena495_log.gd").new(); p.name = "Arena495Log"
		L.add_child(p)
