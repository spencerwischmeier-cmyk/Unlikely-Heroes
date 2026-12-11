extends RefCounted
## lights226: late file. The level's existing lamps, signs, neon and windows get slow, uneven life
## (scripts/level/lights226/lights226.gd). `--no-lights226` = off; `--lights226-probe[=tsv]` = survey and quit;
## `--lights226-shots=<prefix>` = steady / alive stills (lights226_shots.gd).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--lights226-probe")):
		var p: Node = load("res://scripts/level/lights226/lights226_probe.gd").new(); p.name = "Lights226Probe"; L.add_child(p)
	if a.has("--no-lights226") or not ResourceLoader.exists("res://scripts/level/lights226/lights226.gd"): return
	var n: Node = load("res://scripts/level/lights226/lights226.gd").new(); n.name = "Lights226"; L.add_child(n)
	if a.any(func(x): return String(x).begins_with("--lights226-shots=")):
		var sh: Node = load("res://scripts/level/lights226/lights226_shots.gd").new(); sh.name = "Lights226Shots"; sh.D = n; L.add_child(sh)
