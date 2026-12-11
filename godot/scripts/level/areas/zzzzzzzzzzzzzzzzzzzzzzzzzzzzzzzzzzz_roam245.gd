extends RefCounted
## roam245: late file. Free roam after the level (scripts/level/roam245/roam245.gd). `--no-roam245` = off;
## `--roam245-probe[=out]` = the area-by-area free-roam check (roam245_probe.gd).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--roam245-probe")):
		var g: Node = load("res://scripts/level/roam245/roam245_probe.gd").new(); g.name = "Roam245Probe"; L.add_child(g)
	if a.has("--no-roam245") or not ResourceLoader.exists("res://scripts/level/roam245/roam245.gd"): return
	var n: Node = load("res://scripts/level/roam245/roam245.gd").new(); n.name = "Roam245"; L.add_child(n)
