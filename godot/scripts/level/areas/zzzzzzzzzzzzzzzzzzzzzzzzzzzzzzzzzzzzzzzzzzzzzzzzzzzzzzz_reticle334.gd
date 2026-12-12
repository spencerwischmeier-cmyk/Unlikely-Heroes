extends RefCounted
## reticle334: late file. The crosshair is always easy to see (level/reticle334/reticle334.gd; `--no-reticle334` off).
## `--reticle334-log=<dir>/<tag>` adds the contrast logger (reticle334_log.gd; xvfb + GL compatibility).

static func build(L) -> void:
	var R: Node = load("res://scripts/level/reticle334/reticle334.gd").new(); R.name = "Reticle334"; L.add_child(R)
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--reticle334-log=")):
		var G: Node = load("res://scripts/level/reticle334/reticle334_log.gd").new(); G.name = "Reticle334Log"; L.add_child(G)
