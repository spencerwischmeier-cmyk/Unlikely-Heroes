extends RefCounted
## seams340: late file. No pops or flashes at transitions (level/seams340/; `--no-seams340` off).
## `--seams340-log=<dir>/<tag>` adds the recorder (seams340_log.gd).

static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--seams340-log=")):
		if Engine.has_meta("s340_log"): return   # (one recorder for the whole run: it lives on the root, past level reloads)
		var G: Node = load("res://scripts/level/seams340/seams340_log.gd").new(); G.name = "Seams340Log"
		Engine.set_meta("s340_log", G)
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(G)
